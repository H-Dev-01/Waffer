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

enum WafferTheme {
    static let red = Color(hex: 0xCE1126)
    static let redSoft = Color(hex: 0xFBE6E9)
    static let green = Color(hex: 0x2E7D4F)
    static let greenSoft = Color(hex: 0xE6F1E7)
    static let gold = Color(hex: 0x8A6A1F)
    static let goldSoft = Color(hex: 0xF5E9CF)
    static let orange = Color(hex: 0xE0A53A)       // UNDO text on the dark toast
    static let beige = Color(hex: 0xF5EEE4)
    static let cream = Color(hex: 0xFFFDF7)
    static let border = Color(hex: 0xEBE4D8)
    static let ink = Color(hex: 0x1F1A17)
    static let muted = Color(hex: 0x8C827A)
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
            .background(.white, in: .rect(cornerRadius: WafferTheme.cornerRadius))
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

// MARK: - Buttons

struct WafferPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(isEnabled ? WafferTheme.red : WafferTheme.muted.opacity(0.5),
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
