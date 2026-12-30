//
//  AuthFlowView.swift
//  Waffer
//
//  Welcome, Sign in, Create account, Verify, Forgot password, Check email,
//  Set a new password and Finish setting up (Apple / Google).
//  Figma: Welcome, Sign in, Create account, Verify, Forgot password, Check email,
//         Finish sign-up · Google, Finish sign-up · Apple
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

enum AuthRoute: Hashable {
    case signIn
    case createAccount
    case verify
    case forgotPassword(String)       // prefilled email
    case checkEmail(String)
    case resetPassword(String)
    case finishSignUp(PendingSignUp)
    // F12 – Business account
    case businessSignIn
    case businessOwner
    case businessDetails
    case businessPlan
    case businessVerify
}

/// Everything before the customer is signed in.
struct AuthFlowView: View {
    @State private var path: [AuthRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            WelcomeView(path: $path)
                .navigationDestination(for: AuthRoute.self) { route in
                    switch route {
                    case .signIn: SignInView(path: $path)
                    case .createAccount: CreateAccountView(path: $path)
                    case .verify: VerifyView(path: $path)
                    case .forgotPassword(let email): ForgotPasswordView(path: $path, email: email)
                    case .checkEmail(let email): CheckEmailView(path: $path, email: email)
                    case .resetPassword(let email): ResetPasswordView(path: $path, email: email)
                    case .finishSignUp(let pending): FinishSignUpView(path: $path, pending: pending)
                    case .businessSignIn: BusinessSignInView(path: $path)
                    case .businessOwner: BusinessOwnerStepView(path: $path)
                    case .businessDetails: BusinessDetailsStepView(path: $path)
                    case .businessPlan: ChoosePlanStepView(path: $path)
                    case .businessVerify: VerifyBusinessStepView(path: $path)
                    }
                }
        }
        .tint(WafferTheme.red)
    }
}

// MARK: - Welcome

struct WelcomeView: View {
    @Environment(BusinessAccountStore.self) private var business
    @Binding var path: [AuthRoute]
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = .english
    @State private var showingAccountType = false
    /// The screen chosen on the account type sheet. It's opened only once the sheet has
    /// fully closed: pushing while the sheet was still closing showed two back buttons.
    @State private var routeAfterSheet: AuthRoute?

    var body: some View {
        // Scrolls when the content is taller than the screen (largest text sizes), so nothing is
        // cut off; otherwise it fills the screen exactly as before.
        GeometryReader { screen in
            ScrollView {
                content.frame(minHeight: screen.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            // Red behind the status bar and the hero, cream behind the bottom half.
            VStack(spacing: 0) { WafferTheme.red; WafferTheme.cream }.ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showingAccountType, onDismiss: openChosenRoute) {
            AccountTypeSheet(onPersonal: { routeAfterSheet = .createAccount },
                             onBusiness: { routeAfterSheet = .businessOwner },
                             onSignIn: { routeAfterSheet = .signIn })
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                WafferTheme.red
                    .overlay {
                        // Figma "Pattern/Naqsh light" behind the hero.
                        NaqshPattern()
                            .stroke(WafferTheme.white.opacity(0.13), lineWidth: 1)
                            .accessibilityHidden(true)
                    }
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.32)], startPoint: .top, endPoint: .bottom))
                    .clipped()
                    .ignoresSafeArea(edges: .top)
                VStack(spacing: 14) {
                    // In the flow (not on top of the logo), so it can't cover it at large text.
                    HStack {
                        Spacer()
                        languageButton
                    }
                    Spacer(minLength: 16)
                    WafferLogo()   // Figma "Brand/Logo"
                    Text("Waffer").wafferFont(.wordmark).foregroundStyle(WafferTheme.white)
                        .accessibilityAddTraits(.isHeader)
                    Label("Home businesses of Bahrain", systemImage: "house")
                        .font(.caption.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(WafferTheme.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white, in: .capsule)
                    Text("Homemade food, sweets, bakhoor and crafts from the home businesses around you.")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.95))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 30)
                    // In a row when they fit, otherwise one under another.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) { heroTags(fixed: true) }
                        VStack(spacing: 8) { heroTags(fixed: false) }
                    }
                    .padding(.horizontal, 16)
                    Spacer(minLength: 30)
                }
                .padding(.top, 16)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity)
            }
            .overlay(alignment: .bottom) {
                // Figma "Pattern/Serrated edge": the sheet's flag points reaching into the red.
                SerratedEdge()
                    .fill(WafferTheme.cream)
                    .frame(height: 14)
                    .offset(y: 1)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("Get started").font(.title3.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                Text("Create an account to order from home businesses near you, collect points and redeem vouchers.")
                    .font(.subheadline).foregroundStyle(WafferTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Create account") { showingAccountType = true }
                    .buttonStyle(.wafferPrimary)
                Button("I already have an account") { path.append(.signIn) }
                    .buttonStyle(.wafferSecondary)
                Text("By continuing you agree to our **Terms and Privacy Policy**")
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
            .background(WafferTheme.cream)
        }
    }

    private var languageButton: some View {
        Button {
            withAnimation { language = language == .english ? .arabic : .english }
        } label: {
            Label(language == .english ? "العربية" : "English", systemImage: "globe")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.white.opacity(0.18), in: .capsule)
        }
        // VoiceOver reads what the button says, then what it does.
        .accessibilityLabel(Text(verbatim: language == .english ? "العربية" : "English"))
        .accessibilityHint(language == .english ? "Changes the app to Arabic" : "Changes the app to English")
    }

    @ViewBuilder private func heroTags(fixed: Bool) -> some View {
        ForEach(["Home kitchens", "Handmade", "Points"], id: \.self) { tag in
            Text(LocalizedStringKey(tag))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: fixed, vertical: true)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .overlay(Capsule().stroke(.white.opacity(0.5)))
        }
    }

    private func openChosenRoute() {
        guard let route = routeAfterSheet else { return }
        routeAfterSheet = nil
        if route == .businessOwner { business.startNewApplication() }
        path.append(route)
    }
}

// MARK: - Sign in

struct SignInView: View {
    @Environment(AccountStore.self) private var account
    @Binding var path: [AuthRoute]

    @State private var email = ""
    @State private var password = ""
    @State private var error: String?
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AuthHeader(title: "Welcome back",
                           subtitle: "Sign in to keep supporting home businesses and earning points.")
                // With Firebase (BE-1) accounts sign in with their email; the mobile is a profile field.
                AuthField(label: account.isLive ? "Email" : "Email or mobile",
                          placeholder: account.isLive ? "name@example.com" : "ahmed@example.com or 3312 4821", text: $email,
                          keyboard: .emailAddress, contentType: .username, autocapitalize: .never)
                AuthField(label: "Password", placeholder: "Enter your password", text: $password,
                          isSecure: true, error: error, contentType: .password)
                HStack {
                    Spacer()
                    Button("Forgot password?") {
                        path.append(.forgotPassword(AccountValidation.isValidEmail(email) ? email : ""))
                    }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WafferTheme.red)
                }
                Button(isWorking ? "Signing in…" : "Sign in", action: signIn)
                    .buttonStyle(.wafferPrimary)
                    .disabled(email.isEmpty || password.isEmpty || isWorking)
                #if DEBUG
                if !account.isLive {
                    InfoNote(text: "Demo account: ahmed@example.com · waffer123")
                }
                #endif

                if SignInProviders.isConfigured {
                    OrDivider(text: "or continue with")
                    ProviderButton(provider: .apple, title: "Continue with Apple") { social(.apple) }
                    ProviderButton(provider: .google, title: "Continue with Google") { social(.google) }
                }

                VStack(spacing: 8) {
                    PromptLink(prompt: "Own a home business?", link: "Business sign in") { path.append(.businessSignIn) }
                    PromptLink(prompt: "New to Waffer?", link: "Create account") { path = [.createAccount] }
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        // Return on the keyboard signs in, so the keyboard can't be in the way of the button.
        .submitLabel(.go)
        .onSubmit { if !email.isEmpty, !password.isEmpty, !isWorking { signIn() } }
        .wafferScreen("")
        .announces(error)
        .onChange(of: email) { error = nil }
        .onChange(of: password) { error = nil }
    }

    private func signIn() {
        guard AccountValidation.isValidEmail(email)
                || (!account.isLive && AccountValidation.isValidMobile(AccountValidation.digits(email))) else {
            error = account.isLive ? "Enter a valid email address." : "Enter a valid email address or Bahrain mobile number."
            return
        }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await account.signIn(emailOrMobile: email, password: password)
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription
            }
        }
    }

    private func social(_ provider: SignInProvider) {
        let identity = DemoIdentity.identity(for: provider)
        if let pending = account.continueWithProvider(provider, name: identity.name, email: identity.email) {
            path.append(.finishSignUp(pending))
        }
    }
}

/// Until Sign in with Apple and Google Sign-In are configured for the app's team
/// and backend, these sample identities stand in for what the provider returns.
enum DemoIdentity {
    static func identity(for provider: SignInProvider) -> (name: String, email: String) {
        switch provider {
        case .google: ("Ahmed Yusuf", "ahmed.yusuf@gmail.com")
        case .apple: ("Ahmed Yusuf", "x7k2m9qp@privaterelay.appleid.com")
        case .email: ("", "")
        }
    }
}

// MARK: - Create account

struct CreateAccountView: View {
    @Environment(AccountStore.self) private var account
    @Binding var path: [AuthRoute]

    @State private var fullName = ""
    @State private var mobile = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var acceptedTerms = false
    @State private var submitted = false
    /// A problem found after tapping Create account, and the field it's shown under.
    @State private var serverError: String?
    @State private var serverErrorField = "email"
    @State private var isWorking = false

    private var errors: [String: String] {
        var errors: [String: String] = [:]
        if !AccountValidation.isValidName(fullName) { errors["name"] = "Enter your full name." }
        if !AccountValidation.isValidMobile(mobile) { errors["mobile"] = "Enter an 8-digit Bahraini mobile number starting with 3 or 6." }
        if !AccountValidation.isValidEmail(email) { errors["email"] = "Enter a valid email address." }
        if !AccountValidation.isValidPassword(password) { errors["password"] = "Use at least 8 characters, including a number." }
        if confirm.isEmpty {
            errors["confirm"] = "Type your password again."
        } else if confirm != password {
            errors["confirm"] = "The passwords don't match."
        }
        return errors
    }

    private func error(for field: String) -> String? {
        if submitted, let problem = errors[field] { return problem }
        return serverErrorField == field ? serverError : nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AuthHeader(title: "Create your account", subtitle: "It takes less than a minute.")
                AuthField(label: "Full name", placeholder: "Your full name", text: $fullName,
                          error: submitted ? errors["name"] : nil, contentType: .name, autocapitalize: .words)
                MobileField(digits: $mobile, error: error(for: "mobile"))
                AuthField(label: "Email", placeholder: "name@example.com", text: $email,
                          error: error(for: "email"),
                          keyboard: .emailAddress, contentType: .emailAddress, autocapitalize: .never)
                VStack(alignment: .leading, spacing: 8) {
                    AuthField(label: "Password", placeholder: "Create a password", text: $password, isSecure: true,
                              error: error(for: "password"), contentType: .newPassword)
                    PasswordRules(password: password)
                }
                AuthField(label: "Confirm password", placeholder: "Type it again", text: $confirm, isSecure: true,
                          error: submitted ? errors["confirm"] : nil, contentType: .newPassword)
                TermsCheckbox(accepted: $acceptedTerms, error: submitted && !acceptedTerms)
                if submitted && !acceptedTerms {
                    ErrorText("Please agree to the Terms and Privacy Policy.")
                }

                if let problem = error(for: "form") { ErrorText(problem) }
                Button(isWorking ? "Creating account…" : "Create account", action: create)
                    .buttonStyle(.wafferPrimary)
                    .disabled(isWorking)

                if SignInProviders.isConfigured {
                    OrDivider(text: "or sign up with")
                    ProviderButton(provider: .apple, title: "Sign up with Apple") { social(.apple) }
                    ProviderButton(provider: .google, title: "Sign up with Google") { social(.google) }
                }

                PromptLink(prompt: "Already have an account?", link: "Sign in") { path = [.signIn] }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen("")
        .announces(serverError)
        .onChange(of: email) { serverError = nil }
        .onChange(of: mobile) { serverError = nil }
        .onChange(of: password) { serverError = nil }
    }

    private func create() {
        submitted = true
        guard errors.isEmpty, acceptedTerms else {
            let first = ["name", "mobile", "email", "password", "confirm"].compactMap { errors[$0] }.first
            VoiceOver.say("Check the form. \(first ?? "Please agree to the Terms and Privacy Policy.")")
            return
        }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await account.startSignUp(PendingSignUp(fullName: fullName, email: email, mobile: mobile,
                                                            password: password, provider: .email))
                path.append(.verify)
            } catch {
                switch error as? AccountStore.AccountError {
                case .emailTaken?, .invalidEmail?: serverErrorField = "email"
                case .mobileTaken?: serverErrorField = "mobile"
                case .weakPassword?: serverErrorField = "password"
                default: serverErrorField = "form"   // e.g. no connection: shown above the button
                }
                serverError = (error as? LocalizedError)?.errorDescription
            }
        }
    }

    private func social(_ provider: SignInProvider) {
        let identity = DemoIdentity.identity(for: provider)
        if let pending = account.continueWithProvider(provider, name: identity.name, email: identity.email) {
            path.append(.finishSignUp(pending))
        }
    }
}

// MARK: - Verify

struct VerifyView: View {
    @Environment(AccountStore.self) private var account
    @Binding var path: [AuthRoute]

    @State private var code = ""
    @State private var error: String?
    @State private var isWorking = false
    @FocusState private var focused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                AuthHeader(title: "Verify your number",
                           subtitle: AppText.string("Enter the 6-digit code we sent to \(AccountValidation.formatMobile(account.pendingSignUp?.mobile ?? ""))."),
                           icon: "message")

                // Six code boxes over one hidden text field (supports SMS autofill).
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
                                    .stroke(error != nil ? WafferTheme.red
                                            : (index == characters.count && focused ? WafferTheme.red : WafferTheme.border),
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
                    let wait = account.secondsUntilResend(now: context.date)
                    HStack {
                        Spacer()
                        if wait > 0 {
                            Text("Resend code in \(wait)s").font(.subheadline).foregroundStyle(WafferTheme.muted)
                        } else {
                            Button("Resend code") {
                                account.sendCode()
                                code = ""
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                        Spacer()
                    }
                }

                Button(isWorking ? "Creating your account…" : "Verify and continue", action: verify)
                    .buttonStyle(.wafferPrimary)
                    .disabled(code.count != 6 || isWorking)

                PromptLink(prompt: "Wrong number?", link: "Change it") { path.removeLast() }

                #if DEBUG
                if let code = account.verificationCode {
                    InfoNote(text: AppText.string("Demo: the code is also sent as a notification. Code: \(code)"))
                }
                #endif
            }
            .padding(20)
        }
        .announces(error)
        .wafferScreen("")
        .onAppear { focused = true }
        // Back or Change it, not a finished sign-up (that clears pendingSignUp first).
        .onDisappear {
            if !isWorking, account.pendingSignUp?.provider == .email { account.cancelSignUp() }
        }
    }

    private func verify() {
        // Typing the 6th digit and tapping the button can both call this; only one runs.
        guard !isWorking else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await account.verify(code: code)
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription
            }
        }
    }
}

// MARK: - Forgot password / Check email / Reset

struct ForgotPasswordView: View {
    @Environment(AccountStore.self) private var account
    @Binding var path: [AuthRoute]
    @State var email: String
    /// Set when opened from Account Management (already signed in): closes the sheet.
    var finishPasswordReset: (() -> Void)?
    @State private var error: String?
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                AuthHeader(title: "Reset your password",
                           subtitle: account.resetsByEmailLink
                               ? "Enter the email you use for Waffer and we'll send you a link to reset your password."
                               : "Enter the email you use for Waffer and we'll send you a code to reset your password.",
                           icon: "lock")
                AuthField(label: "Email", placeholder: "name@example.com", text: $email, error: error,
                          keyboard: .emailAddress, contentType: .emailAddress, autocapitalize: .never)
                Button(isWorking ? "Sending…" : (account.resetsByEmailLink ? "Send reset link" : "Send reset code")) {
                    guard AccountValidation.isValidEmail(email) else { error = "Enter a valid email address."; return }
                    isWorking = true
                    Task {
                        defer { isWorking = false }
                        do {
                            try await account.requestPasswordReset(email: email)
                            path.append(.checkEmail(email))
                        } catch {
                            self.error = (error as? LocalizedError)?.errorDescription
                        }
                    }
                }
                .buttonStyle(.wafferPrimary)
                .disabled(email.isEmpty || isWorking)
                Button("Back to sign in") { backToSignIn() }
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
        .wafferScreen("")
        .announces(error)
        .onChange(of: email) { error = nil }
    }

    private func backToSignIn() {
        if let finishPasswordReset { finishPasswordReset() } else { path = [.signIn] }
    }
}

struct CheckEmailView: View {
    @Environment(AccountStore.self) private var account
    @Binding var path: [AuthRoute]
    let email: String
    var finishPasswordReset: (() -> Void)?

    @State private var code = ""
    @State private var error: String?
    @State private var resent = false

    var body: some View {
        if account.resetsByEmailLink { linkSent } else { codeEntry }
    }

    /// With Firebase: the email has a link that opens Firebase's page to set a new password.
    private var linkSent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AuthHeader(title: "Check your email",
                           subtitle: AppText.string("If \(email) has a Waffer account, we've sent it a link to set a new password. Open the link, choose a new password, then come back and sign in."),
                           icon: "envelope")
                if let error { ErrorText(error) }
                if resent {
                    Label("Link sent again", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.green)
                }
                Button(finishPasswordReset == nil ? "Back to sign in" : "Done") {
                    if let finishPasswordReset { finishPasswordReset() } else { path = [.signIn] }
                }
                .buttonStyle(.wafferPrimary)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    ResendLine(wait: account.secondsUntilResend(now: context.date)) {
                        Task {
                            do {
                                try await account.requestPasswordReset(email: email)
                                error = nil
                                withAnimation { resent = true }
                            } catch {
                                self.error = (error as? LocalizedError)?.errorDescription
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .wafferScreen("")
        .announces(error)
        .announces(resent ? "Link sent again" : nil)
    }

    private var codeEntry: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AuthHeader(title: "Check your email",
                           subtitle: AppText.string("We sent a 6-digit code to \(email). Enter it to set a new password. It expires in 10 minutes."),
                           icon: "envelope")
                AuthField(label: "Reset code", placeholder: "6-digit code", text: $code, error: error,
                          keyboard: .numberPad, contentType: .oneTimeCode)
                    .onChange(of: code) { _, value in
                        let digits = String(value.compactMap(\.wholeNumberValue).map(String.init).joined().prefix(6))
                        if digits != value { code = digits }
                        error = nil
                    }
                Button("Continue") {
                    do {
                        try account.verifyPasswordReset(code: code)
                        path.append(.resetPassword(email))
                    } catch {
                        self.error = (error as? LocalizedError)?.errorDescription
                    }
                }
                .buttonStyle(.wafferPrimary)
                .disabled(code.count != 6)
                Button(finishPasswordReset == nil ? "Back to sign in" : "Done") {
                    if let finishPasswordReset { finishPasswordReset() } else { path = [.signIn] }
                }
                .buttonStyle(.wafferSecondary)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    ResendLine(wait: account.secondsUntilResend(now: context.date)) {
                        account.sendCode()
                        code = ""
                    }
                }
                #if DEBUG
                if let code = account.verificationCode {
                    InfoNote(text: AppText.string("Demo: the code is also sent as a notification. Code: \(code)"))
                }
                #endif
            }
            .padding(20)
        }
        .wafferScreen("")
        .announces(error)
    }
}

/// "Didn't get it? Check spam, or **resend it**". The link is red like the other links, so it
/// looks like a button (Ali's note on #139), and goes under the text when they don't fit.
private struct ResendLine: View {
    let wait: Int
    let resend: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { content }
            VStack(spacing: 4) { content }
        }
        .font(.subheadline)
        .foregroundStyle(WafferTheme.muted)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var content: some View {
        Text("Didn't get it? Check spam, or")
        if wait > 0 {
            Text("resend in \(wait)s.")
        } else {
            Button("resend it", action: resend)
                .fontWeight(.semibold)
                .foregroundStyle(WafferTheme.red)
                .accessibilityLabel("Resend it")
        }
    }
}

struct ResetPasswordView: View {
    @Environment(AccountStore.self) private var account
    @Binding var path: [AuthRoute]
    let email: String
    var finishPasswordReset: (() -> Void)?

    @State private var password = ""
    @State private var confirm = ""
    @State private var submitted = false
    @State private var done = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                AuthHeader(title: "Set a new password", subtitle: AppText.string("For \(email)."), icon: "key")
                VStack(alignment: .leading, spacing: 8) {
                    AuthField(label: "New password", placeholder: "Create a password", text: $password, isSecure: true,
                              error: submitted && !AccountValidation.isValidPassword(password) ? "Use at least 8 characters, including a number." : nil,
                              contentType: .newPassword)
                    PasswordRules(password: password)
                }
                AuthField(label: "Confirm new password", placeholder: "Type it again", text: $confirm, isSecure: true,
                          error: submitted && confirm != password ? "The passwords don't match." : nil,
                          contentType: .newPassword)
                if done {
                    Label(finishPasswordReset == nil ? "Password updated. Sign in with your new password."
                                                     : "Password updated.", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.green)
                    Button(finishPasswordReset == nil ? "Back to sign in" : "Done") {
                        if let finishPasswordReset { finishPasswordReset() } else { path = [.signIn] }
                    }
                    .buttonStyle(.wafferPrimary)
                } else {
                    Button("Update password") {
                        submitted = true
                        guard AccountValidation.isValidPassword(password), confirm == password else { return }
                        account.resetPassword(email: email, newPassword: password)
                        withAnimation { done = true }
                    }
                    .buttonStyle(.wafferPrimary)
                }
            }
            .padding(20)
        }
        .wafferScreen("")
        .announces(done ? "Password updated" : nil)
    }
}

// MARK: - Finish setting up (Apple / Google)

struct FinishSignUpView: View {
    @Environment(AccountStore.self) private var account
    @Binding var path: [AuthRoute]
    let pending: PendingSignUp

    @State private var fullName = ""
    @State private var mobile = ""
    @State private var acceptedTerms = false
    @State private var submitted = false
    @State private var serverError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AuthHeader(title: "Finish setting up",
                           subtitle: AppText.string("Your \(pending.provider.title) account is connected. Add your mobile number so home businesses can confirm your pickups."))
                HStack(spacing: 12) {
                    Image(systemName: pending.provider == .apple ? "apple.logo" : "g.circle.fill")
                        .font(.title2)
                        .foregroundStyle(pending.provider == .apple ? WafferTheme.ink : Color(hex: 0x4285F4))
                        .frame(width: 40, height: 40)
                        .background(WafferTheme.beige, in: .circle)
                        .decorativeIcon()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Connected with \(pending.provider.title)").font(.subheadline.weight(.semibold))
                        Text(pending.email).font(.caption).foregroundStyle(WafferTheme.muted)
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(WafferTheme.green)
                        .accessibilityHidden(true)
                }
                .wafferCard(padding: 12)

                AuthField(label: "Full name", placeholder: "Your full name", text: $fullName,
                          error: submitted && !AccountValidation.isValidName(fullName) ? "Enter your full name." : nil,
                          contentType: .name, autocapitalize: .words)
                MobileField(digits: $mobile,
                            error: submitted && !AccountValidation.isValidMobile(mobile)
                                ? "Enter an 8-digit Bahraini mobile number starting with 3 or 6." : serverError)
                InfoNote(text: "We'll text you a 6-digit code to verify this number. Sellers never see it.")
                TermsCheckbox(accepted: $acceptedTerms, error: submitted && !acceptedTerms)

                Button("Continue") {
                    submitted = true
                    guard AccountValidation.isValidName(fullName), AccountValidation.isValidMobile(mobile),
                          acceptedTerms else { return }
                    var signUp = pending
                    signUp.fullName = fullName
                    signUp.mobile = mobile
                    Task {
                        do {
                            try await account.startSignUp(signUp)
                            path.append(.verify)
                        } catch {
                            serverError = (error as? LocalizedError)?.errorDescription
                        }
                    }
                }
                .buttonStyle(.wafferPrimary)

                PromptLink(prompt: "Not you?", link: "Use another account") { path = [.signIn] }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen("")
        .onAppear { if fullName.isEmpty { fullName = pending.fullName } }
        .onChange(of: mobile) { serverError = nil }
    }
}
