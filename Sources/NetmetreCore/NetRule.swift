import Foundation

/// Net hesabı kuralı: net = doğru − yanlış ÷ n. n = 0 ise yanlışlar doğruyu götürmez.
public struct NetRule: Hashable, Sendable {
    public let wrongPerCorrect: Int

    public init(wrongPerCorrect: Int) { self.wrongPerCorrect = wrongPerCorrect }

    public func net(correct: Int, wrong: Int) -> Double {
        guard wrongPerCorrect > 0 else { return Double(correct) }
        return Double(correct) - Double(wrong) / Double(wrongPerCorrect)
    }

    /// Kullanıcıya gösterilecek kısa açıklama.
    public var explanation: String {
        wrongPerCorrect > 0
            ? "\(wrongPerCorrect) yanlış 1 doğruyu götürür."
            : "Bu sınavda yanlışlar doğruyu götürmez."
    }
}

/// Bir denemede bir dersin sonucu. Denemeyle birlikte saklanır (Codable).
public struct SubjectScore: Codable, Hashable, Sendable {
    public var subject: String
    public var questions: Int
    public var correct: Int
    public var wrong: Int

    public init(subject: String = "", questions: Int, correct: Int = 0, wrong: Int = 0) {
        self.subject = subject
        self.questions = questions
        self.correct = correct
        self.wrong = wrong
    }

    public var blank: Int { max(0, questions - correct - wrong) }
    /// Doğru + yanlış soru sayısını geçemez, ikisi de negatif olamaz.
    public var isValid: Bool { correct >= 0 && wrong >= 0 && correct + wrong <= questions }

    public func net(_ rule: NetRule) -> Double { rule.net(correct: correct, wrong: wrong) }
}

public enum NetFormat {
    /// Türkçe ondalık biçim: 78.25 → "78,25", 31.5 → "31,5", 40 → "40", −1.25 → "−1,25".
    public static func string(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        var text = String(format: "%.2f", abs(rounded)).replacingOccurrences(of: ".", with: ",")
        if text.hasSuffix(",00") { text.removeLast(3) } else if text.hasSuffix("0") { text.removeLast() }
        return (rounded < 0 ? "−" : "") + text
    }

    /// İşaretli: +3,25 / −1,5 / 0.
    public static func signed(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        return (rounded > 0 ? "+" : "") + string(rounded)
    }
}
