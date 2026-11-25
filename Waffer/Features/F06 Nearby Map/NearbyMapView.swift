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
    @Environment(\.dismiss) private var dismiss

    @State private var category: BusinessCategory?
    @State private var camera: MapCameraPosition = .automatic
    @State private var focusedID: UUID?          // the business card in view
    @State private var showingAreaPicker = false
    @State private var showingLocationOff = false

    private var reference: CLLocation { discovery.referenceLocation(user: location.location) }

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
                Annotation(business.name, coordinate: business.coordinate, anchor: .bottom) {
                    Button { router.push(.business(business)) } label: {
                        BusinessPin(business: business,
                                    badge: discovery.currentOffer(for: business)?.badge,
                                    isFocused: business.id == focusedID)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(business.name), \(discovery.currentOffer(for: business)?.title ?? "no offer right now")")
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls { MapCompass() }
        .safeAreaInset(edge: .top) { topBar }
        .safeAreaInset(edge: .bottom) { businessCards }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            location.refresh()
            centre(on: discovery.referenceLocation(user: location.location).coordinate, animated: false)
            focusedID = businesses.first?.id
        }
        .onChange(of: discovery.selectedArea) { _, area in
            centre(on: area.coordinate)
            focusedID = businesses.first?.id
        }
        .onChange(of: category) { _, _ in
            focusedID = businesses.first?.id
            showAll()
        }
        .onChange(of: focusedID) { _, id in
            // Swiping the cards moves the map to that business.
            guard let business = businesses.first(where: { $0.id == id }) else { return }
            centre(on: business.coordinate, span: 0.05)
        }
        .sheet(isPresented: $showingAreaPicker) { ChooseAreaSheet() }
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
            HStack(spacing: 10) {
                roundButton("chevron.left", label: "Back") { dismiss() }

                // 2–3 Area field opens Choose Area
                Button { showingAreaPicker = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "mappin.circle").foregroundStyle(WafferTheme.red)
                        Text("Home businesses near \(showsUserLocation ? "you" : discovery.selectedArea.name)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.ink)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(.white, in: .capsule)
                    .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Choose another area")

                roundButton("location", label: "Show my location") { locateMe() }
            }
            .padding(.horizontal, 16)

            CategoryPills(selection: $category, style: .white)
        }
        .padding(.top, 4)
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(WafferTheme.ink)
                .frame(width: 44, height: 44)
                .background(.white, in: .circle)
                .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
        }
        .accessibilityLabel(label)
    }

    // MARK: 7 Business cards (the list view)

    private var businessCards: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(businesses) { business in
                    Button { router.push(.business(business)) } label: {
                        BusinessMapCard(business: business,
                                        offer: discovery.currentOffer(for: business),
                                        distance: DiscoveryStore.distanceText(discovery.distance(to: business, from: reference)))
                    }
                    .buttonStyle(.plain)
                    .containerRelativeFrame(.horizontal) { width, _ in width - 56 }
                    .id(business.id)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 24, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $focusedID)
        .padding(.bottom, 8)
        .overlay {
            if businesses.isEmpty {
                Text("No \(category?.rawValue.lowercased() ?? "") businesses in this area yet")
                    .font(.subheadline.weight(.semibold))
                    .padding()
                    .background(.white, in: .capsule)
            }
        }
    }

    // MARK: Camera

    private func centre(on coordinate: CLLocationCoordinate2D, span: Double = 0.12, animated: Bool = true) {
        let region = MKCoordinateRegion(center: coordinate,
                                        span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span))
        if animated {
            withAnimation(.easeInOut(duration: 0.6)) { camera = .region(region) }
        } else {
            camera = .region(region)
        }
    }

    private func showAll() {
        withAnimation(.easeInOut(duration: 0.6)) { camera = .automatic }
    }

    private func locateMe() {
        if location.isDenied {
            showingLocationOff = true
        } else if !location.isAuthorized {
            location.requestPermission()
        } else if let user = location.location, DiscoveryStore.isInBahrain(user) {
            withAnimation { camera = .userLocation(fallback: .automatic) }
        } else {
            // Outside Bahrain (e.g. the simulator): fall back to the chosen area.
            centre(on: discovery.selectedArea.coordinate)
        }
    }
}

// MARK: - Pin and card

/// Pin with a small photo and the offer badge ("20% OFF", "FREE", "1+1").
private struct BusinessPin: View {
    let business: Business
    let badge: String?
    let isFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ArtworkView(symbol: business.symbol, cornerRadius: 13, symbolScale: 0.5)
                    .frame(width: 26, height: 26)
                    .clipShape(.circle)
                Text(badge ?? business.category.rawValue)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isFocused ? .white : WafferTheme.ink)
                    .fixedSize()
            }
            .padding(.leading, 4)
            .padding(.trailing, 10)
            .padding(.vertical, 4)
            .background(isFocused ? WafferTheme.red : Color.white, in: .capsule)
            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)

            Image(systemName: "triangle.fill")
                .font(.system(size: 8))
                .rotationEffect(.degrees(180))
                .foregroundStyle(isFocused ? WafferTheme.red : Color.white)
                .offset(y: -2)
        }
        .scaleEffect(isFocused ? 1.1 : 1)
        .animation(.snappy, value: isFocused)
    }
}

private struct BusinessMapCard: View {
    let business: Business
    let offer: Offer?
    let distance: String

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(symbol: business.symbol, cornerRadius: 12)
                .frame(width: 84, height: 84)
            VStack(alignment: .leading, spacing: 4) {
                Text(business.name).font(.headline).foregroundStyle(WafferTheme.ink)
                Text(offer?.title ?? "No offer right now")
                    .font(.subheadline)
                    .foregroundStyle(offer == nil ? WafferTheme.muted : WafferTheme.red)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Image(systemName: "star.fill").foregroundStyle(Color(hex: 0xC9A227))
                    Text("\(business.ratingText) · \(business.area.name) · \(distance)")
                }
                .font(.caption)
                .foregroundStyle(WafferTheme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.white, in: .rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the business page")
    }
}

#Preview {
    NavigationStack { NearbyMapView() }
        .environment(DiscoveryStore())
        .environment(LocationService())
        .environment(AppRouter())
}
