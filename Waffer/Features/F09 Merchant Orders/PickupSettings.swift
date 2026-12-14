//
//  PickupSettings.swift
//  Waffer
//
//  F09 – Merchant Pickup Order Queue and Status Updates
//  Developer: Abbas Naser (202300580) · Tester: Ali Khalifa (202303526)
//
//  A seller's pickup location, opening hours and slot rules. These decide the
//  time slots customers see in Review Order (3.1) and where the business
//  appears on the map (6.2).
//

import Foundation
import CoreLocation
import Observation

/// Opening hours for a group of days, in minutes after midnight.
struct OpeningHours: Identifiable, Hashable {
    let id: String
    var title: String              // "Sat – Thu"
    var weekdays: Set<Int>         // Calendar weekday numbers: 1 = Sunday … 7 = Saturday
    var isOpen = true
    var opensAt: Int               // e.g. 600 = 10:00 AM
    var closesAt: Int              // e.g. 1380 = 11:00 PM; 0 = midnight

    /// Closing time in minutes after midnight; a midnight close (00:00) counts as the end of the day.
    var closingMinute: Int { closesAt == 0 ? 24 * 60 : closesAt }

    func timeText(_ minutes: Int) -> String {
        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        let date = Calendar.current.date(from: components) ?? .now
        return date.formatted(date: .omitted, time: .shortened)
    }

    var summary: String { isOpen ? "\(timeText(opensAt)) – \(timeText(closingMinute))" : "Closed" }
}

struct PickupSettings: Hashable {
    var isAcceptingOrders = true
    var address: String
    var latitude: Double
    var longitude: Double
    var hours: [OpeningHours]
    var slotLength = 30            // minutes
    var maxOrdersPerSlot = 5

    static let slotLengthOptions = [15, 30, 45, 60]

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    static func defaults(for business: Business) -> PickupSettings {
        PickupSettings(address: business.address, latitude: business.latitude, longitude: business.longitude,
                       hours: [
                        OpeningHours(id: "sat-thu", title: "Sat – Thu", weekdays: [7, 1, 2, 3, 4, 5],
                                     opensAt: 10 * 60, closesAt: 23 * 60),
                        OpeningHours(id: "fri", title: "Friday", weekdays: [6],
                                     opensAt: 14 * 60, closesAt: 23 * 60),
                       ])
    }

    /// Pickup times left today: every `slotLength` minutes inside the opening hours,
    /// starting at least one slot from now so the seller has time to prepare.
    func slotTimes(on now: Date = .now) -> [Date] {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: now)
        guard let today = hours.first(where: { $0.weekdays.contains(weekday) }), today.isOpen,
              slotLength > 0 else { return [] }

        let startOfDay = calendar.startOfDay(for: now)
        let minutesNow = Int(now.timeIntervalSince(startOfDay) / 60)
        let earliest = max(today.opensAt, minutesNow + slotLength)
        // Round up to the next slot, counting from opening time (10:00, 10:45, 11:30 … for 45 minutes).
        let first = today.opensAt
            + Int((Double(earliest - today.opensAt) / Double(slotLength)).rounded(.up)) * slotLength

        return stride(from: first, through: today.closingMinute - slotLength, by: slotLength).map {
            startOfDay.addingTimeInterval(Double($0) * 60)
        }
    }

    // MARK: Validation (9.5)

    enum Field: Hashable { case address, hours }

    func validationErrors() -> [Field: String] {
        var errors: [Field: String] = [:]
        if address.trimmingCharacters(in: .whitespacesAndNewlines).count < 8 {
            errors[.address] = "Enter the full address customers should come to."
        }
        if let invalid = hours.first(where: { $0.isOpen && $0.closingMinute - $0.opensAt < slotLength }) {
            errors[.hours] = "\(invalid.title): closing time must be at least one slot after opening."
        }
        return errors
    }
}

@Observable
final class PickupSettingsStore {
    private(set) var settingsByBusiness: [UUID: PickupSettings] = [:]

    /// Called after Save or the accepting switch, so customers see the change
    /// (business pin on the map 6.2, "Not taking orders" on the business page 1.6).
    var onSave: ((Business, PickupSettings) -> Void)?

    /// The demo seller account starts with the settings shown in Figma.
    init(sellerBusiness: Business = SampleData.ummAli) {
        settingsByBusiness[sellerBusiness.id] = .defaults(for: sellerBusiness)
    }

    /// nil for businesses that haven't set up pickup in the app (they use sample slots).
    func settings(for business: Business) -> PickupSettings? { settingsByBusiness[business.id] }

    func save(_ settings: PickupSettings, for business: Business) {
        settingsByBusiness[business.id] = settings
        onSave?(business, settings)
    }

    /// The "Accepting pickup orders" switch (9.1, element 2).
    func setAccepting(_ accepting: Bool, for business: Business) {
        var settings = settingsByBusiness[business.id] ?? .defaults(for: business)
        settings.isAcceptingOrders = accepting
        settingsByBusiness[business.id] = settings
        onSave?(business, settings)
    }
}
