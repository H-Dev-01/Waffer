//
//  OfferDetailPlaceholderView.swift
//  Waffer
//
//  TEMPORARY stand-in for the business / offer page (screen 1.6), which is
//  part of F01 (Ali Khalifa). It only exposes the two entry points that F03
//  and F08 need: "Order for pickup" and "Save". Replace it with F01's page
//  when that branch is merged, keeping those two buttons.
//

import SwiftUI

struct OfferDetailPlaceholderView: View {
    @Environment(AppRouter.self) private var router
    let offer: Offer

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                OfferThumbnail(symbol: offer.symbol, size: 120)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 6) {
                    Text(offer.title).font(.title2.bold())
                    Text("\(offer.business.name) · \(offer.business.category)")
                        .foregroundStyle(WafferTheme.muted)
                    Label(offer.expiryText(), systemImage: "clock")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(offer.isEndingSoon() ? WafferTheme.red : WafferTheme.muted)
                }
                HStack(spacing: 8) {
                    Text(offer.offerPrice.bd).font(.title3.bold()).foregroundStyle(WafferTheme.red)
                    if offer.discountPercent > 0 {
                        Text(offer.originalPrice.bd).strikethrough().foregroundStyle(WafferTheme.muted)
                    }
                }

                if offer.isExpired() {
                    Text("This offer has ended.")
                        .foregroundStyle(WafferTheme.muted)
                } else if offer.pickupAvailable {
                    // F03 entry point
                    Button("Order for pickup") { router.push(.reviewOrder(offer)) }
                        .buttonStyle(.wafferPrimary)
                } else {
                    Text("Pickup isn't available for this offer.")
                        .foregroundStyle(WafferTheme.muted)
                }

                // F08 entry point
                SaveOfferButton(offer: offer)
                    .buttonStyle(.wafferSecondary)

                Text("Placeholder for the F01 business page (screen 1.6).")
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
            }
            .padding(16)
        }
        .wafferScreen(offer.business.name)
    }
}
