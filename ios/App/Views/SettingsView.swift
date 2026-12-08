import SwiftUI
import CloudKit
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
                    SectionLabel("Sınav tarihi")
                    ExamDateCard(exam: exam)
                }

                SectionLabel("Hedefler")
                GoalCards()

                SectionLabel("Verilerin")
                BackupCard()

                SectionLabel("Yardım")
                HelpCard()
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

/// Geri sayımın tarihi: nereden geldiği ve kullanıcının kendisinin düzeltebilmesi.
private struct ExamDateCard: View {
    @Environment(AppState.self) private var state
    let exam: Exam

    var body: some View {
        let date = state.upcomingDate(for: exam)
        VStack(alignment: .leading, spacing: 10) {
            DatePicker("Tarih ve saat",
                       selection: Binding(get: { date.date }, set: { state.setCustomDate($0, for: exam) }),
                       in: Date.now...,
                       displayedComponents: [.date, .hourAndMinute])
                .font(.system(size: 15, weight: .semibold))
                .environment(\.locale, Locale(identifier: "tr_TR"))
                .environment(\.timeZone, TimeZone(identifier: "Europe/Istanbul")!)
            Text(explanation(date.kind))
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if date.kind == .custom {
                Button("\(exam.authority) tarihine dön") { state.setCustomDate(nil, for: exam) }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .underline()
            }
        }
        .foregroundStyle(Theme.ink)
        .surface(padding: 16)
    }

    private func explanation(_ kind: ExamDate.Kind) -> String {
        switch kind {
        case .official:
            "\(exam.authority == "MEB" ? "MEB'in" : "\(exam.authority)'nin") açıkladığı tarih. Takvim değişirse kendiliğinden güncellenir. \(exam.scoring.explanation)"
        case .estimated:
            "\(exam.authority) bu tarihi henüz açıklamadı, önceki takvime göre tahmin. Açıklanınca kendiliğinden güncellenir. \(exam.scoring.explanation)"
        case .custom:
            "Bu tarihi sen ayarladın. Sınav geçince \(exam.authority) takvimine döner. \(exam.scoring.explanation)"
        }
    }
}

/// iCloud yedeğinin durumu. Veriler kullanıcının kendi iCloud'undaki özel alanda durur; biz göremeyiz.
private struct BackupCard: View {
    enum Status { case checking, active, noAccount, unavailable, storeUnavailable }
    @State private var status: Status = .checking
    private var monitor: SyncMonitor { Persistence.monitor }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(status == .active ? Theme.good : status == .storeUnavailable ? Theme.bad : Theme.muted)
                    .accessibilityHidden(true)
                Text(title).font(.system(size: 16, weight: .bold))
            }
            Text(detail)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            if status == .active {
                if let error = monitor.lastError {
                    Text("Son yedekleme denemesi olmadı: \(error)")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.bad)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let last = monitor.lastSuccess {
                    Text("Son yedekleme: \(last.formatted(.relative(presentation: .named).locale(Locale(identifier: "tr_TR"))))")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.good)
                }
            }
            Text("Hiçbir veri toplamıyoruz, hesap açman gerekmez. Uygulama internetten yalnızca herkese açık sınav tarihleri dosyasını indirir.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface(padding: 16)
        .accessibilityElement(children: .combine)
        .task { status = await Self.check() }
    }

    private var icon: String {
        switch status {
        case .active: "checkmark.icloud"
        case .checking: "icloud"
        case .noAccount, .unavailable: "icloud.slash"
        case .storeUnavailable: "exclamationmark.triangle"
        }
    }

    private var title: String {
        switch status {
        case .checking: "iCloud yedeği"
        case .active: "iCloud'a yedekleniyor"
        case .noAccount: "Veriler sadece bu telefonda"
        case .unavailable: "iCloud şu an kullanılamıyor"
        case .storeUnavailable: "Kayıtların açılamadı"
        }
    }

    private var detail: String {
        switch status {
        case .checking, .active:
            "Denemelerin, çalışmaların ve hedeflerin kendi iCloud hesabına yedeklenir. Yeni telefonda aynı Apple hesabıyla girince geri gelir. Bu verileri biz göremeyiz."
        case .noAccount:
            "iPhone'da iCloud'a giriş yapılmamış ya da Netmetre için iCloud kapalı. iPhone Ayarlar'dan açarsan verilerin kendiliğinden yedeklenmeye başlar."
        case .unavailable:
            "Verilerin bu telefonda güvende. iCloud yeniden kullanılabilir olunca yedekleme kendiliğinden sürer."
        case .storeUnavailable:
            "Kayıtların silinmedi ama bu açılışta okunamadı; şimdi girdiklerin kaydedilmez. Uygulamayı kapatıp aç ya da App Store'dan güncelle. Sürerse destek sayfasından yaz."
        }
    }

    private static func check() async -> Status {
        if Persistence.storeUnavailable { return .storeUnavailable }
        guard Persistence.syncsWithICloud else { return .unavailable }
        switch try? await CKContainer(identifier: Persistence.cloudContainer).accountStatus() {
        case .available: return .active
        case .noAccount, .restricted: return .noAccount
        default: return .unavailable
        }
    }
}

/// Destek ve gizlilik sayfaları, sürüm. Sorun bildirmek için hesap ya da e-posta gerekmez.
private struct HelpCard: View {
    private let version: String = {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("Destek ve sık sorulanlar", "https://denizgoksu.github.io/netmetre/")
            Divider().overlay(Theme.hairline)
            row("Gizlilik politikası", "https://denizgoksu.github.io/netmetre/gizlilik")
            Text("Sürüm \(version). Netmetre bağımsız bir uygulamadır; ÖSYM ve MEB ile bağlantısı yoktur.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface(padding: 16)
    }

    private func row(_ title: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Image(systemName: "arrow.up.right").font(.footnote.weight(.bold)).foregroundStyle(Theme.muted)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
    }
}
