import SwiftUI
import SwiftData
import NetmetreCore

struct HomeView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \Deneme.date) private var all: [Deneme]
    @Query(sort: \Calisma.date) private var study: [Calisma]
    @State private var isAdding = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(state.examTitle)
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 4)

                if let exam = state.exam {
                    CountdownBlock(exam: exam, partName: exam.tracks.isEmpty ? nil : state.primaryPart?.name,
                                   date: { state.upcomingDate(for: exam, now: $0) })
                }

                let summary = StudySummary(entries: study.filter { $0.examID == state.examID }, subjects: [], now: .now, calendar: .current)
                TodayCard(studiedMinutes: summary.todaySeconds / 60, goalMinutes: state.dailyGoal,
                          questions: summary.todayQuestionTotal, streak: summary.streak)

                if let part = state.primaryPart {
                    let list = all.of(exam: state.examID, part: part.id)
                    NetCard(partName: part.name, attempts: list, target: state.targetNet, maxNet: part.questionCount)

                    if !list.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("\(part.name) gelişimi").font(.headline)
                                Spacer()
                                Text("son \(min(6, list.count)) deneme").font(.footnote).foregroundStyle(Theme.muted)
                            }
                            NetBars(attempts: list) { $0.totalNet }
                        }
                        .foregroundStyle(Theme.ink)
                        .surface()
                    }

                    if let text = insightText(Insight.make(from: list)) {
                        NoteLine(text: text)
                    }

                    Button("Deneme ekle") { isAdding = true }
                        .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .sheet(isPresented: $isAdding) {
            if let part = state.primaryPart { AddDenemeView(part: part) }
        }
    }

    private func insightText(_ insight: Insight) -> String? {
        switch insight {
        case let .drop(subject, change):
            "Son denemede en çok \(subject) düştü (\(NetFormat.string(change)) net). Bu hafta ona biraz daha zaman ayır."
        case let .weakest(subject, rate):
            "Hiçbir derste düşüş yok. En düşük başarı oranın \(subject) dersinde: %\(Int((rate * 100).rounded()))."
        case .none:
            nil
        }
    }
}

/// Sınava kalan gün, fosforlu kalemle vurgulanmış. Dakikada bir yenilenir.
private struct CountdownBlock: View {
    let exam: Exam
    let partName: String?
    let date: (Date) -> ExamDate

    var body: some View {
        TimelineView(.everyMinute) { context in
            let target = date(context.date)
            let left = Countdown(from: context.date, to: target.date)
            VStack(alignment: .leading, spacing: 6) {
                if left.isOver {
                    Text("Sınav günü geldi. Başarılar!")
                        .font(.big(44))
                        .foregroundStyle(Theme.ink)
                } else {
                    HStack(alignment: .bottom, spacing: 10) {
                        Text("\(left.days)")
                            .font(.big(132))
                            .monospacedDigit()
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 6)
                            .highlighted(from: 0.5, to: 0.82)
                            .padding(.leading, -6)
                            .padding(.bottom, -14)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("gün").font(.system(size: 24, weight: .heavy))
                            Text("\(left.hours) saat").font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.muted)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.bottom, 14)
                    }
                }
                Text((partName.map { "\($0), " } ?? "") + DateText.exam(target))
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(left.isOver ? "Sınav günü geldi"
                                : "\(exam.name) sınavına \(left.days) gün \(left.hours) saat kaldı, \(DateText.exam(target))")
        }
    }
}

/// Günlük hedef optik form daireleriyle: her daire 30 dakika.
private struct TodayCard: View {
    let studiedMinutes: Int
    let goalMinutes: Int
    let questions: Int
    let streak: Int

    private var note: String {
        var parts: [String] = []
        if streak >= 2 { parts.append("\(streak) gündür üst üste çalışıyorsun.") }
        if questions > 0 { parts.append("Bugün \(questions) soru çözdün.") }
        if studiedMinutes >= goalMinutes { parts.append("Günlük hedefin tamam.") }
        if parts.isEmpty { return "Her daire 30 dakika. Çalış sekmesinde sayaç başlatınca dolmaya başlar." }
        return parts.joined(separator: " ")
    }

    var body: some View {
        let slots = max(1, min(16, Int((Double(goalMinutes) / 30).rounded())))
        let filled = min(slots, studiedMinutes / 30)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Bugün").font(.headline)
                Spacer()
                (Text(DurationFormat.minutes(studiedMinutes)).fontWeight(.heavy).foregroundColor(Theme.ink)
                 + Text(" / \(DurationFormat.minutes(goalMinutes))").foregroundColor(Theme.muted))
                    .font(.subheadline)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(26), spacing: 7), count: 8), alignment: .leading, spacing: 7) {
                ForEach(0..<slots, id: \.self) { OptikBubble(filled: $0 < filled) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Günlük hedefin \(slots) dairesinden \(filled) tanesi dolu")
            Text(note)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
        }
        .foregroundStyle(Theme.ink)
        .surface()
    }
}

private struct NetCard: View {
    let partName: String
    let attempts: [Deneme]
    let target: Int
    let maxNet: Int

    private var lastNet: Double? { attempts.last?.totalNet }
    private var change: Double? {
        guard attempts.count >= 2, let lastNet else { return nil }
        return lastNet - attempts[attempts.count - 2].totalNet
    }

    private var note: String {
        guard target > 0 else {
            return lastNet == nil ? "İlk denemeni ekleyince netin bu cetvelde ilerler." : "Ayarlar'dan hedef net koyarsan kalan yolu burada görürsün."
        }
        guard let lastNet else { return "İlk denemeni ekleyince netin bu cetvelde ilerler. Hedefin \(target) net." }
        return lastNet >= Double(target)
            ? "Hedefine ulaştın. Ayarlar'dan yeni hedef koyabilirsin."
            : "Sarı bölüm hedefine kalan yol: \(NetFormat.string(Double(target) - lastNet)) net."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Son \(partName) netin").font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                    Spacer()
                    if let change {
                        Text("\(NetFormat.signed(change)) önceki denemeye göre")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(change > 0.001 ? Theme.good : change < -0.001 ? Theme.bad : Theme.muted)
                    } else if lastNet != nil {
                        Text("İlk denemen").font(.footnote.weight(.bold)).foregroundStyle(Theme.muted)
                    }
                }
                if let lastNet {
                    Text(NetFormat.string(lastNet)).font(.big(56)).foregroundStyle(Theme.ink)
                } else {
                    Text("Henüz deneme yok").font(.system(size: 22, weight: .heavy)).foregroundStyle(Theme.ink)
                }
            }
            NetRuler(current: lastNet, target: Double(target), maxValue: Double(maxNet))
            Text(note)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
        }
        .surface()
    }
}

/// Net cetveli: 0'dan soru sayısına kadar pembe çentikler, hedefe kalan yol sarı.
struct NetRuler: View {
    let current: Double?
    let target: Double
    let maxValue: Double

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let x = { (v: Double) in w * CGFloat(min(max(v / max(maxValue, 1), 0), 1)) }
            ZStack(alignment: .topLeading) {
                if let current, current < target {
                    Theme.highlight
                        .frame(width: x(target) - x(current), height: 16)
                        .offset(x: x(current), y: 14)
                }
                Canvas { ctx, size in
                    for i in 0...50 {
                        let major = i % 5 == 0
                        let px = size.width * CGFloat(i) / 50
                        let rect = CGRect(x: min(px, size.width - 1.5), y: 0, width: major ? 1.5 : 1, height: major ? 16 : 8)
                        ctx.fill(Path(rect), with: .color(Theme.pink.opacity(major ? 1 : 0.35)))
                    }
                }
                .frame(height: 16)
                .offset(y: 14)

                if target > 0 {
                    Text("hedef \(Int(target))")
                        .font(.system(size: 11, weight: .heavy))
                        .fixedSize()
                        .position(x: min(max(x(target), 28), w - 28), y: 6)
                    Theme.muted.frame(width: 2, height: 20)
                        .offset(x: x(target) - 1, y: 12)
                }

                if let current {
                    RoundedRectangle(cornerRadius: 2).fill(Theme.ink)
                        .frame(width: 3, height: 26)
                        .offset(x: x(current) - 1.5, y: 12)
                }
                Text("0").font(.system(size: 11)).foregroundStyle(Theme.muted)
                    .offset(y: 38)
                Text("\(Int(maxValue))").font(.system(size: 11)).foregroundStyle(Theme.muted)
                    .frame(width: w, alignment: .trailing)
                    .offset(y: 38)
            }
        }
        .frame(height: 52)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current.map { "Net cetveli: \(Int(maxValue)) soru üzerinden şu an \(NetFormat.string($0))" + targetLabel }
                            ?? "Net cetveli: henüz deneme yok" + targetLabel)
    }

    private var targetLabel: String { target > 0 ? ", hedef \(Int(target))" : "" }
}
