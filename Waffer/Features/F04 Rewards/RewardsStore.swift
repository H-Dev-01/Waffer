//
//  RewardsStore.swift
//  Waffer
//
//  F04 – Mini-Game and Reward Claim/Redemption
//  Developer: Abbas Naser (202300580) · Tester: Mohamed Aswad (202303626)
//
//  Waffer points, membership tier, daily check-in, the voucher catalogue and
//  Play & Win plays. Vouchers go to the wallet in OrderStore, where Review
//  Order (3.1) applies them; campaign rules come from F10.
//

import Foundation
import Observation

enum MembershipTier: String {
    case silver = "Silver"
    case gold = "Gold"

    static let goldThreshold = 3000

    var benefits: [String] {
        switch self {
        case .silver: ["Points on every order", "Member-only offers", "Birthday treat"]
        case .gold: ["1.5× points everywhere", "Early access to new home businesses", "Priority support"]
        }
    }
}

/// A voucher customers can buy with points (4.2).
struct CatalogueVoucher: Identifiable, Hashable {
    let id: UUID
    let title: String
    let business: Business
    let cost: Int              // points
    let amount: Double         // BD off the order
    let symbol: String
}

struct RewardsActivity: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let points: Int            // + earned, − spent
    let date: Date
}

/// What a spin or scratch card landed on.
enum GameOutcome: Hashable {
    case prize(percent: Int)
    case tryAgain

    var label: String {
        switch self {
        case .prize(let percent): percent == 100 ? "Free item" : "\(percent)% off"
        case .tryAgain: "Try again"
        }
    }
}

@Observable
final class RewardsStore {
    private(set) var points: Int                // balance to spend
    /// Every point ever earned. Spending doesn't lower it, so redeeming can't drop a Gold member to Silver.
    private(set) var lifetimePoints: Int
    private(set) var activity: [RewardsActivity] = []
    let memberNumber: String

    // Daily check-in (4.1, element 4)
    private(set) var streak: Int                // check-ins in the current 7-day run
    private(set) var lastCheckIn: Date?
    static let checkInPoints = 20
    static let streakBonus = 100

    // Plays per campaign per day (4.6, element 3)
    private var playsToday: [UUID: (day: Date, count: Int)] = [:]

    /// Promo codes already used (4.1 quick action).
    private var usedPromoCodes: Set<String> = []

    let catalogue: [CatalogueVoucher]

    init(points: Int = 2450, streak: Int = 3, lastCheckIn: Date? = Calendar.current.date(byAdding: .day, value: -1, to: .now),
         memberNumber: String = "2047", catalogue: [CatalogueVoucher] = RewardsStore.sampleCatalogue(),
         lifetimePoints: Int? = nil) {
        self.points = points
        self.lifetimePoints = lifetimePoints ?? points
        self.streak = streak
        self.lastCheckIn = lastCheckIn
        self.memberNumber = memberNumber
        self.catalogue = catalogue
        activity = [RewardsActivity(title: "Redeemed Halwa sample box", points: -750,
                                    date: .now.addingTimeInterval(-3 * 86_400))]
    }

    // MARK: Tier

    var tier: MembershipTier { lifetimePoints >= MembershipTier.goldThreshold ? .gold : .silver }
    var pointsToGold: Int { max(0, MembershipTier.goldThreshold - lifetimePoints) }
    var progressToGold: Double { min(1, Double(lifetimePoints) / Double(MembershipTier.goldThreshold)) }

    /// Gold members earn 1.5× points everywhere (the Gold benefit in 4.1).
    static let goldMultiplier = 1.5

    /// The points a customer at their current tier gets for `base` points.
    func earned(_ base: Int) -> Int {
        tier == .gold ? Int((Double(base) * Self.goldMultiplier).rounded()) : base
    }

    // MARK: Points

    /// Adds `amount` points, 1.5× for Gold members, and returns what was added.
    @discardableResult
    func addPoints(_ amount: Int, reason: String) -> Int {
        guard amount > 0 else { return 0 }
        let added = earned(amount)
        points += added
        lifetimePoints += added
        activity.insert(RewardsActivity(title: reason, points: added, date: .now), at: 0)
        return added
    }

    // MARK: Daily check-in

    func hasCheckedInToday(now: Date = .now) -> Bool {
        lastCheckIn.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false
    }

    /// Day of the 7-day run shown as "today" (1…7).
    func currentStreakDay(now: Date = .now) -> Int {
        if hasCheckedInToday(now: now) { return max(streak, 1) }
        return isStreakAlive(now: now) ? streak % 7 + 1 : 1
    }

    /// Days already ticked in the current run.
    func completedDays(now: Date = .now) -> Int {
        if hasCheckedInToday(now: now) { return streak }
        return isStreakAlive(now: now) ? streak % 7 : 0
    }

    private func isStreakAlive(now: Date) -> Bool {
        guard let lastCheckIn,
              let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) else { return false }
        return Calendar.current.isDate(lastCheckIn, inSameDayAs: yesterday)
    }

    /// +20 points; the 7th day in a row adds a 100-point bonus. Returns the points earned.
    @discardableResult
    func checkIn(now: Date = .now) -> Int {
        guard !hasCheckedInToday(now: now) else { return 0 }
        streak = currentStreakDay(now: now)
        lastCheckIn = now
        var base = Self.checkInPoints
        if streak == 7 { base += Self.streakBonus }
        return addPoints(base, reason: streak == 7 ? "Daily check-in · 7-day bonus" : "Daily check-in")
    }

    // MARK: Redeem points (4.2 – 4.5)

    enum RedeemError: Error, Equatable { case notEnoughPoints(needed: Int) }

    func canAfford(_ item: CatalogueVoucher) -> Bool { points >= item.cost }

    /// Spends the points and returns the voucher for the wallet, valid for 30 days.
    func redeem(_ item: CatalogueVoucher, now: Date = .now) throws -> Voucher {
        guard points >= item.cost else { throw RedeemError.notEnoughPoints(needed: item.cost - points) }
        points -= item.cost
        activity.insert(RewardsActivity(title: "Redeemed \(item.title)", points: -item.cost, date: now), at: 0)
        return Voucher(title: item.title, amount: item.amount, businessID: item.business.id,
                       businessName: item.business.name,
                       expiresAt: Calendar.current.date(byAdding: .day, value: 30, to: now))
    }

    // MARK: Promo codes

    enum PromoResult: Equatable { case added(Int), alreadyUsed, invalid }

    func applyPromoCode(_ code: String) -> PromoResult {
        let normalised = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let codes = ["WAFFER50": 50, "HOMEMADE100": 100]
        guard let value = codes[normalised] else { return .invalid }
        guard !usedPromoCodes.contains(normalised) else { return .alreadyUsed }
        usedPromoCodes.insert(normalised)
        return .added(addPoints(value, reason: "Promo code \(normalised)"))
    }

    // MARK: Play & Win (4.6 – 4.9)

    func playsLeft(in campaign: RewardCampaign, now: Date = .now) -> Int {
        let used = playsToday[campaign.id].flatMap { Calendar.current.isDate($0.day, inSameDayAs: now) ? $0.count : nil } ?? 0
        return max(0, campaign.playsPerUserPerDay - used)
    }

    /// Total plays left today across every playable campaign (4.6, element 3).
    func totalPlaysLeft(in campaigns: [RewardCampaign], now: Date = .now) -> Int {
        campaigns.filter { $0.status(at: now) == .live }.reduce(0) { $0 + playsLeft(in: $1, now: now) }
    }

    /// The wheel's six segments: the campaign's prizes with "Try again" in between.
    static func segments(for campaign: RewardCampaign) -> [GameOutcome] {
        let prizes = campaign.prizePercents.map { GameOutcome.prize(percent: $0) }
        guard !prizes.isEmpty else { return Array(repeating: .tryAgain, count: 6) }
        return (0..<6).map { $0 % 2 == 0 ? prizes[($0 / 2) % prizes.count] : .tryAgain }
    }

    /// Uses one play and decides the outcome. Bigger prizes are rarer; nothing is won
    /// once the campaign's winners cap is reached.
    func play(_ campaign: RewardCampaign, now: Date = .now) -> GameOutcome? {
        guard campaign.status(at: now) == .live, playsLeft(in: campaign, now: now) > 0 else { return nil }
        let left = playsLeft(in: campaign, now: now)
        playsToday[campaign.id] = (now, campaign.playsPerUserPerDay - left + 1)

        guard campaign.issued < campaign.winnersCap else { return .tryAgain }
        // A prize is a share of the linked offer's price: with no price there's nothing to win.
        guard campaign.linkedOfferPrice > 0 else { return .tryAgain }
        let prizes = campaign.prizePercents
        let roll = Double.random(in: 0..<1)
        // 40% chance to win; among wins: smallest 55%, middle 30%, top 15%.
        guard roll < 0.4 else { return .tryAgain }
        let pick = Double.random(in: 0..<1)
        switch prizes.count {
        case 3: return .prize(percent: pick < 0.55 ? prizes[0] : pick < 0.85 ? prizes[1] : prizes[2])
        case 2: return .prize(percent: pick < 0.7 ? prizes[0] : prizes[1])
        default: return .prize(percent: prizes.last ?? campaign.topPrizePercent)
        }
    }

    /// The voucher saved to the wallet after a win, valid 7 days (or until the campaign's validity).
    static func voucher(for outcome: GameOutcome, in campaign: RewardCampaign, now: Date = .now) -> Voucher? {
        guard case .prize(let percent) = outcome, campaign.linkedOfferPrice > 0 else { return nil }
        let sevenDays = Calendar.current.date(byAdding: .day, value: 7, to: now) ?? now
        let businessName = campaign.business?.name ?? "the business"
        let title = percent == 100
            ? (campaign.linkedOfferTitle.lowercased().hasPrefix("free") ? campaign.linkedOfferTitle
                                                                        : "Free item at \(businessName)")
            : "\(percent)% off at \(businessName)"
        // One second before midnight, so dates show the campaign's last day, not the day after.
        return Voucher(title: title,
                       amount: campaign.linkedOfferPrice * Double(percent) / 100,
                       businessID: campaign.business?.id, businessName: campaign.business?.name,
                       code: "WFR-SPIN-\(Int.random(in: 1000...9999))",
                       expiresAt: min(sevenDays, campaign.endOfValidity.addingTimeInterval(-1)), campaignID: campaign.id,
                       minimumOrder: campaign.minimumOrder)
    }

    // MARK: Sample catalogue (Figma: Redeem points / Vouchers)

    static func sampleCatalogue() -> [CatalogueVoucher] {
        [
            CatalogueVoucher(id: .sample(501), title: "Free date bites box", business: SampleData.lugaimat,
                             cost: 600, amount: 3.000, symbol: "birthday.cake"),
            CatalogueVoucher(id: .sample(502), title: "Halwa sample box", business: SampleData.baitAlHalwa,
                             cost: 750, amount: 1.500, symbol: "shippingbox"),
            CatalogueVoucher(id: .sample(503), title: "20% off a machboos tray", business: SampleData.ummAli,
                             cost: 900, amount: 1.200, symbol: "fork.knife"),
            CatalogueVoucher(id: .sample(504), title: "15% off a bakhoor set", business: SampleData.noorBakhoor,
                             cost: 1400, amount: 1.800, symbol: "flame"),
            CatalogueVoucher(id: .sample(505), title: "30% off a Sadu bag", business: SampleData.saduByFatima,
                             cost: 2200, amount: 4.200, symbol: "bag"),
        ]
    }
}
