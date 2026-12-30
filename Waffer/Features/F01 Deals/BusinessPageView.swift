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
    @Environment(PickupSettingsStore.self) private var pickupSettings
    @Environment(BasketStore.self) private var basket
    @Environment(\.dynamicTypeSize) private var typeSize

    let business: Business
    /// The offer the customer tapped; if nil, the offer ending soonest is selected.
    var preferredOffer: Offer?

    @State private var itemToAdd: MenuItem?
    @State private var codeOffer: Offer?
    /// The offer picked on the page, when the business has more than one.
    @State private var chosenOfferID: UUID?
    /// The time the offers and the buttons are worked out for. Moved on when an offer
    /// ends, so an ended offer can't still be redeemed or ordered (#96).
    @State private var now = Date.now

    /// Every live offer of this business: the tapped one first, then ending soonest.
    private var offers: [Offer] {
        var list = discovery.liveOffers(now: now)
            .filter { $0.business.id == business.id }
            .sorted { $0.endsAt < $1.endsAt }
        guard let preferredOffer else { return list }
        if let index = list.firstIndex(where: { $0.id == preferredOffer.id }) {
            list.insert(list.remove(at: index), at: 0)
        } else if !preferredOffer.isExpired(at: now),
                  !discovery.offers.contains(where: { $0.id == preferredOffer.id }) {
            list.insert(preferredOffer, at: 0)   // not in the catalogue, e.g. opened from elsewhere
        }
        return list
    }

    /// The offer the buttons at the bottom work on.
    private var offer: Offer? {
        offers.first { $0.id == chosenOfferID } ?? offers.first
    }

    private var items: [MenuItem] { discovery.items.filter { $0.business.id == business.id } }

    /// True when the basket holds items from this business (F11).
    private var hasBasket: Bool { basket.business?.id == business.id }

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
        .task(id: offers.map(\.endsAt).min()) {
            // Wake up when the next offer ends, so the page moves on (#96).
            guard let endsAt = offers.map(\.endsAt).min() else { return }
            let wait = endsAt.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            now = .now
        }
        .sheet(item: $codeOffer) { offer in
            OfferCodeSheet(offer: offer)
        }
        // F11: add to basket (Hussain Mohammed)
        .sheet(item: $itemToAdd) { item in
            AddToBasketSheet(item: item)
        }
    }

    // MARK: 1–2 Photo (Back, share and favourite are in the navigation bar, see `body`)

    private var hero: some View {
        ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 0, symbolScale: 0.3)
            .frame(height: 320)
    }

    private var shareText: String {
        if let offer { return AppText.string("\(offer.title) at \(business.name) on Waffer") }
        return AppText.string("\(business.name) on Waffer – homemade in \(AppText.translated(business.area.name))")
    }

    // MARK: 3–6 Details

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Pill(text: AppText.translated(business.category.rawValue), foreground: WafferTheme.red, background: WafferTheme.redSoft)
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
                    Text("\(business.ratingText) (\(business.reviewCountText) reviews) · \(Text(LocalizedStringKey(business.area.name)))")
                        .font(.subheadline).foregroundStyle(WafferTheme.muted)
                }
                // Stars and text read once, as one line.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(business.ratingText) out of 5 stars, \(business.reviewCount) reviews, \(Text(LocalizedStringKey(business.area.name)))")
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
                    Label(LocalizedStringKey(option.rawValue), systemImage: option.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.ink)
                        .labelStyle(FulfilmentLabelStyle())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                }
            }

            // 6 Offer boxes, one for each live offer
            offerList

            openingHours

            // Items made at home
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Made at home").font(.title3.weight(.bold)).padding(.top, 6)
                    ForEach(items) { item in
                        Button { itemToAdd = item } label: {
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
                        .accessibilityHint("Opens add to basket")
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
    private var offerList: some View {
        let offers = offers
        if offers.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("No offer right now").font(.headline)
                Text("Tap the heart to keep \(business.name) in your favourites.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
            }
            .wafferCard()
        } else {
            if offers.count > 1 {
                Text(offerCountText(offers.count)).font(.title3.weight(.bold)).padding(.top, 6)
            }
            ForEach(offers) { item in
                VStack(alignment: .leading, spacing: 0) {
                    // With a basket there are no offer buttons at the bottom to choose for.
                    offerBox(item, canChoose: offers.count > 1 && !hasBasket)
                    ReportOfferButton(offer: item)
                }
            }
        }
    }

    private func offerCountText(_ count: Int) -> String {
        AppText.isArabic ? AppText.arabicCount(count, one: "عرض واحد", two: "عرضان", few: "عروض", many: "عرضًا")
                         : "\(count) offers"
    }

    private func offerBox(_ offer: Offer, canChoose: Bool) -> some View {
        let isChosen = offer.id == self.offer?.id
        return TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(offer.badgeText)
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
                if canChoose {
                    if isChosen {
                        Label("Selected", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.ink)
                            .accessibilityLabel("Selected for redeem and pickup")
                    } else {
                        Button("Choose this offer", systemImage: "circle") { chosenOfferID = offer.id }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.ink)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WafferTheme.redSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius)
                .stroke(canChoose && isChosen ? WafferTheme.red : .clear, lineWidth: 2))
        }
    }

    // MARK: Opening hours

    /// The seller's hours (F09, screen 9.5): from Firestore once saved there, otherwise the
    /// ones saved on this phone.
    private var hours: [OpeningHours] {
        discovery.openingHours[business.id] ?? pickupSettings.settings(for: business)?.hours ?? []
    }

    private var openingHours: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Opening hours").font(.title3.weight(.bold)).padding(.top, 6)
            VStack(alignment: .leading, spacing: 8) {
                if hours.isEmpty {
                    Text("Opening hours not added yet").foregroundStyle(WafferTheme.muted)
                } else {
                    ForEach(hours) { day in
                        // Stacked at the largest text sizes (#91).
                        AdaptiveStack(spacing: 4) { isStacked in
                            Text(LocalizedStringKey(day.title)).fontWeight(.semibold)
                            if !isStacked { Spacer() }
                            Text(day.summary).foregroundStyle(WafferTheme.muted)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .font(.subheadline)
            .foregroundStyle(WafferTheme.ink)
            .wafferCard()
        }
    }

    /// "Ends in 3h 11m · Only 6 left"
    private func urgencyText(_ offer: Offer, now: Date) -> String {
        var text = offer.countdownText(at: now)
        if let left = offer.quantityLeft, left <= 10 { text += " · " + AppText.string("Only \(left) left") }
        return text
    }

    // MARK: 7–8 Actions

    private var canOrderForPickup: Bool {
        guard let offer else { return false }
        return offer.pickupAvailable && business.isTakingOrders && business.fulfilment.contains(.pickup)
    }

    /// Redeem and Order for pickup; with items in the basket, the basket bar instead
    /// (Figma: BusinessBasket).
    private var actions: some View {
        VStack(spacing: 10) {
            Label("Earn 10 points per BD 1 on every order", systemImage: "star.fill")
                .font(.caption)
                .foregroundStyle(WafferTheme.muted)
                .labelStyle(PointsLabelStyle())
            if hasBasket {
                BasketBar { router.push(.basket) }
            } else {
                offerButtons
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(.bar)
    }

    private var offerButtons: some View {
        VStack(spacing: 10) {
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
}

#Preview {
    NavigationStack {
        BusinessPageView(business: SampleData.ummAli, preferredOffer: SampleData.machboos)
    }
    .environment(DiscoveryStore())
    .environment(AppRouter())
    .environment(SavedOffersStore())
    .environment(PickupSettingsStore())
    .environment(BasketStore())
    .environment(ModerationStore())
}
