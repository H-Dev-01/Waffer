//
//  WafferTheme.swift
//  Waffer
//
//  Shared colours, styles and small components matching the final Figma
//  prototype: cream background, bordered white cards, beige chips and
//  secondary buttons, red primary buttons and serif headlines.
//

import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

extension Color {
    /// A colour that switches with Light / Dark appearance (Profile → Appearance).
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

enum WafferTheme {
    // Light values from the Figma prototype; dark values from the prototype's dark palette.
    static let red = Color(light: 0xCE1126, dark: 0xE8394F)
    static let redSoft = Color(light: 0xFBE6E9, dark: 0x3A1820)
    static let green = Color(light: 0x2E7D4F, dark: 0x4CC27A)
    static let greenSoft = Color(light: 0xE6F1E7, dark: 0x16301F)
    static let gold = Color(light: 0x8A6A1F, dark: 0xD9B25C)
    static let goldSoft = Color(light: 0xF5E9CF, dark: 0x3A2F18)
    static let orange = Color(light: 0xE0A53A, dark: 0xF0B550)    // UNDO text on the dark toast
    static let beige = Color(light: 0xF5EEE4, dark: 0x2A2629)
    static let cream = Color(light: 0xFFFDF7, dark: 0x0E0D0F)      // screen background
    static let card = Color(light: 0xFFFFFF, dark: 0x1C1A1E)       // cards, rows, sheets
    static let border = Color(light: 0xEBE4D8, dark: 0x34302F)
    static let ink = Color(light: 0x1F1A17, dark: 0xF2F2F5)        // main text
    static let muted = Color(light: 0x8C827A, dark: 0x9C9CA4)      // secondary text
    static let toast = Color(light: 0x1F1A17, dark: 0x3A3438)      // dark snackbar background
    static let cornerRadius: CGFloat = 16
}

extension Double {
    /// Bahraini dinar uses three decimal places, e.g. "BD 4.800".
    var bd: String { "BD " + formatted(.number.precision(.fractionLength(3))) }
}

extension Font {
    /// Serif headline used for success / empty states ("Order placed").
    static func wafferHeadline(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .bold, design: .serif)
    }
}

extension View {
    /// White card with a thin warm border.
    func wafferCard(padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius)
                .stroke(WafferTheme.border, lineWidth: 1))
    }

    /// Small uppercase section heading ("PICKUP TIME · TODAY").
    func sectionLabel() -> some View {
        font(.caption.weight(.semibold))
            .foregroundStyle(WafferTheme.muted)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Cream screen background and the prototype's centred title with a round back button.
    func wafferScreen(_ title: String, trailing: AnyView? = nil) -> some View {
        modifier(WafferScreenModifier(title: title, trailing: trailing))
    }
}

private struct WafferScreenModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let trailing: AnyView?

    func body(content: Content) -> some View {
        content
            .background(WafferTheme.cream.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left").fontWeight(.semibold)
                            .flipsForRightToLeftLayoutDirection(true)
                    }
                    .accessibilityLabel("Back")
                }
                if let trailing {
                    ToolbarItem(placement: .topBarTrailing) { trailing }
                        .sharedBackgroundVisibility(.hidden)
                }
            }
            .tint(WafferTheme.ink)
    }
}

// MARK: - Buttons

struct WafferPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isEnabled ? WafferTheme.red : WafferTheme.red.opacity(0.4),
                        in: .rect(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct WafferSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(WafferTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(WafferTheme.beige, in: .rect(cornerRadius: 14))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

extension ButtonStyle where Self == WafferPrimaryButtonStyle {
    static var wafferPrimary: WafferPrimaryButtonStyle { .init() }
}

extension ButtonStyle where Self == WafferSecondaryButtonStyle {
    static var wafferSecondary: WafferSecondaryButtonStyle { .init() }
}

// MARK: - Small shared components

/// Rounded thumbnail standing in for the offer photo until real images are added.
struct OfferThumbnail: View {
    let symbol: String
    var size: CGFloat = 56
    var dimmed = false

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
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

/// Coloured capsule, e.g. a status badge or "Ending soon".
struct Pill: View {
    let text: String
    let foreground: Color
    let background: Color

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(background, in: .capsule)
    }
}

/// Label / value row used in price summaries and order details.
struct DetailRow: View {
    let label: String
    let value: String
    var valueColor: Color = WafferTheme.ink
    var bold = false

    var body: some View {
        HStack {
            Text(label)
                .fontWeight(bold ? .bold : .regular)
                .foregroundStyle(bold ? WafferTheme.ink : WafferTheme.muted)
            Spacer()
            Text(value)
                .fontWeight(bold ? .bold : .semibold)
                .foregroundStyle(valueColor)
        }
        .font(bold ? .body : .subheadline)
    }
}
