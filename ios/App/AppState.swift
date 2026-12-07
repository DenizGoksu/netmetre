import Foundation
import Observation
import NetmetreCore

/// Kullanıcının seçimleri ve sınav listesi. Seçimler cihazda (UserDefaults) saklanır; hiçbir yere gönderilmez.
@Observable
@MainActor
final class AppState {
    let catalog: ExamCatalog
    @ObservationIgnored private let defaults: UserDefaults

    var examID: String? { didSet { defaults.set(examID, forKey: Keys.exam) } }
    var trackID: String? { didSet { defaults.set(trackID, forKey: Keys.track) } }
    /// Günlük çalışma hedefi, dakika.
    var dailyGoal: Int { didSet { defaults.set(dailyGoal, forKey: Keys.dailyGoal) } }
    /// İlk bölümün (ör. TYT) toplam neti için hedef.
    var targetNet: Int { didSet { defaults.set(targetNet, forKey: Keys.targetNet) } }
    var isOnboarded: Bool { didSet { defaults.set(isOnboarded, forKey: Keys.onboarded) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Paketle gelen dosyanın okunabildiğini çekirdek paketin testleri denetliyor.
        catalog = try! ExamCatalog.bundled()
        examID = defaults.string(forKey: Keys.exam)
        trackID = defaults.string(forKey: Keys.track)
        dailyGoal = defaults.object(forKey: Keys.dailyGoal) as? Int ?? 240
        targetNet = defaults.object(forKey: Keys.targetNet) as? Int ?? 0
        isOnboarded = defaults.bool(forKey: Keys.onboarded) && defaults.string(forKey: Keys.exam) != nil
    }

    var exam: Exam? { examID.flatMap(catalog.exam(id:)) }
    var parts: [Exam.Part] { exam?.parts(for: trackID) ?? [] }
    var primaryPart: Exam.Part? { parts.first }
    var track: Exam.Track? { exam?.tracks.first { $0.id == trackID } }

    /// Başlıkta görünen ad: "YKS Sayısal", "KPSS Lisans", "LGS".
    var examTitle: String {
        guard let exam else { return "" }
        if let track { return "\(exam.name) \(track.name)" }
        return exam.id == "kpss" ? "KPSS Lisans" : exam.name
    }

    /// Sınavı seçer; alanlı sınavda geçerli bir alan yoksa ilk alanı seçer.
    func select(exam: Exam) {
        examID = exam.id
        if exam.tracks.isEmpty {
            trackID = nil
        } else if !exam.tracks.contains(where: { $0.id == trackID }) {
            trackID = exam.tracks[0].id
        }
    }

    /// Hedef net için makul bir başlangıç: ilk bölümün %60'ı, 5'e yuvarlanmış.
    func suggestTargetNet() {
        guard let total = primaryPart?.questionCount else { return }
        targetNet = min(total, max(5, Int((Double(total) * 0.6 / 5).rounded()) * 5))
    }

    func adjustTargetNet(by delta: Int) {
        guard let total = primaryPart?.questionCount else { return }
        targetNet = min(max(5, targetNet + delta), total)
    }

    func adjustDailyGoal(by delta: Int) {
        dailyGoal = min(max(30, dailyGoal + delta), 720)
    }

    private enum Keys {
        static let exam = "sinav"
        static let track = "alan"
        static let dailyGoal = "gunlukHedef"
        static let targetNet = "hedefNet"
        static let onboarded = "kurulumTamam"
    }
}

enum DateText {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.timeZone = TimeZone(identifier: "Europe/Istanbul")
        f.dateFormat = "d MMMM yyyy"
        return f
    }()

    static func long(_ date: Date) -> String { formatter.string(from: date) }

    /// "19 Haziran 2027", tarih kesinleşmediyse "12 Eylül 2027, tahmini".
    static func exam(_ exam: Exam) -> String {
        long(exam.date) + (exam.dateConfirmed ? "" : ", tahmini")
    }
}
