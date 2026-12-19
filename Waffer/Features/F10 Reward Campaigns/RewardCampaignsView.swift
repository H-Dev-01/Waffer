//
//  RewardCampaignsView.swift
//  Waffer
//
//  F10 – Screen 10.1 Reward Campaigns
//  Figma: MerchantCampaigns_Mohamed_202303626
//  Developer: Mohamed Aswad (202303626) · Tester: Hasan Abbas (202305766)
//

import SwiftUI

struct RewardCampaignsView: View {
    @Environment(CampaignStore.self) private var store
    @Environment(MerchantOfferStore.self) private var offers
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // At accessibility text sizes the title and New get their own lines,
                    // so neither splits mid-word ("Rewar-ds", "Ne-w": QA-F10 #50, bug #109).
                    if typeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 10) {
                            title
                            newButton
                        }
                    } else {
                        HStack {
                            title
                            Spacer()
                            newButton
                        }
                    }
                    Text("Run spin and scratch games on your live offers. You set the prize, the cap and the rules.")
                        .font(.subheadline)
                        .foregroundStyle(WafferTheme.muted)

                    if offers.liveOffers().isEmpty {
                        Label("You need a live offer before you can start a campaign.", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(WafferTheme.goldDark)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(WafferTheme.goldSoft, in: .rect(cornerRadius: 12))
                    }

                    let campaigns = store.sortedCampaigns(now: context.date)
                    if campaigns.isEmpty {
                        ContentUnavailableView("No campaigns yet", systemImage: "gift",
                                               description: Text("Tap New to run a Play & Win game on a live offer."))
                    }
                    // 2 Campaign cards
                    ForEach(campaigns) { campaign in
                        Button { router.push(.campaignSummary(campaign.id)) } label: {
                            CampaignCard(campaign: campaign, now: context.date)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .animation(.default, value: store.campaigns)
    }

    private var title: some View {
        Text("Rewards").font(.wafferHeadline(30))
            .accessibilityAddTraits(.isHeader)
    }

    // 1 New campaign
    private var newButton: some View {
        Button { router.push(.campaignForm(nil)) } label: {
            Label("New", systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(WafferTheme.red, in: .capsule)
        }
        .accessibilityLabel("New campaign")
    }
}

private struct CampaignCard: View {
    let campaign: RewardCampaign
    let now: Date
    @Environment(\.dynamicTypeSize) private var typeSize

    private var status: CampaignStatus { campaign.status(at: now) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if typeSize.isAccessibilitySize {
                // Largest text: the whole name with the badge under it, so
                // campaigns aren't all cut to "Spin &…" (bug #109).
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "gift").foregroundStyle(WafferTheme.gold)
                        Text(campaign.title).font(.subheadline.weight(.bold))
                    }
                    CampaignStatusBadge(status: status)   // 3
                }
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "gift").foregroundStyle(WafferTheme.gold)
                    Text(campaign.title).font(.subheadline.weight(.bold)).lineLimit(1)
                    Spacer()
                    CampaignStatusBadge(status: status)   // 3
                }
            }
            // 4 Cap progress
            CapProgressBar(progress: campaign.progress, dimmed: status == .ended)
            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                          : AnyLayout(HStackLayout())) {
                Text("Issued \(campaign.issued) / \(campaign.winnersCap)").fontWeight(.semibold)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text(trailingText)
            }
            .font(.caption)
            .foregroundStyle(WafferTheme.muted)
        }
        .padding(14)
        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        .opacity(status == .ended ? 0.6 : 1)       // 5 Ended campaign
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the campaign summary")
    }

    private var trailingText: String {
        switch status {
        case .live: return "Ends \(campaign.validUntil.formatted(.dateTime.day().month(.abbreviated)))"
        case .paused: return "Paused by you"
        case .ended:
            let date = (campaign.endedAt ?? campaign.validUntil).formatted(.dateTime.day().month(.abbreviated))
            switch campaign.effectiveEndReason(at: now) {
            case .capReached: return "Ended \(date) · cap reached"
            case .endedBySeller: return "Ended \(date) by you"
            case .expired, .none: return "Ended \(date)"
            }
        }
    }
}

struct CampaignStatusBadge: View {
    let status: CampaignStatus

    var body: some View {
        switch status {
        case .live: Pill(text: "Live", foreground: WafferTheme.green, background: WafferTheme.greenSoft)
        case .paused: Pill(text: "Paused", foreground: WafferTheme.goldDark, background: WafferTheme.goldSoft)
        case .ended: Pill(text: "Ended", foreground: WafferTheme.muted, background: WafferTheme.beige)
        }
    }
}

struct CapProgressBar: View {
    let progress: Double
    var dimmed = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(WafferTheme.beige)
                Capsule()
                    .fill(WafferTheme.red.opacity(dimmed ? 0.6 : 1))
                    .frame(width: max(8, proxy.size.width * progress))
            }
        }
        .frame(height: 8)
        .accessibilityElement()
        .accessibilityLabel("Rewards issued")
        .accessibilityValue("\(Int(progress * 100)) percent of the cap")
    }
}

#Preview {
    NavigationStack { RewardCampaignsView() }
        .environment(CampaignStore())
        .environment(MerchantOfferStore())
        .environment(MerchantRouter())
}
