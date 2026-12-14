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
    @Environment(\.dynamicTypeSize) private var typeSize

    let offer: Offer

    @State private var quantity = 1
    @State private var slots: [PickupSlot] = []
    @State private var selectedSlot: PickupSlot?
    @State private var selectedVoucher: Voucher?
    @State private var showingVoucherPicker = false
    @State private var unavailableSlot: PickupSlot?   // drives screen 3.2
    @State private var errorMessage: String?

    private let maxQuantity = 10

    private var price: PriceSummary {
        PriceSummary(offer: offer, quantity: quantity, voucher: selectedVoucher)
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
        .onAppear(perform: loadSlots)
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
            VoucherPickerView(vouchers: store.vouchers, selected: $selectedVoucher)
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
        rowLayout {
            OfferThumbnail(symbol: offer.symbol, size: 64)
            VStack(alignment: .leading, spacing: 3) {
                Text(offer.itemName).font(.headline)
                Text("\(offer.business.name) · \(offer.discountPercent)% off")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
                priceLine
            }
            if !isLargeText { Spacer(minLength: 0) }
            QuantityStepper(value: $quantity, range: 1...maxQuantity)
                .fixedSize()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wafferCard()
    }

    /// The offer price and the crossed-out original price. Next to the stepper the line
    /// keeps its size so "BD 10.200" never breaks; when stacked, the two prices may wrap.
    @ViewBuilder
    private var priceLine: some View {
        let prices = HStack(spacing: 6) {
            Text(offer.offerPrice.bd).fontWeight(.bold).foregroundStyle(WafferTheme.red)
            if offer.discountPercent > 0 {
                Text(offer.originalPrice.bd).strikethrough()
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
        }
        .font(.subheadline)
        .lineLimit(1)

        if isLargeText {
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

    // MARK: 3–4 Pickup time slots

    private var pickupTimeSection: some View {
        VStack(spacing: 10) {
            Text("Pickup time · \(slotDayLabel)").sectionLabel()
            if slots.isEmpty {
                Text("No pickup times are left before this offer ends.")
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(slots) { slot in
                        SlotChip(slot: slot, isSelected: slot == selectedSlot,
                                 dayTag: dayTag(for: slot)) {
                            if slot.isFull {
                                unavailableSlot = slot
                            } else {
                                selectedSlot = slot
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
                        .foregroundStyle(store.vouchers.isEmpty && selectedVoucher == nil
                                         ? WafferTheme.muted : WafferTheme.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").foregroundStyle(WafferTheme.muted)
                }
                .wafferCard()
            }
            .buttonStyle(.plain)
            .disabled(store.vouchers.isEmpty && selectedVoucher == nil)
        }
    }

    private var voucherTitle: String {
        if let selectedVoucher { return "\(selectedVoucher.title) · from your wallet" }
        return store.vouchers.isEmpty ? "No vouchers in your wallet" : "Add a voucher from your wallet"
    }

    // MARK: 7 Price summary

    private var priceSummary: some View {
        VStack(spacing: 10) {
            DetailRow(label: "Subtotal", value: price.subtotal.bd)
            if price.offerDiscount > 0 {
                DetailRow(label: "Today's offer (\(offer.discountPercent)% off)",
                          value: "− " + price.offerDiscount.bd, valueColor: WafferTheme.green)
            }
            DetailRow(label: "Voucher",
                      value: selectedVoucher == nil ? "None" : "− " + price.voucherDiscount.bd,
                      valueColor: selectedVoucher == nil ? WafferTheme.muted : WafferTheme.green)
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
                .disabled(selectedSlot == nil)
            Text(selectedSlot == nil
                 ? "Choose a pickup time to continue."
                 : "No card needed. Pay at the door when you collect. You can cancel until the seller accepts.")
                .font(.caption)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: Actions

    private func loadSlots() {
        slots = store.slots(for: offer)
        if let selected = selectedSlot, slots.first(where: { $0 == selected })?.isFull != false {
            selectedSlot = nil
        }
        if selectedSlot == nil { selectedSlot = slots.first { !$0.isFull } }
    }

    private func placeOrder() {
        guard let slot = selectedSlot else { return }
        do {
            let order = try store.placeOrder(offer: offer, quantity: quantity,
                                             slot: slot, voucher: selectedVoucher)
            router.reset(to: [.orderPlaced(order.id)])
        } catch PlaceOrderError.slotFull {
            unavailableSlot = slot
        } catch PlaceOrderError.slotExpired {
            loadSlots()
            errorMessage = PlaceOrderError.slotExpired.recoverySuggestion
        } catch PlaceOrderError.voucherUnavailable {
            selectedVoucher = nil
            errorMessage = PlaceOrderError.voucherUnavailable.recoverySuggestion
        } catch {
            errorMessage = (error as? LocalizedError)?.recoverySuggestion ?? error.localizedDescription
        }
    }
}

// MARK: - Components

private struct SlotChip: View {
    let slot: PickupSlot
    let isSelected: Bool
    /// "Tomorrow" when the slot falls after midnight; nil for the same day as the section.
    var dayTag: String?
    let action: () -> Void

    private var title: String {
        var parts = [slot.label]
        if let dayTag { parts.append(dayTag) }
        if slot.isFull { parts.append("Full") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? WafferTheme.white : slot.isFull ? WafferTheme.muted.opacity(0.7) : WafferTheme.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(isSelected ? WafferTheme.red : slot.isFull ? WafferTheme.beige.opacity(0.5) : WafferTheme.beige,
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
                        Button {
                            selected = voucher
                            dismiss()
                        } label: {
                            row(title: voucher.title, isSelected: selected == voucher)
                        }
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
        guard let selected, !vouchers.contains(selected) else { return vouchers }
        return [selected] + vouchers
    }

    private func row(title: String, isSelected: Bool) -> some View {
        HStack {
            Text(title).foregroundStyle(WafferTheme.ink)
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

#Preview("Accessibility text (AX3)") {
    NavigationStack {
        ReviewOrderView(offer: SampleData.machboos)
    }
    .environment(OrderStore())
    .environment(AppRouter())
    .dynamicTypeSize(.accessibility3)
}
