import SwiftUI

/// Görsel dil: optik form ve fosforlu kalem. Ekranın çoğu sakin (gri zemin, antrasit yazı);
/// renk sadece iki yerde: optik form pembesi (daireler, cetvel) ve fosforlu sarı (vurgulanan sayı, hedefe kalan yol).
enum Theme {
    static let ink = Color(hex: 0x23252B)
    static let background = Color(hex: 0xF4F5F9)
    static let muted = Color(hex: 0x5E6270)
    static let pink = Color(hex: 0xC9295F)
    static let highlight = Color(hex: 0xFFE066)
    static let hairline = Color(hex: 0xE8EAF0)
    static let border = Color(hex: 0xD5D8E1)
    static let disabled = Color(hex: 0xE1E3EA)
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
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
            .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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
            .foregroundStyle(isEnabled ? .white : Theme.muted)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(isEnabled ? Theme.ink : Theme.disabled, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                .foregroundStyle(isSelected ? .white : Theme.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(isSelected ? Theme.ink : .white, in: Capsule())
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
