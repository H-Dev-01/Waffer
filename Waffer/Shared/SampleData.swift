//
//  SampleData.swift
//  Waffer
//
//  Demo businesses, offers and vouchers so F03 and F08 can be run and tested
//  before the features they depend on (F01 offers, F04 vouchers, F09 merchant
//  queue) are merged in.
//

import Foundation

enum SampleData {
    static let ummAli = Business(
        name: "Umm Ali's Kitchen", category: "Home kitchen",
        address: "House 1204, Road 3115, Muharraq",
        latitude: 26.2572, longitude: 50.6119)

    static let lugaimat = Business(
        name: "Luqaimat Lulu", category: "Sweets",
        address: "Building 221, Road 4012, Juffair",
        latitude: 26.2154, longitude: 50.6034)

    static let noorBakhoor = Business(
        name: "Noor Bakhoor", category: "Gifts",
        address: "Shop 12, Road 1702, Riffa",
        latitude: 26.1300, longitude: 50.5550)

    static let hennaHouse = Business(
        name: "Henna by Maryam", category: "Beauty",
        address: "Villa 88, Road 2810, Saar",
        latitude: 26.1908, longitude: 50.4867)

    static let machboos = Offer(
        title: "20% off any machboos tray", itemName: "Machboos tray",
        business: ummAli, originalPrice: 6.000, discountPercent: 20,
        endsAt: .now.addingTimeInterval(2 * 86_400), symbol: "fork.knife")

    static let lugaimatBox = Offer(
        title: "Buy one date bites box, get one free", itemName: "Date bites box",
        business: lugaimat, originalPrice: 3.000, discountPercent: 50,
        endsAt: .now.addingTimeInterval(5 * 3600), symbol: "birthday.cake")

    static let bakhoor = Offer(
        title: "15% off handmade bakhoor sets", itemName: "Bakhoor set",
        business: noorBakhoor, originalPrice: 12.000, discountPercent: 15,
        endsAt: .now.addingTimeInterval(6 * 86_400), symbol: "gift", pickupAvailable: true)

    static let henna = Offer(
        title: "Free kids' henna with a bridal booking", itemName: "Bridal henna",
        business: hennaHouse, originalPrice: 25.000, discountPercent: 0,
        endsAt: .now.addingTimeInterval(-7 * 86_400), symbol: "hand.raised", pickupAvailable: false)

    static let mathrooba = Offer(
        title: "10% off a mathrooba pot", itemName: "Mathrooba pot",
        business: ummAli, originalPrice: 5.000, discountPercent: 10,
        endsAt: .now.addingTimeInterval(3 * 86_400), symbol: "frying.pan")

    static let offers: [Offer] = [machboos, lugaimatBox, bakhoor, mathrooba, henna]

    /// Vouchers the customer has won in the mini-game (F04 – Abbas Naser). The second one
    /// has a minimum order, so the "For orders of …" message can be tested in Review Order.
    static let vouchers: [Voucher] = [
        Voucher(title: "BD 1.000 off any pickup order", amount: 1.000, code: "WFR-DEMO01",
                expiresAt: .now.addingTimeInterval(30 * 86_400)),
        Voucher(title: "BD 0.500 off orders of BD 5 or more", amount: 0.500, code: "WFR-DEMO02",
                minimumOrder: 5.000),
    ]

    /// Pickup slots for today, normally read from the seller's pickup settings (F09 – screen 9.5).
    static func pickupSlots(for business: Business, now: Date = .now) -> [PickupSlot] {
        let calendar = Calendar.current
        var start = calendar.date(bySettingHour: calendar.component(.hour, from: now) + 1,
                                  minute: 0, second: 0, of: now) ?? now
        // Keep the demo useful late at night: always offer four slots.
        if start <= now { start = now.addingTimeInterval(3600) }
        return (0..<4).map { index in
            let time = start.addingTimeInterval(Double(index) * 30 * 60)
            // The last slot is full, to show the "Time slot unavailable" state (screen 3.2).
            return PickupSlot(time: time, isFull: index == 3)
        }
    }
}
