import SwiftUI
import NetmetreCore

struct SettingsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Ayarlar").font(.screenTitle).foregroundStyle(Theme.ink).padding(.horizontal, 4)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sınavın").font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                        Text(state.examTitle).font(.system(size: 17, weight: .heavy)).foregroundStyle(Theme.ink)
                    }
                    Spacer()
                    Pill(title: "Değiştir", isSelected: false) { state.isOnboarded = false }
                }
                .surface(padding: 16)

                if let exam = state.exam {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(exam.fullName).font(.subheadline.weight(.semibold))
                        Text("\(exam.scoring.explanation) Tarihi \(exam.authority) takvimine göre: \(DateText.exam(exam)).")
                            .font(.footnote).foregroundStyle(Theme.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 4)
                }

                SectionLabel("Hedefler")
                GoalCards()

                SectionLabel("Verilerin")
                Text("Verilerin sadece bu telefonda durur. Hiçbir veri toplamıyoruz, hesap açman gerekmez. iCloud yedeği sonraki sürümde geliyor.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .surface(padding: 16)
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
    }
}

private struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 4)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}
