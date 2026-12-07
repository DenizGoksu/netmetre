import Foundation

/// Sınava kalan süre. Geçmiş bir tarih için sıfır döner, eksiye düşmez.
public struct Countdown: Hashable, Sendable {
    public let days: Int
    public let hours: Int
    public let minutes: Int

    public init(from now: Date, to target: Date) {
        let total = max(0, Int(target.timeIntervalSince(now)))
        days = total / 86_400
        hours = (total % 86_400) / 3_600
        minutes = (total % 3_600) / 60
    }

    public var isOver: Bool { days == 0 && hours == 0 && minutes == 0 }
}

/// Süreli soru çözme için tempo hesapları.
public enum Pace {
    /// Soru sayısı ve soru başı saniyeden önerilen süre, dakikaya yuvarlanmış (en az 1).
    public static func suggestedMinutes(questions: Int, paceSeconds: Int) -> Int {
        max(1, Int((Double(questions * paceSeconds) / 60).rounded()))
    }

    /// Önerilen tempoyla, geçen süreye göre kaçıncı soruda olunmalı (1'den başlar, soru sayısını geçmez).
    public static func expectedQuestion(elapsedSeconds: Int, paceSeconds: Int, questions: Int) -> Int {
        guard paceSeconds > 0, questions > 0 else { return 1 }
        return min(questions, elapsedSeconds / paceSeconds + 1)
    }
}

public enum DurationFormat {
    /// 85 → "1 sa 25 dk", 40 → "40 dk", 120 → "2 sa".
    public static func minutes(_ total: Int) -> String {
        let total = max(0, total)
        if total < 60 { return "\(total) dk" }
        let rest = total % 60
        return "\(total / 60) sa" + (rest > 0 ? " \(rest) dk" : "")
    }
}
