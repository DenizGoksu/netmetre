import Foundation
import Observation
import NetmetreCore

/// Kullanıcının seçimleri ve sınav listesi. Seçimler cihazda (UserDefaults) saklanır ve iCloud anahtar-değer
/// deposuyla kullanıcının diğer cihazlarına taşınır: yeni telefonda sınav ve hedefler yeniden sorulmaz.
@Observable
@MainActor
final class AppState {
    /// Paketle gelen ya da internetten indirilmiş daha yeni sınav listesi.
    private(set) var catalog: ExamCatalog
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cloud = NSUbiquitousKeyValueStore.default

    var examID: String? { didSet { save(examID, Keys.exam) } }
    var trackID: String? { didSet { save(trackID, Keys.track) } }
    /// Günlük çalışma hedefi, dakika.
    var dailyGoal: Int { didSet { save(dailyGoal, Keys.dailyGoal) } }
    /// İlk bölümün (ör. TYT) toplam neti için hedef.
    var targetNet: Int { didSet { save(targetNet, Keys.targetNet) } }
    var isOnboarded: Bool { didSet { save(isOnboarded, Keys.onboarded) } }
    /// Kullanıcının kendi ayarladığı sınav tarihleri: sınav kimliği → 1970'ten beri saniye.
    private var customDates: [String: Double] { didSet { save(customDates, Keys.customDates) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Paketle gelen dosyanın okunabildiğini çekirdek paketin testleri denetliyor.
        let bundled = try! ExamCatalog.bundled()
        if let cached = CatalogCache.load(), bundled.shouldBeReplaced(by: cached) {
            catalog = cached
        } else {
            catalog = bundled
        }
        customDates = defaults.dictionary(forKey: Keys.customDates) as? [String: Double] ?? [:]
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

    /// Geri sayımın hedefi: kullanıcının tarihi, listedeki tarih ya da sınav geçtiyse gelecek yılın tahmini.
    func upcomingDate(for exam: Exam, now: Date = .now) -> ExamDate {
        exam.upcomingDate(now: now, custom: customDates[exam.id].map(Date.init(timeIntervalSince1970:)))
    }

    /// nil verilirse kurumun tarihine döner.
    func setCustomDate(_ date: Date?, for exam: Exam) {
        customDates[exam.id] = date?.timeIntervalSince1970
    }

    /// Sınav tarihlerinin güncel listesini repodaki herkese açık dosyadan indirir. Kişisel bilgi gönderilmez.
    /// Çevrimdışıysa ya da dosya bozuksa sessizce eldeki listeyle devam edilir.
    func refreshCatalog() async {
        let now = Date.now.timeIntervalSince1970
        guard now - defaults.double(forKey: Keys.lastCatalogCheck) > 6 * 3_600 else { return }
        let request = URLRequest(url: ExamCatalog.remoteURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              data.count < 512 * 1024,
              let remote = try? ExamCatalog.decode(data) else { return }
        defaults.set(now, forKey: Keys.lastCatalogCheck)
        if catalog.shouldBeReplaced(by: remote), (try? CatalogCache.save(data)) != nil {
            catalog = remote
        }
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

    // MARK: iCloud'la taşınan seçimler

    private func save(_ value: Any?, _ key: String) {
        defaults.set(value, forKey: key)
        if let value { cloud.set(value, forKey: key) } else { cloud.removeObject(forKey: key) }
    }

    /// Açılışta çağrılır. Bu telefonda henüz seçim yoksa (yeni telefon ya da yeniden kurulum) iCloud'dakini alır;
    /// sonra diğer cihazlardaki değişiklikleri dinler.
    func startCloudSync() {
        cloud.synchronize()
        if examID == nil { applyCloudValues() }
        NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                               object: cloud, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.applyCloudValues() }
        }
    }

    private func applyCloudValues() {
        guard let exam = cloud.string(forKey: Keys.exam), catalog.exam(id: exam) != nil else { return }
        if examID != exam { examID = exam }
        let track = cloud.string(forKey: Keys.track)
        if trackID != track { trackID = track }
        // Başka cihazdan (belki başka sürümden) gelen değerler de buradaki sınırlara uyar.
        if let goal = (cloud.object(forKey: Keys.dailyGoal) as? NSNumber)?.intValue {
            let clamped = min(max(30, goal), 720)
            if clamped != dailyGoal { dailyGoal = clamped }
        }
        if let target = (cloud.object(forKey: Keys.targetNet) as? NSNumber)?.intValue {
            let clamped = min(max(0, target), primaryPart?.questionCount ?? 200)
            if clamped != targetNet { targetNet = clamped }
        }
        if let dates = cloud.dictionary(forKey: Keys.customDates) as? [String: Double], dates != customDates {
            customDates = dates.filter { catalog.exam(id: $0.key) != nil && $0.value > 1_577_836_800 && $0.value < 4_102_444_800 }
        }
        if cloud.bool(forKey: Keys.onboarded), !isOnboarded { isOnboarded = true }
    }

    private enum Keys {
        static let exam = "sinav"
        static let track = "alan"
        static let dailyGoal = "gunlukHedef"
        static let targetNet = "hedefNet"
        static let onboarded = "kurulumTamam"
        static let customDates = "ozelTarihler"
        static let lastCatalogCheck = "sonTarihKontrolu"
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

    /// "19 Haziran 2027", "12 Eylül 2027, tahmini", "20 Haziran 2027, senin tarihin".
    static func exam(_ date: ExamDate) -> String {
        switch date.kind {
        case .official: long(date.date)
        case .estimated: long(date.date) + ", tahmini"
        case .custom: long(date.date) + ", senin tarihin"
        }
    }
}

/// İndirilen sınav listesinin cihazdaki kopyası.
enum CatalogCache {
    static var url: URL { URL.applicationSupportDirectory.appending(path: "exams.json") }

    static func load() -> ExamCatalog? {
        (try? Data(contentsOf: url)).flatMap { try? ExamCatalog.decode($0) }
    }

    static func save(_ data: Data) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
