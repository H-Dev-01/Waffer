//
//  PostSheets.swift
//  Waffer
//
//  F13 – Screen 13.5 Delete Post, and the Edit caption and Comments sheets
//  Figma: Overlay/Delete post (Merchant · Posts F13)
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import SwiftUI

// MARK: - 13.5 Delete post

struct DeletePostSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onConfirm: () -> Void

    @State private var height: CGFloat = 400

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "trash")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(WafferTheme.red)
                    .frame(width: 56, height: 56)
                    .background(WafferTheme.redSoft, in: .circle)
                    .accessibilityHidden(true)
                Text("Delete this post?")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(WafferTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                Text("It will be removed from your page and the For you feed. Its views, likes and comments will be lost. This can’t be undone.")
                    .wafferFont(.body)
                    .lineSpacing(3)
                    .foregroundStyle(WafferTheme.muted)
                Text("Only want it off the feed for now? Choose “Hide from feed” instead.")
                    .wafferFont(.caption)
                    .foregroundStyle(WafferTheme.ink)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                Button("Delete post") {
                    onConfirm()
                    dismiss()
                }
                .buttonStyle(.wafferPrimary)
                Button("Keep it") { dismiss() }
                    .buttonStyle(.wafferSecondary)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.top, 29)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
        .presentationBackground(WafferTheme.cream)
    }
}

// MARK: - Edit caption

struct EditCaptionSheet: View {
    @Environment(MerchantPostStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let post: MerchantPost

    @State private var caption: String
    @FocusState private var editing: Bool

    init(post: MerchantPost) {
        self.post = post
        _caption = State(initialValue: post.caption)
    }

    var body: some View {
        let error = MerchantPost.captionError(caption)
        let count = caption.trimmingCharacters(in: .whitespacesAndNewlines).count   // what is saved
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Edit caption")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(WafferTheme.ink)
                    .accessibilityAddTraits(.isHeader)
                MerchantFieldBox(hasError: error != nil) {
                    TextField("Caption", text: $caption, axis: .vertical)
                        .lineLimit(2...6)
                        .focused($editing)
                }
                HStack(alignment: .firstTextBaseline) {
                    if let error { ErrorText(error) }
                    Spacer()
                    Text("\(count)/\(MerchantPost.captionLimit)")
                        .wafferFont(.caption)
                        .foregroundStyle(WafferTheme.muted)
                        .accessibilityLabel("\(count) of \(MerchantPost.captionLimit) characters")
                }
                Button("Save caption") {
                    if store.setCaption(caption, postID: post.id) { dismiss() }
                }
                .buttonStyle(.wafferPrimary)
                .disabled(error != nil)
                Button("Cancel") { dismiss() }
                    .buttonStyle(.wafferSecondary)
            }
            .padding(20)
            .padding(.top, 10)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onAppear { editing = true }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }
}

// MARK: - Comments

/// What customers wrote on the reel, newest first. The seller reads them here.
struct PostCommentsSheet: View {
    @Environment(MerchantPostStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var avatarSize: CGFloat = 34

    let post: MerchantPost             // as it was when the sheet opened, so new comments stay marked
    let comments: [ReelComment]

    @State private var readAt: Date

    init(post: MerchantPost, comments: [ReelComment]) {
        self.post = post
        self.comments = comments
        _readAt = State(initialValue: post.commentsReadAt)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comments")
                .font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if comments.isEmpty {
                        Text("No comments yet.")
                            .font(.subheadline)
                            .foregroundStyle(WafferTheme.muted)
                            .padding(.vertical, 20)
                    }
                    ForEach(comments) { row($0) }
                }
            }
        }
        .padding(16)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(WafferTheme.ink)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
        .onAppear { store.markCommentsRead(postID: post.id) }
    }

    private func row(_ comment: ReelComment) -> some View {
        let nameLine = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 6))
        return HStack(alignment: .top, spacing: 10) {
            Text(String(comment.author.prefix(1)).uppercased())
                .font(.subheadline.weight(.bold))
                .frame(width: avatarSize, height: avatarSize)
                .background(WafferTheme.beige, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                nameLine {
                    Text(comment.author).font(.caption.weight(.bold))
                    Text(comment.date.formatted(.relative(presentation: .named)))
                        .font(.caption2).foregroundStyle(WafferTheme.muted)
                    if comment.date > readAt {
                        Text("New")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WafferTheme.red)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 1)
                            .background(WafferTheme.redSoft, in: .capsule)
                    }
                }
                Text(comment.text).font(.subheadline)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
