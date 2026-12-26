//
//  CampaignStore.swift
//  Waffer
//
//  F10 – Merchant Reward Campaign and Eligibility Settings
//  Developer: Mohamed Aswad (202303626)
//
//  The seller's Play & Win campaigns. F04 (Abbas Naser) lists
//  `playableCampaigns()` in the customers' Play & Win screen and calls
//  `recordPlay(campaignID:won:)` / `recordRewardUsed(campaignID:)`.
//

import Foundation
import Observation

@Observable
final class CampaignStore {
    /// The signed-in seller's campaigns (10.1).
    private(set) var campaigns: [RewardCampaign]
    /// Campaigns run by other home businesses – customers see these in Play & Win (F04).
    private(set) var otherBusinessCampaigns: [RewardCampaign]

    init(sample: Bool = true) {
        campaigns = sample ? Self.sampleCampaigns() : []
        otherBusinessCampaigns = sample ? Self.otherSampleCampaigns() : []
    }

    func campaign(id: UUID) -> RewardCampaign? {
        campaigns.first { $0.id == id } ?? otherBusinessCampaigns.first { $0.id == id }
    }

    /// Everything a customer can see in Play & Win (4.6): live campaigns first, then ones
    /// that can't be played right now (paused, or ended in the last two weeks).
    func customerCampaigns(sellerBusiness: Business, now: Date = .now) -> [RewardCampaign] {
        let all = campaigns.map { campaign -> RewardCampaign in
            var campaign = campaign
            if campaign.business == nil { campaign.business = sellerBusiness }
            return campaign
        } + otherBusinessCampaigns
        let twoWeeksAgo = now.addingTimeInterval(-14 * 86_400)
        return all
            .filter { $0.status(at: now) != .ended || ($0.endedAt ?? $0.endOfValidity) > twoWeeksAgo }
            .sorted { lhs, rhs in
                let left = lhs.status(at: now) == .live, right = rhs.status(at: now) == .live
                return left == right ? lhs.validUntil < rhs.validUntil : left
            }
    }

    /// Applies a change to a campaign in either list.
    private func update(_ id: UUID, _ change: (inout RewardCampaign) -> Void) {
        if let index = campaigns.firstIndex(where: { $0.id == id }) {
            change(&campaigns[index])
        } else if let index = otherBusinessCampaigns.firstIndex(where: { $0.id == id }) {
            change(&otherBusinessCampaigns[index])
        }
    }

    /// Live and paused first (newest first), then ended.
    func sortedCampaigns(now: Date = .now) -> [RewardCampaign] {
        let order: [CampaignStatus] = [.live, .paused, .ended]
        return campaigns.sorted { lhs, rhs in
            let left = order.firstIndex(of: lhs.status(at: now)) ?? 0
            let right = order.firstIndex(of: rhs.status(at: now)) ?? 0
            return left == right ? lhs.createdAt > rhs.createdAt : left < right
        }
    }

    /// Eligibility for F04 (review on #60): the campaign is live and the customer still has
    /// plays left today. F04 counts the customer's plays and passes them in.
    func canPlay(campaignID: UUID, playsToday: Int, now: Date = .now) -> Bool {
        campaign(id: campaignID)?.allowsPlay(playsToday: playsToday, now: now) ?? false
    }

    /// Whether a reward won in this campaign can be used on an order of `orderTotal`
    /// (the campaign's minimum order). F03/F04 call this before applying the voucher.
    func rewardApplies(campaignID: UUID, orderTotal: Double) -> Bool {
        campaign(id: campaignID)?.rewardApplies(toOrderTotal: orderTotal) ?? true
    }

    /// Campaigns customers can play right now (F04, screen 4.6).
    func playableCampaigns(now: Date = .now) -> [RewardCampaign] {
        campaigns.filter { $0.status(at: now) == .live }
    }

    // MARK: Seller actions

    /// Launches a new campaign or saves edited rules (screen 10.2).
    func save(_ campaign: RewardCampaign) {
        if let index = campaigns.firstIndex(where: { $0.id == campaign.id }) {
            campaigns[index] = campaign
        } else {
            var campaign = campaign
            campaign.storedStatus = .live
            campaign.createdAt = .now
            campaigns.append(campaign)
        }
    }

    /// Pause stops new plays; rewards already won stay valid (screen 10.3).
    func togglePause(id: UUID) {
        guard let index = campaigns.firstIndex(where: { $0.id == id }),
              campaigns[index].status() != .ended else { return }
        campaigns[index].storedStatus = campaigns[index].storedStatus == .paused ? .live : .paused
    }

    func end(id: UUID) {
        guard let index = campaigns.firstIndex(where: { $0.id == id }) else { return }
        campaigns[index].storedStatus = .ended
        campaigns[index].endReason = .endedBySeller
        campaigns[index].endedAt = .now
    }

    // MARK: Customer activity (F04)

    func recordPlay(campaignID: UUID, won: Bool) {
        update(campaignID) { campaign in
            guard campaign.status() == .live else { return }
            campaign.plays += 1
            if won, campaign.issued < campaign.winnersCap {
                campaign.issued += 1
                if campaign.issued >= campaign.winnersCap {
                    campaign.storedStatus = .ended
                    campaign.endReason = .capReached
                    campaign.endedAt = .now
                }
            }
        }
    }

    func recordRewardUsed(campaignID: UUID) {
        update(campaignID) { campaign in
            if campaign.used < campaign.issued { campaign.used += 1 }
        }
    }

    // MARK: Sample data (Figma: MerchantCampaigns_Mohamed_202303626)

    private static func sampleCampaigns() -> [RewardCampaign] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }

        // A fixed id, so plays saved in Firestore (BE-5) are still found after a restart.
        var spin = RewardCampaign(id: .sample(403))
        spin.linkedOfferID = SampleData.machboos.id
        spin.linkedOfferTitle = SampleData.machboos.title
        spin.linkedOfferEnds = calendar.startOfDay(for: SampleData.machboos.endsAt)
        spin.linkedOfferPrice = SampleData.machboos.originalPrice
        spin.gameType = .spinWheel
        spin.topPrizePercent = 20
        spin.winnersCap = 100
        spin.playsPerUserPerDay = 2
        spin.minimumOrder = 2.000
        spin.validUntil = calendar.startOfDay(for: SampleData.machboos.endsAt)
        spin.plays = 214
        spin.issued = 38
        spin.used = 21
        spin.createdAt = day(-3)

        var scratch = RewardCampaign(id: .sample(404))
        scratch.linkedOfferID = UUID()
        scratch.linkedOfferTitle = "Free mahashi"
        scratch.linkedOfferEnds = day(10)
        scratch.linkedOfferPrice = 1.500
        scratch.gameType = .scratchCard
        scratch.topPrizePercent = 100
        scratch.winnersCap = 50
        scratch.playsPerUserPerDay = 1
        scratch.minimumOrder = 3.000
        scratch.validUntil = day(10)
        scratch.storedStatus = .paused
        scratch.plays = 61
        scratch.issued = 12
        scratch.used = 9
        scratch.createdAt = day(-6)

        var eid = RewardCampaign(id: .sample(405))
        eid.linkedOfferID = UUID()
        eid.linkedOfferTitle = "Eid sweets"
        eid.linkedOfferEnds = day(-20)
        eid.linkedOfferPrice = 4.000
        eid.gameType = .spinWheel
        eid.topPrizePercent = 25
        eid.winnersCap = 100
        eid.validUntil = day(-20)
        eid.storedStatus = .ended
        eid.endReason = .capReached
        eid.endedAt = day(-22)
        eid.plays = 640
        eid.issued = 100
        eid.used = 87
        eid.createdAt = day(-40)

        return [spin, scratch, eid]
    }

    /// Other businesses' campaigns (Figma: PlayAndWin_Abbas_202300580).
    private static func otherSampleCampaigns() -> [RewardCampaign] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }

        var scratch = RewardCampaign(id: .sample(401))
        scratch.business = SampleData.lugaimat
        scratch.linkedOfferID = SampleData.lugaimatBox.id
        scratch.linkedOfferTitle = "Free date bites box"
        scratch.linkedOfferEnds = day(12)
        scratch.linkedOfferPrice = SampleData.lugaimatBox.originalPrice
        scratch.gameType = .scratchCard
        scratch.topPrizePercent = 100
        scratch.winnersCap = 80
        scratch.playsPerUserPerDay = 1
        scratch.minimumOrder = 0
        scratch.validUntil = day(12)
        scratch.plays = 130
        scratch.issued = 22
        scratch.createdAt = day(-2)

        var bakhoor = RewardCampaign(id: .sample(402))
        bakhoor.business = SampleData.noorBakhoor
        bakhoor.linkedOfferID = SampleData.bakhoor.id
        bakhoor.linkedOfferTitle = "Bakhoor sets"
        bakhoor.linkedOfferEnds = day(6)
        bakhoor.linkedOfferPrice = SampleData.bakhoor.originalPrice
        bakhoor.gameType = .spinWheel
        bakhoor.topPrizePercent = 25
        bakhoor.winnersCap = 50
        bakhoor.validUntil = day(6)
        bakhoor.storedStatus = .ended
        bakhoor.endReason = .capReached
        bakhoor.endedAt = day(-1)
        bakhoor.plays = 310
        bakhoor.issued = 50
        bakhoor.used = 31
        bakhoor.createdAt = day(-9)

        return [scratch, bakhoor]
    }
}
