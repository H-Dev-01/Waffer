//
//  RewardCampaign.swift
//  Waffer
//
//  F10 – Merchant Reward Campaign and Eligibility Settings
//  Developer: Mohamed Aswad (202303626) · Tester: Hasan Abbas (202305766)
//
//  A Play & Win campaign linked to one live offer. Every rule limits what
//  the campaign can cost the seller: winners cap, plays per user per day,
//  minimum order and a validity date no later than the offer's end date.
//

import Foundation

enum GameType: String, CaseIterable, Identifiable, Hashable {
    case spinWheel = "Spin wheel"
    case scratchCard = "Scratch card"

    var id: Self { self }

    /// Name shown on the campaign card ("Spin & win · …").
    var cardName: String { self == .spinWheel ? "Spin & win" : "Scratch card" }
}

enum CampaignStatus: String, Hashable {
    case live = "Live"
    case paused = "Paused"
    case ended = "Ended"
}

enum CampaignEndReason: Hashable {
    case capReached, endedBySeller, expired
}

struct RewardCampaign: Identifiable, Hashable {
    let id: UUID

    /// The business running it; nil means the signed-in seller's business.
    var business: Business?

    // Rules (screen 10.2)
    var linkedOfferID: UUID?
    var linkedOfferTitle = ""
    var linkedOfferEnds: Date?
    var linkedOfferPrice: Double = 0
    var gameType: GameType = .spinWheel
    var topPrizePercent = 20
    var winnersCap = 100
    var playsPerUserPerDay = 2
    var minimumOrder: Double = 2.000
    var validUntil: Date = Calendar.current.startOfDay(for: .now)

    // State and counters (screen 10.3)
    var storedStatus: CampaignStatus = .live
    var endReason: CampaignEndReason?
    var endedAt: Date?
    var plays = 0
    var issued = 0
    var used = 0
    var createdAt: Date = .now

    init(id: UUID = UUID()) { self.id = id }

    static let prizeOptions = [5, 10, 15, 20, 25, 50, 100]

    /// The campaign ends by itself when the cap is reached or the reward validity passes.
    func status(at now: Date = .now) -> CampaignStatus {
        if storedStatus == .ended || issued >= winnersCap { return .ended }
        if endOfValidity <= now { return .ended }
        return storedStatus
    }

    func effectiveEndReason(at now: Date = .now) -> CampaignEndReason? {
        if let endReason { return endReason }
        if issued >= winnersCap { return .capReached }
        if endOfValidity <= now { return .expired }
        return nil
    }

    var endOfValidity: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: validUntil)) ?? validUntil
    }

    var title: String { "\(gameType.cardName) · \(linkedOfferTitle.prefix(1).lowercased() + linkedOfferTitle.dropFirst())" }

    var topPrizeText: String { topPrizePercent == 100 ? "Free item" : "\(topPrizePercent)% off" }

    /// Prize percentages on the wheel or card, smallest first, ending with the top prize.
    var prizePercents: [Int] {
        Array(Self.prizeOptions.filter { $0 < topPrizePercent && $0 >= 5 }.suffix(2)) + [topPrizePercent]
    }

    /// Smaller prizes on the wheel / card, ending with the top prize: "5% · 10% · 20% · free drink".
    var prizeLadderText: String {
        let lower = Self.prizeOptions.filter { $0 < topPrizePercent && $0 >= 5 }.suffix(2).map { "\($0)%" }
        return (lower + [topPrizePercent == 100 ? "free item" : "\(topPrizePercent)%"]).joined(separator: " · ")
    }

    /// Value of one top prize: the linked offer's price × the prize percentage.
    var prizeValue: Double { linkedOfferPrice * Double(topPrizePercent) / 100 }

    /// The most the campaign can cost the seller (screen 10.2, element 7).
    var maximumCost: Double { prizeValue * Double(winnersCap) }

    var progress: Double { winnersCap > 0 ? min(1, Double(issued) / Double(winnersCap)) : 0 }

    // MARK: Validation (screen 10.2)

    enum Field: Hashable { case offer, cap, plays, minimumOrder, validity }

    func validationErrors(now: Date = .now) -> [Field: String] {
        var errors: [Field: String] = [:]
        if linkedOfferID == nil { errors[.offer] = "Choose one of your live offers." }
        if !(1...1000).contains(winnersCap) {
            errors[.cap] = "Between 1 and 1,000 winners."
        } else if winnersCap < issued {
            errors[.cap] = "Can't be lower than the \(issued) rewards already issued."
        }
        if !(1...10).contains(playsPerUserPerDay) { errors[.plays] = "Between 1 and 10 plays a day." }
        if minimumOrder < 0 { errors[.minimumOrder] = "Can't be negative." }

        let today = Calendar.current.startOfDay(for: now)
        if Calendar.current.startOfDay(for: validUntil) < today {
            errors[.validity] = "Must be today or later."
        } else if let ends = linkedOfferEnds,
                  Calendar.current.startOfDay(for: validUntil) > Calendar.current.startOfDay(for: ends) {
            errors[.validity] = "Must be on or before the offer's end date (\(ends.formatted(.dateTime.day().month(.abbreviated))))."
        }
        return errors
    }

    func isValid(now: Date = .now) -> Bool { validationErrors(now: now).isEmpty }

    // MARK: Eligibility (used by F04 through CampaignStore)

    /// A customer can play while the campaign is live and they have plays left today.
    func allowsPlay(playsToday: Int, now: Date = .now) -> Bool {
        status(at: now) == .live && playsToday < playsPerUserPerDay
    }

    /// A won reward only applies to an order of at least the minimum order (compared in fils).
    func rewardApplies(toOrderTotal total: Double) -> Bool {
        Int((total * 1000).rounded()) >= Int((minimumOrder * 1000).rounded())
    }

    mutating func link(to offer: MerchantOffer) {
        linkedOfferID = offer.id
        linkedOfferTitle = offer.title
        linkedOfferEnds = offer.endDate
        // The full price is what a prize is worth; fall back to the offer price if it's the only one.
        linkedOfferPrice = offer.originalPrice ?? offer.offerPrice ?? 0
    }
}
