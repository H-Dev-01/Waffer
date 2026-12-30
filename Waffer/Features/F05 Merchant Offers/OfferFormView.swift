//
//  OfferFormView.swift
//  Waffer
//
//  F05 – Screen 5.2 New Offer (also used to edit drafts, pending, live and rejected offers)
//  Figma: CreateOffer_Mohamed_202303626
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import SwiftUI

struct OfferFormView: View {
    @Environment(MerchantOfferStore.self) private var store
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// nil creates a new offer.
    let offerID: UUID?

    @State private var draft = MerchantOffer()
    @State private var originalText = ""
    @State private var offerText = ""
    @State private var loaded = false
    /// Turned on by Next: every error shows, even on fields that weren't edited.
    @State private var showErrors = false
    @State private var touched: Set<MerchantOffer.Field> = []
    /// Set by Save draft when the prices are wrong: scrolls to them and buzzes.
    @State private var refusedDraft = 0
    @FocusState private var focused: FocusField?

    private enum FocusField: Hashable { case title, original, offer, terms }

    private var errors: [MerchantOffer.Field: String] { draft.validationErrors() }
    private var existingStatus: MerchantOfferStatus? { offerID.flatMap { store.offer(id: $0)?.status() } }
    private var hasUnsentEdits: Bool { offerID.map(store.hasUnsentEdits) ?? false }
    private var isScheduled: Bool { offerID.flatMap { store.offer(id: $0)?.isScheduled() } ?? false }
    private var canSaveDraft: Bool { !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Two fields side by side (prices, dates); stacked at accessibility text sizes.
    private var pairLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    statusBanner

                    // 3 Offer title
                    field("Offer title", error: error(.title)) {
                        TextField("Offer title", text: $draft.title, prompt: placeholder("20% off any machboos tray"))
                            .focused($focused, equals: .title)
                            .submitLabel(.next)
                            .onSubmit { focused = .original }
                            .onChange(of: draft.title) { touched.insert(.title) }
                            .accessibilityLabel("Offer title")
                    }
                    .id(MerchantOffer.Field.title)

                    // 4 Category
                    // A menu styled as a field, so "Home food" lines up with the other values.
                    Menu {
                        Picker("Category", selection: $draft.category) {
                            ForEach(BusinessCategory.allCases) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        field("Category", error: nil) {
                            HStack {
                                Text(draft.category.rawValue)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.down")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(WafferTheme.muted)
                                    .accessibilityHidden(true)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Category")
                    .accessibilityValue(draft.category.rawValue)

                    // 5 Prices – the discount is calculated
                    VStack(alignment: .leading, spacing: 6) {
                        pairLayout {
                            field("Original price (BD)", error: nil, hasError: originalPriceHasError) {
                                TextField("Original price", text: $originalText, prompt: placeholder("6.000"))
                                    .keyboardType(.decimalPad)
                                    .focused($focused, equals: .original)
                                    .onChange(of: originalText) { _, text in
                                        draft.originalPrice = Self.parsePrice(text)
                                        touched.insert(.prices)
                                    }
                                    .accessibilityLabel("Original price in Bahraini dinars")
                            }
                            field("Offer price (BD)", error: nil, hasError: offerPriceHasError) {
                                TextField("Offer price", text: $offerText, prompt: placeholder("4.800"))
                                    .keyboardType(.decimalPad)
                                    .focused($focused, equals: .offer)
                                    .onChange(of: offerText) { _, text in
                                        draft.offerPrice = Self.parsePrice(text)
                                        touched.insert(.prices)
                                    }
                                    .accessibilityLabel("Offer price in Bahraini dinars")
                            }
                        }
                        if let message = error(.prices) {
                            ErrorText(message)
                        }
                    }
                    .id(MerchantOffer.Field.prices)

                    // 6 Dates – the error sits under Ends, as in the Figma frame
                    pairLayout {
                        MerchantDateField(label: "Starts", date: $draft.startDate, error: error(.startDate),
                                          earliest: earliestStart) { touched.formUnion([.startDate, .dates]) }
                        MerchantDateField(label: "Ends", date: $draft.endDate, error: error(.dates),
                                          earliest: draft.startDate) { touched.insert(.dates) }
                    }
                    .id(MerchantOffer.Field.dates)

                    // 7 Terms
                    // The placeholder wraps onto two lines as in Figma (a TextField prompt can't wrap).
                    field("Terms", error: nil) {
                        ZStack(alignment: .topLeading) {
                            if draft.terms.isEmpty {
                                Text(Self.termsPlaceholder)
                                    .foregroundStyle(WafferTheme.muted)
                                    .accessibilityHidden(true)
                                    .allowsHitTesting(false)
                            }
                            TextField("", text: $draft.terms, axis: .vertical)
                                .lineLimit(1...4)
                                .focused($focused, equals: .terms)
                                .accessibilityLabel("Terms")
                                .accessibilityHint(draft.terms.isEmpty ? "For example: \(Self.termsPlaceholder)" : "")
                        }
                    }

                    // 8 Pickup toggle
                    pickupToggle

                    // 9 Next – always tappable so it can show what's missing;
                    // faded like the Figma frame until the form is valid.
                    Button(draft.media == nil ? "Next: add photo or video" : "Next: review photo or video") {
                        next(proxy)
                    }
                    .buttonStyle(.wafferPrimary)
                    .opacity(draft.isValid() ? 1 : 0.45)
                    .accessibilityHint(draft.isValid() ? "" : "Shows what still needs to be filled in")
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: refusedDraft) {
                withAnimation { proxy.scrollTo(MerchantOffer.Field.prices, anchor: .top) }
            }
        }
        .sensoryFeedback(.error, trigger: refusedDraft)
        .wafferScreen(offerID == nil ? "New offer" : "Edit offer", trailing: saveDraftButton)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = nil }
            }
        }
        .onAppear(perform: load)
    }

    // MARK: Pickup toggle (card from Figma: 14 pt padding, 16 pt corners)

    private var pickupToggle: some View {
        Toggle(isOn: $draft.pickupAvailable) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Available for pickup orders")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WafferTheme.ink)
                Text(pickupSubtitle)
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
            }
        }
        .tint(WafferTheme.red)
        .wafferCard()
    }

    /// "Customers see “20% off” · pickup slots from your settings" (Figma), once both prices are in.
    private var pickupSubtitle: String {
        guard draft.pickupAvailable else { return "Customers redeem the offer in person only" }
        let deal = draft.discountPercent.map { "“\($0 == 100 ? "Free" : "\($0)% off")”" } ?? "your offer"
        return "Customers see \(deal) · pickup slots from your settings"
    }

    // MARK: Banner for existing offers

    @ViewBuilder
    private var statusBanner: some View {
        switch existingStatus {
        case .rejected:
            banner(icon: "exclamationmark.circle", tint: WafferTheme.red, background: WafferTheme.redSoft,
                   title: "Rejected by the Waffer team",
                   message: "Reason: \(store.offer(id: draft.id)?.rejectionReason ?? "See the admin's note.") Fix it and submit again."
                       + (store.offer(id: draft.id)?.hasLiveVersion == true ? " Customers still see the approved version." : ""))
        case .live:
            banner(icon: "info.circle", tint: WafferTheme.green, background: WafferTheme.greenSoft,
                   title: isScheduled ? "Approved, not started yet" : "This offer is live",
                   message: (hasUnsentEdits
                       ? "Your saved changes aren't sent yet. Tap Next to send them for review. "
                       : "Changes are reviewed before customers see them. ")
                       + (isScheduled ? "Until then the approved version keeps its start date."
                                      : "The current version stays live meanwhile."))
        case .pending:
            banner(icon: "clock", tint: WafferTheme.gold, background: WafferTheme.goldSoft,
                   title: "Waiting for review",
                   message: hasUnsentEdits
                       ? "Your saved changes aren't sent yet. Submitting them replaces the version being reviewed."
                       : "Submitting again replaces the version being reviewed.")
        default:
            EmptyView()
        }
    }

    private func banner(icon: String, tint: Color, background: Color, title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(tint).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(tint)
                Text(message).font(.subheadline).foregroundStyle(WafferTheme.ink)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .accessibilityElement(children: .combine)
    }

    // MARK: 2 Save draft

    private var saveDraftButton: AnyView {
        AnyView(
            Button("Save draft", action: saveDraft)
            .font(.body.weight(.semibold))
            // Faded when disabled: a plain red foreground would hide the disabled look.
            .foregroundStyle(canSaveDraft ? WafferTheme.red : WafferTheme.red.opacity(0.45))
            .disabled(!canSaveDraft)
            .accessibilityHint(canSaveDraft ? "" : "Add a title first")
        )
    }

    // MARK: Fields

    private func error(_ field: MerchantOffer.Field) -> String? {
        guard showErrors || touched.contains(field) else { return nil }
        return errors[field]
    }

    /// Which price box gets the red border when the prices are wrong.
    private var originalPriceHasError: Bool {
        guard error(.prices) != nil else { return false }
        return (draft.originalPrice ?? 0) <= 0
    }

    private var offerPriceHasError: Bool {
        guard error(.prices) != nil else { return false }
        guard let offer = draft.offerPrice else { return true }
        return offer < 0 || offer >= (draft.originalPrice ?? .infinity)
    }

    private func field<Content: View>(_ label: String, error: String?, hasError: Bool = false,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(MerchantStyle.label)
                .foregroundStyle(WafferTheme.ink)
                .accessibilityHidden(true)   // the control inside carries the same label
            MerchantFieldBox(hasError: hasError || error != nil) { content() }
            if let error { ErrorText(error) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The first day the Starts calendar offers: today, or the day a live or pending offer already started.
    private var earliestStart: Date {
        let today = Calendar.current.startOfDay(for: .now)
        guard !draft.mustStartFromToday, let saved = store.offer(id: draft.id)?.startDate else { return today }
        return min(saved, today)
    }

    // MARK: Actions

    private func load() {
        guard !loaded else { return takeSavedMedia() }
        loaded = true
        if let offerID, let existing = store.editableOffer(id: offerID) {
            draft = existing
            originalText = existing.originalPrice.map(Self.formatPrice) ?? ""
            offerText = existing.offerPrice.map(Self.formatPrice) ?? ""
            touched = []
            showErrors = existing.storedStatus == .rejected
        }
    }

    /// The photo or video is picked on the next screen (5.3) and saved there, so the form takes the
    /// saved one. Without this, Back and then Next removed it again (Hasan's test on #146).
    private func takeSavedMedia() {
        guard let saved = store.editableOffer(id: draft.id) else { return }
        draft.media = saved.media
    }

    /// A price that was typed but can't be read as a number, like "5.5.5". Without this
    /// check Save draft kept the offer and silently lost what was typed (bug #120).
    private var unreadablePriceError: String? {
        let isUnreadable = [originalText, offerText].contains {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && Self.parsePrice($0) == nil
        }
        return isUnreadable ? draft.validationErrors()[.prices] : nil
    }

    /// Saves an unfinished form. Empty fields are fine, but wrong prices aren't:
    /// it shows the red price error instead of saving them.
    private func saveDraft() {
        if let problem = draft.draftPriceError ?? unreadablePriceError {
            focused = nil
            touched.insert(.prices)
            refusedDraft += 1
            AccessibilityNotification.Announcement("Draft not saved. \(problem)").post()
            return
        }
        takeSavedMedia()
        store.saveDraft(draft)
        dismiss()
    }

    /// Saves the form and opens Add Media (5.3). The record is kept as a draft
    /// (or keeps its current status) until it is submitted. On an invalid form it
    /// shows every error and scrolls to the first one instead.
    private func next(_ proxy: ScrollViewProxy) {
        showErrors = true
        let problems = errors
        guard problems.isEmpty else {
            let order: [MerchantOffer.Field] = [.title, .prices, .startDate, .dates]
            if let first = order.first(where: { problems[$0] != nil }) {
                // Both date errors sit in the same row.
                withAnimation { proxy.scrollTo(first == .startDate ? .dates : first, anchor: .top) }
                AccessibilityNotification.Announcement("Check the form: \(problems[first] ?? "")").post()
            }
            return
        }
        focused = nil
        takeSavedMedia()
        store.saveDraft(draft)
        router.push(.offerMedia(draft.id))
    }

    /// Grey hint in an empty field, the same tone in every field as in Figma
    /// (the system's own placeholder grey is fainter).
    private func placeholder(_ text: String) -> Text {
        Text(text).foregroundStyle(WafferTheme.muted)
    }

    static let termsPlaceholder = "One per order. Pickup only. Not with other offers."

    /// Reads a price typed with Western or Arabic-Indic digits ("4.800", "٤٫٨٠٠", "4,8").
    nonisolated static func parsePrice(_ text: String) -> Double? {
        var normalised = ""
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0660...0x0669: normalised.append(Character(String(scalar.value - 0x0660)))  // ٠–٩
            case 0x06F0...0x06F9: normalised.append(Character(String(scalar.value - 0x06F0)))  // ۰–۹
            case 0x066B, 0x2C: normalised.append(".")                                           // ٫ and ,
            case 0x066C, 0x20, 0xA0: continue                                                   // ٬ and spaces
            default: normalised.unicodeScalars.append(scalar)
            }
        }
        guard !normalised.isEmpty, let value = Double(normalised), value.isFinite else { return nil }
        return value
    }

    nonisolated static func formatPrice(_ value: Double) -> String {
        String(format: "%.3f", value)
    }
}

#Preview {
    NavigationStack { OfferFormView(offerID: nil) }
        .environment(MerchantOfferStore())
        .environment(MerchantRouter())
}
