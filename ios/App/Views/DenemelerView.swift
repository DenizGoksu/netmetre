import SwiftUI
import SwiftData
import NetmetreCore

struct DenemelerView: View {
    @Environment(AppState.self) private var state
    @Query(sort: \Deneme.date) private var all: [Deneme]
    @State private var partID: String?
    @State private var isAdding = false
    @State private var editing: Deneme?
    @State private var path: [String] = []

    private var part: Exam.Part? { state.parts.first { $0.id == partID } ?? state.primaryPart }
    private var list: [Deneme] { all.of(exam: state.examID, part: part?.id) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScreenHeader(title: "Denemeler") {
                        Button("Yeni deneme") { isAdding = true }
                            .buttonStyle(.plain)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.onInk)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 40)
                            .background(Theme.ink, in: Capsule())
                    }

                    if state.parts.count > 1 {
                        HStack(spacing: 8) {
                            ForEach(state.parts) { p in
                                Pill(title: p.name, isSelected: p.id == part?.id) { partID = p.id }
                            }
                        }
                        .padding(.horizontal, 4)
                    }

                    if let part {
                        if list.isEmpty {
                            EmptyDenemeCard(partName: part.name) { isAdding = true }
                        } else {
                            content(part: part)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .background(Theme.background)
            .navigationTitle("Denemeler")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { subject in
                if let part {
                    SubjectDetailView(subject: subject, partName: part.name, attempts: list)
                }
            }
        }
        #if DEBUG
        .task {
            try? await Task.sleep(for: .milliseconds(600))
            switch DebugSupport.initialScreen {
            case "ekle": isAdding = true
            case let screen? where screen.hasPrefix("ders:"): path = [String(screen.dropFirst(5))]
            default: break
            }
        }
        #endif
        .sheet(isPresented: $isAdding) {
            if let part { AddDenemeView(part: part) }
        }
        .sheet(item: $editing) { deneme in
            if let p = state.parts.first(where: { $0.id == deneme.partID }) {
                AddDenemeView(part: p, editing: deneme)
            }
        }
    }

    @ViewBuilder
    private func content(part: Exam.Part) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Toplam net").font(.headline)
            NetBars(attempts: list) { $0.totalNet }
        }
        .foregroundStyle(Theme.ink)
        .surface()

        if let latest = list.last {
            let previous = list.count > 1 ? list[list.count - 2] : nil
            VStack(alignment: .leading, spacing: 0) {
                Text("Ders ders").font(.headline).padding(.bottom, 10)
                ForEach(latest.scores, id: \.subject) { score in
                    NavigationLink(value: score.subject) {
                        SubjectRow(score: score, rule: latest.rule, previous: previous?.net(of: score.subject))
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundStyle(Theme.ink)
            .surface(padding: 18)
        }

        VStack(alignment: .leading, spacing: 0) {
            Text("Geçmiş").font(.headline).padding(.bottom, 10)
            ForEach(list.reversed()) { deneme in
                Button { editing = deneme } label: { HistoryRow(deneme: deneme) }
                    .buttonStyle(.plain)
            }
        }
        .foregroundStyle(Theme.ink)
        .surface(padding: 18)

        Text("Bir denemeye dokunarak düzeltebilir ya da silebilirsin.")
            .font(.footnote)
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity)
    }
}

private struct EmptyDenemeCard: View {
    let partName: String
    let add: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Henüz \(partName) denemen yok").font(.system(size: 22, weight: .heavy))
            Text("Her dersin doğru ve yanlış sayısını gir, net kendiliğinden hesaplansın. Birkaç denemeden sonra hangi derste ilerlediğini burada görürsün.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Button("İlk denemeni ekle", action: add).buttonStyle(PrimaryButtonStyle())
        }
        .foregroundStyle(Theme.ink)
        .surface()
    }
}

private struct SubjectRow: View {
    let score: SubjectScore
    let rule: NetRule
    let previous: Double?

    var body: some View {
        let net = score.net(rule)
        VStack(spacing: 0) {
            Theme.hairline.frame(height: 1)
            HStack(spacing: 12) {
                SubjectDot(subject: score.subject, size: 14)
                Text(score.subject).font(.system(size: 16, weight: .semibold))
                Spacer(minLength: 8)
                if let previous {
                    let change = net - previous
                    Text(NetFormat.signed(change))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(change > 0.001 ? Theme.good : change < -0.001 ? Theme.bad : Theme.muted)
                }
                (Text(NetFormat.string(net)).font(.system(size: 18, weight: .heavy))
                 + Text(" / \(score.questions)").font(.system(size: 13)).foregroundColor(Theme.muted))
                    .frame(minWidth: 64, alignment: .trailing)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.muted)
            }
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(score.subject), \(NetFormat.string(net)) net, \(score.questions) soru"
                            + (previous.map { ", önceki denemeye göre \(NetFormat.signed(net - $0))" } ?? ""))
        .accessibilityHint("Ders ayrıntısını açar")
    }
}

private struct HistoryRow: View {
    let deneme: Deneme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Theme.hairline.frame(height: 1).padding(.bottom, 6)
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(deneme.displayTitle).font(.system(size: 16, weight: .bold))
                    Text(DateText.long(deneme.date)).font(.caption).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text(NetFormat.string(deneme.totalNet)).font(.big(32))
            }
            Text(deneme.scores.map { "\($0.subject) \(NetFormat.string($0.net(deneme.rule)))" }.joined(separator: ", "))
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Denemeyi düzenler")
    }
}
