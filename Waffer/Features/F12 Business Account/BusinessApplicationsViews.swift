//
//  BusinessApplicationsViews.swift
//  Waffer
//
//  F12 (admin side) – Business applications (New / Approved / Declined),
//  Review application and Decline application.
//  Figma: BusinessApplications, ApplicationReview, Overlay/Decline application,
//         ApplicationsApproved, ApplicationsDeclined, Applications banner
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

/// "3 · Business applications · New" on Admin Home.
struct ApplicationsBanner: View {
    @Environment(BusinessAccountStore.self) private var business

    var body: some View {
        NavigationLink(value: AdminRoute.applications) {
            AdaptiveStack(spacing: 12) { isStacked in
                Text("\(business.pendingCount)")
                    .wafferNumberFont(28, weight: .bold)
                    .contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Business applications").font(.subheadline.weight(.semibold))
                    Text(business.pendingCount == 0 ? "No sellers waiting" : "New sellers waiting for approval")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                }
                if !isStacked { Spacer() }
                if business.pendingCount > 0 {
                    Pill(text: "New", foreground: WafferTheme.goldDark, background: WafferTheme.goldSoft)
                }
                if !isStacked {
                    Image(systemName: "chevron.forward").font(.caption.weight(.bold)).accessibilityHidden(true)
                }
            }
            .foregroundStyle(WafferTheme.ink)
            .wafferCard()
        }
        .buttonStyle(.plain)
    }
}

// MARK: - List

struct BusinessApplicationsView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Environment(ModerationStore.self) private var moderation

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverIsOn

    @State private var tab: ApplicationStatus = .pending
    @State private var toast: Toast?

    struct Toast: Equatable {
        let applicationID: UUID
        let approved: Bool
        let businessName: String
    }

    var body: some View {
        let list = business.applications(with: tab)
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Wraps onto the next line at large text sizes.
                FlowStack(spacing: 8) {
                    chip(.pending, title: "New (\(business.pendingCount))")
                    chip(.approved, title: "Approved")
                    chip(.declined, title: "Declined")
                }
                Text(tab == .pending ? "Oldest first. Sellers can't take orders until you approve them."
                                     : "Most recent decisions first.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)

                if list.isEmpty {
                    ContentUnavailableView(tab == .pending ? "No new applications" : "Nothing here yet",
                                           systemImage: "storefront",
                                           description: Text(tab == .pending ? "New sellers appear here when they apply."
                                                                             : "Applications you decide appear here."))
                        .padding(.top, 40)
                } else {
                    VStack(spacing: 0) {
                        ForEach(list) { application in
                            NavigationLink(value: AdminRoute.applicationReview(application.id)) {
                                ApplicationRow(application: application)
                            }
                            .buttonStyle(.plain)
                            if application.id != list.last?.id { Divider().padding(.leading, 72) }
                        }
                    }
                    .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                    .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                }
            }
            .padding(16)
            .animation(.default, value: list)
        }
        .wafferScreen("Business applications")
        .overlay(alignment: .bottom) {
            if let toast {
                decisionToast(toast)
                    .padding(16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .businessApplicationDecided)) { note in
            guard let info = note.object as? Toast else { return }
            withAnimation { toast = info }
            VoiceOver.say("\(info.businessName) \(info.approved ? "approved" : "declined"). Undo is at the bottom of the screen.")
            // VoiceOver needs longer to reach Undo than a tap does.
            let seconds = voiceOverIsOn ? 20 : 5
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                withAnimation { if toast == info { toast = nil } }
            }
        }
    }

    private func chip(_ status: ApplicationStatus, title: String) -> some View {
        Button { withAnimation(.snappy) { tab = status } } label: {
            Text(title)
                .font(.subheadline.weight(tab == status ? .semibold : .regular))
                .foregroundStyle(tab == status ? Color.white : WafferTheme.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(tab == status ? WafferTheme.red : WafferTheme.beige, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tab == status ? .isSelected : [])
    }

    private func decisionToast(_ toast: Toast) -> some View {
        AdaptiveStack(spacing: 12) { isStacked in
            Image(systemName: toast.approved ? "checkmark" : "xmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(toast.approved ? WafferTheme.green : WafferTheme.red, in: .circle)
                .decorativeIcon()
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.approved ? "Application approved" : "Application declined")
                    .font(.subheadline.weight(.semibold))
                Text(toast.approved ? "\(toast.businessName) can start selling" : "\(toast.businessName) was sent your reason")
                    .font(.caption).opacity(0.8)
            }
            if !isStacked { Spacer() }
            Button("Undo") {
                business.undoDecision(id: toast.applicationID)
                moderation.log(.dismissed, title: "Undid decision · \(toast.businessName)",
                               business: toast.businessName, symbol: "arrow.uturn.backward")
                withAnimation { self.toast = nil; tab = .pending }
            }
            .font(.subheadline.weight(.bold))
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WafferTheme.night, in: .rect(cornerRadius: 14))
    }
}

extension Notification.Name {
    /// Posted by Review application so the list can show the decision toast with Undo.
    static let businessApplicationDecided = Notification.Name("waffer.businessApplicationDecided")
}

private struct ApplicationRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let application: BusinessApplication

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(symbol: application.symbol, cornerRadius: 22, symbolScale: 0.45)
                .frame(width: 44, height: 44).clipShape(.circle)
            VStack(alignment: .leading, spacing: 3) {
                AdaptiveStack(spacing: 6) { _ in
                    Text(application.businessName).font(.subheadline.weight(.semibold))
                    PlanPill(plan: application.plan)
                }
                Text("\(application.ownerName) · \(application.category.rawValue) · \(application.area.name)")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                Text(statusLine).font(.caption).foregroundStyle(statusColor)
            }
            Spacer(minLength: 6)
            Image(systemName: "chevron.forward").font(.caption.weight(.bold)).accessibilityHidden(true)
        }
        .foregroundStyle(WafferTheme.ink)
        .padding(12)
        .contentShape(.rect)
    }

    private var statusLine: String {
        switch application.status {
        case .pending: "Applied \(application.submittedAt.formatted(.relative(presentation: .named)))"
        case .approved: "Approved \((application.decidedAt ?? .now).formatted(.relative(presentation: .named)))"
        case .declined: "Declined · \(application.declineReason?.rawValue ?? "")"
        }
    }

    private var statusColor: Color {
        switch application.status {
        case .pending:
            Date.now.timeIntervalSince(application.submittedAt) < 3600 ? WafferTheme.goldDark : WafferTheme.muted
        case .approved: WafferTheme.green
        case .declined: WafferTheme.red
        }
    }
}

struct PlanPill: View {
    let plan: BusinessPlan

    var body: some View {
        switch plan {
        case .starter: Pill(text: "Starter", foreground: WafferTheme.ink, background: WafferTheme.beige)
        case .pro: Pill(text: "Pro", foreground: WafferTheme.redDark, background: WafferTheme.redSoft)
        case .premium: Pill(text: "Premium", foreground: WafferTheme.goldDark, background: WafferTheme.goldSoft)
        }
    }
}

// MARK: - Review

struct ApplicationReviewView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Environment(ModerationStore.self) private var moderation
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @Environment(\.dynamicTypeSize) private var typeSize

    let applicationID: UUID
    @State private var showingDecline = false

    var body: some View {
        Group {
            if let application = business.application(id: applicationID) {
                content(application)
            } else {
                ContentUnavailableView("Application not found", systemImage: "storefront")
            }
        }
        .wafferScreen("Review application")
    }

    private func content(_ application: BusinessApplication) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ArtworkView(symbol: application.symbol, cornerRadius: 26, symbolScale: 0.45)
                        .frame(width: 52, height: 52).clipShape(.circle)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(application.businessName).font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text("Applied \(application.submittedAt.formatted(.relative(presentation: .named))) · \(application.category.rawValue)")
                            .font(.caption).foregroundStyle(WafferTheme.muted)
                        AdaptiveStack(spacing: 6) { _ in
                            switch application.status {
                            case .pending: Pill(text: "New application", foreground: WafferTheme.goldDark, background: WafferTheme.goldSoft)
                            case .approved: Pill(text: "Approved", foreground: WafferTheme.green, background: WafferTheme.greenSoft)
                            case .declined: Pill(text: "Declined", foreground: WafferTheme.redDark, background: WafferTheme.redSoft)
                            }
                            PlanPill(plan: application.plan)
                        }
                    }
                    Spacer()
                }
                .wafferCard()

                section("Owner") {
                    DetailRow(label: "Name", value: application.ownerName)
                    AdaptiveStack(spacing: 6) { isStacked in
                        Text("Mobile").foregroundStyle(WafferTheme.muted)
                        if !isStacked { Spacer() }
                        Text(AccountValidation.formatMobile(application.mobile)).fontWeight(.semibold)
                        Pill(text: "Verified", foreground: WafferTheme.green, background: WafferTheme.greenSoft)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                    DetailRow(label: "Email", value: application.email)
                }
                section("Business") {
                    DetailRow(label: "Category", value: application.category.rawValue)
                    DetailRow(label: "Area", value: application.area.name)
                    DetailRow(label: "Orders", value: application.ordersText)
                    DetailRow(label: "Plan", value: application.plan.isFree
                              ? "Starter · Free · 2.5%"
                              : "\(application.plan.summary) · \(application.plan.commissionShort)")
                }
                section("Registration") {
                    DetailRow(label: "Sijili CR number", value: application.crNumber)
                    Button {
                        if let url = URL(string: "https://www.sijilat.bh") { openURL(url) }
                    } label: {
                        Label("Check the CR on Sijili", systemImage: "link")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WafferTheme.red)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text("Approve only if the CR is active and registered to the owner's name.")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if application.status == .declined, let reason = application.declineReason {
                    section("Decision") {
                        DetailRow(label: "Reason", value: reason.rawValue, valueColor: WafferTheme.red)
                        if let note = application.declineNote { DetailRow(label: "Note", value: note) }
                    }
                }
                // At the largest text sizes the buttons go at the end of the page, one under the
                // other, so the bar doesn't cover the details.
                if application.status == .pending, typeSize.isAccessibilitySize {
                    VStack(spacing: 12) { decisionButtons(application) }
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) {
            if application.status == .pending, !typeSize.isAccessibilitySize {
                HStack(spacing: 12) { decisionButtons(application) }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                    .background(.bar)
            }
        }
        .sheet(isPresented: $showingDecline) {
            DeclineApplicationSheet(businessName: application.businessName) { reason, note in
                decline(application, reason: reason, note: note)
            }
        }
    }

    @ViewBuilder private func decisionButtons(_ application: BusinessApplication) -> some View {
        Button("Decline") { showingDecline = true }
            .buttonStyle(OutlineButtonStyle())
        Button("Approve business") { approve(application) }
            .buttonStyle(.wafferPrimary)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).sectionLabel()
            VStack(spacing: 10) { content() }
                .font(.subheadline)
                .wafferCard()
        }
    }

    private func approve(_ application: BusinessApplication) {
        business.approve(id: application.id)
        moderation.log(.approved, title: "Approved business · \(application.businessName)",
                       business: application.businessName, symbol: application.symbol)
        finish(application, approved: true)
    }

    private func decline(_ application: BusinessApplication, reason: DeclineReason, note: String?) {
        business.decline(id: application.id, reason: reason, note: note)
        moderation.log(.rejected, title: "Declined business · \(reason.rawValue)",
                       business: application.businessName, symbol: application.symbol)
        finish(application, approved: false)
    }

    private func finish(_ application: BusinessApplication, approved: Bool) {
        dismiss()
        let toast = BusinessApplicationsView.Toast(applicationID: application.id, approved: approved,
                                                   businessName: application.businessName)
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            NotificationCenter.default.post(name: .businessApplicationDecided, object: toast)
        }
    }
}

private struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(WafferTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(WafferTheme.card, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

// MARK: - Decline

struct DeclineApplicationSheet: View {
    @Environment(\.dismiss) private var dismiss
    let businessName: String
    let onDecline: (DeclineReason, String?) -> Void

    @State private var reason: DeclineReason = .crMismatch
    @State private var note = ""
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Scrolls, so every reason and the Decline button can be reached at large text (QA on #70).
        ScrollView {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Decline \(businessName)?").font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Text("The seller sees your reason and can fix it and apply again.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
            }
            VStack(spacing: 0) {
                ForEach(DeclineReason.allCases) { option in
                    Button { reason = option } label: {
                        HStack {
                            Text(option.rawValue)
                                .font(.subheadline.weight(reason == option ? .semibold : .regular))
                                .foregroundStyle(WafferTheme.ink)
                            Spacer()
                            Image(systemName: reason == option ? "largecircle.fill.circle" : "circle")
                                .font(.title3)
                                .foregroundStyle(reason == option ? WafferTheme.red : WafferTheme.muted)
                                .accessibilityHidden(true)   // read as "Selected" (below)
                        }
                        .padding(14)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(reason == option ? .isSelected : [])
                    if option != DeclineReason.allCases.last { Divider() }
                }
            }
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

            VStack(alignment: .leading, spacing: 6) {
                Text("Note to the seller (optional)").font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)   // read as the field's name (below)
                TextField("Check the number on your Sijili certificate", text: $note, axis: .vertical)
                    .accessibilityLabel("Note to the seller, optional")
                    .lineLimit(1...3)
                    .padding(14)
                    .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
            }
            Button("Decline application") {
                dismiss()
                onDecline(reason, note)
            }
            .buttonStyle(.wafferPrimary)
            Button("Cancel") { dismiss() }.buttonStyle(.wafferSecondary)
        }
        .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(560), .large])
        .pageSizingAtLargeText(typeSize.isAccessibilitySize)
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }
}
