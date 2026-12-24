//
//  MapCardInfo.swift
//  Waffer
//
//  F06 – What the map's cards and pins add to a business: driving time,
//  and "accepting orders now".
//  Developer: Ali Khalifa (202303526) · Tester: Hussain Mohammed (202402183)
//

import Foundation
import MapKit
import Observation

/// Driving times from a starting point to the businesses, asked from Apple Maps.
/// A business without an answer yet (offline, or no route) simply shows no time.
@Observable
final class TravelTimes {
    private var seconds: [String: TimeInterval] = [:]

    /// Starting points within about 100 m share one answer, so small location changes don't ask again.
    static func originKey(_ origin: CLLocation) -> String {
        String(format: "%.3f,%.3f", origin.coordinate.latitude, origin.coordinate.longitude)
    }

    private func key(_ business: Business, _ origin: CLLocation) -> String {
        "\(Self.originKey(origin))>\(business.id)>\(business.latitude),\(business.longitude)"
    }

    /// "8 min drive", "1 h 5 min drive", or nil while unknown.
    func text(to business: Business, from origin: CLLocation) -> String? {
        guard let time = seconds[key(business, origin)] else { return nil }
        let minutes = max(1, Int((time / 60).rounded()))
        if minutes < 60 { return "\(minutes) min drive" }
        return "\(minutes / 60) h \(minutes % 60) min drive"
    }

    /// Asks one at a time for the businesses not answered yet. Apple Maps limits how often
    /// it can be asked, so the map only passes the cards near the one in view.
    func load(_ businesses: [Business], from origin: CLLocation) async {
        for business in businesses {
            let key = key(business, origin)
            if Task.isCancelled { return }
            if seconds[key] != nil { continue }
            let request = MKDirections.Request()
            request.source = MKMapItem(location: origin, address: nil)
            request.destination = MKMapItem(location: business.location, address: nil)
            request.transportType = .automobile
            do {
                seconds[key] = try await MKDirections(request: request).calculateETA().expectedTravelTime
            } catch let error as MKError where error.code == .loadingThrottled {
                return   // asked too often: try again on the next card
            } catch {
                continue
            }
        }
    }
}

extension Business {
    /// Whether an order can be placed right now: the business takes orders and, when the
    /// seller has pickup settings (F09), the switch is on and a pickup time is left today.
    func isAcceptingOrders(with settings: PickupSettings?, at now: Date = .now) -> Bool {
        guard isTakingOrders else { return false }
        guard let settings else { return true }
        return settings.isAcceptingOrders && !settings.slotTimes(on: now).isEmpty
    }
}
