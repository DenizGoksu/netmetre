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

    /// İndirilen liste ancak aynı biçimdeyse, daha yeniyse, bilinen sınavların ve bölümlerin hepsini içeriyorsa
    /// ve içindeki değerler akla yatkınsa kullanılır. Dosya bozulsa ya da repo ele geçirilse bile
    /// uygulama saçma değerlerle çalışmaz, eski kayıtlar görünmez olmaz ve sonraki güncellemeler kilitlenmez.
    public func shouldBeReplaced(by other: ExamCatalog, now: Date = .now) -> Bool {
        guard other.version == Self.schemaVersion, other.updated > updated, other.isSane(now: now) else { return false }
        return exams.allSatisfy { mine in
            guard let theirs = other.exam(id: mine.id) else { return false }
            return Set(mine.parts.map(\.id)).isSubset(of: Set(theirs.parts.map(\.id)))
        }
    }

    /// Değerler makul aralıkta mı: soru sayıları, süreler, tarihler, alanların gösterdiği bölümler.
    public func isSane(now: Date = .now) -> Bool {
        let day: TimeInterval = 86_400
        guard let updatedDate = Self.parseUpdated(updated), updatedDate <= now + 2 * day,
              !exams.isEmpty, exams.count <= 50, Set(exams.map(\.id)).count == exams.count else { return false }
        let earliest = Date(timeIntervalSince1970: 1_577_836_800) // 2020-01-01
        func text(_ s: String, max: Int = 120) -> Bool { !s.isEmpty && s.count <= max }
        return exams.allSatisfy { exam in
            let partIDs = Set(exam.parts.map(\.id))
            return text(exam.id, max: 20) && text(exam.name, max: 40) && text(exam.fullName) && text(exam.authority, max: 20)
                && exam.paceNote.count <= 300
                && (0...10).contains(exam.wrongPerCorrect)
                && exam.date >= earliest && exam.date <= now + 3 * 365 * day
                && !exam.parts.isEmpty && exam.parts.count <= 10 && partIDs.count == exam.parts.count
                && exam.parts.allSatisfy { part in
                    text(part.id, max: 20) && text(part.name, max: 40) && (1...600).contains(part.minutes)
                        && (1...20).contains(part.subjects.count)
                        && part.subjects.allSatisfy { text($0.name, max: 40) && (1...200).contains($0.questions) && (5...900).contains($0.paceSeconds) }
                }
                && exam.tracks.count <= 10
                && exam.tracks.allSatisfy { track in
                    text(track.id, max: 20) && text(track.name, max: 40) && !track.parts.isEmpty && track.parts.allSatisfy(partIDs.contains)
                }
        }
    }

    /// "2026-12-07T12:03:28Z" (betiğin yazdığı) ya da "2026-12-07".
    static func parseUpdated(_ text: String) -> Date? {
        ISO8601DateFormatter().date(from: text) ?? dayFormatter.date(from: text)
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Europe/Istanbul")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
}
