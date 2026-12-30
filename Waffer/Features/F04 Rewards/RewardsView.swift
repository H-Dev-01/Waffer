//
//  RewardsView.swift
//  Waffer
//
//  F04 – Screens 4.1 Rewards, 4.2 Redeem Points, 4.3 Confirm Redemption and 4.5 Not Enough Points
//  Figma: Rewards, Redeem points, Overlay/Redeem · …, Voucher wallet
//  Developer: Abbas Naser (202300580) · Tester: Mohamed Aswad (202303626)
//

import SwiftUI

struct RewardsView: View {
    @Environment(RewardsStore.self) private var rewards
    @Environment(OrderStore.self) private var orders
    @Environment(CampaignStore.self) private var campaigns
    @Environment(MerchantOfferStore.self) private var merchantOffers
    @Environment(AppRouter.self) private var router
    @AppStorage("profile.firstName") private var firstName = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale   // RTL-1: for strings built in code

    enum CostFilter: String, CaseIterable { case all = "All", under800 = "Under 800", under1500 = "Under 1,500" }

    @State private var costFilter: CostFilter = .all
    @State private var confirming: CatalogueVoucher?          // 4.3
    @State private var shortOf: (item: CatalogueVoucher, needed: Int)?   // 4.5
    @State private var codeVoucher: Voucher?                  // 4.4
    @State private var sheet: QuickSheet?
    @State private var checkInEarned: Int?

    enum QuickSheet: String, Identifiable { case tiers, memberCode, promoCode, invite; var id: String { rawValue } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Rewards").wafferHeadlineFont(30)
                    Spacer()
                    Button { sheet = .tiers } label: {                          // 1 How it works
                        Image(systemName: "questionmark.circle")
                            .font(.title3)
                            .foregroundStyle(WafferTheme.ink)
                            .frame(width: 44, height: 44)
                            .background(WafferTheme.beige, in: .circle)
                    }
                    .accessibilityLabel("How membership works")
                }

                MembershipCard(points: rewards.points, tier: rewards.tier, progress: rewards.progressToGold,
                               pointsToGold: rewards.pointsToGold,
                               memberName: firstName.isEmpty ? "Waffer member" : firstName,
                               memberNumber: rewards.memberNumber)                // 2
                quickActions                                                        // 3
                checkInCard                                                         // 4
                playAndWinCard                                                      // 5
                redeemSection                                                       // 4.2
                walletSection
                waysToEarnSection
                activitySection
                Text("Points have no cash value and can't be exchanged for money. Vouchers are funded by Waffer or the home business.")
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)   // stays inside the margin in Arabic
            }
            .padding(16)
        }
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { rewards.startFollowingIfNeeded() }   // BE-5: points and history from Firestore
        .sheet(item: $sheet) { item in
            switch item {
            case .tiers: MembershipTiersSheet()
            case .memberCode: MemberCodeSheet()
            case .promoCode: PromoCodeSheet()
            case .invite: InviteSheet(code: inviteCode)
            }
        }
        .sheet(item: $codeVoucher) { VoucherCodeSheet(voucher: $0) }
        // 4.3 Confirm Redemption
        .alert(confirming.map { "Redeem \($0.title)?" } ?? "",
               isPresented: Binding(get: { confirming != nil }, set: { if !$0 { confirming = nil } }),
               presenting: confirming) { item in
            Button("Cancel", role: .cancel) {}
            Button("Redeem") { redeem(item) }
        } message: { item in
            Text("This uses \(item.cost, format: .number) points. Your new balance will be \(rewards.points - item.cost, format: .number). The voucher is saved to your wallet for 30 days.")
        }
        // 4.5 Not Enough Points
        .alert("Not enough points",
               isPresented: Binding(get: { shortOf != nil }, set: { if !$0 { shortOf = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("You need \(shortOf?.needed.formatted(.number.locale(Locale(identifier: "en"))) ?? "") more points for \(shortOf?.item.title ?? "this voucher"). Earn points with every pickup order and the daily check-in.")
        }
    }

    // MARK: 3 Quick actions

    /// At the accessibility text sizes rows stack and grids use one column, so nothing is cut off.
    private var isLarge: Bool { typeSize.isAccessibilitySize }

    private func row<Content: View>(spacing: CGFloat = 8, @ViewBuilder _ content: () -> Content) -> some View {
        let layout = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
                             : AnyLayout(HStackLayout(spacing: spacing))
        return layout(content)
    }

    private var quickActions: some View {
        let layout = isLarge ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            quickAction("qrcode", "Member code") { sheet = .memberCode }
            quickAction("tag", "Promo code") { sheet = .promoCode }
            quickAction("gift", "Invite") { sheet = .invite }
            quickAction("questionmark.circle", "How it works") { sheet = .tiers }
        }
    }

    private func quickAction(_ symbol: String, _ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { quickActionLabel(symbol, title) }
            .buttonStyle(.plain)
    }

    private func quickActionLabel(_ symbol: String, _ title: LocalizedStringKey) -> some View {
        let layout = isLarge ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 8))
        return layout {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(WafferTheme.gold)
                .frame(width: 40, height: 40)
                .background(WafferTheme.goldSoft, in: .circle)
                .accessibilityHidden(true)
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                .lineLimit(isLarge ? nil : 1).minimumScaleFactor(isLarge ? 1 : 0.8)
            if isLarge { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, isLarge ? 12 : 0)
        .background(WafferTheme.card, in: .rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
    }

    // MARK: 4 Daily check-in

    private var checkInCard: some View {
        let checkedIn = rewards.hasCheckedInToday()
        let completed = rewards.completedDays()
        let today = rewards.currentStreakDay()
        return VStack(alignment: .leading, spacing: 12) {
            row {
                Label("Daily check-in", systemImage: "flame")
                    .font(.headline)
                    .labelStyle(TintedIconLabelStyle(tint: WafferTheme.red))
                if !isLarge { Spacer() }
                if completed > 0 {
                    Pill(text: String(localized: LocalizedStringResource("\(completed)-day streak", locale: locale)), foreground: WafferTheme.red, background: WafferTheme.redSoft)
                }
            }
            Text("+\(RewardsStore.checkInPoints) points a day. Day 7 adds a \(RewardsStore.streakBonus)-point bonus.")
                .font(.caption).foregroundStyle(WafferTheme.muted)

            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { day in
                    let done = day <= completed
                    let isToday = day == today && !checkedIn
                    ZStack {
                        Circle().fill(done ? WafferTheme.red : (isToday ? Color.clear : WafferTheme.beige))
                        if isToday {
                            Circle().stroke(WafferTheme.red, style: StrokeStyle(lineWidth: 1.5, dash: [3]))
                        }
                        if done {
                            Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.white)
                        } else {
                            Text(day == 7 ? "+\(RewardsStore.streakBonus)" : "\(day)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isToday ? WafferTheme.red : WafferTheme.muted)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .aspectRatio(1, contentMode: .fit)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("\(completed) of 7 days checked in")

            Button {
                let earned = rewards.checkIn()
                if earned > 0 { checkInEarned = earned }
            } label: {
                // Text, not a String, so both titles are translated (RTL-1).
                if checkedIn {
                    Text("Checked in · come back tomorrow")
                } else {
                    Text("Check in today · +\(rewards.earned(today == 7 ? RewardsStore.checkInPoints + RewardsStore.streakBonus : RewardsStore.checkInPoints))")
                }
            }
            .buttonStyle(.wafferPrimary)
            .disabled(checkedIn)

            if let checkInEarned {
                Label("+\(checkInEarned) points added", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.green)
            }
        }
        .wafferCard()
        .sensoryFeedback(.success, trigger: checkedIn)
        .animation(.snappy, value: checkedIn)
    }

    // MARK: 5 Play & Win

    private var playAndWinCard: some View {
        let list = campaigns.customerCampaigns(sellerBusiness: merchantOffers.business)
        let left = rewards.totalPlaysLeft(in: list)
        return Button { router.push(.playAndWin) } label: {
            row(spacing: 12) {
                Image(systemName: "gift")
                    .font(.title3)
                    .foregroundStyle(WafferTheme.gold)
                    .frame(width: 48, height: 48)
                    .background(WafferTheme.goldSoft, in: .rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Play & win").font(.headline).foregroundStyle(WafferTheme.ink)
                    Text(left == 1 ? LocalizedStringKey("1 play left today · win vouchers from home businesses")
                                   : "\(left) plays left today · win vouchers from home businesses")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                        .multilineTextAlignment(.leading)
                }
                if !isLarge {
                    Spacer()
                    Image(systemName: "chevron.forward").foregroundStyle(WafferTheme.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .wafferCard()
        }
        .buttonStyle(.plain)
        .task { await rewards.loadPlays(list) }   // BE-5: plays used on any phone
    }

    // MARK: 4.2 Redeem points

    private var redeemSection: some View {
        let items = rewards.catalogue.filter { item in
            switch costFilter {
            case .all: true
            case .under800: item.cost < 800
            case .under1500: item.cost < 1500
            }
        }
        return VStack(alignment: .leading, spacing: 12) {
            row(spacing: 4) {
                HStack {
                    Image(systemName: "diamond.fill").font(.caption2).foregroundStyle(WafferTheme.gold)
                    Text("Redeem points").font(.title3.weight(.bold))
                }
                if !isLarge { Spacer() }
                Text("You have \(rewards.points, format: .number)").font(.caption).foregroundStyle(WafferTheme.muted)
            }
            row {
                ForEach(CostFilter.allCases, id: \.self) { option in
                    Button(LocalizedStringKey(option.rawValue)) { costFilter = option }
                        .font(.subheadline.weight(costFilter == option ? .semibold : .regular))
                        .foregroundStyle(costFilter == option ? Color.white : WafferTheme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(costFilter == option ? WafferTheme.red : WafferTheme.beige, in: .capsule)
                        .accessibilityAddTraits(costFilter == option ? .isSelected : [])
                }
            }
            LazyVGrid(columns: isLarge ? [GridItem(.flexible())]
                                       : [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                ForEach(items) { item in voucherCard(item) }
            }
        }
        .animation(.snappy, value: costFilter)
    }

    private func voucherCard(_ item: CatalogueVoucher) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ArtworkView(symbol: item.symbol, photoID: item.business.id, cornerRadius: 12).frame(height: 96)
            Text("\(item.cost, format: .number) pts").font(.caption.weight(.bold)).foregroundStyle(WafferTheme.gold)
            Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(isLarge ? nil : 2)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)
            Text(item.business.name).font(.caption).foregroundStyle(WafferTheme.muted).lineLimit(isLarge ? nil : 1)
            Button("Redeem") {
                if rewards.canAfford(item) {
                    confirming = item
                } else {
                    shortOf = (item, item.cost - rewards.points)
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(rewards.canAfford(item) ? Color.white : WafferTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(rewards.canAfford(item) ? WafferTheme.red : WafferTheme.beige, in: .rect(cornerRadius: 10))
            .accessibilityHint(rewards.canAfford(item) ? "" : "Not enough points yet")
        }
        .padding(10)
        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
    }

    private func redeem(_ item: CatalogueVoucher) {
        guard let voucher = try? rewards.redeem(item) else {
            shortOf = (item, item.cost - rewards.points)
            return
        }
        orders.addVoucher(voucher)
        codeVoucher = voucher
    }

    // MARK: Voucher wallet

    private var walletSection: some View {
        let vouchers = orders.walletVouchers()
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "diamond.fill").font(.caption2).foregroundStyle(WafferTheme.gold)
                Text("Voucher wallet").font(.title3.weight(.bold))
                Spacer()
                if vouchers.count > 2 {
                    Button("See all") { router.push(.voucherWallet) }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.red)
                }
            }
            if vouchers.isEmpty {
                Text("Vouchers you win or redeem appear here.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
            }
            ForEach(vouchers.prefix(2)) { voucher in
                WalletRow(voucher: voucher) { codeVoucher = voucher }
            }
        }
    }

    // MARK: Ways to earn (Figma: Rewards › Ways to earn)

    private var waysToEarnSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Ways to earn").sectionLabel()
            VStack(spacing: 0) {
                let ways: [(symbol: String, title: LocalizedStringKey, detail: LocalizedStringKey, points: Int)] = [
                    ("calendar", "Daily check-in", "Every day", RewardsStore.checkInPoints),
                    ("bag", "Order with an offer", "From any Waffer home business", 50),
                    ("person.2", "Invite a friend", "When they redeem their first deal", 100),
                    ("flame", "7-day streak bonus", "Check in 7 days in a row", RewardsStore.streakBonus),
                ]
                ForEach(Array(ways.enumerated()), id: \.offset) { index, way in
                    row(spacing: 12) {
                        Image(systemName: way.symbol)
                            .foregroundStyle(WafferTheme.gold)
                            .frame(width: 36, height: 36)
                            .background(WafferTheme.goldSoft, in: .circle)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(way.title).font(.subheadline.weight(.semibold))
                            Text(way.detail).font(.caption).foregroundStyle(WafferTheme.muted)
                        }
                        if !isLarge { Spacer() }
                        Text("+\(way.points)")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(WafferTheme.green)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .accessibilityElement(children: .combine)
                    if index < ways.count - 1 { Divider() }
                }
            }
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        }
    }

    /// "AHMED100": the first name and the 100 points both friends get (Figma: Overlay/Invite).
    private var inviteCode: String {
        let name = firstName.split(separator: " ").first.map { String($0).uppercased() } ?? ""
        return name.isEmpty ? "WFR\(rewards.memberNumber.suffix(4))" : "\(name)100"
    }

    // MARK: Recent activity

    @ViewBuilder
    private var activitySection: some View {
        if !rewards.activity.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Recent activity").sectionLabel()
                VStack(spacing: 0) {
                    let recent = Array(rewards.activity.prefix(5))
                    ForEach(Array(recent.enumerated()), id: \.element.id) { index, entry in
                        row(spacing: 4) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.displayTitle).font(.subheadline)
                                Text(entry.date.formatted(.relative(presentation: .named).locale(AppText.locale)))
                                    .font(.caption).foregroundStyle(WafferTheme.muted)
                            }
                            if !isLarge { Spacer() }
                            Text(entry.points > 0 ? "+\(entry.points)" : "\(entry.points)")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(entry.points > 0 ? WafferTheme.green : WafferTheme.muted)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        if index < recent.count - 1 { Divider() }
                    }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
            }
        }
    }
}

// MARK: - Membership card (4.1, element 2)

/// Figma "Membership card": brand red with the white five-point band of the Bahrain flag
/// on the leading edge (left in English, right in Arabic).
struct MembershipCard: View {
    let points: Int
    let tier: MembershipTier
    let progress: Double
    let pointsToGold: Int
    let memberName: String
    let memberNumber: String

    @Environment(\.dynamicTypeSize) private var typeSize
    private static let bandWidth: CGFloat = 30

    var body: some View {
        let row = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout())
        return VStack(alignment: .leading, spacing: 10) {
            row {
                Text("WAFFER REWARDS").font(.caption.weight(.bold)).kerning(1.5).foregroundStyle(WafferTheme.star)
                if !typeSize.isAccessibilitySize { Spacer() }
                Label {
                    Text(LocalizedStringKey(tier.rawValue)).foregroundStyle(WafferTheme.white).fixedSize()
                } icon: {
                    Image(systemName: "star.fill").foregroundStyle(WafferTheme.star)
                }
                .font(.caption.weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(.black.opacity(0.15), in: .capsule)
                .overlay(Capsule().stroke(WafferTheme.star, lineWidth: 1))
            }
            Text("Points balance").font(.caption).foregroundStyle(WafferTheme.white.opacity(0.85)).padding(.top, 6)
            Text(points, format: .number)   // digits follow the app's language (RTL-1)
                .wafferNumberFont(44, weight: .bold)   // grows with text size (#61)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(WafferTheme.white)
                .contentTransition(.numericText())
            // Progress to Gold: white bar on a see-through track, 8 pt high
            Capsule().fill(WafferTheme.white.opacity(0.25))
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule().fill(WafferTheme.white).frame(width: geo.size.width * min(max(progress, 0), 1))
                    }
                }
                .padding(.top, 6)
                .accessibilityHidden(true)
            row {
                Text(tier == .gold ? LocalizedStringKey("Gold member") : "\(pointsToGold, format: .number) to Gold")
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("Gold at \(MembershipTier.goldThreshold, format: .number)")
            }
            .font(.caption)
            .foregroundStyle(WafferTheme.white.opacity(0.9))
            Rectangle().fill(WafferTheme.star).frame(height: 1).padding(.vertical, 4)   // gold foil
            row {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Member").font(.caption).foregroundStyle(WafferTheme.white.opacity(0.85))
                    Text(memberName).font(.headline).foregroundStyle(WafferTheme.white)
                }
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("•••• \(memberNumber)").font(.system(.subheadline, design: .monospaced)).foregroundStyle(WafferTheme.white)
            }
        }
        .padding(.vertical, 20)
        .padding(.leading, Self.bandWidth + 14)
        .padding(.trailing, 20)
        .background {
            // Brand red in light and dark mode, darker towards the bottom corner
            WafferTheme.red
                .overlay(LinearGradient(colors: [.clear, .black.opacity(0.32)],
                                        startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .leading) {
                    FlagBand().fill(WafferTheme.white).frame(width: Self.bandWidth)
                }
                .accessibilityHidden(true)
        }
        .clipShape(.rect(cornerRadius: 22))   // the flag band sits inside the rounded card, as in Figma
        .shadow(color: WafferTheme.red.opacity(0.25), radius: 12, y: 6)
        .animation(.snappy, value: points)
        .accessibilityElement(children: .combine)
    }
}

/// The white band of the Bahrain flag: a solid strip with five points facing into the red.
/// Mirrored in right-to-left layouts, so the points always face the card's content.
struct FlagBand: Shape {
    var points = 5

    func path(in rect: CGRect) -> Path {
        let base = rect.minX + rect.width * 0.45
        let step = rect.height / CGFloat(points)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: base, y: rect.minY))
        for i in 0..<points {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + step * (CGFloat(i) + 0.5)))
            path.addLine(to: CGPoint(x: base, y: rect.minY + step * CGFloat(i + 1)))
        }
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }

    nonisolated var layoutDirectionBehavior: LayoutDirectionBehavior { .mirrors }
}

struct WalletRow: View {
    let voucher: Voucher
    let onShowCode: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        let row = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                          : AnyLayout(HStackLayout(spacing: 12))
        return row {
            VStack(alignment: .leading, spacing: 2) {
                Text(voucher.title).font(.subheadline.weight(.semibold))
                // RTL-1: built from Text so "Any home business" and "until …" are translated.
                Group {
                    let business = voucher.businessName.map { Text(verbatim: $0) } ?? Text("Any home business")
                    if let expiresAt = voucher.expiresAt {
                        Text("\(business) · until \(expiresAt, format: .dateTime.day().month(.abbreviated))")
                    } else {
                        business
                    }
                }
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            if !isLarge { Spacer() }
            Button("Show code", action: onShowCode)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WafferTheme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(WafferTheme.beige, in: .rect(cornerRadius: 10))
        }
        .wafferCard(padding: 12)
    }
}

struct TintedIconLabelStyle: LabelStyle {
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.foregroundStyle(tint)
            configuration.title
        }
    }
}

#Preview {
    NavigationStack { RewardsView() }
        .environment(RewardsStore())
        .environment(OrderStore())
        .environment(CampaignStore())
        .environment(MerchantOfferStore())
        .environment(AppRouter())
}
