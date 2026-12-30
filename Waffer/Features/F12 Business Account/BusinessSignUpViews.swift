//
//  BusinessSignUpViews.swift
//  Waffer
//
//  F12 – Account type, Business sign in, and the four sign-up steps
//  Figma: Overlay/Account type, BusinessSignIn, CreateBusiness (step 1),
//         BusinessDetails (step 2), ChoosePlan Starter/Pro/Premium (step 3),
//         VerifyBusiness (step 4)
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

// MARK: - Account type (Create an account)

struct AccountTypeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    let onPersonal: () -> Void
    let onBusiness: () -> Void
    let onSignIn: () -> Void

    var body: some View {
        // Scrolls, so the title is never cut off (review on #77: iPad landscape) and large text fits.
        ScrollView {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Create an account").wafferHeadlineFont(26)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("How will you use Waffer? You can't switch an account between the two later.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            option(title: "Personal account", badge: nil,
                   detail: "Order from home businesses near you, collect points and redeem vouchers.",
                   tags: ["Order & pickup", "Points", "Rewards"], symbol: "person",
                   tint: WafferTheme.red, background: WafferTheme.redSoft) { choose(onPersonal) }
            option(title: "Business account", badge: "For sellers",
                   detail: "Sell what you make at home. Post offers, take pickup orders and run rewards.",
                   tags: ["Offers", "Orders", "Rewards games"], symbol: "list.clipboard",
                   tint: WafferTheme.gold, background: WafferTheme.goldSoft) { choose(onBusiness) }
            PromptLink(prompt: "Already have an account?", link: "Sign in") { choose(onSignIn) }
        }
        .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(440), .large])
        // iPad shows sheets as a small form; at the largest text sizes use the page size.
        .pageSizingAtLargeText(typeSize.isAccessibilitySize)
        .presentationDragIndicator(.visible)
        .presentationBackground(WafferTheme.cream)
    }

    /// Records the choice, then closes. The welcome screen opens the chosen screen once the
    /// sheet has fully closed (its onDismiss), so there's no fixed delay to guess.
    private func choose(_ action: @escaping () -> Void) {
        action()
        dismiss()
    }

    private func option(title: String, badge: String?, detail: String, tags: [String], symbol: String,
                        tint: Color, background: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            // At the largest text sizes the icon goes above the text and the chevron is left out,
            // so the text gets the card's full width (QA on #69).
            let large = typeSize.isAccessibilitySize
            let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                               : AnyLayout(HStackLayout(spacing: 14))
            layout {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 48, height: 48)
                    .background(background, in: .rect(cornerRadius: 12))
                    .decorativeIcon()
                VStack(alignment: .leading, spacing: 6) {
                    // The badge goes under the title when both don't fit on one line.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            Text(title).font(.headline).foregroundStyle(WafferTheme.ink).fixedSize()
                            if let badge { Pill(text: badge, foreground: WafferTheme.goldDark, background: WafferTheme.goldSoft) }
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text(title).font(.headline).foregroundStyle(WafferTheme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            if let badge { Pill(text: badge, foreground: WafferTheme.goldDark, background: WafferTheme.goldSoft) }
                        }
                    }
                    Text(detail).font(.subheadline).foregroundStyle(WafferTheme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    // Tags sit in a row when they fit, otherwise one per line, so a word
                    // never breaks in the middle at large text sizes (QA on #69).
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) { tagViews(tags, fixed: true) }
                        VStack(alignment: .leading, spacing: 6) { tagViews(tags, fixed: false) }
                    }
                }
                if !large {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward").font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .wafferCard()
        }
        .buttonStyle(.plain)
    }

    /// `fixed` keeps each tag on one line in the row, so the row is only used when it really fits.
    /// One per line, a tag may wrap between words, so it never makes the card wider than the screen.
    private func tagViews(_ tags: [String], fixed: Bool) -> some View {
        ForEach(tags, id: \.self) { tag in
            Text(tag).font(.caption2.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                .fixedSize(horizontal: fixed, vertical: true)
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(WafferTheme.beige, in: .capsule)
        }
    }
}

extension View {
    /// iPad shows sheets as a small form; at the largest text sizes use the page size instead.
    /// (`.page` and `.form` are different types, so they can't share one `?:`.)
    @ViewBuilder func pageSizingAtLargeText(_ isLarge: Bool) -> some View {
        if isLarge { presentationSizing(.page) } else { presentationSizing(.form) }
    }
}

// MARK: - Step header

private struct BusinessStepHeader: View {
    let step: Int
    let label: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(1...4, id: \.self) { index in
                    Capsule().fill(index <= step ? WafferTheme.red : WafferTheme.border).frame(height: 4)
                }
            }
            .accessibilityHidden(true)
            Text("Step \(step) of 4 · \(label)").sectionLabel()
            Text(title).wafferHeadlineFont(28).foregroundStyle(WafferTheme.ink)
            Text(subtitle).font(.subheadline).foregroundStyle(WafferTheme.muted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Business sign in

struct BusinessSignInView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Environment(AccountStore.self) private var account
    @AppStorage("app.mode") private var mode: AppMode = .customer
    @Binding var path: [AuthRoute]

    @State private var email = ""
    @State private var password = ""
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AuthHeader(title: "Business sign in", subtitle: "Manage your offers, pickup orders and rewards.")
                AuthField(label: "Email", placeholder: BusinessAccountStore.demoEmail, text: $email,
                          keyboard: .emailAddress, contentType: .username, autocapitalize: .never)
                AuthField(label: "Password", placeholder: "Enter your password", text: $password,
                          isSecure: true, error: error, contentType: .password)
                HStack {
                    Spacer()
                    Button("Forgot password?") { path.append(.forgotPassword(email)) }
                        .font(.subheadline.weight(.semibold))
                }
                Button("Sign in", action: signIn)
                    .buttonStyle(.wafferPrimary)
                    .disabled(email.isEmpty || password.isEmpty)
                #if DEBUG
                InfoNote(text: "Demo business: \(BusinessAccountStore.demoEmail) · \(BusinessAccountStore.demoPassword)")
                #endif
                if SignInProviders.isConfigured {
                    OrDivider(text: "or continue with")
                    ProviderButton(provider: .apple, title: "Continue with Apple") { social(.apple) }
                    ProviderButton(provider: .google, title: "Continue with Google") { social(.google) }
                }
                VStack(spacing: 8) {
                    PromptLink(prompt: "Not a business?", link: "Personal sign in") { path = [.signIn] }
                    PromptLink(prompt: "New business?", link: "Create a business account") {
                        business.startNewApplication()
                        path.append(.businessOwner)
                    }
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        // Return on the keyboard signs in, so the keyboard can't be in the way of the button.
        .submitLabel(.go)
        .onSubmit { if !email.isEmpty, !password.isEmpty { signIn() } }
        .wafferScreen("")
        .announces(error)
        .onChange(of: email) { error = nil }
        .onChange(of: password) { error = nil }
    }

    private func signIn() {
        Task {
            do {
                let opensSellerApp = try await business.signIn(email: email, password: password)
                if opensSellerApp { withAnimation { mode = .merchant } }
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription
            }
        }
    }

    /// Apple / Google start a business sign-up with the provider's name and email.
    private func social(_ provider: SignInProvider) {
        let identity = DemoIdentity.identity(for: provider)
        business.startNewApplication(name: identity.name, email: identity.email)
        path.append(.businessOwner)
    }
}

// MARK: - Step 1 · Your details

struct BusinessOwnerStepView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Binding var path: [AuthRoute]

    @State private var confirmPassword = ""
    @State private var acceptedTerms = false
    @State private var submitted = false
    @State private var serverError: String?

    var body: some View {
        @Bindable var business = business
        let draft = business.draft
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BusinessStepHeader(step: 1, label: "Your details", title: "Start selling on Waffer",
                                   subtitle: "First, the owner's details. You'll use these to sign in.")
                AuthField(label: "Owner's full name", placeholder: "Your full name", text: $business.draft.ownerName,
                          error: submitted && !AccountValidation.isValidName(draft.ownerName) ? "Enter your full name." : nil,
                          contentType: .name, autocapitalize: .words)
                MobileField(digits: $business.draft.mobile,
                            error: submitted && !AccountValidation.isValidMobile(draft.mobile)
                                ? "Enter an 8-digit Bahraini mobile number starting with 3 or 6." : nil)
                AuthField(label: "Business email", placeholder: "hello@yourbusiness.com", text: $business.draft.email,
                          error: submitted && !AccountValidation.isValidEmail(draft.email) ? "Enter a valid email address." : serverError,
                          keyboard: .emailAddress, contentType: .emailAddress, autocapitalize: .never)
                VStack(alignment: .leading, spacing: 8) {
                    AuthField(label: "Password", placeholder: "Create a password", text: $business.draft.password, isSecure: true,
                              error: submitted && !AccountValidation.isValidPassword(draft.password)
                                ? "Use at least 8 characters, including a number." : nil,
                              contentType: .newPassword)
                    PasswordRules(password: draft.password)
                }
                AuthField(label: "Confirm password", placeholder: "Type it again", text: $confirmPassword, isSecure: true,
                          error: submitted ? confirmError : nil, contentType: .newPassword)
                SellerTermsCheckbox(accepted: $acceptedTerms, error: submitted && !acceptedTerms)
                Button("Continue", action: next).buttonStyle(.wafferPrimary)
                PromptLink(prompt: "Already have an account?", link: "Sign in") { path = [.businessSignIn] }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen("")
        .announces(serverError)
        .onChange(of: draft.email) { serverError = nil }
    }

    private var confirmError: String? {
        if confirmPassword.isEmpty { return "Type your password again." }
        return confirmPassword == business.draft.password ? nil : "The passwords don't match."
    }

    private func next() {
        submitted = true
        let draft = business.draft
        guard AccountValidation.isValidName(draft.ownerName), AccountValidation.isValidMobile(draft.mobile),
              AccountValidation.isValidEmail(draft.email), AccountValidation.isValidPassword(draft.password),
              confirmError == nil, acceptedTerms else {
            VoiceOver.say("Check the form. Some details are missing or not right.")
            return
        }
        do {
            try business.checkOwnerDetails()
            path.append(.businessDetails)
        } catch {
            serverError = (error as? LocalizedError)?.errorDescription
        }
    }
}

private struct SellerTermsCheckbox: View {
    @Binding var accepted: Bool
    var error = false
    @State private var showingTerms = false

    var body: some View {
        HStack(spacing: 10) {
            FormCheckbox(label: "I agree to Waffer's Seller Terms", isOn: $accepted, error: error)
            // Side by side, or the link under the text when they don't fit (large text).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) { agreement }
                VStack(alignment: .leading, spacing: 4) { agreement }
            }
            .font(.subheadline)
        }
        .sheet(isPresented: $showingTerms) { TermsSheet() }
    }

    @ViewBuilder private var agreement: some View {
        Text("I agree to Waffer's").foregroundStyle(WafferTheme.muted)
        Button("Seller Terms") { showingTerms = true }.fontWeight(.semibold)
    }
}

// MARK: - Step 2 · Your business

struct BusinessDetailsStepView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Binding var path: [AuthRoute]
    @State private var submitted = false

    var body: some View {
        @Bindable var business = business
        let draft = business.draft
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BusinessStepHeader(step: 2, label: "Your business", title: "About your business",
                                   subtitle: "This is how customers will find you on Waffer.")
                AuthField(label: "Business name", placeholder: "e.g. Umm Ali's Kitchen", text: $business.draft.businessName,
                          error: submitted && !AccountValidation.isValidName(draft.businessName) ? "Enter your business name." : nil,
                          contentType: .organizationName, autocapitalize: .words)

                VStack(alignment: .leading, spacing: 8) {
                    Text("What do you sell?").font(.subheadline.weight(.semibold))
                    FlowStack(spacing: 8) {
                        ForEach(BusinessCategory.allCases) { category in
                            let selected = draft.category == category
                            Button { business.draft.category = category } label: {
                                Text(category.rawValue)
                                    .font(.subheadline.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? Color.white : WafferTheme.ink)
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(selected ? WafferTheme.red : WafferTheme.beige, in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }

                // One under the other at the largest text sizes, so "Muharraq" and the CR number
                // aren't cut off (Ali's note on #139).
                AdaptiveStack(alignment: .top, spacing: 12) { _ in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Area").font(.subheadline.weight(.semibold))
                            .accessibilityHidden(true)   // read as the menu's name (below)
                        Menu {
                            Picker("Area", selection: $business.draft.areaID) {
                                ForEach(Area.all) { area in Text(area.name).tag(area.id) }
                            }
                        } label: {
                            HStack {
                                Text(Area.all.first { $0.id == draft.areaID }?.name ?? "Choose")
                                    .foregroundStyle(WafferTheme.ink)
                                Spacer()
                                Image(systemName: "chevron.down").font(.caption.weight(.bold)).foregroundStyle(WafferTheme.muted)
                            }
                            .padding(14)
                            .background(WafferTheme.beige, in: .rect(cornerRadius: 12))
                        }
                        .accessibilityLabel("Area")
                        .accessibilityValue(Area.all.first { $0.id == draft.areaID }?.name ?? "Not chosen")
                    }
                    AuthField(label: "Sijili CR number", placeholder: "e.g. 123456-1", text: $business.draft.crNumber,
                              error: submitted && !BusinessValidation.isValidCR(draft.crNumber) ? "Use the format 123456-1." : nil,
                              keyboard: .numbersAndPunctuation, autocapitalize: .never)
                }

                VStack(spacing: 0) {
                    Toggle(isOn: $business.draft.offersPickup) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Pickup from home").font(.subheadline.weight(.semibold))
                            Text("Customers collect at your door").font(.caption).foregroundStyle(WafferTheme.muted)
                        }
                    }
                    .padding(14)
                    Divider()
                    Toggle(isOn: $business.draft.offersDelivery) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Delivery").font(.subheadline.weight(.semibold))
                            Text("Available on Pro and Premium plans").font(.caption).foregroundStyle(WafferTheme.muted)
                        }
                    }
                    .padding(14)
                }
                .tint(WafferTheme.red)
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                if submitted && !draft.offersPickup && !draft.offersDelivery {
                    ErrorText("Choose pickup, delivery or both.")
                }

                Text("Your Sijili number lets us show the \"Registered home business\" badge on your page.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)

                Button("Continue", action: next).buttonStyle(.wafferPrimary)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen("")
    }

    private func next() {
        submitted = true
        let draft = business.draft
        guard AccountValidation.isValidName(draft.businessName), BusinessValidation.isValidCR(draft.crNumber),
              draft.offersPickup || draft.offersDelivery else {
            VoiceOver.say("Check the form. Some details are missing or not right.")
            return
        }
        if draft.offersDelivery && !draft.plan.allowsDelivery { business.draft.plan = .pro }
        path.append(.businessPlan)
    }
}

// MARK: - Step 3 · Your plan

struct ChoosePlanStepView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var path: [AuthRoute]

    var body: some View {
        let draft = business.draft
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                BusinessStepHeader(step: 3, label: "Your plan", title: "Choose your plan",
                                   subtitle: "Start free and upgrade any time. You won't pay anything until Waffer approves your business.")
                ForEach(BusinessPlan.allCases) { plan in
                    PlanCard(plan: plan, isSelected: draft.plan == plan) {
                        withAnimation(.snappy) { business.draft.plan = plan }
                    }
                }
                if draft.offersDelivery && !draft.plan.allowsDelivery {
                    InfoNote(text: "Delivery needs Pro or Premium. On Starter, customers collect from your home.")
                }
                // At the largest text sizes the bar covered a third of the plans, so it goes at the
                // end of the page instead (Ali's note on #139).
                if typeSize.isAccessibilitySize { continueButton }
            }
            .padding(20)
        }
        .wafferScreen("")
        .safeAreaInset(edge: .bottom) {
            if !typeSize.isAccessibilitySize {
                continueButton
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 6)
                    .background(.bar)
            }
        }
    }

    private var continueButton: some View {
        let plan = business.draft.plan
        return VStack(spacing: 6) {
            Button(plan.isFree ? "Continue with Starter" : "Continue with \(plan.summary)", action: next)
                .buttonStyle(.wafferPrimary)
            Text(plan.isFree ? "Free to start · 2.5% per sale" : "First month is billed only after approval")
                .font(.caption).foregroundStyle(WafferTheme.muted)
                .multilineTextAlignment(.center)
        }
    }

    private func next() {
        if business.draft.resubmittingID != nil {
            business.submit()
        } else {
            business.sendCode()
            path.append(.businessVerify)
        }
    }
}

/// Plan card (Figma: Plan components – Starter, Pro, Premium; selected and not).
struct PlanCard: View {
    let plan: BusinessPlan
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 8) {
                    // The badge goes under the name at the largest text sizes.
                    AdaptiveStack(spacing: 8) { _ in
                        Text(plan.title).font(.headline)
                        if let badge = plan.badge {
                            Text(badge)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(plan == .pro ? Color.white : WafferTheme.goldDark)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(plan == .pro ? WafferTheme.red : WafferTheme.goldSoft, in: .capsule)
                        }
                    }
                    Spacer()
                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? WafferTheme.red : WafferTheme.muted)
                        .accessibilityHidden(true)   // read as "Selected" (below)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(plan.price).wafferNumberFont(28, weight: .bold)
                    if !plan.isFree { Text("/ month").font(.subheadline).foregroundStyle(WafferTheme.muted) }
                }
                Text(plan.commission)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? WafferTheme.redDark : WafferTheme.ink)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(isSelected ? WafferTheme.redSoft : WafferTheme.beige, in: .capsule)
                Divider()
                if let intro = plan.includesIntro {
                    Text(intro).font(.caption.weight(.semibold)).foregroundStyle(WafferTheme.muted)
                }
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(plan.features, id: \.self) { feature in
                        Label {
                            Text(feature).font(.subheadline).foregroundStyle(WafferTheme.ink)
                        } icon: {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(WafferTheme.green)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius)
                .stroke(isSelected ? WafferTheme.red : WafferTheme.border, lineWidth: isSelected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Step 4 · Verify

struct VerifyBusinessStepView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Binding var path: [AuthRoute]

    @State private var code = ""
    @State private var error: String?
    @State private var isSubmitting = false
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                BusinessStepHeader(step: 4, label: "Verify", title: "Verify your business number",
                                   subtitle: "Enter the 6-digit code we sent to \(AccountValidation.formatMobile(business.draft.mobile)). Customers will use this number to reach you.")
                ZStack {
                    TextField("", text: $code)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .focused($focused)
                        .opacity(0.02)
                        .onChange(of: code) { _, value in
                            let digits = String(value.compactMap(\.wholeNumberValue).map(String.init).joined().prefix(6))
                            if digits != value { code = digits }
                            error = nil
                            if digits.count == 6 { verify() }
                        }
                    HStack(spacing: 8) {
                        ForEach(0..<6, id: \.self) { index in
                            let characters = Array(code)
                            Text(index < characters.count ? String(characters[index]) : "")
                                .font(.title2.weight(.semibold).monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .background(index == characters.count && focused ? WafferTheme.card : WafferTheme.beige,
                                            in: .rect(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12)
                                    .stroke(error != nil || (index == characters.count && focused) ? WafferTheme.red : WafferTheme.border,
                                            lineWidth: 1.5))
                        }
                    }
                    .allowsHitTesting(false)
                }
                .contentShape(.rect)
                .onTapGesture { focused = true }
                .accessibilityElement()
                .accessibilityLabel("Verification code")
                .accessibilityValue(code.isEmpty ? "Empty" : code.map(String.init).joined(separator: " "))
                .accessibilityHint("Opens the keyboard to type the 6 digits")
                .accessibilityAction { focused = true }

                if let error { ErrorText(error) }

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let wait = business.secondsUntilResend(now: context.date)
                    HStack {
                        Spacer()
                        if wait > 0 {
                            Text("Resend code in \(wait)s").font(.subheadline).foregroundStyle(WafferTheme.muted)
                        } else {
                            Button("Resend code") { business.sendCode(); code = "" }
                                .font(.subheadline.weight(.semibold))
                        }
                        Spacer()
                    }
                }

                Button(isSubmitting ? "Creating your account…" : "Verify and create account", action: verify)
                    .buttonStyle(.wafferPrimary)
                    .disabled(code.count != 6 || isSubmitting)

                PromptLink(prompt: "Wrong number?", link: "Change it") {
                    path = path.filter { $0 != .businessVerify && $0 != .businessPlan && $0 != .businessDetails }
                }

                #if DEBUG
                if let code = business.verificationCode {
                    InfoNote(text: "Demo: the code is also sent as a notification. Code: \(code)")
                }
                #endif
            }
            .padding(20)
        }
        .wafferScreen("")
        .announces(error)
        .onAppear { focused = true }
    }

    private func verify() {
        guard !isSubmitting else { return }
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await business.verifyAndSubmit(code: code)
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription
            }
        }
    }
}
