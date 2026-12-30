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
import OSLog
import FirebaseFirestore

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
        if AppText.isArabic {
            return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: AppText.language.locale))
        }
        return date.formatted(date: .omitted, time: .shortened)
    }

    var summary: String { isOpen ? "\(timeText(opensAt)) – \(timeText(closingMinute))" : AppText.string("Closed") }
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

    /// Set once the store starts following `businesses` in Firestore (BE-5).
    @ObservationIgnored private var isFollowing = false

    /// Called after Save or the accepting switch, so customers see the change
    /// (business pin on the map 6.2, "Not taking orders" on the business page 1.6).
    var onSave: ((Business, PickupSettings) -> Void)?

    /// The demo seller account starts with the settings shown in Figma.
    init(sellerBusiness: Business = SampleData.ummAli) {
        settingsByBusiness[sellerBusiness.id] = .defaults(for: sellerBusiness)
    }

    /// nil for businesses that haven't set up pickup in the app (they use sample slots).
    /// With Firebase on, the first call starts following every business's saved settings,
    /// so customers' Review Order (3.1) uses the seller's real times and limit.
    func settings(for business: Business) -> PickupSettings? {
        startFollowingIfNeeded()
        return settingsByBusiness[business.id]
    }

    func save(_ settings: PickupSettings, for business: Business) {
        settingsByBusiness[business.id] = settings
        upload(settings, for: business)
        onSave?(business, settings)
    }

    /// The "Accepting pickup orders" switch (9.1, element 2).
    func setAccepting(_ accepting: Bool, for business: Business) {
        var settings = settingsByBusiness[business.id] ?? .defaults(for: business)
        settings.isAcceptingOrders = accepting
        settingsByBusiness[business.id] = settings
        if Backend.isLive {
            Self.document(business.id).updateData(["isTakingOrders": accepting]) { error in
                if let error { Backend.log.error("Accepting switch not saved: \(error.localizedDescription, privacy: .public)") }
            }
        }
        onSave?(business, settings)
    }

    // MARK: Firestore (BE-5)

    private static func document(_ businessID: UUID) -> DocumentReference {
        Backend.collection(FirestorePath.businesses).document(businessID.uuidString)
    }

    private func startFollowingIfNeeded() {
        guard Backend.isLive, !isFollowing else { return }
        isFollowing = true
        Task { await follow() }
    }

    /// Follows the pickup settings saved on `businesses/{id}`. Only the fields below are
    /// read; a business that hasn't saved settings keeps its sample slots.
    private func follow() async {
        guard (try? await Backend.ensureSignedIn()) != nil else { isFollowing = false; return }
        for await records in Backend.listen(to: Backend.collection(FirestorePath.businesses), { snapshot in
            snapshot.documents.compactMap { document in
                (try? document.data(as: BusinessRecord.self)).map { (document.documentID, $0) }
            }
        }) {
            for (id, record) in records {
                guard let businessID = UUID(uuidString: id) else { continue }
                if let saved = PickupSettings(record) {
                    settingsByBusiness[businessID] = saved
                } else if settingsByBusiness[businessID] != nil {
                    // Only the accepting switch has been saved so far.
                    settingsByBusiness[businessID]?.isAcceptingOrders = record.isTakingOrders
                }
            }
        }
    }

    /// Saves only the pickup fields with `updateData`, so the business's other fields
    /// (rating, photo, …) are left as they are. The address and pin are the ones the map
    /// (F06) and the business page read, so they follow the seller's change.
    private func upload(_ settings: PickupSettings, for business: Business) {
        guard Backend.isLive else { return }
        let hours: [[String: Any]] = settings.hours.map {
            ["id": $0.id, "title": $0.title, "weekdays": $0.weekdays.sorted(), "isOpen": $0.isOpen,
             "opensAt": $0.opensAt, "closesAt": $0.closesAt]
        }
        Self.document(business.id).updateData([
            "isTakingOrders": settings.isAcceptingOrders,
            "address": settings.address,
            // 6 decimals is about 10 cm: the map pin no longer saves values like 26.250499999999988.
            "latitude": (settings.latitude * 1_000_000).rounded() / 1_000_000,
            "longitude": (settings.longitude * 1_000_000).rounded() / 1_000_000,
            "openingHours": hours,
            "slotLengthMinutes": settings.slotLength,
            "maxOrdersPerSlot": settings.maxOrdersPerSlot,
        ]) { error in
            if let error { Backend.log.error("Pickup settings not saved: \(error.localizedDescription, privacy: .public)") }
        }
    }
}

extension PickupSettings {
    /// The settings a seller saved on `businesses/{id}`, or nil if they haven't saved any yet.
    init?(_ record: BusinessRecord) {
        guard let slotLength = record.slotLengthMinutes, let hours = record.openingHours else { return nil }
        self.init(isAcceptingOrders: record.isTakingOrders, address: record.address,
                  latitude: record.latitude, longitude: record.longitude,
                  hours: hours.map {
                      OpeningHours(id: $0.id, title: $0.title, weekdays: Set($0.weekdays), isOpen: $0.isOpen,
                                   opensAt: $0.opensAt, closesAt: $0.closesAt)
                  },
                  slotLength: slotLength, maxOrdersPerSlot: record.maxOrdersPerSlot ?? 5)
    }
}
