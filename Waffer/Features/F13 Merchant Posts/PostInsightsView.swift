//
//  PostInsightsView.swift
//  Waffer
//
//  F13 – Screens 13.3 Reel Insights and 13.4 Photo Insights
//  Figma: ReelInsights, PhotoInsights (Merchant · Posts F13)
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import SwiftUI
import AVKit

struct PostInsightsView: View {
    @Environment(MerchantPostStore.self) private var store
    @Environment(MerchantOfferStore.self) private var offers
    @Environment(ReelStore.self) private var reels
    @Environment(ModerationStore.self) private var moderation
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    @ScaledMetric(relativeTo: .caption) private var iconSize: CGFloat = 15   // every card the same height

    let postID: UUID

    private enum ActiveSheet: Identifiable {
        case delete, caption, comments, video(URL)
        var id: String {
            switch self {
            case .delete: "delete"
            case .caption: "caption"
            case .comments: "comments"
            case .video: "video"
            }
        }
    }

    @State private var sheet: ActiveSheet?
    @State private var deleteConfirmed = false
    /// Kept while this screen closes, so it never shows "Post not found" on its way out.
    @State private var deletedPost: MerchantPost?

    var body: some View {
        if let post = store.post(id: postID) ?? deletedPost {
            content(post, status: store.status(of: post, reels: reels, moderation: moderation))
        } else {
            ContentUnavailableView("Post not found", systemImage: "play.rectangle")
                .wafferScreen("Insights")
        }
    }

    private func content(_ post: MerchantPost, status: MerchantPostStatus) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                postCard(post, status: status)                  // 1
                statsGrid(post, status: status)                 // 2
                linkedOffer(post)                               // 3
                if post.kind == .reel || (post.isLive && post.reelID != nil) { commentsRow(post) }     // 4
                actions(post, status: status)                   // 5–6
            }
            .padding(16)
        }
        .wafferScreen("\(post.kind.name) insights")
        .animation(.default, value: post)
        .disabled(deletedPost != nil)
        // Live: the comments load while the insights are open (BE-6).
        .task(id: post.reelID) { if post.isLive, let reelID = post.reelID { await reels.followComments(of: reelID) } }
        .sheet(item: $sheet, onDismiss: finishDelete) { sheet in
            switch sheet {
            case .delete:
                DeletePostSheet { deleteConfirmed = true }
            case .caption:
                EditCaptionSheet(post: post)
            case .comments:
                PostCommentsSheet(post: post, comments: store.comments(on: post, reels: reels))
            case .video(let url):
                VideoPlayer(player: AVPlayer(url: url)).ignoresSafeArea(edges: .bottom)
            }
        }
    }

    /// Runs once the sheet has closed, so it and this screen don't animate at the same time.
    private func finishDelete() {
        guard deleteConfirmed else { return }
        deleteConfirmed = false
        deletedPost = store.post(id: postID)
        store.delete(postID: postID, offers: offers, reels: reels)
        router.popToRoot()
    }

    // MARK: 1 Post

    private func postCard(_ post: MerchantPost, status: MerchantPostStatus) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        return layout {
            thumbnail(post)
            VStack(alignment: .leading, spacing: 8) {
                statusChip(status)
                Text(post.caption)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(WafferTheme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(postedLine(post, status: status))
                    .wafferFont(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Edit caption") { sheet = .caption }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
                    .buttonStyle(.plain)
                    .contentShape(.rect.inset(by: -12))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .postCard(padding: 12, radius: WafferTheme.cornerRadius)
    }

    @ViewBuilder
    private func thumbnail(_ post: MerchantPost) -> some View {
        let picture = Color.clear
            .frame(width: post.kind == .reel ? 104 : 120, height: post.kind == .reel ? 176 : 120)
            .overlay { MerchantPostImage(post: post) }
            .overlay {
                if post.kind == .reel {
                    Image(systemName: "play.circle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(WafferTheme.white)
                        .frame(width: 40, height: 40)
                        .background(.black.opacity(0.4), in: .circle)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if let duration = post.durationText {
                    Text(duration)
                        .font(.system(size: 11, weight: .semibold))   // sits on the fixed-size picture
                        .foregroundStyle(WafferTheme.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.black.opacity(0.5), in: .capsule)
                        .padding(8)
                }
            }
            .clipShape(.rect(cornerRadius: 12))

        if let url = post.videoURL, url.isPlayableMedia {
            Button { sheet = .video(url) } label: { picture.contentShape(.rect) }
                .buttonStyle(.plain)
                .accessibilityLabel("Play reel")
        } else {
            picture.accessibilityHidden(true)
        }
    }

    private func statusChip(_ status: MerchantPostStatus) -> some View {
        let color = switch status {
        case .live: WafferTheme.green
        case .inReview: WafferTheme.goldDark
        case .hidden: WafferTheme.ink
        case .hiddenByAdmin: WafferTheme.red
        }
        return HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(status.insightsLabel)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(status == .inReview ? WafferTheme.goldSoft : WafferTheme.beige, in: .capsule)
    }

    /// "Posted 18 Oct · shown in For you"
    private func postedLine(_ post: MerchantPost, status: MerchantPostStatus) -> String {
        let date = post.postedAt.formatted(.dateTime.day().month(.abbreviated))
        return switch status {
        case .live: "Posted \(date) · \(isShownInForYou(post) ? "shown in For you" : "on your page")"
        case .inReview: "Sent \(date) · waiting for an admin"
        case .hidden: "Posted \(date) · not shown to customers"
        case .hiddenByAdmin: "Posted \(date) · hidden after reports"
        }
    }

    /// A reel from an offer is in For you only when customers have a reel for it.
    private func isShownInForYou(_ post: MerchantPost) -> Bool {
        // Live, every approved photo and video is in For you (BE-6).
        if post.isLive { return post.reelID != nil }
        return post.kind == .reel && (!post.isFromOffer || store.reel(for: post, in: reels) != nil)
    }

    // MARK: 2 Numbers

    private func statsGrid(_ post: MerchantPost, status: MerchantPostStatus) -> some View {
        let likes = store.likes(of: post, reels: reels)
        let saves = store.saves(of: post, reels: reels)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top),
                            count: typeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: 8) {
            let trend = post.viewsTrendPercent ?? 0
            if !post.isLive {
                stat("eye", "Views", post.views,
                     note: post.views == 0 ? "No views yet" : trend == 0 ? "No change this week" : "\(trend > 0 ? "+" : "−")\(abs(trend))% this week",
                     isGood: trend > 0)
            }
            stat("heart", "Likes", likes,
                 note: post.views > 0 ? "\(min(100, Int((Double(likes) / Double(post.views) * 100).rounded())))% of viewers"
                                      : likes > 0 ? "From customers in Reels" : "No likes yet")
            stat("bookmark", "Saves", saves,
                 note: post.isLive ? (saves > 0 ? "From customers in Reels" : "No saves yet")
                     : post.newSavesThisWeek > 0 ? "+\(post.newSavesThisWeek) this week" : "None this week",
                 isGood: post.newSavesThisWeek > 0)
            if !post.isLive {
                stat("square.and.arrow.up", "Shares", post.shares,
                     note: post.topShareChannel.map { "Mostly \($0)" } ?? "No shares yet")
            }
        }
    }

    private func stat(_ symbol: String, _ label: String, _ value: Int, note: String, isGood: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: symbol).fontWeight(.semibold).frame(width: iconSize, height: iconSize)
                Text(label)
            }
            .wafferFont(.caption)
            .foregroundStyle(WafferTheme.muted)
            Text(value.formatted()).font(.title2.weight(.heavy)).foregroundStyle(WafferTheme.ink)
                .contentTransition(.numericText())
            Text(note)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isGood ? WafferTheme.green : WafferTheme.muted)
        }
        .postCard(padding: 12, radius: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value.formatted()). \(note)")
    }

    // MARK: 3 Linked offer

    @ViewBuilder
    private func linkedOffer(_ post: MerchantPost) -> some View {
        if let offerID = post.offerID, let offer = offers.offer(id: offerID) {
            let isExpired = offer.status() == .expired       // My offers doesn't open these either
            let name = post.kind.name.lowercased()
            Text("Linked offer").tracking(0.6).sectionLabel()
            Button { router.push(.offerForm(offer.id)) } label: {
                HStack(spacing: 12) {
                    Image(systemName: "tag")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(WafferTheme.red)
                        .frame(width: 40, height: 40)
                        .background(WafferTheme.redSoft, in: .rect(cornerRadius: 12))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(offer.title).wafferFont(.bodyStrong).foregroundStyle(WafferTheme.ink)
                        Text(isExpired ? "This offer has ended"
                             : post.isLive ? offer.dateRangeText
                             : "\(post.offerOpens.formatted()) \(post.offerOpens == 1 ? "person" : "people") opened the offer from this \(name)")
                            .wafferFont(.caption).foregroundStyle(WafferTheme.muted)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !isExpired { chevron }
                }
                .postCard(padding: 12, radius: WafferTheme.cornerRadius)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(isExpired)
            .accessibilityHint(isExpired ? "" : "Opens the offer")
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(WafferTheme.ink)
            .accessibilityHidden(true)
    }

    // MARK: 4 Comments

    private func commentsRow(_ post: MerchantPost) -> some View {
        let total = store.commentCount(on: post, reels: reels)
        let new = store.newCommentCount(on: post, reels: reels)
        return Button { sheet = .comments } label: {
            HStack(spacing: 12) {
                Image(systemName: "message").font(.system(size: 17, weight: .medium)).foregroundStyle(WafferTheme.ink)
                    .frame(width: 20)
                // The count goes under the title at accessibility text sizes, so "Comments" isn't split.
                (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                                              : AnyLayout(HStackLayout(spacing: 12))) {
                    Text("Comments").wafferFont(.bodyStrong).foregroundStyle(WafferTheme.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(new > 0 ? "\(total) · \(new) new" : "\(total)")
                        .font(.footnote).foregroundStyle(WafferTheme.muted)
                }
                chevron
            }
            .padding(.vertical, 2)
            .postCard(padding: 14, radius: WafferTheme.cornerRadius)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Comments, \(total)\(new > 0 ? ", \(new) new" : "")")
    }

    // MARK: 5–6 Hide and Delete

    @ViewBuilder
    private func actions(_ post: MerchantPost, status: MerchantPostStatus) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        let isHidden = status == .hidden || status == .hiddenByAdmin
        layout {
            Button(isHidden ? "Show in feed" : "Hide from feed") {
                store.setHidden(!isHidden, postID: post.id, reels: reels, moderation: moderation)
            }
            .buttonStyle(.wafferSecondary)
            .disabled(status == .inReview || status == .hiddenByAdmin)
            Button { sheet = .delete } label: {
                Label("Delete \(post.kind.name.lowercased())", systemImage: "trash")
            }
            .buttonStyle(DeleteButtonStyle())
        }
        .sensoryFeedback(.selection, trigger: post.isHiddenBySeller)
        if status == .hiddenByAdmin {
            note("A Waffer admin hid this \(post.kind.name.lowercased()) after customer reports, so it can't be shown again.")
        } else if status == .inReview {
            note("You can hide it from the feed once it's approved.")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).wafferFont(.caption).foregroundStyle(WafferTheme.muted).frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
    }
}

/// Card-coloured button with a red border and red text (Figma "Button/Delete").
private struct DeleteButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .wafferFont(.button)
            .foregroundStyle(WafferTheme.red)
            .padding(.vertical, 6)                       // room around the icon at large text sizes
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.buttonRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.buttonRadius).strokeBorder(WafferTheme.red, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(.rect(cornerRadius: WafferTheme.buttonRadius))
    }
}

#Preview {
    NavigationStack { PostInsightsView(postID: .sample(401)).merchantDestinations() }
        .environment(MerchantPostStore())
        .environment(MerchantOfferStore())
        .environment(ReelStore())
        .environment(ModerationStore())
        .environment(MerchantRouter())
}
