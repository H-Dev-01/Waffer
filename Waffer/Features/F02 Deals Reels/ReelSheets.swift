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

    let reelID: UUID

    @State private var text = ""
    @FocusState private var composing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comments").font(.title3.weight(.bold))        // 1

            // 2 Comment list, newest first
            let comments = store.reel(id: reelID)?.comments ?? []
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if comments.isEmpty {
                        Text("No comments yet. Be the first to say something nice.")
                            .font(.subheadline)
                            .foregroundStyle(WafferTheme.muted)
                            .padding(.vertical, 20)
                    }
                    ForEach(comments) { comment in
                        HStack(alignment: .top, spacing: 10) {
                            Text(String(comment.author.prefix(1)).uppercased())
                                .font(.subheadline.weight(.bold))
                                .frame(width: 34, height: 34)
                                .background(WafferTheme.beige, in: .circle)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(comment.author).font(.caption.weight(.bold))
                                    Text(comment.date.formatted(.relative(presentation: .named)))
                                        .font(.caption2).foregroundStyle(WafferTheme.muted)
                                }
                                Text(comment.text).font(.subheadline)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }

            // 3–4 Comment field and send
            HStack(spacing: 10) {
                TextField("Add a comment…", text: $text, axis: .vertical)
                    .lineLimit(1...3)
                    .focused($composing)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(WafferTheme.beige, in: .rect(cornerRadius: 14))
                Button(action: send) {
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(WafferTheme.red, in: .circle)
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
                .accessibilityLabel("Send comment")
            }
        }
        .padding(16)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }

    private func send() {
        let author = firstName.split(separator: " ").first.map(String.init) ?? "You"
        if store.addComment(text, to: reelID, author: author) { text = "" }
    }
}

// MARK: - 2.4 Share

struct ShareReelSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let reel: Reel

    @State private var copied = false

    /// In-app link that opens this reel (handled by the app's URL scheme once it is registered).
    private var link: String { "waffer://reel/\(reel.id.uuidString)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Share this deal").font(.title3.weight(.bold))      // 1

            // 2 Share options
            HStack(alignment: .top) {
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
                    .frame(maxWidth: .infinity)
                ShareLink(item: "\(reel.shareText)\n\(link)") { optionLabel("ellipsis", "More") }
                    .frame(maxWidth: .infinity)
            }

            // 3 Cancel
            Button("Cancel") { dismiss() }
                .buttonStyle(.wafferSecondary)
        }
        .padding(20)
        .presentationDetents([.height(260)])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        .sensoryFeedback(.success, trigger: copied)
    }

    private func option(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { optionLabel(symbol, title) }
            .frame(maxWidth: .infinity)
    }

    private func optionLabel(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(WafferTheme.ink)
                .frame(width: 58, height: 58)
                .background(WafferTheme.beige, in: .circle)
            Text(title).font(.caption).foregroundStyle(WafferTheme.ink)
        }
    }
}

// MARK: - 2.5 Report Reel and 2.6 Report Sent

struct ReportReelSheet: View {
    @Environment(ModerationStore.self) private var moderation
    @Environment(\.dismiss) private var dismiss
    let reel: Reel

    @State private var reason: ReportReason?
    @State private var details = ""
    @State private var showingSent = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1 Close
                HStack {
                    Text("Report this reel").font(.title3.weight(.bold))
                    Spacer()
                    Button("Close") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(WafferTheme.red)
                }
                // 2 Explanation
                Text("Tell us what's wrong. Reports are anonymous and reviewed by the Waffer team within 24 hours.")
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)

                // 3 Reason options – one must be chosen
                VStack(spacing: 0) {
                    ForEach(Array(ReportReason.allCases.enumerated()), id: \.element) { index, option in
                        Button { reason = option } label: {
                            HStack {
                                Text(option.rawValue)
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
                        if index < ReportReason.allCases.count - 1 { Divider() }
                    }
                }
                .background(.white, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

                // 4 Details
                VStack(alignment: .leading, spacing: 6) {
                    Text(reason == .other ? "Details (required for Other)" : "Details (optional)")
                        .font(.subheadline.weight(.semibold))
                    TextField("e.g. Price in the video is BD 2, menu says BD 3", text: $details, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12)
                        .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                }

                // 5 Submit
                Button("Submit report") {
                    guard let reason else { return }
                    moderation.submitReport(reason: reason, details: details, about: reel)
                    showingSent = true
                }
                .buttonStyle(.wafferPrimary)
                .disabled(!canSubmit)
            }
            .padding(20)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        // 2.6 Report Sent
        .alert("Report sent", isPresented: $showingSent) {
            Button("OK") { dismiss() }
        } message: {
            Text("Thanks for letting us know. Our team will review this reel and hide it if it breaks Waffer's rules.")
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
                        Button { router.push(.business(reel.business)) } label: {
                            ZStack(alignment: .bottomLeading) {
                                ArtworkView(symbol: reel.symbol, cornerRadius: 14)
                                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                                    .clipShape(.rect(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(reel.business.name).font(.caption.weight(.bold))
                                    Text(reel.offerChip).font(.caption2)
                                }
                                .foregroundStyle(.white)
                                .padding(10)
                            }
                            .aspectRatio(9 / 16, contentMode: .fit)
                        }
                        .buttonStyle(.plain)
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
