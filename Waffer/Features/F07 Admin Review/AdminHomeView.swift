//
//  AdminHomeView.swift
//  Waffer
//
//  F07 – Screen 7.1 Admin Home, and the admin console's navigation
//  Figma: AdminHome_Hasan_202305766
//  Developer: Hasan Abbas (202305766) · Tester: Abbas Naser (202300580)
//

import SwiftUI

enum AdminRoute: Hashable {
    case listings                 // 7.2
    case listingReview(UUID)      // 7.3
    case reports                  // 7.4
    case reportDetail(UUID)       // 7.5
    // F12 – business applications (Hussain Mohammed)
    case applications             // 12.6
    case applicationReview(UUID)  // 12.7
}

/// The admin console: one navigation stack, no tab bar.
struct AdminRootView: View {
    @Environment(ModerationStore.self) private var moderation
    @Environment(ReelStore.self) private var reels
    @State private var path: [AdminRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            AdminHomeView()
                .navigationDestination(for: AdminRoute.self) { route in
                    switch route {
                    case .listings: PendingListingsView()
                    case .listingReview(let id): ListingReviewView(listingID: id)
                    case .reports: ReportsQueueView()
                    case .reportDetail(let id): ReportDetailView(caseID: id)
                    // F12
                    case .applications: BusinessApplicationsView()
                    case .applicationReview(let id): ApplicationReviewView(applicationID: id)
                    }
                }
        }
        .tint(WafferTheme.red)
        .task { await moderation.follow() }      // live reports and pending offers (BE-3)
        .alert("Upload didn't finish", isPresented: showsPublishProblem) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(reels.publishProblem ?? "")
        }
        .alert("Offer not approved", isPresented: showsDecisionProblem) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(moderation.decisionProblem ?? "")
        }
    }

    private var showsDecisionProblem: Binding<Bool> {
        Binding { moderation.decisionProblem != nil } set: { if !$0 { moderation.decisionProblem = nil } }
    }

    private var showsPublishProblem: Binding<Bool> {
        Binding { reels.publishProblem != nil } set: { if !$0 { reels.publishProblem = nil } }
    }
}

struct AdminHomeView: View {
    @Environment(ModerationStore.self) private var moderation
    @Environment(MerchantOfferStore.self) private var merchantOffers
    @Environment(ReelStore.self) private var reels
    @AppStorage("app.mode") private var mode: AppMode = .admin
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var confirmingSignOut = false

    /// At accessibility text sizes the side-by-side parts stack (see AdaptiveRow).
    private var isLarge: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 1 Title and sign out
                AdaptiveRow(spacing: 8, alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Waffer admin").font(.subheadline).foregroundStyle(WafferTheme.muted)
                        Text("Moderation").font(.wafferHeadline(30))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    // The screen title stops growing at the first accessibility size, so it fits on one line.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    if !isLarge { Spacer() }
                    Button("Sign out") { confirmingSignOut = true }
                        .fontWeight(.semibold)
                        .foregroundStyle(WafferTheme.red)
                }

                // 2 Work counters
                AdaptiveRow(spacing: 12) {
                    NavigationLink(value: AdminRoute.listings) {
                        counter(pendingCount, "Pending listings", background: WafferTheme.goldSoft)
                    }
                    NavigationLink(value: AdminRoute.reports) {
                        counter(moderation.openCases.count, "Open reports", background: WafferTheme.redSoft)
                    }
                }
                .buttonStyle(.plain)

                // F12: business applications waiting for a decision (Hussain Mohammed)
                ApplicationsBanner()

                // Reels whose video or photo isn't uploaded yet (BE-3)
                if !reels.pendingMedia.isEmpty {
                    Text("Unfinished uploads").sectionLabel().padding(.top, 4)
                    ForEach(reels.pendingMedia) { uploadRow($0) }
                }

                // 3 Recent actions
                Text("Recent actions").sectionLabel().padding(.top, 4)
                if moderation.actions.isEmpty {
                    Text("Decisions you make appear here.")
                        .font(.subheadline).foregroundStyle(WafferTheme.muted)
                } else {
                    VStack(spacing: 0) {
                        let recent = Array(moderation.actions.prefix(6))
                        ForEach(Array(recent.enumerated()), id: \.element.id) { index, action in
                            actionRow(action)
                            if index < recent.count - 1 { Divider() }
                        }
                    }
                    .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                }

                // 4–5 Shortcuts
                AdaptiveRow(spacing: 12) {
                    NavigationLink("Listings", value: AdminRoute.listings)
                        .buttonStyle(.wafferPrimary)
                    NavigationLink("Reports", value: AdminRoute.reports)
                        .buttonStyle(.wafferSecondary)
                }
                .padding(.top, 4)
            }
            .padding(16)
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Sign out of the admin console?", isPresented: $confirmingSignOut, titleVisibility: .visible) {
            Button("Sign out", role: .destructive) { withAnimation { mode = .customer } }
        }
    }

    private var pendingCount: Int {
        ListingQueue.all(merchantOffers: merchantOffers, moderation: moderation).count
    }

    private func counter(_ value: Int, _ label: String, background: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(value)").font(.wafferNumber(36, weight: .bold)).contentTransition(.numericText())
            HStack {
                Text(label).font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(WafferTheme.muted)
            }
        }
        .foregroundStyle(WafferTheme.ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .accessibilityElement(children: .combine)
    }

    private func uploadRow(_ media: PendingReelMedia) -> some View {
        AdaptiveRow(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(media.title).font(.subheadline.weight(.semibold)).lineLimit(isLarge ? nil : 2)
                Text("\(media.businessName) · \(media.isVideo ? "Video" : "Photo")")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            .accessibilityElement(children: .combine)
            if !isLarge { Spacer(minLength: 8) }
            if reels.isUploading(media) {
                ProgressView("Uploading…").font(.caption)
            } else {
                Button("Try again") { reels.uploadMedia(media) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
                    .frame(minHeight: 44)
                    .accessibilityHint("Uploads the \(media.isVideo ? "video" : "photo") for this reel")
            }
        }
        .wafferCard(padding: 12)
    }

    private func actionRow(_ action: AdminAction) -> some View {
        AdaptiveRow(spacing: 12) {
            if !isLarge {
                ArtworkView(symbol: action.symbol, cornerRadius: 10).frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(action.title).font(.subheadline.weight(.semibold)).lineLimit(isLarge ? nil : 2)
                Text("\(action.business) · \(action.date.formatted(.relative(presentation: .named)))")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            if !isLarge { Spacer(minLength: 8) }
            AdminActionBadge(kind: action.kind)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .accessibilityElement(children: .combine)
    }
}

struct AdminActionBadge: View {
    let kind: AdminAction.Kind

    var body: some View {
        switch kind {
        case .approved: Pill(text: "Live", foreground: WafferTheme.green, background: WafferTheme.greenSoft)
        case .rejected: Pill(text: "Rejected", foreground: WafferTheme.red, background: WafferTheme.redSoft)
        case .hidden: Pill(text: "Hidden", foreground: WafferTheme.muted, background: WafferTheme.beige)
        case .warned: Pill(text: "Warned", foreground: WafferTheme.gold, background: WafferTheme.goldSoft)
        case .dismissed: Pill(text: "Dismissed", foreground: WafferTheme.muted, background: WafferTheme.beige)
        }
    }
}

#Preview {
    AdminRootView()
        .environment(ModerationStore())
        .environment(MerchantOfferStore())
        .environment(DiscoveryStore())
        .environment(ReelStore())
        .environment(BusinessAccountStore())
}

/// A row that sits side by side, and stacks (leading-aligned) at accessibility
/// text sizes so no word is split across lines. Used by the F07 screens.
struct AdaptiveRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    var spacing: CGFloat = 12
    var alignment: VerticalAlignment = .center
    @ViewBuilder var content: Content

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}
