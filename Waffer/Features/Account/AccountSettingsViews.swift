//
//  AccountSettingsViews.swift
//  Waffer
//
//  Account Management, Edit Profile, Change Password, Delete Account and Privacy.
//  Figma: Account management, Edit profile, Change password, Privacy
//  Developer: Hussain Mohammed (202402183)
//

import SwiftUI

// MARK: - Account management

struct AccountManagementView: View {
    @Environment(AccountStore.self) private var account
    @State private var showingReset = false
    @State private var showingDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let user = account.currentUser {
                    VStack(alignment: .leading, spacing: 6) {
                        DetailRow(label: "Signed in with", value: user.provider.title)
                        DetailRow(label: "Mobile", value: user.formattedMobile)
                        DetailRow(label: "Member since", value: user.createdAt.formatted(.dateTime.month(.wide).year().locale(AppText.locale)))
                    }
                    .font(.subheadline)
                    .wafferCard()
                }

                VStack(spacing: 0) {
                    SettingsRow(symbol: "person", title: "Edit profile", route: .editProfile)
                    if account.canChangePassword {
                        Divider().padding(.leading, 52)
                        SettingsRow(symbol: "key", title: "Change password", route: .changePassword)
                        Divider().padding(.leading, 52)
                        SettingsRow(symbol: "questionmark.key.filled", title: "Forgot password") { showingReset = true }
                    }
                }
                .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))

                if !account.canChangePassword, let provider = account.currentUser?.provider {
                    InfoNote(text: AppText.string("You sign in with \(provider.title), so there's no Waffer password to change."))
                }

                VStack(alignment: .leading, spacing: 8) {
                    SettingsRow(symbol: "trash", title: "Delete account", isDestructive: true) { showingDelete = true }
                        .background(WafferTheme.card, in: .rect(cornerRadius: WafferTheme.cornerRadius))
                        .overlay(RoundedRectangle(cornerRadius: WafferTheme.cornerRadius).stroke(WafferTheme.border))
                    Text("Deletes your account, points, vouchers and order history. This can't be undone.")
                        .font(.caption).foregroundStyle(WafferTheme.muted)
                }
            }
            .padding(20)
        }
        .wafferScreen("Account management")
        .sheet(isPresented: $showingReset) {
            PasswordResetSheet(email: account.currentUser?.email ?? "")
        }
        .sheet(isPresented: $showingDelete) { DeleteAccountSheet() }
    }
}

/// Forgot Password → Check Email → Set a New Password, opened while signed in.
private struct PasswordResetSheet: View {
    @Environment(\.dismiss) private var dismiss
    let email: String
    @State private var path: [AuthRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            ForgotPasswordView(path: $path, email: email, finishPasswordReset: { dismiss() })
                .navigationDestination(for: AuthRoute.self) { route in
                    switch route {
                    case .checkEmail(let email): CheckEmailView(path: $path, email: email, finishPasswordReset: { dismiss() })
                    case .resetPassword(let email): ResetPasswordView(path: $path, email: email, finishPasswordReset: { dismiss() })
                    default: EmptyView()
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { Button("Close") { dismiss() } }
                }
        }
        .tint(WafferTheme.red)
    }
}

private struct DeleteAccountSheet: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var confirmation = ""
    @State private var error: String?
    @State private var isWorking = false

    private var canDelete: Bool {
        confirmation.trimmingCharacters(in: .whitespaces).uppercased() == "DELETE"
            && (!account.canChangePassword || !password.isEmpty)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    AuthHeader(title: "Delete your account?",
                               subtitle: "You'll lose your points, vouchers, saved offers and order history. Orders that are already placed will still be prepared.",
                               icon: "exclamationmark.triangle")
                    if account.canChangePassword {
                        AuthField(label: "Password", placeholder: "Enter your password", text: $password,
                                  isSecure: true, error: error, contentType: .password)
                    }
                    AuthField(label: "Type DELETE to confirm", placeholder: "DELETE", text: $confirmation,
                              autocapitalize: .characters)
                    Button(isWorking ? "Deleting…" : "Delete account") {
                        isWorking = true
                        Task {
                            defer { isWorking = false }
                            do {
                                try await account.deleteCurrentAccount(password: password)
                                dismiss()
                            } catch {
                                self.error = (error as? LocalizedError)?.errorDescription
                            }
                        }
                    }
                    .buttonStyle(DestructiveButtonStyle())
                    .disabled(!canDelete || isWorking)
                    Button("Keep my account") { dismiss() }.buttonStyle(.wafferSecondary)
                }
                .padding(20)
            }
            .background(WafferTheme.cream.ignoresSafeArea())
            .announces(error)
            .onChange(of: password) { error = nil }
        }
        .presentationDetents([.large])
    }
}

private struct DestructiveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(WafferTheme.red.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4),
                        in: .rect(cornerRadius: 14))
    }
}

// MARK: - Edit profile

struct EditProfileView: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var fullName = ""
    @State private var email = ""
    @State private var mobile = ""
    @State private var submitted = false
    @State private var serverError: String?
    @State private var saved = false
    @State private var isWorking = false

    private var nameError: String? { AccountValidation.isValidName(fullName) ? nil : "Enter your full name." }
    private var mobileError: String? {
        AccountValidation.isValidMobile(mobile) ? nil : "Enter an 8-digit Bahraini mobile number starting with 3 or 6."
    }

    private var hasChanges: Bool {
        guard let user = account.currentUser else { return false }
        return fullName != user.fullName || email.lowercased() != user.email || mobile != user.mobile
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(account.currentUser?.initials ?? "W")
                    .wafferHeadlineFont(28)
                    .foregroundStyle(WafferTheme.red)
                    .frame(width: 80, height: 80)
                    .background(WafferTheme.redSoft, in: .circle)
                    .decorativeIcon()   // stays inside its circle; the name is in the field below
                    .frame(maxWidth: .infinity)
                AuthField(label: "Full name", placeholder: "Your full name", text: $fullName,
                          error: submitted ? (nameError ?? serverError) : nil, contentType: .name, autocapitalize: .words)
                // Email and mobile are read-only for now: both were checked at sign-up, the reset
                // code goes to the email, and a new one would need a code too (review on #77).
                AuthField(label: "Email", placeholder: "name@example.com", text: $email,
                          keyboard: .emailAddress, contentType: .emailAddress, autocapitalize: .never)
                    .disabled(true)
                    .accessibilityHint("Your email. It can't be changed here yet.")
                MobileField(digits: $mobile, error: nil)
                    .disabled(true)
                    .accessibilityHint("Your verified mobile number. It can't be changed here yet.")
                Text("Your email and mobile number were checked when you signed up, so they can't be changed here yet. Home businesses see your first name and mobile number only when you place an order.")
                    .font(.caption).foregroundStyle(WafferTheme.muted)
                if saved {
                    Label("Profile updated", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.green)
                }
                Button(isWorking ? "Saving…" : "Save changes", action: save)
                    .buttonStyle(.wafferPrimary)
                    .disabled(!hasChanges || isWorking)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen("Edit profile")
        .announces(serverError)
        .announces(saved ? "Profile updated" : nil)
        .onAppear {
            guard let user = account.currentUser, fullName.isEmpty else { return }
            fullName = user.fullName
            email = user.email
            mobile = user.mobile
        }
        .onChange(of: fullName) { serverError = nil; saved = false }
    }

    private func save() {
        submitted = true
        guard nameError == nil, !isWorking else { return }
        guard let user = account.currentUser else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                // Only the name changes; the checked email and mobile are kept as they are.
                try await account.updateProfile(fullName: fullName, email: user.email, mobile: user.mobile)
                withAnimation { saved = true }
            } catch {
                serverError = (error as? LocalizedError)?.errorDescription
            }
        }
    }
}

// MARK: - Change password

struct ChangePasswordView: View {
    @Environment(AccountStore.self) private var account
    @Environment(\.dismiss) private var dismiss

    @State private var current = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var submitted = false
    @State private var currentError: String?
    @State private var done = false
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AuthField(label: "Current password", placeholder: "Enter your current password", text: $current,
                          isSecure: true, error: currentError, contentType: .password)
                VStack(alignment: .leading, spacing: 8) {
                    AuthField(label: "New password", placeholder: "Create a new password", text: $new, isSecure: true,
                              error: submitted && !AccountValidation.isValidPassword(new)
                                ? "Use at least 8 characters, including a number."
                                : (submitted && new == current ? "Choose a password you haven't used here." : nil),
                              contentType: .newPassword)
                    PasswordRules(password: new)
                }
                AuthField(label: "Confirm new password", placeholder: "Type it again", text: $confirm, isSecure: true,
                          error: submitted && confirm != new ? "The passwords don't match." : nil,
                          contentType: .newPassword)
                if done {
                    Label("Password changed", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(WafferTheme.green)
                }
                Button(isWorking ? "Updating…" : "Update password", action: change)
                    .buttonStyle(.wafferPrimary)
                    .disabled(current.isEmpty || new.isEmpty || confirm.isEmpty || isWorking)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .wafferScreen("Change password")
        .announces(currentError)
        .announces(done ? "Password changed" : nil)
        .onChange(of: current) { currentError = nil }
    }

    private func change() {
        submitted = true
        guard AccountValidation.isValidPassword(new), confirm == new, new != current, !isWorking else { return }
        isWorking = true
        Task {
            do {
                try await account.changePassword(current: current, new: new)
                isWorking = false
                withAnimation { done = true }
                current = ""; new = ""; confirm = ""; submitted = false
                try? await Task.sleep(for: .seconds(1.2))
                dismiss()
            } catch {
                isWorking = false
                currentError = (error as? LocalizedError)?.errorDescription
            }
        }
    }
}

// MARK: - Privacy

struct PrivacyView: View {
    @Environment(AccountStore.self) private var account
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(OrderStore.self) private var orders
    @Environment(SavedOffersStore.self) private var savedOffers
    @Environment(RewardsStore.self) private var rewards

    @AppStorage(PrivacySetting.preciseLocation.rawValue) private var preciseLocation = PrivacySetting.preciseLocation.defaultValue
    @AppStorage(PrivacySetting.personalisedOffers.rawValue) private var personalisedOffers = PrivacySetting.personalisedOffers.defaultValue
    @AppStorage(PrivacySetting.usageAnalytics.rawValue) private var usageAnalytics = PrivacySetting.usageAnalytics.defaultValue

    @State private var exportURL: URL?

    var body: some View {
        List {
            Section {
                toggle(.preciseLocation, isOn: $preciseLocation)
                toggle(.personalisedOffers, isOn: $personalisedOffers)
                toggle(.usageAnalytics, isOn: $usageAnalytics)
            } footer: {
                Text("Waffer never sells your data. Home businesses only see what they need to prepare your order.")
            }
            Section("Your data") {
                if let exportURL {
                    ShareLink(item: exportURL) {
                        Label("Download my data", systemImage: "square.and.arrow.down")
                    }
                } else {
                    Label("Preparing your data…", systemImage: "hourglass")
                        .foregroundStyle(WafferTheme.muted)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .wafferScreen("Privacy")
        .syncPersonalisedOffers()   // also attached at the root of the app, so it's set at launch
        .task { exportURL = makeExport() }
    }

    private func toggle(_ setting: PrivacySetting, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label {
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(setting.title)).font(.subheadline.weight(.semibold))
                    Text(LocalizedStringKey(setting.detail)).font(.caption).foregroundStyle(WafferTheme.muted)
                }
            } icon: {
                Image(systemName: setting.symbol).foregroundStyle(WafferTheme.red)
            }
        }
        .tint(WafferTheme.red)
    }

    /// A JSON copy of the account plus a summary of activity, written to a temporary file to share.
    private func makeExport() -> URL? {
        guard let accountData = account.exportCurrentUser(),
              let accountJSON = try? JSONSerialization.jsonObject(with: accountData) else { return nil }
        let summary: [String: Any] = [
            "exportedAt": Date.now.ISO8601Format(),
            "account": accountJSON,
            "points": rewards.points,
            "tier": rewards.tier.rawValue,
            "orders": orders.orders.filter(\.placedByCurrentUser).map { order in
                ["number": order.number, "business": order.offer.business.name, "status": order.status.rawValue]
            },
            "savedOffers": savedOffers.items.map { $0.offer.title },
            "favouriteBusinesses": discovery.businesses.filter { discovery.isFavourite($0) }.map(\.name),
            "privacy": [
                "preciseLocation": preciseLocation,
                "personalisedOffers": personalisedOffers,
                "usageAnalytics": usageAnalytics,
            ],
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys])
        else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "Waffer-my-data.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
