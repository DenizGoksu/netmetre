import Foundation

/// Duraklatılabilen geri sayım. Kaç saniye geçtiğini tarihlerden hesaplar:
/// uygulama arka plana atılsa ya da kapatılsa da süre doğru kalır.
public struct StudyClock: Codable, Equatable, Sendable {
    public private(set) var duration: TimeInterval
    public private(set) var startedAt: Date?
    public private(set) var accumulated: TimeInterval = 0

    public init(duration: TimeInterval) { self.duration = max(1, duration) }

    public var isRunning: Bool { startedAt != nil }
    /// Hiç başlatılmadıysa false. Süre ayarı yalnızca başlamamış sayaçta değişir.
    public var hasStarted: Bool { isRunning || accumulated > 0 }

    public func elapsed(at now: Date) -> TimeInterval {
        let running = startedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0
        return min(duration, accumulated + running)
    }

    public func remaining(at now: Date) -> TimeInterval { duration - elapsed(at: now) }
    public func isFinished(at now: Date) -> Bool { remaining(at: now) <= 0 }
    public func progress(at now: Date) -> Double { elapsed(at: now) / duration }

    /// Çalışıyorsa bitiş anı; bildirim bu ana kurulur.
    public var endDate: Date? { startedAt.map { $0.addingTimeInterval(duration - accumulated) } }

    public mutating func start(at now: Date) {
        guard startedAt == nil, !isFinished(at: now) else { return }
        startedAt = now
    }

    public mutating func pause(at now: Date) {
        accumulated = elapsed(at: now)
        startedAt = nil
    }
}

/// Odak ve mola döngüsü. Odak bitince mola, bittiği andan itibaren kendiliğinden başlar;
/// mola bitince sayaç yeni odak için hazır bekler.
public struct Pomodoro: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable { case focus, rest }

    /// Biten bir faz: odak bittiyse çalışma süresi olarak kaydedilir.
    public struct Finished: Equatable, Sendable {
        public let phase: Phase
        public let seconds: Int
        public let at: Date
    }

    public static let focusRange = 5...120
    public static let restRange = 1...30

    public private(set) var focusMinutes: Int
    public private(set) var restMinutes: Int
    public private(set) var phase: Phase = .focus
    public private(set) var clock: StudyClock

    public init(focusMinutes: Int = 25, restMinutes: Int = 5) {
        self.focusMinutes = focusMinutes.clamped(to: Self.focusRange)
        self.restMinutes = restMinutes.clamped(to: Self.restRange)
        clock = StudyClock(duration: Double(self.focusMinutes) * 60)
    }

    private func minutes(_ phase: Phase) -> Int { phase == .focus ? focusMinutes : restMinutes }

    /// Süreleri değiştirir. Başlamamış sayaç hemen yeni süreye geçer; çalışan sayaç bir sonraki fazdan itibaren.
    public mutating func configure(focus: Int, rest: Int) {
        focusMinutes = focus.clamped(to: Self.focusRange)
        restMinutes = rest.clamped(to: Self.restRange)
        if !clock.hasStarted { clock = StudyClock(duration: Double(minutes(phase)) * 60) }
    }

    public mutating func start(at now: Date) { clock.start(at: now) }
    public mutating func pause(at now: Date) { clock.pause(at: now) }

    /// Süresi dolan fazları ilerletir ve bitenleri döndürür. Uygulamaya geri dönüldüğünde de çağrılır.
    public mutating func advance(at now: Date) -> [Finished] {
        var done: [Finished] = []
        while clock.hasStarted, clock.isFinished(at: now) {
            let endedAt = clock.endDate ?? now
            done.append(Finished(phase: phase, seconds: Int(clock.duration), at: endedAt))
            if phase == .focus {
                phase = .rest
                clock = StudyClock(duration: Double(restMinutes) * 60)
                clock.start(at: endedAt)
            } else {
                phase = .focus
                clock = StudyClock(duration: Double(focusMinutes) * 60)
            }
        }
        return done
    }

    /// Molayı bitirip yeni odağa hazırlanır.
    public mutating func skipRest() {
        guard phase == .rest else { return }
        phase = .focus
        clock = StudyClock(duration: Double(focusMinutes) * 60)
    }

    /// Başa döner. Yarım kalan odakta çalışılan saniyeyi döndürür (kaydetmek için), molada 0.
    @discardableResult
    public mutating func reset(at now: Date) -> Int {
        let worked = phase == .focus ? Int(clock.elapsed(at: now)) : 0
        phase = .focus
        clock = StudyClock(duration: Double(focusMinutes) * 60)
        return worked
    }
}

/// Süreli soru çözme: soru sayısı ve süre seçilir, tempo izlenir.
public struct TimedTest: Codable, Equatable, Sendable {
    public let subject: String
    public let questions: Int
    public let paceSeconds: Int
    public private(set) var clock: StudyClock
    public private(set) var isDone = false

    public init(subject: String, questions: Int, paceSeconds: Int, minutes: Int) {
        self.subject = subject
        self.questions = questions
        self.paceSeconds = paceSeconds
        clock = StudyClock(duration: Double(max(1, minutes)) * 60)
    }

    public var suggestedMinutes: Int { Pace.suggestedMinutes(questions: questions, paceSeconds: paceSeconds) }

    public func expectedQuestion(at now: Date) -> Int {
        Pace.expectedQuestion(elapsedSeconds: Int(clock.elapsed(at: now)), paceSeconds: paceSeconds, questions: questions)
    }

    public mutating func start(at now: Date) { clock.start(at: now) }
    public mutating func pause(at now: Date) { clock.pause(at: now) }

    public mutating func finish(at now: Date) {
        clock.pause(at: now)
        isDone = true
    }

    /// Bitince: geçen süre ve bitirilen soruya göre tempo.
    public func result(solved: Int) -> PaceResult {
        PaceResult(elapsedSeconds: Int(clock.accumulated), solved: solved, paceSeconds: paceSeconds)
    }
}

public struct PaceResult: Equatable, Sendable {
    public let elapsedSeconds: Int
    public let solved: Int
    public let paceSeconds: Int

    /// Soru başına geçen saniye; hiç soru bitmediyse nil.
    public var perQuestion: Int? { solved > 0 ? Int((Double(elapsedSeconds) / Double(solved)).rounded()) : nil }
    public var isOnPace: Bool { perQuestion.map { $0 <= paceSeconds } ?? false }
}

/// Bir çalışma kaydı: odak süresi, süreli test ya da elle sayılan sorular.
public protocol StudyEntry {
    var date: Date { get }
    var subject: String { get }
    var seconds: Int { get }
    var questions: Int { get }
}

/// Bugün, bu hafta ve çalışma serisi.
public struct StudySummary: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public let subject: String
        public let seconds: Int
        public let questions: Int
    }

    public let todaySeconds: Int
    public let todayQuestions: [String: Int]
    public let weekSeconds: Int
    public let weekQuestions: Int
    /// Bu haftanın ders ders toplamı, `subjects` sırasıyla; hiç çalışılmayan ders yok.
    public let week: [Row]
    /// Üst üste çalışılan gün. Bugün henüz çalışılmadıysa dünden geriye sayılır, seri bozulmaz.
    public let streak: Int

    public init<E: StudyEntry>(entries: [E], subjects: [String], now: Date, calendar: Calendar) {
        let today = calendar.startOfDay(for: now)
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? today
        let todays = entries.filter { calendar.isDate($0.date, inSameDayAs: now) }
        let weeks = entries.filter { $0.date >= weekStart && $0.date <= now.addingTimeInterval(1) }

        todaySeconds = todays.reduce(0) { $0 + $1.seconds }
        todayQuestions = todays.reduce(into: [:]) { $0[$1.subject, default: 0] += $1.questions }
        weekSeconds = weeks.reduce(0) { $0 + $1.seconds }
        weekQuestions = weeks.reduce(0) { $0 + $1.questions }
        week = subjects.compactMap { subject in
            let rows = weeks.filter { $0.subject == subject }
            let row = Row(subject: subject, seconds: rows.reduce(0) { $0 + $1.seconds }, questions: rows.reduce(0) { $0 + $1.questions })
            return row.seconds > 0 || row.questions > 0 ? row : nil
        }

        let activeDays = Set(entries.filter { $0.seconds > 0 || $0.questions > 0 }.map { calendar.startOfDay(for: $0.date) })
        var day = activeDays.contains(today) ? today : calendar.date(byAdding: .day, value: -1, to: today)!
        var count = 0
        while activeDays.contains(day) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        streak = count
    }

    public var todayQuestionTotal: Int { todayQuestions.values.reduce(0, +) }
}

extension DurationFormat {
    /// 72 → "1 dk 12 sn", 45 → "45 sn".
    public static func seconds(_ total: Int) -> String {
        let total = max(0, total)
        if total < 60 { return "\(total) sn" }
        let rest = total % 60
        return "\(total / 60) dk" + (rest > 0 ? " \(rest) sn" : "")
    }

    /// Sayaç gösterimi: 1499 → "24:59", 3725 → "1:02:05". Kalan süre yukarı yuvarlanır, 0'a ancak bitince iner.
    public static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.up)))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
