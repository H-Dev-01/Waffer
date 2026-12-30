//
//  BusinessAccountStore.swift
//  Waffer
//
//  F12 – Business Account Sign-up, Plans and Approval
//  Figma: Merchant · Business account F12, Admin · Business applications
//  Developer: Hussain Mohammed (202402183)
//
//  A home business applies in four steps (owner, business, plan, verify).
//  Waffer staff approve or decline the application in the admin console; until
//  then the applicant sees its status. Demo seller: ummali@example.com / waffer123.
//
//  BE-1: with Firebase (`Backend.isLive`) applications are saved in applications/{id}
//  and followed live: staff follow all of them, an applicant only their own (the rules in
//  BE-7 allow nothing else, because applications hold emails and mobiles). The applicant
//  gets a Firebase account (users/{uid}, role seller) and signs in with it on Business
//  sign in. Approving an application also creates the seller's own business in
//  businesses/{id}. In demo mode applications stay on this device.
//

import Foundation
import Observation
import FirebaseAuth
import OSLog
import FirebaseFirestore

enum BusinessPlan: String, Codable, CaseIterable, Identifiable {
    case starter, pro, premium

    var id: Self { self }

    var title: String {
        switch self {
        case .starter: "Starter"
        case .pro: "Pro"
        case .premium: "Premium"
        }
    }

    var price: String {
        switch self {
        case .starter: "Free"
        case .pro: "BD 5"
        case .premium: "BD 15"
        }
    }

    var isFree: Bool { self == .starter }

    var commission: String {
        switch self {
        case .starter: "2.5% per sale"
        case .pro: "1.5% per sale"
        case .premium: "No commission"
        }
    }

    var commissionShort: String {
        switch self {
        case .starter: "2.5%"
        case .pro: "1.5%"
        case .premium: "0%"
        }
    }

    var badge: String? {
        switch self {
        case .starter: nil
        case .pro: "Most popular"
        case .premium: "Best visibility"
        }
    }

    var includesIntro: String? {
        switch self {
        case .starter: nil
        case .pro: "Everything in Starter, plus:"
        case .premium: "Everything in Pro, plus:"
        }
    }

    var features: [String] {
        switch self {
        case .starter:
            ["2.5% commission on each sale", "Up to 10 products a month",
             "Customers pay by BenefitPay or cash", "Sales report"]
        case .pro:
            ["Lower 1.5% commission on each sale", "Unlimited products",
             "Customers redeem points on your offers", "Delivery orders"]
        case .premium:
            ["0% commission, keep every fils", "Unlimited products",
             "Top spot: your business is shown first to buyers",
             "Customer insights: when and what customers order"]
        }
    }

    var allowsDelivery: Bool { self != .starter }

    /// "Pro · BD 5 / month"
    var summary: String { isFree ? "Starter · Free" : "\(title) · \(price) / month" }
}

enum ApplicationStatus: String, Codable {
    case pending, approved, declined
}

/// Reasons staff can give when declining (Overlay/Decline application).
enum DeclineReason: String, Codable, CaseIterable, Identifiable {
    case crMismatch = "Sijili CR doesn't match the owner"
    case crInactive = "CR is expired or not active"
    case notHomeBusiness = "Not a home business"
    case notAllowed = "Sells items not allowed on Waffer"

    var id: Self { self }

    /// The headline the applicant sees.
    var applicantTitle: String {
        switch self {
        case .crMismatch: "Sijili CR number doesn't match"
        case .crInactive: "Sijili CR isn't active"
        case .notHomeBusiness: "This doesn't look like a home business"
        case .notAllowed: "Some items aren't allowed on Waffer"
        }
    }

    func applicantDetail(cr: String) -> String {
        switch self {
        case .crMismatch:
            "The CR number \(cr) is registered to a different name. Check the number on your Sijili certificate and resubmit."
        case .crInactive:
            "The CR number \(cr) is expired or not active. Renew it on Sijili, then resubmit."
        case .notHomeBusiness:
            "Waffer is for businesses run from home. Check your business details and resubmit if this is a mistake."
        case .notAllowed:
            "Waffer only lists homemade food, sweets, bakhoor, crafts and henna. Update what you sell and resubmit."
        }
    }
}

struct BusinessApplication: Codable, Identifiable, Hashable {
    let id: UUID
    var ownerName: String
    var mobile: String
    var email: String
    var passwordHash: String?
    var salt: String
    var businessName: String
    var category: BusinessCategory
    var areaID: String
    var crNumber: String
    var offersPickup: Bool
    var offersDelivery: Bool
    var plan: BusinessPlan
    var status: ApplicationStatus
    var submittedAt: Date
    var decidedAt: Date?
    var declineReason: DeclineReason?
    var declineNote: String?
    /// The applicant's Firebase account (BE-1); nil in demo mode.
    var ownerUID: String? = nil

    var area: Area { Area.all.first { $0.id == areaID } ?? .muharraq }
    var symbol: String { category.symbol }
    var mobileVerified: Bool { true }

    var ordersText: String {
        switch (offersPickup, offersDelivery) {
        case (true, true): "Pickup and delivery"
        case (false, true): "Delivery"
        default: "Pickup"
        }
    }
}

/// The fields collected while signing up (or fixing a declined application).
struct BusinessDraft: Hashable {
    var ownerName = ""
    var mobile = ""
    var email = ""
    var password = ""
    var businessName = ""
    var category: BusinessCategory = .homeFood
    var areaID = Area.muharraq.id
    var crNumber = ""
    var offersPickup = true
    var offersDelivery = false
    var plan: BusinessPlan = .pro
    /// Set when fixing a declined application: no password or verification step.
    var resubmittingID: UUID?
}

enum BusinessValidation {
    /// Sijili commercial registration: digits, a dash and a branch number, e.g. 123456-1.
    static func isValidCR(_ cr: String) -> Bool {
        cr.trimmingCharacters(in: .whitespaces).wholeMatch(of: #/\d{4,7}-\d{1,2}/#) != nil
    }
}

@Observable
final class BusinessAccountStore {
    private(set) var applications: [BusinessApplication]
    /// The applicant signed in on this device (status screens), if any.
    private(set) var activeApplicationID: UUID?
    /// True after a seller signs in to the seller side on this device (an approved applicant's
    /// Go to my business dashboard, or the debug demo seller). Cleared when they leave it.
    private(set) var hasSellerSession: Bool
    var draft = BusinessDraft()

    private(set) var verificationCode: String?
    private(set) var codeSentAt: Date?
    private var codeExpiresAt: Date?

    private let defaults: UserDefaults
    private enum Keys {
        static let applications = "business.applications"
        static let active = "business.activeApplication"
        static let sellerSession = "business.sellerSession"
    }

    static let demoEmail = "ummali@example.com"
    static let demoPassword = "waffer123"
    /// Demo seller and sample applicants share this salt; only hashes are compared.
    private static let demoSalt = "waffer-demo-salt"
    private static let demoPasswordHash = AccountStore.hash(demoPassword, salt: demoSalt)

    enum BusinessError: LocalizedError, Equatable {
        case wrongCredentials, emailTaken, wrongCode, codeExpired
        // Firebase (BE-1)
        case noApplication, network, weakPassword, tooManyRequests

        var errorDescription: String? {
            switch self {
            case .wrongCredentials: "Email or password is incorrect."
            case .emailTaken: "A business with this email already exists. Sign in instead."
            case .wrongCode: "That code isn't right. Check the message and try again."
            case .codeExpired: "That code has expired. Tap Resend code for a new one."
            case .noApplication: "There's no business application for this email. Apply from Create account › Business account."
            case .network: "Couldn't connect. Check your internet connection and try again."
            case .weakPassword: "Use at least 8 characters, including a number."
            case .tooManyRequests: "Too many tries. Wait a few minutes and try again."
            }
        }
    }

    // MARK: Firebase (BE-1)

    /// True once `followApplications` has run with Firebase configured.
    private(set) var isLive = false

    /// Goes up when Business sign in, sign-up or sign out changes the Firebase user, so
    /// ContentView starts `followApplications` again for that user.
    private(set) var sessionVersion = 0

    /// Follows applications/{id} live until the calling task ends: all of them for staff, only
    /// the signed-in applicant's own for everyone else. Started again by ContentView whenever
    /// the account, the staff role or the business session changes.
    func followApplications(asStaff: Bool) async {
        guard Backend.isLive, let uid = try? await Backend.ensureSignedIn() else { return }
        isLive = true
        var query: Query = Backend.collection(FirestorePath.applications)
        if !asStaff { query = query.whereField("ownerUID", isEqualTo: uid) }
        for await records in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: ApplicationRecord.self)).map { (document.documentID, $0) }
            }
        }) {
            applications = records.compactMap { id, record in
                UUID(uuidString: id).flatMap { record.application(id: $0) }
            }
            save()
            if activeApplicationID != nil, activeApplication == nil { setActive(nil) }
        }
    }

    /// Saves one application to applications/{id}. Firestore keeps the write while offline.
    private func upload(_ id: UUID) {
        guard isLive, let application = application(id: id) else { return }
        do {
            try Backend.collection(FirestorePath.applications).document(id.uuidString)
                .setData(from: ApplicationRecord(application))
        } catch {
            Backend.log.error("Couldn't save the application: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Saves an approval together with the seller's own business in businesses/{id}: both are
    /// saved or neither is. `ownerUID` is what lets the seller, and nobody else, manage it.
    private func uploadApproval(_ id: UUID) {
        guard isLive, let application = application(id: id) else { return }
        guard let ownerUID = application.ownerUID else {
            Backend.log.notice("Approved an application without an account: no business was created.")
            upload(id)
            return
        }
        let business = BusinessRecord(application.newBusiness(), ownerUID: ownerUID)
        Backend.save("approved business") { batch in
            try batch.setData(from: ApplicationRecord(application), forDocument: Self.applicationDocument(id))
            try batch.setData(from: business, forDocument: Self.businessDocument(id))
        }
    }

    /// Undo right after approving: back to pending, without the business it created.
    private func uploadUndoneApproval(_ id: UUID) {
        guard isLive, let application = application(id: id) else { return }
        Backend.save("undone approval") { batch in
            try batch.setData(from: ApplicationRecord(application), forDocument: Self.applicationDocument(id))
            batch.deleteDocument(Self.businessDocument(id))
        }
    }

    private static func applicationDocument(_ id: UUID) -> DocumentReference {
        Backend.collection(FirestorePath.applications).document(id.uuidString)
    }

    private static func businessDocument(_ id: UUID) -> DocumentReference {
        Backend.collection(FirestorePath.businesses).document(id.uuidString)
    }

    /// Firebase errors in the applicant's words.
    private static func businessError(_ error: Error, fallback: BusinessError) -> BusinessError {
        if let known = error as? BusinessError { return known }
        switch AccountBackend.accountError(error, fallback: .sessionEnded) {
        case .wrongCredentials: return .wrongCredentials
        case .emailTaken: return .emailTaken
        case .weakPassword: return .weakPassword
        case .network: return .network
        case .tooManyRequests: return .tooManyRequests
        default: return fallback
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Keys.applications),
           let saved = try? JSONDecoder().decode([BusinessApplication].self, from: data) {
            applications = saved
        } else {
            applications = Self.sampleApplications()
        }
        activeApplicationID = defaults.string(forKey: Keys.active).flatMap(UUID.init(uuidString:))
        hasSellerSession = defaults.bool(forKey: Keys.sellerSession)
        if activeApplicationID != nil, activeApplication == nil { activeApplicationID = nil }
    }

    // MARK: Queries

    var activeApplication: BusinessApplication? {
        applications.first { $0.id == activeApplicationID }
    }

    func application(id: UUID) -> BusinessApplication? { applications.first { $0.id == id } }

    /// Whether this email has an approved business (Profile › Switch to seller account).
    func hasApprovedBusiness(email: String?) -> Bool {
        guard let email = email?.lowercased(), !email.isEmpty else { return false }
        return applications.contains { $0.email.lowercased() == email && $0.status == .approved }
    }

    /// Oldest first (Business applications, New tab).
    func applications(with status: ApplicationStatus) -> [BusinessApplication] {
        let filtered = applications.filter { $0.status == status }
        if status == .pending { return filtered.sorted { $0.submittedAt < $1.submittedAt } }
        return filtered.sorted { ($0.decidedAt ?? $0.submittedAt) > ($1.decidedAt ?? $1.submittedAt) }
    }

    var pendingCount: Int { applications.filter { $0.status == .pending }.count }

    // MARK: Business sign in

    /// Returns true when the seller app should open: an approved applicant, the owner of a
    /// business in Firebase, or the demo seller. For any other applicant, signs in to the
    /// application's status screen and returns false.
    @discardableResult
    func signIn(email: String, password: String) async throws -> Bool {
        let normalised = email.trimmingCharacters(in: .whitespaces).lowercased()
        let isDemoSeller = Self.isDemoSeller(email: normalised, password: password)
        if isDemoSeller, !isLive {
            setSellerSession(true)
            return true
        }
        if isLive {
            // The seller's Firebase account, then their application or business. The demo seller
            // signs in to Firebase too: the rules (BE-7) only let the owner of Umm Ali's Kitchen
            // manage it.
            await AccountBackend.finishSigningOut()
            let uid: String
            do {
                uid = try await Auth.auth().signIn(withEmail: normalised, password: password).user.uid
            } catch {
                let problem = Self.businessError(error, fallback: .wrongCredentials)
                guard isDemoSeller, problem == .wrongCredentials else { throw problem }
                // The demo seller's Firebase account isn't there yet: the seller app opens as before.
                Backend.log.notice("The demo seller has no Firebase account, so the seller app isn't signed in.")
                setSellerSession(true)
                return true
            }
            // The list on this phone only has what this phone could read, so ask for the
            // applicant's own application now that they're signed in.
            let own = try? await Backend.collection(FirestorePath.applications)
                .whereField("ownerUID", isEqualTo: uid).getDocuments(source: .server).documents
                .compactMap { document -> (String, ApplicationRecord)? in
                    (try? document.data(as: ApplicationRecord.self)).map { (document.documentID, $0) }
                }
            for (id, record) in own ?? [] {
                guard let id = UUID(uuidString: id), let application = record.application(id: id) else { continue }
                applications.removeAll { $0.id == id }
                applications.append(application)
            }
            save()
            sessionVersion += 1
            guard let application = applications.first(where: { $0.ownerUID == uid }) else {
                // An owner set in the Firebase console, like the demo seller, has no application.
                var opensSellerApp = isDemoSeller
                if !opensSellerApp { opensSellerApp = await Self.ownsBusiness(uid: uid) }
                if opensSellerApp {
                    await AccountBackend.addSellerProfileIfMissing()
                    setSellerSession(true)
                    return true
                }
                await AccountBackend.signOut()
                sessionVersion += 1
                throw own == nil ? BusinessError.network : BusinessError.noApplication
            }
            if application.status == .approved {
                setSellerSession(true)
                return true
            }
            setActive(application.id)
            return false
        }
        guard let application = applications.first(where: { $0.email.lowercased() == normalised }),
              let hash = application.passwordHash,
              AccountStore.hash(password, salt: application.salt) == hash else { throw BusinessError.wrongCredentials }
        setActive(application.id)
        return false
    }

    /// The demo seller, in debug builds only.
    private static func isDemoSeller(email: String, password: String) -> Bool {
        #if DEBUG
        return email == demoEmail && AccountStore.hash(password, salt: demoSalt) == demoPasswordHash
        #else
        return false
        #endif
    }

    /// Whether a business in Firestore belongs to this Firebase user.
    private static func ownsBusiness(uid: String) async -> Bool {
        let owned = try? await Backend.collection(FirestorePath.businesses)
            .whereField("ownerUID", isEqualTo: uid).limit(to: 1).getDocuments(source: .server)
        return owned?.documents.isEmpty == false
    }

    func signOutApplicant() {
        setActive(nil)
        draft = BusinessDraft()
        endFirebaseSession()
    }

    private func endFirebaseSession() {
        guard isLive else { return }
        Task {
            await AccountBackend.signOut()
            sessionVersion += 1
        }
    }

    // MARK: Sign-up

    func startNewApplication(name: String = "", email: String = "") {
        draft = BusinessDraft(ownerName: name, email: email)
    }

    func checkOwnerDetails() throws {
        let email = draft.email.trimmingCharacters(in: .whitespaces).lowercased()
        if email == Self.demoEmail || applications.contains(where: { $0.email.lowercased() == email && $0.id != draft.resubmittingID }) {
            throw BusinessError.emailTaken
        }
    }

    func sendCode(now: Date = .now) {
        let code = String(format: "%06d", Int.random(in: 0...999_999))
        verificationCode = code
        codeSentAt = now
        codeExpiresAt = now.addingTimeInterval(10 * 60)
        VerificationMessenger.deliver(code: code)
    }

    func secondsUntilResend(now: Date = .now) -> Int {
        guard let codeSentAt else { return 0 }
        return max(0, 30 - Int(now.timeIntervalSince(codeSentAt)))
    }

    /// Verifies the mobile number and submits the application (step 4). With Firebase the
    /// applicant's account is made here (users/{uid}, role seller).
    func verifyAndSubmit(code: String, now: Date = .now) async throws {
        guard let verificationCode, let codeExpiresAt else { throw BusinessError.wrongCode }
        guard now < codeExpiresAt else { throw BusinessError.codeExpired }
        guard code == verificationCode else { throw BusinessError.wrongCode }
        var ownerUID: String?
        if isLive && draft.resubmittingID == nil {
            ownerUID = try await createSellerAccount(now: now)
        }
        self.verificationCode = nil
        submit(now: now, ownerUID: ownerUID)
        if ownerUID != nil { sessionVersion += 1 }
    }

    /// The applicant's Firebase account and its users/{uid} profile with the seller role.
    private func createSellerAccount(now: Date) async throws -> String {
        let email = draft.email.trimmingCharacters(in: .whitespaces).lowercased()
        let name = draft.ownerName.trimmingCharacters(in: .whitespaces)
        await AccountBackend.finishSigningOut()
        do {
            let user = try await Auth.auth().createUser(withEmail: email, password: draft.password).user
            let change = user.createProfileChangeRequest()
            change.displayName = name
            try? await change.commitChanges()
            let parts = name.split(separator: " ")
            let record = UserRecord(firstName: parts.first.map(String.init) ?? name,
                                    lastName: parts.dropFirst().joined(separator: " "),
                                    email: email, phone: draft.mobile, role: .seller,
                                    areaID: draft.areaID, createdAt: now)
            try Backend.userDocument(user.uid).setData(from: record, merge: true)
            return user.uid
        } catch {
            throw Self.businessError(error, fallback: .network)
        }
    }

    /// Creates the application, or updates a declined one and sends it back for review.
    func submit(now: Date = .now, ownerUID: String? = nil) {
        var draft = draft
        // Starter has no delivery: the business takes pickup orders instead, so it never
        // ends up with no way to take orders (review on #77).
        if !draft.plan.allowsDelivery {
            draft.offersDelivery = false
            draft.offersPickup = true
        }
        if let id = draft.resubmittingID, let index = applications.firstIndex(where: { $0.id == id }) {
            applications[index].ownerName = draft.ownerName.trimmingCharacters(in: .whitespaces)
            applications[index].mobile = draft.mobile
            applications[index].email = draft.email.trimmingCharacters(in: .whitespaces).lowercased()
            if !draft.password.isEmpty {
                applications[index].salt = UUID().uuidString
                applications[index].passwordHash = AccountStore.hash(draft.password, salt: applications[index].salt)
            }
            applications[index].businessName = draft.businessName.trimmingCharacters(in: .whitespaces)
            applications[index].category = draft.category
            applications[index].areaID = draft.areaID
            applications[index].crNumber = draft.crNumber.trimmingCharacters(in: .whitespaces)
            applications[index].offersPickup = draft.offersPickup
            applications[index].offersDelivery = draft.offersDelivery
            applications[index].plan = draft.plan
            applications[index].status = .pending
            applications[index].submittedAt = now
            applications[index].decidedAt = nil
            applications[index].declineReason = nil
            applications[index].declineNote = nil
            save()
            upload(id)
            setActive(id)
        } else {
            let salt = UUID().uuidString
            let application = BusinessApplication(
                id: UUID(), ownerName: draft.ownerName.trimmingCharacters(in: .whitespaces),
                mobile: draft.mobile, email: draft.email.trimmingCharacters(in: .whitespaces).lowercased(),
                passwordHash: draft.password.isEmpty ? nil : AccountStore.hash(draft.password, salt: salt), salt: salt,
                businessName: draft.businessName.trimmingCharacters(in: .whitespaces),
                category: draft.category, areaID: draft.areaID,
                crNumber: draft.crNumber.trimmingCharacters(in: .whitespaces),
                offersPickup: draft.offersPickup, offersDelivery: draft.offersDelivery, plan: draft.plan,
                status: .pending, submittedAt: now, ownerUID: ownerUID)
            applications.append(application)
            save()
            upload(application.id)
            setActive(application.id)
        }
        self.draft = BusinessDraft()
    }

    /// Loads a declined application into the draft (Fix and resubmit).
    func beginResubmission(of application: BusinessApplication) {
        draft = BusinessDraft(ownerName: application.ownerName, mobile: application.mobile, email: application.email,
                              businessName: application.businessName, category: application.category,
                              areaID: application.areaID, crNumber: application.crNumber,
                              offersPickup: application.offersPickup, offersDelivery: application.offersDelivery,
                              plan: application.plan, resubmittingID: application.id)
    }

    /// The applicant leaves the status screen after approval (Go to my business dashboard).
    func finishApplicantSession() {
        if activeApplication?.status == .approved { setSellerSession(true) }
        setActive(nil)
    }

    /// The app is back on the customer side, so the seller session has ended. The shop's
    /// account is signed out of Firebase too (Ali's review on #139).
    func endSellerSession() {
        guard hasSellerSession else { return }
        setSellerSession(false)
        endFirebaseSession()
    }

    // MARK: Admin decisions

    /// Approves the application. With Firebase this also creates the seller's own business.
    func approve(id: UUID, now: Date = .now) {
        // Already approved (by another staff member): the seller may have changed their business.
        guard let index = applications.firstIndex(where: { $0.id == id }),
              applications[index].status != .approved else { return }
        applications[index].status = .approved
        applications[index].decidedAt = now
        applications[index].declineReason = nil
        applications[index].declineNote = nil
        save()
        uploadApproval(id)
    }

    func decline(id: UUID, reason: DeclineReason, note: String?, now: Date = .now) {
        guard let index = applications.firstIndex(where: { $0.id == id }) else { return }
        applications[index].status = .declined
        applications[index].decidedAt = now
        applications[index].declineReason = reason
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        applications[index].declineNote = trimmed.isEmpty ? nil : trimmed
        save()
        upload(id)
    }

    /// Undo from the toast: back to the New tab.
    func undoDecision(id: UUID) {
        guard let index = applications.firstIndex(where: { $0.id == id }) else { return }
        let wasApproved = applications[index].status == .approved
        applications[index].status = .pending
        applications[index].decidedAt = nil
        applications[index].declineReason = nil
        applications[index].declineNote = nil
        save()
        if wasApproved { uploadUndoneApproval(id) } else { upload(id) }
    }

    // MARK: Private

    private func setSellerSession(_ on: Bool) {
        hasSellerSession = on
        defaults.set(on, forKey: Keys.sellerSession)
    }

    private func setActive(_ id: UUID?) {
        activeApplicationID = id
        defaults.set(id?.uuidString, forKey: Keys.active)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(applications) { defaults.set(data, forKey: Keys.applications) }
    }

    /// Sample applicants sign in with their email and the demo password (waffer123),
    /// so a declined sample can be signed in to and resubmitted in testing.
    private static func sampleApplications(now: Date = .now) -> [BusinessApplication] {
        [
            BusinessApplication(id: .sample(801), ownerName: "Amina Yusuf", mobile: "33124821", email: "hello@ummali.bh",
                                passwordHash: demoPasswordHash, salt: demoSalt, businessName: "Umm Ali's Kitchen", category: .homeFood,
                                areaID: Area.muharraq.id, crNumber: "123456-1", offersPickup: true, offersDelivery: true,
                                plan: .pro, status: .pending, submittedAt: now.addingTimeInterval(-12 * 60)),
            BusinessApplication(id: .sample(802), ownerName: "Noura Ali", mobile: "36660112", email: "noura@nourascakes.bh",
                                passwordHash: demoPasswordHash, salt: demoSalt, businessName: "Noura's Cakes", category: .sweets,
                                areaID: Area.riffa.id, crNumber: "204518-2", offersPickup: true, offersDelivery: false,
                                plan: .starter, status: .pending, submittedAt: now.addingTimeInterval(-3 * 3600)),
            BusinessApplication(id: .sample(803), ownerName: "Khalid Hasan", mobile: "39874410", email: "khalid@oudalreef.bh",
                                passwordHash: demoPasswordHash, salt: demoSalt, businessName: "Oud Al Reef", category: .bakhoor,
                                areaID: Area.sitra.id, crNumber: "187733-1", offersPickup: true, offersDelivery: true,
                                plan: .premium, status: .pending, submittedAt: now.addingTimeInterval(-6 * 3600)),
        ]
    }
}
