//
//  AccountBackend.swift
//  Waffer
//
//  BE-1 – Accounts on Firebase Auth (email and password) with the profile in users/{uid}.
//  Developer: Hussain Mohammed (202402183)
//
//  AccountStore calls this only when `Backend.isLive` is true. In demo mode accounts stay on
//  the phone, as before.
//
//  • Sign in, create account and forgot password use Firebase Auth. The mobile number is a
//    profile field: the 6-digit code step stays as it is until an SMS provider is connected.
//  • users/{uid} holds the profile (UserRecord). Profile changes are saved field by field with
//    updateData, so the rewards fields BE-5 writes are never replaced.
//  • Staff are the accounts with a staff/{uid} document (added in the Firebase console).
//  • A log out goes straight from the account to a new anonymous user, with no moment with
//    nobody signed in, so Firestore keeps every live list open and the next account starts
//    as a different user.
//

import Foundation
import CryptoKit
import FirebaseAuth
import OSLog
import FirebaseFirestore

enum AccountBackend {

    // MARK: Identity

    /// A stable UUID for a Firebase user, so the rest of the app (which keys accounts by UUID)
    /// sees the same account on every phone.
    static func accountID(for uid: String) -> UUID {
        var bytes = Array(SHA256.hash(data: Data("waffer-user-\(uid)".utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50   // version 5 style
        bytes[8] = (bytes[8] & 0x3F) | 0x80   // RFC 4122 variant
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    /// The Firebase user that belongs to a real account (not the anonymous one used while signed out).
    static var signedInUser: User? {
        guard let user = Auth.auth().currentUser, !user.isAnonymous else { return nil }
        return user
    }

    // MARK: Sign in and out

    /// Signs in and loads the profile. A missing users/{uid} (an account whose sign-up stopped
    /// before the code step) is created from what Firebase knows, so the person can still get in.
    static func signIn(email: String, password: String) async throws -> UserAccount {
        await finishSigningOut()
        do {
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            if let record = try await loadRecord(for: result.user) {
                // Business accounts (F12) sign in on Business sign in.
                guard record.role != .seller else {
                    await signOut()
                    throw AccountStore.AccountError.businessAccount
                }
                return try await account(from: record, user: result.user)
            }
            let record = UserRecord(firstName: firstName(of: result.user.displayName ?? ""),
                                    lastName: lastName(of: result.user.displayName ?? ""),
                                    email: result.user.email ?? email)
            try userDocument(result.user.uid).setData(from: record, merge: true)
            return try await account(from: record, user: result.user)
        } catch {
            throw accountError(error, fallback: .wrongCredentials)
        }
    }

    enum Restored {
        case signedIn(UserAccount)
        case signedOut
        /// Firebase still has this user, but the profile couldn't be read (no connection).
        case offline(uid: String)
    }

    /// The account that was signed in when the app last closed, if Firebase still has it and its
    /// profile exists.
    static func restoreAccount() async -> Restored {
        guard let user = signedInUser else { return .signedOut }
        do {
            if let record = try await loadRecord(for: user) {
                // A business sign-in (F12) is kept for the business screens, not the customer app.
                if record.role == .seller { return .signedOut }
                return .signedIn(try await account(from: record, user: user))
            }
        } catch {
            Backend.log.error("Couldn't load the account: \(error.localizedDescription, privacy: .public)")
            return .offline(uid: user.uid)
        }
        // A sign-up that never got past the code step: removed, so its email can be used again.
        await cancelUnfinishedAccount()
        return .signedOut
    }

    /// Leaves the account by signing in anonymously: Firebase signs the account out as part of
    /// that, so there's never a moment with nobody signed in and the shared live lists
    /// (offers, reels…) keep working (#139). With no connection it signs out the usual way.
    static func signOut() async {
        if let signOutTask { return await signOutTask.value }
        guard signedInUser != nil else { return }
        let task = Task {
            do {
                _ = try await Auth.auth().signInAnonymously()
            } catch {
                Backend.log.error("Anonymous sign-in failed: \(error.localizedDescription, privacy: .public)")
                do { try Auth.auth().signOut() }
                catch { Backend.log.error("Sign-out failed: \(error.localizedDescription, privacy: .public)") }
            }
        }
        signOutTask = task
        await task.value
        signOutTask = nil
    }

    private static var signOutTask: Task<Void, Never>?

    /// Waits for a sign-out that is still on its way, so it can't end the session that starts next.
    static func finishSigningOut() async {
        await signOutTask?.value
    }

    // MARK: Create account

    /// Creates the Firebase account before the code step, so "email already used" shows on
    /// Create account itself. The profile (users/{uid}) is written once the code is checked.
    static func createAuthAccount(email: String, password: String, fullName: String) async throws {
        await finishSigningOut()
        do {
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            let change = result.user.createProfileChangeRequest()
            change.displayName = fullName
            try? await change.commitChanges()
        } catch {
            throw accountError(error, fallback: .emailTaken)
        }
    }

    /// Writes users/{uid} for the account made by `createAuthAccount`.
    static func finishAccount(_ signUp: PendingSignUp, createdAt: Date) async throws -> UserAccount {
        guard let user = signedInUser else { throw AccountStore.AccountError.sessionEnded }
        let record = UserRecord(firstName: firstName(of: signUp.fullName), lastName: lastName(of: signUp.fullName),
                                email: signUp.email, phone: signUp.mobile, role: .customer, createdAt: createdAt)
        do {
            try userDocument(user.uid).setData(from: record, merge: true)
        } catch {
            throw accountError(error, fallback: .network)
        }
        return try await account(from: record, user: user)
    }

    /// A sign-up that was left on the code step: removes the unfinished Firebase account and
    /// anything saved for it. Only when users/{uid} was read and has no profile: a failed read
    /// (no connection) never deletes.
    /// An account older than a day is only signed out, in case it's a finished one whose profile
    /// never reached the server: signing in again writes the profile (Abbas's review on #139).
    static func cancelUnfinishedAccount() async {
        guard let user = signedInUser,
              let snapshot = try? await userDocument(user.uid).getDocument(source: .server),
              !hasProfile(snapshot) else { return }
        let isRecent = (user.metadata.creationDate ?? .distantPast) > Date.now.addingTimeInterval(-24 * 60 * 60)
        if isRecent {
            // The demo vouchers can already be there (Ali's review on #139).
            do { try await deleteData(of: user.uid) }
            catch { Backend.log.error("Couldn't remove an unfinished sign-up's data: \(error.localizedDescription, privacy: .public)") }
        }
        // Not if someone else signed in while this was waiting.
        if signedInUser?.uid == user.uid { await signOut() }
        guard isRecent else { return }
        do { try await user.delete() }
        catch { Backend.log.error("Couldn't remove an unfinished sign-up: \(error.localizedDescription, privacy: .public)") }
    }

    // MARK: Password

    /// Firebase emails a link; the new password is set on Firebase's page.
    static func sendPasswordReset(email: String) async throws {
        do {
            try await Auth.auth().sendPasswordReset(withEmail: email)
        } catch {
            // With email enumeration protection on, Firebase doesn't say when an email is unknown;
            // when it does, the customer is told.
            throw accountError(error, fallback: .network, wrongPassword: .unknownEmail)
        }
    }

    static func changePassword(current: String, new: String) async throws {
        guard let user = signedInUser, let email = user.email else { throw AccountStore.AccountError.sessionEnded }
        do {
            _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: current))
        } catch {
            throw accountError(error, fallback: .wrongPassword, wrongPassword: .wrongPassword)
        }
        do {
            try await user.updatePassword(to: new)
        } catch {
            throw accountError(error, fallback: .network)
        }
    }

    // MARK: Profile

    static func saveProfile(fullName: String, mobile: String) async throws {
        guard let user = signedInUser else { throw AccountStore.AccountError.sessionEnded }
        do {
            try await userDocument(user.uid).updateData([
                "firstName": firstName(of: fullName),
                "lastName": lastName(of: fullName),
                "phone": mobile,
            ])
            let change = user.createProfileChangeRequest()
            change.displayName = fullName
            try? await change.commitChanges()
        } catch {
            throw accountError(error, fallback: .network)
        }
    }

    static func saveOnboarding(interests: [BusinessCategory], areaID: String?) async {
        guard let user = signedInUser else { return }
        var fields: [String: Any] = ["interests": interests.map(\.rawValue)]
        if let areaID { fields["areaID"] = areaID }
        do { try await userDocument(user.uid).updateData(fields) }
        catch { Backend.log.error("Couldn't save onboarding: \(error.localizedDescription, privacy: .public)") }
    }

    // MARK: Delete account

    /// Checks the password, removes users/{uid} with its saved offers, vouchers and points history,
    /// then deletes the Firebase account. Orders stay, so sellers can finish them.
    static func deleteAccount(password: String) async throws {
        guard let user = signedInUser, let email = user.email else { throw AccountStore.AccountError.sessionEnded }
        do {
            _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
        } catch {
            throw accountError(error, fallback: .wrongPassword, wrongPassword: .wrongPassword)
        }
        do {
            try await deleteData(of: user.uid)
        } catch {
            throw accountError(error, fallback: .network)
        }
        // Switch to an anonymous user first (no moment with nobody signed in), then delete the
        // account, which no longer has to be the signed-in one.
        let deleted = user
        await signOut()
        do { try await deleted.delete() }
        catch { Backend.log.error("Couldn't delete the Firebase user: \(error.localizedDescription, privacy: .public)") }
    }

    /// Removes users/{uid} with its saved offers, vouchers and points history.
    private static func deleteData(of uid: String) async throws {
        for name in [FirestorePath.savedOffers, FirestorePath.vouchers, FirestorePath.activity] {
            let documents = try await Backend.userCollection(uid, name).getDocuments().documents
            for document in documents { try await document.reference.delete() }
        }
        try await userDocument(uid).delete()
    }

    // MARK: Sellers

    /// Writes the profile of a seller whose account was made in the Firebase console (the demo
    /// seller). Without one the account would look like an unfinished sign-up at the next launch.
    static func addSellerProfileIfMissing() async {
        guard let user = signedInUser, let email = user.email,
              let snapshot = try? await userDocument(user.uid).getDocument(source: .server),
              !hasProfile(snapshot) else { return }
        let record = UserRecord(firstName: firstName(of: user.displayName ?? ""),
                                lastName: lastName(of: user.displayName ?? ""), email: email, role: .seller)
        do { try userDocument(user.uid).setData(from: record, merge: true) }
        catch { Backend.log.error("Couldn't save the seller's profile: \(error.localizedDescription, privacy: .public)") }
    }

    // MARK: Reading the profile

    private static func userDocument(_ uid: String) -> DocumentReference { Backend.userDocument(uid) }

    /// Whether users/{uid} holds a profile. Other features can write to the document first (the
    /// demo vouchers do), so existing isn't enough: a profile always has an email.
    private static func hasProfile(_ snapshot: DocumentSnapshot) -> Bool {
        snapshot.exists && snapshot.get("email") is String
    }

    private static func loadRecord(for user: User) async throws -> UserRecord? {
        let snapshot = try await userDocument(user.uid).getDocument()
        guard hasProfile(snapshot) else { return nil }
        return try snapshot.data(as: UserRecord.self)
    }

    /// Staff are the accounts listed in staff/{uid}.
    private static func isStaff(_ uid: String) async -> Bool {
        (try? await Backend.collection(FirestorePath.staff).document(uid).getDocument().exists) ?? false
    }

    private static func account(from record: UserRecord, user: User) async throws -> UserAccount {
        let staff = await isStaff(user.uid)
        return UserAccount(
            id: accountID(for: user.uid),
            fullName: [record.firstName, record.lastName].filter { !$0.isEmpty }.joined(separator: " "),
            email: record.email, mobile: record.phone ?? "",
            passwordHash: nil, salt: "", provider: .email,
            interests: record.interests.compactMap(BusinessCategory.init(rawValue:)),
            areaID: record.areaID,
            // Onboarding always saves an area, so an account with one has finished it.
            onboardingComplete: record.areaID != nil,
            createdAt: record.createdAt,
            staff: staff ? true : nil,
            uid: user.uid)
    }

    private static func firstName(of fullName: String) -> String {
        fullName.trimmingCharacters(in: .whitespaces).split(separator: " ").first.map(String.init) ?? ""
    }

    private static func lastName(of fullName: String) -> String {
        fullName.trimmingCharacters(in: .whitespaces).split(separator: " ").dropFirst().joined(separator: " ")
    }

    // MARK: Errors

    /// Firebase errors in the customer's words.
    static func accountError(_ error: Error, fallback: AccountStore.AccountError,
                             wrongPassword: AccountStore.AccountError = .wrongCredentials) -> AccountStore.AccountError {
        if let known = error as? AccountStore.AccountError { return known }
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain, let code = AuthErrorCode(rawValue: nsError.code) else {
            // Firestore's "unavailable" (14): no connection.
            if nsError.domain == FirestoreErrorDomain, nsError.code == 14 { return .network }
            return fallback
        }
        switch code {
        case .wrongPassword, .invalidCredential, .userNotFound: return wrongPassword
        case .emailAlreadyInUse: return .emailTaken
        case .invalidEmail: return .invalidEmail
        case .weakPassword: return .weakPassword
        case .networkError: return .network
        case .tooManyRequests: return .tooManyRequests
        case .userDisabled: return .accountDisabled
        case .requiresRecentLogin: return .sessionEnded
        default: return fallback
        }
    }
}
