import Foundation

/// Net hesabı yapılabilen bir deneme. Uygulamadaki SwiftData modeli buna uyar; analizler modelden bağımsız test edilir.
public protocol ScoredAttempt {
    var date: Date { get }
    var scores: [SubjectScore] { get }
    var rule: NetRule { get }
}

extension ScoredAttempt {
    public var totalNet: Double { scores.reduce(0) { $0 + $1.net(rule) } }

    public func net(of subject: String) -> Double? {
        scores.first { $0.subject == subject }?.net(rule)
    }
}

/// Ana sayfadaki "gözüne çarpsın" cümlesinin içeriği.
public enum Insight: Equatable, Sendable {
    /// Son denemede en çok net kaybedilen ders.
    case drop(subject: String, change: Double)
    /// Hiçbir derste düşüş yoksa başarı oranı en düşük ders (0...1).
    case weakest(subject: String, rate: Double)
    case none

    /// `attempts` tarihe göre artan sırada.
    public static func make<A: ScoredAttempt>(from attempts: [A]) -> Insight {
        guard let latest = attempts.last else { return .none }
        if attempts.count >= 2 {
            let previous = attempts[attempts.count - 2]
            let changes = latest.scores.compactMap { score -> (String, Double)? in
                guard let before = previous.net(of: score.subject) else { return nil }
                return (score.subject, score.net(latest.rule) - before)
            }
            if let worst = changes.min(by: { $0.1 < $1.1 }), worst.1 < 0 {
                return .drop(subject: worst.0, change: worst.1)
            }
        }
        let rates = latest.scores.filter { $0.questions > 0 }.map { ($0.subject, $0.net(latest.rule) / Double($0.questions)) }
        guard attempts.count >= 2, let low = rates.min(by: { $0.1 < $1.1 }) else { return .none }
        return .weakest(subject: low.0, rate: low.1)
    }
}

/// Bir dersin denemeler boyunca özeti.
public struct SubjectStats: Equatable, Sendable {
    public let nets: [Double]
    public let questions: Int

    /// `attempts` tarihe göre artan sırada; dersin geçmediği denemeler atlanır.
    public init?<A: ScoredAttempt>(subject: String, attempts: [A]) {
        let pairs = attempts.compactMap { a in a.scores.first { $0.subject == subject }.map { ($0.net(a.rule), $0.questions) } }
        guard let last = pairs.last else { return nil }
        nets = pairs.map(\.0)
        questions = last.1
    }

    public var last: Double { nets.last ?? 0 }
    public var average: Double { nets.reduce(0, +) / Double(max(nets.count, 1)) }
    public var best: Double { nets.max() ?? 0 }
    /// Son netin soru sayısına oranı (0...1).
    public var successRate: Double { questions > 0 ? last / Double(questions) : 0 }
    /// Son üç denemedeki değişim: son net − iki deneme önceki net. Tek denemede nil.
    public var recentChange: Double? {
        guard nets.count >= 2 else { return nil }
        return last - nets[max(0, nets.count - 3)]
    }
}
