//
//  NearbyMapView.swift
//  Waffer
//
//  F06 – Screen 6.2 Nearby Map (advanced feature: MapKit + Core Location)
//  Figma: Map
//  Developer: Ali Khalifa (202303526) · Tester: Hussain Mohammed (202402183)
//

import SwiftUI
import MapKit

struct NearbyMapView: View {
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(LocationService.self) private var location
    @Environment(AppRouter.self) private var router
    @Environment(PickupSettingsStore.self) private var pickupSettings
    @Environment(\.dismiss) private var dismiss

    @State private var category: BusinessCategory?
    @State private var camera: MapCameraPosition = .automatic
    @State private var focusedID: UUID?          // the business card in view
    @State private var keepCamera = false        // true while the app (not a swipe) changes the card
    @GestureState(resetTransaction: Transaction(animation: .snappy)) private var drag: CGFloat = 0
    @State private var showingAreaPicker = false
    @State private var showingLocationOff = false
    @State private var now = Date.now            // for "accepting orders now"
    @ScaledMetric(relativeTo: .body) private var scaledButtonSize = 44.0
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction   // RTL-1: see businessCards

    /// Round buttons grow with the text, but not so much that they squeeze the area field.
    private var buttonSize: CGFloat { min(scaledButtonSize, 56) }

    private var reference: CLLocation { discovery.referenceLocation(user: location.location) }

    /// What VoiceOver reads for a pin: the business, its offer and whether it takes orders.
    private func pinLabel(_ business: Business) -> String {
        "\(business.name), \(discovery.currentOffer(for: business)?.title ?? AppText.string("No offer right now")), "
            + (isAccepting(business) ? AppText.string("Accepting orders now") : AppText.string("Not taking orders now"))
    }

    private func isAccepting(_ business: Business) -> Bool {
        business.isAcceptingOrders(with: pickupSettings.settings(for: business), at: now)
    }

    /// Businesses of the chosen type, nearest first.
    private var businesses: [Business] {
        discovery.businesses(in: category)
            .sorted { discovery.distance(to: $0, from: reference) < discovery.distance(to: $1, from: reference) }
    }

    /// Show "You are here" only when the user is actually in Bahrain.
    private var showsUserLocation: Bool {
        guard location.isAuthorized, let user = location.location else { return false }
        return DiscoveryStore.isInBahrain(user)
    }

    var body: some View {
        Map(position: $camera) {
            // 6 You are here
            if showsUserLocation { UserAnnotation() }

            // 5 Business pins with offer badges
            ForEach(businesses) { business in
                // MapKit reads the annotation's title to VoiceOver, so the title carries the
                // offer too (titles are hidden on the map itself).
                Annotation(pinLabel(business), coordinate: business.coordinate, anchor: .bottom) {
                    Button { select(business) } label: {
                        BusinessPin(business: business,
                                    badge: discovery.currentOffer(for: business)?.badgeText,
                                    isFocused: business.id == focusedID,
                                    isAccepting: isAccepting(business))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(pinLabel(business))
                    .accessibilityHint("Shows its card")
                    .accessibilityAddTraits(business.id == focusedID ? .isSelected : [])
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls { MapCompass() }
        .safeAreaInset(edge: .top) { topBar }
        .safeAreaInset(edge: .bottom) { businessCards }
        .withoutNavigationBar()
        .onAppear {
            location.refresh()
            // Back from a business page: keep the map and the card where they were.
            guard !businesses.contains(where: { $0.id == focusedID }) else { return }
            centre(on: reference.coordinate, animated: false)   // the chosen area if one was picked here
            selectFirstCard()   // selects the nearest card without zooming in
        }
        .task {
            while !Task.isCancelled {
                now = .now
                try? await Task.sleep(for: .seconds(60))
            }
        }
        .onChange(of: discovery.selectedArea) { _, area in
            centre(on: area.coordinate)
            selectFirstCard()
        }
        .onChange(of: category) { _, _ in
            selectFirstCard()
            showAll()
        }
        .onChange(of: focusedID) { _, id in
            // The app changed the card (filter, area): keep the camera where it is.
            if keepCamera {
                keepCamera = false
                return
            }
            // Swiping the cards moves the map to that business.
            guard let business = businesses.first(where: { $0.id == id }) else { return }
            centre(on: business.coordinate, span: 0.05)
        }
        .sheet(isPresented: $showingAreaPicker) {
            ChooseAreaSheet {
                centre(on: reference.coordinate)   // their location if no area was tapped
                selectFirstCard()
            }
        }
        .alert("Location is off", isPresented: $showingLocationOff) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Choose an area") { showingAreaPicker = true }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Turn on location for Waffer in Settings to see businesses around you, or choose an area.")
        }
    }

    // MARK: 1–4 Back, area field, locate, category pills

    private var topBar: some View {
        VStack(spacing: 10) {
            if typeSize.isAccessibilitySize {
                // Largest sizes: the area field gets its own full-width row, so the title isn't cut.
                VStack(spacing: 8) {
                    HStack {
                        roundButton("chevron.backward", label: "Back") { dismiss() }
                        Spacer()
                        roundButton("location", label: "Show my location") { locateMe() }
                    }
                    areaField
                }
                .padding(.horizontal, 16)
            } else {
                HStack(spacing: 10) {
                    roundButton("chevron.backward", label: "Back") { dismiss() }
                    areaField
                    roundButton("location", label: "Show my location") { locateMe() }
                }
                .padding(.horizontal, 16)
            }

            CategoryPills(selection: $category, style: .white)
        }
        .padding(.top, 4)
        // The bar floats over the map: past this size it hid most of the pins.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    // 2–3 Area field opens Choose Area
    private var areaField: some View {
        Button { showingAreaPicker = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "mappin.circle").foregroundStyle(WafferTheme.red)
                Text(showsUserLocation && !discovery.usesChosenArea
                     ? LocalizedStringKey("Home businesses near you")
                     : "Home businesses near \(Text(LocalizedStringKey(discovery.selectedArea.name)))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WafferTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .frame(minHeight: buttonSize)
            .background(WafferTheme.card, in: .capsule)
            .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Choose another area")
    }

    private func roundButton(_ symbol: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(WafferTheme.ink)
                .frame(width: buttonSize, height: buttonSize)
                .background(WafferTheme.card, in: .circle)
                .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
        }
        .accessibilityLabel(label)
    }

    // MARK: 7 Business cards (the list view)

    private var businessCards: some View {
        Group {
            if direction == .rightToLeft {
                swipedCards
            } else {
                scrolledCards
            }
        }
        // RTL-1: `scrollPosition` on a right-to-left strip froze Home's carousel in Arabic,
        // so this strip goes left to right in both languages.
        .environment(\.layoutDirection, .leftToRight)
        .padding(.bottom, 8)
        // The cards float over the map: past this size one card covered half the screen.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .overlay {
            if businesses.isEmpty {
                // The list covers all of Bahrain, so the message doesn't mention the area.
                Text(category.map { AppText.string("No \(AppText.translated($0.rawValue).lowercased()) businesses yet") }
                     ?? AppText.string("No businesses yet"))
                    .font(.subheadline.weight(.semibold))
                    .padding()
                    .background(WafferTheme.card, in: .capsule)
            }
        }
    }

    private func card(_ business: Business) -> some View {
        BusinessMapCard(business: business,
                        offer: discovery.currentOffer(for: business),
                        distance: DiscoveryStore.distanceText(discovery.distance(to: business, from: reference)),
                        travelTime: DrivingEstimate.text(straightLine: discovery.distance(to: business, from: reference)),
                        isAccepting: isAccepting(business),
                        open: { router.push(.business(business)) })
        .environment(\.layoutDirection, direction)   // Arabic text stays right to left
    }

    private var scrolledCards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            // A plain HStack, so the strip is as tall as its tallest card (a LazyHStack took the
            // first card's height and cut longer offers on later cards).
            HStack(spacing: 12) {
                ForEach(businesses) { business in
                    card(business)
                        .containerRelativeFrame(.horizontal) { width, _ in width - 56 }
                        .id(business.id)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, Self.cardMargin, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        // Leading anchor (applied inside the content margin): a pin tap scrolls its card to
        // where a swipe leaves it. With the default anchor the card stopped off by about
        // 30 pt, and the next swipe could snap a card half off screen.
        .scrollPosition(id: $focusedID, anchor: .leading)
        // A new type or area gives a new list. Start the strip afresh, or it keeps its old
        // offset and shows a different card from the selected pin.
        .id("\(category?.rawValue ?? "all") \(discovery.selectedArea.id) \(discovery.usesChosenArea)")
        // A ScrollView takes all the height it is offered. Without this the card strip
        // filled the screen, the map itself was 0 points tall, and every camera change
        // fell back to showing the whole world.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The same strip for Arabic, moved by our own swipe. With a ScrollView, the first pin tap or
    /// swipe after opening the map in Arabic jumped to the last card.
    private var swipedCards: some View {
        CardStripLayout(position: CGFloat(focusedIndex), drag: dragOffset, margin: Self.cardMargin) {
            ForEach(businesses) { card($0) }
        }
        .contentShape(.rect)
        // High priority, so a swipe that starts on a card doesn't also open it.
        .highPriorityGesture(
            DragGesture(minimumDistance: 12)
                .updating($drag) { value, drag, _ in drag = value.translation.width }
                .onEnded { value in
                    let swipe = value.predictedEndTranslation.width
                    guard abs(swipe) > 80, abs(value.translation.width) > abs(value.translation.height) else { return }
                    moveCard(by: swipe < 0 ? 1 : -1)
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            if edge == .trailing { moveCard(by: 1) }
            if edge == .leading { moveCard(by: -1) }
        }
    }

    private var focusedIndex: Int { businesses.firstIndex { $0.id == focusedID } ?? 0 }

    /// How far the finger has pulled the strip; it gives less past the first and last card.
    private var dragOffset: CGFloat {
        let isPastTheEnd = (drag > 0 && focusedIndex == 0) || (drag < 0 && focusedIndex >= businesses.count - 1)
        return isPastTheEnd ? drag / 3 : drag
    }

    private func moveCard(by step: Int) {
        let index = focusedIndex + step
        guard businesses.indices.contains(index) else { return }
        select(businesses[index])
    }

    /// Space before the first card; a swipe leaves each card this far from the left edge.
    private static let cardMargin: CGFloat = 24

    // MARK: Camera

    /// A pin was tapped: bring its card into view and centre the map on it.
    /// (The card strip's scroll position drives `focusedID`, so changing it scrolls the cards,
    /// and `onChange(of: focusedID)` then centres the pin, the same as a swipe.)
    private func select(_ business: Business) {
        if focusedID == business.id {
            centre(on: business.coordinate, span: 0.05)   // already selected: just re-centre
        } else {
            withAnimation(.snappy) { focusedID = business.id }
        }
    }

    /// Selects the nearest business card without moving the map. Only a swipe by
    /// the user should zoom in on a business.
    private func selectFirstCard() {
        let first = businesses.first?.id
        guard first != focusedID else { return }
        keepCamera = true
        focusedID = first
    }

    private func centre(on coordinate: CLLocationCoordinate2D, span: Double = 0.12, animated: Bool = true) {
        let region = MKCoordinateRegion(center: coordinate,
                                        span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span))
        if animated {
            withAnimation(.easeInOut(duration: 0.6)) { camera = .region(region) }
        } else {
            camera = .region(region)
        }
    }

    /// Moves the map so every pin of the current filter is in view.
    /// With one business it shows the streets around it (at least 0.05°).
    private func showAll() {
        let coordinates = businesses.map(\.coordinate)
        guard let first = coordinates.first else { return }
        var minLat = first.latitude, maxLat = first.latitude
        var minLon = first.longitude, maxLon = first.longitude
        for c in coordinates {
            minLat = min(minLat, c.latitude); maxLat = max(maxLat, c.latitude)
            minLon = min(minLon, c.longitude); maxLon = max(maxLon, c.longitude)
        }
        // Extra room so pins aren't hidden under the top bar or the cards.
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * 1.8, 0.05),
                                   longitudeDelta: max((maxLon - minLon) * 1.8, 0.05)))
        withAnimation(.easeInOut(duration: 0.6)) { camera = .region(region) }
    }

    private func locateMe() {
        if location.isDenied {
            showingLocationOff = true
        } else if !location.isAuthorized {
            discovery.usesChosenArea = false   // use their location once they allow it
            location.requestPermission()
        } else if let user = location.location, DiscoveryStore.isInBahrain(user) {
            discovery.usesChosenArea = false
            selectFirstCard()
            withAnimation { camera = .userLocation(fallback: .automatic) }
        } else {
            // Outside Bahrain (e.g. the simulator): fall back to the chosen area.
            centre(on: discovery.selectedArea.coordinate)
        }
    }
}

// MARK: - Card strip for Arabic

/// Cards side by side, the same width as in the scrolling strip, with card number `position`
/// at the left margin. The strip is as tall as its tallest card.
nonisolated private struct CardStripLayout: Layout {
    var position: CGFloat
    var drag: CGFloat
    let margin: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(position, drag) }
        set { (position, drag) = (newValue.first, newValue.second) }
    }

    private func cardWidth(in width: CGFloat) -> CGFloat { max(width - 2 * margin - 56, 0) }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let card = ProposedViewSize(width: cardWidth(in: width), height: nil)
        return CGSize(width: width, height: subviews.map { $0.sizeThatFits(card).height }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let width = cardWidth(in: bounds.width)
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + margin + (CGFloat(index) - position) * (width + 12) + drag
            subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(width: width, height: nil))
        }
    }
}

// MARK: - Pin and card

/// Pin with a small photo and the offer badge ("20% OFF", "FREE", "1+1").
private struct BusinessPin: View {
    let business: Business
    let badge: String?
    let isFocused: Bool
    let isAccepting: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Above the pill, so it covers neither the offer nor the point on the map.
            if isFocused {
                Text(isAccepting ? "Accepting orders now" : "Not taking orders now")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isAccepting ? WafferTheme.green : WafferTheme.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(WafferTheme.card, in: .capsule)
                    .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
                    .fixedSize()
                    .padding(.bottom, 6)
            }

            HStack(spacing: 6) {
                ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 13, symbolScale: 0.5)
                    .frame(width: 26, height: 26)
                    .clipShape(.circle)
                Text(badge ?? AppText.translated(business.category.rawValue))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isFocused ? WafferTheme.white : WafferTheme.ink)
                    .fixedSize()
                // A green dot marks a business accepting orders now; the selected pin says it.
                if isAccepting {
                    Circle()
                        .fill(WafferTheme.green)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(WafferTheme.white, lineWidth: 1.5))
                }
            }
            .padding(.leading, 4)
            .padding(.trailing, 10)
            .padding(.vertical, 4)
            .background(isFocused ? WafferTheme.red : WafferTheme.card, in: .capsule)
            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)

            Image(systemName: "triangle.fill")
                .font(.system(size: 8))
                .rotationEffect(.degrees(180))
                .foregroundStyle(isFocused ? WafferTheme.red : WafferTheme.card)
                .offset(y: -2)
        }
        .scaleEffect(isFocused ? 1.1 : 1)
        .animation(.snappy, value: isFocused)
        // Pins stay small so they don't pile up on each other at large text sizes;
        // VoiceOver reads the full name and offer.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

private struct BusinessMapCard: View {
    let business: Business
    let offer: Offer?
    let distance: String
    let travelTime: String
    let isAccepting: Bool
    let open: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Two buttons side by side in the card, not one inside the other.
            Button(action: open) { summary }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the business page")

            // At large text sizes the button moves under the status.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    status.fixedSize()
                    Spacer(minLength: 0)
                    directionsButton
                }
                VStack(alignment: .leading, spacing: 8) {
                    status
                    directionsButton
                }
            }
        }
        .padding(12)
        .background(WafferTheme.card, in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    }

    private var summary: some View {
        HStack(spacing: 12) {
            ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 12)
                .frame(width: 84, height: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(business.name).font(.headline).foregroundStyle(WafferTheme.ink)
                    .lineLimit(2)
                Text(offer?.title ?? AppText.string("No offer right now"))
                    .font(.subheadline)
                    .foregroundStyle(offer == nil ? WafferTheme.muted : WafferTheme.red)
                    .lineLimit(3)
                // One Text, so at large sizes the line wraps with the star kept next to the rating.
                Text("\(Text(Image(systemName: "star.fill")).foregroundStyle(WafferTheme.star)) \(business.ratingText) · \(AppText.translated(business.area.name)) · \(distance) · \(travelTime)")
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }

    private var status: some View {
        Text(isAccepting ? "Accepting orders now" : "Not taking orders now")
            .font(.caption.weight(.semibold))
            .foregroundStyle(isAccepting ? WafferTheme.green : WafferTheme.muted)
    }

    private var directionsButton: some View {
        Button {
            if let url = business.drivingDirectionsURL { openURL(url) }
        } label: {
            Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WafferTheme.white)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(WafferTheme.red, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Directions to \(business.name)")
        .accessibilityHint("Opens Google Maps")
    }
}

#Preview {
    NavigationStack { NearbyMapView() }
        .environment(DiscoveryStore())
        .environment(LocationService())
        .environment(AppRouter())
        .environment(PickupSettingsStore())
}
