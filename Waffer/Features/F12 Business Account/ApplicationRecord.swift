//
//  ApplicationRecord.swift
//  Waffer
//
//  BE-1 – How a business application (F12) is stored in applications/{id}.
//  Developer: Hussain Mohammed (202402183)
//
//  Plain values only, so it reads well in the Firebase console. The applicant's password is
//  never stored here: it belongs to their Firebase account (ownerUID).
//

import Foundation

nonisolated struct ApplicationRecord: Codable, Sendable {
    var ownerName: String
    var mobile: String
    var email: String
    /// The applicant's Firebase account (users/{uid}, role seller).
    var ownerUID: String?
    var businessName: String
    /// BusinessCategory raw value, e.g. "Home food".
    var category: String
    /// Area.id, e.g. "muharraq".
    var areaID: String
    var crNumber: String
    var offersPickup: Bool
    var offersDelivery: Bool
    /// BusinessPlan raw value: starter, pro or premium.
    var plan: String
    /// ApplicationStatus raw value: pending, approved or declined.
    var status: String
    var submittedAt: Date
    var decidedAt: Date?
    /// DeclineReason raw value.
    var declineReason: String?
    var declineNote: String?
}

extension ApplicationRecord {
    init(_ application: BusinessApplication) {
        self.init(ownerName: application.ownerName, mobile: application.mobile, email: application.email,
                  ownerUID: application.ownerUID, businessName: application.businessName,
                  category: application.category.rawValue, areaID: application.areaID,
                  crNumber: application.crNumber, offersPickup: application.offersPickup,
                  offersDelivery: application.offersDelivery, plan: application.plan.rawValue,
                  status: application.status.rawValue, submittedAt: application.submittedAt,
                  decidedAt: application.decidedAt, declineReason: application.declineReason?.rawValue,
                  declineNote: application.declineNote)
    }

    /// The app's model for this record. Nil when a stored value isn't one the app knows.
    func application(id: UUID) -> BusinessApplication? {
        guard let category = BusinessCategory(rawValue: category),
              let plan = BusinessPlan(rawValue: plan),
              let status = ApplicationStatus(rawValue: status) else { return nil }
        return BusinessApplication(
            id: id, ownerName: ownerName, mobile: mobile, email: email,
            passwordHash: nil, salt: "", businessName: businessName, category: category, areaID: areaID,
            crNumber: crNumber, offersPickup: offersPickup, offersDelivery: offersDelivery, plan: plan,
            status: status, submittedAt: submittedAt, decidedAt: decidedAt,
            declineReason: declineReason.flatMap(DeclineReason.init(rawValue:)), declineNote: declineNote,
            ownerUID: ownerUID)
    }
}

// MARK: - The approved seller's business

extension BusinessApplication {
    /// The business staff create by approving this application (businesses/{id}). It has the
    /// application's id, so one application can never make two businesses.
    ///
    /// It starts without a menu, offers or reviews. The application only asks for an area, so
    /// the pin is the middle of that area until the seller saves an address in Pickup settings.
    func newBusiness(approvedAt: Date = .now) -> Business {
        var fulfilment: Set<Fulfilment> = []
        if offersPickup { fulfilment.insert(.pickup) }
        if offersDelivery { fulfilment.insert(.delivery) }
        return Business(id: id, name: businessName, owner: ownerName, category: category, area: area,
                        address: area.name, latitude: area.latitude, longitude: area.longitude,
                        // Gregorian, also on a phone set to the Islamic calendar.
                        sinceYear: Calendar(identifier: .gregorian).component(.year, from: approvedAt),
                        rating: 0, reviewCount: 0, isRegistered: true, fulfilment: fulfilment)
    }
}
