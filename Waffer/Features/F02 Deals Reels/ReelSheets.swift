//
//  ReelSheets.swift
//  Waffer
//
//  F02 – Screens 2.3 Comments, 2.4 Share, 2.5 Report Reel and 2.6 Report Sent
//  Figma: Overlay/Comments, Overlay/Share, Overlay/Report_Hasan_202305766, Overlay/Report sent_Hasan_202305766
//  Developer: Hasan Abbas (202305766) · Tester: Husain Jaafar (202303186)
//

import SwiftUI

// MARK: - 2.3 Comments

struct CommentsSheet: View {
    @Environment(ReelStore.self) private var store
    @AppStorage("profile.firstName") private var firstName = ""
    @ScaledMetric(relativeTo: .subheadline) private var avatarSize: CGFloat = 34
    @Environment(\.dynamicTypeSize) private var typeSize

    let reelID: UUID

    @State private var text = ""
    @State private var couldNotLoad = false
    @State private var commentToDelete: ReelComment?
    @State private var confirmingDelete = false
    @State private var commentToReport: ReelComment?
    @FocusState private var composing: Bool

    /// The reel has comments, but none have arrived yet.
    private var isWaiting: Bool {
        guard let reel = store.reel(id: reelID) else { return false }
        return reel.comments.isEmpty && reel.commentCount > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comments").font(.title3.weight(.bold))        // 1

            // 2 Comment list, newest first
            let comments = store.reel(id: reelID)?.comments ?? []
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if isWaiting, couldNotLoad {
                        Text("Comments couldn't be loaded. Check your internet connection.")
                            .font(.subheadline)
                            .foregroundStyle(WafferTheme.muted)
                            .padding(.vertical, 20)
                    } else if isWaiting {
                        ProgressView("Loading comments…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                    } else if comments.isEmpty {
                        Text("No comments yet. Be the first to say something nice.")
                            .font(.subheadline)
                            .foregroundStyle(WafferTheme.muted)
                            .padding(.vertical, 20)
                    }
                    ForEach(comments) { comment in
                        HStack(alignment: .top, spacing: 4) {
                            commentRow(comment)
                            Spacer(minLength: 0)
                            optionsMenu(comment)
                        }
                    }
                }
            }

            // 3–4 Comment field and send. At accessibility text sizes the send
            // button goes under the field as a full-width button, so the field
            // keeps the whole width and the icon is never bigger than its
            // button (bug #85).
            let composer = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(spacing: 10))
            composer {
                // The shorter placeholder isn't cut off at accessibility text sizes.
                TextField(typeSize.isAccessibilitySize ? "Comment…" : "Add a comment…", text: $text, axis: .vertical)
                    .accessibilityLabel("Add a comment")
                    .lineLimit(1...3)
                    .focused($composing)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(WafferTheme.beige, in: .rect(cornerRadius: 14))
                sendButton
            }
        }
        .padding(16)
        // Live while the sheet is open; starts again when the live reel replaces a sample one (BE-3).
        .task(id: store.reel(id: reelID)?.isLive) { await store.followComments(of: reelID) }
        // Stops the spinner after 8 seconds. Comments that arrive later still show.
        .task(id: isWaiting) {
            couldNotLoad = false
            guard isWaiting else { return }
            do { try await Task.sleep(for: .seconds(8)) } catch { return }
            couldNotLoad = true
        }
        .alert("Delete your comment?", isPresented: $confirmingDelete, presenting: commentToDelete) { comment in
            Button("Delete", role: .destructive) {
                withAnimation { store.deleteComment(comment, from: reelID) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("It will be removed for everyone. This can't be undone.")
        }
        .sheet(item: $commentToReport) { comment in
            if let reel = store.reel(id: reelID) { ReportReelSheet(reel: reel, comment: comment) }
        }
        // Dark text on the cream sheet in dark mode too (QA-F02 check 12).
        .foregroundStyle(WafferTheme.ink)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }

    private func commentRow(_ comment: ReelComment) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(String(comment.author.prefix(1)).uppercased())
                .font(.subheadline.weight(.bold))
                .frame(width: avatarSize, height: avatarSize)
                .background(WafferTheme.beige, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                // At accessibility text sizes the time goes under the name,
                // so the name keeps the whole width (bug #86).
                nameLine {
                    Text(comment.author).font(.caption.weight(.bold))
                    Text(comment.date.formatted(.relative(presentation: .named).locale(AppText.locale)))
                        .font(.caption2).foregroundStyle(WafferTheme.muted)
                }
                Text(comment.text).font(.subheadline)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Delete on the customer's own comment, Report on anyone else's.
    /// One-word labels: the menu is narrow and broke "Report comment" inside a word.
    private func optionsMenu(_ comment: ReelComment) -> some View {
        Menu {
            if store.isOwnComment(comment, on: reelID) {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    commentToDelete = comment
                    confirmingDelete = true
                }
            } else {
                Button("Report", systemImage: "flag") { commentToReport = comment }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.subheadline.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)       // stays inside its button
                .foregroundStyle(WafferTheme.muted)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel("Options for \(comment.author)'s comment")
    }

    /// Name and time side by side, or stacked at accessibility text sizes (bug #86).
    private var nameLine: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 6))
    }

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var sendButton: some View {
        Button(action: send) {
            if typeSize.isAccessibilitySize {
                Label("Send", systemImage: "paperplane.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.vertical, 8)
                    .background(WafferTheme.red, in: .capsule)
            } else {
                Image(systemName: "paperplane.fill")
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(WafferTheme.red, in: .circle)
            }
        }
        .disabled(!canSend)
        .opacity(canSend ? 1 : 0.5)
        .accessibilityLabel("Send comment")
    }

    private func send() {
        // Live comments are read by everyone, so a customer without a name isn't "You" to others (BE-3).
        let author = firstName.split(separator: " ").first.map(String.init) ?? (Backend.isLive ? "Customer" : "You")
        if store.addComment(text, to: reelID, author: author) { text = "" }
    }
}

// MARK: - 2.4 Share

struct ShareReelSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    let reel: Reel

    @State private var copied = false

    /// In-app link that opens this reel (the waffer:// scheme is registered in Info.plist).
    private var link: String { "waffer://reel/\(reel.id.uuidString)" }

    /// At accessibility text sizes the options are listed one per row, so nothing is cut off.
    private var isLarge: Bool { typeSize.isAccessibilitySize }

    private var detents: Set<PresentationDetent> { isLarge ? [.large] : [.height(260)] }

    var body: some View {
        let layout = isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top))

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Share this deal")                                   // 1
                    .font(.title3.weight(.bold))
                    .foregroundStyle(WafferTheme.ink)

                // 2 Share options
                layout {
                    option("link", copied ? "Copied" : "Copy link") {
                        UIPasteboard.general.string = "\(reel.shareText)\n\(link)"
                        withAnimation { copied = true }
                    }
                    option("message", "Message") {
                        let body = "\(reel.shareText) \(link)"
                            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
                        if let url = URL(string: "sms:&body=\(body)") { openURL(url) }
                    }
                    ShareLink(item: reel.shareText) { optionLabel("camera", "Story") }
                        .frame(maxWidth: .infinity, alignment: isLarge ? .leading : .center)
                    ShareLink(item: "\(reel.shareText)\n\(link)") { optionLabel("ellipsis", "More") }
                        .frame(maxWidth: .infinity, alignment: isLarge ? .leading : .center)
                }

                // 3 Cancel
                Button("Cancel") { dismiss() }
                    .buttonStyle(.wafferSecondary)
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        .sensoryFeedback(.success, trigger: copied)
    }

    private func option(_ symbol: String, _ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) { optionLabel(symbol, title) }
            .frame(maxWidth: .infinity, alignment: isLarge ? .leading : .center)
    }

    @ViewBuilder
    private func optionLabel(_ symbol: String, _ title: LocalizedStringKey) -> some View {
        let icon = Image(systemName: symbol)
            .font(.title3)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)       // the round icon keeps its size
            .foregroundStyle(WafferTheme.ink)
            .frame(width: 58, height: 58)
            .background(WafferTheme.beige, in: .circle)
        if isLarge {
            HStack(spacing: 14) {
                icon
                Text(title).font(.body).foregroundStyle(WafferTheme.ink)
            }
        } else {
            VStack(spacing: 8) {
                icon
                Text(title).font(.caption).foregroundStyle(WafferTheme.ink)
            }
        }
    }
}

// MARK: - 2.5 Report Reel and 2.6 Report Sent

/// Reports a reel, or one comment on it when `comment` is set.
struct ReportReelSheet: View {
    @Environment(ModerationStore.self) private var moderation
    @Environment(\.dismiss) private var dismiss
    let reel: Reel
    var comment: ReelComment?

    @State private var reason: ReportReason?
    @State private var details = ""
    @State private var showingSent = false

    private var reasons: [ReportReason] { comment == nil ? ReportReason.forReels : ReportReason.forComments }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1 Close
                HStack {
                    Text(comment == nil ? "Report this reel" : "Report this comment").font(.title3.weight(.bold))
                    Spacer()
                    Button("Close") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(WafferTheme.red)
                }
                // 2 Explanation
                Text("Tell us what's wrong. Reports are anonymous and reviewed by the Waffer team within 24 hours.")
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)

                if let comment {
                    Text("“\(comment.text)”")
                        .font(.subheadline)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                }

                // 3 Reason options – one must be chosen
                VStack(spacing: 0) {
                    ForEach(Array(reasons.enumerated()), id: \.element) { index, option in
                        Button { reason = option } label: {
                            HStack {
                                Text(LocalizedStringKey(option.rawValue))
                                    .font(.subheadline.weight(reason == option ? .semibold : .regular))
                                    .foregroundStyle(WafferTheme.ink)
                                Spacer()
                                ZStack {
                                    Circle().stroke(reason == option ? WafferTheme.red : WafferTheme.muted.opacity(0.5), lineWidth: 1.5)
                                    if reason == option { Circle().fill(WafferTheme.red).padding(5) }
                                }
                                .frame(width: 22, height: 22)
                            }
                            .padding(14)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(reason == option ? .isSelected : [])
                        if index < reasons.count - 1 { Divider() }
                    }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

                // 4 Details
                VStack(alignment: .leading, spacing: 6) {
                    Text(reason == .other ? "Details (required for Other)" : "Details (optional)")
                        .font(.subheadline.weight(.semibold))
                    TextField(comment == nil ? "e.g. Price in the video is BD 2, menu says BD 3" : "Tell us more",
                              text: $details, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                }

                // 5 Submit
                Button("Submit report") {
                    guard let reason else { return }
                    moderation.submitReport(reason: reason, details: details, about: reel, comment: comment)
                    showingSent = true
                }
                .buttonStyle(.wafferPrimary)
                .disabled(!canSubmit)
            }
            .padding(20)
            .foregroundStyle(WafferTheme.ink)          // readable on the cream sheet in dark mode
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        // 2.6 Report Sent
        .alert("Report sent", isPresented: $showingSent) {
            Button("OK") { dismiss() }
        } message: {
            // Two whole sentences, so each one can be translated.
            Text(comment == nil
                 ? "Thanks for letting us know. Our team will review this reel and hide it if it breaks Waffer's rules."
                 : "Thanks for letting us know. Our team will review this comment and hide it if it breaks Waffer's rules.")
        }
    }

    private var canSubmit: Bool {
        guard let reason else { return false }
        return reason != .other || !details.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

// MARK: - Saved reels (Profile, S.5)

struct SavedReelsView: View {
    @Environment(ReelStore.self) private var store
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(AppRouter.self) private var router

    var body: some View {
        ScrollView {
            if store.savedReels.isEmpty {
                ContentUnavailableView("No saved reels", systemImage: "bookmark",
                                       description: Text("Tap Save on a reel to keep it here."))
                    .padding(.top, 60)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(store.savedReels) { reel in
                        ZStack(alignment: .topTrailing) {
                            // Tap plays the reel (S.5, element 2)
                            Button { router.push(.savedReel(reel.id)) } label: {
                                ZStack(alignment: .bottomLeading) {
                                    ReelThumbnail(reel: reel).allowsHitTesting(false)
                                    LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                                        .clipShape(.rect(cornerRadius: 14))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(reel.business.name).font(.caption.weight(.bold))
                                        Text(discovery.offerEnded(for: reel) ? "Offer ended" : reel.offerChip).font(.caption2)
                                    }
                                    .foregroundStyle(.white)
                                    .padding(10)
                                }
                                .aspectRatio(9 / 16, contentMode: .fit)
                                .contentShape(.rect(cornerRadius: 14))   // a wide picture stays inside the tile
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Plays the reel")

                            // Visible remove button, so it isn't only in the long-press menu
                            Button {
                                withAnimation { store.toggleSave(reel) }
                            } label: {
                                Image(systemName: "bookmark.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    // The circle grows with the icon, so it stays visible on a white picture.
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .frame(minWidth: 36, minHeight: 36)
                                    .background(.black.opacity(0.55), in: .circle)
                                    .padding(6)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                            .accessibilityLabel("Remove \(reel.business.name) reel from saved")
                        }
                        // On the whole tile. While it was on the play button, a tap on the bookmark played the reel on an iPad.
                        .contextMenu {
                            Button("Remove from saved", systemImage: "bookmark.slash") { store.toggleSave(reel) }
                        }
                    }
                }
                .padding(16)
            }
        }
        .wafferScreen("Saved reels")
    }
}

/// The reel's photo or video frame, or its artwork when it has no media.
/// Used by Saved reels and by Profile.
struct ReelThumbnail: View {
    let reel: Reel

    var body: some View {
        if let data = reel.imageData, let image = UIImage(data: data) {
            Color.black
                .overlay { Image(uiImage: image).resizable().scaledToFill() }
                .clipShape(.rect(cornerRadius: 14))
        } else {
            ArtworkView(symbol: reel.symbol, cornerRadius: 14)
                .overlay { if let photo = reel.photoURL { RemotePhoto(url: photo, width: 400) } }
                .clipShape(.rect(cornerRadius: 14))
        }
    }
}

/// Plays the saved reels full screen, starting at the one tapped in Saved reels.
struct SavedReelPlayerView: View {
    @Environment(ReelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// Taken when the screen opens, so un-saving a reel here doesn't pull it away mid-view.
    @State private var reelIDs: [UUID] = []
    @State private var currentID: UUID?

    init(startAt id: UUID) {
        _currentID = State(initialValue: id)
    }

    private var reels: [Reel] { reelIDs.compactMap { store.reel(id: $0) }.filter { !$0.isHidden } }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()

            if !reelIDs.isEmpty {
                ReelPager(reels: reels, currentID: $currentID)
                    .ignoresSafeArea(edges: .top)
            }

            Button { dismiss() } label: {
                Image(systemName: "chevron.backward")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)   // or a tap beside the arrow pauses the video
                    .shadow(color: .black.opacity(0.4), radius: 4)
            }
            .accessibilityLabel("Back")
            .padding(.leading, 8)
        }
        .toolbar(.hidden, for: .navigationBar)
        .reelsTabBarStyle()
        .onAppear {
            if reelIDs.isEmpty { reelIDs = store.savedReels.map(\.id) }
        }
    }
}

#Preview("Comments sheet") {
    // A fresh store, so the preview starts with the sample reels and comments.
    let store = ReelStore(defaults: UserDefaults(suiteName: "preview.comments.\(UUID().uuidString)")!)
    Color.black
        .sheet(isPresented: .constant(true)) {
            CommentsSheet(reelID: store.forYou[0].id)
        }
        .environment(store)
}
