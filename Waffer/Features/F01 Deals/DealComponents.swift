//
//  DealComponents.swift
//  Waffer
//
//  F01 – reusable pieces for Home, Search, the business page and the map:
//  category pills, deal cards, artwork, star rating and a wrapping chip layout.
//  Developer: Ali Khalifa (202303526)
//

import SwiftUI

/// Warm gradient artwork standing in for a business or dish photo.
/// With `photoID` (a business, offer or menu item id) the Cloudinary photo from
/// Firestore is shown on top once it loads (BE-2); the artwork stays as the
/// placeholder while loading, when it fails and in demo mode.
struct ArtworkView: View {
    let symbol: String
    var photoID: UUID? = nil
    var cornerRadius: CGFloat = 16
    var symbolScale: CGFloat = 0.32

    @Environment(DiscoveryStore.self) private var discovery: DiscoveryStore?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                LinearGradient(colors: [Color(hex: 0xB3122A), Color(hex: 0x6E0B1C)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: symbol)
                    .font(.system(size: side * symbolScale, weight: .regular))
                    .foregroundStyle(.white.opacity(0.9))
                Image(systemName: symbol)
                    .font(.system(size: side * 0.9))
                    .foregroundStyle(.white.opacity(0.06))
                    .offset(x: proxy.size.width * 0.3, y: proxy.size.height * 0.2)
                if let photo = photoURL(width: proxy.size.width) {
                    AsyncImage(url: photo) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            Color.clear
                        }
                    }
                    // Clipping hides a tall photo's overflow but doesn't stop it taking taps meant
                    // for the card above or below. The artwork behind it keeps the photo tappable.
                    .allowsHitTesting(false)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipped()
                } else if let name = bundledPhotoName {
                    Image(name)
                        .resizable()
                        .scaledToFill()
                        .allowsHitTesting(false)   // same as the photo above (Ali's review of #152)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipShape(.rect(cornerRadius: cornerRadius))
        }
        .accessibilityHidden(true)
    }

    /// A copy sized for this frame, in steps of 200 px so the same copy is reused.
    /// The seller's own photo comes first; sample businesses fall back to SampleMedia.
    private func photoURL(width: CGFloat) -> URL? {
        guard let photoID, width > 0 else { return nil }
        let url: URL
        if let own = discovery?.photoURL(for: photoID) {
            url = own
        } else if case .remote(let sample) = SampleMedia.photo(for: photoID) {
            url = sample
        } else {
            return nil
        }
        let pixels = (Int(width * displayScale) / 200 + 1) * 200
        return CloudinaryUploader.resized(url, width: pixels)
    }

    /// A sample photo bundled in the app (Assets › Posts), used when there is no seller photo.
    private var bundledPhotoName: String? {
        guard let photoID, discovery?.photoURL(for: photoID) == nil,
              case .bundled(let name) = SampleMedia.photo(for: photoID) else { return nil }
        return name
    }
}

/// "All, Home food, Sweets, …" – single selection (Home feed, map).
struct CategoryPills: View {
    @Binding var selection: BusinessCategory?
    var style: Style = .beige

    enum Style { case beige, white }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                pill("All", isSelected: selection == nil) { selection = nil }
                ForEach(BusinessCategory.allCases) { category in
                    pill(LocalizedStringKey(category.rawValue), isSelected: selection == category) { selection = category }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollClipDisabled()
    }

    private func pill(_ title: LocalizedStringKey, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? WafferTheme.white : WafferTheme.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(isSelected ? WafferTheme.red : (style == .white ? WafferTheme.card : WafferTheme.beige),
                            in: .capsule)
                .shadow(color: style == .white ? .black.opacity(0.08) : .clear, radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Offer card in the deals feed (screen 1.2, elements 3–4).
struct DealCard: View {
    let offer: Offer
    let distance: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ArtworkView(symbol: offer.symbol, photoID: offer.id, cornerRadius: 0, symbolScale: 0.28)
                .frame(height: 150)
                .overlay(alignment: .topLeading) {
                    Text(offer.badgeText)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WafferTheme.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(WafferTheme.red, in: .capsule)
                        .overlay(Capsule().stroke(.white.opacity(0.7), lineWidth: 1))
                        .padding(12)
                        // The photo is a fixed 150 pt, so the badge stops growing at xxxLarge and
                        // doesn't cover the picture; the offer title below says the same thing.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(offer.business.name).font(.subheadline.weight(.semibold))
                    Spacer()
                    StarRating(rating: offer.business.rating, compact: true)
                }
                Text(offer.title)
                    .font(.headline)
                    .foregroundStyle(WafferTheme.ink)
                    .multilineTextAlignment(.leading)
                // Side by side normally; stacked at the largest text sizes so words don't break (#91).
                AdaptiveStack(spacing: 6) { isStacked in
                    // Stacked: area and distance get their own lines, so a long area name
                    // like "Muharraq" wraps whole instead of breaking mid-word (#111).
                    if isStacked {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(LocalizedStringKey(offer.business.area.name), systemImage: "mappin.and.ellipse")
                            if let distance { Label(distance, systemImage: "location") }
                        }
                    } else {
                        HStack(spacing: 6) {
                            Label(LocalizedStringKey(offer.business.area.name), systemImage: "mappin.and.ellipse")
                            if let distance {
                                Text(verbatim: "·")   // on its own, so it stays between the two in Arabic
                                Text(distance)
                            }
                        }
                    }
                    if !isStacked { Spacer() }
                    Label(offer.expiryText(), systemImage: "clock")
                        .foregroundStyle(offer.isEndingSoon() ? WafferTheme.red : WafferTheme.muted)
                }
                .font(.caption)
                .foregroundStyle(WafferTheme.muted)
            }
            .padding(14)
        }
        .background(WafferTheme.card)
        .clipShape(.rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the business page")
    }
}

struct StarRating: View {
    let rating: Double
    var compact = false

    var body: some View {
        HStack(spacing: 2) {
            if compact {
                Image(systemName: "star.fill").foregroundStyle(WafferTheme.star)
                Text(rating.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en")))).fontWeight(.semibold)
            } else {
                ForEach(0..<5, id: \.self) { index in
                    Image(systemName: Double(index) + 0.5 <= rating ? "star.fill"
                                    : (Double(index) < rating ? "star.leadinghalf.filled" : "star"))
                        .foregroundStyle(WafferTheme.star)
                }
            }
        }
        .font(.caption)
        // One VoiceOver stop for the whole rating, not one per star or a repeated label.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rating.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en")))) out of 5 stars")
    }
}

/// Section title with the small gold diamond used on Home ("◆ Homemade favourites").
struct SectionHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var trailing: Trailing

    var body: some View {
        // At the largest text sizes the trailing button moves under the title (#91).
        AdaptiveStack { isStacked in
            HStack {
                Image(systemName: "diamond.fill").font(.caption2).foregroundStyle(WafferTheme.gold)
                    .accessibilityHidden(true)
                Text(title).font(.title3.weight(.bold))
            }
            if !isStacked { Spacer() }
            trailing
        }
        .padding(.horizontal, 16)
    }
}

/// An HStack that becomes a leading-aligned VStack at the accessibility text sizes,
/// so rows wrap by line instead of breaking words letter by letter (#91).
/// The content gets `true` when stacked, to leave out spacers.
struct AdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat?
    @ViewBuilder var content: (Bool) -> Content

    var body: some View {
        let isStacked = typeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content(isStacked) }
    }
}

/// Removable filter chip ("Sweets ×") – screen 1.5, element 2.
struct FilterChip: View {
    let title: String
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: 6) {
                Text(title).font(.subheadline.weight(.semibold))
                Image(systemName: "xmark").font(.caption2.weight(.bold)).foregroundStyle(WafferTheme.muted)
            }
            .foregroundStyle(WafferTheme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(WafferTheme.card, in: .capsule)
            .overlay(Capsule().stroke(WafferTheme.border))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove filter \(title)")
    }
}

/// Chips laid out in rows that wrap onto the next line when full.
struct FlowStack<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: Content

    var body: some View {
        let layout = FlowLayout(spacing: spacing)
        layout { content }
    }
}

/// Lays chips out in rows, wrapping onto the next line when full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > maxWidth, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}
