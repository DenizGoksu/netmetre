import Foundation
import SwiftData
import NetmetreCore

/// Kaydedilen bir deneme. Cihazda SwiftData ile saklanır.
/// Bütün alanların varsayılan değeri var: iCloud (CloudKit) eşitlemesi açıldığında model değişmeden çalışsın diye.
@Model
final class Deneme {
    var examID: String = ""
    /// Bölüm kimliği (ör. "tyt", "ayt-say"). Alan değişince başka bölümün denemeleri görünmez ama silinmez.
    var partID: String = ""
    var partName: String = ""
    var title: String = ""
    var date: Date = Date.now
    /// Kayıt anındaki net kuralı; sınav tanımı ileride değişse de eski netler aynı kalır.
    var wrongPerCorrect: Int = 4
    var scores: [SubjectScore] = []

    init(examID: String, part: Exam.Part, title: String, date: Date, rule: NetRule, scores: [SubjectScore]) {
        self.examID = examID
        self.partID = part.id
        self.partName = part.name
        self.title = title
        self.date = date
        self.wrongPerCorrect = rule.wrongPerCorrect
        self.scores = scores
    }

    /// Listede görünen ad: kullanıcının verdiği ad ya da "TYT denemesi".
    var displayTitle: String { title.isEmpty ? "\(partName) denemesi" : title }
}

extension Deneme: ScoredAttempt {
    var rule: NetRule { NetRule(wrongPerCorrect: wrongPerCorrect) }
}

extension Array where Element == Deneme {
    /// Seçili sınav ve bölümün denemeleri, eskiden yeniye.
    func of(exam: String?, part: String?) -> [Deneme] {
        filter { $0.examID == exam && $0.partID == part }.sorted { $0.date < $1.date }
    }
}

enum ShortDate {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateFormat = "d MMM"
        return f
    }()

    /// "7 Ara"
    static func string(_ date: Date) -> String { formatter.string(from: date) }
}

/// Bir çalışma kaydı: biten odak turu, süreli test ya da soru sayacına eklenen sorular.
@Model
final class Calisma {
    enum Kind: String { case focus = "odak", test, counter = "sayac" }

    var date: Date = Date.now
    var examID: String = ""
    var subject: String = ""
    var seconds: Int = 0
    /// Sayaç kaydında eksi olabilir: günün toplamından düşmek için. Günün toplamı sıfırın altına inmez.
    var questions: Int = 0
    var kindRaw: String = Kind.focus.rawValue

    init(date: Date, examID: String, subject: String, seconds: Int = 0, questions: Int = 0, kind: Kind) {
        self.date = date
        self.examID = examID
        self.subject = subject
        self.seconds = seconds
        self.questions = questions
        self.kindRaw = kind.rawValue
    }
}

extension Calisma: StudyEntry {}
