import Foundation

/// Geri sayımın hedeflediği tarih ve nereden geldiği.
public struct ExamDate: Hashable, Sendable {
    public enum Kind: Sendable {
        /// Kurumun açıkladığı tarih.
        case official
        /// Henüz açıklanmadı: listede tahmini olarak duruyor ya da geçen yılın tarihinden hesaplandı.
        case estimated
        /// Kullanıcı kendisi ayarladı.
        case custom
    }

    public let date: Date
    public let kind: Kind

    public init(date: Date, kind: Kind) {
        self.date = date
        self.kind = kind
    }
}

extension Exam {
    /// Sınav başladıktan sonra bu süre boyunca "sınav günü" gösterilir (YKS iki gün sürer).
    public static let gracePeriod: TimeInterval = 3 * 86_400
    /// Bir sonraki yılın tahmini: 52 hafta sonrası, yani yine aynı gün (sınavlar hafta sonu yapılır).
    public static let yearStep: TimeInterval = 364 * 86_400

    /// Geri sayımın göstereceği tarih. Listedeki tarih geçtiyse ve yenisi gelmediyse
    /// uygulama güncellenmeden bir sonraki yılın tahmini tarihine geçer.
    public func upcomingDate(now: Date, custom: Date? = nil) -> ExamDate {
        if let custom, now < custom + Self.gracePeriod {
            return ExamDate(date: custom, kind: .custom)
        }
        if now < date + Self.gracePeriod {
            return ExamDate(date: date, kind: dateConfirmed ? .official : .estimated)
        }
        var next = date
        while now >= next + Self.gracePeriod { next += Self.yearStep }
        return ExamDate(date: next, kind: .estimated)
    }
}

extension ExamCatalog {
    /// Uygulamanın okuyabildiği dosya biçimi. Biçim değişirse eski sürümler yeni dosyayı yok sayar.
    public static let schemaVersion = 1

    /// Tarihlerin güncel hâli. Sunucu yok: repodaki herkese açık dosya okunur.
    public static let remoteURL = URL(string: "https://raw.githubusercontent.com/DenizGoksu/netmetre/main/data/exams.json")!

    /// İndirilen liste ancak aynı biçimdeyse, daha yeniyse ve bilinen sınavların hepsini içeriyorsa kullanılır.
    public func shouldBeReplaced(by other: ExamCatalog) -> Bool {
        other.version == Self.schemaVersion
            && other.updated > updated
            && Set(exams.map(\.id)).isSubset(of: Set(other.exams.map(\.id)))
    }
}
