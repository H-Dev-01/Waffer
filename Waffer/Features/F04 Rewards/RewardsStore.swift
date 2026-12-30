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
import OSLog
import FirebaseFirestore
import FirebaseAuth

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
    var id = UUID().uuidString   // the users/{uid}/activity document id when it comes from Firestore
    let title: String
    let points: Int            // + earned, − spent
    let date: Date

    /// The title is saved in English; its first word is shown in the app's language. The rest is
    /// a voucher, a code or an order and its business, and stays as written.
    var displayTitle: String {
        if let voucher = rest(after: "Redeemed ") { return AppText.string("Redeemed \(voucher)") }
        if let code = rest(after: "Promo code ") { return AppText.string("Promo code \(code)") }
        if let order = rest(after: "Pickup ") { return AppText.string("Pickup \(order)") }
        return AppText.translated(title)
    }

    private func rest(after prefix: String) -> String? {
        title.hasPrefix(prefix) ? String(title.dropFirst(prefix.count)) : nil
    }
}

/// What a spin or scratch card landed on.
enum GameOutcome: Hashable {
    case prize(percent: Int)
    case tryAgain

    var label: String {
        switch self {
        case .prize(let percent): percent == 100 ? AppText.string("Free item") : AppText.string("\(percent)% off")
        case .tryAgain: AppText.string("Try again")
        }
    }
}

@Observable
final class RewardsStore {
    private(set) var points: Int                // balance to spend
    /// Every point ever earned. Spending doesn't lower it, so redeeming can't drop a Gold member to Silver.
    private(set) var lifetimePoints: Int
    private(set) var activity: [RewardsActivity] = []
    private(set) var memberNumber: String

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
        // Demo mode: the seller hands the order over after the customer logged out, so the
        // points go to that customer and not to the empty signed-out balance.
        if !Backend.isLive, hasAccount, accountID == nil,
           let customer = lastAccountID, let saved = savedAccounts[customer] {
            let signedOut = current
            restore(saved)
            defer {
                savedAccounts[customer] = current
                restore(signedOut)
            }
            return add(amount, reason: reason)
        }
        return add(amount, reason: reason)
    }

    private func add(_ amount: Int, reason: String) -> Int {
        let added = earned(amount)
        points += added
        lifetimePoints += added
        activity.insert(RewardsActivity(title: reason, points: added, date: .now), at: 0)
        saveChange(points: added, reason: reason)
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
        saveFields(["checkInStreak": streak, "lastCheckIn": now])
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
        saveChange(points: -item.cost, reason: "Redeemed \(item.title)")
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
        saveFields(["usedPromoCodes": FieldValue.arrayUnion([normalised])])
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

    // MARK: Firestore (BE-5)
    //
    // users/{uid}: points, lifetimePoints, checkInStreak, lastCheckIn, usedPromoCodes
    // users/{uid}/activity/{id}: title, points, date (points history)
    // campaigns/{id}/plays/{uid}_{yyyy-MM-dd}: uid, day, count (plays used that day)
    //
    // Only these fields are written, merged into the documents, so the account's other
    // fields (name, role, …) are left as they are. In demo mode nothing here runs and the
    // sample balance stays.

    @ObservationIgnored private var isFollowing = false
    @ObservationIgnored private var uid: String?
    @ObservationIgnored private var followTask: Task<Void, Never>?
    /// Orders already credited on this phone, so the listener doesn't start a second credit.
    @ObservationIgnored private var creditedOrders: Set<String> = []

    /// Starts following the signed-in customer's points, history and collected orders, and
    /// follows the next account after a sign-out or sign-in (#138). Safe to call from every
    /// screen that shows points; it only starts once.
    func startFollowingIfNeeded() {
        guard Backend.isLive, !isFollowing else { return }
        isFollowing = true
        _ = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let uid = user?.uid
            Task { @MainActor in self?.follow(uid) }
        }
    }

    /// Stops following the last account and starts again for this one.
    private func follow(_ uid: String?) {
        guard uid != self.uid || followTask == nil else { return }
        followTask?.cancel()
        self.uid = uid
        creditedOrders = []
        // A live account starts from what Firestore has, not from the sample balance.
        points = 0
        lifetimePoints = 0
        streak = 0
        lastCheckIn = nil
        usedPromoCodes = []
        activity = []
        playsToday = [:]
        guard let uid else { followTask = nil; return }
        memberNumber = Self.memberNumber(for: uid)
        followTask = Task { await follow(uid: uid) }
    }

    private func follow(uid: String) async {
        async let account: Void = followAccount(uid)
        async let history: Void = followActivity(uid)
        async let collected: Void = followCollectedOrders(uid)
        _ = await (account, history, collected)
    }

    private func followAccount(_ uid: String) async {
        let query = Backend.collection(FirestorePath.users).whereField(FieldPath.documentID(), isEqualTo: uid)
        for await state in Backend.listen(to: query, { snapshot in
            snapshot.documents.first.map { RewardsAccountState($0.data()) } ?? RewardsAccountState([:])
        }) {
            points = state.points
            lifetimePoints = max(state.lifetimePoints, state.points)
            streak = state.streak
            lastCheckIn = state.lastCheckIn
            usedPromoCodes = state.usedPromoCodes
        }
    }

    private func followActivity(_ uid: String) async {
        let query = Backend.userCollection(uid, FirestorePath.activity)
            .order(by: "date", descending: true).limit(to: 50)
        for await entries in Backend.listen(to: query, { snapshot in
            snapshot.documents.compactMap { document -> RewardsActivityRow? in
                let data = document.data()
                guard let title = data["title"] as? String, let points = data["points"] as? Int,
                      let date = (data["date"] as? Timestamp)?.dateValue() else { return nil }
                return RewardsActivityRow(id: document.documentID, title: title, points: points, date: date)
            }
        }) {
            activity = entries.map { RewardsActivity(id: $0.id, title: $0.title, points: $0.points, date: $0.date) }
        }
    }

    /// 9.4: the seller's Confirm collected only changes the order's status. This customer's
    /// phone sees its order turn Collected and adds the points here, once: the history entry
    /// `order-{orderID}` is created in the same transaction, so a second phone or a second
    /// run finds it and adds nothing.
    private func followCollectedOrders(_ uid: String) async {
        let query = Backend.collection(FirestorePath.orders)
            .whereField("customerUID", isEqualTo: uid)
            .whereField("status", isEqualTo: OrderStatus.collected.rawValue)
        for await orders in Backend.listen(to: query, { snapshot in
            snapshot.documents.map { document -> CollectedOrderRow in
                let data = document.data()
                let business = (data["business"] as? [String: Any])?["name"] as? String
                return CollectedOrderRow(id: document.documentID, points: data["points"] as? Int ?? 0,
                                         number: data["number"] as? String ?? "", businessName: business ?? "")
            }
        }) {
            for order in orders where order.points > 0 && !creditedOrders.contains(order.id) {
                creditedOrders.insert(order.id)
                await credit(order, uid: uid)
            }
        }
    }

    private func credit(_ order: CollectedOrderRow, uid: String) async {
        let added = earned(order.points)
        let reason = order.businessName.isEmpty ? "Pickup \(order.number)" : "Pickup \(order.number) · \(order.businessName)"
        let entryRef = Backend.userCollection(uid, FirestorePath.activity).document("order-\(order.id)")
        let userRef = Backend.userDocument(uid)
        do {
            _ = try await Backend.db.runTransaction { transaction, errorPointer in
                do {
                    guard try !transaction.getDocument(entryRef).exists else { return nil }
                    transaction.setData(["title": reason, "points": added, "date": Date.now], forDocument: entryRef)
                    transaction.setData(["points": FieldValue.increment(Int64(added)),
                                         "lifetimePoints": FieldValue.increment(Int64(added))],
                                        forDocument: userRef, merge: true)
                    return added
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
        } catch {
            creditedOrders.remove(order.id)
            Backend.log.error("Points not added: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Saves a points change and its history entry.
    private func saveChange(points change: Int, reason: String) {
        guard Backend.isLive, let uid else { return }
        var fields: [String: Any] = ["points": FieldValue.increment(Int64(change))]
        if change > 0 { fields["lifetimePoints"] = FieldValue.increment(Int64(change)) }
        saveFields(fields)
        Backend.userCollection(uid, FirestorePath.activity)
            .addDocument(data: ["title": reason, "points": change, "date": Date.now])
    }

    /// Merges these fields into users/{uid}. setData(merge:) also works before the
    /// account document exists, and leaves every other field as it is.
    private func saveFields(_ fields: [String: Any]) {
        guard Backend.isLive, let uid else { return }
        Backend.userDocument(uid).setData(fields, merge: true) { error in
            if let error { Backend.log.error("Rewards not saved: \(error.localizedDescription, privacy: .public)") }
        }
    }

    // MARK: Accounts in demo mode (#138)
    //
    // Without Firebase every account lives on this phone, so each one keeps its own rewards
    // here: the account signed in at launch keeps the sample balance, a new account starts
    // at zero, and signing back in brings an account's rewards back. Live, the Firebase user
    // decides (follow(_:) above).

    private struct AccountRewards {
        var points: Int
        var lifetimePoints: Int
        var streak: Int
        var lastCheckIn: Date?
        var activity: [RewardsActivity]
        var playsToday: [UUID: (day: Date, count: Int)]
        var usedPromoCodes: Set<String>
        var memberNumber: String

        static func empty(memberNumber: String) -> AccountRewards {
            AccountRewards(points: 0, lifetimePoints: 0, streak: 0, lastCheckIn: nil, activity: [],
                           playsToday: [:], usedPromoCodes: [], memberNumber: memberNumber)
        }
    }

    @ObservationIgnored private var accountID: UUID?
    @ObservationIgnored private var hasAccount = false
    @ObservationIgnored private var savedAccounts: [UUID: AccountRewards] = [:]
    /// The customer who logged out last. The seller's handover adds points to them (demo mode).
    @ObservationIgnored private var lastAccountID: UUID?

    /// Call when the signed-in account changes (AccountStore.onUserChange), and once at
    /// launch with the account that is signed in. nil after a log out.
    func switchAccount(to id: UUID?) {
        guard !Backend.isLive else { return }
        guard !hasAccount || id != accountID else { return }
        if hasAccount, let accountID {
            savedAccounts[accountID] = current
            lastAccountID = accountID
        }
        let isFirst = !hasAccount
        hasAccount = true
        accountID = id
        guard let id else { restore(.empty(memberNumber: memberNumber)); return }
        if let saved = savedAccounts[id] {
            restore(saved)
        } else if !isFirst {
            restore(.empty(memberNumber: Self.memberNumber(for: id.uuidString)))
        }
        // The account signed in at launch keeps the sample rewards.
    }

    private var current: AccountRewards {
        AccountRewards(points: points, lifetimePoints: lifetimePoints, streak: streak, lastCheckIn: lastCheckIn,
                       activity: activity, playsToday: playsToday, usedPromoCodes: usedPromoCodes,
                       memberNumber: memberNumber)
    }

    private func restore(_ saved: AccountRewards) {
        points = saved.points
        lifetimePoints = saved.lifetimePoints
        streak = saved.streak
        lastCheckIn = saved.lastCheckIn
        activity = saved.activity
        playsToday = saved.playsToday
        usedPromoCodes = saved.usedPromoCodes
        memberNumber = saved.memberNumber
    }

    /// Four digits that stay the same for an account.
    static func memberNumber(for id: String) -> String {
        let value = id.unicodeScalars.reduce(UInt32(17)) { ($0 &* 31) &+ $1.value }
        return String(format: "%04d", Int(value % 9000) + 1000)
    }

    // MARK: Plays on Firestore (BE-5)

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func playDocument(_ campaign: RewardCampaign, uid: String, now: Date) -> DocumentReference {
        Backend.collection(FirestorePath.campaigns).document(campaign.id.uuidString)
            .collection(FirestorePath.plays).document("\(uid)_\(Self.dayFormatter.string(from: now))")
    }

    /// Reads how many plays this customer already used today, on any phone.
    func loadPlays(_ campaign: RewardCampaign, now: Date = .now) async {
        guard Backend.isLive, let uid = try? await Backend.ensureSignedIn() else { return }
        guard let count = try? await playDocument(campaign, uid: uid, now: now).getDocument().get("count") as? Int
        else { return }
        playsToday[campaign.id] = (now, count)
    }

    /// Reads today's plays for every live campaign, so "plays left today" matches Firestore
    /// before a game is opened.
    func loadPlays(_ campaigns: [RewardCampaign], now: Date = .now) async {
        for campaign in campaigns where campaign.status(at: now) == .live {
            await loadPlays(campaign, now: now)
        }
    }

    /// Counts one play in Firestore before the game runs, in a transaction, so the daily
    /// limit holds even with two phones. Returns false when no play is left (or it couldn't
    /// be saved). In demo mode only the local count is used.
    /// Throws when Firestore can't be reached, so the game can say so.
    func claimPlay(_ campaign: RewardCampaign, now: Date = .now) async throws -> Bool {
        guard campaign.status(at: now) == .live, playsLeft(in: campaign, now: now) > 0 else { return false }
        guard Backend.isLive, let uid = try? await Backend.ensureSignedIn() else { return true }
        let reference = playDocument(campaign, uid: uid, now: now)
        let limit = campaign.playsPerUserPerDay
        let day = Self.dayFormatter.string(from: now)
        do {
            let value = try await Backend.db.runTransaction { transaction, errorPointer in
                do {
                    let used = try transaction.getDocument(reference).get("count") as? Int ?? 0
                    guard used < limit else { return -1 }
                    transaction.setData(["uid": uid, "day": day, "count": used + 1, "updatedAt": Date.now],
                                        forDocument: reference, merge: true)
                    return used + 1
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
            guard let count = value as? Int, count > 0 else {
                playsToday[campaign.id] = (now, limit)   // used up on another phone
                return false
            }
            // play(_:) adds this play to the local count, which then matches Firestore.
            playsToday[campaign.id] = (now, count - 1)
            return true
        } catch {
            Backend.log.error("Play not saved: \(error.localizedDescription, privacy: .public)")
            throw error
        }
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

// MARK: - Plain values from Firestore listeners

/// The F04 fields of users/{uid}.
nonisolated struct RewardsAccountState: Sendable {
    var points: Int
    var lifetimePoints: Int
    var streak: Int
    var lastCheckIn: Date?
    var usedPromoCodes: Set<String>

    init(_ data: [String: Any]) {
        points = data["points"] as? Int ?? 0
        lifetimePoints = data["lifetimePoints"] as? Int ?? 0
        streak = data["checkInStreak"] as? Int ?? 0
        lastCheckIn = (data["lastCheckIn"] as? Timestamp)?.dateValue()
        usedPromoCodes = Set(data["usedPromoCodes"] as? [String] ?? [])
    }
}

nonisolated struct RewardsActivityRow: Sendable {
    let id: String
    let title: String
    let points: Int
    let date: Date
}

nonisolated struct CollectedOrderRow: Sendable {
    let id: String
    let points: Int
    let number: String
    let businessName: String
}
