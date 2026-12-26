//
//  MyOffersView.swift
//  Waffer
//
//  F05 – Screen 5.1 My Offers (merchant home)
//  Figma: MerchantOffers_Mohamed_202303626
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import SwiftUI

struct MyOffersView: View {
    @Environment(MerchantOfferStore.self) private var store
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var filter: MerchantOfferStatus?
    @State private var rejecting: MerchantOffer?
    @State private var deleting: MerchantOffer?
    @State private var discarding: MerchantOffer?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let offers = store.offers(with: filter, now: context.date)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SellerHeader(business: store.business)          // 1

                    // Title and New on their own lines at accessibility text sizes, so "New"
                    // isn't split into "Ne-w" (same fix as F10's Rewards list, bug #109).
                    (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                  : AnyLayout(HStackLayout())) {
                        Text("My offers").wafferHeadlineFont(30)
                        if !typeSize.isAccessibilitySize { Spacer() }
                        Button { router.push(.offerForm(nil)) } label: {   // 2
                            Label("New", systemImage: "plus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(WafferTheme.red, in: .capsule)
                        }
                        .accessibilityLabel("New offer")
                    }

                    statusChips(now: context.date)                    // 3

                    if offers.isEmpty, store.isLoading {
                        ProgressView("Loading your offers…")
                            .tint(WafferTheme.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                    } else if offers.isEmpty {
                        emptyState
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(offers.enumerated()), id: \.element.id) { index, offer in
                                row(offer, now: context.date)
                                if index < offers.count - 1 { Divider() }
                            }
                        }
                        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                    }
                }
                .padding(16)
            }
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .animation(.snappy, value: filter)
        .animation(.default, value: store.offers)
        .alert("Reject offer", isPresented: Binding(get: { rejecting != nil }, set: { if !$0 { rejecting = nil } }),
               presenting: rejecting) { offer in
            Button("Price in photo doesn't match") { store.reject(id: offer.id, reason: "Price in photo doesn't match.") }
            Button("Photo is unclear") { store.reject(id: offer.id, reason: "The photo is too dark to see the food.") }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Demo of the admin review (F07). Choose a reason to send back to the seller.")
        }
        .confirmationDialog("Delete this draft?", isPresented: Binding(get: { deleting != nil },
                                                                     set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { offer in
            Button("Delete draft", role: .destructive) { store.delete(id: offer.id) }
        } message: { offer in
            Text("“\(offer.title.isEmpty ? "Untitled offer" : offer.title)” will be removed. This can't be undone.")
        }
        .confirmationDialog("Discard your changes?", isPresented: Binding(get: { discarding != nil },
                                                                        set: { if !$0 { discarding = nil } }),
                            titleVisibility: .visible, presenting: discarding) { offer in
            Button("Discard changes", role: .destructive) { store.discardEdits(id: offer.id) }
        } message: { offer in
            Text("The changes to “\(offer.title)” that you didn't send will be lost. The offer itself stays as it is.")
        }
    }

    // MARK: 3 Status filter chips

    private func statusChips(now: Date) -> some View {
        FlowStack {
            chip("All", count: nil, isSelected: filter == nil) { filter = nil }
            ForEach(MerchantOfferStatus.allCases) { status in
                chip(status.chipTitle, count: nil, isSelected: filter == status) {
                    filter = status
                }
            }
        }
    }

    private func chip(_ title: String, count: Int?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                if let count, count > 0, !isSelected {
                    Text("\(count)").foregroundStyle(WafferTheme.muted)
                }
            }
            .font(.subheadline.weight(isSelected ? .semibold : .regular))
            .foregroundStyle(isSelected ? .white : WafferTheme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isSelected ? WafferTheme.red : WafferTheme.beige, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: 4–6 Offer rows

    private func row(_ offer: MerchantOffer, now: Date) -> some View {
        let status = offer.status(at: now)
        return Button {
            if status != .expired { router.push(.offerForm(offer.id)) }
        } label: {
            // Stacked at accessibility text sizes: next to the title the badge had no room
            // and split mid-word, "Pendin-g review" (bug #122).
            (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                          : AnyLayout(HStackLayout(spacing: 12))) {
                OfferMediaThumbnail(offer: offer, size: 50)
                VStack(alignment: .leading, spacing: 3) {
                    Text(offer.title.isEmpty ? "Untitled offer" : offer.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(status == .expired ? WafferTheme.muted : WafferTheme.ink)
                        .multilineTextAlignment(.leading)
                    Text(subtitle(offer, status: status, now: now))
                        .font(.caption)
                        .foregroundStyle(status == .rejected ? WafferTheme.red : WafferTheme.muted)
                        .multilineTextAlignment(.leading)
                    if store.hasUnsentEdits(id: offer.id) {
                        Text("Changes saved, not sent for review")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(WafferTheme.goldDark)
                            .multilineTextAlignment(.leading)
                    }
                }
                if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                MerchantStatusBadge(status: status, isScheduled: offer.isScheduled(at: now))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if status == .draft {
                Button("Delete draft", systemImage: "trash", role: .destructive) { deleting = offer }
            }
            if store.hasUnsentEdits(id: offer.id) {
                Button("Discard unsent changes", systemImage: "arrow.uturn.backward", role: .destructive) {
                    discarding = offer
                }
            }
            #if DEBUG
            if status == .pending, !store.isLive {
                // In demo mode the tester can play the admin. Live, only the admin console decides.
                Section("Simulate admin (until F07 is merged)") {
                    Button("Approve", systemImage: "checkmark") { store.approve(id: offer.id, publishTo: discovery) }
                    Button("Reject…", systemImage: "xmark") { rejecting = offer }
                }
            }
            #endif
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(status == .expired ? "" : "Opens the offer")
    }

    private func subtitle(_ offer: MerchantOffer, status: MerchantOfferStatus, now: Date) -> String {
        switch status {
        case .live:
            if offer.isScheduled(at: now) {
                return "Customers see it from \(offer.startDate.formatted(.dateTime.day().month(.abbreviated)))"
            }
            let ends = "Ends \(offer.endDate.formatted(.dateTime.day().month(.abbreviated)))"
            // Views and orders are only sample numbers; nothing counts them in Firestore yet.
            return store.isLive ? ends : "\(ends) · \(offer.views) views · \(offer.orders) orders"
        case .pending:
            guard let submitted = offer.submittedAt else { return "Waiting for review" }
            return Calendar.current.isDateInToday(submitted)
                ? "Submitted today"
                : "Submitted \(submitted.formatted(.relative(presentation: .named)))"
        case .draft:
            return "Not submitted yet"
        case .expired:
            let ended = "Ended \(offer.endDate.formatted(.dateTime.day().month(.abbreviated)))"
            return store.isLive ? ended : "\(ended) · \(offer.orders) orders"
        case .rejected:
            return "Reason: \(offer.rejectionReason ?? "See the admin's note.") Edit and resubmit."
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tag").font(.title).foregroundStyle(WafferTheme.red)
            Text(filter == nil ? "No offers yet" : "No \(filter!.chipTitle.lowercased()) offers")
                .font(.headline)
            Text("Create an offer with a photo or short video. It goes live once an admin approves it.")
                .font(.subheadline)
                .foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
            Button("Create an offer") { router.push(.offerForm(nil)) }
                .buttonStyle(.wafferPrimary)
                .padding(.top, 6)
        }
        .padding(.vertical, 40)
        .frame(maxWidth: .infinity)
    }
}

/// Badge colours for the offer lifecycle.
struct MerchantStatusBadge: View {
    let status: MerchantOfferStatus
    /// Approved with a start date that hasn't come yet.
    var isScheduled = false

    var body: some View {
        switch status {
        case .live where isScheduled:
            Pill(text: "Scheduled", foreground: WafferTheme.green, background: WafferTheme.greenSoft)
        case .live: Pill(text: "Live", foreground: WafferTheme.green, background: WafferTheme.greenSoft)
        // goldDark: gold on goldSoft is only about 2.8:1 in light mode (bug #122).
        case .pending: Pill(text: "Pending review", foreground: WafferTheme.goldDark, background: WafferTheme.goldSoft)
        case .draft: Pill(text: "Draft", foreground: WafferTheme.muted, background: WafferTheme.beige)
        case .expired: Pill(text: "Expired", foreground: WafferTheme.muted, background: WafferTheme.beige)
        case .rejected: Pill(text: "Rejected", foreground: WafferTheme.red, background: WafferTheme.redSoft)
        }
    }
}

/// The offer's photo or video frame, or category artwork when there's no media yet.
struct OfferMediaThumbnail: View {
    let offer: MerchantOffer
    var size: CGFloat = 50

    var body: some View {
        Group {
            if let data = offer.media?.previewImageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ArtworkView(symbol: offer.category.symbol, cornerRadius: 0, symbolScale: 0.4)
                    .overlay { if let url = offer.media?.photoURL { RemotePhoto(url: url, width: 200) } }
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: 10))
        .overlay(alignment: .bottomTrailing) {
            if offer.media?.kind == .video {
                Image(systemName: "play.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.white)
                    .padding(4)
                    .background(.black.opacity(0.5), in: .circle)
                    .padding(3)
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    NavigationStack { MyOffersView() }
        .environment(MerchantOfferStore())
        .environment(DiscoveryStore())
        .environment(MerchantRouter())
}
