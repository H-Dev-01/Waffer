//
//  CampaignFormView.swift
//  Waffer
//
//  F10 – Screen 10.2 New Campaign (also edits an existing campaign's rules)
//  Figma: CreateCampaign_Mohamed_202303626
//  Developer: Mohamed Aswad (202303626) · Tester: Hasan Abbas (202305766)
//

import SwiftUI

struct CampaignFormView: View {
    @Environment(CampaignStore.self) private var store
    @Environment(MerchantOfferStore.self) private var offers
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dismiss) private var dismiss

    /// nil creates a new campaign.
    let campaignID: UUID?

    @State private var draft = RewardCampaign()
    @State private var minimumOrderText = "2.000"
    @State private var loaded = false

    private var isEditing: Bool { campaignID != nil }
    private var errors: [RewardCampaign.Field: String] { draft.validationErrors() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 2 Linked offer (live offers only)
                labeled("Linked offer (live offers only)", error: errors[.offer]) {
                    if isEditing {
                        Text(draft.linkedOfferTitle).foregroundStyle(WafferTheme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Menu {
                            ForEach(offers.liveOffers()) { offer in
                                Button(offer.title) { draft.link(to: offer); clampValidity() }
                            }
                        } label: {
                            HStack {
                                Text(draft.linkedOfferID == nil ? "Choose a live offer" : draft.linkedOfferTitle)
                                    .foregroundStyle(draft.linkedOfferID == nil ? WafferTheme.muted : WafferTheme.ink)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down").font(.caption)
                                    .foregroundStyle(WafferTheme.muted)
                            }
                        }
                        .disabled(offers.liveOffers().isEmpty)
                    }
                }
                if offers.liveOffers().isEmpty && !isEditing {
                    ErrorText("You have no live offers. Create an offer and wait for approval first.")
                }

                // 3 Game type
                VStack(alignment: .leading, spacing: 8) {
                    Text("Game type").sectionLabel()
                    MerchantSegmented(options: Array(GameType.allCases), selection: $draft.gameType) { $0.rawValue }
                }

                // 4 Prize and cap
                HStack(alignment: .top, spacing: 12) {
                    labeled("Top prize", error: nil) {
                        Picker("Top prize", selection: $draft.topPrizePercent) {
                            ForEach(RewardCampaign.prizeOptions, id: \.self) { percent in
                                Text(percent == 100 ? "Free item" : "\(percent)% off").tag(percent)
                            }
                        }
                        .labelsHidden()
                        .tint(WafferTheme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    labeled("Winners cap", error: errors[.cap]) {
                        MerchantNumberField(value: $draft.winnersCap, placeholder: "100")
                    }
                }

                // 5 Limits
                HStack(alignment: .top, spacing: 12) {
                    labeled("Plays per user / day", error: errors[.plays]) {
                        MerchantNumberField(value: $draft.playsPerUserPerDay, placeholder: "2")
                    }
                    labeled("Min. order (BD)", error: errors[.minimumOrder]) {
                        TextField("2.000", text: $minimumOrderText)
                            .keyboardType(.decimalPad)
                            .onChange(of: minimumOrderText) { _, text in
                                draft.minimumOrder = OfferFormView.parsePrice(text) ?? 0
                            }
                    }
                }

                // 6 Validity with error
                VStack(alignment: .leading, spacing: 6) {
                    MerchantDateField(label: "Reward valid until", date: $draft.validUntil,
                                      hasError: errors[.validity] != nil)
                    if let message = errors[.validity] { ErrorText(message) }
                }

                // 7 Cost estimate
                if draft.linkedOfferID != nil {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "gift").foregroundStyle(WafferTheme.gold)
                        Text("Most it can cost you: \(draft.winnersCap) winners × \(draft.prizeValue.bd) = \(draft.maximumCost.bd)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.gold)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WafferTheme.goldSoft, in: .rect(cornerRadius: 12))
                    .accessibilityElement(children: .combine)
                }

                // 8 Launch
                Button(isEditing ? "Save changes" : "Launch campaign") {
                    store.save(draft)
                    if isEditing {
                        dismiss()
                    } else {
                        router.reset(to: [.campaignSummary(draft.id)])
                    }
                }
                .buttonStyle(.wafferPrimary)
                .disabled(!draft.isValid())

            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen(isEditing ? "Edit campaign" : "New campaign")
        .onAppear(perform: load)
    }

    private func labeled<Content: View>(_ label: String, error: String?,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(MerchantStyle.label)
            MerchantFieldBox(hasError: error != nil) { content() }
            if let error { ErrorText(error) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let campaignID, let existing = store.campaign(id: campaignID) {
            draft = existing
            minimumOrderText = OfferFormView.formatPrice(existing.minimumOrder)
        } else if let first = offers.liveOffers().first {
            draft.link(to: first)
            draft.validUntil = Calendar.current.startOfDay(for: first.endDate)
        }
    }

    /// Picking an offer that ends sooner pulls the validity date back to its end date.
    private func clampValidity() {
        guard let ends = draft.linkedOfferEnds else { return }
        if draft.validUntil > ends { draft.validUntil = Calendar.current.startOfDay(for: ends) }
    }
}

#Preview {
    NavigationStack { CampaignFormView(campaignID: nil) }
        .environment(CampaignStore())
        .environment(MerchantOfferStore())
        .environment(MerchantRouter())
}
