import SwiftUI
import NetmetreCore

/// İlk açılış: sınav (ve YKS'de alan) seçimi, ardından hedefler. Ayarlar'dan sınav değiştirirken de açılır.
struct OnboardingView: View {
    @Environment(AppState.self) private var state
    @State private var step = Step.exam
    /// Açılıştaki seçim; değişmediyse kullanıcının hedef neti korunur.
    @State private var initialSelection: [String?] = []

    enum Step { case exam, goals }

    var body: some View {
        Group {
            switch step {
            case .exam: examStep
            case .goals: goalsStep
            }
        }
        .background(Theme.background)
        .onAppear { initialSelection = [state.examID, state.trackID] }
    }

    private var examStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                StepHeader(step: "1 / 2", title: "Hangi sınava hazırlanıyorsun?",
                           text: "Ekranlar bu sınavın derslerine göre düzenlenir. Sonra değiştirebilirsin.")

                VStack(spacing: 0) {
                    ForEach(Array(state.catalog.exams.enumerated()), id: \.element.id) { index, exam in
                        if index > 0 { Theme.hairline.frame(height: 1) }
                        ExamRow(exam: exam, date: state.upcomingDate(for: exam), isSelected: state.examID == exam.id) { state.select(exam: exam) }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 4)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                if let exam = state.exam, !exam.tracks.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Alanın").font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                        HStack(spacing: 8) {
                            ForEach(exam.tracks) { track in
                                Pill(title: track.name, isSelected: state.trackID == track.id) { state.trackID = track.id }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                Button("Devam et") {
                    if state.targetNet == 0 || initialSelection != [state.examID, state.trackID] {
                        state.suggestTargetNet()
                    } else {
                        state.adjustTargetNet(by: 0)
                    }
                    withAnimation { step = .goals }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(state.exam == nil)

                Text("Hesap açman gerekmez. Sınav tarihleri ÖSYM ve MEB takvimine göre kendiliğinden güncellenir.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Theme.background)
        }
    }

    private var goalsStep: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                StepHeader(step: "2 / 2", title: "Hedeflerini belirle",
                           text: "Ana sayfada hedefe ne kadar yaklaştığını göreceksin.")
                GoalCards()
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 10) {
                Button("Geri") { withAnimation { step = .exam } }
                    .buttonStyle(SecondaryButtonStyle())
                    .frame(width: 110)
                Button("Başla") { state.isOnboarded = true }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Theme.background)
        }
    }
}

private struct StepHeader: View {
    let step: String
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(step).font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                .accessibilityLabel("Adım \(step)")
            Text(title).font(.screenTitle).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(text).font(.body).foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ExamRow: View {
    let exam: Exam
    let date: ExamDate
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(exam.name).font(.big(30)).foregroundStyle(Theme.ink)
                    .frame(minWidth: 74, alignment: .leading)
                Text(DateText.exam(date)).font(.footnote).foregroundStyle(Theme.muted)
                Spacer(minLength: 8)
                OptikBubble(filled: isSelected, size: 24)
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(exam.name), \(exam.fullName), \(DateText.exam(date))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Günlük çalışma ve hedef net kartları. Kurulumda ve Ayarlar'da aynı.
struct GoalCards: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(spacing: 14) {
            GoalCard(title: "Günlük çalışma hedefi", value: DurationFormat.minutes(state.dailyGoal),
                     hint: "Yarım saatlik adımlarla", noun: "Hedefi") { state.adjustDailyGoal(by: $0 * 30) }
            if let part = state.primaryPart {
                GoalCard(title: "\(part.name) hedef netin", value: "\(state.targetNet)",
                         hint: "Toplam \(part.questionCount) soru üzerinden", noun: "Hedef neti") { state.adjustTargetNet(by: $0 * 5) }
            }
        }
    }
}

private struct GoalCard: View {
    let title: String
    let value: String
    let hint: String
    let noun: String
    let change: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(Theme.ink)
            HStack {
                RoundButton(symbol: "minus", label: "\(noun) azalt") { change(-1) }
                Spacer()
                Text(value).font(.big(44)).monospacedDigit().foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: value)
                Spacer()
                RoundButton(symbol: "plus", label: "\(noun) artır") { change(1) }
            }
            Text(hint).font(.footnote).foregroundStyle(Theme.muted).frame(maxWidth: .infinity)
        }
        .surface()
        .accessibilityElement(children: .contain)
    }
}
