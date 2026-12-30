//
//  ReportViews.swift
//  Waffer
//
//  F07 – Screens 7.4 Reports Queue and 7.5 Report Detail
//  Figma: ReportsQueue_Hasan_202305766, ReportDetail_Hasan_202305766
//  Developer: Hasan Abbas (202305766) · Tester: Abbas Naser (202300580)
//

import SwiftUI

// MARK: - 7.4 Reports Queue

struct ReportsQueueView: View {
    @Environment(ModerationStore.self) private var moderation
    @Environment(\.dynamicTypeSize) private var typeSize

    enum Segment: Hashable { case open, resolved }
    @State private var segment: Segment = .open

    private var cases: [ReportCase] { segment == .open ? moderation.openCases : moderation.resolvedCases }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // 2 Open / Resolved
                Picker("Reports", selection: $segment) {
                    Text("Open (\(moderation.openCases.count))").tag(Segment.open)
                    Text("Resolved").tag(Segment.resolved)
                }
                .pickerStyle(.segmented)

                // 3–4 Report rows with counts
                if cases.isEmpty {
                    ContentUnavailableView(segment == .open ? "No open reports" : "Nothing resolved yet",
                                           systemImage: segment == .open ? "checkmark.shield" : "tray",
                                           description: Text(segment == .open
                                                             ? "Reports from customers will appear here."
                                                             : "Reports you handle move here."))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(cases.enumerated()), id: \.element.id) { index, item in
                            NavigationLink(value: AdminRoute.reportDetail(item.id)) { row(item) }
                                .buttonStyle(.plain)
                            if index < cases.count - 1 { Divider() }
                        }
                    }
                    .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                }

                Text("Repeated reports on the same reel, offer or comment are grouped together.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
            }
            .padding(16)
        }
        .wafferScreen("Reports")
        .animation(.snappy, value: segment)
    }

    private func row(_ item: ReportCase) -> some View {
        AdaptiveRow(spacing: 12) {
            ArtworkView(symbol: item.symbol, cornerRadius: 10).frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(item.kindLabel) · \(item.title)")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                    .lineLimit(typeSize.isAccessibilitySize ? 4 : 1)
                Text([item.isOpen ? item.topReason?.shortTitle : item.resolution?.title, item.business.name]
                        .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(WafferTheme.muted)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            }
            Spacer(minLength: 8)
            let count = item.reports.count
            Pill(text: "\(count) report\(count == 1 ? "" : "s")",
                 foreground: count >= 3 ? WafferTheme.red : WafferTheme.gold,
                 background: count >= 3 ? WafferTheme.redSoft : WafferTheme.goldSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 7.5 Report Detail

struct ReportDetailView: View {
    @Environment(ModerationStore.self) private var moderation
    @Environment(ReelStore.self) private var reels
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(\.dynamicTypeSize) private var typeSize

    let caseID: UUID

    @State private var confirmingHide = false

    var body: some View {
        Group {
            if let item = moderation.reportCase(id: caseID) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        preview(item)                // 2
                        reasons(item)                // 3
                        if item.isOpen {
                            actions(item)            // 4–6
                        }
                        if let resolution = item.resolution {
                            confirmation(item, resolution)   // 7
                        }
                    }
                    .padding(16)
                }
                .animation(.default, value: item.resolution)
                .confirmationDialog("Hide this \(item.kindLabel.lowercased())?", isPresented: $confirmingHide,
                                    titleVisibility: .visible) {
                    Button("Hide from customers", role: .destructive) { resolve(item, .hidden) }
                } message: {
                    Text("Customers will no longer see it.")
                }
            } else {
                ContentUnavailableView("Report not found", systemImage: "flag")
            }
        }
        .wafferScreen("Report")
    }

    // MARK: Sections

    private func preview(_ item: ReportCase) -> some View {
        let label = "Reported \(item.kindLabel.lowercased()) · \(item.business.name)"
        return Group {
            if typeSize.isAccessibilitySize {
                // At accessibility sizes both texts go under the picture, so they can't overlap.
                VStack(alignment: .leading, spacing: 8) {
                    ArtworkView(symbol: item.symbol, cornerRadius: WafferTheme.cornerRadius, symbolScale: 0.3)
                        .frame(height: 200)
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WafferTheme.muted)
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(WafferTheme.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ZStack(alignment: .topLeading) {
                    ArtworkView(symbol: item.symbol, cornerRadius: WafferTheme.cornerRadius, symbolScale: 0.3)
                        .frame(height: 200)
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.6), in: .capsule)
                        .padding(12)
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
                .frame(height: 200)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func reasons(_ item: ReportCase) -> some View {
        let grouped = item.groupedReasons
        return VStack(spacing: 0) {
            ForEach(Array(grouped.enumerated()), id: \.offset) { index, entry in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(entry.reason.shortTitle).font(.subheadline.weight(.semibold))
                        Text(entry.note.map { "“\($0)”" } ?? "No note added")
                            .font(.caption).foregroundStyle(WafferTheme.muted)
                    }
                    Spacer()
                    Text("\(entry.count)")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .frame(minWidth: 28, minHeight: 28)   // grows with the text size
                        .background(WafferTheme.beige, in: .capsule)
                        .accessibilityLabel(entry.count == 1 ? "1 report" : "\(entry.count) reports")
                }
                .padding(12)
                if index < grouped.count - 1 { Divider() }
            }
        }
        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
    }

    private func actions(_ item: ReportCase) -> some View {
        // Stacked at accessibility text sizes so "Dismiss", "Warn" and "Hide" aren't split mid-word.
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10))
                                                  : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            Button("Dismiss") { resolve(item, .dismissed) }      // 4
                .buttonStyle(.wafferSecondary)
            if item.canWarnBusiness {
                Button { resolve(item, .warned) } label: {       // 5
                    // Frame and background on the label, so the whole box can be tapped.
                    Text("Warn")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(WafferTheme.ink)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(WafferTheme.card, in: .rect(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
                        .contentShape(.rect(cornerRadius: 14))
                }
            }
            Button("Hide") { confirmingHide = true }             // 6
                .buttonStyle(.wafferPrimary)
        }
    }

    private func confirmation(_ item: ReportCase, _ resolution: ReportResolution) -> some View {
        let kind = item.kindLabel
        let text = switch resolution {
        case .hidden: "\(kind) hidden and the report moved to Resolved."
        case .warned: "Warning recorded for \(item.business.name). The report moved to Resolved."
        case .dismissed: "Report dismissed with no change. It moved to Resolved."
        }
        return Label(text, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(WafferTheme.green)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WafferTheme.greenSoft, in: .rect(cornerRadius: 12))
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: Actions

    private func resolve(_ item: ReportCase, _ resolution: ReportResolution) {
        if resolution == .hidden {
            switch item.target {
            case .reel(let id): reels.setHidden(true, reelID: id, byStaff: true)
            case .offer(let id):
                discovery.hide(offerID: id)
                // The offer's reel shows the same offer, so it leaves Reels too.
                for reel in reels.reels where reel.offerID == id {
                    reels.setHidden(true, reelID: reel.id, byStaff: true)
                }
            case .comment(let id, let reelID): reels.hideComment(id, on: reelID)
            }
        }
        withAnimation { moderation.resolve(caseID: item.id, with: resolution) }
    }
}
