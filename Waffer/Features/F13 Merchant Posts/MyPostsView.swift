//
//  MyPostsView.swift
//  Waffer
//
//  F13 – Screens 13.1 My Posts (reels), 13.2 My Posts (photos) and 13.6 Post deleted
//  Figma: MerchantPosts, MerchantPhotos, MerchantPostsDeleted (Merchant · Posts F13)
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import SwiftUI

struct MyPostsView: View {
    @Environment(MerchantPostStore.self) private var store
    @Environment(MerchantOfferStore.self) private var offers
    @Environment(ReelStore.self) private var reels
    @Environment(ModerationStore.self) private var moderation
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverOn

    @State private var kind: MerchantPostKind = .reel

    var body: some View {
        let posts = store.posts(of: kind)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SellerHeader(business: offers.business)          // 1
                titleRow                                         // 2
                Text(store.isLive ? "All posts" : "Last 30 days").tracking(0.6).sectionLabel()
                statCards                                        // 3
                MerchantSegmented(options: MerchantPostKind.allCases, selection: $kind) {   // 4
                    "\($0.tabTitle) (\(store.posts(of: $0).count))"
                }
                if posts.isEmpty, store.isLoading {
                    ProgressView("Loading your posts…")
                        .tint(WafferTheme.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                } else if posts.isEmpty {
                    emptyState
                } else {
                    grid(posts)                                  // 5
                }
            }
            .padding(16)
            .padding(.bottom, store.lastDeleted == nil ? 0 : 60)   // room for the toast
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottom) { deletedToast }            // 6
        .animation(.spring(duration: 0.3), value: store.lastDeleted)
        .task(id: store.lastDeleted) {
            // Hide the toast after a few seconds; later with VoiceOver, which needs time to reach Undo.
            guard store.lastDeleted != nil else { return }
            try? await Task.sleep(for: .seconds(voiceOverOn ? 15 : 5))
            guard !Task.isCancelled else { return }
            store.clearUndo()
        }
    }

    // MARK: 2 Title and New

    private var titleRow: some View {
        // On their own lines at accessibility text sizes, like My offers, so "New" isn't split.
        (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                      : AnyLayout(HStackLayout())) {
            Text("My posts").wafferFont(.h1).foregroundStyle(WafferTheme.ink)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer() }
            // Every post belongs to an offer, so a new one starts with the offer form (5.2)
            // and continues to Add media (5.3).
            Button { router.push(.offerForm(nil)) } label: {
                Label("New", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(WafferTheme.red, in: .capsule)
            }
            .accessibilityLabel("New post")
        }
    }

    // MARK: 3 Totals

    private var statCards: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            if store.isLive {
                // Real counts from the seller's reels. Views and followers aren't counted in Firestore.
                statCard(store.posts.reduce(0) { $0 + $1.likes }, "Likes")
                statCard(store.posts.reduce(0) { $0 + ($1.liveCommentCount ?? 0) }, "Comments")
                statCard(store.posts.reduce(0) { $0 + $1.saves }, "Saves")
            } else {
                statCard(store.stats.views, "Views")
                statCard(store.stats.followers, "Followers")
                statCard(store.stats.saves, "Saves")
            }
        }
    }

    private func statCard(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.shortCount).font(.title3.weight(.heavy)).foregroundStyle(WafferTheme.ink)
            Text(label).wafferFont(.caption).foregroundStyle(WafferTheme.muted)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .postCard(padding: 12, radius: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value.formatted()) \(value == 1 ? String(label.lowercased().dropLast()) : label.lowercased()) \(store.isLive ? "on all posts" : "in the last 30 days")")
    }

    // MARK: 5 Grid

    private func grid(_ posts: [MerchantPost]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: typeSize.isAccessibilitySize ? 2 : 3)
        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(posts) { post in
                Button { router.push(.postInsights(post.id)) } label: {
                    MerchantPostTile(post: post,
                                     status: store.status(of: post, reels: reels, moderation: moderation),
                                     likes: store.likes(of: post, reels: reels))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the insights")
            }
        }
    }

    private var emptyState: some View {
        WafferEmptyState(symbol: kind == .reel ? "play.rectangle" : "photo",
                         title: "No \(kind.tabTitle.lowercased()) yet",
                         message: "Create an offer with a \(kind == .reel ? "short video" : "photo"). It appears here and in Reels once an admin approves it.",
                         actionTitle: "Create a post") { router.push(.offerForm(nil)) }
    }

    // MARK: 6 Deleted toast

    @ViewBuilder
    private var deletedToast: some View {
        if let deleted = store.lastDeleted {
            HStack(spacing: 12) {
                Text("\(deleted.post.kind.name) deleted").foregroundStyle(WafferTheme.white)
                Spacer()
                Button("Undo") {
                    store.undoDelete(offers: offers, reels: reels, moderation: moderation)
                }
                .foregroundStyle(Color(hex: 0xF6ECD6))   // color/gold-s; fixed, because the toast is dark in both modes
                .contentShape(.rect.inset(by: -12))
            }
            .wafferFont(.bodyStrong)
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .padding(.vertical, 14)
            .background(WafferTheme.night, in: .rect(cornerRadius: WafferTheme.buttonRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.buttonRadius)
                .strokeBorder(WafferTheme.white.opacity(0.15)))      // keeps its edge on the dark background
            .shadow(color: .black.opacity(0.18), radius: 12, y: 8)
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .onAppear { AccessibilityNotification.Announcement("\(deleted.post.kind.name) deleted").post() }
        }
    }
}

// MARK: - Tile

/// Thumbnail with the view count (reel) or like count (photo) and a status (Figma "Post tile").
struct MerchantPostTile: View {
    let post: MerchantPost
    let status: MerchantPostStatus
    let likes: Int

    /// Views are only in the sample data; live reels show their likes.
    private var showsViews: Bool { post.kind == .reel && !post.isLive }

    private var metric: String {
        // A post that hasn't been live yet has nothing to count.
        let count = showsViews ? post.views : likes
        return status == .inReview && count == 0 ? "—" : count.shortCount
    }

    var body: some View {
        Color.clear
            .aspectRatio(post.kind == .reel ? 119 / 200 : 1, contentMode: .fit)
            .overlay { MerchantPostImage(post: post) }
            .overlay {
                LinearGradient(stops: [.init(color: Color(hex: 0x231A17).opacity(0), location: 0.45),
                                       .init(color: Color(hex: 0x231A17).opacity(0.75), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .topLeading) {
                if let label = status.tileLabel {
                    Text(label)
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)   // "In review" stays on one line at the largest sizes
                        .foregroundStyle(status == .inReview ? WafferTheme.goldDark : WafferTheme.ink)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(status == .inReview ? WafferTheme.goldSoft : WafferTheme.beige, in: .capsule)
                        .padding(8)
                }
            }
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: 4) {
                    Image(systemName: showsViews ? "play.circle" : "heart").fontWeight(.semibold)
                    Text(metric)
                }
                .wafferFont(.captionStrong)
                .foregroundStyle(WafferTheme.white)
                .padding(8)
            }
            .clipShape(.rect(cornerRadius: 12))
            .contentShape(.rect(cornerRadius: 12))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let count = showsViews ? "\(post.views.formatted()) views" : "\(likes.formatted()) likes"
        return ["\(post.kind.name): \(post.caption)", status.tileLabel, metric == "—" ? nil : count]
            .compactMap(\.self).joined(separator: ", ")
    }
}

/// The post's picture filling its frame: the seller's upload, a sample photo, or category artwork.
struct MerchantPostImage: View {
    let post: MerchantPost

    var body: some View {
        Group {
            if let data = post.imageData, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else if let name = post.imageName, let image = UIImage(named: name) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ArtworkView(symbol: post.symbol, cornerRadius: 0)
                    .overlay { if let url = post.photoURL { RemotePhoto(url: url, width: 600) } }
            }
        }
        .accessibilityHidden(true)
    }
}

extension View {
    /// Card surface of the F13 screens: like `wafferCard`, with the corner radius from Figma.
    func postCard(padding: CGFloat, radius: CGFloat) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WafferTheme.card, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(WafferTheme.border, lineWidth: 1))
    }
}

#Preview {
    NavigationStack { MyPostsView().merchantDestinations() }
        .environment(MerchantPostStore())
        .environment(MerchantOfferStore())
        .environment(ReelStore())
        .environment(ModerationStore())
        .environment(MerchantRouter())
}
