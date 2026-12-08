#if DEBUG
import Foundation
import SwiftData
import NetmetreCore

/// Yalnızca geliştirme sürümünde: ekran görüntüsü ve deneme için başlangıç argümanları.
///   -sekme denemeler     açılışta bu sekmeyi seçer (home, denemeler, calis, ayarlar)
///   -bildirimSorma YES  bildirim izni sorulmaz (ekran görüntüsü için)
///   -sayacSifirla YES  açılışta pomodoro ve süreli testi sıfırlar
///   -icloudSema YES    veri yapısını iCloud geliştirme ortamına yükler (simülatörde iCloud hesabı gerekir)
///   -yerel YES         iCloud'a bağlanmadan yalnızca yerel depo
///   -ornekVeri YES       hiç deneme yoksa seçili sınav için örnek denemeler ekler
enum DebugSupport {
    static var initialTab: String? { UserDefaults.standard.string(forKey: "sekme") }
    /// -ekran ekle  ya da  -ekran ders:Türkçe  Denemeler sekmesinde bu ekranı açar.
    static var initialScreen: String? { UserDefaults.standard.string(forKey: "ekran") }

    @MainActor
    static func seedIfRequested(state: AppState, container: ModelContainer) {
        guard UserDefaults.standard.bool(forKey: "ornekVeri"), let exam = state.exam else { return }
        let context = container.mainContext
        guard (try? context.fetchCount(FetchDescriptor<Deneme>())) == 0 else { return }
        for (partIndex, part) in state.parts.enumerated() {
            let count = partIndex == 0 ? 5 : 3
            for i in 0..<count {
                let scores = part.subjects.enumerated().map { j, subject -> SubjectScore in
                    let ratio = 0.4 + Double(i) * 0.06 + Double((j * 7 + i * 3) % 5 - 2) * 0.035
                    let correct = max(0, min(subject.questions, Int((Double(subject.questions) * ratio).rounded())))
                    let wrong = min(subject.questions - correct, Int((Double(subject.questions) * 0.13).rounded()))
                    return SubjectScore(subject: subject.name, questions: subject.questions, correct: correct, wrong: wrong)
                }
                let date = Date.now.addingTimeInterval(-Double((count - i) * 7 + partIndex * 2) * 86_400)
                context.insert(Deneme(examID: exam.id, part: part, title: i == count - 1 ? "Türkiye Geneli 3" : "",
                                      date: date, rule: exam.scoring, scores: scores))
            }
        }
        // Son dört günün çalışması: seri ve haftalık özet dolu görünsün.
        let subjects = state.parts.flatMap(\.subjects).map(\.name)
        for day in 0..<4 {
            for (k, name) in subjects.prefix(4).enumerated() where (day + k) % 3 != 2 {
                let date = Calendar.current.date(byAdding: .day, value: -day, to: .now)!.addingTimeInterval(-Double(k) * 3600)
                context.insert(Calisma(date: date, examID: exam.id, subject: name, seconds: (25 + k * 15) * 60, kind: .focus))
                context.insert(Calisma(date: date, examID: exam.id, subject: name, questions: 10 + k * 5, kind: .counter))
            }
        }
        try? context.save()
    }
}
#endif
