//
//  RewardsQueries.swift
//  Waffer
//
//  F04 / F09 (Abbas Naser): read-only helpers on the shared order store, kept in
//  this feature folder so the F03 files stay as their owner wrote them.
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

    /// F09 (9.5): the times that still have room for another pickup order, counted the same
    /// way as the customer's slots in Review Order (rejected and cancelled orders free a place).
    func openPickupTimes(_ times: [Date], for business: Business, maxOrdersPerSlot: Int) -> [Date] {
        times.filter { time in
            orders.filter {
                $0.business.id == business.id && $0.pickupTime == time && $0.fulfilment == .pickup
                    && $0.status != .rejected && $0.status != .cancelled
            }.count < maxOrdersPerSlot
        }
    }
}
