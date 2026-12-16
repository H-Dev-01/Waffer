//
//  AccountStore.swift
//  Waffer
//
//  Sign-in, sign-up, verification, onboarding and profile – the customer account.
//  Developer: Hussain Mohammed (202402183)
//
//  Accounts are kept on this device until the app has a backend. Passwords are
//  stored only as salted SHA-256 hashes, never as text. The demo account from
//  the prototype is ahmed@example.com / waffer123, and the demo staff account
//  for the Admin console (AUTH-4, debug builds) is staff@waffer.bh / waffer123.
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
        var digits = text.filter(\.isNumber)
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

    // MARK: Sign in

    /// Signs in with an email address or a Bahrain mobile number.
    func signIn(emailOrMobile: String, password: String) throws {
        let normalised = emailOrMobile.trimmingCharacters(in: .whitespaces).lowercased()
        let mobile = AccountValidation.digits(normalised)
        let match: (UserAccount) -> Bool = AccountValidation.isValidEmail(normalised)
            ? { $0.email.lowercased() == normalised }
            : { AccountValidation.isValidMobile(mobile) && $0.mobile == mobile }
        guard let account = accounts.first(where: match),
              let hash = account.passwordHash,
              Self.hash(password, salt: account.salt) == hash else { throw AccountError.wrongCredentials }
        setCurrent(account)
    }

    func signOut() {
        setCurrent(nil)
    }

    // MARK: Sign up + verification

    func startSignUp(_ signUp: PendingSignUp) throws {
        var signUp = signUp
        signUp.email = signUp.email.trimmingCharacters(in: .whitespaces).lowercased()
        let email = signUp.email
        guard !accounts.contains(where: { $0.email.lowercased() == email }) else { throw AccountError.emailTaken }
        guard !accounts.contains(where: { $0.mobile == signUp.mobile }) else { throw AccountError.mobileTaken }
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
    func verify(code: String, now: Date = .now) throws {
        guard let pendingSignUp else { throw AccountError.wrongCode }
        try checkCode(code, now: now)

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

    func cancelSignUp() {
        pendingSignUp = nil
        verificationCode = nil
    }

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
    func requestPasswordReset(email: String) throws {
        let normalised = email.trimmingCharacters(in: .whitespaces).lowercased()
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
    }

    // MARK: Profile settings

    func updateProfile(fullName: String, email: String, mobile: String) throws {
        guard let current = currentUser else { return }
        let normalised = email.trimmingCharacters(in: .whitespaces).lowercased()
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

    var canChangePassword: Bool { currentUser?.passwordHash != nil }

    func changePassword(current: String, new: String) throws {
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

    /// Removes the account from this device and signs out.
    func deleteCurrentAccount() {
        guard let current = currentUser else { return }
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
