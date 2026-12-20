//
//  Backend.swift
//  Waffer
//
//  BE-0 shared setup: starts Firebase, decides between live data and demo
//  (sample) data, and signs the phone in so Firestore rules see a user.
//  Every feature's backend card (BE-1 to BE-7) builds on this file.
//
//  Rules for every feature:
//  • Check `Backend.isLive` before reading or writing Firestore. In demo mode
//    keep using SampleData, so demos never break (no internet, no plist).
//  • Use `FirestorePath` for collection names, never a typed string.
//  • Upload photos and videos with `CloudinaryUploader`, never with an API secret.
//  • Shared records (Records.swift) and this folder change only through BE-0:
//    ask Husain if you need a new field.
//

import Foundation
import OSLog
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

enum Backend {

    enum Mode: String {
        /// Firestore and Cloudinary are used.
        case live
        /// Only SampleData is used: no plist in the app, or demo mode turned on.
        case demo
    }

    /// Set once by `configure()`.
    private(set) static var mode: Mode = .demo

    static var isLive: Bool { mode == .live }

    /// Set this UserDefaults key to true to force demo mode (sample data only),
    /// for example for a demo on a phone with no internet.
    static let demoModeKey = "waffer.backend.demoMode"

    nonisolated static let log = Logger(subsystem: "Husain.Waffer", category: "Backend")

    /// Call once when the app starts (WafferApp.init).
    static func configure(bundle: Bundle = .main) {
        guard FirebaseApp.app() == nil else { return }
        guard bundle.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            mode = .demo
            log.notice("GoogleService-Info.plist is missing: running on sample data (demo mode).")
            return
        }
        FirebaseApp.configure()
        mode = UserDefaults.standard.bool(forKey: demoModeKey) ? .demo : .live
        log.info("Firebase configured. Mode: \(Backend.mode.rawValue, privacy: .public)")
    }

    /// The shared Firestore database. Only use it when `isLive` is true.
    static var db: Firestore { Firestore.firestore() }

    /// The signed-in user's id, if anyone is signed in.
    static var currentUserID: String? {
        isLive ? Auth.auth().currentUser?.uid : nil
    }

    /// Signs in when the app is live, and logs a failure instead of throwing (used at app start).
    static func signInIfLive() async {
        guard isLive else { return }
        do { try await ensureSignedIn() }
        catch { log.error("Sign-in failed: \(error.localizedDescription, privacy: .public)") }
    }

    /// Makes sure someone is signed in so Firestore rules allow reads and writes.
    /// Until BE-1 adds real accounts this signs in anonymously; after BE-1, a real
    /// signed-in account is kept and nothing changes.
    /// Two callers at app start (the app and the seeder) share one sign-in, so only one
    /// anonymous user is created.
    private static var signInTask: Task<String, Error>?

    @discardableResult
    static func ensureSignedIn() async throws -> String {
        if let user = Auth.auth().currentUser { return user.uid }
        if let signInTask { return try await signInTask.value }
        let task = Task { try await Auth.auth().signInAnonymously().user.uid }
        signInTask = task
        defer { signInTask = nil }
        let uid = try await task.value
        log.info("Signed in anonymously.")
        return uid
    }
}

// MARK: - Live updates

extension Backend {

    /// Follows a Firestore query live. Each change is turned into plain values by
    /// `transform` (run where Firestore delivers it) and handed to the `for await` loop.
    /// The listener is removed when the loop's task ends, e.g. when a `.task` view goes away.
    ///
    ///     for await offers in Backend.listen(to: query, { snapshot in
    ///         snapshot.documents.compactMap { try? $0.data(as: OfferRecord.self) }
    ///     }) { … }
    static func listen<Value: Sendable>(to query: Query,
                                        _ transform: @escaping @Sendable (QuerySnapshot) -> Value) -> AsyncStream<Value> {
        AsyncStream { continuation in
            let registration = query.addSnapshotListener { snapshot, error in
                if let error {
                    Backend.log.error("Listener failed: \(error.localizedDescription, privacy: .public)")
                    return
                }
                guard let snapshot else { return }
                continuation.yield(transform(snapshot))
            }
            let listener = ListenerHandle(registration)
            continuation.onTermination = { _ in listener.remove() }
        }
    }
}

/// Lets the stream remove its Firestore listener when it ends.
nonisolated final class ListenerHandle: @unchecked Sendable {
    private let registration: ListenerRegistration

    init(_ registration: ListenerRegistration) { self.registration = registration }

    func remove() { registration.remove() }
}
