//
//  ListingReviewViews.swift
//  Waffer
//
//  F07 – Screens 7.2 Pending Listings and 7.3 Listing Review
//  Figma: PendingListings_Hasan_202305766, ListingReview_Hasan_202305766
//  Developer: Hasan Abbas (202305766) · Tester: Abbas Naser (202300580)
//

import SwiftUI
import AVKit

/// Combines the signed-in seller's submitted offers (F05) with other sellers' listings.
enum ListingQueue {
    /// Oldest first, so no seller waits longer than others.
    static func all(merchantOffers: MerchantOfferStore, moderation: ModerationStore) -> [PendingListing] {
        // Live, the seller's offers are in Firestore like everyone else's (BE-6).
        let own = Backend.isLive ? [] : merchantOffers.offers(with: .pending).map {
            PendingListing(offer: $0, business: merchantOffers.business, isFromMerchantStore: true)
        }
        // An offer that is on this phone and in Firestore is listed once.
        let ownIDs = Set(own.map(\.id))
        return (own + moderation.otherSellerListings.filter { !ownIDs.contains($0.id) })
            .sorted { ($0.offer.submittedAt ?? .distantPast) < ($1.offer.submittedAt ?? .distantPast) }
    }
}

// MARK: - 7.2 Pending Listings

struct PendingListingsView: View {
    @Environment(MerchantOfferStore.self) private var merchantOffers
    @Environment(ModerationStore.self) private var moderation

    enum TypeFilter: String, CaseIterable { case all = "All", video = "With video", photo = "Photo only" }
    @State private var filter: TypeFilter = .all

    private var listings: [PendingListing] {
        ListingQueue.all(merchantOffers: merchantOffers, moderation: moderation).filter { listing in
            switch filter {
            case .all: true
            case .video: listing.offer.media?.kind == .video
            case .photo: listing.offer.media?.kind == .photo
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 2 Type filter (scrolls sideways when the text is large)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(TypeFilter.allCases, id: \.self) { option in
                            let total = ListingQueue.all(merchantOffers: merchantOffers, moderation: moderation).count
                            Button(option == .all ? "All (\(total))" : option.rawValue) { filter = option }
                                .font(.subheadline.weight(filter == option ? .semibold : .regular))
                                .foregroundStyle(filter == option ? Color.white : WafferTheme.ink)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(filter == option ? WafferTheme.red : WafferTheme.beige, in: .capsule)
                                .accessibilityAddTraits(filter == option ? .isSelected : [])
                        }
                    }
                }
                // 3 Queue rule
                Text("Oldest first, so no seller waits longer than others.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)

                // 4 Queue rows
                if listings.isEmpty {
                    ContentUnavailableView("Nothing to review", systemImage: "checkmark.seal",
                                           description: Text("New listings from sellers will appear here."))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(listings.enumerated()), id: \.element.id) { index, listing in
                            NavigationLink(value: AdminRoute.listingReview(listing.id)) {
                                row(listing)
                            }
                            .buttonStyle(.plain)
                            if index < listings.count - 1 { Divider() }
                        }
                    }
                    .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                }
            }
            .padding(16)
        }
        .wafferScreen("Pending listings")
        .animation(.snappy, value: filter)
    }

    private func row(_ listing: PendingListing) -> some View {
        AdaptiveRow(spacing: 12) {
            OfferMediaThumbnail(offer: listing.offer, size: 46)
                .overlay { if let photo = listing.photoURL { RemotePhoto(url: photo, width: 200) } }
                .clipShape(.rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(listing.offer.title).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                Text("\(listing.business.name) · \((listing.offer.submittedAt ?? .now).formatted(.relative(presentation: .named)))")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            Spacer(minLength: 8)
            if listing.offer.media?.kind == .video {
                Pill(text: "Video", foreground: WafferTheme.gold, background: WafferTheme.goldSoft)
            } else {
                Pill(text: "Photo", foreground: WafferTheme.muted, background: WafferTheme.beige)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 7.3 Listing Review

struct ListingReviewView: View {
    @Environment(MerchantOfferStore.self) private var merchantOffers
    @Environment(ModerationStore.self) private var moderation
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(ReelStore.self) private var reels
    @Environment(\.dismiss) private var dismiss

    let listingID: UUID

    /// The admin's choice. It is applied once this screen has closed, so the queue
    /// doesn't change under the screen while it is being popped (see #13).
    private enum Decision { case approve, reject(String) }

    @State private var rejectionReason = ""
    @State private var showReasonError = false
    @State private var decision: Decision?
    @State private var videoPlayer: AVPlayer?
    @FocusState private var reasonFocused: Bool

    private var listing: PendingListing? {
        ListingQueue.all(merchantOffers: merchantOffers, moderation: moderation).first { $0.id == listingID }
    }

    var body: some View {
        Group {
            if let listing {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        mediaPreview(listing.offer, photoURL: listing.photoURL)   // 2
                        if listing.replacesOfferID != nil {
                            Label("A change to an offer that is already live. Customers see the old version until you approve it.",
                                  systemImage: "arrow.triangle.2.circlepath")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(WafferTheme.goldDark)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(WafferTheme.goldSoft, in: .rect(cornerRadius: 12))
                        }
                        offerDetails(listing.offer)                 // 3
                        sellerInfo(listing.business)                // 4

                        // 5 Rejection reason
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Rejection reason (required to reject)").font(.subheadline.weight(.semibold))
                            TextField("e.g. Price in the video doesn't match", text: $rejectionReason, axis: .vertical)
                                .lineLimit(2...4)
                                .focused($reasonFocused)
                                .padding(12)
                                .background(showReasonError ? WafferTheme.redSoft : WafferTheme.beige,
                                            in: .rect(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .stroke(showReasonError ? WafferTheme.red : WafferTheme.border))
                                .onChange(of: rejectionReason) { showReasonError = false }
                            if showReasonError {
                                ErrorText("Write a reason – the seller sees it so they can fix the offer.")
                            }
                        }
                    }
                    .padding(16)
                }
                .scrollDismissesKeyboard(.interactively)
                // 6–7 Reject / Approve stay above the keyboard while the reason is typed
                .safeAreaInset(edge: .bottom) { decisionButtons }
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { reasonFocused = false }
                    }
                }
                .onDisappear { apply(decision, to: listing) }
            } else {
                ContentUnavailableView("Already reviewed", systemImage: "checkmark.seal",
                                       description: Text("This listing is no longer waiting for review."))
            }
        }
        .wafferScreen("Review listing")
    }

    // MARK: Sections

    @ViewBuilder
    private func mediaPreview(_ offer: MerchantOffer, photoURL: URL?) -> some View {
        ZStack(alignment: .topLeading) {
            if let videoPlayer {
                VideoPlayer(player: videoPlayer)
            } else if let data = offer.media?.previewImageData, let image = UIImage(data: data) {
                Color.clear.overlay { Image(uiImage: image).resizable().scaledToFill() }
            } else {
                ArtworkView(symbol: offer.category.symbol, cornerRadius: 0, symbolScale: 0.3)
                    .overlay { if let photoURL { RemotePhoto(url: photoURL, width: 1080) } }
            }
            Text(mediaLabel(offer))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.black.opacity(0.6), in: .capsule)
                .padding(12)
        }
        .frame(height: 210)
        .clipShape(.rect(cornerRadius: WafferTheme.cornerRadius))
        .onAppear {
            // One player for the screen (it used to be re-created on every keystroke).
            if videoPlayer == nil, let url = offer.media?.videoURL, url.isPlayableMedia {
                videoPlayer = AVPlayer(url: url)
            }
        }
        .onDisappear { videoPlayer?.pause() }
    }

    /// "Photo", "Video · 0:42", or "Video unavailable · 0:42" when the seller's file is gone.
    private func mediaLabel(_ offer: MerchantOffer) -> String {
        guard offer.media?.kind == .video else { return "Photo" }
        let duration = offer.media?.durationText.map { " · \($0)" } ?? ""
        if let url = offer.media?.videoURL, !url.isPlayableMedia { return "Video unavailable\(duration)" }
        return "Video\(duration)"
    }

    private var decisionButtons: some View {
        HStack(spacing: 12) {
            Button("Reject") { reject() }                                  // 6
                .font(.body.weight(.semibold))
                .foregroundStyle(WafferTheme.ink)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(WafferTheme.card, in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
            Button("Approve") { approve() }                                // 7
                .buttonStyle(.wafferPrimary)
        }
        .disabled(decision != nil)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(WafferTheme.cream)
    }

    private func offerDetails(_ offer: MerchantOffer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(offer.title).font(.headline)
            DetailRow(label: "Price", value: "\((offer.originalPrice ?? 0).bd) → \((offer.offerPrice ?? 0).bd)")
            DetailRow(label: "Discount", value: offer.discountPercent.map { "\($0)%" } ?? "–")
            DetailRow(label: "Valid", value: offer.dateRangeText)
            DetailRow(label: "Pickup", value: offer.pickupAvailable ? "Yes" : "No")
            DetailRow(label: "Category", value: offer.category.rawValue)
            VStack(alignment: .leading, spacing: 4) {
                Text("Terms").font(.subheadline).foregroundStyle(WafferTheme.muted)
                Text(offer.terms.isEmpty ? "None" : offer.terms).font(.subheadline.weight(.semibold))
            }
        }
        .wafferCard()
    }

    private func sellerInfo(_ business: Business) -> some View {
        let liveCount = discovery.liveOffers().filter { $0.business.id == business.id }.count
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(business.name) · \(liveCount) live offer\(liveCount == 1 ? "" : "s")").font(.subheadline.weight(.bold))
            if business.isRegistered {
                Label("Registered home business", systemImage: "checkmark.seal.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.gold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(WafferTheme.goldSoft, in: .rect(cornerRadius: 8))
            } else {
                Label("No home-business licence on file", systemImage: "exclamationmark.triangle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
            }
        }
        .wafferCard()
    }

    // MARK: Decisions

    /// Sets the offer to Live; it appears on Home and, with its media, in Reels.
    private func approve() {
        close(with: .approve)
    }

    /// Sets the offer to Rejected with the reason the seller sees (F05, screen 5.1).
    private func reject() {
        guard ModerationStore.rejectionText(rejectionReason) != nil else {
            withAnimation { showReasonError = true }
            reasonFocused = true
            return
        }
        close(with: .reject(rejectionReason))
    }

    /// Hides the keyboard and goes back to Pending Listings; the decision is applied in `onDisappear`.
    private func close(with choice: Decision) {
        decision = choice
        reasonFocused = false
        videoPlayer?.pause()
        dismiss()
    }

    private func apply(_ decision: Decision?, to listing: PendingListing) {
        switch decision {
        case .approve:
            moderation.approve(listing, merchantOffers: merchantOffers, discovery: discovery, reels: reels)
        case .reject(let reason):
            moderation.reject(listing, reason: reason, merchantOffers: merchantOffers)
        case nil:
            break
        }
    }
}
