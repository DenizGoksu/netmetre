import SwiftUI
import NetmetreCore

/// Bir dersin denemeler boyunca neti: grafik, özet ve kısa yorum.
struct SubjectDetailView: View {
    let subject: String
    let partName: String
    let attempts: [Deneme]

    var body: some View {
        let color = Theme.subject(subject)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let stats = SubjectStats(subject: subject, attempts: attempts) {
                    HStack(spacing: 12) {
                        SubjectDot(subject: subject, size: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(subject).font(.screenTitle).accessibilityAddTraits(.isHeader)
                            Text("\(partName), \(stats.questions) soru").font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                        }
                    }
                    .padding(.horizontal, 4)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Net gelişimi").font(.headline)
                        NetBars(attempts: attempts, color: color, height: 150) { $0.net(of: subject) }
                    }
                    .surface()

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 16) {
                        Stat(label: "Son net", value: NetFormat.string(stats.last))
                        Stat(label: "Ortalama", value: NetFormat.string(stats.average))
                        Stat(label: "En iyi", value: NetFormat.string(stats.best))
                        Stat(label: "Başarı oranı", value: "%\(Int((stats.successRate * 100).rounded()))")
                    }
                    .surface()

                    if let change = stats.recentChange {
                        NoteLine(text: change >= 0
                                 ? "Son denemelerde \(NetFormat.signed(change)) net ilerledin. Böyle devam."
                                 : "Son denemelerde \(NetFormat.string(change)) net geriledin. Bu derse bu hafta biraz daha zaman ayırabilirsin.",
                                 color: color)
                    }
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

private struct Stat: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
            Text(value).font(.big(38))
        }
        .accessibilityElement(children: .combine)
    }
}
