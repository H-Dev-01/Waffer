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
    @Environment(\.dynamicTypeSize) private var typeSize

    let business: Business
    /// The offer the customer tapped; if nil, the business's current offer is shown.
    var preferredOffer: Offer?

    @State private var showingCode = false
    @State private var selectedItem: MenuItem?
    @State private var codeOffer: Offer?
    @State private var pendingCodeOffer: Offer?   // shown once the item sheet has closed
    /// The time the offer and the buttons are worked out for. Moved on when the shown offer
    /// ends, so an ended offer can't still be redeemed or ordered (#96).
    @State private var now = Date.now

    private var offer: Offer? {
        if let preferredOffer, !preferredOffer.isExpired(at: now) { return preferredOffer }
        return discovery.currentOffer(for: business, now: now)
    }

    private var items: [MenuItem] { discovery.items.filter { $0.business.id == business.id } }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                details
                    .padding(.top, -24)
                // At the largest text sizes the action bar would cover ~40% of the screen,
                // so it scrolls with the page instead (#91).
                if typeSize.isAccessibilitySize { actions }
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(WafferTheme.cream.ignoresSafeArea())
        // The navigation bar stays (with no background) so Back, share and the heart are always
        // on screen and the edge swipe goes back (#90).
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarRole(.editor)   // Back shows the chevron only
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareText) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share")
            }
            ToolbarItem(placement: .topBarTrailing) {
                let isFavourite = discovery.isFavourite(business)
                Button { discovery.toggleFavourite(business) } label: {
                    Image(systemName: isFavourite ? "heart.fill" : "heart")
                        .foregroundStyle(isFavourite ? WafferTheme.red : WafferTheme.ink)
                }
                .accessibilityLabel(isFavourite ? "Remove from favourites" : "Add to favourites")
                .sensoryFeedback(.selection, trigger: isFavourite)
            }
        }
        .tint(WafferTheme.ink)
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize { actions }
        }
        .onAppear { now = .now }
        .task(id: offer?.id) {
            // Wake up when the shown offer ends, so the page moves on (#96).
            guard let endsAt = offer?.endsAt else { return }
            let wait = endsAt.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            now = .now
        }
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

    // MARK: 1–2 Photo (Back, share and favourite are in the navigation bar, see `body`)

    private var hero: some View {
        ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 0, symbolScale: 0.3)
            .frame(height: 320)
    }

    private var shareText: String {
        if let offer { return "\(offer.title) at \(business.name) on Waffer" }
        return "\(business.name) on Waffer – homemade in \(business.area.name)"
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
                Text(business.name).wafferHeadlineFont(30).foregroundStyle(WafferTheme.ink)
                Text("By \(business.owner) · since \(String(business.sinceYear))")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
                // Stacked at the largest text sizes so the line doesn't break letter by letter (#91).
                AdaptiveStack(spacing: 6) { _ in
                    StarRating(rating: business.rating)
                    Text("\(business.ratingText) (\(business.reviewCountText) reviews) · \(business.area.name)")
                        .font(.subheadline).foregroundStyle(WafferTheme.muted)
                }
                // Stars and text read once, as one line.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(business.ratingText) out of 5 stars, \(business.reviewCount) reviews, \(business.area.name)")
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

            // 5 Fulfilment options (wrap onto a second line when the text is large, #91)
            FlowStack(spacing: 8) {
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
                            // Stacked at the largest text sizes so names aren't split (#91).
                            AdaptiveStack(spacing: 12) { isStacked in
                                ArtworkView(symbol: item.symbol, photoID: item.id, cornerRadius: 10).frame(width: 56, height: 56)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).font(.subheadline.weight(.semibold))
                                    Text(item.details).font(.caption).foregroundStyle(WafferTheme.muted)
                                        .lineLimit(isStacked ? nil : 2)
                                }
                                if !isStacked { Spacer() }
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
            Label("Earn 10 points per BD 1 on every order", systemImage: "star.fill")
                .font(.caption)
                .foregroundStyle(WafferTheme.muted)
                .labelStyle(PointsLabelStyle())
            Button("Redeem offer") {
                // Checked again on tap, in case the offer ended since the page was drawn (#96).
                guard let offer = liveOffer() else { return }
                codeOffer = offer
            }
            .buttonStyle(.wafferPrimary)
            .disabled(offer == nil)
            if offer != nil {
                Button("Order for pickup") {  // F03 (3.1)
                    guard let offer = liveOffer() else { return }
                    router.push(.reviewOrder(offer))
                }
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
    /// The shown offer if it hasn't ended; otherwise moves the page on and returns nil (#96).
    func liveOffer() -> Offer? {
        if let offer, !offer.isExpired() { return offer }
        now = .now
        return nil
    }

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
