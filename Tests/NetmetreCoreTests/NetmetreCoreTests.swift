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
        #expect(old.shouldBeReplaced(by: try catalog(updated: "2027-01-15", ids: ["yks", "lgs", "kpss"]),
                                     now: Date(timeIntervalSince1970: 1_803_859_200)))
        #expect(old.shouldBeReplaced(by: try catalog(updated: "2026-12-08T04:17:00Z", ids: ["yks", "lgs"]),
                                     now: Date(timeIntervalSince1970: 1_796_688_000)))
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

    /// Paketteki dosyayı JSON olarak değiştirip çözer: bozuk ya da kötü niyetli bir dosyayı taklit eder.
    func tampered(_ change: (inout [String: Any]) -> Void) throws -> ExamCatalog {
        let url = try #require(Bundle.module.url(forResource: "exams", withExtension: "json", subdirectory: nil)
                               ?? Bundle.allBundles.lazy.compactMap { $0.url(forResource: "exams", withExtension: "json") }.first)
        var doc = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        doc["updated"] = "2027-01-15"
        change(&doc)
        return try ExamCatalog.decode(JSONSerialization.data(withJSONObject: doc))
    }

    func editFirstExam(_ doc: inout [String: Any], _ change: (inout [String: Any]) -> Void) {
        var exams = doc["exams"] as! [[String: Any]]
        change(&exams[0])
        doc["exams"] = exams
    }

    var march2027: Date { Date(timeIntervalSince1970: 1_803_859_200) }

    @Test("Bozulmamış güncel dosya kabul edilir")
    func acceptsUntouched() throws {
        let old = try catalog(updated: "2026-12-07", ids: ["yks", "lgs"])
        #expect(old.shouldBeReplaced(by: try tampered { _ in }, now: march2027))
        #expect(try ExamCatalog.bundled().isSane(now: march2027))
    }

    @Test("Gelecek tarihli 'updated' sonraki güncellemeleri kilitleyemez")
    func rejectsFutureUpdated() throws {
        let old = try catalog(updated: "2026-12-07", ids: ["yks"])
        #expect(!old.shouldBeReplaced(by: try tampered { $0["updated"] = "9999-12-31" }, now: march2027))
        #expect(!old.shouldBeReplaced(by: try tampered { $0["updated"] = "yarın" }, now: march2027))
    }

    @Test("Saçma soru sayısı, süre ya da kural kullanılmaz")
    func rejectsAbsurdNumbers() throws {
        let old = try catalog(updated: "2026-12-07", ids: ["yks"])
        let zeroQuestions = try tampered { editFirstExam(&$0) { exam in
            var parts = exam["parts"] as! [[String: Any]]
            var subjects = parts[0]["subjects"] as! [[String: Any]]
            subjects[0]["questions"] = 0
            parts[0]["subjects"] = subjects
            exam["parts"] = parts
        } }
        #expect(!old.shouldBeReplaced(by: zeroQuestions, now: march2027))
        #expect(!old.shouldBeReplaced(by: try tampered { editFirstExam(&$0) { $0["wrongPerCorrect"] = -4 } }, now: march2027))
        #expect(!old.shouldBeReplaced(by: try tampered { editFirstExam(&$0) { $0["date"] = "2099-06-20T10:15:00+03:00" } }, now: march2027))
    }

    @Test("Alan olmayan bölümü gösteremez, bilinen bölüm silinemez")
    func rejectsBrokenStructure() throws {
        let old = try catalog(updated: "2026-12-07", ids: ["yks"])
        let danglingTrack = try tampered { editFirstExam(&$0) { exam in
            var tracks = exam["tracks"] as! [[String: Any]]
            tracks[0]["parts"] = ["tyt", "yok-boyle-bolum"]
            exam["tracks"] = tracks
        } }
        #expect(!old.shouldBeReplaced(by: danglingTrack, now: march2027))
        let missingPart = try tampered { editFirstExam(&$0) { exam in
            exam["parts"] = (exam["parts"] as! [[String: Any]]).filter { $0["id"] as? String != "ydt" }
            exam["tracks"] = (exam["tracks"] as! [[String: Any]]).filter { $0["id"] as? String != "dil" }
        } }
        #expect(!old.shouldBeReplaced(by: missingPart, now: march2027))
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

@Suite("Çalışma sayacı")
struct StudyTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("Duraklatınca süre durur, devam edince kaldığı yerden sürer")
    func clockPause() {
        var c = StudyClock(duration: 600)
        #expect(!c.hasStarted)
        c.start(at: t0)
        c.pause(at: t0 + 100)
        #expect(c.elapsed(at: t0 + 500) == 100)
        c.start(at: t0 + 500)
        #expect(c.remaining(at: t0 + 600) == 400)
        #expect(c.endDate == t0 + 1000)
        #expect(c.isFinished(at: t0 + 2000) && c.elapsed(at: t0 + 2000) == 600)
    }

    @Test("Odak bitince mola bittiği andan başlar, mola bitince yeni odak bekler")
    func pomodoroCycle() {
        var p = Pomodoro(focusMinutes: 25, restMinutes: 5)
        p.start(at: t0)
        #expect(p.advance(at: t0 + 60).isEmpty)
        let first = p.advance(at: t0 + 25 * 60 + 10)
        #expect(first == [.init(phase: .focus, seconds: 1500, at: t0 + 1500)])
        #expect(p.phase == .rest && p.clock.isRunning)
        #expect(Int(p.clock.remaining(at: t0 + 1510)) == 290)

        // Uygulama uzun süre kapalı kaldıysa mola da biter, odak başlamadan bekler.
        var q = Pomodoro(focusMinutes: 25, restMinutes: 5)
        q.start(at: t0)
        let both = q.advance(at: t0 + 3 * 3600)
        #expect(both.map(\.phase) == [.focus, .rest])
        #expect(both.last?.at == t0 + 1800)
        #expect(q.phase == .focus && !q.clock.hasStarted)
    }

    @Test("Süre ayarı ve sıfırlama")
    func pomodoroConfigure() {
        var p = Pomodoro()
        p.configure(focus: 50, rest: 10)
        #expect(p.clock.duration == 3000)
        p.configure(focus: 500, rest: 0)
        #expect(p.focusMinutes == 120 && p.restMinutes == 1)
        p.start(at: t0)
        p.configure(focus: 30, rest: 5)
        #expect(p.clock.duration == 7200, "çalışan sayacın süresi değişmez")
        #expect(p.reset(at: t0 + 600) == 600)
        #expect(p.clock.duration == 1800 && !p.clock.hasStarted)
    }

    @Test("Süreli testte beklenen soru ve tempo sonucu")
    func timedTest() {
        var t = TimedTest(subject: "Matematik", questions: 40, paceSeconds: 90, minutes: 60)
        #expect(t.suggestedMinutes == 60)
        t.start(at: t0)
        #expect(t.expectedQuestion(at: t0 + 185) == 3)
        t.finish(at: t0 + 3000)
        #expect(t.isDone && !t.clock.isRunning)
        let r = t.result(solved: 40)
        #expect(r.perQuestion == 75 && r.isOnPace)
        #expect(t.result(solved: 0).perQuestion == nil)
        #expect(!t.result(solved: 30).isOnPace, "3000 / 30 = 100 sn, öneri 90")
    }

    struct Entry: StudyEntry {
        var date: Date
        var subject: String
        var seconds = 0
        var questions = 0
    }

    @Test("Bugün, hafta ve seri")
    func summary() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        cal.firstWeekday = 2
        // Perşembe 10 Aralık 2026, 15:00
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 15))!
        func day(_ d: Int, _ h: Int = 12) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h))! }
        let entries = [
            Entry(date: day(10, 9), subject: "Matematik", seconds: 1500),
            Entry(date: day(10, 11), subject: "Matematik", questions: 20),
            Entry(date: day(9), subject: "Fizik", seconds: 3000, questions: 10),
            Entry(date: day(8), subject: "Matematik", seconds: 600),
            Entry(date: day(6), subject: "Fizik", seconds: 900),   // pazar: geçen hafta, seri 7'de koptu
        ]
        let s = StudySummary(entries: entries, subjects: ["Türkçe", "Matematik", "Fizik"], now: now, calendar: cal)
        #expect(s.todaySeconds == 1500)
        #expect(s.todayQuestions == ["Matematik": 20])
        #expect(s.weekSeconds == 5100 && s.weekQuestions == 30)
        #expect(s.week.map(\.subject) == ["Matematik", "Fizik"])
        #expect(s.streak == 3)

        let tomorrow = cal.date(byAdding: .day, value: 1, to: now)!
        #expect(StudySummary(entries: entries, subjects: [], now: tomorrow, calendar: cal).streak == 3, "bugün henüz çalışılmadı, seri sürüyor")
        let later = cal.date(byAdding: .day, value: 2, to: now)!
        #expect(StudySummary(entries: entries, subjects: [], now: later, calendar: cal).streak == 0)
    }

    @Test func formats() {
        #expect(DurationFormat.seconds(72) == "1 dk 12 sn")
        #expect(DurationFormat.seconds(45) == "45 sn")
        #expect(DurationFormat.seconds(120) == "2 dk")
        #expect(DurationFormat.clock(1499.2) == "25:00")
        #expect(DurationFormat.clock(1499) == "24:59")
        #expect(DurationFormat.clock(3725) == "1:02:05")
        #expect(DurationFormat.clock(-3) == "00:00")
    }
}
