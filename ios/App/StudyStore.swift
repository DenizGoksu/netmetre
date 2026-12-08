import Foundation
import SwiftData
import UserNotifications
import NetmetreCore

/// Çalış sekmesinin durumu. Sayaçlar UserDefaults'ta saklanır: uygulama kapansa da kaldığı yerden sürer.
/// Biten odak turları ve testler SwiftData'ya çalışma kaydı olarak yazılır.
@Observable @MainActor
final class StudyStore {
    enum Mode: String { case pomodoro, test }

    var mode: Mode { didSet { defaults.set(mode.rawValue, forKey: "calisMod") } }
    var subject: String? { didSet { defaults.set(subject, forKey: "calisDers") } }
    /// Hazır süre yerine "Özel" seçildi mi.
    var customDurations: Bool { didSet { defaults.set(customDurations, forKey: "ozelSure") } }
    private(set) var pomodoro: Pomodoro { didSet { persist(pomodoro, "pomodoro") } }
    private(set) var test: TimedTest? { didSet { persist(test, "sureliTest") } }
    /// Her biten odak turunda ve testte artar; ekran titreşimi buna bağlı.
    private(set) var completions = 0

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored var examID: String = ""

    init(context: ModelContext, defaults: UserDefaults = .standard) {
        self.context = context
        self.defaults = defaults
        mode = defaults.string(forKey: "calisMod").flatMap(Mode.init(rawValue:)) ?? .pomodoro
        subject = defaults.string(forKey: "calisDers")
        customDurations = defaults.bool(forKey: "ozelSure")
        pomodoro = Self.load("pomodoro", defaults) ?? Pomodoro()
        test = Self.load("sureliTest", defaults)
        #if DEBUG
        if defaults.bool(forKey: "sayacSifirla") {
            pomodoro = Pomodoro()
            test = nil
            mode = .pomodoro
        }
        #endif
    }

    var isRunning: Bool { pomodoro.clock.isRunning || test?.clock.isRunning == true }

    // MARK: Pomodoro

    func togglePomodoro(now: Date = .now) {
        if pomodoro.clock.isRunning {
            pomodoro.pause(at: now)
            Reminders.cancel(Reminders.focus, Reminders.rest)
        } else {
            Reminders.requestPermission()
            pomodoro.start(at: now)
            schedulePomodoroReminders()
        }
    }

    func configure(focus: Int, rest: Int) {
        pomodoro.configure(focus: focus, rest: rest)
        if pomodoro.clock.isRunning { schedulePomodoroReminders() }
    }

    func resetPomodoro(now: Date = .now) {
        let worked = pomodoro.reset(at: now)
        Reminders.cancel(Reminders.focus, Reminders.rest)
        // Yarım kalan odak da çalışmadır: bir dakikayı geçtiyse kaydedilir.
        if worked >= 60 { log(seconds: worked, questions: 0, kind: .focus, at: now) }
    }

    func skipRest() {
        pomodoro.skipRest()
        Reminders.cancel(Reminders.rest)
    }

    private func schedulePomodoroReminders() {
        guard let end = pomodoro.clock.endDate else { return }
        if pomodoro.phase == .focus {
            Reminders.schedule(Reminders.focus, at: end, title: "Odak turu bitti",
                               body: "\(pomodoro.restMinutes) dakika mola ver. Sayaç molayı kendisi başlattı.")
            Reminders.schedule(Reminders.rest, at: end.addingTimeInterval(Double(pomodoro.restMinutes) * 60),
                               title: "Mola bitti", body: "Hazırsan yeni odak turunu başlat.")
        } else {
            Reminders.schedule(Reminders.rest, at: end, title: "Mola bitti", body: "Hazırsan yeni odak turunu başlat.")
        }
    }

    // MARK: Süreli test

    func startTest(subject: String, questions: Int, paceSeconds: Int, minutes: Int, now: Date = .now) {
        Reminders.requestPermission()
        var t = TimedTest(subject: subject, questions: questions, paceSeconds: paceSeconds, minutes: minutes)
        t.start(at: now)
        test = t
        scheduleTestReminder()
    }

    func toggleTest(now: Date = .now) {
        guard var t = test, !t.isDone else { return }
        if t.clock.isRunning {
            t.pause(at: now)
            Reminders.cancel(Reminders.test)
        } else {
            t.start(at: now)
        }
        test = t
        if t.clock.isRunning { scheduleTestReminder() }
    }

    func finishTest(now: Date = .now) {
        test?.finish(at: now)
        Reminders.cancel(Reminders.test)
    }

    /// Bitirilen soru sayısıyla kaydeder ve kurulum ekranına döner.
    func saveTest(solved: Int) {
        guard let t = test else { return }
        log(seconds: Int(t.clock.accumulated), questions: solved, kind: .test, at: .now, subject: t.subject)
        test = nil
    }

    func discardTest() {
        test = nil
        Reminders.cancel(Reminders.test)
    }

    private func scheduleTestReminder() {
        guard let end = test?.clock.endDate else { return }
        Reminders.schedule(Reminders.test, at: end, title: "Test süresi doldu", body: "Kaç soru bitirdiğini gir, tempona bakalım.")
    }

    // MARK: Soru sayacı

    /// Bugünün sayacına ekler ya da çıkarır. Günün toplamı sıfırın altına inmez.
    func addQuestions(_ n: Int, subject: String, todayTotal: Int, now: Date = .now) {
        let start = Calendar.current.startOfDay(for: now)
        let counter = Calisma.Kind.counter.rawValue
        let exam = examID
        // Sınava göre de ayrılır: YKS ve KPSS'nin ikisinde de "Türkçe" var.
        let descriptor = FetchDescriptor<Calisma>(predicate: #Predicate {
            $0.date >= start && $0.subject == subject && $0.kindRaw == counter && $0.examID == exam
        })
        let entry = (try? context.fetch(descriptor))?.first ?? {
            let e = Calisma(date: now, examID: examID, subject: subject, kind: .counter)
            context.insert(e)
            return e
        }()
        let others = todayTotal - entry.questions
        entry.questions = max(entry.questions + n, -others)
        entry.date = now
        try? context.save()
    }

    // MARK: Zaman

    /// Saniyede bir ve uygulamaya dönülünce çağrılır: süresi dolan fazları kaydeder.
    func tick(now: Date = .now) {
        if pomodoro.clock.isRunning {
            var p = pomodoro
            let finished = p.advance(at: now)
            if !finished.isEmpty {
                pomodoro = p
                for f in finished where f.phase == .focus {
                    log(seconds: f.seconds, questions: 0, kind: .focus, at: f.at)
                }
                completions += 1
            }
        }
        if let t = test, t.clock.isRunning, t.clock.isFinished(at: now) {
            test?.finish(at: t.clock.endDate ?? now)
            completions += 1
        }
    }

    private func log(seconds: Int, questions: Int, kind: Calisma.Kind, at date: Date, subject: String? = nil) {
        guard let name = subject ?? self.subject else { return }
        context.insert(Calisma(date: date, examID: examID, subject: name, seconds: seconds, questions: questions, kind: kind))
        try? context.save()
    }

    // MARK: Saklama

    private func persist<T: Encodable>(_ value: T?, _ key: String) {
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    private static func load<T: Decodable>(_ key: String, _ defaults: UserDefaults) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}

/// Yerel bildirimler: sayaç bitince haber verir. Sunucu yok, hepsi cihazda kurulur.
enum Reminders {
    static let focus = "odak-bitti", rest = "mola-bitti", test = "test-bitti"

    static func requestPermission() {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "bildirimSorma") { return }
        #endif
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func schedule(_ id: String, at date: Date, title: String, body: String) {
        let interval = date.timeIntervalSinceNow
        guard interval > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false))
        UNUserNotificationCenter.current().add(request)
    }

    static func cancel(_ ids: String...) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}

/// Uygulama açıkken de bildirim görünsün ve ses çıksın.
final class ReminderPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderPresenter()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
