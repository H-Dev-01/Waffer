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
    private(set) var campaigns: [RewardCampaign]

    init(sample: Bool = true) {
        campaigns = sample ? Self.sampleCampaigns() : []
    }

    func campaign(id: UUID) -> RewardCampaign? { campaigns.first { $0.id == id } }

    /// Live and paused first (newest first), then ended.
    func sortedCampaigns(now: Date = .now) -> [RewardCampaign] {
        campaigns.sorted { lhs, rhs in
            let lEnded = lhs.status(at: now) == .ended, rEnded = rhs.status(at: now) == .ended
            return lEnded == rEnded ? lhs.createdAt > rhs.createdAt : !lEnded
        }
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
        guard let index = campaigns.firstIndex(where: { $0.id == campaignID }),
              campaigns[index].status() == .live else { return }
        campaigns[index].plays += 1
        if won, campaigns[index].issued < campaigns[index].winnersCap {
            campaigns[index].issued += 1
            if campaigns[index].issued >= campaigns[index].winnersCap {
                campaigns[index].storedStatus = .ended
                campaigns[index].endReason = .capReached
                campaigns[index].endedAt = .now
            }
        }
    }

    func recordRewardUsed(campaignID: UUID) {
        guard let index = campaigns.firstIndex(where: { $0.id == campaignID }),
              campaigns[index].used < campaigns[index].issued else { return }
        campaigns[index].used += 1
    }

    // MARK: Sample data (Figma: MerchantCampaigns_Mohamed_202303626)

    private static func sampleCampaigns() -> [RewardCampaign] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }

        var spin = RewardCampaign()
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

        var scratch = RewardCampaign()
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

        var eid = RewardCampaign()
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
}
