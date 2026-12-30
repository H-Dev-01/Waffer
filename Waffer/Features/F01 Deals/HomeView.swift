//
//  HomeView.swift
//  Waffer
//
//  F01 – Screens 1.1 Home and 1.2 Home – Deals Feed
//  Figma: Home
//  Developer: Ali Khalifa (202303526) · Tester: Hasan Abbas (202305766)
//

import SwiftUI
import CoreLocation

struct HomeView: View {
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(LocationService.self) private var location
    @Environment(AppRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    @AppStorage("profile.firstName") private var firstName = ""

    @State private var feedCategory: BusinessCategory?
    @State private var showingAreaPicker = false
    @State private var showingInbox = false
    @State private var selectedItem: MenuItem?
    @State private var codeOffer: Offer?
    @State private var pendingCodeOffer: Offer?   // shown once the item sheet has closed
    /// Debug builds only: hides the selected category's offers so the empty state can be tested (#87).
    @State private var demoEmptyFeed = false

    private var reference: CLLocation { discovery.referenceLocation(user: location.location) }

    /// The area at the top: the one distances are measured from.
    private var shownArea: Area { discovery.shownArea(user: location.location) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                greeting
                searchBar
                // Left out when no banner offer is live, or it leaves an empty space.
                let featured = discovery.featuredOffers()
                if !featured.isEmpty {
                    BannerCarousel(offers: featured) { offer in
                        router.push(.offerDetail(offer))
                    }
                }
                ornament
                favourites
                dealsFeed
            }
            .padding(.vertical, 8)
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .refreshable { location.refresh() }
        .sheet(isPresented: $showingAreaPicker) {
            ChooseAreaSheet()
        }
        .sheet(isPresented: $showingInbox) {
            InboxSheet()
        }
        .sheet(item: $selectedItem, onDismiss: showPendingCode) { item in
            ItemSheet(item: item) { offer in
                pendingCodeOffer = offer
                selectedItem = nil
            }
        }
        .sheet(item: $codeOffer) { offer in
            OfferCodeSheet(offer: offer)
        }
    }

    // MARK: 1–2 Area selector, notifications, avatar

    private var header: some View {
        // At the largest text sizes the area gets its own line, so "Muharraq" isn't split (#91).
        AdaptiveStack(alignment: .center) { isStacked in
            areaButton
            if !isStacked { Spacer() }
            HStack(spacing: 8) {
                bellButton
                avatarButton
            }
        }
        .padding(.horizontal, 16)
    }

    private var areaButton: some View {
        Button { showingAreaPicker = true } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your location").font(.caption).foregroundStyle(WafferTheme.muted)
                HStack(spacing: 4) {
                    Image(systemName: "mappin.circle").foregroundStyle(WafferTheme.red)
                    Text(LocalizedStringKey(shownArea.name)).font(.headline)
                    Image(systemName: "chevron.down").font(.caption.weight(.bold))
                }
                .foregroundStyle(WafferTheme.ink)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Area, \(Text(LocalizedStringKey(shownArea.name)))")
        .accessibilityHint("Choose another area")
    }

    private var bellButton: some View {
        Button { showingInbox = true } label: {
            Image(systemName: "bell")
                .font(.title3)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(WafferTheme.ink)
                .frame(width: 44, height: 44)
                .background(WafferTheme.beige, in: .circle)
                .overlay(alignment: .topTrailing) {
                    if !discovery.endingSoonOffers().isEmpty {
                        Circle().fill(WafferTheme.red).frame(width: 9, height: 9)
                            .padding([.top, .trailing], 10)   // padding, not offset, so it mirrors in Arabic
                    }
                }
        }
        .accessibilityLabel("Notifications")
    }

    private var avatarButton: some View {
        Button { router.selectedTab = .profile } label: {
            Text(initials)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                // The circle is a fixed 44 pt, so the initials stop growing at xxxLarge (#91).
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(WafferTheme.white)
                .frame(width: 44, height: 44)
                .background(WafferTheme.red, in: .circle)
        }
        .accessibilityLabel("Profile")
    }

    private var initials: String {
        let letters = firstName.split(separator: " ").compactMap(\.first).prefix(2)
        return letters.isEmpty ? "W" : String(letters).uppercased()
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(firstName.isEmpty ? LocalizedStringKey("Craving something homemade?")
                                   : "Craving something homemade, \(firstName.split(separator: " ").first ?? "")?")
                .wafferHeadlineFont(30)
                .foregroundStyle(WafferTheme.ink)
            Text("Cooked, baked and made by hand in Bahraini homes.")
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
        }
        .padding(.horizontal, 16)
    }

    // MARK: 3 Search bar

    private var searchBar: some View {
        Button { router.push(.search) } label: {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                Text("Search machboos, halwa, bakhoor…")
                Spacer()
            }
            .font(.body)
            .foregroundStyle(WafferTheme.muted)
            .padding(.horizontal, 16)
            // Grows with the text so the placeholder isn't cut off at the largest sizes.
            .padding(.vertical, 8)
            .frame(minHeight: 50)
            .background(WafferTheme.beige, in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .accessibilityLabel("Search businesses and items")
    }

    private var ornament: some View {
        HStack(spacing: 10) {
            Rectangle().fill(WafferTheme.border).frame(height: 1)
            Image(systemName: "diamond").font(.caption2).foregroundStyle(WafferTheme.gold)
            Rectangle().fill(WafferTheme.border).frame(height: 1)
        }
        .padding(.horizontal, 16)
        .accessibilityHidden(true)
    }

    // MARK: 5 Homemade favourites

    private var favourites: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Homemade favourites") {
                Button("See all") { router.push(.search) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                // A plain HStack: in Arabic the lazy one jumped to its far end while Home scrolled.
                HStack(alignment: .top, spacing: 12) {
                    // Cards get wider and names wrap at the largest text sizes, instead of "Math…".
                    let isLarge = typeSize.isAccessibilitySize
                    let cardWidth: CGFloat = isLarge ? 260 : 148
                    ForEach(discovery.favouriteItems) { item in
                        Button { selectedItem = item } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                ArtworkView(symbol: item.symbol, photoID: item.id)
                                    .frame(width: cardWidth, height: 148)
                                Text(item.name).font(.subheadline.weight(.semibold)).lineLimit(isLarge ? nil : 1)
                                Text(item.business.name).font(.caption).foregroundStyle(WafferTheme.muted)
                                    .lineLimit(isLarge ? nil : 1)
                                Text(item.price.bd).font(.subheadline.weight(.bold)).foregroundStyle(WafferTheme.red)
                            }
                            .frame(width: cardWidth, alignment: .leading)
                            .foregroundStyle(WafferTheme.ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }

    // MARK: 1.2 Deals feed

    private var dealsFeed: some View {
        let deals = demoEmptyFeed ? [] : discovery.homeFeed(category: feedCategory, from: reference)
        return VStack(alignment: .leading, spacing: 14) {
            // "you" only when the distances really come from the customer's location.
            let nearYou = discovery.usesLocation(of: location.location)
            SectionHeader(title: nearYou ? LocalizedStringKey("Deals near you")
                                         : "Deals near \(Text(LocalizedStringKey(discovery.selectedArea.name)))") {
                Button {
                    openMap()
                } label: {
                    Label("Map", systemImage: "map")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(WafferTheme.redSoft, in: .capsule)
                }
                .accessibilityHint("Opens the nearby deals map")
            }
            CategoryPills(selection: $feedCategory)
                .onChange(of: feedCategory) { demoEmptyFeed = false }

            #if DEBUG
            // Every sample category has a live offer, so testers can't otherwise reach
            // the "No … offers right now" state (QA-F01 #87). Not in release builds.
            if feedCategory != nil, !demoEmptyFeed {
                Button("Demo: hide this category's offers") { demoEmptyFeed = true }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
                    .padding(.horizontal, 16)
            }
            #endif

            LazyVStack(spacing: 14) {
                if deals.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: feedCategory?.symbol ?? "tag")
                            .font(.title).foregroundStyle(WafferTheme.red)
                        Group {
                            if let feedCategory {
                                Text("No \(Text(LocalizedStringKey(feedCategory.rawValue))) offers right now")
                            } else {
                                Text("No offers right now")
                            }
                        }
                        .font(.headline)
                        Button("Show all offers") {
                            feedCategory = nil
                            demoEmptyFeed = false
                        }
                            .foregroundStyle(WafferTheme.red)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                }
                ForEach(deals) { offer in
                    Button { router.push(.offerDetail(offer)) } label: {
                        DealCard(offer: offer,
                                 distance: DiscoveryStore.distanceText(discovery.distance(to: offer.business, from: reference)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// The first visit explains why location is needed (6.1); after that, go straight to the map (6.2).
    private func openMap() {
        if location.isAuthorized || location.hasSeenExplanation {
            router.push(.nearbyMap)
        } else {
            router.push(.locationPermission)
        }
    }
}

// MARK: - 4 Banner carousel

struct BannerCarousel: View {
    let offers: [Offer]
    let onSelect: (Offer) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverOn
    /// The app's direction. The carousel itself always scrolls left to right (see `body`).
    @Environment(\.layoutDirection) private var direction

    @State private var currentID: UUID?
    @State private var isInteracting = false
    /// Height each banner's text needs; the carousel uses the tallest so no title is cut off (#93).
    @State private var textHeights: [UUID: CGFloat] = [:]

    /// The banner's height in the design; it only grows when the text needs more room.
    private let designHeight: CGFloat = 172

    /// Restarts the auto-advance task when the offers or the accessibility settings change.
    private struct AutoScrollKey: Hashable {
        let offerIDs: [UUID]
        let isPaused: Bool
    }

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(offers) { offer in
                        banner(offer)
                            .environment(\.layoutDirection, direction)   // Arabic text stays right to left
                            .containerRelativeFrame(.horizontal) { width, _ in width - 48 }
                            .id(offer.id)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $currentID)
            .onScrollPhaseChange { _, phase in isInteracting = phase != .idle }
            .frame(height: max(designHeight, textHeights.values.max() ?? 0))

            // Page dots
            HStack(spacing: 5) {
                ForEach(offers) { offer in
                    Capsule()
                        .fill(offer.id == (currentID ?? offers.first?.id) ? WafferTheme.red : WafferTheme.border)
                        .frame(width: offer.id == (currentID ?? offers.first?.id) ? 22 : 6, height: 6)
                }
            }
            .animation(.snappy, value: currentID)
            .accessibilityHidden(true)
        }
        // RTL-1: with `scrollPosition` and `.viewAligned`, a right-to-left carousel froze the app
        // in Arabic, so it scrolls left to right in both languages; each banner keeps the app's direction.
        .environment(\.layoutDirection, .leftToRight)
        // Stays still with Reduce Motion or VoiceOver on, so the banner doesn't change under the user (#92).
        .task(id: AutoScrollKey(offerIDs: offers.map(\.id), isPaused: reduceMotion || voiceOverOn)) {
            guard !reduceMotion, !voiceOverOn else { return }
            await autoScroll()
        }
    }

    private func banner(_ offer: Offer) -> some View {
        Button { onSelect(offer) } label: {
            ZStack(alignment: .bottomLeading) {
                ArtworkView(symbol: offer.symbol, photoID: offer.id, cornerRadius: 18, symbolScale: 0.0)
                LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                    .clipShape(.rect(cornerRadius: 18))
                Image(systemName: offer.symbol)
                    .font(.system(size: 64))
                    .foregroundStyle(.white.opacity(0.25))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(18)
                VStack(alignment: .leading, spacing: 10) {
                    if let tag = offer.featuredTag {
                        Text(AppText.translated(tag))
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(WafferTheme.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(hex: 0xB4873A), in: .rect(cornerRadius: 6))
                    }
                    Text("\(offer.title) from \(offer.business.name)")
                        .wafferHeadlineFont(22)
                        .foregroundStyle(WafferTheme.white)
                        .multilineTextAlignment(.leading)
                    Text(offer.business.isTakingOrders && offer.pickupAvailable ? "Order now" : "View offer")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(WafferTheme.card, in: .capsule)
                }
                .padding(18)
                // Text stops growing at xxxLarge, as in bug #79, so the banner stays a banner (#91).
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    textHeights[offer.id] = height
                }
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(WafferTheme.red).frame(height: 4)
                    .clipShape(.rect(bottomLeadingRadius: 18, bottomTrailingRadius: 18))
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the business page")
    }

    /// Advances every 4 seconds; pauses while the user is swiping.
    /// Not started at all with Reduce Motion or VoiceOver on (see `body`).
    private func autoScroll() async {
        guard offers.count > 1 else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, !isInteracting else { continue }
            let index = offers.firstIndex { $0.id == currentID } ?? 0
            withAnimation(.easeInOut(duration: 0.5)) {
                currentID = offers[(index + 1) % offers.count].id
            }
        }
    }
}

// MARK: - Notifications inbox (bell)

/// Minimal inbox: reminders for offers ending within 24 hours.
struct InboxSheet: View {
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let ending = discovery.endingSoonOffers()
                if ending.isEmpty {
                    ContentUnavailableView("You're all caught up", systemImage: "bell",
                                           description: Text("Offers ending soon will show here."))
                } else {
                    Section("Ending soon") {
                        ForEach(ending) { offer in
                            HStack(spacing: 12) {
                                OfferThumbnail(symbol: offer.symbol, photoID: offer.id, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(offer.title).font(.subheadline.weight(.semibold))
                                    Text("\(offer.business.name) · \(offer.expiryText())")
                                        .font(.caption).foregroundStyle(WafferTheme.red)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Notifications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .tint(WafferTheme.red)
    }
}

extension DiscoveryStore {
    func endingSoonOffers(now: Date = .now) -> [Offer] {
        liveOffers(now: now).filter { $0.isEndingSoon(at: now) }.sorted { $0.endsAt < $1.endsAt }
    }
}

private extension HomeView {
    func showPendingCode() {
        codeOffer = pendingCodeOffer
        pendingCodeOffer = nil
    }
}

#Preview {
    NavigationStack { HomeView() }
        .environment(DiscoveryStore())
        .environment(LocationService())
        .environment(AppRouter())
        .environment(SavedOffersStore())
}
