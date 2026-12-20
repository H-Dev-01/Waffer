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
    @Environment(\.dynamicTypeSize) private var typeSize

    /// nil creates a new campaign.
    let campaignID: UUID?

    @State private var draft = RewardCampaign()
    @State private var minimumOrderText = "2.000"
    @State private var loaded = false

    private var isEditing: Bool { campaignID != nil }
    /// The draft's rule errors plus the minimum order text, which the draft can't see:
    /// "abc" must not be saved as BD 0.000 (review on #60, QA-F10 #50 step 7).
    private var errors: [RewardCampaign.Field: String] {
        var errors = draft.validationErrors()
        let text = minimumOrderText.trimmingCharacters(in: .whitespaces)
        if text.isEmpty {
            errors[.minimumOrder] = "Enter a minimum order, or 0 for none."
        } else if OfferFormView.parsePrice(text) == nil {
            errors[.minimumOrder] = "Enter an amount in BD, like 2.000."
        }
        return errors
    }

    /// Two fields side by side, stacked at accessibility text sizes.
    private var rowLayout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 18))
                                     : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 2 Linked offer (live offers only)
                labeled("Linked offer (live offers only)", error: errors[.offer]) {
                    if isEditing {
                        Text(draft.linkedOfferTitle).foregroundStyle(WafferTheme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel("Linked offer, \(draft.linkedOfferTitle)")
                    } else {
                        Menu {
                            ForEach(offers.liveOffers()) { offer in
                                Button(offer.title) { draft.link(to: offer); clampValidity() }
                            }
                        } label: {
                            HStack {
                                Text(draft.linkedOfferID == nil ? "Choose a live offer" : draft.linkedOfferTitle)
                                    .foregroundStyle(draft.linkedOfferID == nil ? WafferTheme.muted : WafferTheme.ink)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down").font(.caption)
                                    .foregroundStyle(WafferTheme.muted)
                            }
                        }
                        .disabled(offers.liveOffers().isEmpty)
                        // VoiceOver read only the offer's name as a pop up button (bug #110).
                        .accessibilityLabel("Linked offer")
                        .accessibilityValue(draft.linkedOfferID == nil ? "Choose a live offer" : draft.linkedOfferTitle)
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
                rowLayout {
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
                        MerchantNumberField(value: $draft.winnersCap, title: "Winners cap", placeholder: "100")
                    }
                }

                // 5 Limits
                rowLayout {
                    labeled("Plays per user / day", error: errors[.plays]) {
                        MerchantNumberField(value: $draft.playsPerUserPerDay, title: "Plays per user per day",
                                            placeholder: "2")
                    }
                    labeled("Min. order (BD)", error: errors[.minimumOrder]) {
                        TextField("Minimum order in BD", text: $minimumOrderText, prompt: Text("2.000"))
                            .keyboardType(.decimalPad)
                            .accessibilityLabel("Minimum order in BD")   // bug #110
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
                        // goldDark: gold text on goldSoft was only 2.8:1 (QA-F10 #50 step 16).
                        Text(draft.prizeValue > 0
                             ? "Most it can cost you: \(draft.winnersCap) winners × \(draft.prizeValue.bd) = \(draft.maximumCost.bd)"
                             : "Add a price to this offer to see what the campaign can cost you.")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.goldDark)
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
                .disabled(!errors.isEmpty)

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
