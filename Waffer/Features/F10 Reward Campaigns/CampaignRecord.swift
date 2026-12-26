//
//  CampaignRecord.swift
//  Waffer
//
//  BE-6 – how a Play & Win campaign is stored in Firestore (campaigns/{id}).
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//
//  The seller writes the rules and the status. `plays` and `issued` are only ever raised by
//  one, by the phone of the customer who played, so two customers at once are both counted.
//  How many plays each customer has left is in campaigns/{id}/plays (BE-5 – Abbas Naser).
//

import Foundation
import FirebaseFirestore

nonisolated struct CampaignRecord: Codable, Sendable {
    /// businesses/{id}
    var businessID: String

    // Rules (screen 10.2)
    /// offers/{id}
    var linkedOfferID: String?
    var linkedOfferTitle: String
    var linkedOfferEnds: Date?
    var linkedOfferPrice: Double
    /// GameType raw value, e.g. "Spin wheel".
    var gameType: String
    var topPrizePercent: Int
    var winnersCap: Int
    var playsPerUserPerDay: Int
    var minimumOrder: Double
    var validUntil: Date

    // State and counters (screen 10.3)
    /// CampaignStatus raw value: "Live", "Paused" or "Ended". Reaching the cap or the last day
    /// also ends a campaign; that is worked out from the fields above, not written.
    var status: String
    /// "endedBySeller", when the seller ended it.
    var endReason: String?
    var endedAt: Date?
    var plays: Int
    var issued: Int
    var used: Int
    var createdAt: Date
}

/// The app models are main-actor types, so converting to and from them happens on the main actor.
@MainActor
extension CampaignRecord {
    static let endedBySeller = "endedBySeller"

    init(_ campaign: RewardCampaign, business: Business) {
        self.init(businessID: business.id.uuidString,
                  linkedOfferID: campaign.linkedOfferID?.uuidString, linkedOfferTitle: campaign.linkedOfferTitle,
                  linkedOfferEnds: campaign.linkedOfferEnds, linkedOfferPrice: campaign.linkedOfferPrice,
                  gameType: campaign.gameType.rawValue, topPrizePercent: campaign.topPrizePercent,
                  winnersCap: campaign.winnersCap, playsPerUserPerDay: campaign.playsPerUserPerDay,
                  minimumOrder: campaign.minimumOrder, validUntil: campaign.validUntil,
                  status: campaign.storedStatus.rawValue,
                  endReason: campaign.endReason == .endedBySeller ? Self.endedBySeller : nil,
                  endedAt: campaign.endedAt, plays: campaign.plays, issued: campaign.issued,
                  used: campaign.used, createdAt: campaign.createdAt)
    }

    /// Only the rules, for saving an edit: the counters may have changed on customers' phones
    /// since the seller opened the form.
    var rules: [String: Any] {
        func value(_ value: Any?) -> Any { value ?? FieldValue.delete() }
        return ["linkedOfferID": value(linkedOfferID), "linkedOfferTitle": linkedOfferTitle,
                "linkedOfferEnds": value(linkedOfferEnds.map(Timestamp.init(date:))), "linkedOfferPrice": linkedOfferPrice,
                "gameType": gameType, "topPrizePercent": topPrizePercent, "winnersCap": winnersCap,
                "playsPerUserPerDay": playsPerUserPerDay, "minimumOrder": minimumOrder,
                "validUntil": Timestamp(date: validUntil)]
    }

    /// nil when the id or the game is not one this version of the app knows.
    func campaign(id: UUID, business: Business) -> RewardCampaign? {
        guard let gameType = GameType(rawValue: gameType), let status = CampaignStatus(rawValue: status) else { return nil }
        var campaign = RewardCampaign(id: id)
        campaign.business = business
        campaign.linkedOfferID = linkedOfferID.flatMap { UUID(uuidString: $0) }
        campaign.linkedOfferTitle = linkedOfferTitle
        campaign.linkedOfferEnds = linkedOfferEnds
        campaign.linkedOfferPrice = linkedOfferPrice
        campaign.gameType = gameType
        campaign.topPrizePercent = topPrizePercent
        campaign.winnersCap = winnersCap
        campaign.playsPerUserPerDay = playsPerUserPerDay
        campaign.minimumOrder = minimumOrder
        campaign.validUntil = validUntil
        campaign.storedStatus = status
        campaign.endReason = endReason == Self.endedBySeller ? .endedBySeller : nil
        campaign.endedAt = endedAt
        campaign.plays = max(plays, 0)
        // Two customers can win the last reward at the same moment; the seller still sees "100 of 100".
        campaign.issued = min(max(issued, 0), winnersCap)
        campaign.used = max(used, 0)
        campaign.createdAt = createdAt
        return campaign
    }
}
