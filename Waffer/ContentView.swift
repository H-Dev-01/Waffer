//
//  ContentView.swift
//  Waffer
//
//  Root of the customer app: the tab bar (Home, Reels, Rewards, Profile) with
//  one navigation stack per tab. Every screen that can be pushed is registered
//  once in `wafferDestinations()`, so any tab can open any screen.
//
//  Before the tabs: Welcome / sign in and onboarding (AUTH), or the application status for a
//  business applicant (F12). Profile is AUTH's ProfileView. The admin console (F07) is
//  AdminRootView; the seller side of the app (F05, F09, F10) is in MerchantShell.swift.
//

import SwiftUI
import UIKit

struct ContentView: View {
    @AppStorage("app.mode") private var mode: AppMode = .customer
    @Environment(AccountStore.self) private var account
    @Environment(BusinessAccountStore.self) private var business
    @Environment(AppRouter.self) private var router
    @Environment(BasketStore.self) private var basket
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .english
    /// The splash after the launch screen, once per launch (SplashView).
    @State private var showsSplash = true
    /// True once a page with no tabs, such as sign-in, was on an iPad's screen (`customerApp`).
    @State private var tabsWait = false

    var body: some View {
        Group {
            switch allowedMode {
            case .customer: customerApp
            case .merchant: MerchantRootView()   // F05 / F09 / F10 – see MerchantShell.swift
            case .admin: AdminRootView()         // F07 – Waffer staff
            }
        }
        .syncPersonalisedOffers()   // AUTH: Privacy › Personalised offers, also after a restart
        // The branded splash, continuing the launch screen (Info.plist › UILaunchScreen).
        .overlay {
            if showsSplash { SplashView { showsSplash = false } }
        }
        .transition(.opacity)
        .animation(.default, value: mode)
        // AUTH-3: Profile › Appearance (System, Light or Dark) applies to the whole app.
        .preferredColorScheme(appearance.colorScheme)
        // RTL-1: Profile › Language (or the Welcome button) translates the app and flips it right-to-left.
        .environment(\.locale, language.locale)
        .environment(\.layoutDirection, language.layoutDirection)
        .onChange(of: allowedMode, initial: true) { _, allowed in
            if allowed != mode { mode = allowed }
        }
        .onChange(of: mode, initial: true) { _, current in
            if current == .customer { business.endSellerSession() }
        }
        // The next account must not see the last one's open pages, such as an order's pickup code,
        // or its basket.
        .onChange(of: account.isSignedIn) { _, isSignedIn in
            if !isSignedIn {
                router.clear()
                basket.clear()
            }
        }
        // BE-1: with Firebase, accounts come from Firebase Auth and business applications are
        // followed live. Both do nothing in demo mode.
        .task { await account.startLiveSession() }
        // Staff follow every application; anyone else only their own. Restarted when the
        // account, the staff role or the business sign-in changes.
        .task(id: "\(account.currentUser?.uid ?? "-")|\(account.currentUser?.isStaff == true)|\(business.sessionVersion)") {
            await business.followApplications(asStaff: account.currentUser?.isStaff == true)
        }
    }

    /// AUTH-4 and F12: the side saved in app.mode opens only for someone allowed on it. The
    /// admin console needs a staff account; the seller side needs a seller session on this
    /// device or a signed-in account with an approved business. Anyone else gets the customer app.
    private var allowedMode: AppMode {
        switch mode {
        case .customer: .customer
        case .admin: account.currentUser?.isStaff == true ? .admin : .customer
        case .merchant:
            business.hasSellerSession || business.hasApprovedBusiness(email: account.currentUser?.email)
                ? .merchant : .customer
        }
    }

    /// With Arabic in the app, an iPad set to Arabic opened UIKit parts (sheets, the tab bar)
    /// right to left even with English chosen, so the scene's direction follows the app's.
    private static var appliedLanguage: AppLanguage?

    private static func setUIKitDirection(_ language: AppLanguage) {
        // Reading `traitOverrides.layoutDirection` before it is set crashes, so it is only set.
        guard appliedLanguage != language else { return }
        let direction = UITraitEnvironmentLayoutDirection(language.layoutDirection)
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.traitOverrides.layoutDirection = direction
            appliedLanguage = language   // only once a scene has it
        }
        UIView.appearance().semanticContentAttribute =
            language == .arabic ? .forceRightToLeft : .forceLeftToRight
    }

    /// AUTH and F12: a business applicant sees their application status; otherwise Welcome /
    /// sign in, then onboarding once, then the tabs.
    @ViewBuilder private var customerApp: some View {
        // RTL-1: UIKit parts (the tab bar, sheets) follow the app's language, not the iPad's.
        let _ = Self.setUIKitDirection(language)
        if let application = business.activeApplication {
            NavigationStack { BusinessStatusView(application: application) }
                .onAppear(perform: holdTabs)
        } else if !account.isSignedIn {
            AuthFlowView().onAppear(perform: holdTabs)
        } else if account.currentUser?.onboardingComplete == false {
            OnboardingFlowView().onAppear(perform: holdTabs)
        } else if tabsWait {
            WafferTheme.cream.ignoresSafeArea()
                .task {
                    // Ends early only when this page goes away, and then the tabs still wait.
                    guard (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
                    tabsWait = false
                }
        } else {
            // RTL-1: a new tab bar when the language changes, drawn the new way round.
            CustomerRootView().id(language)
        }
    }

    /// On an iPad, tabs drawn while the sign-in page was still leaving kept an empty gap above
    /// every page until the tab was changed. So they are drawn a moment after it has gone.
    private func holdTabs() {
        if UIDevice.current.userInterfaceIdiom == .pad { tabsWait = true }
    }
}

/// The customer app's tab bar.
struct CustomerRootView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                NavigationStack(path: $router.homePath) {
                    HomeView().wafferDestinations()
                }
            }
            Tab("Reels", systemImage: "play.circle", value: AppTab.reels) {
                NavigationStack(path: $router.reelsPath) {
                    ReelsView().wafferDestinations()      // F02
                }
            }
            Tab("Rewards", systemImage: "star", value: AppTab.rewards) {
                NavigationStack(path: $router.rewardsPath) {
                    RewardsView().wafferDestinations()    // F04
                }
            }
            Tab("Profile", systemImage: "person", value: AppTab.profile) {
                NavigationStack(path: $router.profilePath) {
                    ProfileView().wafferDestinations()
                }
            }
        }
        .tint(WafferTheme.red)
    }
}

extension View {
    /// Registers every pushable screen of the customer app.
    func wafferDestinations() -> some View {
        navigationDestination(for: AppRoute.self) { route in
            switch route {
            // F01
            case .offerDetail(let offer): BusinessPageView(business: offer.business, preferredOffer: offer)
            case .business(let business): BusinessPageView(business: business)
            case .search: SearchView()
            // F03
            case .reviewOrder(let offer): ReviewOrderView(offer: offer)
            case .reviewOrderWithVoucher(let offer, let voucher):
                ReviewOrderView(offer: offer, preselectedVoucher: voucher)
            case .orderPlaced(let id): OrderPlacedView(orderID: id)
            case .myOrders: MyOrdersView()
            case .orderStatus(let id): OrderStatusView(orderID: id)
            // F02
            case .savedReels: SavedReelsView()
            case .savedReel(let id): SavedReelPlayerView(startAt: id)
            // F06
            case .locationPermission: LocationPermissionView()
            case .nearbyMap: NearbyMapView()
            // F08
            case .savedOffers: SavedOffersView()
            case .notificationSettings: NotificationSettingsView()
            // F04
            case .playAndWin: PlayAndWinView()
            case .playCampaign(let id): GameView(campaignID: id)
            case .voucherWallet: VoucherWalletView()
            // F11
            case .basket: BasketView()
            case .checkout: CheckoutView()
            case .basketOrderPlaced(let id): BasketOrderPlacedView(orderID: id)
            // AUTH
            case .accountManagement: AccountManagementView()
            case .editProfile: EditProfileView()
            case .changePassword: ChangePasswordView()
            case .privacy: PrivacyView()
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(AppRouter())
        .environment(MerchantRouter())
        .environment(MerchantOfferStore())
        .environment(CampaignStore())
        .environment(MerchantPostStore())
        .environment(DiscoveryStore())
        .environment(LocationService())
        .environment(OrderStore())
        .environment(SavedOffersStore())
        .environment(ReelStore())
        .environment(ModerationStore())
        .environment(RewardsStore())
        .environment(PickupSettingsStore())
        .environment(AccountStore())
        .environment(BasketStore())
        .environment(BusinessAccountStore())
}
