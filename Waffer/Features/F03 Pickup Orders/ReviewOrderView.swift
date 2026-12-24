//
//  ReviewOrderView.swift
//  Waffer
//
//  F03 – Customer Pickup Order Placement and Status
//  Screens 3.1 Review Order and 3.2 Time Slot Unavailable
//  Figma: PickupReview_Husain_202303186, Overlay/Slot unavailable_Husain_202303186
//  Developer: Husain Jaafar (202303186)
//

import SwiftUI
import MapKit

struct ReviewOrderView: View {
    @Environment(OrderStore.self) private var store
    @Environment(AppRouter.self) private var router
    /// The customer's first name from the profile, shown to the seller (F09).
    @AppStorage(ProfileKeys.firstName) private var firstName = ""
    @Environment(\.dynamicTypeSize) private var typeSize

    let offer: Offer

    @State private var quantity = 1
    @State private var slots: [PickupSlot] = []
    @State private var selectedSlot: PickupSlot?
    @State private var selectedVoucher: Voucher?
    @State private var showingVoucherPicker = false
    @State private var unavailableSlot: PickupSlot?   // drives screen 3.2
    @State private var errorMessage: String?
    /// True while a live order is being saved, so it can't be placed twice.
    @State private var isPlacing = false

    private let maxQuantity = 10

    /// `preselectedVoucher` comes from F04's "Use in a pickup order" (screen 4.8).
    init(offer: Offer, preselectedVoucher: Voucher? = nil) {
        self.offer = offer
        _selectedVoucher = State(initialValue: preselectedVoucher)
    }

    /// The order's price after the offer's discount, before any voucher.
    private func orderAmount(quantity: Int) -> Double {
        let base = PriceSummary(offer: offer, quantity: quantity, voucher: nil)
        return base.subtotal - base.offerDiscount
    }

    /// Why the chosen voucher can't be used on this order, if it can't.
    private var voucherIssue: VoucherIssue? {
        selectedVoucher?.issue(for: offer, orderAmount: orderAmount(quantity: quantity))
    }

    /// The voucher only counts in the price when it applies to this order.
    private var price: PriceSummary {
        PriceSummary(offer: offer, quantity: quantity, voucher: voucherIssue == nil ? selectedVoucher : nil)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                itemCard
                pickupTimeSection
                pickupLocationSection
                voucherSection
                priceSummary
                placeOrderButton
            }
            .padding(16)
        }
        .wafferScreen("Review order")
        .onAppear {
            loadSlots()
            useWalletCopyOfVoucher()
        }
        // BE-4: live booking counts, so a time another customer just filled shows as full.
        .task(id: offer.business.id) { await store.followSlots(for: offer.business) }
        .onChange(of: store.bookingCounts(for: offer.business)) { loadSlots() }
        .alert("That time just filled up",
               isPresented: Binding(get: { unavailableSlot != nil },
                                    set: { if !$0 { unavailableSlot = nil } }),
               presenting: unavailableSlot) { _ in
            Button("OK", role: .cancel) { loadSlots() }
        } message: { slot in
            Text("\(slot.label) is no longer available at \(offer.business.name). Choose another pickup time to place your order.")
        }
        .alert("Couldn't place order",
               isPresented: Binding(get: { errorMessage != nil },
                                    set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(isPresented: $showingVoucherPicker) {
            VoucherPickerView(vouchers: store.usableVouchers(), selected: $selectedVoucher) { voucher in
                voucher.issue(for: offer, orderAmount: orderAmount(quantity: quantity))
            }
                .presentationDetents([.medium])
        }
    }

    // MARK: 1–2 Item and quantity stepper

    /// At accessibility text sizes a row is stacked into a column, so the screen never
    /// grows wider than the phone (SETUP-2 retest, AX3).
    private var isLargeText: Bool { typeSize.isAccessibilitySize }

    private var rowLayout: AnyLayout {
        isLargeText ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(spacing: 12))
    }

    private var itemCard: some View {
        // Side by side when it fits; otherwise stacked, also at large sizes below the
        // accessibility range, so the screen never grows wider than the phone.
        ViewThatFits(in: .horizontal) {
            if !isLargeText { itemRow(stacked: false) }
            itemRow(stacked: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wafferCard()
    }

    private func itemRow(stacked: Bool) -> some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                             : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            OfferThumbnail(symbol: offer.symbol, size: 64)
            VStack(alignment: .leading, spacing: 3) {
                Text(offer.itemName).font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(offer.business.name) · \(offerShortLabel)")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                priceLine(stacked: stacked)
            }
            if !stacked { Spacer(minLength: 0) }
            // Never more than the offer has left ("Only 6 left").
            QuantityStepper(value: $quantity, range: 1...max(1, min(maxQuantity, offer.quantityLeft ?? maxQuantity)))
                .fixedSize()
        }
    }

    /// The offer price and the crossed-out original price. Next to the stepper the line
    /// keeps its size so "BD 10.200" never breaks; when stacked, the two prices may wrap.
    @ViewBuilder
    private func priceLine(stacked: Bool) -> some View {
        let prices = HStack(spacing: 6) {
            Text(offer.offerPrice.bd).fontWeight(.bold).foregroundStyle(WafferTheme.red)
            if offer.discountPercent > 0 {
                Text(offer.originalPrice.bd).strikethrough()
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
        }
        .font(.subheadline)
        .lineLimit(1)

        if stacked {
            ViewThatFits(in: .horizontal) {
                prices
                VStack(alignment: .leading, spacing: 2) {
                    Text(offer.offerPrice.bd).fontWeight(.bold).foregroundStyle(WafferTheme.red)
                    if offer.discountPercent > 0 {
                        Text(offer.originalPrice.bd).strikethrough()
                            .font(.caption).foregroundStyle(WafferTheme.muted)
                    }
                }
                .font(.subheadline)
            }
        } else {
            prices.fixedSize()
        }
    }

    /// True when the offer is a plain "x% off". Offers with their own badge ("FREE", "1+1",
    /// "2 FOR 5") still take their price off as a percent, but say it in their own words.
    private var isPercentOffer: Bool { offer.badge == "\(offer.discountPercent)% OFF" }

    /// Under the item name: "10% off", or the badge the business page shows ("FREE").
    private var offerShortLabel: String {
        isPercentOffer ? "\(offer.discountPercent)% off" : offer.badge
    }

    /// In the price summary: "10% off", or the offer itself ("Free karak with any breakfast
    /// tray"), so it matches the offer card the customer tapped on the business page.
    private var offerSummaryLabel: String {
        isPercentOffer ? "\(offer.discountPercent)% off" : offer.title
    }

    // MARK: 3–4 Pickup time slots

    private var pickupTimeSection: some View {
        VStack(spacing: 10) {
            Text("Pickup time · \(slotDayLabel)").sectionLabel()
            if slots.isEmpty {
                Text(noSlotsMessage)
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(slots) { slot in
                        SlotChip(slot: slot, isFull: slot.isFull,
                                 isSelected: slot == selectedSlot && !slot.isFull,
                                 dayTag: dayTag(for: slot)) {
                            // Read the time as it stands now: it may have filled up live (BE-4).
                            let current = slots.first { $0 == slot } ?? slot
                            if current.isFull {
                                unavailableSlot = current
                            } else {
                                selectedSlot = current
                            }
                        }
                    }
                }
            }
        }
    }

    /// "Tomorrow" on a chip whose slot falls on a later day than the section label, e.g. the
    /// 12:00 AM and 12:30 AM slots offered between 10 and 11 PM (re-review nit).
    private func dayTag(for slot: PickupSlot) -> String? {
        guard let first = slots.first?.time,
              !Calendar.current.isDate(slot.time, inSameDayAs: first) else { return nil }
        return Calendar.current.isDateInTomorrow(slot.time) ? "Tomorrow" : slot.time.formatted(.dateTime.weekday(.abbreviated))
    }

    /// "Today", or "Tomorrow" late in the evening when the next slots fall after midnight.
    private var slotDayLabel: String {
        guard let first = slots.first?.time else { return "Today" }
        if Calendar.current.isDateInToday(first) { return "Today" }
        if Calendar.current.isDateInTomorrow(first) { return "Tomorrow" }
        return first.formatted(.dateTime.weekday(.wide))
    }

    // MARK: 5 Pickup location

    private var pickupLocationSection: some View {
        VStack(spacing: 10) {
            Text("Pickup from").sectionLabel()
            rowLayout {
                Image(systemName: "mappin.circle")
                    .font(.title2)
                    .foregroundStyle(WafferTheme.red)
                    .frame(width: 44, height: 44)
                    .background(WafferTheme.redSoft, in: .rect(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(offer.business.name).font(.subheadline.weight(.semibold))
                    Text(offer.business.address).font(.caption).foregroundStyle(WafferTheme.muted)
                }
                if !isLargeText { Spacer(minLength: 0) }
                Button("Directions") { Directions.open(to: offer.business) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .wafferCard()
        }
    }

    // MARK: 6 Voucher

    private var voucherSection: some View {
        VStack(spacing: 10) {
            Text("Voucher").sectionLabel()
            Button { showingVoucherPicker = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "gift").foregroundStyle(WafferTheme.gold)
                    Text(voucherTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(walletIsEmpty && selectedVoucher == nil
                                         ? WafferTheme.muted : WafferTheme.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").foregroundStyle(WafferTheme.muted)
                }
                .wafferCard()
            }
            .buttonStyle(.plain)
            .disabled(walletIsEmpty && selectedVoucher == nil)
            if let voucherIssue {
                Label(voucherIssue.message, systemImage: "exclamationmark.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var walletIsEmpty: Bool { store.usableVouchers().isEmpty }

    private var voucherTitle: String {
        if let selectedVoucher { return "\(selectedVoucher.title) · from your wallet" }
        return walletIsEmpty ? "No vouchers in your wallet" : "Add a voucher from your wallet"
    }

    // MARK: 7 Price summary

    private var priceSummary: some View {
        VStack(spacing: 10) {
            DetailRow(label: "Subtotal", value: price.subtotal.bd)
            if price.offerDiscount > 0 {
                DetailRow(label: "Today's offer (\(offerSummaryLabel))",
                          value: "− " + price.offerDiscount.bd, valueColor: WafferTheme.green)
            }
            DetailRow(label: "Voucher",
                      value: selectedVoucher == nil ? "None" : voucherIssue != nil ? "Not applied" : "− " + price.voucherDiscount.bd,
                      valueColor: selectedVoucher == nil || voucherIssue != nil ? WafferTheme.muted : WafferTheme.green)
            Divider()
            DetailRow(label: "Pay at pickup", value: price.total.bd, bold: true)
        }
        .wafferCard()
    }

    // MARK: 8 Place pickup order

    private var placeOrderButton: some View {
        VStack(spacing: 12) {
            Button("Place pickup order", action: placeOrder)
                .buttonStyle(.wafferPrimary)
                .disabled(selectedSlot == nil || isPlacing)
            Text(selectedSlot == nil
                 ? "Choose a pickup time to continue."
                 : "No card needed. Pay at the door when you collect. You can cancel until the seller accepts.")
                .font(.caption)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: Actions

    /// Why the slot list is empty: the offer ends before the business's next pickup
    /// time, or the business has no pickup times right now.
    private var noSlotsMessage: String {
        store.slots(for: offer.business).isEmpty
            ? "No pickup times are available right now. Please try again later."
            : "No pickup times are left before this offer ends."
    }

    /// A voucher handed in by F04 ("Use in a pickup order") is replaced by the wallet's own
    /// copy, so the screen shows exactly what `placeOrder` will charge. If it's no longer in
    /// the wallet, it's removed and the customer is told why (#76 review).
    private func useWalletCopyOfVoucher() {
        guard let chosen = selectedVoucher else { return }
        if let walletCopy = store.vouchers.first(where: { $0.id == chosen.id }) {
            selectedVoucher = walletCopy
        } else {
            selectedVoucher = nil
            errorMessage = PlaceOrderError.voucherUnavailable.recoverySuggestion
        }
    }

    private func loadSlots() {
        slots = store.slots(for: offer)
        if let selected = selectedSlot, slots.first(where: { $0 == selected })?.isFull != false {
            selectedSlot = nil
        }
        if selectedSlot == nil { selectedSlot = slots.first { !$0.isFull } }
    }

    private func placeOrder() {
        guard let slot = selectedSlot, !isPlacing else { return }
        isPlacing = true
        Task {
            defer { isPlacing = false }
            await place(slot: slot)
        }
    }

    private func place(slot: PickupSlot) async {
        do {
            let order = try await store.placeOrder(offer: offer, quantity: quantity,
                                                   slot: slot, voucher: selectedVoucher,
                                                   customerName: firstName)
            router.reset(to: [.orderPlaced(order.id)])
        } catch PlaceOrderError.slotFull {
            unavailableSlot = slot
        } catch PlaceOrderError.slotExpired {
            loadSlots()
            errorMessage = PlaceOrderError.slotExpired.recoverySuggestion
        } catch PlaceOrderError.voucherUnavailable {
            selectedVoucher = nil
            errorMessage = PlaceOrderError.voucherUnavailable.recoverySuggestion
        } catch let error as PlaceOrderError {
            // Includes a voucher that doesn't apply: it stays chosen so the customer can
            // change the quantity or remove it.
            errorMessage = error.recoverySuggestion
        } catch {
            errorMessage = (error as? LocalizedError)?.recoverySuggestion ?? error.localizedDescription
        }
    }
}

// MARK: - Components

private struct SlotChip: View {
    let slot: PickupSlot
    /// Passed on its own: PickupSlot compares by time only, so without this SwiftUI wouldn't
    /// redraw a chip whose time just filled up (BE-4 test: "Full" appeared only after a tap).
    let isFull: Bool
    let isSelected: Bool
    /// "Tomorrow" when the slot falls after midnight; nil for the same day as the section.
    var dayTag: String?
    let action: () -> Void

    private var title: String {
        var parts = [slot.label]
        if let dayTag { parts.append(dayTag) }
        if isFull { parts.append("Full") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? WafferTheme.white : isFull ? WafferTheme.muted.opacity(0.7) : WafferTheme.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(isSelected ? WafferTheme.red : isFull ? WafferTheme.beige.opacity(0.5) : WafferTheme.beige,
                            in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title.replacingOccurrences(of: " · ", with: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct QuantityStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 14) {
            stepButton("minus", enabled: value > range.lowerBound) { value -= 1 }
            Text("\(value)").font(.headline).monospacedDigit().frame(minWidth: 16)
            stepButton("plus", enabled: value < range.upperBound) { value += 1 }
        }
        .padding(5)
        .background(WafferTheme.beige, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quantity")
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if value < range.upperBound { value += 1 }
            case .decrement: if value > range.lowerBound { value -= 1 }
            @unknown default: break
            }
        }
    }

    private func stepButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.caption.weight(.bold))
                .frame(width: 28, height: 28)
                .background(WafferTheme.card, in: .circle)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}

private struct VoucherPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let vouchers: [Voucher]
    @Binding var selected: Voucher?
    /// Why a voucher doesn't apply to this order; such vouchers are shown but can't be picked.
    let issue: (Voucher) -> VoucherIssue?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        selected = nil
                        dismiss()
                    } label: {
                        row(title: "Don't use a voucher", isSelected: selected == nil)
                    }
                    .listRowBackground(WafferTheme.card)
                }
                Section("Your wallet") {
                    // Keep the chosen voucher in the list even though it's already "in use".
                    ForEach(allVouchers) { voucher in
                        let problem = issue(voucher)
                        Button {
                            selected = voucher
                            dismiss()
                        } label: {
                            row(title: voucher.title, detail: problem?.message ?? details(voucher),
                                isSelected: selected?.id == voucher.id, isWarning: problem != nil)
                        }
                        .disabled(problem != nil && selected?.id != voucher.id)
                        .listRowBackground(WafferTheme.card)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(WafferTheme.cream)
            .navigationTitle("Choose a voucher")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .tint(WafferTheme.red)
    }

    private var allVouchers: [Voucher] {
        // Vouchers are matched by id: two copies of one voucher are the same voucher.
        guard let selected, !vouchers.contains(where: { $0.id == selected.id }) else { return vouchers }
        return [selected] + vouchers
    }

    /// "Lugaimat · until 12 Dec", or nil for a voucher with no limits.
    private func details(_ voucher: Voucher) -> String? {
        let parts = [voucher.businessName,
                     voucher.expiresAt.map { "until \($0.formatted(.dateTime.day().month(.abbreviated)))" }]
            .compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func row(title: String, detail: String? = nil, isSelected: Bool,
                     isWarning: Bool = false) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(isWarning && !isSelected ? WafferTheme.muted : WafferTheme.ink)
                if let detail {
                    Text(detail).font(.caption)
                        .foregroundStyle(isWarning ? WafferTheme.red : WafferTheme.muted)
                }
            }
            Spacer()
            if isSelected { Image(systemName: "checkmark").foregroundStyle(WafferTheme.red) }
        }
    }
}

/// Opens Apple Maps with walking/driving directions to a business.
enum Directions {
    static func open(to business: Business) {
        let coordinate = CLLocationCoordinate2D(latitude: business.latitude, longitude: business.longitude)
        let item = MKMapItem(location: CLLocation(latitude: coordinate.latitude,
                                                  longitude: coordinate.longitude),
                             address: nil)
        item.name = business.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }
}

#Preview {
    NavigationStack {
        ReviewOrderView(offer: SampleData.machboos)
    }
    .environment(OrderStore())
    .environment(AppRouter())
}

#Preview("With a voucher from F04") {
    let voucher = Voucher(title: "10% off at \(SampleData.machboos.business.name)", amount: 0.600,
                          businessID: SampleData.machboos.business.id,
                          businessName: SampleData.machboos.business.name,
                          expiresAt: .now.addingTimeInterval(7 * 86_400), minimumOrder: 2.000)
    let store = OrderStore()
    store.addVoucher(voucher)
    return NavigationStack {
        ReviewOrderView(offer: SampleData.machboos, preselectedVoucher: voucher)
    }
    .environment(store)
    .environment(AppRouter())
}

#Preview("Accessibility text (AX3)") {
    NavigationStack {
        ReviewOrderView(offer: SampleData.machboos)
    }
    .environment(OrderStore())
    .environment(AppRouter())
    .dynamicTypeSize(.accessibility3)
}

#Preview("Seller's exact price, 7.000 → 5.000") {
    // A seller offer whose percent is rounded (29%): Pay at pickup must be BD 5.000, not 4.970.
    let offer = Offer(title: "Mathrooba pot for BD 5", itemName: "Mathrooba pot",
                      business: SampleData.ummAli, originalPrice: 7.000, discountPercent: 29,
                      endsAt: .now.addingTimeInterval(3 * 86_400), exactOfferPrice: 5.000)
    return NavigationStack {
        ReviewOrderView(offer: offer)
    }
    .environment(OrderStore())
    .environment(AppRouter())
}

#Preview("Offer with its own badge (FREE)") {
    // "Free karak with any breakfast tray": the summary names the offer, not "10% off".
    NavigationStack {
        ReviewOrderView(offer: SampleData.karakBreakfast)
    }
    .environment(OrderStore())
    .environment(AppRouter())
}
