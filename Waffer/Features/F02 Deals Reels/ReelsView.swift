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
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(AppRouter.self) private var router

    enum Feed: String, CaseIterable { case forYou = "For you", following = "Following" }

    @State private var feed: Feed
    @State private var currentID: UUID?
    @State private var linkedReelID: UUID?       // from a shared link, until it is shown

    init(feed: Feed = .forYou) {
        _feed = State(initialValue: feed)
    }

    /// Without the reels of offers planned for a later day, which customers can't open yet (F05).
    private var reels: [Reel] {
        (feed == .forYou ? store.forYou : store.following).filter { !discovery.offerIsScheduled(for: $0) }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            if feed == .following && reels.isEmpty {
                FollowingEmptyState { feed = .forYou }
                    // 1 For you / Following tabs on a solid bar, so the list
                    // scrolls under the bar and not through the tabs (bug #83).
                    .safeAreaInset(edge: .top, spacing: 0) {
                        feedTabs
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 6)
                            .background(Color.black.ignoresSafeArea(edges: .top))
                    }
            } else {
                // 2 Reel video – swipe up for the next reel
                ReelPager(reels: reels, currentID: $currentID, clipsUnderTabBar: true)
                    .ignoresSafeArea(edges: .top)

                // 1 For you / Following tabs over the video
                feedTabs
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .reelsTabBarStyle()
        // A shared link (waffer://reel/<id>) opens the Reels tab on that reel.
        .onChange(of: router.reelToShow, initial: true) { _, id in
            guard let id else { return }
            router.reelToShow = nil
            linkedReelID = id
            showLinkedReel()
        }
        // A link can open the app before its reel has arrived from Firestore (BE-3).
        .onChange(of: store.forYou.map(\.id)) { showLinkedReel() }
        .onDisappear { linkedReelID = nil }
    }

    private func showLinkedReel() {
        guard let id = linkedReelID, store.forYou.contains(where: { $0.id == id }) else { return }
        linkedReelID = nil
        feed = .forYou
        currentID = id
    }

    private var feedTabs: some View {
        HStack(spacing: 22) {
            ForEach(Feed.allCases, id: \.self) { option in
                Button {
                    withAnimation(.snappy) { feed = option; currentID = nil }
                } label: {
                    VStack(spacing: 5) {
                        Text(LocalizedStringKey(option.rawValue))
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .foregroundStyle(feed == option ? Color.white : Color.white.opacity(0.85))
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
        // Full-screen video: text over the video stops growing at xxxLarge (bug #79).
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

extension View {
    /// Black tab bar under the full-screen reels.
    func reelsTabBarStyle() -> some View {
        toolbarBackground(.black, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .tabBar)
    }
}

// MARK: - Pager

/// Full-screen reels, one per page; swipe up for the next (2.1).
/// Used by the Reels tab and by Saved reels in Profile.
struct ReelPager: View {
    let reels: [Reel]
    @Binding var currentID: UUID?
    /// On the Reels tab, the next reel would show through the see-through tab bar.
    /// The saved reels player isn't clipped: there, clipping cut off the Shop button.
    var clipsUnderTabBar = false

    @State private var commentsReel: Reel?
    @State private var shareReel: Reel?
    @State private var reportReel: Reel?

    /// The reel that plays: the one scrolled to, or the first.
    private var activeID: UUID? {
        if let currentID, reels.contains(where: { $0.id == currentID }) { return currentID }
        return reels.first?.id
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(reels) { reel in
                        ReelPage(reel: reel,
                                 isActive: reel.id == activeID,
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
            // Each page ends at the top of the tab bar, but a scroll view draws under the bars,
            // so the next reel showed through the see-through tab bar. Clipping leaves black there.
            .clipShape(ClipUnderTabBar(isOn: clipsUnderTabBar))
            .onAppear {
                // Opened on a given reel (a shared link or a saved reel).
                if let currentID { proxy.scrollTo(currentID, anchor: .top) }
            }
        }
        .sheet(item: $commentsReel) { CommentsSheet(reelID: $0.id) }
        .sheet(item: $shareReel) { ShareReelSheet(reel: $0) }
        .sheet(item: $reportReel) { ReportReelSheet(reel: $0) }
    }
}

// MARK: - Video

/// A reel's video. A vertical video fills the page; a landscape one is shown whole
/// (filling it would crop the sides and look zoomed in), with the backdrop around it.
/// VideoPlayer can't do either: it always fits the video and draws its own black bars.
private struct ReelVideoView: UIViewRepresentable {
    let player: AVPlayer
    /// Told when the first frame of the video is on screen (true), or isn't any more (false).
    var onShowingChange: (Bool) -> Void = { _ in }

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.onShowingChange = onShowingChange
        view.isUserInteractionEnabled = false    // taps go to the reel (pause, double-tap like)
        view.accessibilityElementsHidden = true
        view.player = player
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {
        view.onShowingChange = onShowingChange
        if view.player !== player { view.player = player }
    }

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
        private var readyObservation: NSKeyValueObservation?

        private var sizeObservation: NSKeyValueObservation?
        var onShowingChange: (Bool) -> Void = { _ in }

        var player: AVPlayer? {
            get { playerLayer.player }
            set {
                playerLayer.player = newValue
                playerLayer.videoGravity = .resizeAspect
                // The video's size is known once its first frame is ready. The looping player
                // can get its item after that, so its size is watched too.
                readyObservation = playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] _, _ in
                    DispatchQueue.main.async { self?.update() }
                }
                sizeObservation = newValue?.observe(\.currentItem?.presentationSize, options: [.initial, .new]) { [weak self] _, _ in
                    DispatchQueue.main.async { self?.update() }
                }
            }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            updateGravity()    // the page changed size (rotation, iPad split view)
        }

        /// Fill or fit by `ReelFit`, the same rule as the poster. Without an animation, so the
        /// picture doesn't change size on screen. Returns false while the size isn't known yet.
        @discardableResult
        private func updateGravity() -> Bool {
            guard let size = playerLayer.player?.currentItem?.presentationSize,
                  size.width > 0, size.height > 0, bounds.width > 0, bounds.height > 0 else { return false }
            let gravity: AVLayerVideoGravity = ReelFit.fills(size, in: bounds.size) ? .resizeAspectFill : .resizeAspect
            if playerLayer.videoGravity != gravity {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                playerLayer.videoGravity = gravity
                CATransaction.commit()
            }
            return true
        }

        /// The video counts as showing once it has a frame and its fill or fit is set.
        private func update() {
            let hasGravity = updateGravity()
            onShowingChange(playerLayer.isReadyForDisplay && hasGravity)
        }
    }
}

/// When a reel's picture fills the page and when it's shown whole: it fills when at least 60%
/// of it stays in view. A vertical video fills a phone or an iPad; a landscape one is shown whole.
/// The poster and the video use the same rule, so the picture doesn't jump when the video starts.
enum ReelFit {
    static func fills(_ media: CGSize, in page: CGSize) -> Bool {
        guard media.width > 0, media.height > 0, page.width > 0, page.height > 0 else { return true }
        let picture = media.width / media.height
        let screen = page.width / page.height
        return min(picture, screen) / max(picture, screen) >= 0.6
    }
}

/// The reel's first frame before the video plays: filled, or whole on its blurred copy.
private struct ReelStill: View {
    let reel: Reel

    var body: some View {
        if let url = reel.photoURL {
            ReelPoster(url: url, reel: reel)
        }
    }
}

/// Loads the poster itself (not AsyncImage), so its size is known for `ReelFit`, and keeps it
/// for the session, so a reel seen once still shows its picture with no connection.
private struct ReelPoster: View {
    let url: URL
    let reel: Reel
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { proxy in
            if let image {
                let fills = ReelFit.fills(image.size, in: proxy.size)
                ZStack {
                    if !fills { BlurredBackdrop(reel: reel) }
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: fills ? .fill : .fit)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: url) { image = await Self.load(url) }
    }

    private static var cache: [URL: UIImage] = [:]

    private static func load(_ url: URL) async -> UIImage? {
        if let saved = cache[url] { return saved }
        let request = URLRequest(url: CloudinaryUploader.resized(url, width: 1080),
                                 cachePolicy: .returnCacheDataElseLoad)
        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let image = UIImage(data: data) else { return nil }
        cache[url] = image
        return image
    }
}

/// Clips the reels to the page only when `isOn`; otherwise it lets everything show.
private struct ClipUnderTabBar: Shape {
    var isOn: Bool
    func path(in rect: CGRect) -> Path {
        Path(isOn ? rect : rect.insetBy(dx: -10_000, dy: -10_000))
    }
}

/// The reel's first frame, blurred and darkened, behind a landscape video: the Cloudinary
/// poster, or for a seller's video still on the phone, the frame saved with it.
private struct BlurredBackdrop: View {
    let reel: Reel

    var body: some View {
        Color.clear
            .overlay {
                if let url = reel.photoURL {
                    RemotePhoto(url: url, width: 300)
                } else if let data = reel.imageData, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .blur(radius: 28, opaque: true)
            .overlay(Color.black.opacity(0.3))
            .clipped()
            .allowsHitTesting(false)
    }
}

// MARK: - When the offer ends

extension DiscoveryStore {
    /// A reel stays in the feed after its offer ends, because it still shows the business's work.
    /// It says "Offer ended" and its button opens the business page instead. False while the
    /// offers are still loading, so a live offer is never shown as ended.
    func offerEnded(for reel: Reel, now: Date = .now) -> Bool {
        offers.first { $0.id == reel.offerID }?.isExpired(at: now) ?? false
    }

    /// The seller planned the reel's offer for a later day (F05), so it isn't on Home yet either.
    func offerIsScheduled(for reel: Reel, now: Date = .now) -> Bool {
        offers.first { $0.id == reel.offerID }.map { !$0.hasStarted(at: now) } ?? false
    }
}

// MARK: - One reel

struct ReelPage: View {
    @Environment(ReelStore.self) private var store
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(AppRouter.self) private var router
    @Environment(\.locale) private var locale   // RTL-1: counts use the app's digits

    let reel: Reel
    let isActive: Bool
    let onComments: () -> Void
    let onShare: () -> Void
    let onReport: () -> Void

    @State private var isPaused = false
    @State private var videoIsShowing = false
    @State private var showHeart = false
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?

    var body: some View {
        ZStack(alignment: .bottom) {
            media
                .contentShape(.rect)
                .onTapGesture(count: 2) { doubleTapLike() }
                .onTapGesture { togglePause() }          // tap pauses
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Reel by \(reel.business.name)")
                .accessibilityValue(isPaused ? "Paused" : "Playing")
                .accessibilityHint("Double-tap to pause or play.")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { togglePause() }
                .accessibilityAction(named: "Like") { store.like(reel) }

            LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: UnitPoint(x: 0.5, y: 0.45), endPoint: .bottom)
                .allowsHitTesting(false)
            // Keeps "For you / Following" and the back button readable on a light video.
            // It reaches lower than the tabs, which sit further down on an iPad (tab bar at the top).
            LinearGradient(colors: [.black.opacity(0.7), .black.opacity(0.45), .clear],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.34))
                .allowsHitTesting(false)
            // And the like, comment, save and share buttons on the side.
            LinearGradient(colors: [.clear, .black.opacity(0.45)],
                           startPoint: UnitPoint(x: 0.6, y: 0.5), endPoint: .trailing)
                .allowsHitTesting(false)

            HStack(alignment: .bottom, spacing: 12) {
                details
                Spacer(minLength: 0)
                actionRail
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
            // Full-screen video: text over the video stops growing at xxxLarge (bug #79).
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)

            if isPaused {
                Image(systemName: "play.fill")
                    .font(.system(size: 54))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)            // the video reads "Paused" instead
            }
            if showHeart {
                Image(systemName: "heart.fill")
                    .font(.system(size: 96))
                    .foregroundStyle(.white)
                    .shadow(radius: 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: isActive) { _, active in active ? play() : stop() }
        // A new reel's video arrives after the reel itself (BE-3).
        .onChange(of: reel.videoURL) { if isActive, !isPaused { play() } }
        .onAppear { if isActive { play() } }               // also resumes after switching tabs
        .onDisappear { stop() }
    }

    // MARK: Media

    @ViewBuilder
    private var media: some View {
        if let player {
            // In an overlay, so a wide video can't push the caption and buttons off the screen.
            // The reel's artwork is underneath, so with no connection it shows instead of black.
            AnimatedArtwork(symbol: reel.symbol, isPlaying: isActive && !isPaused && !videoIsShowing)
                // The poster stays until the video has a frame, so the reel doesn't flash first.
                // Poster and video fill or fit by the same rule (ReelFit), so nothing jumps.
                .overlay { if !videoIsShowing { ReelStill(reel: reel) } }
                .overlay { if videoIsShowing { BlurredBackdrop(reel: reel) } }
                .overlay { ReelVideoView(player: player) { videoIsShowing = $0 } }
                .clipped()
        } else if let data = reel.imageData, let image = UIImage(data: data) {
            Color.black.overlay { Image(uiImage: image).resizable().scaledToFill() }.clipped()
        } else {
            AnimatedArtwork(symbol: reel.symbol, isPlaying: isActive && !isPaused)
                .overlay { ReelStill(reel: reel) }
        }
    }

    private func play() {
        isPaused = false
        guard player == nil, let url = reel.videoURL, url.isPlayableMedia else { return }
        let item = AVPlayerItem(url: url)
        let queue = AVQueuePlayer()
        queue.isMuted = true                               // muted autoplay (F02-1)
        looper = AVPlayerLooper(player: queue, templateItem: item)
        player = queue
        queue.play()
    }

    private func stop() {
        player?.pause()
        player = nil
        looper = nil
        videoIsShowing = false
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

    private var offerEnded: Bool { discovery.offerEnded(for: reel) }

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ArtworkView(symbol: reel.business.symbol, photoID: reel.business.id, cornerRadius: 18, symbolScale: 0.45)
                    .frame(width: 36, height: 36)
                    .clipShape(.circle)
                    .overlay(Circle().stroke(.white, lineWidth: 1.5))
                Text(reel.business.name)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                Button(store.isFollowing(reel.business) ? LocalizedStringKey("Following") : "Follow") {
                    store.toggleFollow(reel.business)
                }
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .fixedSize()                                 // never wraps to "Fol-low"
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .overlay(Capsule().stroke(.white.opacity(0.8)))
                .accessibilityLabel(store.isFollowing(reel.business) ? "Unfollow \(reel.business.name)" : "Follow \(reel.business.name)")
            }
            Text(reel.caption).font(.subheadline).lineLimit(3)

            Button { openOffer() } label: {
                Label(offerEnded ? "Offer ended · \(reel.business.name)" : LocalizedStringKey(reel.offerChip),
                      systemImage: offerEnded ? "clock" : "tag")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.2), in: .rect(cornerRadius: 8))
            }
            .accessibilityHint("Opens the business page")

            Label(reel.audioLine, systemImage: "music.note").font(.caption).lineLimit(1).opacity(0.85)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.4), radius: 3)
    }

    // MARK: 3–6, 8, 10 Action rail

    private var actionRail: some View {
        VStack(spacing: 16) {
            railButton(store.isLiked(reel) ? "heart.fill" : "heart", label: LocalizedStringKey(compact(store.likeCount(reel))),
                       tint: store.isLiked(reel) ? WafferTheme.red : .white,
                       accessibility: store.isLiked(reel) ? "Unlike" : "Like") { store.toggleLike(reel) }
            railButton("bubble.right", label: LocalizedStringKey(compact(reel.commentCount)), accessibility: "Comments", action: onComments)
            railButton(store.isSaved(reel) ? "bookmark.fill" : "bookmark", label: store.isSaved(reel) ? "Saved" : "Save",
                       accessibility: store.isSaved(reel) ? "Remove from saved" : "Save reel") { store.toggleSave(reel) }
            railButton("square.and.arrow.up", label: "Share", accessibility: "Share", action: onShare)
            railButton("flag", label: "Report", accessibility: "Report reel", action: onReport)

            Button { openOffer() } label: {
                VStack(spacing: 3) {
                    Image(systemName: offerEnded ? "house.fill" : "tag.fill").font(.title3)
                    Text(offerEnded ? LocalizedStringKey("Shop") : "Offer")
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(offerEnded ? Color.white.opacity(0.25) : WafferTheme.red, in: .rect(cornerRadius: 16))
            }
            .accessibilityLabel(offerEnded ? "Offer ended. Open the business page" : "Open the offer")
        }
        .sensoryFeedback(.selection, trigger: store.isLiked(reel))
    }

    private func railButton(_ symbol: String, label: LocalizedStringKey, tint: Color = .white, accessibility: LocalizedStringKey,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.title2).foregroundStyle(tint)
                Text(label).font(.caption2.weight(.semibold)).foregroundStyle(.white).lineLimit(1)
            }
            .shadow(color: .black.opacity(0.4), radius: 3)
            .frame(minWidth: 44)
        }
        .accessibilityLabel(accessibility)
        .accessibilityValue(label)
    }

    /// Exact below 10,000 so a new like shows (2,310 → 2,311); shorter above (12.4k).
    private func compact(_ value: Int) -> String {
        value >= 10_000 ? (Double(value) / 1000).formatted(.number.precision(.fractionLength(1)).locale(locale)) + "k"
                        : value.formatted(.number.locale(locale))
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

/// A Cloudinary photo that fills its space. Nothing is drawn until it has loaded, so the
/// artwork behind it shows while loading, offline or when the photo is missing (BE-3).
struct RemotePhoto: View {
    let url: URL
    let width: Int

    var body: some View {
        Color.clear
            .overlay {
                AsyncImage(url: CloudinaryUploader.resized(url, width: width)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
                Color.black
                LinearGradient(colors: [WafferTheme.red.opacity(0.7), WafferTheme.red.opacity(0.25), .clear],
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
                    .padding(.top, 30)
                    .accessibilityHidden(true)
                Text("Follow home businesses you love")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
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
                    SuggestionRow(business: business)
                }

                Button(store.followedBusinessIDs.isEmpty ? LocalizedStringKey("Follow a home business to continue") : "Discover more in For you",
                       action: showForYou)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(store.followedBusinessIDs.isEmpty ? 0.5 : 1))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(.white.opacity(0.12), in: .rect(cornerRadius: 14))
                    .padding(.top, 4)
            }
            .padding(16)
        }
        // Room to scroll the last button clear of the floating tab bar.
        .contentMargins(.bottom, 72, for: .scrollContent)
    }
}

/// One business in "Suggested for you" (2.2).
private struct SuggestionRow: View {
    @Environment(ReelStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    let business: Business

    var body: some View {
        Group {
            // At accessibility sizes the row stacks, so the name and
            // "category · area" wrap by whole words (bug #83).
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    avatar
                    names
                    followButton(fullWidth: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    avatar
                    names
                    Spacer(minLength: 0)
                    followButton(fullWidth: false)
                }
            }
        }
        .padding(12)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 14))
    }

    private var avatar: some View {
        ArtworkView(symbol: business.symbol, photoID: business.id, cornerRadius: 22, symbolScale: 0.45)
            .frame(width: 44, height: 44)
            .clipShape(.circle)
            .accessibilityHidden(true)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(business.name).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
            Text("\(Text(LocalizedStringKey(business.category.rawValue))) · \(Text(LocalizedStringKey(business.area.name)))")
                .font(.caption).foregroundStyle(.white.opacity(0.6))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func followButton(fullWidth: Bool) -> some View {
        let following = store.isFollowing(business)
        return Button { store.toggleFollow(business) } label: {
            Text(following ? LocalizedStringKey("Following") : "Follow")
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .fixedSize(horizontal: !fullWidth, vertical: false)
                .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: fullWidth ? 44 : nil)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .foregroundStyle(following ? Color.black : Color.white)
                .background(following ? Color.white : .clear, in: .rect(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.8)))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(following ? "Unfollow \(business.name)" : "Follow \(business.name)")
    }
}

#Preview {
    NavigationStack { ReelsView() }
        .environment(ReelStore())
        .environment(DiscoveryStore())
        .environment(AppRouter())
        .environment(ModerationStore())
}

#Preview("Following, nothing followed") {
    // A fresh store, so no follows saved by other previews show up here.
    NavigationStack { ReelsView(feed: .following) }
        .environment(ReelStore(defaults: UserDefaults(suiteName: "preview.following.\(UUID().uuidString)")!))
        .environment(DiscoveryStore())
        .environment(AppRouter())
        .environment(ModerationStore())
}
