//
//  OfferCodeSheet.swift
//  Waffer
//
//  F01 – Screen 1.7 Offer Code, and the quick item sheet from Home
//  Figma: Overlay/Code · Umm Ali's Kitchen, Overlay/Item · Mathrooba pot
//  Developer: Ali Khalifa (202303526)
//

import SwiftUI

/// The in-person code changes every five minutes so screenshots can't be reused.
enum RedemptionCode {
    static let lifetime: TimeInterval = 5 * 60

    /// e.g. "WFR-UMMA-2048". The letters name the business; the number depends on the offer too,
    /// so two offers from the same business almost always show different codes at the same time.
    static func code(for offer: Offer, at date: Date = .now) -> String {
        let window = UInt64(date.timeIntervalSince1970 / lifetime)
        let seed = (offer.business.name + "|" + offer.itemName + "|" + offer.title)
            .unicodeScalars.reduce(UInt64(7)) { $0 &* 31 &+ UInt64($1.value) }
        let number = (window &* 2_654_435_761 &+ seed) % 9000 + 1000
        let letters = offer.business.name.uppercased().filter(\.isLetter).prefix(4)
        return "WFR-\(letters)-\(number)"
    }

    static func secondsUntilRefresh(at date: Date = .now) -> Int {
        let elapsed = date.timeIntervalSince1970.truncatingRemainder(dividingBy: lifetime)
        return max(1, Int(lifetime - elapsed))
    }
}

struct OfferCodeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let offer: Offer

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let code = RedemptionCode.code(for: offer, at: context.date)
            let remaining = RedemptionCode.secondsUntilRefresh(at: context.date)
            // No code once the offer ends, even if the sheet was already open (#96).
            let hasEnded = offer.isExpired(at: context.date)

            // Scrolls when the text is too big for the sheet, so nothing is cut off (#91).
            ScrollView {
                VStack(spacing: 14) {
                    // 1 Offer title
                    VStack(spacing: 4) {
                        Text(offer.title).font(.title3.weight(.bold)).multilineTextAlignment(.center)
                        Text(hasEnded ? offer.business.name : AppText.string("\(offer.business.name). Show this code at pickup."))
                            .font(.subheadline).foregroundStyle(WafferTheme.muted)
                    }

                    if hasEnded {
                        VStack(spacing: 8) {
                            Image(systemName: "clock.badge.xmark")
                                .font(.system(size: 56))
                                .foregroundStyle(WafferTheme.muted)
                                .accessibilityHidden(true)
                            Text("This offer has ended").font(.headline)
                            Text("Its code can't be used any more.")
                                .font(.subheadline).foregroundStyle(WafferTheme.muted)
                        }
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 40)
                    } else {
                        // 2 QR code (reuses F03's generator)
                        PickupQRCode(text: code)
                            .frame(width: 150, height: 150)
                            .padding(8)
                            .background(WafferTheme.card, in: .rect(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(WafferTheme.border))

                        // 3 Text code and timer
                        Text(code)
                            .font(.system(.title3, design: .monospaced).weight(.bold))
                            .kerning(2)
                            // The code must always be shown whole: shrink it rather than truncate (#91).
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .contentTransition(.numericText())
                            .animation(.default, value: code)
                            .accessibilityLabel("Code \(code.map(String.init).joined(separator: " "))")
                        // The time is one piece, or Arabic shows its two halves the wrong way round.
                        let time = "\(remaining / 60):\(String(format: "%02d", remaining % 60))"
                        Text("Code refreshes in \(time)")
                            .font(.caption).foregroundStyle(WafferTheme.muted)
                            .monospacedDigit()

                        // 4 What happens next. The seller side has no scanner, so the sheet doesn't
                        // say it is waiting for a scan (the same decision as for vouchers, #106).
                        Label("The seller checks this code before you pay", systemImage: "checkmark.shield")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.muted)
                            .multilineTextAlignment(.center)
                    }

                    // 5 Done
                    Button("Done") { dismiss() }
                        .buttonStyle(.wafferPrimary)
                        .padding(.top, 4)
                }
                .padding(20)
                .padding(.top, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(580)])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }
}

/// Quick item sheet from "Homemade favourites" (screen 1.1, element 5).
struct ItemSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    let item: MenuItem
    let onUseOffer: (Offer) -> Void

    /// The time the offer is worked out for. Moved on when the shown offer ends, so an ended
    /// offer can't still be used from a sheet that was left open (#96).
    @State private var now = Date.now

    var body: some View {
        // The offer for this item, not just the business's soonest-ending one (#89).
        let offer = discovery.offer(for: item, now: now)
        // Scrolls, and stacks its rows, at the largest text sizes so nothing is cut off (#91).
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ArtworkView(symbol: item.symbol, photoID: item.id, cornerRadius: 16)
                    .frame(height: 200)
                AdaptiveStack { isStacked in
                    Text(item.name).font(.title3.weight(.bold))
                    if !isStacked { Spacer() }
                    Text(item.price.bd).font(.headline).foregroundStyle(WafferTheme.red)
                }
                Text(details(hasOffer: offer != nil))
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)
                AdaptiveStack(spacing: 12) { _ in
                    Button("Close") { dismiss() }
                        .buttonStyle(.wafferSecondary)
                    if let offer {
                        Button("Use offer") {
                            // Checked again on tap, in case the offer ended since the sheet was drawn (#96).
                            guard !offer.isExpired() else {
                                now = .now
                                return
                            }
                            onUseOffer(offer)
                        }
                        .buttonStyle(.wafferPrimary)
                    } else {
                        Button("View business") {
                            dismiss()
                            router.push(.business(item.business))
                        }
                        .buttonStyle(.wafferPrimary)
                    }
                }
                .padding(.top, 4)
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .task(id: offer?.id) {
            // Wake up when the shown offer ends, so the sheet moves on (#96).
            guard let endsAt = offer?.endsAt else { return }
            let wait = endsAt.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            now = .now
        }
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(480)])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }

    /// The seller's own words, then who makes it and how to use today's offer.
    private func details(hasOffer: Bool) -> String {
        var sentences = [item.details, AppText.string("Made at home by \(item.business.name).")]
        if hasOffer {
            sentences.append(AppText.string("Show your Waffer code at pickup or to the driver to use today's offer."))
        }
        return sentences.filter { !$0.isEmpty }.joined(separator: " ")
    }
}

#Preview {
    Color.gray.sheet(isPresented: .constant(true)) {
        OfferCodeSheet(offer: SampleData.machboos)
    }
}
