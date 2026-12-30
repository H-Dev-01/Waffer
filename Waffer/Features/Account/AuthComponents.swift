//
//  AuthComponents.swift
//  Waffer
//
//  Shared pieces for the sign-in, sign-up and settings forms: labelled fields
//  with inline errors, the password show/hide eye, the Bahrain mobile field,
//  password rules, the terms checkbox and screen headers.
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

/// Serif title with an optional subtitle ("Welcome back").
struct AuthHeader: View {
    let title: String
    var subtitle: String?
    var icon: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(WafferTheme.red)
                    .frame(width: 64, height: 64)
                    .background(WafferTheme.redSoft, in: .circle)
                    .padding(.bottom, 6)
                    .decorativeIcon()
            }
            Text(AppText.translated(title)).wafferHeadlineFont(30).foregroundStyle(WafferTheme.ink)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(AppText.translated(subtitle)).font(.subheadline).foregroundStyle(WafferTheme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A labelled text or password field with the prototype's beige style and a red error state.
struct AuthField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    var error: String?
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var autocapitalize: TextInputAutocapitalization = .sentences

    @State private var revealed = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(AppText.translated(label)).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                .accessibilityHidden(true)   // VoiceOver reads it as the field's name (below)
            HStack {
                Group {
                    if isSecure && !revealed {
                        SecureField(AppText.translated(placeholder), text: $text)
                    } else {
                        TextField(AppText.translated(placeholder), text: $text)
                            .keyboardType(keyboard)
                            // A shown password must stay as typed (review on #77: waffer123 became Waffer123).
                            .textInputAutocapitalization(isSecure ? .never : autocapitalize)
                    }
                }
                .textContentType(contentType)
                .autocorrectionDisabled()
                .focused($focused)
                .accessibilityLabel(AppText.translated(label))

                if isSecure {
                    Button { revealed.toggle() } label: {
                        Image(systemName: revealed ? "eye.slash" : "eye").foregroundStyle(WafferTheme.muted)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility1)   // leaves room for the password
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(.rect)
                    }
                    .accessibilityLabel(revealed ? "Hide password" : "Show password")
                    .padding(.trailing, -10)   // the icon stays where it was; only the tap area grew
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .frame(minHeight: 52)   // grows with the text, so it isn't cut off
            .background(focused ? WafferTheme.card : WafferTheme.beige, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(error != nil || focused ? WafferTheme.red : WafferTheme.border,
                        lineWidth: error != nil || focused ? 1.5 : 1))
            .onTapGesture { focused = true }

            if let error { ErrorText(error) }
        }
    }
}

/// "+973  3312 4821" – Bahrain mobile number field. Stores 8 digits.
struct MobileField: View {
    var label = "Mobile number"
    @Binding var digits: String
    var error: String?
    /// What the field shows. The TextField writes here directly, like the other fields. It used to
    /// add the space through a computed binding while you typed, and on an iPad the digits didn't
    /// show until you left the field (#156). Now the space is added when you leave it.
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(AppText.translated(label)).font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.ink)
                .accessibilityHidden(true)   // VoiceOver reads it as the field's name (below)
            // At the largest text sizes +973 goes above the number, so all 8 digits fit.
            AdaptiveStack(spacing: 10) { _ in
                Text("+973").foregroundStyle(WafferTheme.muted)
                    .accessibilityHidden(true)
                TextField("3312 4821", text: $text)
                    .keyboardType(.numberPad)
                    .textContentType(.telephoneNumber)
                    .focused($focused)
                    .accessibilityLabel("\(AppText.translated(label)), country code +973")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .frame(minHeight: 52)
            .background(focused ? WafferTheme.card : WafferTheme.beige, in: .rect(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(error != nil || focused ? WafferTheme.red : WafferTheme.border,
                        lineWidth: error != nil || focused ? 1.5 : 1))
            if let error { ErrorText(error) }
        }
        .onChange(of: text) { _, typed in
            let number = AccountValidation.digits(typed)
            if number != digits { digits = number }
            // The typed text is only changed when something has to go: a 9th digit, a letter or a pasted +973.
            let hasExtra = typed.contains { !$0.isNumber && $0 != " " } || typed.filter(\.isNumber).count > 8
            if hasExtra { text = Self.grouped(number) }
        }
        // Filled in from outside, e.g. Edit profile or going back to change the number.
        .onChange(of: digits, initial: true) { _, number in
            if AccountValidation.digits(text) != number { text = Self.grouped(number) }
        }
        .onChange(of: focused) { _, isFocused in
            if !isFocused { text = Self.grouped(digits) }
        }
    }

    /// "33124821" → "3312 4821"
    private static func grouped(_ digits: String) -> String {
        digits.count > 4 ? "\(digits.prefix(4)) \(digits.dropFirst(4))" : digits
    }
}

/// "○ At least 8 characters  ○ Includes a number"
struct PasswordRules: View {
    let password: String

    var body: some View {
        let checks = AccountValidation.passwordChecks(password)
        VStack(alignment: .leading, spacing: 4) {
            rule("At least 8 characters", met: checks.length)
            rule("Includes a number", met: checks.number)
        }
    }

    private func rule(_ text: String, met: Bool) -> some View {
        Label {
            Text(AppText.translated(text)).font(.caption).foregroundStyle(met ? WafferTheme.green : WafferTheme.muted)
        } icon: {
            Image(systemName: met ? "checkmark.circle.fill" : "circle")
                .font(.caption)
                .foregroundStyle(met ? WafferTheme.green : WafferTheme.muted)
        }
        .accessibilityLabel("\(AppText.translated(text)), \(met ? AppText.string("met") : AppText.string("not met"))")
    }
}

/// "☐ I agree to Waffer's Terms and Privacy Policy"
struct TermsCheckbox: View {
    @Binding var accepted: Bool
    var error: Bool = false
    @State private var showingTerms = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            FormCheckbox(label: "Agree to the Terms and Privacy Policy", isOn: $accepted, error: error)
            // Side by side, or the link under the text when they don't fit (large text).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 3) { agreement }
                VStack(alignment: .leading, spacing: 4) { agreement }
            }
            .font(.subheadline)
        }
        .sheet(isPresented: $showingTerms) { TermsSheet() }
    }

    @ViewBuilder private var agreement: some View {
        Text("I agree to Waffer's").foregroundStyle(WafferTheme.muted)
        Button("Terms and Privacy Policy") { showingTerms = true }
            .fontWeight(.semibold)
            .foregroundStyle(WafferTheme.red)
    }
}

/// The square box of the two Terms lines. Uses `muted`, not `border`, which is too light to see
/// (Ali's note on #139), and has a 44 pt tap area.
struct FormCheckbox: View {
    let label: String
    @Binding var isOn: Bool
    var error = false

    var body: some View {
        Button { isOn.toggle() } label: {
            Image(systemName: isOn ? "checkmark.square.fill" : "square")
                .font(.title3)
                .foregroundStyle(isOn || error ? WafferTheme.red : WafferTheme.muted)
                .tapArea(11)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AppText.translated(label))
        .accessibilityValue(isOn ? "Ticked" : "Not ticked")
    }
}

/// "New to Waffer? **Create account**": on one line, or the link under the question when they
/// don't fit (large text).
struct PromptLink: View {
    let prompt: LocalizedStringKey
    let link: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { content }
            VStack(spacing: 4) { content }
        }
        .font(.subheadline)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var content: some View {
        Text(prompt).foregroundStyle(WafferTheme.muted)
        Button(link, action: action).fontWeight(.semibold)
    }
}

struct TermsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    section("Using Waffer", "Waffer connects you with home businesses in Bahrain. Offers, prices and pickup times are set by each business.")
                    section("Your account", "Keep your password private. You can edit or delete your account at any time in Profile → Account management.")
                    section("Your data", "We use your name and mobile number so businesses can confirm your pickups. Your location is used only while the app is open and is never shared with sellers. You can download your data from Profile → Privacy.")
                    section("Points and vouchers", "Points and vouchers have no cash value. Vouchers are valid until the date shown and can be used once.")
                }
                .padding(20)
            }
            .navigationTitle("Terms and Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(WafferTheme.red)
    }

    private func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(AppText.translated(title)).font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(AppText.translated(text)).font(.subheadline).foregroundStyle(WafferTheme.muted)
        }
    }
}

/// Apple and Google buttons stay hidden until Sign in with Apple and Google Sign-In are set up
/// for the app (BE-1, #102). Until then every tap signed in to the same sample identity.
enum SignInProviders {
    static let isConfigured = false
}

/// "—— or continue with ——"
struct OrDivider: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(WafferTheme.border).frame(height: 1)
            Text(AppText.translated(text)).font(.caption).foregroundStyle(WafferTheme.muted).fixedSize()
            Rectangle().fill(WafferTheme.border).frame(height: 1)
        }
    }
}

/// Black Apple button and outlined Google button from the prototype.
struct ProviderButton: View {
    let provider: SignInProvider
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if provider == .apple {
                    Image(systemName: "apple.logo").accessibilityHidden(true)
                } else {
                    Text("G").font(.headline.weight(.bold)).foregroundStyle(Color(hex: 0x4285F4))
                        .accessibilityHidden(true)
                }
                Text(AppText.translated(title)).font(.body.weight(.semibold))
            }
            .foregroundStyle(provider == .apple ? Color.white : WafferTheme.ink)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(provider == .apple ? Color.black : WafferTheme.card, in: .rect(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(provider == .apple ? .clear : WafferTheme.border))
        }
    }
}

/// Grey info row ("ⓘ Demo account: …").
struct InfoNote: View {
    let text: String

    var body: some View {
        Label(AppText.translated(text), systemImage: "info.circle")
            .font(.caption)
            .foregroundStyle(WafferTheme.muted)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WafferTheme.beige, in: .rect(cornerRadius: 10))
    }
}
