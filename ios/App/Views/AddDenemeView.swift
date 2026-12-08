import SwiftUI
import SwiftData
import NetmetreCore

/// Deneme ekleme ve düzenleme. Her dersin doğru ve yanlışı girilir, net anında hesaplanır.
struct AddDenemeView: View {
    @Environment(AppState.self) private var state
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    private let editing: Deneme?
    @State private var part: Exam.Part
    @State private var title: String
    @State private var date: Date
    @State private var entries: [String: Entry]
    @State private var confirmDelete = false
    @FocusState private var focused: Bool

    struct Entry: Equatable {
        var correct = ""
        var wrong = ""
    }

    init(part: Exam.Part, editing: Deneme? = nil) {
        self.editing = editing
        _part = State(initialValue: part)
        _title = State(initialValue: editing?.title ?? "")
        _date = State(initialValue: editing?.date ?? .now)
        var filled: [String: Entry] = [:]
        for score in editing?.scores ?? [] {
            filled[score.subject] = Entry(correct: String(score.correct), wrong: String(score.wrong))
        }
        _entries = State(initialValue: filled)
    }

    private var rule: NetRule { editing?.rule ?? state.exam?.scoring ?? NetRule(wrongPerCorrect: 4) }

    private func score(_ subject: Exam.Subject) -> SubjectScore {
        let e = entries[subject.name] ?? Entry()
        return SubjectScore(subject: subject.name, questions: subject.questions, correct: Int(e.correct) ?? 0, wrong: Int(e.wrong) ?? 0)
    }

    private var scores: [SubjectScore] { part.subjects.map(score) }
    private var hasInput: Bool { entries.values.contains { !$0.correct.isEmpty || !$0.wrong.isEmpty } }
    private var canSave: Bool { hasInput && scores.allSatisfy(\.isValid) }
    private var total: Double { scores.reduce(0) { $0 + $1.net(rule) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if editing == nil, state.parts.count > 1 {
                        HStack(spacing: 8) {
                            ForEach(state.parts) { p in
                                Pill(title: p.name, isSelected: p.id == part.id) { part = p }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Deneme adı (isteğe bağlı)").font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                        TextField("Örn. Türkiye Geneli 3", text: $title)
                            .textInputAutocapitalization(.words)
                            .focused($focused)
                            .onChange(of: title) { _, new in if new.count > 60 { title = String(new.prefix(60)) } }
                            .padding(.horizontal, 14)
                            .frame(height: 46)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.border, lineWidth: 1.5))
                    }

                    DatePicker("Tarih", selection: $date, in: ...Date.now, displayedComponents: .date)
                        .font(.system(size: 15, weight: .semibold))
                        .environment(\.locale, Locale(identifier: "tr_TR"))
                        .padding(.horizontal, 4)

                    Text(rule.explanation + " Net kendiliğinden hesaplanır.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 4)

                    VStack(spacing: 0) {
                        ForEach(Array(part.subjects.enumerated()), id: \.element.name) { index, subject in
                            if index > 0 { Theme.hairline.frame(height: 1) }
                            EntryRow(subject: subject, rule: rule,
                                     entry: Binding(get: { entries[subject.name] ?? Entry() }, set: { entries[subject.name] = $0 }),
                                     focused: $focused)
                        }
                    }
                    .padding(.horizontal, 16)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    if editing != nil {
                        Button("Denemeyi sil", role: .destructive) { confirmDelete = true }
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.bad)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background)
            .safeAreaInset(edge: .bottom) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Toplam net").font(.caption).foregroundStyle(Theme.muted)
                        Text(NetFormat.string(total)).font(.big(44)).foregroundStyle(Theme.ink)
                            .contentTransition(.numericText())
                    }
                    Spacer()
                    Button("Kaydet", action: save)
                        .buttonStyle(PrimaryButtonStyle())
                        .frame(width: 150)
                        .disabled(!canSave)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .background(Theme.background)
            }
            .navigationTitle(editing == nil ? "Deneme ekle" : "Denemeyi düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Bitti") { focused = false }
                }
            }
            .confirmationDialog("Bu deneme silinsin mi?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Sil", role: .destructive) {
                    if let editing { context.delete(editing) }
                    dismiss()
                }
            } message: {
                Text("Bu işlem geri alınamaz.")
            }
        }
    }

    private func save() {
        let cleanTitle = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        if let editing {
            editing.title = cleanTitle
            editing.date = date
            editing.scores = scores
        } else if let examID = state.examID {
            context.insert(Deneme(examID: examID, part: part, title: cleanTitle, date: date, rule: rule, scores: scores))
        }
        dismiss()
    }
}

private struct EntryRow: View {
    let subject: Exam.Subject
    let rule: NetRule
    @Binding var entry: AddDenemeView.Entry
    var focused: FocusState<Bool>.Binding

    var body: some View {
        let score = SubjectScore(subject: subject.name, questions: subject.questions,
                                 correct: Int(entry.correct) ?? 0, wrong: Int(entry.wrong) ?? 0)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 9) {
                    SubjectDot(subject: subject.name)
                    Text(subject.name).font(.system(size: 16, weight: .bold))
                }
                Spacer()
                Text("\(subject.questions) soru").font(.caption).foregroundStyle(Theme.muted)
            }
            HStack(alignment: .bottom, spacing: 10) {
                NumberBox(label: "Doğru", color: Theme.good, text: $entry.correct, focused: focused)
                NumberBox(label: "Yanlış", color: Theme.bad, text: $entry.wrong, focused: focused)
                VStack(spacing: 4) {
                    Text("Net").font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
                    Text(NetFormat.string(score.net(rule))).font(.big(30)).frame(height: 46)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
            if !score.isValid {
                Text("Doğru ve yanlış toplamı \(subject.questions) soruyu geçemez.")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.bad)
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.vertical, 14)
    }
}

private struct NumberBox: View {
    let label: String
    let color: Color
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption.weight(.bold)).foregroundStyle(color)
            TextField("0", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.system(size: 19, weight: .bold))
                .focused(focused)
                .frame(height: 46)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.border, lineWidth: 1.5))
                .onChange(of: text) { _, new in
                    let digits = String(new.filter(\.isNumber).prefix(3))
                    if digits != new { text = digits }
                }
                .accessibilityLabel(label)
        }
        .frame(maxWidth: .infinity)
    }
}
