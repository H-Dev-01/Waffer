//
//  CampaignSummaryView.swift
//  Waffer
//
//  F10 – Screen 10.3 Campaign Summary
//  Figma: CampaignSummary_Mohamed_202303626
//  Developer: Mohamed Aswad (202303626) · Tester: Hasan Abbas (202305766)
//

import SwiftUI

struct CampaignSummaryView: View {
    @Environment(CampaignStore.self) private var store
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    let campaignID: UUID

    @State private var confirmingEnd = false

    var body: some View {
        Group {
            if let campaign = store.campaign(id: campaignID) {
                content(campaign)
                    .wafferScreen(campaign.gameType.cardName, trailing: editButton(campaign))
            } else {
                ContentUnavailableView("Campaign not found", systemImage: "gift")
                    .wafferScreen("Campaign")
            }
        }
    }

    private func content(_ campaign: RewardCampaign) -> some View {
        let status = campaign.status()
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 3 Status and linked offer
                HStack(spacing: 8) {
                    CampaignStatusBadge(status: status)
                    Text("\(campaign.linkedOfferTitle) · ends \(campaign.validUntil.formatted(.dateTime.day().month(.abbreviated)))")
                        .font(.subheadline)
                        .foregroundStyle(WafferTheme.muted)
                        .lineLimit(1)
                }

                // 4 Counters (stacked at accessibility text sizes so "Issued" isn't split)
                (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10))
                                              : AnyLayout(HStackLayout(spacing: 10))) {
                    counter(campaign.plays, "Plays")
                    counter(campaign.issued, "Issued")
                    counter(campaign.used, "Used")
                }

                // 5 Cap progress
                VStack(alignment: .leading, spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            Text("Rewards issued")
                            Spacer()
                            Text("\(campaign.issued) of \(campaign.winnersCap)")
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Rewards issued")
                            Text("\(campaign.issued) of \(campaign.winnersCap)")
                        }
                    }
                    .font(.subheadline.weight(.bold))
                    CapProgressBar(progress: campaign.progress, dimmed: status == .ended)
                    Text(status == .ended && campaign.effectiveEndReason() == .capReached
                         ? "The cap was reached, so the campaign ended automatically."
                         : "The campaign ends automatically when the cap is reached.")
                        .font(.caption)
                        .foregroundStyle(WafferTheme.muted)
                }
                .wafferCard()

                // 6 Rules summary (read-only)
                VStack(spacing: 10) {
                    DetailRow(label: "Prizes", value: campaign.prizeLadderText)
                    DetailRow(label: "Plays", value: "\(campaign.playsPerUserPerDay) per user per day")
                    DetailRow(label: "Minimum order", value: campaign.minimumOrder.bd)
                    DetailRow(label: "Rewards valid until",
                              value: campaign.validUntil.formatted(.dateTime.day().month(.abbreviated).year()))
                }
                .wafferCard()

                // 7–8 Pause and End
                if status != .ended {
                    HStack(spacing: 12) {
                        Button(status == .paused ? "Resume" : "Pause") {
                            store.togglePause(id: campaign.id)
                        }
                        .buttonStyle(.wafferSecondary)

                        Button("End campaign") { confirmingEnd = true }
                            .font(.body.weight(.semibold))
                            .foregroundStyle(WafferTheme.ink)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(WafferTheme.card, in: .rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
                    }
                    Text(status == .paused
                         ? "Paused: customers can't play. Rewards already won stay valid."
                         : "Pausing stops new plays. Rewards already won stay valid.")
                        .font(.caption)
                        .foregroundStyle(WafferTheme.muted)
                        .frame(maxWidth: .infinity)
                } else {
                    Label("This campaign has ended. Rewards already won stay valid until \(campaign.validUntil.formatted(.dateTime.day().month(.abbreviated))).",
                          systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(WafferTheme.muted)
                }

                #if DEBUG
                if status == .live {
                    // Until F04 (customer Play & Win) is merged, simulate customer activity.
                    Menu("Demo: simulate customer plays") {
                        Button("10 plays, 3 winners") { simulate(campaign.id, plays: 10, wins: 3) }
                        Button("Play until the cap is reached") {
                            simulate(campaign.id, plays: campaign.winnersCap - campaign.issued,
                                     wins: campaign.winnersCap - campaign.issued)
                        }
                        Button("A customer uses a reward") { store.recordRewardUsed(campaignID: campaign.id) }
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
                    .frame(maxWidth: .infinity)
                }
                #endif
            }
            .padding(16)
        }
        .animation(.default, value: campaign)
        .confirmationDialog("End this campaign?", isPresented: $confirmingEnd, titleVisibility: .visible) {
            Button("End campaign", role: .destructive) { store.end(id: campaign.id) }
        } message: {
            Text("Customers can no longer play. Rewards already won stay valid. This can't be undone.")
        }
    }

    // 2 Edit link
    private func editButton(_ campaign: RewardCampaign) -> AnyView? {
        guard campaign.status() != .ended else { return nil }
        return AnyView(
            Button("Edit") { router.push(.campaignForm(campaign.id)) }
                .fontWeight(.semibold)
                .foregroundStyle(WafferTheme.red)
        )
    }

    private func counter(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.wafferNumber(28, weight: .bold))   // grows with the text size
                .contentTransition(.numericText())
            Text(label).font(.caption).foregroundStyle(WafferTheme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        .accessibilityElement(children: .combine)
    }

    private func simulate(_ id: UUID, plays: Int, wins: Int) {
        for index in 0..<max(plays, 0) {
            store.recordPlay(campaignID: id, won: index < wins)
        }
    }
}

#Preview {
    let store = CampaignStore()
    return NavigationStack { CampaignSummaryView(campaignID: store.campaigns[0].id) }
        .environment(store)
        .environment(MerchantRouter())
}
