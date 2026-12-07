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
        #expect(SubjectScore(questions: 40, correct: 30, wrong: 10).isValid)
        #expect(!SubjectScore(questions: 40, correct: 30, wrong: 11).isValid)
        #expect(SubjectScore(questions: 40, correct: 30, wrong: 5).blank == 5)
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

@Suite("Sınav tarihi")
struct ExamDateTests {
    let yks = try! ExamCatalog.bundled().exam(id: "yks")!
    let day: TimeInterval = 86_400

    @Test("Sınavdan önce resmî tarih")
    func beforeExam() {
        let d = yks.upcomingDate(now: yks.date - 10 * day)
        #expect(d.date == yks.date && d.kind == .official)
    }

    @Test("Sınav günlerinde tarih değişmez")
    func duringExam() {
        #expect(yks.upcomingDate(now: yks.date + day).date == yks.date)
    }

    @Test("Sınav geçince bir sonraki yılın aynı gününe tahmini geçer")
    func rollsOver() {
        let d = yks.upcomingDate(now: yks.date + 4 * day)
        #expect(d.kind == .estimated)
        #expect(d.date == yks.date + 364 * day)
        let weekday = { (date: Date) in Calendar(identifier: .gregorian).component(.weekday, from: date) }
        #expect(weekday(d.date) == weekday(yks.date))
        // Uygulama iki yıl açılmasa da doğru yıla atlar.
        #expect(yks.upcomingDate(now: yks.date + 400 * day).date == yks.date + 728 * day)
    }

    @Test("Kullanıcının tarihi öncelikli, geçince listeye döner")
    func custom() {
        let mine = yks.date + 7 * day
        #expect(yks.upcomingDate(now: yks.date - day, custom: mine) == ExamDate(date: mine, kind: .custom))
        #expect(yks.upcomingDate(now: mine + 4 * day, custom: mine).kind == .estimated)
    }

    @Test("Kesinleşmemiş tarih tahmini görünür")
    func unconfirmed() throws {
        // Paketteki tarihler otomatik kesinleştiği için örnek sınav burada kuruluyor.
        let json = #"{"version":1,"updated":"x","exams":[{"id":"t","name":"T","fullName":"T","authority":"ÖSYM","date":"2027-09-12T10:15:00+03:00","dateConfirmed":false,"wrongPerCorrect":4,"paceNote":"","tracks":[],"parts":[]}]}"#
        let exam = try #require(try ExamCatalog.decode(Data(json.utf8)).exam(id: "t"))
        #expect(exam.upcomingDate(now: exam.date - day).kind == .estimated)
    }
}

@Suite("Uzaktan güncelleme")
struct RemoteCatalogTests {
    func catalog(version: Int = 1, updated: String, ids: [String]) throws -> ExamCatalog {
        let bundled = try ExamCatalog.bundled()
        let exams = ids.compactMap(bundled.exam(id:))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(ExamCatalog(version: version, updated: updated, exams: exams))
        return try ExamCatalog.decode(data)
    }

    @Test func acceptsNewer() throws {
        let old = try catalog(updated: "2026-12-07", ids: ["yks", "lgs"])
        #expect(old.shouldBeReplaced(by: try catalog(updated: "2027-01-15", ids: ["yks", "lgs", "kpss"])))
    }

    @Test func rejectsOlderOrSame() throws {
        let old = try catalog(updated: "2026-12-07", ids: ["yks"])
        #expect(!old.shouldBeReplaced(by: try catalog(updated: "2026-12-07", ids: ["yks"])))
        #expect(!old.shouldBeReplaced(by: try catalog(updated: "2026-11-01", ids: ["yks"])))
    }

    @Test("Sınav eksikse ya da biçim farklıysa kullanılmaz")
    func rejectsIncompatible() throws {
        let old = try catalog(updated: "2026-12-07", ids: ["yks", "lgs"])
        #expect(!old.shouldBeReplaced(by: try catalog(updated: "2027-01-15", ids: ["yks"])))
        #expect(!old.shouldBeReplaced(by: try catalog(version: 2, updated: "2027-01-15", ids: ["yks", "lgs"])))
    }

    @Test("Repodaki adres data/exams.json'ı gösteriyor")
    func url() {
        #expect(ExamCatalog.remoteURL.absoluteString.hasSuffix("/main/data/exams.json"))
    }
}

@Suite("Deneme analizi")
struct AnalysisTests {
    struct Attempt: ScoredAttempt {
        var date: Date
        var scores: [SubjectScore]
        var rule = NetRule(wrongPerCorrect: 4)
    }

    func attempt(_ day: Int, _ rows: [(String, Int, Int, Int)]) -> Attempt {
        Attempt(date: Date(timeIntervalSince1970: Double(day) * 86_400),
                scores: rows.map { SubjectScore(subject: $0.0, questions: $0.1, correct: $0.2, wrong: $0.3) })
    }

    @Test func totalAndSubjectNet() {
        let a = attempt(1, [("Türkçe", 40, 30, 8), ("Matematik", 40, 20, 4)])
        #expect(a.totalNet == 47)
        #expect(a.net(of: "Matematik") == 19)
        #expect(a.net(of: "Fizik") == nil)
    }

    @Test("En çok düşen ders bulunur")
    func drop() {
        let list = [attempt(1, [("Türkçe", 40, 30, 0), ("Matematik", 40, 20, 0)]),
                    attempt(8, [("Türkçe", 40, 32, 0), ("Matematik", 40, 17, 4)])]
        #expect(Insight.make(from: list) == .drop(subject: "Matematik", change: -4))
    }

    @Test("Düşüş yoksa en zayıf ders, tek denemede öneri yok")
    func weakest() {
        let first = attempt(1, [("Türkçe", 40, 30, 0), ("Matematik", 40, 10, 0)])
        let second = attempt(8, [("Türkçe", 40, 32, 0), ("Matematik", 40, 12, 0)])
        #expect(Insight.make(from: [first, second]) == .weakest(subject: "Matematik", rate: 0.3))
        #expect(Insight.make(from: [first]) == .none)
        #expect(Insight.make(from: [Attempt]()) == .none)
    }

    @Test func stats() throws {
        let list = [10, 12, 9, 15].enumerated().map { i, c in attempt(i, [("Fizik", 14, c, 0)]) }
        let s = try #require(SubjectStats(subject: "Fizik", attempts: list))
        #expect(s.last == 15 && s.best == 15 && s.average == 11.5)
        #expect(s.recentChange == 3, "son net 15 − iki deneme önceki 12")
        #expect(abs(s.successRate - 15.0 / 14.0) < 0.0001)
        #expect(SubjectStats(subject: "Kimya", attempts: list) == nil)
        #expect(SubjectStats(subject: "Fizik", attempts: [list[0]])?.recentChange == nil)
    }
}
