//
//  BasketViews.swift
//  Waffer
//
//  F11 – Add to basket, Basket bar, Basket and Basket empty
//  Figma: Overlay/Add to basket · Machboos tray / Mathrooba pot / Mahashi,
//         BusinessBasket, Basket, BasketEmpty
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

// MARK: - Add to basket (overlay on the business page)

struct AddToBasketSheet: View {
    @Environment(BasketStore.self) private var basket
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    let item: MenuItem
    @State private var quantity = 1
    @State private var confirmingReplace = false

    /// This item's live offer (#89), not just the business's first-ending one.
    private var offer: Offer? { discovery.offer(for: item) }

    private var unitPrice: Double {
        guard BasketStore.offer(offer, isFor: item), let offer else { return item.price }
        return item.price * Double(100 - offer.discountPercent) / 100
    }

    private var hasOffer: Bool { unitPrice < item.price }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ArtworkView(symbol: item.symbol, photoID: item.id, cornerRadius: 16)
                    .frame(height: typeSize.isAccessibilitySize ? 120 : 200)
                // The price goes under the name at the largest text sizes, and never breaks inside
                // "BD 3.600" (Ali's note on #144).
                AdaptiveStack(alignment: .firstTextBaseline, spacing: 8) { isStacked in
                    Text(item.name).font(.title3.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if !isStacked { Spacer(minLength: 0) }
                    Text(unitPrice.bd).font(.subheadline.weight(.bold)).foregroundStyle(WafferTheme.red)
                        .lineLimit(1).fixedSize()
                }
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                // Stepper and button side by side, or stacked at large text sizes.
                let controls = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                    : AnyLayout(HStackLayout(spacing: 10))
                controls {
                    ItemQuantityStepper(itemName: item.name, value: $quantity,
                                        range: 1...BasketStore.limit(offer: BasketStore.offer(offer, isFor: item) ? offer : nil))
                        .padding(.horizontal, 8)
                        .frame(minHeight: 50)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 14))
                    Button("Add to basket · \((unitPrice * Double(quantity)).bd)", action: add)
                        .buttonStyle(.wafferPrimary)
                }
            }
            .padding(20)
        }
        // Scrolls and opens full height at large text sizes, so the button is never off screen.
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(480), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        .alert("Start a new basket?", isPresented: $confirmingReplace) {
            Button("Start new basket", role: .destructive) { commit() }
            // Nothing more to do here, so the sheet closes too (Ali's note on #144).
            Button("Keep current basket", role: .cancel) { dismiss() }
        } message: {
            Text("Your basket has items from \(basket.business?.name ?? AppText.string("another home business")). A basket can only hold items from one home business.")
        }
    }

    private var description: String {
        var text = AppText.string("Made at home by \(item.business.name).") + " " + item.details
        if hasOffer, let offer { text += " " + AppText.string("Today's \(offer.discountPercent)% off is already applied.") }
        return text
    }

    private func add() {
        if basket.wouldReplaceBasket(with: item) {
            confirmingReplace = true
        } else {
            commit()
        }
    }

    private func commit() {
        basket.add(item, quantity: quantity, offer: offer)
        dismiss()
    }
}

// MARK: - Basket bar (business page)

/// "View basket · BD 14.300 · 4" at the bottom of the business page.
struct BasketBar: View {
    @Environment(BasketStore.self) private var basket
    @Environment(\.dynamicTypeSize) private var typeSize
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            // One line, or two at large text sizes so nothing is cut off.
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(HStackLayout(spacing: 12))
            layout {
                Label("View basket", systemImage: "basket").fontWeight(.semibold)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text(basket.total.bd).fontWeight(.bold)
                // A capsule grows with the number at large text sizes; a single digit at
                // normal size is still a 24 pt circle.
                Text("\(basket.itemCount)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(WafferTheme.red)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .frame(minWidth: 24, minHeight: 24)
                    .background(Color.white, in: .capsule)
                    .contentTransition(.numericText())
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, typeSize.isAccessibilitySize ? 10 : 0)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(WafferTheme.red, in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("View basket, \(BasketStore.itemCountText(basket.itemCount)), \(basket.total.bd)")
    }
}

// MARK: - Basket

struct BasketView: View {
    @Environment(BasketStore.self) private var basket
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingClear = false

    var body: some View {
        Group {
            if let business = basket.business {
                filled(business)
            } else {
                empty
            }
        }
        .wafferScreen("Basket", trailing: basket.isEmpty ? nil : AnyView(
            Button("Clear") { confirmingClear = true }
                .fontWeight(.semibold)
                .foregroundStyle(WafferTheme.red)))
        // An alert, like "Start a new basket?": the dialog opened at the bottom, far from Clear.
        .alert("Clear your basket?", isPresented: $confirmingClear) {
            Button("Clear basket", role: .destructive) { withAnimation { basket.clear() } }
            Button("Keep basket", role: .cancel) {}
        } message: {
            Text(basket.itemCount == 1 ? "This removes the item in it." : "This removes all \(basket.itemCount) items.")
        }
    }

    private func filled(_ business: Business) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Business ("View menu" goes under the name at the largest text sizes)
                AdaptiveStack(spacing: 12) { isStacked in
                    ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 22, symbolScale: 0.45)
                        .frame(width: 44, height: 44)
                        .clipShape(.circle)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(business.name).font(.subheadline.weight(.semibold))
                        Text("Home business · \(AppText.translated(business.area.name))").font(.caption).foregroundStyle(WafferTheme.muted)
                    }
                    if !isStacked { Spacer() }
                    Button("View menu") { router.push(.business(business)) }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.red)
                }
                .wafferCard(padding: 12)

                Text("Your order · \(BasketStore.itemCountText(basket.itemCount))").sectionLabel()

                VStack(spacing: 0) {
                    ForEach(basket.lines) { line in
                        BasketLineRow(line: line)
                        Divider()
                    }
                    Button { router.push(.business(business)) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(WafferTheme.red)
                                .frame(width: 28, height: 28)
                                .background(WafferTheme.redSoft, in: .circle)
                                .decorativeIcon()
                            Text("Add more items").font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.red)
                            Spacer()
                            // "forward" points left in Arabic.
                            Image(systemName: "chevron.forward").font(.caption.weight(.bold)).foregroundStyle(WafferTheme.ink)
                                .accessibilityHidden(true)
                        }
                        .padding(14)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

                BasketTotals(subtotal: basket.subtotal, itemCount: basket.itemCount,
                             offerLabel: basket.offerLabel, offerDiscount: basket.offerDiscount,
                             fee: nil, totalLabel: "Total", total: basket.total)

                Text("Choose pickup or delivery and how to pay on the next step.")
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .frame(maxWidth: .infinity)
            }
            .padding(16)
            .animation(.default, value: basket.lines)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Go to checkout · \(basket.total.bd)") { router.push(.checkout) }
                .buttonStyle(.wafferPrimary)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .background(.bar)
        }
    }

    private var empty: some View {
        // Scrolls only when it doesn't fit (largest text sizes).
        ViewThatFits(in: .vertical) {
            emptyContent
            ScrollView { emptyContent }
        }
    }

    private var emptyContent: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "basket")
                .font(.title2)
                .foregroundStyle(WafferTheme.red)
                .frame(width: 64, height: 64)
                .background(WafferTheme.redSoft, in: .circle)
                .decorativeIcon()
            Text("Your basket is empty").font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text("Add dishes, sweets or crafts from any home business and they'll wait for you here.")
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
            Button("Browse home businesses") { router.popToRoot() }
                .buttonStyle(.wafferPrimary)
                .padding(.top, 6)
            Spacer()
            Spacer()
        }
        .padding(24)
    }
}

private struct BasketLineRow: View {
    @Environment(BasketStore.self) private var basket
    @Environment(\.dynamicTypeSize) private var typeSize
    let line: BasketLine

    var body: some View {
        let item = line.item
        let unit = basket.unitPrice(line)
        // Picture, details and controls in a row, or stacked at large text sizes.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            ArtworkView(symbol: item.symbol, photoID: item.id, cornerRadius: 10)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.subheadline.weight(.semibold))
                Text(basket.liveOffer(for: line) != nil || line.quantity == 1 ? shortDetails(item) : AppText.string("\(item.price.bd) each"))
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                // The price never breaks inside "BD 2.000": side by side, or the old price
                // under the new one when there's no room (Mohamed's F11 test).
                let price = Text((unit * Double(line.quantity)).bd)
                    .font(.subheadline.weight(.bold)).foregroundStyle(WafferTheme.red)
                    .lineLimit(1).fixedSize()
                let oldPrice = Text((item.price * Double(line.quantity)).bd)
                    .font(.caption).strikethrough().foregroundStyle(WafferTheme.muted)
                    .lineLimit(1).fixedSize()
                    .accessibilityLabel("Was \((item.price * Double(line.quantity)).bd)")
                if unit < item.price {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { price; oldPrice }
                        VStack(alignment: .leading, spacing: 0) { price; oldPrice }
                    }
                } else {
                    price
                }
            }
            .accessibilityElement(children: .combine)   // name, details and price in one swipe
            if !typeSize.isAccessibilitySize { Spacer(minLength: 6) }
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 8) {
                ItemQuantityStepper(itemName: item.name,
                                    value: Binding(get: { line.quantity },
                                                   set: { basket.setQuantity($0, for: item) }),
                                    range: 1...BasketStore.limit(offer: line.offer))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(WafferTheme.beige, in: .capsule)
                Button {
                    withAnimation { basket.remove(item) }
                } label: {
                    Label("Remove", systemImage: "trash.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WafferTheme.red)
                        .tapArea(8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(item.name)")
            }
        }
        .padding(12)
    }

    private func shortDetails(_ item: MenuItem) -> String {
        item.details.split(separator: ".").first.map(String.init) ?? item.details
    }
}

/// Subtotal, today's offer, fee and total (Basket and Checkout).
struct BasketTotals: View {
    let subtotal: Double
    let itemCount: Int
    /// "Today's offer (10% off)", or "Today's offers (2)" when items have different offers.
    let offerLabel: String
    let offerDiscount: Double
    /// Pickup ("Free") or delivery fee; nil hides the row.
    let fee: (label: String, amount: Double)?
    let totalLabel: String
    let total: Double

    var body: some View {
        VStack(spacing: 8) {
            DetailRow(label: AppText.string("Subtotal (\(BasketStore.itemCountText(itemCount)))"), value: subtotal.bd)
            if offerDiscount > 0 {
                DetailRow(label: offerLabel, value: "− " + offerDiscount.bd,
                          valueColor: WafferTheme.green)
            }
            if let fee {
                DetailRow(label: fee.label, value: fee.amount == 0 ? "Free" : fee.amount.bd,
                          valueColor: fee.amount == 0 ? WafferTheme.green : WafferTheme.ink)
            }
            Divider()
            DetailRow(label: totalLabel, value: total.bd, bold: true)
        }
        .font(.subheadline)
        .wafferCard()
    }
}

// MARK: - Quantity stepper with the item's name

/// Like F03's QuantityStepper, but VoiceOver says which item it changes:
/// "Quantity, Mathrooba pot, 2. Adjustable."
struct ItemQuantityStepper: View {
    let itemName: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    /// The circles grow with the text up to 44 pt, and the − and + stop growing before they get
    /// bigger than their circle (Ali's note on #144).
    @ScaledMetric(relativeTo: .caption) private var scaledCircle: CGFloat = 28
    private var circle: CGFloat { min(scaledCircle, 44) }

    var body: some View {
        HStack(spacing: 14) {
            stepButton("minus", enabled: value > range.lowerBound) { value -= 1 }
            Text("\(value)").font(.headline).monospacedDigit().frame(minWidth: 16)
            stepButton("plus", enabled: value < range.upperBound) { value += 1 }
        }
        .padding(5)
        .background(WafferTheme.beige, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Quantity, \(itemName)")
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
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(width: circle, height: circle)
                .background(WafferTheme.card, in: .circle)
                .tapArea(8)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
