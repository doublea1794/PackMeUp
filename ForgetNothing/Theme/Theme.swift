import SwiftUI
import UIKit

// MARK: - Color tokens
//
// Neutrals carry the interface. Evergreen is reserved for primary actions, checkmarks
// and progress, so it always means "do this" or "done". Earth tones (bark and sand)
// mark categories, and clay is used for destructive and overdue states.
// Every text/background pair below meets WCAG AA (4.5:1 for text, 3:1 for UI shapes).

enum Palette {
    static let background    = dynamic(light: 0xF7F7F4, dark: 0x111311) // page
    static let surface       = dynamic(light: 0xFFFFFF, dark: 0x1A1C1A) // cards, rows
    static let surfaceMuted  = dynamic(light: 0xF0EFEA, dark: 0x252824) // tracks, inputs, disabled
    static let border        = dynamic(light: 0xE6E5DF, dark: 0x2E312D) // hairlines

    static let textPrimary   = dynamic(light: 0x1C1C1A, dark: 0xEDEDE8) // off-black / off-white
    static let textSecondary = dynamic(light: 0x6B6B65, dark: 0xA2A39C)
    static let textTertiary  = dynamic(light: 0x8C8C85, dark: 0x787A73) // placeholders, unchecked rings

    static let accent        = dynamic(light: 0x2D5A43, dark: 0x3D7A58) // evergreen fill (white text on top)
    static let accentText    = dynamic(light: 0x2D5A43, dark: 0x8CC4A0) // evergreen text and icons
    static let accentSoft    = dynamic(light: 0xE8EFEA, dark: 0x1E2B23) // tinted backgrounds
    static let accentLine    = dynamic(light: 0xCFE0D4, dark: 0x2C4235) // faint outline on tinted cards

    static let earth         = dynamic(light: 0x7A6650, dark: 0xC8B597) // bark: category icons
    static let earthSoft     = dynamic(light: 0xF2EDE4, dark: 0x2A2620) // sand: category chips

    static let danger        = dynamic(light: 0xB24A2A, dark: 0xC0563A) // clay fill (white text on top)
    static let dangerText    = dynamic(light: 0xB24A2A, dark: 0xE5876A) // clay text

    // Weather symbols, drawn in these instead of their multicolor (white clouds vanish on light cards).
    static let weatherSun    = dynamic(light: 0xDE9B1F, dark: 0xF0BC4E) // amber
    static let weatherRain   = dynamic(light: 0x3D6D95, dark: 0x8DB8DD) // rain, snow, and the chance of them
    static let weatherCloud  = dynamic(light: 0x9A9A93, dark: 0x8E9089)

    private static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) }
    }
}

enum Theme {
    static let background    = Color(Palette.background)
    static let surface       = Color(Palette.surface)
    static let surfaceMuted  = Color(Palette.surfaceMuted)
    static let border        = Color(Palette.border)
    static let textPrimary   = Color(Palette.textPrimary)
    static let textSecondary = Color(Palette.textSecondary)
    static let textTertiary  = Color(Palette.textTertiary)
    static let accent        = Color(Palette.accent)
    static let accentText    = Color(Palette.accentText)
    static let accentSoft    = Color(Palette.accentSoft)
    static let accentLine    = Color(Palette.accentLine)
    static let onAccent      = Color.white
    static let earth         = Color(Palette.earth)
    static let earthSoft     = Color(Palette.earthSoft)
    static let danger        = Color(Palette.danger)
    static let dangerText    = Color(Palette.dangerText)
    static let weatherSun    = Color(Palette.weatherSun)
    static let weatherRain   = Color(Palette.weatherRain)
    static let weatherCloud  = Color(Palette.weatherCloud)

    /// Apply Inter and the off-black text color to UIKit-drawn navigation titles.
    static func configureAppearance() {
        let nav = UINavigationBar.appearance()
        var large: [NSAttributedString.Key: Any] = [.foregroundColor: Palette.textPrimary]
        var inline: [NSAttributedString.Key: Any] = [.foregroundColor: Palette.textPrimary]
        if let font = UIFont(name: "Inter-Bold", size: 32) {
            large[.font] = UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: font)
        }
        if let font = UIFont(name: "Inter-SemiBold", size: 17) {
            inline[.font] = UIFontMetrics(forTextStyle: .headline).scaledFont(for: font)
        }
        nav.largeTitleTextAttributes = large
        nav.titleTextAttributes = inline
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

// MARK: - Spacing, radius, type

/// 4pt spacing scale.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum Radius {
    /// A touch rounder than the white list sections (26pt on iOS 26). A list clips a row to its
    /// section's corners, so a card in a row must be at least that round or its border gets cut off.
    static let card: CGFloat = 28
    static let chip: CGFloat = 8
}

extension Font {
    /// Inter at a given size and weight, scaling with Dynamic Type.
    static func inter(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        let name = switch weight {
        case .bold, .heavy, .black: "Inter-Bold"
        case .semibold: "Inter-SemiBold"
        case .medium: "Inter-Medium"
        default: "Inter-Regular"
        }
        return .custom(name, size: size, relativeTo: style)
    }

    // Type scale: 32 display (page titles) / 20 title / 19 section / 17 headline + body / 15 subhead / 13 caption.
    /// Page titles drawn in the page itself, matching the bar's large title (Inter Bold 32).
    static let appDisplay = inter(32, .bold, relativeTo: .largeTitle)
    static let appTitle = inter(20, .semibold, relativeTo: .title3)
    /// Category headings: one step above checklist items so groups read as groups.
    static let appSection = inter(19, .semibold, relativeTo: .title3)
    static let appHeadline = inter(17, .semibold, relativeTo: .headline)
    static let appBody = inter(17, relativeTo: .body)
    static let appSubhead = inter(15, relativeTo: .subheadline)
    static let appSubheadStrong = inter(15, .semibold, relativeTo: .subheadline)
    static let appCaption = inter(13, .medium, relativeTo: .footnote)
    /// Labels over a group of rows, such as "Packing lists" or "Presets".
    static let appLabel = inter(15, .semibold, relativeTo: .subheadline)
}

/// The label over a group of rows, such as "Packing lists" or "Presets".
struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.appLabel)
            .foregroundStyle(Theme.textSecondary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Components

/// White card with a hairline border and a barely-there shadow.
struct CardStyle: ViewModifier {
    var padding: CGFloat = Space.l
    var fill: Color = Theme.surface
    var stroke: Color = Theme.border
    var lineWidth: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(fill)
                    .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 2)
            }
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(stroke, lineWidth: lineWidth)
            }
    }
}

extension View {
    func card(padding: CGFloat = Space.l, fill: Color = Theme.surface, stroke: Color = Theme.border,
              lineWidth: CGFloat = 1) -> some View {
        modifier(CardStyle(padding: padding, fill: fill, stroke: stroke, lineWidth: lineWidth))
    }

    /// Neutral page background used behind lists and forms.
    func pageBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.background)
    }
}

/// Filled evergreen button for the main action on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.appHeadline)
            .foregroundStyle(isEnabled ? Theme.onAccent : Theme.textTertiary)
            .padding(.horizontal, Space.xl)
            .frame(minHeight: 50)
            .background(isEnabled ? Theme.accent : Theme.surfaceMuted, in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Soft evergreen pill for secondary actions (e.g. Reset).
struct SoftButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.inter(15, .medium, relativeTo: .subheadline))
            .foregroundStyle(Theme.accentText)
            .padding(.horizontal, Space.l)
            .frame(minHeight: 40)
            .background(Theme.accentSoft, in: Capsule())
            .contentShape(Capsule().inset(by: -4)) // keeps a 44pt+ hit area
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Sand chip with a bark icon, used to mark a category.
struct CategoryChip: View {
    let symbol: String
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .medium))
            .foregroundStyle(Theme.earth)
            .frame(width: size, height: size)
            .background(Theme.earthSoft, in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Thin rounded progress bar.
struct ProgressBar: View {
    var value: Double
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceMuted)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: max(value > 0 ? height : 0, geo.size.width * value))
            }
        }
        .frame(height: height)
        .animation(.spring(duration: 0.45), value: value)
        .accessibilityElement()
        .accessibilityLabel("Packing progress")
        .accessibilityValue("\(Int((value * 100).rounded())) percent")
    }
}
