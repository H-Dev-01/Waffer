//
//  OrderComponents.swift
//  Waffer
//
//  F03 – shared pieces used by Order Placed, My Orders and Order Status:
//  status badge, four-step timeline and pickup QR code.
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI
import CoreImage.CIFilterBuiltins

struct StatusBadge: View {
    let status: OrderStatus

    var body: some View {
        Pill(text: status.rawValue, foreground: status.badgeForeground, background: status.badgeBackground)
            .accessibilityLabel("Status: \(AppText.translated(status.rawValue))")
    }
}

/// Placed → Accepted → Ready → Collected (screen 3.5, element 2).
/// A rejected or cancelled order stops at Placed (screen 3.6, element 1).
struct StatusTimeline: View {
    let status: OrderStatus
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Grows with the text size, so the tick always fits inside its circle (Ali's test on #75).
    @ScaledMetric(relativeTo: .caption) private var scaledCircle: CGFloat = 24

    private var reachedIndex: Int {
        switch status {
        case .placed, .rejected, .cancelled: 0
        case .accepted: 1
        case .ready: 2
        case .collected: 3
        }
    }

    var body: some View {
        Group {
            // At accessibility sizes four labels don't fit side by side, so the steps go
            // under each other and every label stays whole.
            if dynamicTypeSize.isAccessibilitySize { verticalTimeline } else { horizontalTimeline }
        }
        .wafferCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Order progress: \(AppText.translated(status.rawValue))")
        .animation(.easeInOut, value: status)
    }

    private var horizontalTimeline: some View {
        let steps = OrderStatus.timeline
        let size = min(scaledCircle, 32)
        return VStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, _ in
                    circle(done: index <= reachedIndex, size: size)
                    if index < steps.count - 1 {
                        Rectangle()
                            .fill(index < reachedIndex ? WafferTheme.red : WafferTheme.border)
                            .frame(height: 2)
                    }
                }
            }
            .padding(.horizontal, 12)
            HStack {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    Text(LocalizedStringKey(step.rawValue))
                        .font(.caption.weight(index == reachedIndex ? .bold : .regular))
                        .foregroundStyle(index == reachedIndex ? WafferTheme.ink : WafferTheme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private var verticalTimeline: some View {
        let steps = OrderStatus.timeline
        let size = min(scaledCircle, 44)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(spacing: 12) {
                    circle(done: index <= reachedIndex, size: size)
                    Text(LocalizedStringKey(step.rawValue))
                        .font(.body.weight(index == reachedIndex ? .bold : .regular))
                        .foregroundStyle(index == reachedIndex ? WafferTheme.ink : WafferTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if index < steps.count - 1 {
                    Rectangle()
                        .fill(index < reachedIndex ? WafferTheme.red : WafferTheme.border)
                        .frame(width: 2, height: 16)
                        .padding(.leading, (size - 2) / 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func circle(done: Bool, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(done ? WafferTheme.red : WafferTheme.card)
                .overlay(Circle().stroke(done ? WafferTheme.red : WafferTheme.muted.opacity(0.5), lineWidth: 1.5))
            if done {
                // Sized from the circle, not the text size, so it can't spill out.
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.45, weight: .bold))
                    .foregroundStyle(WafferTheme.white)
            }
        }
        .frame(width: size, height: size)
    }
}

/// QR code for the pickup code, generated on device with Core Image.
struct PickupQRCode: View {
    let text: String

    var body: some View {
        if let image = Self.makeImage(text) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .accessibilityLabel("Pickup QR code")
        } else {
            Image(systemName: "qrcode").resizable().scaledToFit()
        }
    }

    /// Created once and reused: a CIContext is expensive to make (review fix).
    private static let context = CIContext()

    private static func makeImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

extension PickupOrder {
    /// "Today, 6:30 PM" / "Tomorrow, 10:00 AM" / "Mon 17 Nov, 1:00 PM".
    var friendlyPickupTime: String {
        let time = AppText.time(pickupTime)
        let calendar = Calendar.current
        if calendar.isDateInToday(pickupTime) { return AppText.string("Today, \(time)") }
        if calendar.isDateInTomorrow(pickupTime) { return AppText.string("Tomorrow, \(time)") }
        if calendar.isDateInYesterday(pickupTime) { return AppText.string("Yesterday, \(time)") }
        return pickupTime.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(AppText.locale)) + (AppText.isArabic ? "، " : ", ") + time
    }
}
