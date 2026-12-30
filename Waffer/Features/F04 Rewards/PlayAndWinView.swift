//
//  PlayAndWinView.swift
//  Waffer
//
//  F04 – Screen 4.6 Play & Win
//  Figma: PlayAndWin_Abbas_202300580
//  Developer: Abbas Naser (202300580) · Tester: Mohamed Aswad (202303626)
//

import SwiftUI

struct PlayAndWinView: View {
    @Environment(CampaignStore.self) private var campaigns
    @Environment(RewardsStore.self) private var rewards
    @Environment(MerchantOfferStore.self) private var merchantOffers
    @Environment(AppRouter.self) private var router

    var body: some View {
        let list = campaigns.customerCampaigns(sellerBusiness: merchantOffers.business)
        let left = rewards.totalPlaysLeft(in: list)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Spin, scratch, win").wafferHeadlineFont(28)
                Text("Prizes are set by each home business. Anything you win goes straight to your wallet.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)

                // 3 Plays left
                Label("\(PlayAvailability.playsText(left)) left today", systemImage: "flame")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.gold)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(WafferTheme.goldSoft, in: .capsule)

                if list.isEmpty {
                    ContentUnavailableView("No games right now", systemImage: "gift",
                                           description: Text("Home businesses haven't started any Play & Win campaigns yet."))
                }
                // 4–5 Campaign cards
                ForEach(list) { campaign in
                    let state = availability(campaign)
                    Button {
                        router.push(.playCampaign(campaign.id))
                    } label: {
                        CampaignPlayCard(campaign: campaign, state: state)
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isLocked)
                }
            }
            .padding(16)
        }
        .foregroundStyle(WafferTheme.ink)   // readable in dark mode too
        .onAppear { rewards.startFollowingIfNeeded() }   // BE-5
        .task { await rewards.loadPlays(list) }            // BE-5: plays used on any phone
        .wafferScreen("Play & win", trailing: AnyView(
            Button("Wallet") { router.push(.voucherWallet) }        // 2
                .fontWeight(.semibold)
                .foregroundStyle(WafferTheme.red)))
    }

    private func availability(_ campaign: RewardCampaign) -> PlayAvailability {
        switch campaign.status() {
        case .paused: return .locked(AppText.string("Paused by the business"), detail: AppText.string("Check back soon"))
        case .ended:
            return campaign.effectiveEndReason() == .capReached
                ? .locked(AppText.string("All \(campaign.winnersCap) prizes have been claimed"), detail: AppText.string("Check back next week"))
                : .locked(AppText.string("This game has ended"),
                          detail: AppText.string("Ended \((campaign.endedAt ?? campaign.validUntil).formatted(.dateTime.day().month(.abbreviated).locale(AppText.locale)))"))
        case .live:
            let left = rewards.playsLeft(in: campaign)
            return left > 0 ? .playable(playsLeft: left) : .noPlaysToday
        }
    }
}

enum PlayAvailability: Hashable {
    case playable(playsLeft: Int)
    case noPlaysToday
    case locked(String, detail: String)

    /// "1 play", "3 plays".
    static func playsText(_ count: Int) -> String {
        AppText.isArabic ? AppText.arabicCount(count, one: "محاولة واحدة", two: "محاولتان", few: "محاولات", many: "محاولة")
                         : "\(count) play\(count == 1 ? "" : "s")"
    }

    var isLocked: Bool { if case .locked = self { true } else { false } }
}

private struct CampaignPlayCard: View {
    let campaign: RewardCampaign
    let state: PlayAvailability

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        let row = isLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                          : AnyLayout(HStackLayout(spacing: 12))
        return row {
            ArtworkView(symbol: campaign.business?.symbol ?? "gift", photoID: campaign.business?.id, cornerRadius: 12)
                .frame(width: 64, height: 64)
                .saturation(state.isLocked ? 0 : 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(AppText.translated(campaign.gameType.cardName)) at \(campaign.business?.name ?? AppText.string("a home business"))")
                    .font(.subheadline.weight(.bold))
                    .multilineTextAlignment(.leading)
                switch state {
                case .locked(let reason, let detail):
                    Text(reason).font(.caption).foregroundStyle(WafferTheme.muted)
                    Text(detail).font(.caption.weight(.semibold)).foregroundStyle(WafferTheme.muted)
                default:
                    Text(prizeLine).font(.caption).foregroundStyle(WafferTheme.muted)
                    Text("Ends \(campaign.validUntil.formatted(.dateTime.day().month(.abbreviated).locale(AppText.locale)))")
                        .font(.caption.weight(.semibold)).foregroundStyle(WafferTheme.gold)
                }
            }
            .foregroundStyle(WafferTheme.ink)
            if !isLarge { Spacer(minLength: 6) }
            switch state {
            case .playable: Pill(text: "Play", foreground: WafferTheme.red, background: WafferTheme.redSoft)
            case .noPlaysToday: Pill(text: "Tomorrow", foreground: WafferTheme.muted, background: WafferTheme.beige)
            case .locked: Pill(text: "Locked", foreground: WafferTheme.muted, background: WafferTheme.beige)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        .opacity(state.isLocked ? 0.55 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityHint(state.isLocked ? "Can't be played" : "Opens the game")
    }

    private var prizeLine: String {
        campaign.topPrizePercent == 100
            ? AppText.string("Win a \(campaign.linkedOfferTitle.lowercased())")
            : AppText.string("Win up to \(campaign.topPrizePercent)% off · \(campaign.linkedOfferTitle.lowercased())")
    }
}

#Preview {
    NavigationStack { PlayAndWinView() }
        .environment(CampaignStore())
        .environment(RewardsStore())
        .environment(MerchantOfferStore())
        .environment(AppRouter())
}
