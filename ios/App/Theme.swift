import SwiftUI

/// Görsel dil: optik form ve fosforlu kalem. Ekranın çoğu sakin (gri zemin, antrasit yazı);
/// renk sadece iki yerde: optik form pembesi (daireler, cetvel) ve fosforlu sarı (vurgulanan sayı, hedefe kalan yol).
/// Her renk açık ve koyu modda ayrı; koyu modda sarı, üstündeki açık renk yazı okunsun diye koyulaşır.
enum Theme {
    static let ink = Color(light: 0x23252B, dark: 0xF2F3F7)
    /// Antrasit zeminin üstündeki yazı (birincil düğme, seçili hap).
    static let onInk = Color(light: 0xFFFFFF, dark: 0x16171B)
    static let background = Color(light: 0xF4F5F9, dark: 0x141519)
    static let surface = Color(light: 0xFFFFFF, dark: 0x1F2026)
    static let muted = Color(light: 0x5E6270, dark: 0xA3A7B3)
    static let pink = Color(light: 0xC9295F, dark: 0xF0628F)
    static let highlight = Color(light: 0xFFE066, dark: 0x6B5A1E)
    static let hairline = Color(light: 0xE8EAF0, dark: 0x2C2E35)
    static let border = Color(light: 0xD5D8E1, dark: 0x3A3D46)
    static let disabled = Color(light: 0xE1E3EA, dark: 0x2C2E35)
    static let good = Color(light: 0x1E7B46, dark: 0x5BD08A)
    static let bad = Color(light: 0xB42318, dark: 0xFF8A80)
    /// Grafikte son deneme dışındaki çubuklar.
    static let barMuted = Color(light: 0xD9DCE5, dark: 0x3A3D46)

    /// Her dersin kendi rengi: nokta, grafik ve halkada tekrar eder. Ekranın geri kalanı sakin kalır.
    static func subject(_ name: String) -> Color {
        for (keys, hex) in subjectColors where keys.contains(where: { name.contains($0) }) {
            return Color(hex: hex)
        }
        return ink
    }

    private static let subjectColors: [([String], UInt32)] = [
        (["Türkçe", "Edebiyat", "Sözel"], 0xC8243F),
        (["Matematik", "Sayısal"], 0x2563EB),
        (["Fizik", "Fen"], 0x7C3AED),
        (["Kimya"], 0x0F766E),
        (["Biyoloji"], 0x15803D),
        (["Tarih", "İnkılap", "Sosyal"], 0xB45309),
        (["Coğrafya"], 0x0E7490),
        (["Felsefe"], 0xA21CAF),
        (["Din"], 0x4D7C0F),
        (["Vatandaşlık"], 0xBE185D),
        (["Güncel"], 0x64748B),
        (["İngilizce", "Yabancı"], 0x4F46E5),
    ]
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Color {
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension Font {
    /// Büyük rakamlar için dar, kalın yazı: 193 gün, 74,5 net.
    static func big(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.compressed)
    }
    /// Ekran başlıkları.
    static let screenTitle = Font.system(size: 34, weight: .heavy).width(.condensed)
}

extension View {
    /// Beyaz zemin, köşeleri yuvarlak bölüm. Gölge yok.
    func surface(padding: CGFloat = 18) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Yazının alt yarısını fosforlu kalemle çizilmiş gibi boyar.
    func highlighted(from top: CGFloat = 0.5, to bottom: CGFloat = 0.86) -> some View {
        background {
            GeometryReader { g in
                Theme.highlight
                    .frame(height: g.size.height * (bottom - top))
                    .offset(y: g.size.height * top)
            }
        }
    }
}

/// Optik form dairesi: pembe çerçeve, doluysa kurşun kalemle karartılmış iç.
struct OptikBubble: View {
    var filled: Bool
    var size: CGFloat = 26

    var body: some View {
        Circle()
            .strokeBorder(Theme.pink, lineWidth: 2)
            .background(Circle().inset(by: 5).fill(filled ? Theme.ink : .clear))
            .frame(width: size, height: size)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(isEnabled ? Theme.onInk : Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(isEnabled ? Theme.ink : Theme.disabled, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(isEnabled ? Theme.ink : Theme.muted.opacity(0.6))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.border, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Seçilebilir hap düğme (alan seçimi gibi).
struct Pill: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isSelected ? Theme.onInk : Theme.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(isSelected ? Theme.ink : Theme.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? Theme.ink : Theme.border, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// − değer + düzenleyicisinin yuvarlak düğmesi.
struct RoundButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(Theme.border, lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Dersin renk noktası.
struct SubjectDot: View {
    let subject: String
    var size: CGFloat = 12

    var body: some View {
        Circle().fill(Theme.subject(subject)).frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// Sayfa başlığı ve sağında isteğe bağlı bir düğme.
struct ScreenHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack {
            Text(title).font(.screenTitle).foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
        .padding(.horizontal, 4)
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String) { self.init(title: title) { EmptyView() } }
}

/// Fosforlu kalem çizgisi gibi sol kenarlı kısa not.
struct NoteLine: View {
    let text: String
    var color: Color = Theme.pink

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4).accessibilityHidden(true)
            Text(text).font(.body).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
    }
}
