//
//  MapCardInfo.swift
//  Waffer
//
//  F06 – What the map's cards and pins add to a business: estimated driving time,
//  directions and "accepting orders now".
//  Developer: Ali Khalifa (202303526) · Tester: Hussain Mohammed (202402183)
//

import Foundation
import CoreLocation

/// Driving time and directions. Apple Maps gives no driving routes in Bahrain, so the
/// time is an estimate from the distance and directions open in Google Maps.
enum DrivingEstimate {
    /// Roads are longer than the straight line between two points.
    private static let roadFactor = 1.3
    /// About 35 km/h in town.
    private static let metresPerMinute = 35_000.0 / 60
    /// Time to set off and park.
    private static let extraMinutes = 2.0

    /// "about 8 min drive", "about 1 h 5 min drive".
    static func text(straightLine metres: CLLocationDistance) -> String {
        let minutes = Int((metres * roadFactor / metresPerMinute + extraMinutes).rounded())
        if AppText.isArabic { return arabicText(minutes: minutes).replacingOccurrences(of: " ", with: "\u{00A0}") }
        let time = minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
        // Non-breaking spaces, so a card's line never splits the time.
        return "about \(time) drive".replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    /// "نحو 8 دقائق بالسيارة", "نحو ساعة و5 دقائق بالسيارة".
    private static func arabicText(minutes: Int) -> String {
        let hours = minutes / 60, rest = minutes % 60
        var parts: [String] = []
        if hours > 0 { parts.append(AppText.arabicCount(hours, one: "ساعة", two: "ساعتين", few: "ساعات", many: "ساعة")) }
        if rest > 0 || hours == 0 {
            parts.append(AppText.arabicCount(rest, one: "دقيقة", two: "دقيقتين", few: "دقائق", many: "دقيقة"))
        }
        return "نحو \(parts.joined(separator: " و")) بالسيارة"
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

    /// Google Maps driving directions from where the customer is: the app if installed, else the web.
    var drivingDirectionsURL: URL? {
        URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(latitude),\(longitude)&travelmode=driving")
    }
}
