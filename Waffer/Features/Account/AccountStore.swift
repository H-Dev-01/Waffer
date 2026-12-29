//
//  AccountStore.swift
//  Waffer
//
//  Sign-in, sign-up, verification, onboarding and profile – the customer account.
//  Developer: Hussain Mohammed (202402183)
//
//  With Firebase (BE-1, `Backend.isLive`), accounts are Firebase Auth users with
//  their profile in users/{uid}: see AccountBackend.swift. In demo mode they are
//  kept on this device, with passwords stored only as salted SHA-256 hashes, never
//  as text. The demo account from the prototype is ahmed@example.com / waffer123.
//  Debug builds also have a demo staff account for the Admin console (AUTH-4).
//

import Foundation
import CryptoKit
import Observation

enum SignInProvider: String, Codable, Hashable {
    case email, apple, google

    var title: String {
        switch self {
        case .email: "Email"
        case .apple: "Apple"
        case .google: "Google"
        }
    }
}

struct UserAccount: Codable, Hashable, Identifiable {
    var id: UUID
    var fullName: String
    var email: String
    var mobile: String                  // 8 digits after +973
    var passwordHash: String?           // nil for Apple / Google accounts
    var salt: String
    var provider: SignInProvider
    var interests: [BusinessCategory]
    var areaID: String?
    var onboardingComplete: Bool
    var createdAt: Date
    /// Waffer staff can open the Admin console (AUTH-4). Optional so accounts saved
    /// before this field existed still load; only the demo staff account sets it
    /// until staff accounts come from a backend.
    var staff: Bool? = nil
    /// The Firebase user (BE-1); nil for accounts kept only on this phone (demo mode).
    var uid: String? = nil

    var isStaff: Bool { staff == true }

    var firstName: String { fullName.split(separator: " ").first.map(String.init) ?? fullName }

    var initials: String {
        let letters = fullName.split(separator: " ").compactMap(\.first).prefix(2)
        return letters.isEmpty ? "W" : String(letters).uppercased()
    }

    /// "+973 3312 4821"
    var formattedMobile: String { AccountValidation.formatMobile(mobile) }
}

/// Details collected on Create Account (or Finish Setting Up) until the number is verified.
struct PendingSignUp: Hashable {
    var fullName: String
    var email: String
    var mobile: String
    var password: String?
    var provider: SignInProvider
}

// MARK: - Validation rules

enum AccountValidation {
    static func isValidEmail(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        return trimmed.wholeMatch(of: #/[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/#) != nil
    }

    /// Bahraini mobile numbers: 8 digits starting with 3 or 6.
    static func isValidMobile(_ digits: String) -> Bool {
        digits.count == 8 && digits.allSatisfy(\.isNumber) && (digits.hasPrefix("3") || digits.hasPrefix("6"))
    }

    static func digits(_ text: String) -> String {
        var digits = text.compactMap(\.wholeNumberValue).map(String.init).joined()   // ٣٣١٢ → 3312
        if digits.hasPrefix("973") && digits.count > 8 { digits.removeFirst(3) }
        return String(digits.prefix(8))
    }

    static func formatMobile(_ digits: String) -> String {
        guard digits.count == 8 else { return "+973 \(digits)" }
        return "+973 \(digits.prefix(4)) \(digits.suffix(4))"
    }

    static func isValidName(_ name: String) -> Bool {
        name.trimmingCharacters(in: .whitespaces).count >= 2
    }

    /// Password rules shown under the field (Create Account, Change Password).
    static func passwordChecks(_ password: String) -> (length: Bool, number: Bool) {
        (password.count >= 8, password.contains(where: \.isNumber))
    }

    static func isValidPassword(_ password: String) -> Bool {
        let checks = passwordChecks(password)
        return checks.length && checks.number
    }
}

// MARK: - Store

@Observable
final class AccountStore {
    private(set) var accounts: [UserAccount]
    private(set) var currentUser: UserAccount?

    /// The verification step for a sign-up in progress.
    private(set) var pendingSignUp: PendingSignUp?
    private(set) var verificationCode: String?
    private(set) var codeExpiresAt: Date?
    private(set) var codeSentAt: Date?
    /// Wrong codes since the last one was sent; after `maxCodeAttempts` the code is locked until Resend.
    private(set) var failedCodeAttempts = 0
    static let maxCodeAttempts = 5

    /// The Forgot password step in progress: the email the reset code was sent for,
    /// and whether that code has been entered correctly.
    private(set) var passwordResetEmail: String?
    private(set) var passwordResetVerified = false

    /// Called after sign-in or sign-out so other stores can follow (name, area, interests).
    var onUserChange: ((UserAccount?) -> Void)?

    private let defaults: UserDefaults
    private enum Keys {
        static let accounts = "account.accounts"
        static let current = "account.currentUserID"
        /// Read by F03 to show the customer's first name to the seller.
        static let firstName = ProfileKeys.firstName
    }

    enum AccountError: LocalizedError, Equatable {
        case wrongCredentials, emailTaken, mobileTaken, wrongCode, codeExpired, tooManyAttempts, wrongPassword, unknownEmail
        // Firebase (BE-1)
        case useEmail, invalidEmail, weakPassword, network, tooManyRequests, accountDisabled, sessionEnded, businessAccount

        var errorDescription: String? {
            switch self {
            case .wrongCredentials: "Email, mobile or password is incorrect."
            case .emailTaken: "An account with this email already exists. Sign in instead."
            case .mobileTaken: "This mobile number is already used by another account."
            case .wrongCode: "That code isn't right. Check the message and try again."
            case .codeExpired: "That code has expired. Tap Resend code for a new one."
            case .tooManyAttempts: "Too many wrong codes. Tap Resend code for a new one."
            case .wrongPassword: "Your current password isn't right."
            case .unknownEmail: "We couldn't find an account with that email."
            case .useEmail: "Sign in with your email address."
            case .invalidEmail: "Enter a valid email address."
            case .weakPassword: "Use at least 8 characters, including a number."
            case .network: "Couldn't connect. Check your internet connection and try again."
            case .tooManyRequests: "Too many tries. Wait a few minutes and try again."
            case .accountDisabled: "This account has been turned off. Contact Waffer support."
            case .sessionEnded: "Your session has ended. Sign in again and try once more."
            case .businessAccount: "This is a business account. Use Business sign in below."
            }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Keys.accounts),
           let saved = try? JSONDecoder().decode([UserAccount].self, from: data), !saved.isEmpty {
            accounts = saved
        } else {
            accounts = [Self.demoAccount()]
        }
        // The demo staff account is added in debug builds only (like the demo seller), also where
        // accounts were saved before AUTH-4; an older copy is replaced so it has the current details.
        accounts.removeAll { $0.id == Self.staffAccountID }
        #if DEBUG
        accounts.append(Self.demoStaffAccount())
        #endif
        let currentID = defaults.string(forKey: Keys.current).flatMap(UUID.init(uuidString:))
        currentUser = accounts.first { $0.id == currentID }
        saveFirstName()
        save()
    }

    var isSignedIn: Bool { currentUser != nil }

    // MARK: Firebase (BE-1)

    /// True once `startLiveSession()` has run with Firebase configured. Accounts then come from
    /// Firebase Auth and users/{uid}; in demo mode they stay on this phone.
    private(set) var isLive = false

    /// Forgot password: Firebase emails a link instead of the in-app code.
    var resetsByEmailLink: Bool { isLive }

    /// Called once the app is running (Backend.configure has run by then). Keeps the account
    /// shown at launch only if Firebase still has it signed in.
    func startLiveSession() async {
        guard Backend.isLive, !isLive else { return }
        isLive = true
        // Accounts kept only on this phone can't be used with Firebase.
        if currentUser != nil, currentUser?.uid == nil { setCurrent(nil) }
        switch await AccountBackend.restoreAccount() {
        case .signedIn(let account):
            cache(account)
            if account != currentUser { setCurrent(account) }
        case .signedOut:
            if currentUser != nil { setCurrent(nil) }
        case .offline(let uid):
            // No connection: keep the copy on the phone if it's the same user.
            if currentUser?.uid != uid { setCurrent(nil) }
        }
    }

    /// Keeps a copy of a Firebase account on the phone, so it shows straight away at the next launch.
    private func cache(_ account: UserAccount) {
        accounts.removeAll { $0.id == account.id }
        accounts.append(account)
        save()
    }

    // MARK: Sign in

    /// Signs in with an email address or a Bahrain mobile number (demo mode). With Firebase,
    /// accounts sign in with their email.
    func signIn(emailOrMobile: String, password: String) async throws {
        let normalised = emailOrMobile.trimmingCharacters(in: .whitespaces).lowercased()
        if isLive {
            guard AccountValidation.isValidEmail(normalised) else { throw AccountError.useEmail }
            await signUpCleanUp?.value
            let account = try await AccountBackend.signIn(email: normalised, password: password)
            cache(account)
            setCurrent(account)
            return
        }
        let mobile = AccountValidation.digits(normalised)
        let match: (UserAccount) -> Bool = AccountValidation.isValidEmail(normalised)
            ? { $0.email.lowercased() == normalised }
            : { AccountValidation.isValidMobile(mobile) && $0.mobile == mobile }
        guard let account = accounts.first(where: match),
              let hash = account.passwordHash,
              Self.hash(password, salt: account.salt) == hash else { throw AccountError.wrongCredentials }
        setCurrent(account)
    }

    /// True while a log out waits for Firebase, so Profile can show it.
    private(set) var isSigningOut = false

    func signOut() {
        guard isLive else {
            setCurrent(nil)
            return
        }
        guard !isSigningOut else { return }
        isSigningOut = true
        // Firebase first, so the orders and saved offers that follow the account restart
        // as the anonymous user, not the one who just left.
        Task {
            await AccountBackend.signOut()
            setCurrent(nil)
            isSigningOut = false
        }
    }

    // MARK: Sign up + verification

    func startSignUp(_ signUp: PendingSignUp) async throws {
        var signUp = signUp
        signUp.email = signUp.email.trimmingCharacters(in: .whitespaces).lowercased()
        let email = signUp.email
        if isLive {
            // The Firebase account is made now, so a used email shows here; the profile is saved
            // once the code is checked. Going back and changing the details replaces it.
            guard let password = signUp.password else { throw AccountError.wrongCredentials }
            await signUpCleanUp?.value
            await AccountBackend.cancelUnfinishedAccount()
            try await AccountBackend.createAuthAccount(email: email, password: password,
                                                       fullName: signUp.fullName.trimmingCharacters(in: .whitespaces))
        } else {
            guard !accounts.contains(where: { $0.email.lowercased() == email }) else { throw AccountError.emailTaken }
            guard !accounts.contains(where: { $0.mobile == signUp.mobile }) else { throw AccountError.mobileTaken }
        }
        pendingSignUp = signUp
        // A sign-up and a password reset never share one code (review on #77).
        passwordResetEmail = nil
        passwordResetVerified = false
        sendCode()
    }

    /// Creates a new 6-digit code, valid for 10 minutes. It is delivered as a local
    /// notification until an SMS provider is connected (see VerificationMessenger).
    func sendCode(now: Date = .now) {
        let code = String(format: "%06d", Int.random(in: 0...999_999))
        verificationCode = code
        codeSentAt = now
        codeExpiresAt = now.addingTimeInterval(10 * 60)
        failedCodeAttempts = 0
        VerificationMessenger.deliver(code: code)
    }

    func secondsUntilResend(now: Date = .now) -> Int {
        guard let codeSentAt else { return 0 }
        return max(0, 30 - Int(now.timeIntervalSince(codeSentAt)))
    }

    /// Checks the code and creates the account (screen Verify).
    func verify(code: String, now: Date = .now) async throws {
        guard let pendingSignUp else { throw AccountError.wrongCode }
        try checkCode(code, now: now)
        if isLive {
            var signUp = pendingSignUp
            signUp.fullName = signUp.fullName.trimmingCharacters(in: .whitespaces)
            let account = try await AccountBackend.finishAccount(signUp, createdAt: now)
            self.pendingSignUp = nil
            self.verificationCode = nil
            cache(account)
            setCurrent(account)
            return
        }

        let salt = UUID().uuidString
        let account = UserAccount(
            id: UUID(), fullName: pendingSignUp.fullName.trimmingCharacters(in: .whitespaces),
            email: pendingSignUp.email.trimmingCharacters(in: .whitespaces).lowercased(),
            mobile: pendingSignUp.mobile,
            passwordHash: pendingSignUp.password.map { Self.hash($0, salt: salt) }, salt: salt,
            provider: pendingSignUp.provider, interests: [], areaID: nil,
            onboardingComplete: false, createdAt: now)
        accounts.append(account)
        self.pendingSignUp = nil
        self.verificationCode = nil
        save()
        setCurrent(account)
    }

    /// The customer went back from the code step: the unfinished account is removed, so its
    /// email can be used again straight away.
    func cancelSignUp() {
        pendingSignUp = nil
        verificationCode = nil
        if isLive { signUpCleanUp = Task { await AccountBackend.cancelUnfinishedAccount() } }
    }

    /// Removing an unfinished account takes a moment; the next sign-up or sign-in waits for it.
    @ObservationIgnored private var signUpCleanUp: Task<Void, Never>?

    /// Shared by Verify and Forgot password: expiry first, then the attempt limit, then the code.
    private func checkCode(_ code: String, now: Date) throws {
        guard let verificationCode, let codeExpiresAt else { throw AccountError.wrongCode }
        guard now < codeExpiresAt else { throw AccountError.codeExpired }
        guard failedCodeAttempts < Self.maxCodeAttempts else { throw AccountError.tooManyAttempts }
        guard code == verificationCode else {
            failedCodeAttempts += 1
            throw failedCodeAttempts >= Self.maxCodeAttempts ? AccountError.tooManyAttempts : AccountError.wrongCode
        }
    }

    // MARK: Forgot password

    /// Checks the email exists and sends a reset code. It is delivered as a local
    /// notification until a backend sends real emails (see VerificationMessenger).
    func requestPasswordReset(email: String) async throws {
        let normalised = email.trimmingCharacters(in: .whitespaces).lowercased()
        if isLive {
            // Firebase emails a link to set a new password on its page.
            try await AccountBackend.sendPasswordReset(email: normalised)
            pendingSignUp = nil
            passwordResetEmail = normalised
            passwordResetVerified = false
            codeSentAt = .now
            return
        }
        guard accounts.contains(where: { $0.email.lowercased() == normalised }) else { throw AccountError.unknownEmail }
        // A reset and an unfinished sign-up never share one code (review on #77).
        pendingSignUp = nil
        passwordResetEmail = normalised
        passwordResetVerified = false
        sendCode()
    }

    /// Check email: the reset code proves the person owns the email before a new password is set.
    func verifyPasswordReset(code: String, now: Date = .now) throws {
        guard passwordResetEmail != nil else { throw AccountError.wrongCode }
        try checkCode(code, now: now)
        verificationCode = nil
        passwordResetVerified = true
    }

    /// Only works after `verifyPasswordReset` succeeded for the same email.
    func resetPassword(email: String, newPassword: String) {
        let normalised = email.trimmingCharacters(in: .whitespaces).lowercased()
        guard passwordResetVerified, passwordResetEmail == normalised else { return }
        passwordResetEmail = nil
        passwordResetVerified = false
        update(where: { $0.email.lowercased() == normalised }, change: { account in
            account.salt = UUID().uuidString
            account.passwordHash = Self.hash(newPassword, salt: account.salt)
        })
    }

    // MARK: Onboarding

    func completeOnboarding(interests: [BusinessCategory], areaID: String?) {
        updateCurrent { account in
            account.interests = interests
            account.areaID = areaID
            account.onboardingComplete = true
        }
        if isLive { Task { await AccountBackend.saveOnboarding(interests: interests, areaID: areaID) } }
    }

    // MARK: Profile settings

    func updateProfile(fullName: String, email: String, mobile: String) async throws {
        guard let current = currentUser else { return }
        let normalised = email.trimmingCharacters(in: .whitespaces).lowercased()
        if isLive {
            // The email is the sign-in, so it isn't changed here.
            try await AccountBackend.saveProfile(fullName: fullName.trimmingCharacters(in: .whitespaces), mobile: mobile)
            updateCurrent { account in
                account.fullName = fullName.trimmingCharacters(in: .whitespaces)
                account.mobile = mobile
            }
            return
        }
        if accounts.contains(where: { $0.id != current.id && $0.email.lowercased() == normalised }) {
            throw AccountError.emailTaken
        }
        if accounts.contains(where: { $0.id != current.id && $0.mobile == mobile }) {
            throw AccountError.mobileTaken
        }
        updateCurrent { account in
            account.fullName = fullName.trimmingCharacters(in: .whitespaces)
            account.email = normalised
            account.mobile = mobile
        }
    }

    var canChangePassword: Bool { currentUser?.provider == .email }

    func changePassword(current: String, new: String) async throws {
        if isLive {
            try await AccountBackend.changePassword(current: current, new: new)
            return
        }
        guard let user = currentUser, let hash = user.passwordHash,
              Self.hash(current, salt: user.salt) == hash else { throw AccountError.wrongPassword }
        updateCurrent { account in
            account.salt = UUID().uuidString
            account.passwordHash = Self.hash(new, salt: account.salt)
        }
    }

    /// Re-checks the password before a sensitive change (Delete Account).
    func verifyPassword(_ password: String) -> Bool {
        guard let user = currentUser, let hash = user.passwordHash else { return true }
        return Self.hash(password, salt: user.salt) == hash
    }

    /// A copy of everything Waffer keeps about the customer (Privacy · Download my data).
    func exportCurrentUser() -> Data? {
        guard var user = currentUser else { return nil }
        user.passwordHash = nil
        user.salt = ""
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(user)
    }

    /// Checks the password, deletes the account (from Firebase too when live) and signs out.
    func deleteCurrentAccount(password: String) async throws {
        guard let current = currentUser else { return }
        if isLive {
            try await AccountBackend.deleteAccount(password: password)
            accounts.removeAll { $0.id == current.id }
            save()
            setCurrent(nil)
            return
        }
        guard verifyPassword(password) else { throw AccountError.wrongPassword }
        accounts.removeAll { $0.id == current.id }
        // Keep a demo customer and the demo staff account on the device.
        if !accounts.contains(where: { !$0.isStaff }) { accounts.insert(Self.demoAccount(), at: 0) }
        #if DEBUG
        if !accounts.contains(where: { $0.id == Self.staffAccountID }) { accounts.append(Self.demoStaffAccount()) }
        #endif
        save()
        setCurrent(nil)
    }

    // MARK: Social sign-in (Apple / Google)

    /// Starts Finish Setting Up for an Apple or Google identity. If an account with
    /// that email already exists, it signs in instead and returns nil.
    func continueWithProvider(_ provider: SignInProvider, name: String, email: String) -> PendingSignUp? {
        if let existing = accounts.first(where: { $0.email.lowercased() == email.lowercased() }) {
            setCurrent(existing)
            return nil
        }
        return PendingSignUp(fullName: name, email: email, mobile: "", password: nil, provider: provider)
    }

    // MARK: Private

    private func setCurrent(_ account: UserAccount?) {
        currentUser = account
        defaults.set(account?.id.uuidString, forKey: Keys.current)
        saveFirstName()
        onUserChange?(account)
    }

    /// Keeps `profile.firstName` in step with the signed-in account, so F03 orders
    /// reach the seller with the customer's real name.
    private func saveFirstName() {
        if let currentUser { defaults.set(currentUser.firstName, forKey: Keys.firstName) }
        else { defaults.removeObject(forKey: Keys.firstName) }
    }

    private func updateCurrent(_ change: (inout UserAccount) -> Void) {
        guard let id = currentUser?.id else { return }
        update(where: { $0.id == id }, change: change)
    }

    private func update(where match: (UserAccount) -> Bool, change: (inout UserAccount) -> Void) {
        guard let index = accounts.firstIndex(where: match) else { return }
        change(&accounts[index])
        save()
        if accounts[index].id == currentUser?.id {
            currentUser = accounts[index]
            saveFirstName()
            onUserChange?(accounts[index])
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(accounts) { defaults.set(data, forKey: Keys.accounts) }
    }

    static func hash(_ password: String, salt: String) -> String {
        SHA256.hash(data: Data((salt + password).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func demoAccount() -> UserAccount {
        let salt = "waffer-demo-salt"
        return UserAccount(id: .sample(601), fullName: "Ahmed Yousif", email: "ahmed@example.com",
                           mobile: "33124821", passwordHash: hash("waffer123", salt: salt), salt: salt,
                           provider: .email, interests: [.homeFood, .sweets], areaID: Area.muharraq.id,
                           onboardingComplete: true, createdAt: .now)
    }

    static let staffAccountID = UUID.sample(602)

    /// Demo Waffer staff account (AUTH-4): signs in on the normal Sign in screen and sees
    /// "Admin console" on Profile. Customer accounts can't become staff in the app.
    /// Debug builds only. Its mobile isn't a valid Bahrain number, so it never blocks a real
    /// sign-up with "mobile taken"; staff sign in with the email.
    private static func demoStaffAccount() -> UserAccount {
        let salt = "waffer-demo-staff-salt"
        return UserAccount(id: staffAccountID, fullName: "Waffer Staff", email: "staff@waffer.bh",
                           mobile: "00000000", passwordHash: hash("waffer123", salt: salt), salt: salt,
                           provider: .email, interests: [], areaID: Area.muharraq.id,
                           onboardingComplete: true, createdAt: .now, staff: true)
    }
}
