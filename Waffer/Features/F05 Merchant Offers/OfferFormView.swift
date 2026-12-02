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

    /// nil creates a new offer.
    let offerID: UUID?

    @State private var draft = MerchantOffer()
    @State private var originalText = ""
    @State private var offerText = ""
    @State private var loaded = false
    @State private var showErrors = false          // errors appear once a field has been edited
    @State private var touched: Set<MerchantOffer.Field> = []
    @FocusState private var focused: FocusField?

    private enum FocusField: Hashable { case title, original, offer, terms }

    private var errors: [MerchantOffer.Field: String] { draft.validationErrors() }
    private var existingStatus: MerchantOfferStatus? { offerID.flatMap { store.offer(id: $0)?.status() } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                statusBanner

                // 3 Offer title
                field("Offer title", error: error(.title)) {
                    TextField("20% off any machboos tray", text: $draft.title)
                        .focused($focused, equals: .title)
                        .submitLabel(.next)
                        .onSubmit { focused = .original }
                        .onChange(of: draft.title) { touched.insert(.title) }
                }

                // 4 Category
                field("Category", error: nil) {
                    Picker("Category", selection: $draft.category) {
                        ForEach(BusinessCategory.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .labelsHidden()
                    .tint(WafferTheme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // 5 Prices – the discount is calculated
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top, spacing: 12) {
                        field("Original price (BD)", error: nil) {
                            TextField("6.000", text: $originalText)
                                .keyboardType(.decimalPad)
                                .focused($focused, equals: .original)
                                .onChange(of: originalText) { _, text in
                                    draft.originalPrice = Self.parsePrice(text)
                                    touched.insert(.prices)
                                }
                        }
                        field("Offer price (BD)", error: nil) {
                            TextField("4.800", text: $offerText)
                                .keyboardType(.decimalPad)
                                .focused($focused, equals: .offer)
                                .onChange(of: offerText) { _, text in
                                    draft.offerPrice = Self.parsePrice(text)
                                    touched.insert(.prices)
                                }
                        }
                    }
                    if let message = error(.prices) {
                        ErrorText(message)
                    } else if let percent = draft.discountPercent {
                        Text("Customers see “\(percent == 100 ? "Free" : "\(percent)% off")”.")
                            .font(.caption)
                            .foregroundStyle(WafferTheme.green)
                    }
                }

                // 6 Dates with error
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        dateField("Starts", selection: $draft.startDate, hasError: false)
                        dateField("Ends", selection: $draft.endDate, hasError: error(.dates) != nil)
                    }
                    if let message = error(.dates) { ErrorText(message) }
                }

                // 7 Terms
                field("Terms", error: nil) {
                    TextField("One per order. Pickup only. Not with other offers.", text: $draft.terms, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($focused, equals: .terms)
                }

                // 8 Pickup toggle
                Toggle(isOn: $draft.pickupAvailable) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Available for pickup orders").font(.subheadline.weight(.semibold))
                        Text(draft.pickupAvailable
                             ? "Customers see “\(draft.discountPercent.map { "\($0)% off" } ?? "your offer")” · pickup slots from your settings"
                             : "Customers redeem the offer in person only")
                            .font(.caption).foregroundStyle(WafferTheme.muted)
                    }
                }
                .tint(WafferTheme.red)
                .wafferCard()

                // 9 Next
                Button(draft.media == nil ? "Next: add photo or video" : "Next: review photo or video") { next() }
                    .buttonStyle(.wafferPrimary)
                    .disabled(!draft.isValid())
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen(offerID == nil ? "New offer" : "Edit offer", trailing: saveDraftButton)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = nil }
            }
        }
        .onAppear(perform: load)
    }

    // MARK: Banner for existing offers

    @ViewBuilder
    private var statusBanner: some View {
        switch existingStatus {
        case .rejected:
            banner(icon: "exclamationmark.circle", tint: WafferTheme.red, background: WafferTheme.redSoft,
                   title: "Rejected by the Waffer team",
                   message: "Reason: \(store.offer(id: draft.id)?.rejectionReason ?? "See the admin's note.") Fix it and submit again.")
        case .live:
            banner(icon: "info.circle", tint: WafferTheme.green, background: WafferTheme.greenSoft,
                   title: "This offer is live",
                   message: "Changes are reviewed before customers see them. The current version stays live meanwhile.")
        case .pending:
            banner(icon: "clock", tint: WafferTheme.gold, background: WafferTheme.goldSoft,
                   title: "Waiting for review",
                   message: "Submitting again replaces the version being reviewed.")
        default:
            EmptyView()
        }
    }

    private func banner(icon: String, tint: Color, background: Color, title: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.bold)).foregroundStyle(tint)
                Text(message).font(.subheadline).foregroundStyle(WafferTheme.ink)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: .rect(cornerRadius: WafferTheme.cornerRadius))
    }

    // MARK: 2 Save draft

    private var saveDraftButton: AnyView {
        AnyView(
            Button("Save draft") {
                store.saveDraft(draft)
                dismiss()
            }
            .fontWeight(.semibold)
            .foregroundStyle(WafferTheme.red)
            .disabled(draft.title.trimmingCharacters(in: .whitespaces).isEmpty)
        )
    }

    // MARK: Fields

    private func error(_ field: MerchantOffer.Field) -> String? {
        guard showErrors || touched.contains(field) else { return nil }
        return errors[field]
    }

    private func field<Content: View>(_ label: String, error: String?,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold))
            content()
                .padding(.horizontal, 14)
                .frame(minHeight: 50)
                .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(error == nil ? WafferTheme.border : WafferTheme.red, lineWidth: error == nil ? 1 : 1.5))
            if let error { ErrorText(error) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dateField(_ label: String, selection: Binding<Date>, hasError: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline.weight(.semibold))
            DatePicker(label, selection: selection, displayedComponents: .date)
                .labelsHidden()
                .tint(WafferTheme.red)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                .background(hasError ? WafferTheme.redSoft : WafferTheme.beige, in: .rect(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(hasError ? WafferTheme.red : WafferTheme.border, lineWidth: hasError ? 1.5 : 1))
                .onChange(of: selection.wrappedValue) { touched.insert(.dates) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let offerID, let existing = store.offer(id: offerID) {
            draft = existing
            originalText = existing.originalPrice.map(Self.formatPrice) ?? ""
            offerText = existing.offerPrice.map(Self.formatPrice) ?? ""
            touched = []
            showErrors = existing.storedStatus == .rejected
        }
    }

    /// Saves the form and opens Add Media (5.3). The record is kept as a draft
    /// (or keeps its current status) until it is submitted.
    private func next() {
        showErrors = true
        guard draft.isValid() else { return }
        focused = nil
        store.saveDraft(draft)
        router.push(.offerMedia(draft.id))
    }

    static func parsePrice(_ text: String) -> Double? {
        let normalised = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard !normalised.isEmpty, let value = Double(normalised) else { return nil }
        return value
    }

    static func formatPrice(_ value: Double) -> String {
        String(format: "%.3f", value)
    }
}

/// Red validation message shown under a field.
struct ErrorText: View {
    let message: String
    init(_ message: String) { self.message = message }

    var body: some View {
        Label(message, systemImage: "exclamationmark.circle")
            .font(.caption)
            .foregroundStyle(WafferTheme.red)
    }
}

#Preview {
    NavigationStack { OfferFormView(offerID: nil) }
        .environment(MerchantOfferStore())
        .environment(MerchantRouter())
}
