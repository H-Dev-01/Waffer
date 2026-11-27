//
//  ReelsView.swift
//  Waffer
//
//  F02 – Screens 2.1 Reels (For You) and 2.2 Following
//  Figma: Reels, Following
//  Developer: Hasan Abbas (202305766) · Tester: Husain Jaafar (202303186)
//

import SwiftUI
import AVKit

struct ReelsView: View {
    @Environment(ReelStore.self) private var store

    enum Feed: String, CaseIterable { case forYou = "For you", following = "Following" }

    @State private var feed: Feed = .forYou
    @State private var currentID: UUID?
    @State private var commentsReel: Reel?
    @State private var shareReel: Reel?
    @State private var reportReel: Reel?

    private var reels: [Reel] { feed == .forYou ? store.forYou : store.following }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            if feed == .following && store.following.isEmpty {
                FollowingEmptyState { feed = .forYou }
            } else {
                // 2 Reel video – swipe up for the next reel
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(reels) { reel in
                            ReelPage(reel: reel,
                                     isActive: reel.id == (currentID ?? reels.first?.id),
                                     onComments: { commentsReel = reel },
                                     onShare: { shareReel = reel },
                                     onReport: { reportReel = reel })
                                .containerRelativeFrame([.horizontal, .vertical])
                                .id(reel.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $currentID)
                .ignoresSafeArea(edges: .top)
            }

            // 1 For you / Following tabs
            HStack(spacing: 22) {
                ForEach(Feed.allCases, id: \.self) { option in
                    Button {
                        withAnimation(.snappy) { feed = option; currentID = nil }
                    } label: {
                        VStack(spacing: 5) {
                            Text(LocalizedStringKey(option.rawValue))
                                .font(.headline)
                                .foregroundStyle(feed == option ? Color.white : Color.white.opacity(0.6))
                            Capsule()
                                .fill(feed == option ? Color.white : .clear)
                                .frame(width: 22, height: 3)
                        }
                    }
                    .accessibilityAddTraits(feed == option ? .isSelected : [])
                }
            }
            .shadow(color: .black.opacity(0.4), radius: 4)
            .padding(.top, 6)
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbarBackground(.black, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarColorScheme(.dark, for: .tabBar)
        .sheet(item: $commentsReel) { CommentsSheet(reelID: $0.id) }
        .sheet(item: $shareReel) { ShareReelSheet(reel: $0) }
        .sheet(item: $reportReel) { ReportReelSheet(reel: $0) }
    }
}

// MARK: - One reel

struct ReelPage: View {
    @Environment(ReelStore.self) private var store
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(AppRouter.self) private var router

    let reel: Reel
    let isActive: Bool
    let onComments: () -> Void
    let onShare: () -> Void
    let onReport: () -> Void

    @State private var isPaused = false
    @State private var showHeart = false
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?

    var body: some View {
        ZStack(alignment: .bottom) {
            media
                .contentShape(.rect)
                .onTapGesture(count: 2) { doubleTapLike() }
                .onTapGesture { togglePause() }          // tap pauses

            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)

            HStack(alignment: .bottom, spacing: 12) {
                details
                Spacer(minLength: 0)
                actionRail
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)

            if isPaused {
                Image(systemName: "play.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
            if showHeart {
                Image(systemName: "heart.fill")
                    .font(.system(size: 96))
                    .foregroundStyle(.white)
                    .shadow(radius: 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .onChange(of: isActive, initial: true) { _, active in active ? play() : stop() }
        .onDisappear { stop() }
    }

    // MARK: Media

    @ViewBuilder
    private var media: some View {
        if let player {
            VideoPlayer(player: player)
                .disabled(true)
                .aspectRatio(contentMode: .fill)
        } else if let data = reel.imageData, let image = UIImage(data: data) {
            Color.black.overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped()
        } else {
            AnimatedArtwork(symbol: reel.symbol, isPlaying: isActive && !isPaused)
        }
    }

    private func play() {
        isPaused = false
        if let url = reel.videoURL {
            let item = AVPlayerItem(url: url)
            let queue = AVQueuePlayer()
            looper = AVPlayerLooper(player: queue, templateItem: item)
            player = queue
            queue.play()
        }
    }

    private func stop() {
        player?.pause()
        player = nil
        looper = nil
    }

    private func togglePause() {
        isPaused.toggle()
        if isPaused { player?.pause() } else { player?.play() }
    }

    private func doubleTapLike() {
        store.like(reel)
        withAnimation(.spring(duration: 0.3)) { showHeart = true }
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation { showHeart = false }
        }
    }

    // MARK: 7, 9 Business, follow, caption, offer chip

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ArtworkView(symbol: reel.business.symbol, cornerRadius: 18, symbolScale: 0.45)
                    .frame(width: 36, height: 36)
                    .clipShape(.circle)
                    .overlay(Circle().stroke(.white, lineWidth: 1.5))
                Text(reel.business.name).font(.subheadline.weight(.bold))
                Button(store.isFollowing(reel.business) ? "Following" : "Follow") {
                    store.toggleFollow(reel.business)
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .overlay(Capsule().stroke(.white.opacity(0.8)))
                .accessibilityLabel(store.isFollowing(reel.business) ? "Unfollow \(reel.business.name)" : "Follow \(reel.business.name)")
            }
            Text(reel.caption).font(.subheadline).lineLimit(3)

            Button { openOffer() } label: {
                Label(reel.offerChip, systemImage: "tag")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.2), in: .rect(cornerRadius: 8))
            }
            .accessibilityHint("Opens the business page")

            Label(reel.audioLine, systemImage: "music.note").font(.caption).opacity(0.85)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 3)
    }

    // MARK: 3–6, 8, 10 Action rail

    private var actionRail: some View {
        VStack(spacing: 16) {
            railButton(store.isLiked(reel) ? "heart.fill" : "heart", label: compact(store.likeCount(reel)),
                       tint: store.isLiked(reel) ? WafferTheme.red : .white,
                       accessibility: store.isLiked(reel) ? "Unlike" : "Like") { store.toggleLike(reel) }
            railButton("bubble.right", label: compact(reel.comments.count), accessibility: "Comments", action: onComments)
            railButton(store.isSaved(reel) ? "bookmark.fill" : "bookmark", label: store.isSaved(reel) ? "Saved" : "Save",
                       accessibility: store.isSaved(reel) ? "Remove from saved" : "Save reel") { store.toggleSave(reel) }
            railButton("square.and.arrow.up", label: "Share", accessibility: "Share", action: onShare)
            railButton("flag", label: "Report", accessibility: "Report reel", action: onReport)

            Button { openOffer() } label: {
                VStack(spacing: 3) {
                    Image(systemName: "tag.fill").font(.title3)
                    Text("Offer").font(.caption2.weight(.semibold))
                }
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(WafferTheme.red, in: .rect(cornerRadius: 16))
            }
            .accessibilityLabel("Open the offer")
        }
        .sensoryFeedback(.selection, trigger: store.isLiked(reel))
    }

    private func railButton(_ symbol: String, label: String, tint: Color = .white, accessibility: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.title2).foregroundStyle(tint)
                Text(label).font(.caption2.weight(.semibold)).foregroundStyle(.white)
            }
            .shadow(color: .black.opacity(0.4), radius: 3)
            .frame(minWidth: 44)
        }
        .accessibilityLabel(accessibility)
        .accessibilityValue(label)
    }

    private func compact(_ value: Int) -> String {
        value >= 1000 ? (Double(value) / 1000).formatted(.number.precision(.fractionLength(1))) + "k" : "\(value)"
    }

    /// Opens the linked offer on the business page (1.6), on the Home tab.
    private func openOffer() {
        stop()
        router.selectedTab = .home
        if let offerID = reel.offerID, let offer = discovery.liveOffers().first(where: { $0.id == offerID }) {
            router.homePath = [.offerDetail(offer)]
        } else {
            router.homePath = [.business(reel.business)]
        }
    }
}

/// Slowly moving artwork shown while a reel has no video.
private struct AnimatedArtwork: View {
    let symbol: String
    let isPlaying: Bool

    var body: some View {
        TimelineView(.animation(paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                LinearGradient(colors: [Color(hex: 0x8E1022), Color(hex: 0x3A0710), .black],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: symbol)
                    .font(.system(size: 160, weight: .thin))
                    .foregroundStyle(.white.opacity(0.18))
                    .scaleEffect(1.1 + 0.08 * sin(t / 3))
                    .rotationEffect(.degrees(4 * sin(t / 5)))
                    .offset(x: 20 * sin(t / 4), y: -60 + 14 * cos(t / 3.5))
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - 2.2 Following empty state

private struct FollowingEmptyState: View {
    @Environment(ReelStore.self) private var store
    let showForYou: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "person.2")
                    .font(.title)
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(.white.opacity(0.12), in: .circle)
                    .padding(.top, 70)
                Text("Follow home businesses you love")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("New reels from the home businesses you follow show up here.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)

                Text("Suggested for you")
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 10)

                ForEach(store.suggestedBusinesses) { business in
                    HStack(spacing: 12) {
                        ArtworkView(symbol: business.symbol, cornerRadius: 22, symbolScale: 0.45)
                            .frame(width: 44, height: 44)
                            .clipShape(.circle)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(business.name).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            Text("\(business.category.rawValue) · \(business.area.name)")
                                .font(.caption).foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        Button(store.isFollowing(business) ? "Following" : "Follow") { store.toggleFollow(business) }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(store.isFollowing(business) ? Color.black : Color.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(store.isFollowing(business) ? Color.white : .clear, in: .rect(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.8)))
                    }
                    .padding(12)
                    .background(.white.opacity(0.08), in: .rect(cornerRadius: 14))
                }

                Button(store.followedBusinessIDs.isEmpty ? "Follow a home business to continue" : "Discover more in For you",
                       action: showForYou)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(store.followedBusinessIDs.isEmpty ? 0.5 : 1))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(.white.opacity(0.12), in: .rect(cornerRadius: 14))
                    .padding(.top, 4)
            }
            .padding(16)
        }
    }
}

#Preview {
    NavigationStack { ReelsView() }
        .environment(ReelStore())
        .environment(DiscoveryStore())
        .environment(AppRouter())
        .environment(ModerationStore())
}
