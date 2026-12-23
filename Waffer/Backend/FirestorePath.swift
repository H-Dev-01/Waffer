//
//  FirestorePath.swift
//  Waffer
//
//  Collection names from the backend plan (16 Dec), in one place so every
//  feature reads and writes the same structure. Owners per collection are in
//  the plan's "Data structure" table.
//

import FirebaseFirestore

enum FirestorePath {

    // MARK: Top-level collections

    /// users/{uid}: name, phone, role, interests, area, points (Hussain M., BE-1).
    static let users = "users"
    /// businesses/{id}: business profile, location, pickup settings (Ali F01/F06, Abbas F09).
    static let businesses = "businesses"
    /// offers/{id}: prices, end date, photo URL, status (Mohamed F05, Hasan F07).
    static let offers = "offers"
    /// orders/{id}: customer, business, items, status, pickup code, payment (Husain F03, Abbas F09, Hussain M. F11).
    static let orders = "orders"
    /// reels/{id}: video URL, likes, saves (Hasan F02).
    static let reels = "reels"
    /// posts/{id}: merchant posts and insights (Mohamed F13).
    static let posts = "posts"
    /// campaigns/{id}: reward campaigns (Mohamed F10, Abbas F04).
    static let campaigns = "campaigns"
    /// applications/{id}: business applications (Hussain M. F12).
    static let applications = "applications"
    /// reports/{id}: content reports (Hasan F07).
    static let reports = "reports"
    /// staff/{uid}: who can open the Admin console (Hussain M.).
    static let staff = "staff"
    /// counters/{name}: shared running numbers. counters/orders `last` is the last order
    /// number given out, so two customers never get the same one (Husain F03).
    static let counters = "counters"

    // MARK: Sub-collections

    /// users/{uid}/savedOffers (Husain F08).
    static let savedOffers = "savedOffers"
    /// users/{uid}/vouchers (Abbas F04).
    static let vouchers = "vouchers"
    /// users/{uid}/activity: points history (Abbas F04).
    static let activity = "activity"
    /// businesses/{id}/menu: items the business makes (Ali F01).
    static let menu = "menu"
    /// businesses/{id}/slots/{epochSeconds}: how many pickup orders each time has (Husain F03).
    static let slots = "slots"
    /// reels/{id}/comments (Hasan F02).
    static let comments = "comments"
    /// campaigns/{id}/plays: game plays and winners (Mohamed F10, Abbas F04).
    static let plays = "plays"
}

extension Backend {

    /// A top-level collection, e.g. `Backend.collection(FirestorePath.offers)`.
    static func collection(_ name: String) -> CollectionReference {
        db.collection(name)
    }

    /// users/{uid}
    static func userDocument(_ uid: String) -> DocumentReference {
        db.collection(FirestorePath.users).document(uid)
    }

    /// A sub-collection of a user, e.g. `Backend.userCollection(uid, FirestorePath.savedOffers)`.
    static func userCollection(_ uid: String, _ name: String) -> CollectionReference {
        userDocument(uid).collection(name)
    }
}
