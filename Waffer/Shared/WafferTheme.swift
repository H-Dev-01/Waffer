//
//  WafferTheme.swift
//  Waffer
//
//  Shared design tokens, styles and small components from the Figma
//  prototype (Foundations and Components). Every colour has the light and
//  dark value of the matching Figma variable ("Waffer tokens"), so screens
//  that use WafferTheme follow the system appearance automatically.
//
//  Rules for every screen:
//  • Use WafferTheme colours, never .white / .black / Color(hex:) for
//    surfaces or text. Cards and sheets use WafferTheme.card.
//  • Use .wafferFont(_:) (or .wafferHeadlineFont / .wafferNumberFont) or
//    the system text styles, so text grows and shrinks with the user's
//    text size, also when it is changed while the app is open.
//

import SwiftUI
import UIKit

// MARK: - Colours

extension Color {
    /// A fixed colour from a 0xRRGGBB value.
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }

    /// A colour that switches between a light and a dark value with the system appearance.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

enum WafferTheme {
    // Figma "Waffer tokens" (Light | Dark)
    static let red       = Color(light: 0xCE1126, dark: 0xE8394F)   // color/red
    static let redDark   = Color(light: 0xA30D1E, dark: 0xFF8D9C)   // color/red-d
    static let redSoft   = Color(light: 0xFBEAEC, dark: 0x3A1820)   // color/red-s
    static let ink       = Color(light: 0x231A17, dark: 0xF4EEE6)   // color/ink
    static let muted     = Color(light: 0x8A7D73, dark: 0xA3968A)   // color/muted
    static let border    = Color(light: 0xEAE1D3, dark: 0x332B25)   // color/line
    static let borderStrong = Color(light: 0xCFC3B2, dark: 0x51463C) // color/line2
    static let beige     = Color(light: 0xF6F0E6, dark: 0x26201B)   // color/sub
    static let cream     = Color(light: 0xFFFDF8, dark: 0x110E0C)   // color/paper – screen background
    static let card      = Color(light: 0xFFFFFF, dark: 0x1D1814)   // color/card – cards, sheets, rows
    static let group     = Color(light: 0xF6F0E6, dark: 0x090706)   // color/group – grouped list background
    static let gold      = Color(light: 0xB4873A, dark: 0xD9B46A)   // color/gold
    static let goldSoft  = Color(light: 0xF6ECD6, dark: 0x3A2E19)   // color/gold-s
    static let goldDark  = Color(light: 0x7A5A1E, dark: 0xF0D39A)   // color/gold-d
    static let green     = Color(light: 0x2E7D4F, dark: 0x4CC583)   // color/green
    static let star      = Color(light: 0xC39A4B, dark: 0xD9B46A)   // color/star – rating stars
    static let night     = Color(hex: 0x0D0A08)                     // color/night – black button, toasts
    static let white     = Color(hex: 0xFFFFFF)                     // color/white – text on red, gold and night

    // Not in Figma; kept for existing screens and given dark values.
    static let greenSoft = Color(light: 0xE6F1E7, dark: 0x16301F)   // "Collected" pill background
    static let orange    = Color(light: 0xE0A53A, dark: 0xE0A53A)   // UNDO on the dark toast

    // Corner radii from Figma Components
    static let cornerRadius: CGFloat = 16   // cards
    static let buttonRadius: CGFloat = 14   // buttons, toasts
    static let pillRadius: CGFloat = 20     // category pills
    static let smallRadius: CGFloat = 10    // thumbnails, small chips
}

extension Double {
    /// Bahraini dinar uses three decimal places: "BD 4.800", or "4.800 د.ب" in Arabic.
    /// Western digits in both, and the app's language rather than the iPad's (RTL-1).
    var bd: String {
        let amount = formatted(.number.precision(.fractionLength(3)).locale(Locale(identifier: "en")))
        let isArabic = UserDefaults.standard.string(forKey: AppLanguage.storageKey) == AppLanguage.arabic.rawValue
        return isArabic ? "\(amount) د.ب" : "BD \(amount)"
    }
}

// MARK: - Typography

/// Figma text styles. Display styles use Fraunces and the rest Inter; until those
/// font files are added to the project, the system serif and SF are used instead.
/// Every style grows with the user's text size.
enum WafferTextStyle {
    case h1, wordmark, banner, h2, balance, lead, body, bodyStrong, caption, captionStrong, button

    fileprivate var spec: (font: String, size: CGFloat, weight: UIFont.Weight, serif: Bool, relativeTo: UIFont.TextStyle) {
        switch self {
        case .h1:            ("Fraunces-Bold", 27, .bold, true, .title1)
        case .wordmark:      ("Fraunces-Bold", 38, .bold, true, .largeTitle)
        case .banner:        ("Fraunces-Bold", 21, .bold, true, .title2)
        case .h2:            ("Inter-Bold", 17, .bold, false, .headline)
        case .balance:       ("Inter-ExtraBold", 46, .heavy, false, .largeTitle)
        case .lead:          ("Inter-Regular", 16, .regular, false, .callout)
        case .body:          ("Inter-Regular", 14, .regular, false, .subheadline)
        case .bodyStrong:    ("Inter-SemiBold", 14, .semibold, false, .subheadline)
        case .caption:       ("Inter-Regular", 12, .regular, false, .caption1)
        case .captionStrong: ("Inter-SemiBold", 12, .semibold, false, .caption1)
        case .button:        ("Inter-SemiBold", 15, .semibold, false, .subheadline)
        }
    }
}

// Until the Inter and Fraunces files are in the project, the system fallback is a UIFont
// scaled to one text size. SwiftUI keeps that exact size until the view is drawn again, so
// a text-size change made while the app is open left some text (all Waffer buttons, for
// example) at the old size. The view modifiers below read the text size from the
// environment, so SwiftUI redraws the text at the new size straight away.

extension Font {
    /// A Figma text style at the current text size. Prefer `.wafferFont(.h2)` in views:
    /// it also follows text-size changes made while the app is open.
    static func waffer(_ style: WafferTextStyle) -> Font {
        waffer(style, traits: nil)
    }

    /// Serif headline for success and empty states ("Order placed"); Figma Display/H1 is 27 pt.
    /// Prefer `.wafferHeadlineFont(_:)` in views.
    static func wafferHeadline(_ size: CGFloat = 27) -> Font {
        wafferHeadline(size, traits: nil)
    }

    /// A number that should stand out (pickup codes, balances) and still grows with text size.
    /// Prefer `.wafferNumberFont(_:weight:)` in views.
    static func wafferNumber(_ size: CGFloat, weight: UIFont.Weight = .heavy) -> Font {
        wafferNumber(size, weight: weight, traits: nil)
    }

    fileprivate static func waffer(_ style: WafferTextStyle, traits: UITraitCollection?) -> Font {
        let spec = style.spec
        return scaled(fontName: spec.font, size: spec.size, weight: spec.weight,
                      serif: spec.serif, relativeTo: spec.relativeTo, traits: traits)
    }

    fileprivate static func wafferHeadline(_ size: CGFloat, traits: UITraitCollection?) -> Font {
        scaled(fontName: "Fraunces-Bold", size: size, weight: .bold, serif: true,
               relativeTo: .title1, traits: traits)
    }

    fileprivate static func wafferNumber(_ size: CGFloat, weight: UIFont.Weight,
                                         traits: UITraitCollection?) -> Font {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        let rounded = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? base
        return Font(UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: rounded, compatibleWith: traits))
    }

    private static func scaled(fontName: String, size: CGFloat, weight: UIFont.Weight,
                               serif: Bool, relativeTo textStyle: UIFont.TextStyle,
                               traits: UITraitCollection?) -> Font {
        if UIFont(name: fontName, size: size) != nil {
            return .custom(fontName, size: size, relativeTo: Font.TextStyle(textStyle))
        }
        let system = UIFont.systemFont(ofSize: size, weight: weight)
        let base = serif ? (system.fontDescriptor.withDesign(.serif).map { UIFont(descriptor: $0, size: size) } ?? system)
                         : system
        return Font(UIFontMetrics(forTextStyle: textStyle).scaledFont(for: base, compatibleWith: traits))
    }
}

/// Which Waffer font a view uses; resolved at the text size in the environment.
private enum WafferFontKind: Equatable {
    case style(WafferTextStyle)
    case headline(CGFloat)
    case number(CGFloat, UIFont.Weight)
}

private struct WafferFontModifier: ViewModifier {
    let kind: WafferFontKind
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let font: Font = switch kind {
        case .style(let style): .waffer(style, traits: traits)
        case .headline(let size): .wafferHeadline(size, traits: traits)
        case .number(let size, let weight): .wafferNumber(size, weight: weight, traits: traits)
        }
        return content.font(font)
    }
}

extension View {
    /// A Figma text style that follows the user's text size, e.g. `.wafferFont(.h2)`.
    func wafferFont(_ style: WafferTextStyle) -> some View {
        modifier(WafferFontModifier(kind: .style(style)))
    }

    /// Serif headline for success and empty states; Figma Display/H1 is 27 pt.
    func wafferHeadlineFont(_ size: CGFloat = 27) -> some View {
        modifier(WafferFontModifier(kind: .headline(size)))
    }

    /// A number that should stand out (pickup codes, balances).
    func wafferNumberFont(_ size: CGFloat, weight: UIFont.Weight = .heavy) -> some View {
        modifier(WafferFontModifier(kind: .number(size, weight)))
    }
}

private extension Font.TextStyle {
    init(_ style: UIFont.TextStyle) {
        switch style {
        case .largeTitle: self = .largeTitle
        case .title1: self = .title
        case .title2: self = .title2
        case .title3: self = .title3
        case .headline: self = .headline
        case .callout: self = .callout
        case .subheadline: self = .subheadline
        case .footnote: self = .footnote
        case .caption1: self = .caption
        case .caption2: self = .caption2
        default: self = .body
        }
    }
}

// MARK: - View helpers

extension View {
    /// Card surface with a thin warm border (white in light mode, dark brown in dark mode).
    func wafferCard(padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius)
                .stroke(WafferTheme.border, lineWidth: 1))
    }

    /// Small uppercase section heading ("PICKUP TIME · TODAY").
    func sectionLabel() -> some View {
        wafferFont(.captionStrong)
            .foregroundStyle(WafferTheme.muted)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)   // VoiceOver can jump between sections (REL-2)
    }

    /// Screen background, the prototype's centred title and a round back button.
    func wafferScreen(_ title: String, trailing: AnyView? = nil) -> some View {
        modifier(WafferScreenModifier(title: title, trailing: trailing))
    }

    /// For tab pages that draw their own top. On an iPad the tab bar is at the top, and a page that
    /// hid the navigation bar slid under it after going back from a page that shows one. So there
    /// the bar stays, empty and clear.
    func withoutNavigationBar() -> some View {
        modifier(WithoutNavigationBarModifier())
    }
}

private struct WithoutNavigationBarModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        let isUnderTabBar = UIDevice.current.userInterfaceIdiom == .pad && sizeClass == .regular
        content
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbarBackgroundVisibility(isUnderTabBar ? .hidden : .automatic, for: .navigationBar)
            .toolbarVisibility(isUnderTabBar ? .visible : .hidden, for: .navigationBar)
    }
}

private struct WafferScreenModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let trailing: AnyView?

    func body(content: Content) -> some View {
        content
            .foregroundStyle(WafferTheme.ink)
            .background(WafferTheme.cream.ignoresSafeArea())
            .navigationTitle(Text(LocalizedStringKey(title)))   // RTL-1: translated when Arabic is on
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.backward").fontWeight(.semibold)
                    }
                    .accessibilityLabel("Back")
                }
                if let trailing {
                    ToolbarItem(placement: .topBarTrailing) { trailing }
                }
            }
            .tint(WafferTheme.ink)
    }
}

// MARK: - Buttons (Figma Components › Button: 48 pt tall, radius 14, Label/Button 15 pt)

enum WafferButtonKind {
    case primary, secondary, outline, black, gold

    var foreground: Color {
        switch self {
        case .primary, .black, .gold: WafferTheme.white
        case .secondary, .outline: WafferTheme.ink
        }
    }

    var background: Color {
        switch self {
        case .primary: WafferTheme.red
        case .secondary: WafferTheme.beige
        case .outline: WafferTheme.card
        case .black: WafferTheme.night
        case .gold: WafferTheme.gold
        }
    }
}

struct WafferButtonStyle: ButtonStyle {
    let kind: WafferButtonKind

    func makeBody(configuration: Configuration) -> some View {
        WafferButtonBody(configuration: configuration, kind: kind)
    }
}

/// The look of every Waffer button. A view (not the style) reads isEnabled, so the
/// disabled look also works when another style reuses this one.
struct WafferButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: WafferButtonKind
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        configuration.label
            .wafferFont(.button)
            .foregroundStyle(isEnabled ? kind.foreground : WafferTheme.muted)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 18)
            .background(isEnabled ? kind.background : WafferTheme.beige,
                        in: .rect(cornerRadius: WafferTheme.buttonRadius))
            .overlay {
                if kind == .outline {
                    RoundedRectangle(cornerRadius: WafferTheme.buttonRadius).stroke(WafferTheme.border, lineWidth: 1)
                }
            }
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(.rect(cornerRadius: WafferTheme.buttonRadius))
    }
}

/// Kept so existing screens keep compiling; same as WafferButtonStyle(kind: .primary).
struct WafferPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        WafferButtonStyle(kind: .primary).makeBody(configuration: configuration)
    }
}

/// Kept so existing screens keep compiling; same as WafferButtonStyle(kind: .secondary).
struct WafferSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        WafferButtonStyle(kind: .secondary).makeBody(configuration: configuration)
    }
}

extension ButtonStyle where Self == WafferPrimaryButtonStyle {
    /// Red filled button.
    static var wafferPrimary: WafferPrimaryButtonStyle { .init() }
}

extension ButtonStyle where Self == WafferSecondaryButtonStyle {
    /// Beige button with dark text.
    static var wafferSecondary: WafferSecondaryButtonStyle { .init() }
}

extension ButtonStyle where Self == WafferButtonStyle {
    /// Card-coloured button with a thin border.
    static var wafferOutline: WafferButtonStyle { .init(kind: .outline) }
    /// Near-black button with white text.
    static var wafferBlack: WafferButtonStyle { .init(kind: .black) }
    /// Gold button with white text (rewards).
    static var wafferGold: WafferButtonStyle { .init(kind: .gold) }
}

// MARK: - Small shared components

/// Rounded thumbnail standing in for the offer photo until real images are added.
struct OfferThumbnail: View {
    let symbol: String
    /// The offer or business whose photo is shown; nil shows the symbol only.
    var photoID: UUID? = nil
    var size: CGFloat = 56
    var dimmed = false

    var body: some View {
        if let photoID {
            ArtworkView(symbol: symbol, photoID: photoID, cornerRadius: WafferTheme.smallRadius, symbolScale: 0.4)
                .frame(width: size, height: size)
                .saturation(dimmed ? 0 : 1)
                .opacity(dimmed ? 0.6 : 1)
        } else {
            RoundedRectangle(cornerRadius: WafferTheme.smallRadius)
                .fill(dimmed ? WafferTheme.beige : WafferTheme.goldSoft)
                .frame(width: size, height: size)
                .overlay {
                    Image(systemName: symbol)
                        .font(.system(size: size * 0.4))
                        .foregroundStyle(dimmed ? WafferTheme.muted : WafferTheme.gold)
                }
                .accessibilityHidden(true)
        }
    }
}

/// Coloured capsule, e.g. a status badge or "Ending soon".
struct Pill: View {
    let text: String
    let foreground: Color
    let background: Color

    var body: some View {
        Text(AppText.translated(text))
            .wafferFont(.captionStrong)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(background, in: .capsule)
    }
}

/// Figma Components › Pill: a selectable chip (red when on, beige when off).
struct ChoicePill: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(AppText.translated(title))
                .wafferFont(.body)
                .foregroundStyle(isOn ? WafferTheme.white : WafferTheme.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(isOn ? WafferTheme.red : WafferTheme.beige,
                            in: .rect(cornerRadius: WafferTheme.pillRadius))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Label / value row used in price summaries and order details. At the largest text sizes the
/// value goes under the label, so neither breaks inside a word; VoiceOver reads both together (REL-2).
struct DetailRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let label: String
    let value: String
    var valueColor: Color = WafferTheme.ink
    var bold = false

    var body: some View {
        let isStacked = typeSize.isAccessibilitySize
        let layout = isStacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout())
        layout {
            Text(AppText.translated(label))
                .fontWeight(bold ? .bold : .regular)
                .foregroundStyle(bold ? WafferTheme.ink : WafferTheme.muted)
            if !isStacked { Spacer() }
            Text(AppText.translated(value))
                .fontWeight(bold ? .bold : .semibold)
                .foregroundStyle(valueColor)
        }
        .font(bold ? .body : .subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Shared empty state: icon in a soft circle, serif title, message and an optional button.
struct WafferEmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title2.weight(.medium))
                .foregroundStyle(WafferTheme.red)
                .frame(width: 72, height: 72)
                .background(WafferTheme.redSoft, in: .circle)
                .accessibilityHidden(true)
            Text(AppText.translated(title))
                .wafferHeadlineFont(24)
                .foregroundStyle(WafferTheme.ink)
                .multilineTextAlignment(.center)
            Text(AppText.translated(message))
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(AppText.translated(actionTitle), action: action)
                    .buttonStyle(.wafferPrimary)
                    .padding(.top, 4)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
