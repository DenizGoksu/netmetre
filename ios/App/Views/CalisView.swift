import SwiftUI
import SwiftData
import NetmetreCore

struct CalisView: View {
    @Environment(AppState.self) private var state
    @Environment(StudyStore.self) private var store
    @Query(sort: \Calisma.date) private var entries: [Calisma]

    /// Seçili sınavın dersleri, sırası bozulmadan ve tekrarsız (TYT Matematik ile AYT Matematik ayrı derstir).
    private var subjects: [Exam.Subject] {
        var seen = Set<String>()
        return state.parts.flatMap(\.subjects).filter { seen.insert($0.name).inserted }
    }

    private var subject: Exam.Subject? {
        subjects.first { $0.name == store.subject } ?? subjects.first
    }

    var body: some View {
        @Bindable var store = store
        // Yalnızca seçili sınavın kayıtları: soru sayacı da günün toplamını sınava göre tutar.
        let summary = StudySummary(entries: entries.filter { $0.examID == state.examID }, subjects: subjects.map(\.name),
                                   now: .now, calendar: .current)
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenHeader(title: "Çalış")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(subjects, id: \.name) { s in
                            SubjectPill(name: s.name, isSelected: s.name == subject?.name) { store.subject = s.name }
                        }
                    }
                    .padding(.horizontal, 18)
                }
                .padding(.horizontal, -18)

                SegmentedControl(selection: $store.mode, options: [(.pomodoro, "Pomodoro"), (.test, "Süreli soru çözme")])

                if let subject {
                    switch store.mode {
                    case .pomodoro: PomodoroCard(subject: subject.name)
                    case .test: TimedTestCard(subject: subject, part: state.parts.first { $0.subjects.contains { $0.name == subject.name } })
                    }
                    CounterCard(subject: subject.name, summary: summary)
                }
                WeekCard(summary: summary).id("hafta")
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        #if DEBUG
        .task {
            if DebugSupport.initialScreen == "hafta" {
                try? await Task.sleep(for: .milliseconds(500))
                proxy.scrollTo("hafta", anchor: .bottom)
            }
        }
        #endif
        }
        .sensoryFeedback(.success, trigger: store.completions)
        .onAppear {
            if store.subject == nil || !subjects.contains(where: { $0.name == store.subject }) { store.subject = subjects.first?.name }
            UIApplication.shared.isIdleTimerDisabled = store.isRunning
        }
        .onChange(of: store.isRunning) { _, running in UIApplication.shared.isIdleTimerDisabled = running }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        #if DEBUG
        .task {
            guard let s = subject, store.test == nil, !store.pomodoro.clock.hasStarted else { return }
            switch DebugSupport.initialScreen {
            case "odak":
                store.mode = .pomodoro
                store.togglePomodoro(now: .now.addingTimeInterval(-7 * 60 - 18))
            case "test", "testbitti":
                store.mode = .test
                store.startTest(subject: s.name, questions: 20, paceSeconds: s.paceSeconds, minutes: 30, now: .now.addingTimeInterval(-9 * 60))
                if DebugSupport.initialScreen == "testbitti" { store.finishTest(now: .now.addingTimeInterval(-60 * 0)) }
            default: break
            }
        }
        #endif
    }
}

// MARK: Pomodoro

private struct PomodoroCard: View {
    @Environment(StudyStore.self) private var store
    let subject: String

    private static let presets = [(25, 5), (50, 10)]

    var body: some View {
        let p = store.pomodoro
        let isRest = p.phase == .rest
        VStack(spacing: 16) {
            HStack(spacing: 8) {
                ForEach(Self.presets, id: \.0) { focus, rest in
                    Pill(title: "\(focus) / \(rest) dk",
                         isSelected: !store.customDurations && p.focusMinutes == focus && p.restMinutes == rest) {
                        store.customDurations = false
                        store.configure(focus: focus, rest: rest)
                    }
                }
                Pill(title: "Özel", isSelected: store.customDurations || !Self.presets.contains { $0 == (p.focusMinutes, p.restMinutes) }) {
                    store.customDurations = true
                }
            }

            if store.customDurations || !Self.presets.contains(where: { $0 == (p.focusMinutes, p.restMinutes) }) {
                HStack(spacing: 10) {
                    MinuteStepper(label: "Odak süresi", value: p.focusMinutes, step: 5) { store.configure(focus: $0, rest: p.restMinutes) }
                    MinuteStepper(label: "Mola süresi", value: p.restMinutes, step: 1) { store.configure(focus: p.focusMinutes, rest: $0) }
                }
            }

            TimelineView(.periodic(from: p.clock.startedAt ?? .now, by: 1)) { context in
                let remaining = p.clock.remaining(at: context.date)
                TimerRing(progress: remaining / p.clock.duration, color: isRest ? Theme.good : Theme.subject(subject)) {
                    Text(isRest ? "mola" : "odak").font(.system(size: 14, weight: .bold))
                        .foregroundStyle(isRest ? Theme.good : Theme.subject(subject))
                    Text(DurationFormat.clock(remaining)).font(.big(66)).monospacedDigit()
                    Text(isRest ? "Biraz kalk, su iç" : subject).font(.footnote).foregroundStyle(Theme.muted)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(isRest ? "Mola" : "Odak"), kalan \(DurationFormat.minutes(Int(remaining / 60))), \(subject)")
            }

            HStack(spacing: 10) {
                Button(p.clock.isRunning ? "Duraklat" : (p.clock.hasStarted ? "Devam et" : "Başlat")) { store.togglePomodoro() }
                    .buttonStyle(PrimaryButtonStyle())
                if isRest {
                    Button("Molayı geç") { store.skipRest() }.buttonStyle(SecondaryButtonStyle())
                } else {
                    Button("Sıfırla") { store.resetPomodoro() }.buttonStyle(SecondaryButtonStyle())
                        .disabled(!p.clock.hasStarted)
                }
            }

            Text(isRest
                 ? "Mola bitince sayaç yeni tur için hazır bekler."
                 : "Biten her tur \(subject) için bugünkü çalışmana eklenir. Yarıda sıfırlarsan çalıştığın dakikalar yine sayılır.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity)
        .surface()
    }
}

// MARK: Süreli soru çözme

private struct TimedTestCard: View {
    @Environment(StudyStore.self) private var store
    let subject: Exam.Subject
    let part: Exam.Part?

    @State private var questions: Int?
    @State private var minutes: Int?
    @State private var solved: Int?

    var body: some View {
        Group {
            if let test = store.test {
                if test.isDone { done(test) } else { running(test) }
            } else {
                setup
            }
        }
        .foregroundStyle(Theme.ink)
        .surface()
        .onChange(of: subject.name) { questions = nil; minutes = nil }
    }

    private var setup: some View {
        let count = questions ?? subject.questions
        let suggested = Pace.suggestedMinutes(questions: count, paceSeconds: subject.paceSeconds)
        let chosen = minutes ?? suggested
        return VStack(alignment: .leading, spacing: 14) {
            StepperRow(title: "Kaç soru çözeceksin?", value: "\(count)",
                       decrease: { questions = max(5, count - 5); minutes = nil },
                       increase: { questions = min(150, count + 5); minutes = nil },
                       noun: "soru sayısını")

            VStack(alignment: .leading, spacing: 4) {
                Text("Önerilen süre").font(.subheadline.weight(.semibold))
                Text(DurationFormat.minutes(suggested)).font(.big(40))
                Text(basis).font(.footnote).foregroundStyle(Theme.ink.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.highlight, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            StepperRow(title: "Senin süren", value: "\(chosen) dk",
                       decrease: { minutes = max(1, chosen - (chosen > 5 ? 5 : 1)) },
                       increase: { minutes = min(240, chosen + 5) },
                       noun: "süreyi")

            if chosen != suggested {
                Button("Öneriye dön (\(suggested) dk)") { minutes = nil }
                    .font(.subheadline.weight(.semibold))
                    .underline()
                    .buttonStyle(.plain)
            }

            Button("Başlat") {
                store.startTest(subject: subject.name, questions: count, paceSeconds: subject.paceSeconds, minutes: chosen)
                solved = nil
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var basis: String {
        var text = "Soru başı \(DurationFormat.seconds(subject.paceSeconds))."
        if let part {
            text += " Sınavda \(part.name) oturumunda \(part.questionCount) soruya \(part.minutes) dakika veriliyor."
        }
        return text + " Öneri bu süreye ve dersin zorluğuna göre hesaplandı."
    }

    private func running(_ test: TimedTest) -> some View {
        VStack(spacing: 14) {
            Text("\(test.subject), \(test.questions) soru").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
            TimelineView(.periodic(from: test.clock.startedAt ?? .now, by: 1)) { context in
                let remaining = test.clock.remaining(at: context.date)
                VStack(spacing: 14) {
                    TimerRing(progress: remaining / test.clock.duration, color: Theme.subject(test.subject)) {
                        Text("kalan").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.muted)
                        Text(DurationFormat.clock(remaining)).font(.big(66)).monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Kalan \(DurationFormat.minutes(Int(remaining / 60)))")

                    Text("Önerilen tempoyla şu an \(test.expectedQuestion(at: context.date)). soruda olmalısın")
                        .font(.system(size: 15, weight: .bold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Theme.highlight, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            HStack(spacing: 10) {
                Button(test.clock.isRunning ? "Duraklat" : "Devam et") { store.toggleTest() }.buttonStyle(PrimaryButtonStyle())
                Button("Bitirdim") { store.finishTest() }.buttonStyle(SecondaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func done(_ test: TimedTest) -> some View {
        let count = solved ?? test.questions
        let result = test.result(solved: count)
        let timeUp = test.clock.accumulated >= test.clock.duration
        return VStack(alignment: .leading, spacing: 14) {
            Text(timeUp ? "Süre doldu" : "Test bitti, \(DurationFormat.seconds(result.elapsedSeconds))")
                .font(.system(size: 22, weight: .heavy))

            StepperRow(title: "Kaç soru bitirdin?", value: "\(count)",
                       decrease: { solved = max(0, count - 1) },
                       increase: { solved = min(test.questions, count + 1) },
                       noun: "bitirilen soruyu")

            HStack(spacing: 10) {
                PaceBox(label: "Senin tempon", value: result.perQuestion.map { DurationFormat.seconds($0) } ?? "–",
                        color: result.perQuestion == nil ? Theme.ink : (result.isOnPace ? Theme.good : Theme.bad))
                PaceBox(label: "Önerilen tempo", value: DurationFormat.seconds(test.paceSeconds), color: Theme.ink)
            }

            Text(verdict(result)).font(.subheadline).fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Button("Yeni test") { store.discardTest() }.buttonStyle(SecondaryButtonStyle()).frame(maxWidth: 130)
                Button("Soru sayacına ekle") { store.saveTest(solved: count) }.buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private func verdict(_ r: PaceResult) -> String {
        guard let per = r.perQuestion else { return "Hiç soru bitirmediysen süreyi biraz uzatıp yeniden dene." }
        if r.isOnPace { return "Sınav temposunun içindesin. Artan süre sınavda kontrol ve kodlama için sana kalır." }
        return "Sınav temposunun biraz gerisindesin. Soru başına \(DurationFormat.seconds(per - r.paceSeconds)) kazanman gerekiyor; süreli testlere devam."
    }
}

private struct PaceBox: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(Theme.muted)
            Text(value).font(.system(size: 20, weight: .heavy)).foregroundStyle(color)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Soru sayacı

private struct CounterCard: View {
    @Environment(StudyStore.self) private var store
    let subject: String
    let summary: StudySummary

    var body: some View {
        let count = summary.todayQuestions[subject] ?? 0
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Soru sayacı").font(.headline)
                Spacer()
                Text("bugün toplam \(summary.todayQuestionTotal)").font(.footnote).foregroundStyle(Theme.muted)
            }
            HStack {
                HStack(spacing: 8) {
                    SubjectDot(subject: subject)
                    Text(subject).font(.system(size: 16, weight: .bold))
                }
                Spacer()
                Text("\(count)").font(.big(44)).contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                ForEach([-5, 5, 10, 20], id: \.self) { n in
                    Button {
                        withAnimation(.snappy) { store.addQuestions(n, subject: subject, todayTotal: count) }
                    } label: {
                        Text(n > 0 ? "+\(n)" : "−\(-n)")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundStyle(n > 0 ? .white : Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(n > 0 ? Theme.subject(subject) : Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay {
                                if n < 0 { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.border, lineWidth: 1.5) }
                            }
                    }
                    .buttonStyle(.plain)
                    .disabled(n < 0 && count == 0)
                    .accessibilityLabel(n > 0 ? "\(n) soru ekle" : "\(-n) soru çıkar")
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .surface()
    }
}

// MARK: Bu hafta

private struct WeekCard: View {
    let summary: StudySummary
    @State private var byTime = true

    var body: some View {
        let rows = summary.week.sorted { byTime ? $0.seconds > $1.seconds : $0.questions > $1.questions }
            .filter { byTime ? $0.seconds > 0 : $0.questions > 0 }
        let top = max(1, rows.map { byTime ? $0.seconds : $0.questions }.max() ?? 1)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Bu hafta").font(.headline)
                Spacer()
                HStack(spacing: 6) {
                    SmallPill(title: "Süre", isSelected: byTime) { byTime = true }
                    SmallPill(title: "Soru", isSelected: !byTime) { byTime = false }
                }
            }
            Text(byTime ? DurationFormat.minutes(summary.weekSeconds / 60) : "\(summary.weekQuestions) soru").font(.big(40))

            if rows.isEmpty {
                Text(byTime ? "Bir odak turu bitirince ders ders burada görünür." : "Soru sayacına ekledikçe ders ders burada görünür.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
            ForEach(rows.prefix(6), id: \.subject) { row in
                let value = byTime ? row.seconds : row.questions
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(row.subject).font(.footnote.weight(.semibold))
                        Spacer()
                        Text(byTime ? DurationFormat.minutes(value / 60) : "\(value) soru").font(.footnote).foregroundStyle(Theme.muted)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.hairline)
                            Capsule().fill(Theme.subject(row.subject))
                                .frame(width: max(10, geo.size.width * Double(value) / Double(top)))
                        }
                    }
                    .frame(height: 10)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(Theme.ink)
        .surface()
    }
}

// MARK: Parçalar

/// Kalan süre halkası: süre azaldıkça halka boşalır.
private struct TimerRing<Content: View>: View {
    let progress: Double
    let color: Color
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            Circle().stroke(Theme.hairline, lineWidth: 14)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: progress)
            VStack(spacing: 4) { content }
        }
        .frame(width: 228, height: 228)
        .padding(.vertical, 4)
    }
}

private struct SubjectPill: View {
    let name: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let color = Theme.subject(name)
        Button(action: action) {
            HStack(spacing: 7) {
                Circle().fill(isSelected ? .white : color).frame(width: 10, height: 10)
                Text(name).font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(isSelected ? .white : Theme.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(isSelected ? color : Theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? color : Theme.border, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SmallPill: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(.plain)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(isSelected ? Theme.onInk : Theme.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background(isSelected ? Theme.ink : Theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? Theme.ink : Theme.border, lineWidth: 1.5))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(Value, String)]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.0) { value, label in
                let on = value == selection
                Button { withAnimation(.snappy) { selection = value } } label: {
                    Text(label)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(on ? Theme.ink : Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background {
                            if on { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.surface).shadow(color: .black.opacity(0.08), radius: 1, y: 1) }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.disabled, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct StepperRow: View {
    let title: String
    let value: String
    let decrease: () -> Void
    let increase: () -> Void
    let noun: String

    var body: some View {
        HStack {
            Text(title).font(.system(size: 15, weight: .semibold))
            Spacer()
            RoundButton(symbol: "minus", label: "\(noun.capitalizedFirst) azalt", action: decrease)
            Text(value).font(.big(32)).frame(minWidth: 66).accessibilityLabel("\(title) \(value)")
            RoundButton(symbol: "plus", label: "\(noun.capitalizedFirst) artır", action: increase)
        }
    }
}

private struct MinuteStepper: View {
    let label: String
    let value: Int
    let step: Int
    let set: (Int) -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
            HStack(spacing: 4) {
                RoundButton(symbol: "minus", label: "\(label) azalt") { set(value - step) }
                Text("\(value) dk").font(.system(size: 17, weight: .heavy)).frame(minWidth: 52)
                RoundButton(symbol: "plus", label: "\(label) artır") { set(value + step) }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(Theme.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased(with: Locale(identifier: "tr_TR")) + dropFirst() }
}
