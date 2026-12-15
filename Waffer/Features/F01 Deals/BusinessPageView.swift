//
//  BusinessPageView.swift
//  Waffer
//
//  F01 – Screen 1.6 Business Page and Offer Details
//  Figma: Business/Umm Ali's Kitchen (and the other Business/* frames)
//  Developer: Ali Khalifa (202303526) · Tester: Hasan Abbas (202305766)
//

import SwiftUI

struct BusinessPageView: View {
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    let business: Business
    /// The offer the customer tapped; if nil, the business's current offer is shown.
    var preferredOffer: Offer?

    @State private var showingCode = false
    @State private var selectedItem: MenuItem?
    @State private var codeOffer: Offer?
    @State private var pendingCodeOffer: Offer?   // shown once the item sheet has closed

    private var offer: Offer? {
        if let preferredOffer, !preferredOffer.isExpired() { return preferredOffer }
        return discovery.currentOffer(for: business)
    }

    private var items: [MenuItem] { discovery.items.filter { $0.business.id == business.id } }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                details
                    .padding(.top, -24)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) { actions }
        .sheet(item: $codeOffer) { offer in
            OfferCodeSheet(offer: offer)
        }
        .sheet(item: $selectedItem, onDismiss: showPendingCode) { item in
            ItemSheet(item: item) { offer in
                pendingCodeOffer = offer
                selectedItem = nil
            }
        }
    }

    // MARK: 1–2 Photo, back, share and favourite

    private var hero: some View {
        ArtworkView(symbol: business.symbol, cornerRadius: 0, symbolScale: 0.3)
            .frame(height: 320)
            .overlay(alignment: .top) {
                HStack(spacing: 12) {
                    circleButton("chevron.left", label: "Back") { dismiss() }
                    Spacer()
                    ShareLink(item: shareText) {
                        circleIcon("square.and.arrow.up")
                    }
                    .accessibilityLabel("Share")
                    circleButton(discovery.isFavourite(business) ? "heart.fill" : "heart",
                                 label: discovery.isFavourite(business) ? "Remove from favourites" : "Add to favourites",
                                 tint: discovery.isFavourite(business) ? WafferTheme.red : WafferTheme.ink) {
                        discovery.toggleFavourite(business)
                    }
                    .sensoryFeedback(.selection, trigger: discovery.isFavourite(business))
                }
                .padding(.horizontal, 16)
                .padding(.top, 60)
            }
    }

    private var shareText: String {
        if let offer { return "\(offer.title) at \(business.name) on Waffer" }
        return "\(business.name) on Waffer – homemade in \(business.area.name)"
    }

    private func circleButton(_ symbol: String, label: String, tint: Color = WafferTheme.ink,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) { circleIcon(symbol, tint: tint) }
            .accessibilityLabel(label)
    }

    private func circleIcon(_ symbol: String, tint: Color = WafferTheme.ink) -> some View {
        Image(systemName: symbol)
            .font(.body.weight(.semibold))
            .foregroundStyle(tint)
            .frame(width: 44, height: 44)
            .background(WafferTheme.card, in: .circle)
            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }

    // MARK: 3–6 Details

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Pill(text: business.category.rawValue, foreground: WafferTheme.red, background: WafferTheme.redSoft)
                Text(business.isTakingOrders ? "Taking orders" : "Not taking orders today")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(business.isTakingOrders ? WafferTheme.green : WafferTheme.muted)
            }

            // 3 Name and rating
            VStack(alignment: .leading, spacing: 6) {
                Text(business.name).font(.wafferHeadline(30)).foregroundStyle(WafferTheme.ink)
                Text("By \(business.owner) · since \(String(business.sinceYear))")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
                HStack(spacing: 6) {
                    StarRating(rating: business.rating)
                    Text("\(business.ratingText) (\(business.reviewCountText) reviews) · \(business.area.name)")
                        .font(.subheadline).foregroundStyle(WafferTheme.muted)
                }
            }

            // 4 Registered home business badge
            if business.isRegistered {
                Label("Registered home business", systemImage: "checkmark.seal.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.goldDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(WafferTheme.goldSoft, in: .rect(cornerRadius: 8))
                    .accessibilityHint("Holds a valid home-business licence")
            }

            // 5 Fulfilment options
            HStack(spacing: 8) {
                ForEach(Fulfilment.allCases.filter { business.fulfilment.contains($0) }, id: \.self) { option in
                    Label(option.rawValue, systemImage: option.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.ink)
                        .labelStyle(FulfilmentLabelStyle())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                }
            }

            // 6 Offer box
            offerBox

            // Items made at home
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Made at home").font(.title3.weight(.bold)).padding(.top, 6)
                    ForEach(items) { item in
                        Button { selectedItem = item } label: {
                            HStack(spacing: 12) {
                                ArtworkView(symbol: item.symbol, cornerRadius: 10).frame(width: 56, height: 56)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).font(.subheadline.weight(.semibold))
                                    Text(item.details).font(.caption).foregroundStyle(WafferTheme.muted).lineLimit(2)
                                }
                                Spacer()
                                Text(item.price.bd).font(.subheadline.weight(.bold)).foregroundStyle(WafferTheme.red)
                            }
                            .foregroundStyle(WafferTheme.ink)
                            .wafferCard(padding: 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(16)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WafferTheme.cream, in: .rect(topLeadingRadius: 24, topTrailingRadius: 24))
    }

    @ViewBuilder
    private var offerBox: some View {
        if let offer {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        Text(offer.badge)
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(WafferTheme.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(WafferTheme.red, in: .rect(cornerRadius: 6))
                        Spacer()
                        // F08: save this offer (Husain Jaafar)
                        SaveOfferButton(offer: offer)
                            .labelStyle(.iconOnly)
                            .font(.title3)
                            .foregroundStyle(WafferTheme.red)
                    }
                    Text(offer.title).font(.title3.weight(.bold)).foregroundStyle(WafferTheme.ink)
                    if !offer.terms.isEmpty {
                        Text(offer.terms).font(.subheadline).foregroundStyle(WafferTheme.muted)
                    }
                    Label(urgencyText(offer, now: context.date), systemImage: "clock")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.red)
                        .padding(.top, 2)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WafferTheme.redSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("No offer right now").font(.headline)
                Text("Tap the heart to follow \(business.name) and hear about the next one.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
            }
            .wafferCard()
        }
    }

    /// "Ends in 3h 11m · Only 6 left"
    private func urgencyText(_ offer: Offer, now: Date) -> String {
        var text = offer.countdownText(at: now)
        if let left = offer.quantityLeft, left <= 10 { text += " · Only \(left) left" }
        return text
    }

    // MARK: 7–8 Actions

    private var canOrderForPickup: Bool {
        guard let offer else { return false }
        return offer.pickupAvailable && business.isTakingOrders && business.fulfilment.contains(.pickup)
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Label("Earn 50 points on every order", systemImage: "star.fill")
                .font(.caption)
                .foregroundStyle(WafferTheme.muted)
                .labelStyle(PointsLabelStyle())
            Button("Redeem offer") { codeOffer = offer }
                .buttonStyle(.wafferPrimary)
                .disabled(offer == nil)
            if let offer {
                Button("Order for pickup") { router.push(.reviewOrder(offer)) }  // F03 (3.1)
                    .buttonStyle(.wafferSecondary)
                    .disabled(!canOrderForPickup)
                if !canOrderForPickup {
                    Text(business.isTakingOrders ? "This offer isn't available for pickup."
                                                 : "\(business.name) isn't taking orders today.")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(.bar)
    }
}

private struct FulfilmentLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.foregroundStyle(WafferTheme.red)
            configuration.title
        }
    }
}

private struct PointsLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(WafferTheme.star)
            configuration.title
        }
    }
}

private extension BusinessPageView {
    func showPendingCode() {
        codeOffer = pendingCodeOffer
        pendingCodeOffer = nil
    }
}

#Preview {
    NavigationStack {
        BusinessPageView(business: SampleData.ummAli, preferredOffer: SampleData.machboos)
    }
    .environment(DiscoveryStore())
    .environment(AppRouter())
    .environment(SavedOffersStore())
}
