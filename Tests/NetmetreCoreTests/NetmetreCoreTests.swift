import Foundation
import Testing
@testable import NetmetreCore

@Suite("Net hesabı")
struct NetRuleTests {
    @Test("YKS: 4 yanlış 1 doğruyu götürür")
    func yks() { #expect(NetRule(wrongPerCorrect: 4).net(correct: 30, wrong: 8) == 28) }

    @Test("LGS: 3 yanlış 1 doğruyu götürür")
    func lgs() { #expect(NetRule(wrongPerCorrect: 3).net(correct: 15, wrong: 3) == 14) }

    @Test("YDS: yanlışlar doğruyu götürmez")
    func yds() { #expect(NetRule(wrongPerCorrect: 0).net(correct: 50, wrong: 20) == 50) }

    @Test("Doğru ve yanlış toplamı soru sayısını geçemez")
    func validation() {
        #expect(SubjectResult(questions: 40, correct: 30, wrong: 10).isValid)
        #expect(!SubjectResult(questions: 40, correct: 30, wrong: 11).isValid)
        #expect(SubjectResult(questions: 40, correct: 30, wrong: 5).blank == 5)
    }

    @Test("Türkçe biçim", arguments: [
        (78.25, "78,25"), (31.5, "31,5"), (40.0, "40"), (-1.25, "−1,25"), (12.333, "12,33")
    ])
    func format(value: Double, text: String) { #expect(NetFormat.string(value) == text) }

    @Test func signed() {
        #expect(NetFormat.signed(3.25) == "+3,25")
        #expect(NetFormat.signed(-1.5) == "−1,5")
        #expect(NetFormat.signed(0) == "0")
    }
}

@Suite("Sınav listesi")
struct CatalogTests {
    let catalog = try! ExamCatalog.bundled()

    @Test("Bütün sınavlar yükleniyor")
    func loads() {
        #expect(catalog.exams.map(\.id) == ["yks", "kpss", "lgs", "dgs", "ales", "yds"])
    }

    @Test("Soru sayıları kılavuzlarla aynı")
    func questionCounts() throws {
        func count(_ exam: String, _ part: String) throws -> Int {
            try #require(catalog.exam(id: exam)?.parts.first { $0.id == part }).questionCount
        }
        #expect(try count("yks", "tyt") == 120)
        #expect(try count("yks", "ydt") == 80)
        #expect(try count("kpss", "gygk") == 120)
        #expect(try count("lgs", "lgs") == 90)
        #expect(try count("dgs", "dgs") == 100)
        #expect(try count("ales", "ales") == 100)
        #expect(try count("yds", "yds") == 80)
        // AYT'de her alan kendi testlerini çözer; alanlardaki derslerin tekrarsız toplamı 160 soru.
        var seen = Set<String>()
        let ayt = ["ayt-say", "ayt-ea", "ayt-soz"]
            .flatMap { id in catalog.exam(id: "yks")!.parts.first { $0.id == id }!.subjects }
            .filter { seen.insert($0.name).inserted }
        #expect(ayt.reduce(0) { $0 + $1.questions } == 160)
    }

    @Test("YKS alanları doğru bölümleri getiriyor")
    func tracks() throws {
        let yks = try #require(catalog.exam(id: "yks"))
        #expect(yks.parts(for: "say").map(\.id) == ["tyt", "ayt-say"])
        #expect(yks.parts(for: "dil").map(\.id) == ["tyt", "ydt"])
        #expect(yks.parts(for: nil).map(\.id) == ["tyt", "ayt-say"], "alan seçilmediyse ilk alan")
        #expect(yks.subjects(for: "say").map(\.name).contains("Fizik"))
        #expect(!yks.subjects(for: "say").map(\.name).contains("Edebiyat"))
    }

    @Test("Alanı olmayan sınav bütün bölümleri getiriyor")
    func noTracks() throws {
        let dgs = try #require(catalog.exam(id: "dgs"))
        #expect(dgs.parts(for: nil).map(\.id) == ["dgs"])
        #expect(dgs.subjects(for: "say").map(\.name) == ["Sayısal", "Sözel"])
    }

    @Test("Paketteki kopya data/exams.json ile aynı")
    func dataInSync() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try Data(contentsOf: root.appendingPathComponent("data/exams.json"))
        let copy = try Data(contentsOf: root.appendingPathComponent("Sources/NetmetreCore/Resources/exams.json"))
        #expect(source == copy, "tools/sync-data.sh çalıştırın")
    }
}

@Suite("Geri sayım ve tempo")
struct CountdownTests {
    @Test func countdown() {
        let now = Date(timeIntervalSince1970: 0)
        let c = Countdown(from: now, to: now.addingTimeInterval(194 * 86_400 + 7 * 3_600 + 30 * 60))
        #expect(c.days == 194 && c.hours == 7 && c.minutes == 30)
        #expect(Countdown(from: now, to: now.addingTimeInterval(-60)).isOver)
    }

    @Test func pace() {
        #expect(Pace.suggestedMinutes(questions: 60, paceSeconds: 60) == 60)
        #expect(Pace.suggestedMinutes(questions: 40, paceSeconds: 90) == 60)
        #expect(Pace.expectedQuestion(elapsedSeconds: 0, paceSeconds: 60, questions: 40) == 1)
        #expect(Pace.expectedQuestion(elapsedSeconds: 22 * 60 + 10, paceSeconds: 60, questions: 40) == 23)
        #expect(Pace.expectedQuestion(elapsedSeconds: 10_000, paceSeconds: 60, questions: 40) == 40)
    }

    @Test func durations() {
        #expect(DurationFormat.minutes(85) == "1 sa 25 dk")
        #expect(DurationFormat.minutes(40) == "40 dk")
        #expect(DurationFormat.minutes(120) == "2 sa")
    }
}
