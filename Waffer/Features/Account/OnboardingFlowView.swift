//
//  OnboardingFlowView.swift
//  Waffer
//
//  First-run setup after a new account is verified: interests, area and
//  notifications, then the loading skeleton while Home is prepared.
//  Figma: Onboarding 1 · Interests, Onboarding 2 · Area, Onboarding 3 · Notifications, Loading
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI
import CoreLocation

struct OnboardingFlowView: View {
    @Environment(AccountStore.self) private var account
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(LocationService.self) private var location

    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var step = 0
    @State private var interests: Set<BusinessCategory> = []
    @State private var areaID: String?
    @State private var locating = false

    private let stepCount = 3

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                switch step {
                case 0: interestsStep
                case 1: areaStep
                default: notificationsStep
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .animation(.snappy, value: step)
        .onAppear {
            interests = Set(account.currentUser?.interests ?? [])
            areaID = account.currentUser?.areaID
        }
        .onChange(of: location.location) { _, newLocation in
            guard locating, let newLocation else { return }
            locating = false
            areaID = Self.nearestArea(to: newLocation).id
        }
    }

    // MARK: Header (progress + Skip)

    private var header: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button { step -= 1 } label: {
                    Image(systemName: "chevron.backward").fontWeight(.semibold).tapArea(12)   // flips in Arabic
                }
                .accessibilityLabel("Back")
            }
            HStack(spacing: 6) {
                ForEach(0..<stepCount, id: \.self) { index in
                    Capsule()
                        .fill(index <= step ? WafferTheme.red : WafferTheme.border)
                        .frame(height: 4)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Step \(step + 1) of \(stepCount)")
            Button("Skip") { advance(skipping: true) }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WafferTheme.muted)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: 1 · Interests

    private var interestsStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    stepTitle("What do you love from home businesses?",
                              "Pick a few. We'll show these first on Home. You can change them any time.")
                    // One per row at the largest text sizes, so the names don't break inside a word.
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                             count: typeSize.isAccessibilitySize ? 1 : 2),
                              spacing: 12) {
                        ForEach(BusinessCategory.allCases) { category in
                            interestTile(category)
                        }
                    }
                }
                .padding(20)
            }
            footer(primary: interests.isEmpty ? "Continue" : "Continue · \(interests.count) selected") {
                advance()
            }
        }
    }

    private func interestTile(_ category: BusinessCategory) -> some View {
        let selected = interests.contains(category)
        return Button {
            if selected { interests.remove(category) } else { interests.insert(category) }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: category.symbol)
                        .font(.title3)
                        .foregroundStyle(selected ? Color.white : WafferTheme.red)
                        .frame(width: 44, height: 44)
                        .background(selected ? WafferTheme.red : WafferTheme.redSoft, in: .rect(cornerRadius: 12))
                        .decorativeIcon()
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? WafferTheme.red : WafferTheme.muted)
                        .font(.title3)
                        .accessibilityHidden(true)   // read as "Selected" (below)
                }
                Text(LocalizedStringKey(category.rawValue)).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                Text(LocalizedStringKey(category.onboardingHint)).font(.caption).foregroundStyle(WafferTheme.muted)
                    .lineLimit(typeSize.isAccessibilitySize ? 8 : 2, reservesSpace: !typeSize.isAccessibilitySize)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? WafferTheme.redSoft : WafferTheme.card, in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .stroke(selected ? WafferTheme.red : WafferTheme.border, lineWidth: selected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: selected)
    }

    // MARK: 2 · Area

    private var areaStep: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    stepTitle("Where are you in Bahrain?",
                              "We'll show home businesses near you first. You can change your area from Home.")
                    Button(action: useCurrentLocation) {
                        HStack(spacing: 12) {
                            Image(systemName: "location.fill")
                                .foregroundStyle(WafferTheme.red)
                                .frame(width: 40, height: 40)
                                .background(WafferTheme.redSoft, in: .circle)
                                .decorativeIcon()
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Use current location").font(.subheadline.weight(.semibold))
                                Text(location.isDenied ? "Location is off. Turn it on in Settings, or pick an area."
                                                       : "Find the closest area automatically.")
                                    .font(.caption).foregroundStyle(WafferTheme.muted)
                            }
                            Spacer()
                            if locating { ProgressView() }
                        }
                        .foregroundStyle(WafferTheme.ink)
                        .wafferCard(padding: 12)
                    }
                    .buttonStyle(.plain)
                    .disabled(location.isDenied)

                    Text("Or choose an area").sectionLabel()
                    VStack(spacing: 0) {
                        ForEach(Area.all) { area in
                            Button { areaID = area.id } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(LocalizedStringKey(area.name)).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                                        let count = discovery.businessCount(in: area)
                                        Text(Area.countText(count))
                                            .font(.caption).foregroundStyle(WafferTheme.muted)
                                    }
                                    Spacer()
                                    Image(systemName: areaID == area.id ? "largecircle.fill.circle" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(areaID == area.id ? WafferTheme.red : WafferTheme.muted)
                                        .accessibilityHidden(true)
                                }
                                .padding(.vertical, 12)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(areaID == area.id ? .isSelected : [])
                            if area != Area.all.last { Divider() }
                        }
                    }
                    .padding(.horizontal, 14)
                    .background(WafferTheme.card, in: .rect(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(WafferTheme.border))
                }
                .padding(20)
            }
            footer(primary: "Continue", disabled: areaID == nil) { advance() }
        }
    }

    // MARK: 3 · Notifications

    private var notificationsStep: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: "bell.badge.fill")
                        .wafferNumberFont(44, weight: .regular)
                        .foregroundStyle(WafferTheme.red)
                        .frame(width: 104, height: 104)
                        .background(WafferTheme.redSoft, in: .circle)
                        .decorativeIcon()
                        .padding(.top, 24)
                    stepTitle("Don't miss a fresh batch",
                              "Get a nudge when home businesses near you post offers, and before your vouchers and saved offers end.")
                        .multilineTextAlignment(.center)
                    VStack(alignment: .leading, spacing: 12) {
                        bullet("location", "New home businesses and offers near you")
                        bullet("clock", "A reminder before a saved offer ends")
                        bullet("ticket", "Voucher expiry and points updates")
                    }
                    .wafferCard()
                }
                .padding(20)
            }
            VStack(spacing: 10) {
                Button("Turn on notifications") {
                    Task {
                        let granted = await ExpiryReminderScheduler.requestPermission()
                        if granted {
                            UserDefaults.standard.set(true, forKey: ReminderSetting.newOffersNearby.rawValue)
                            UserDefaults.standard.set(true, forKey: ReminderSetting.pointsUpdates.rawValue)
                        }
                        finish()
                    }
                }
                .buttonStyle(.wafferPrimary)
                Button("Not now") { finish() }
                    .buttonStyle(.wafferSecondary)
            }
            .padding(20)
        }
    }

    // MARK: Pieces

    private func stepTitle(_ title: LocalizedStringKey, _ subtitle: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).wafferHeadlineFont(26).foregroundStyle(WafferTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle).font(.subheadline).foregroundStyle(WafferTheme.muted)
        }
    }

    private func bullet(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        Label {
            Text(text).font(.subheadline)
        } icon: {
            Image(systemName: symbol).foregroundStyle(WafferTheme.red)
        }
    }

    private func footer(primary: LocalizedStringKey, disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(primary, action: action)
            .buttonStyle(.wafferPrimary)
            .disabled(disabled)
            .padding(20)
            .background(WafferTheme.cream)
    }

    // MARK: Actions

    private func advance(skipping: Bool = false) {
        if step == 1, areaID == nil, skipping { areaID = discovery.selectedArea.id }
        if step < stepCount - 1 { step += 1 } else { finish() }
    }

    private func finish() {
        let ordered = BusinessCategory.allCases.filter(interests.contains)
        // The area chosen here is the one Home starts with (#139). With location on, Home still
        // follows the customer's location, as before.
        if let areaID, let area = Area.all.first(where: { $0.id == areaID }) {
            discovery.selectedArea = area
        }
        account.completeOnboarding(interests: ordered, areaID: areaID ?? discovery.selectedArea.id)
    }

    private func useCurrentLocation() {
        if let current = location.location, DiscoveryStore.isInBahrain(current) {
            areaID = Self.nearestArea(to: current).id
            return
        }
        locating = true
        location.requestPermission()
        location.refresh()
        // Stop the spinner if no fix arrives (e.g. outside Bahrain or in the simulator).
        Task {
            try? await Task.sleep(for: .seconds(6))
            locating = false
        }
    }

    static func nearestArea(to location: CLLocation) -> Area {
        Area.all.min {
            location.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude))
                < location.distance(from: CLLocation(latitude: $1.latitude, longitude: $1.longitude))
        } ?? .muharraq
    }
}

extension BusinessCategory {
    /// Short line under each tile on Onboarding 1.
    var onboardingHint: String {
        switch self {
        case .homeFood: "Machboos, harees and home-cooked meals"
        case .sweets: "Luqaimat, cakes and halwa"
        case .breakfast: "Balaleet, chai and weekend trays"
        case .bakhoor: "Bakhoor, oud and home fragrances"
        case .crafts: "Sadu weaving, gifts and handmade pieces"
        case .henna: "Henna artists for occasions"
        }
    }
}

// MARK: - Loading

/// Skeleton shown for a moment after sign-in while Home is prepared (Figma: Loading).
struct WafferLoadingView: View {
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Circle().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).frame(width: 90, height: 10)
                    RoundedRectangle(cornerRadius: 4).frame(width: 160, height: 14)
                }
                Spacer()
            }
            RoundedRectangle(cornerRadius: 14).frame(height: 44)
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { _ in Capsule().frame(width: 76, height: 32) }
            }
            RoundedRectangle(cornerRadius: 20).frame(height: 170)
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 14).frame(width: 76, height: 76)
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 4).frame(height: 12)
                        RoundedRectangle(cornerRadius: 4).frame(width: 140, height: 10)
                        RoundedRectangle(cornerRadius: 4).frame(width: 90, height: 10)
                    }
                }
            }
            Spacer()
        }
        .foregroundStyle(WafferTheme.border)
        .opacity(pulse ? 0.45 : 1)
        .padding(20)
        .background(WafferTheme.cream.ignoresSafeArea())
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Loading")
    }
}
