//
//  ProfileView.swift
//  Waffer
//
//  Profile tab: the customer's identity and tier, saved reels, favourite home
//  businesses, voucher wallet and every setting.
//  Figma: Profile, Log out, Language, Appearance
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

struct ProfileView: View {
    @Environment(AccountStore.self) private var account
    @Environment(BusinessAccountStore.self) private var businessAccounts
    @Environment(AppRouter.self) private var router
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(RewardsStore.self) private var rewards
    @Environment(ReelStore.self) private var reels
    @Environment(OrderStore.self) private var orders
    @Environment(SavedOffersStore.self) private var savedOffers

    @AppStorage("app.mode") private var mode: AppMode = .customer
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .english

    @State private var showingLanguage = false
    @State private var showingAppearance = false
    @State private var confirmingLogOut = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let appColors = colorScheme   // read here, so the open Appearance sheet is told when it changes
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                identity
                savedReelsSection
                favouritesSection
                walletRow
                settingsSection
                sellingSection
                Text("Waffer \(Self.appVersion)")
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .disabled(account.isSigningOut)
        .background(WafferTheme.cream.ignoresSafeArea())
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingLanguage) { LanguageSheet() }
        .sheet(isPresented: $showingAppearance) { AppearanceSheet(appColors: appColors) }
        .alert("Log out of Waffer?", isPresented: $confirmingLogOut) {
            Button("Log out", role: .destructive) { account.signOut() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your points, saved offers and orders stay with your account. Sign in again to use them.")
        }
    }

    // MARK: Identity

    private var identity: some View {
        let user = account.currentUser
        return VStack(spacing: 10) {
            Text(user?.initials ?? "W")
                .wafferHeadlineFont(30)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // stays inside its 84 pt circle
                .foregroundStyle(WafferTheme.red)
                .frame(width: 84, height: 84)
                .background(WafferTheme.redSoft, in: .circle)
                .overlay(Circle().stroke(WafferTheme.card, lineWidth: 3))
                .accessibilityHidden(true)
            Text(user?.fullName ?? "Waffer member").wafferHeadlineFont(26)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            if let email = user?.email {
                Text(email).font(.subheadline).foregroundStyle(WafferTheme.muted)
            }
            Button { router.selectedTab = .rewards } label: {
                Label("\(Text(LocalizedStringKey(rewards.tier.rawValue))) member · \(rewards.points, format: .number) pts", systemImage: "star.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.goldDark)   // gold on goldSoft is hard to read
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(WafferTheme.goldSoft, in: .capsule)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens Rewards")
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Saved reels

    private var savedReelsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Saved reels", count: reels.savedReels.count, route: reels.savedReels.isEmpty ? nil : .savedReels)
            if reels.savedReels.isEmpty {
                emptyCard(symbol: "play.square.stack", text: "Tap the bookmark on a reel to keep it here.",
                          action: "Watch reels") { router.selectedTab = .reels }
            } else {
                HStack(spacing: 10) {
                    ForEach(reels.savedReels.prefix(3)) { reel in
                        NavigationLink(value: AppRoute.savedReels) {
                            ZStack(alignment: .bottomLeading) {
                                ReelThumbnail(reel: reel)
                                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                                    .clipShape(.rect(cornerRadius: 14))
                                Text(reel.business.name)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(2)
                                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)   // three small tiles in a row
                                    .padding(8)
                            }
                            .aspectRatio(0.75, contentMode: .fit)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Saved reel from \(reel.business.name)")
                    }
                    ForEach(0..<max(0, 3 - reels.savedReels.count), id: \.self) { _ in
                        Color.clear.aspectRatio(0.75, contentMode: .fit)
                    }
                }
            }
        }
    }

    // MARK: Favourites

    private var favouritesSection: some View {
        let favourites = discovery.businesses.filter { discovery.isFavourite($0) }
        return VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Favorites", count: favourites.count, route: nil)
            if favourites.isEmpty {
                emptyCard(symbol: "heart", text: "Tap the heart on a home business to keep it here.",
                          action: "Browse") { router.popToRoot() }
            } else {
                VStack(spacing: 0) {
                    ForEach(favourites) { business in
                        NavigationLink(value: AppRoute.business(business)) {
                            HStack(spacing: 12) {
                                ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 10)
                                    .frame(width: 44, height: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(business.name).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                                    Text("\(Text(LocalizedStringKey(business.category.rawValue))) · \(Text(LocalizedStringKey(business.area.name)))")
                                        .font(.caption).foregroundStyle(WafferTheme.muted)
                                }
                                Spacer()
                                Image(systemName: "heart.fill").foregroundStyle(WafferTheme.red)
                                Image(systemName: "chevron.forward").font(.caption).foregroundStyle(WafferTheme.muted)
                            }
                            .padding(.vertical, 10)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        // Without this VoiceOver also reads the heart and the arrow.
                        .accessibilityLabel(Text(business.name))
                        .accessibilityValue(Text("\(Text(LocalizedStringKey(business.category.rawValue))) · \(Text(LocalizedStringKey(business.area.name)))"))
                        if business.id != favourites.last?.id { Divider() }
                    }
                }
                .padding(.horizontal, 14)
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
            }
        }
    }

    // MARK: Voucher wallet

    private var walletRow: some View {
        let count = orders.walletVouchers().count
        return NavigationLink(value: AppRoute.voucherWallet) {
            HStack(spacing: 12) {
                Image(systemName: "ticket.fill")
                    .foregroundStyle(WafferTheme.gold)
                    .frame(width: 40, height: 40)
                    .background(WafferTheme.goldSoft, in: .rect(cornerRadius: 10))
                    .decorativeIcon()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Voucher wallet").font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                    Text(count == 0 ? LocalizedStringKey("No vouchers yet") : count == 1 ? "1 voucher ready to use" : "\(count) vouchers ready to use")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.caption).foregroundStyle(WafferTheme.muted)
            }
            .wafferCard(padding: 12)
        }
        .buttonStyle(.plain)
    }

    // MARK: Settings

    private var settingsSection: some View {
        let active = orders.activeOrders.count
        let saved = savedOffers.items.count
        return VStack(alignment: .leading, spacing: 10) {
            Text("Settings").sectionLabel()
            VStack(spacing: 0) {
                SettingsRow(symbol: "bag", title: "My orders", value: active > 0 ? AppText.string("\(active) active") : nil,
                            route: .myOrders)
                Divider().padding(.leading, 52)
                SettingsRow(symbol: "bookmark", title: "Saved offers", value: saved > 0 ? "\(saved)" : nil,
                            route: .savedOffers)
                Divider().padding(.leading, 52)
                SettingsRow(symbol: "globe", title: "Language", value: language.nativeName) { showingLanguage = true }
                Divider().padding(.leading, 52)
                SettingsRow(symbol: "circle.lefthalf.filled", title: "Appearance", value: appearance.title) {
                    showingAppearance = true
                }
                Divider().padding(.leading, 52)
                SettingsRow(symbol: "bell", title: "Notifications", route: .notificationSettings)
                Divider().padding(.leading, 52)
                SettingsRow(symbol: "hand.raised", title: "Privacy", route: .privacy)
                Divider().padding(.leading, 52)
                SettingsRow(symbol: "person.crop.circle", title: "Account management", route: .accountManagement)
                Divider().padding(.leading, 52)
                SettingsRow(symbol: "rectangle.portrait.and.arrow.right",
                            title: account.isSigningOut ? "Logging out…" : "Log out", isDestructive: true) {
                    confirmingLogOut = true
                }
            }
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        }
    }

    /// Only a business whose application was approved can open the seller app from here,
    /// so a pending business can't skip the review (review on #77, #69).
    private var ownsApprovedBusiness: Bool {
        guard let email = account.currentUser?.email.lowercased() else { return false }
        return businessAccounts.applications.contains { $0.email.lowercased() == email && $0.status == .approved }
    }

    /// Only Waffer staff see the Admin console (AUTH-4, #65).
    private var isStaff: Bool { account.currentUser?.isStaff == true }

    @ViewBuilder private var sellingSection: some View {
        if ownsApprovedBusiness {
            VStack(alignment: .leading, spacing: 10) {
                Text("More").sectionLabel()
                SettingsRow(symbol: "storefront", title: "Switch to seller account") {
                    withAnimation { mode = .merchant }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
            }
        }
        if isStaff {
            VStack(alignment: .leading, spacing: 10) {
                Text("Waffer staff").sectionLabel()
                SettingsRow(symbol: "checkmark.shield", title: "Admin console") {
                    withAnimation { mode = .admin }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
            }
        }
    }

    // MARK: Pieces

    private func sectionHeader(_ title: LocalizedStringKey, count: Int, route: AppRoute?) -> some View {
        AdaptiveStack { isStacked in
            Text(title).font(.headline)
                .accessibilityAddTraits(.isHeader)
            if count > 0 {
                Text("\(count)").font(.caption.weight(.semibold)).foregroundStyle(WafferTheme.muted)
            }
            if !isStacked { Spacer() }
            if let route {
                NavigationLink("See all", value: route)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
            }
        }
    }

    private func emptyCard(symbol: String, text: LocalizedStringKey, action: LocalizedStringKey, perform: @escaping () -> Void) -> some View {
        // At the largest text sizes the button goes under the text, so the text gets the full width.
        AdaptiveStack(spacing: 12) { isStacked in
            Image(systemName: symbol)
                .foregroundStyle(WafferTheme.muted)
                .frame(width: 40, height: 40)
                .background(WafferTheme.beige, in: .circle)
                .decorativeIcon()
            Text(text).font(.subheadline).foregroundStyle(WafferTheme.muted)
            if !isStacked { Spacer(minLength: 8) }
            Button(action, action: perform)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WafferTheme.red)
        }
        .wafferCard(padding: 12)
    }

    static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

/// One row of the Settings card: a route to push, or an action.
struct SettingsRow: View {
    let symbol: String
    let title: LocalizedStringKey
    var value: String?
    var route: AppRoute?
    var isDestructive = false
    var action: (() -> Void)?

    init(symbol: String, title: LocalizedStringKey, value: String? = nil, route: AppRoute? = nil,
         isDestructive: Bool = false, action: (() -> Void)? = nil) {
        self.symbol = symbol
        self.title = title
        self.value = value
        self.route = route
        self.isDestructive = isDestructive
        self.action = action
    }

    var body: some View {
        Group {
            if let route {
                NavigationLink(value: route) { label }
            } else {
                Button { action?() } label: { label }
            }
        }
        .buttonStyle(.plain)
        // "Appearance, Dark": without this VoiceOver also reads the names of the icon and the arrow.
        .accessibilityLabel(Text(title))
        .accessibilityValue(value.map { Text(LocalizedStringKey($0)) } ?? Text(verbatim: ""))
    }

    private var label: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body)
                .foregroundStyle(isDestructive ? WafferTheme.red : WafferTheme.ink)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: 28)
            // The value goes under the title at the largest text sizes.
            AdaptiveStack(spacing: 12) { isStacked in
                Text(title)
                    .font(.subheadline.weight(isDestructive ? .semibold : .regular))
                    .foregroundStyle(isDestructive ? WafferTheme.red : WafferTheme.ink)
                if !isStacked { Spacer() }
                if let value {
                    Text(LocalizedStringKey(value)).font(.subheadline).foregroundStyle(WafferTheme.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isDestructive {
                Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(WafferTheme.muted)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .contentShape(.rect)
    }
}

// MARK: - Language

struct LanguageSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .english
    @State private var contentHeight: CGFloat = 360

    var body: some View {
        // Scrolls and opens full height at large text sizes, so Done is never cut off.
        ScrollView {
        VStack(alignment: .leading, spacing: 14) {
            Text("Language").font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(AppLanguage.allCases) { option in
                    Button {
                        withAnimation { language = option }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: option.nativeName).font(.subheadline.weight(.semibold))
                                Text(verbatim: option.englishName).font(.caption).foregroundStyle(WafferTheme.muted)
                            }
                            Spacer()
                            Image(systemName: language == option ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(language == option ? WafferTheme.red : WafferTheme.muted)
                                .font(.title3)
                                .accessibilityHidden(true)
                        }
                        .padding(14)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(language == option ? .isSelected : [])
                    if option != AppLanguage.allCases.last { Divider() }
                }
            }
            .background(WafferTheme.card, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
            Text("Arabic switches Waffer to right-to-left. Names that businesses write stay as they wrote them.")
                .font(.caption).foregroundStyle(WafferTheme.muted)
            Button("Done") { dismiss() }.buttonStyle(.wafferPrimary)
        }
        .padding(20)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(contentHeight)])
        .presentationBackground(WafferTheme.cream)
    }
}

// MARK: - Appearance

struct AppearanceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @State private var contentHeight: CGFloat = 300

    /// Light or dark, as the app behind this sheet shows it right now.
    let appColors: ColorScheme

    /// The app changes behind this sheet, but an open sheet keeps the colours it opened with, so it
    /// sets its own. With "System" it follows the app, which follows the iPhone.
    private var scheme: ColorScheme { appearance.colorScheme ?? appColors }

    var body: some View {
        // Scrolls and opens full height at large text sizes, so Done is never cut off.
        ScrollView {
        VStack(alignment: .leading, spacing: 14) {
            Text("Appearance").font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            AdaptiveStack(spacing: 10) { _ in
                ForEach(AppAppearance.allCases) { option in
                    Button { appearance = option } label: {
                        VStack(spacing: 8) {
                            Image(systemName: option.symbol).font(.title2)
                                .accessibilityHidden(true)
                            Text(LocalizedStringKey(option.title)).font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(appearance == option ? WafferTheme.red : WafferTheme.ink)
                        .frame(maxWidth: .infinity, minHeight: 84)
                        .background(appearance == option ? WafferTheme.redSoft : WafferTheme.card,
                                    in: .rect(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14)
                            .stroke(appearance == option ? WafferTheme.red : WafferTheme.border,
                                    lineWidth: appearance == option ? 1.5 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(appearance == option ? .isSelected : [])
                }
            }
            Text(LocalizedStringKey(appearance.detail)).font(.caption).foregroundStyle(WafferTheme.muted)
            Button("Done") { dismiss() }.buttonStyle(.wafferPrimary)
        }
        .padding(20)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(contentHeight)])
        .environment(\.colorScheme, scheme)
        .presentationBackground { WafferTheme.cream.environment(\.colorScheme, scheme) }
        .preferredColorScheme(scheme)
    }
}
