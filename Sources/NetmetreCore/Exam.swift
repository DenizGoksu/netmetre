import Foundation

/// Bir sınavın tanımı. Uygulamadaki bütün ekranlar (deneme girişi, grafikler, ders listeleri)
/// sabit kod yerine bu tanımdan üretilir; yeni bir sınav eklemek data/exams.json'a bir kayıt eklemektir.
public struct Exam: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let fullName: String
    /// Sınavı yapan kurum: ÖSYM ya da MEB.
    public let authority: String
    /// Sınavın (ilk oturumunun) başlangıcı.
    public let date: Date
    /// Tarih resmî kaynaklarda kesinleşmediyse false; arayüz bunu "tahmini" diye gösterir.
    public let dateConfirmed: Bool
    /// Kaç yanlışın bir doğruyu götürdüğü. 0: yanlışlar doğruyu götürmez (ör. YDS).
    public let wrongPerCorrect: Int
    /// Tempo önerisinin dayandığı resmî süre, kullanıcıya gösterilmek üzere.
    public let paceNote: String
    /// Alanlar (ör. YKS'de Sayısal, Eşit Ağırlık). Alanı olmayan sınavlarda boş.
    public let tracks: [Track]
    public let parts: [Part]

    public var scoring: NetRule { NetRule(wrongPerCorrect: wrongPerCorrect) }

    /// Seçilen alanın girdiği bölümler. Alanı olmayan sınavda bütün bölümler.
    public func parts(for trackID: String?) -> [Part] {
        guard !tracks.isEmpty else { return parts }
        let track = tracks.first { $0.id == trackID } ?? tracks[0]
        return track.parts.compactMap { pid in parts.first { $0.id == pid } }
    }

    /// Seçilen alanda çalışılan dersler, tekrarsız ve sınavdaki sırasıyla (pomodoro ve soru sayacı için).
    public func subjects(for trackID: String?) -> [Subject] {
        var seen = Set<String>()
        return parts(for: trackID).flatMap(\.subjects).filter { seen.insert($0.name).inserted }
    }

    public struct Track: Codable, Identifiable, Hashable, Sendable {
        public let id: String
        public let name: String
        /// Bu alanın girdiği bölümlerin kimlikleri, sırasıyla.
        public let parts: [String]
    }

    /// Bir oturum ya da test (ör. TYT, AYT).
    public struct Part: Codable, Identifiable, Hashable, Sendable {
        public let id: String
        public let name: String
        public let minutes: Int
        public let subjects: [Subject]

        public var questionCount: Int { subjects.reduce(0) { $0 + $1.questions } }
    }

    public struct Subject: Codable, Hashable, Sendable {
        public let name: String
        public let questions: Int
        /// Soru başına önerilen süre. Resmî toplam süre derslere zorluğa göre dağıtılarak bulunmuş bir öneridir.
        public let paceSeconds: Int
    }
}

/// Uygulamayla gelen sınav listesi. İleride aynı biçimdeki güncel dosya uzaktan da okunabilir.
public struct ExamCatalog: Codable, Sendable {
    public let version: Int
    public let updated: String
    public let exams: [Exam]

    public func exam(id: String) -> Exam? { exams.first { $0.id == id } }

    public static func decode(_ data: Data) throws -> ExamCatalog {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ExamCatalog.self, from: data)
    }

    /// Paketle gelen exams.json.
    public static func bundled() throws -> ExamCatalog {
        guard let url = Bundle.module.url(forResource: "exams", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try decode(Data(contentsOf: url))
    }
}
