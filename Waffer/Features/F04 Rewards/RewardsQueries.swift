//
//  RewardsQueries.swift
//  Waffer
//
//  F04 / F09 (Abbas Naser): read-only helpers on the shared stores, kept in
//  this feature folder so the F03 and F10 files stay as their owners wrote them.
//

import Foundation

extension OrderStore {
    /// F04: vouchers still valid, soonest expiry first.
    func walletVouchers(now: Date = .now) -> [Voucher] {
        vouchers
            .filter { ($0.expiresAt ?? .distantFuture) > now }
            .sorted { ($0.expiresAt ?? .distantFuture) < ($1.expiresAt ?? .distantFuture) }
    }

    /// F09: the seller's incoming and past pickup orders, including ones the customer cancelled
    /// (they move to Done, so an order the seller saw doesn't just vanish).
    func merchantOrders(for business: Business) -> [PickupOrder] {
        orders.filter { $0.business.id == business.id }
    }
}

extension CampaignStore {
    /// F04: the seller's campaigns as customers see them, with the business filled in.
    func customerCampaigns(sellerBusiness: Business, now: Date = .now) -> [RewardCampaign] {
        sortedCampaigns(now: now).map { campaign in
            var campaign = campaign
            if campaign.business == nil { campaign.business = sellerBusiness }
            return campaign
        }
    }
}

extension RewardCampaign {
    /// F04: prize ladder as percentages, same rule as `prizeLadderText`.
    var prizePercents: [Int] {
        Array(Self.prizeOptions.filter { $0 < topPrizePercent && $0 >= 5 }.suffix(2)) + [topPrizePercent]
    }
}
