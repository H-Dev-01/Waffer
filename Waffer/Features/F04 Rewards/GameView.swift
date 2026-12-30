//
//  GameView.swift
//  Waffer
//
//  F04 – Screens 4.7 Spin & Win (also the scratch card), 4.8 Spin Result (Win) and 4.9 No Win
//  Figma: SpinWheel_Abbas_202300580, SpinResult_Abbas_202300580, Overlay/No win_Abbas_202300580
//  Developer: Abbas Naser (202300580) · Tester: Mohamed Aswad (202303626)
//

import SwiftUI

struct GameView: View {
    @Environment(CampaignStore.self) private var campaigns
    @Environment(RewardsStore.self) private var rewards
    @Environment(OrderStore.self) private var orders
    @Environment(MerchantOfferStore.self) private var merchantOffers

    let campaignID: UUID

    @State private var isPlaying = false
    @State private var rotation: Double = 0
    @State private var wonVoucher: Voucher?          // 4.8
    @State private var showingNoWin = false          // 4.9
    @State private var showingPlayError = false      // BE-5: no connection
    @State private var scratchOutcome: GameOutcome?
    @State private var scratchRevealed = false
    @State private var scratchPrize: Voucher?        // saved when the card is drawn

    /// The campaign with its business filled in (the seller's own campaigns have none).
    private var campaign: RewardCampaign? {
        campaigns.customerCampaigns(sellerBusiness: merchantOffers.business).first { $0.id == campaignID }
            ?? campaigns.campaign(id: campaignID)
    }

    var body: some View {
        Group {
            if let campaign {
                let left = rewards.playsLeft(in: campaign)
                ScrollView {
                    VStack(spacing: 20) {
                        rulesBox(campaign)                                       // 2
                        if campaign.gameType == .spinWheel {
                            SpinWheel(segments: RewardsStore.segments(for: campaign), rotation: rotation)   // 3
                                .frame(width: 280, height: 300)
                        } else {
                            ScratchCard(outcome: scratchOutcome, isRevealed: $scratchRevealed,
                                        canScratch: scratchOutcome != nil)
                                .frame(width: 280, height: 220)
                        }
                        // 4 Plays counter
                        Text("Plays left today: \(left)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WafferTheme.gold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(WafferTheme.goldSoft, in: .capsule)
                            .contentTransition(.numericText())

                        // 5 Spin / Scratch button
                        if campaign.status() != .live {
                            ErrorText("This game isn't running right now.")
                        } else if left == 0 && !isPlaying && scratchOutcome == nil {
                            Text("No plays left today. Come back tomorrow for more.")
                                .font(.subheadline).foregroundStyle(WafferTheme.muted)
                        }
                        Button(buttonTitle(campaign)) { play(campaign) }
                            .buttonStyle(.wafferPrimary)
                            .disabled(isPlaying || left == 0 || campaign.status() != .live
                                      || (scratchOutcome != nil && !scratchRevealed))
                        if campaign.minimumOrder > 0 {
                            Text("Prizes apply to pickup orders of \(campaign.minimumOrder.bd) or more.")
                                .font(.caption).foregroundStyle(WafferTheme.muted)
                        }
                    }
                    .padding(16)
                }
                .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
                .wafferScreen(campaign.gameType == .spinWheel ? "Spin & win" : "Scratch & win")
                // 4.9 No Win
                .alert("Not this time", isPresented: $showingNoWin) {
                    Button("OK") { resetScratch() }
                } message: {
                    let remaining = rewards.playsLeft(in: campaign)
                    Text(remaining > 0 ? AppText.string("You have \(PlayAvailability.playsText(remaining)) left today. Good luck!")
                                       : AppText.string("That was your last play today. Come back tomorrow."))
                }
                .alert("Couldn't start the game", isPresented: $showingPlayError) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Check your connection and try again. This play wasn't used.")
                }
                // 4.8 Spin Result
                .fullScreenCover(item: $wonVoucher) { voucher in
                    WinResultView(voucher: voucher, campaign: campaign, playsLeft: rewards.playsLeft(in: campaign)) {
                        wonVoucher = nil
                        resetScratch()
                    }
                }
                .onChange(of: scratchRevealed) { _, revealed in
                    if revealed, scratchOutcome != nil { showResult(scratchPrize) }
                }
                // BE-5: plays used today on any phone.
                .task(id: campaign.id) { await rewards.loadPlays(campaign) }
            } else {
                ContentUnavailableView("Game not found", systemImage: "gift").foregroundStyle(WafferTheme.ink).wafferScreen("Play & win")
            }
        }
    }

    private func rulesBox(_ campaign: RewardCampaign) -> some View {
        Label {
            Text("One \(campaign.gameType == .spinWheel ? AppText.string("spin") : AppText.string("card")) uses one play. Prizes are set by \(campaign.business?.name ?? AppText.string("the business")) and are valid \(Self.validityText(campaign)) on pickup orders there.")
                .font(.subheadline)
        } icon: {
            Image(systemName: "exclamationmark.circle").foregroundStyle(WafferTheme.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
    }

    /// A prize lasts 7 days, or until the campaign's validity ends if that comes first.
    static func validityText(_ campaign: RewardCampaign, now: Date = .now) -> String {
        let sevenDays = Calendar.current.date(byAdding: .day, value: 7, to: now) ?? now
        return campaign.endOfValidity < sevenDays
            // validUntil is the last day the seller picked; endOfValidity is midnight after it.
            ? AppText.string("until \(campaign.validUntil.formatted(.dateTime.day().month(.abbreviated).locale(AppText.locale)))")
            : AppText.string("for 7 days")
    }

    private func buttonTitle(_ campaign: RewardCampaign) -> String {
        if campaign.gameType == .spinWheel { return isPlaying ? AppText.string("Spinning…") : AppText.string("Spin") }
        if scratchOutcome != nil && !scratchRevealed { return AppText.string("Scratch the card") }
        return AppText.string("Get a card")
    }

    // MARK: Playing

    private func play(_ campaign: RewardCampaign) {
        isPlaying = true
        Task {
            // BE-5: the play is counted in Firestore first, so the daily limit holds on two phones.
            do {
                let allowed = try await rewards.claimPlay(campaign)
                isPlaying = false
                guard allowed else { return }
            } catch {
                isPlaying = false
                showingPlayError = true
                return
            }
            run(campaign)
        }
    }

    private func run(_ campaign: RewardCampaign) {
        guard let outcome = rewards.play(campaign) else { return }
        // The play counts for the campaign's statistics (F10) whatever the result.
        campaigns.recordPlay(campaignID: campaign.id, won: outcome != .tryAgain)
        // Save the prize as soon as the play is used, so leaving the screen never loses it.
        let prize = RewardsStore.voucher(for: outcome, in: campaign)
        if let prize { orders.addVoucher(prize) }

        if campaign.gameType == .scratchCard {
            scratchRevealed = false
            scratchPrize = prize
            scratchOutcome = outcome
            return
        }

        // Spin so the wheel stops with the chosen segment under the pointer.
        let segments = RewardsStore.segments(for: campaign)
        let matching = segments.indices.filter { segments[$0] == outcome }
        let index = matching.randomElement() ?? 0
        let segmentAngle = 360.0 / Double(segments.count)
        let target = 360 - (Double(index) * segmentAngle + segmentAngle / 2)
        let current = rotation.truncatingRemainder(dividingBy: 360)
        isPlaying = true
        withAnimation(.timingCurve(0.15, 0.8, 0.2, 1, duration: 3.2)) {
            rotation += 5 * 360 + (target - current) + Double.random(in: -segmentAngle * 0.3...segmentAngle * 0.3)
        } completion: {
            isPlaying = false
            showResult(prize)
        }
    }

    /// 4.8 Result or 4.9 No Win. The prize is already in the wallet.
    private func showResult(_ prize: Voucher?) {
        if let prize { wonVoucher = prize } else { showingNoWin = true }
    }

    private func resetScratch() {
        scratchOutcome = nil
        scratchPrize = nil
        scratchRevealed = false
    }
}

// MARK: - Wheel (4.7, element 3)

struct SpinWheel: View {
    let segments: [GameOutcome]
    let rotation: Double

    private func fill(_ index: Int) -> Color {
        switch segments[index] {
        case .tryAgain: index % 4 == 1 ? WafferTheme.beige : WafferTheme.card
        case .prize(let percent): percent >= 20 || percent == 100 ? WafferTheme.red : WafferTheme.gold
        }
    }

    var body: some View {
        VStack(spacing: -6) {
            Image(systemName: "arrowtriangle.down.fill")
                .font(.title)
                .foregroundStyle(WafferTheme.ink)
                .zIndex(1)
                .accessibilityHidden(true)
            ZStack {
                ForEach(segments.indices, id: \.self) { index in
                    let angle = 360.0 / Double(segments.count)
                    WheelSlice(start: .degrees(Double(index) * angle - 90), end: .degrees(Double(index + 1) * angle - 90))
                        .fill(fill(index))
                    Text(segments[index].label)
                        .font(.caption.weight(.bold))
                        // The wheel has a fixed size, so its labels stop growing at xxLarge and
                        // shrink to fit their slice; VoiceOver reads them from accessibilityValue.
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(width: 64)
                        .foregroundStyle(segments[index] == .tryAgain ? WafferTheme.ink : .white)
                        .offset(y: -82)
                        .rotationEffect(.degrees(Double(index) * angle + angle / 2))
                }
                Circle().stroke(WafferTheme.ink, lineWidth: 5)
                Circle().fill(WafferTheme.ink).frame(width: 40, height: 40)
                Circle().fill(WafferTheme.gold).frame(width: 18, height: 18)
            }
            .frame(width: 260, height: 260)
            .rotationEffect(.degrees(rotation))
        }
        .accessibilityElement()
        .accessibilityLabel("Prize wheel")
        .accessibilityValue(segments.map(\.label).joined(separator: ", "))
    }
}

private struct WheelSlice: Shape {
    let start: Angle
    let end: Angle

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        path.move(to: center)
        path.addArc(center: center, radius: min(rect.width, rect.height) / 2,
                    startAngle: start, endAngle: end, clockwise: false)
        path.closeSubpath()
        return path
    }
}

// MARK: - Scratch card

struct ScratchCard: View {
    let outcome: GameOutcome?
    @Binding var isRevealed: Bool
    let canScratch: Bool

    @State private var points: [CGPoint] = []
    @State private var scratched: Set<Int> = []   // grid cells the finger has cleared
    @State private var cardSize: CGSize = .zero

    /// The card is split into a grid; it opens once this share of the cells is scratched.
    private static let columns = 12, rows = 8
    private static let revealShare = 0.6
    private static let brushRadius: CGFloat = 22

    var body: some View {
        ZStack {
            // What's underneath
            RoundedRectangle(cornerRadius: 18)
                .fill(WafferTheme.goldSoft)
                .overlay {
                    VStack(spacing: 6) {
                        Image(systemName: outcome == .tryAgain ? "face.dashed" : "gift.fill")
                            .font(.largeTitle)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .foregroundStyle(outcome == .tryAgain ? WafferTheme.muted : WafferTheme.red)
                            .accessibilityHidden(true)
                        Text(outcome?.label ?? "")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(WafferTheme.ink)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.4)   // the card has a fixed size, so large text shrinks to fit
                    }
                    .padding(12)
                }

            // The foil, erased where the finger moves
            if !isRevealed {
                Canvas { context, size in
                    context.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 18),
                                 with: .linearGradient(Gradient(colors: [WafferTheme.gold, WafferTheme.star]),
                                                       startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                    context.blendMode = .clear
                    for point in points {
                        let r = Self.brushRadius
                        context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
                                     with: .color(.black))
                    }
                }
                .compositingGroup()
                .overlay {
                    if points.isEmpty {
                        Text(canScratch ? "Scratch here" : "Tap “Get a card” to play")
                            .font(.headline).foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.5)
                            .padding(12)
                            .allowsHitTesting(false)
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard canScratch, !isRevealed else { return }
                            let point = value.location
                            // Skip points right next to the last one, so a slow finger doesn't pile them up.
                            if let last = points.last, hypot(point.x - last.x, point.y - last.y) < 4 { return }
                            points.append(point)
                            scratch(at: point)
                            // Reveal once enough of the card has been scratched, not after a number of moves.
                            let total = Self.columns * Self.rows
                            if Double(scratched.count) / Double(total) >= Self.revealShare {
                                withAnimation { isRevealed = true }
                            }
                        }
                )
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { cardSize = $0 }
        .onChange(of: outcome) { points = []; scratched = [] }
        // A new card starts covered, even when it has the same result as the last one.
        .onChange(of: isRevealed) { _, revealed in
            if !revealed { points = []; scratched = [] }
        }
        .accessibilityElement()
        .accessibilityLabel(isRevealed ? "Scratch card: \(outcome?.label ?? "")" : "Scratch card")
        .accessibilityAction(named: "Reveal") { if canScratch { isRevealed = true } }
    }

    /// Marks every grid cell whose centre is under the brush at this point.
    private func scratch(at point: CGPoint) {
        guard cardSize.width > 0, cardSize.height > 0 else { return }
        let cellWidth = cardSize.width / CGFloat(Self.columns)
        let cellHeight = cardSize.height / CGFloat(Self.rows)
        for row in 0..<Self.rows {
            for column in 0..<Self.columns {
                let centre = CGPoint(x: (CGFloat(column) + 0.5) * cellWidth, y: (CGFloat(row) + 0.5) * cellHeight)
                if hypot(centre.x - point.x, centre.y - point.y) <= Self.brushRadius {
                    scratched.insert(row * Self.columns + column)
                }
            }
        }
    }
}

// MARK: - 4.8 Spin Result (Win)

struct WinResultView: View {
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(AppRouter.self) private var router

    let voucher: Voucher
    let campaign: RewardCampaign
    let playsLeft: Int
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    Spacer()
                    Button("Close", action: onClose)                         // 1
                        .fontWeight(.semibold)
                        .foregroundStyle(WafferTheme.red)
                }
                Image(systemName: "gift")                                   // 2
                    .wafferNumberFont(34, weight: .regular)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // stays inside its 88 pt circle
                    .foregroundStyle(WafferTheme.gold)
                    .frame(width: 88, height: 88)
                    .background(WafferTheme.goldSoft, in: .circle)
                Text(headline).wafferHeadlineFont(28).multilineTextAlignment(.center)
                Text("Your voucher is already saved in your wallet.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)

                // 3 Voucher details
                VStack(alignment: .leading, spacing: 10) {
                    Text(voucher.title).font(.headline)
                    Text(voucher.businessName ?? "").font(.caption).foregroundStyle(WafferTheme.gold)
                    Divider()
                    DetailRow(label: "Valid until",
                              value: voucher.expiresAt?.formatted(.dateTime.day().month(.abbreviated).year().locale(AppText.locale)) ?? "–")
                    DetailRow(label: "Use on", value: voucher.minimumOrder > 0
                              ? AppText.string("Pickup orders of \(voucher.minimumOrder.bd) or more · one use")
                              : "Pickup orders · one use")
                    DetailRow(label: "Worth", value: voucher.amount.bd)
                    DetailRow(label: "Code", value: voucher.code)
                }
                .padding(16)
                .background(WafferTheme.goldSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))

                // 4 Use in a pickup order
                if let offer = linkedOffer {
                    Button("Use in a pickup order") {
                        onClose()
                        router.selectedTab = .home
                        router.homePath = [.offerDetail(offer), .reviewOrderWithVoucher(offer, voucher)]
                    }
                    .buttonStyle(.wafferPrimary)
                }
                // 5 Play again
                if playsLeft > 0 {
                    Button("Play again (\(playsLeft) left)", action: onClose)
                        .buttonStyle(.wafferSecondary)
                }
            }
            .padding(16)
        }
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .background(WafferTheme.cream.ignoresSafeArea())
        .sensoryFeedback(.success, trigger: voucher.id)
    }

    private var headline: String {
        voucher.title.lowercased().hasPrefix("free")
            ? AppText.string("You won a free treat!")
            : AppText.string("You won \(voucher.title.components(separatedBy: " at ").first ?? AppText.string("a prize"))!")
    }

    /// The campaign's offer, if customers can still order it for pickup.
    private var linkedOffer: Offer? {
        guard let id = campaign.linkedOfferID else { return nil }
        return discovery.liveOffers().first { $0.id == id && $0.pickupAvailable }
    }
}

#Preview {
    let campaigns = CampaignStore()
    return NavigationStack { GameView(campaignID: campaigns.campaigns[0].id) }
        .environment(campaigns)
        .environment(RewardsStore())
        .environment(OrderStore())
        .environment(MerchantOfferStore())
        .environment(DiscoveryStore())
        .environment(AppRouter())
}
