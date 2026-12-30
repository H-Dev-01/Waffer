//
//  BusinessStatusView.swift
//  Waffer
//
//  F12 – What an applicant sees after submitting: Application in review,
//  You're approved to sell, or Application not approved (fix and resubmit).
//  Figma: BusinessPending, BusinessApproved, BusinessDeclined
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

struct BusinessStatusView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Environment(MerchantRouter.self) private var merchantRouter
    @AppStorage("app.mode") private var mode: AppMode = .customer
    @Environment(\.openURL) private var openURL

    let application: BusinessApplication
    @State private var path: [AuthRoute] = []
    @State private var refreshNote: String?
    @State private var isRefreshing = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 18) {
                    switch application.status {
                    case .pending: pending
                    case .approved: approved
                    case .declined: declined
                    }
                }
                .padding(20)
                .padding(.top, 20)
            }
            .background(WafferTheme.cream.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .businessDetails: BusinessDetailsStepView(path: $path)
                case .businessPlan: ChoosePlanStepView(path: $path)
                default: EmptyView()
                }
            }
        }
        .tint(WafferTheme.red)
        .onChange(of: application.status) { path.removeAll() }
    }

    // MARK: Pending

    @ViewBuilder
    private var pending: some View {
        header(symbol: "clock", tint: WafferTheme.gold, background: WafferTheme.goldSoft, filled: false,
               title: "Application in review",
               message: "Thanks for joining Waffer. Our team checks every new business to keep buyers safe. This usually takes less than 24 hours.")

        VStack(alignment: .leading, spacing: 0) {
            timelineRow(state: .done, title: "Application submitted",
                        detail: application.submittedAt.formatted(.relative(presentation: .named)).capitalizedFirstLetter, isLast: false)
            timelineRow(state: .current, title: "Waffer review", detail: "In progress · we may call to confirm", isLast: false)
            timelineRow(state: .upcoming, title: "Start selling", detail: "You'll see the decision on this screen", isLast: true)
        }
        .wafferCard()

        summaryCard

        if let refreshNote {
            Text(refreshNote).font(.caption).foregroundStyle(WafferTheme.muted).transition(.opacity)
        }
        Button {
            refresh()
        } label: {
            if isRefreshing { ProgressView().tint(.white) } else { Text("Refresh status") }
        }
        .buttonStyle(.wafferPrimary)
        .accessibilityLabel(isRefreshing ? "Checking the status" : "Refresh status")
        .announces(refreshNote)
        Button("Sign out") { business.signOutApplicant() }
            .buttonStyle(.wafferSecondary)
    }

    // MARK: Approved

    @ViewBuilder
    private var approved: some View {
        header(symbol: "checkmark", tint: .white, background: WafferTheme.red, filled: true,
               title: "You're approved to sell",
               message: "Waffer approved \(application.businessName). Finish these steps to get your first order.")

        AdaptiveStack(spacing: 12) { isStacked in
            ArtworkView(symbol: application.symbol, cornerRadius: 22, symbolScale: 0.45)
                .frame(width: 44, height: 44).clipShape(.circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(application.businessName).font(.subheadline.weight(.semibold))
                Text("\(application.plan.title) plan · \(application.area.name)").font(.caption).foregroundStyle(WafferTheme.muted)
            }
            if !isStacked { Spacer() }
            Pill(text: "\(application.plan.title) active", foreground: WafferTheme.redDark, background: WafferTheme.redSoft)
        }
        .wafferCard(padding: 12)

        Text("Get ready for your first order").sectionLabel()
        VStack(spacing: 0) {
            checklistRow(number: nil, title: "Account created", detail: "Owner and business details saved")
            Divider()
            checklistRow(number: nil, title: "Business approved", detail: "Registered home business badge added")
            Divider()
            checklistRow(number: 2, title: "Set your pickup hours", detail: "So customers know when to collect",
                         action: "Set up") { openDashboard(tab: .orders, route: .pickupSettings) }
            Divider()
            checklistRow(number: 3, title: "Post your first offer", detail: "Offers go live after a quick review",
                         action: "Create") { openDashboard(tab: .offers, route: .offerForm(nil)) }
        }
        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

        Button("Go to my business dashboard") { openDashboard(tab: .offers, route: nil) }
            .buttonStyle(.wafferPrimary)
    }

    // MARK: Declined

    @ViewBuilder
    private var declined: some View {
        header(symbol: "xmark", tint: WafferTheme.red, background: WafferTheme.redSoft, filled: false,
               title: "Application not approved",
               message: "Waffer couldn't approve \(application.businessName) yet. You can fix the details below and send it again.")

        VStack(alignment: .leading, spacing: 6) {
            Text("Reason from Waffer").font(.caption.weight(.bold)).textCase(.uppercase).foregroundStyle(WafferTheme.redDark)
                .accessibilityAddTraits(.isHeader)
            if let reason = application.declineReason {
                Text(reason.applicantTitle).font(.subheadline.weight(.bold))
                Text(reason.applicantDetail(cr: application.crNumber)).font(.subheadline)
            }
            if let note = application.declineNote {
                Text("“\(note)”").font(.subheadline).italic().foregroundStyle(WafferTheme.ink.opacity(0.8))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WafferTheme.redSoft, in: .rect(cornerRadius: WafferTheme.cornerRadius))
        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.red.opacity(0.6)))

        Text("What happens next").sectionLabel()
        VStack(alignment: .leading, spacing: 12) {
            nextRow("Fix and resubmit", "Your other details and plan are saved")
            nextRow("We review again", "Usually within 24 hours")
            nextRow("No charges", "You only pay once you're approved")
        }
        .wafferCard()

        Button("Fix and resubmit") {
            business.beginResubmission(of: application)
            path.append(.businessDetails)
        }
        .buttonStyle(.wafferPrimary)
        Button("Contact Waffer support") {
            if let url = URL(string: "mailto:support@waffer.bh?subject=Business%20application%20-%20\(application.businessName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")") {
                openURL(url)
            }
        }
        .buttonStyle(.wafferSecondary)
        Button("Sign out") { business.signOutApplicant() }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(WafferTheme.red)
    }

    // MARK: Pieces

    private func header(symbol: String, tint: Color, background: Color, filled: Bool,
                        title: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .wafferNumberFont(28, weight: filled ? .semibold : .regular)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // stays inside its 72 pt circle
                .foregroundStyle(tint)
                .frame(width: 72, height: 72)
                .background(background, in: .circle)
                .accessibilityHidden(true)
            Text(title).wafferHeadlineFont(28).multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(message).font(.subheadline).foregroundStyle(WafferTheme.muted).multilineTextAlignment(.center)
        }
    }

    private enum StepState {
        case done, current, upcoming

        /// What the circle's colour shows, for VoiceOver.
        var spoken: String {
            switch self {
            case .done: "Done"
            case .current: "Now"
            case .upcoming: "Not started"
            }
        }
    }
    @ScaledMetric(relativeTo: .subheadline) private var timelineDot = 22.0

    private func timelineRow(state: StepState, title: String, detail: String, isLast: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(spacing: 0) {
                ZStack {
                    switch state {
                    case .done:
                        Circle().fill(WafferTheme.green)
                        Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(.white)
                    case .current:
                        Circle().stroke(WafferTheme.gold, lineWidth: 2)
                        Circle().fill(WafferTheme.gold).frame(width: 8, height: 8)
                    case .upcoming:
                        Circle().stroke(WafferTheme.border, lineWidth: 2)
                    }
                }
                .frame(width: timelineDot, height: timelineDot)
                // Lines the circle up with the title, also at large text sizes (QA on #69).
                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + timelineDot * 0.25 }
                if !isLast {
                    Rectangle().fill(state == .done ? WafferTheme.green : WafferTheme.border).frame(width: 2, height: 24)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                    .foregroundStyle(state == .upcoming ? WafferTheme.muted : WafferTheme.ink)
                Text(detail).font(.caption)
                    .foregroundStyle(state == .current ? WafferTheme.goldDark : WafferTheme.muted)
            }
            Spacer()
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(state.spoken)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your application").sectionLabel()
            VStack(spacing: 8) {
                DetailRow(label: "Business", value: application.businessName, bold: false)
                DetailRow(label: "Category", value: "\(application.category.rawValue) · \(application.area.name)")
                DetailRow(label: "Plan", value: application.plan.summary)
                DetailRow(label: "Sijili CR", value: application.crNumber)
            }
            .font(.subheadline)
            .wafferCard()
        }
    }

    private func checklistRow(number: Int?, title: String, detail: String,
                              action: String? = nil, perform: (() -> Void)? = nil) -> some View {
        // The button goes under the text at the largest text sizes.
        AdaptiveStack(spacing: 12) { isStacked in
            if let number {
                Text("\(number)").font(.caption.weight(.bold))
                    .frame(width: 26, height: 26)
                    .background(WafferTheme.beige, in: .circle)
                    .decorativeIcon()
            } else {
                Image(systemName: "checkmark").font(.caption.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(WafferTheme.green, in: .circle)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityLabel("Done")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(WafferTheme.muted)
            }
            .accessibilityElement(children: .combine)
            if !isStacked { Spacer() }
            if let action, let perform {
                Button(action, action: perform).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.red)
                    .accessibilityLabel("\(action): \(title)")
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func nextRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(detail).font(.caption).foregroundStyle(WafferTheme.muted)
        }
    }

    // MARK: Actions

    private func refresh() {
        isRefreshing = true
        Task {
            try? await Task.sleep(for: .seconds(1))
            isRefreshing = false
            if business.application(id: application.id)?.status == .pending {
                withAnimation { refreshNote = "Still in review. We'll let you know as soon as it's decided." }
            }
        }
    }

    private func openDashboard(tab: MerchantTab, route: MerchantRoute?) {
        business.finishApplicantSession()
        merchantRouter.selectedTab = tab
        merchantRouter.reset(to: route.map { [$0] } ?? [])
        withAnimation { mode = .merchant }
    }
}

private extension String {
    var capitalizedFirstLetter: String { prefix(1).uppercased() + dropFirst() }
}
