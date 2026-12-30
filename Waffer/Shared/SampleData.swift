//
//  SampleData.swift
//  Waffer
//
//  Demo catalogue (the home businesses from the Figma prototype), vouchers and
//  pickup slots, used until the app is connected to a backend and the
//  features that create this data are merged:
//  F05 merchant offers, F04 vouchers and F09 pickup settings.
//

import Foundation

enum SampleData {

    // MARK: Businesses

    static let ummAli = Business(
        id: .sample(1), name: "Umm Ali's Kitchen", owner: "Umm Ali", category: .homeFood, area: .muharraq,
        address: "Near Muharraq Souq, Shaikh Hamad Road, Muharraq", latitude: 26.2505, longitude: 50.6080,
        sinceYear: 2016, rating: 4.9, reviewCount: 1400,
        fulfilment: [.pickup, .delivery, .preOrder], symbol: "fork.knife")

    static let baitAlHalwa = Business(
        id: .sample(2), name: "Bait Al Halwa", owner: "Hajji Fatima", category: .sweets, area: .muharraq,
        address: "Near Arad Fort, Arad, Muharraq", latitude: 26.2524, longitude: 50.6272,
        sinceYear: 2012, rating: 4.8, reviewCount: 960,
        fulfilment: [.pickup, .preOrder], symbol: "shippingbox")

    static let lugaimat = Business(
        id: .sample(3), name: "Luqaimat Lulu", owner: "Lulwa", category: .sweets, area: .riffa,
        address: "Near Riffa Fort, Riffa Al Sharqi, Riffa", latitude: 26.1177, longitude: 50.5630,
        sinceYear: 2019, rating: 4.7, reviewCount: 530,
        fulfilment: [.pickup, .delivery], symbol: "birthday.cake")

    static let noorBakhoor = Business(
        id: .sample(4), name: "Noor Bakhoor", owner: "Noor", category: .bakhoor, area: .riffa,
        address: "Riffa Avenue, Riffa Al Gharbi, Riffa", latitude: 26.1361, longitude: 50.5498,
        sinceYear: 2017, rating: 4.6, reviewCount: 310,
        fulfilment: [.pickup, .delivery], symbol: "flame")

    static let saduByFatima = Business(
        id: .sample(5), name: "Sadu by Fatima", owner: "Fatima", category: .crafts, area: .isaTown,
        address: "Near Isa Town Market, Isa Town", latitude: 26.1702, longitude: 50.5533,
        sinceYear: 2015, rating: 4.9, reviewCount: 220,
        fulfilment: [.pickup, .preOrder], symbol: "bag")

    static let hennaHouse = Business(
        id: .sample(6), name: "Henna by Maryam", owner: "Maryam", category: .henna, area: .budaiya,
        address: "Budaiya Highway, Budaiya", latitude: 26.2152, longitude: 50.4561,
        sinceYear: 2018, rating: 4.8, reviewCount: 410,
        fulfilment: [.preOrder], symbol: "hand.raised")

    static let saffronBreakfast = Business(
        id: .sample(7), name: "Saffron Breakfast", owner: "Umm Hasan", category: .breakfast, area: .sitra,
        address: "Near Sitra Mall, Sitra", latitude: 26.1693, longitude: 50.6009,
        sinceYear: 2021, rating: 4.5, reviewCount: 140,
        fulfilment: [.pickup, .delivery], symbol: "cup.and.saucer")

    static let ranginaHouse = Business(
        id: .sample(8), name: "Rangina House", owner: "Zainab", category: .sweets, area: .isaTown,
        address: "Near Isa Town Sports City, Isa Town", latitude: 26.1749, longitude: 50.5488,
        sinceYear: 2020, rating: 4.6, reviewCount: 190,
        fulfilment: [.pickup], symbol: "takeoutbag.and.cup.and.straw")

    static let mahashiCorner = Business(
        id: .sample(9), name: "Mahashi Corner", owner: "Umm Yousif", category: .homeFood, area: .sitra,
        address: "Sitra Industrial Road, Sitra", latitude: 26.1502, longitude: 50.6248,
        sinceYear: 2022, rating: 4.4, reviewCount: 85,
        fulfilment: [.pickup, .delivery], isTakingOrders: false, symbol: "leaf")

    static let businesses: [Business] = [
        ummAli, baitAlHalwa, lugaimat, noorBakhoor, saduByFatima,
        hennaHouse, saffronBreakfast, ranginaHouse, mahashiCorner,
    ]

    // MARK: Offers

    static let machboos = Offer(
        id: .sample(1, group: 2), title: "20% off any machboos tray", itemName: "Machboos tray",
        business: ummAli, originalPrice: 6.000, discountPercent: 20,
        endsAt: .now.addingTimeInterval(2 * 86_400), symbol: "fork.knife",
        terms: "Order by 11 AM for lunch · Pickup or delivery · One per order",
        quantityLeft: 6, featuredTag: "FRESH TODAY")

    static let halwaSample = Offer(
        id: .sample(2, group: 2), title: "Free halwa sample box", itemName: "Halwa sample box",
        business: baitAlHalwa, originalPrice: 1.500, discountPercent: 100,
        endsAt: .now.addingTimeInterval(9 * 3600), symbol: "shippingbox",
        badge: "FREE", terms: "With any order over BD 5 · While stocks last",
        quantityLeft: 12, featuredTag: "TODAY ONLY")

    static let lugaimatBox = Offer(
        id: .sample(3, group: 2), title: "Buy one date bites box, get one free", itemName: "Date bites box",
        business: lugaimat, originalPrice: 3.000, discountPercent: 50,
        endsAt: .now.addingTimeInterval(5 * 3600), symbol: "birthday.cake",
        badge: "1+1", terms: "Fridays only · Pickup in Riffa",
        quantityLeft: 9)

    static let bakhoor = Offer(
        id: .sample(4, group: 2), title: "15% off handmade bakhoor sets", itemName: "Bakhoor set",
        business: noorBakhoor, originalPrice: 12.000, discountPercent: 15,
        endsAt: .now.addingTimeInterval(6 * 86_400), symbol: "flame",
        terms: "Gift wrapping included · Pickup or delivery")

    static let saduBag = Offer(
        id: .sample(5, group: 2), title: "30% off a Sadu tote bag", itemName: "Sadu tote bag",
        business: saduByFatima, originalPrice: 14.000, discountPercent: 30,
        endsAt: .now.addingTimeInterval(4 * 86_400), symbol: "bag",
        terms: "Handwoven · Made to order in 3 days", quantityLeft: 4,
        featuredTag: "HANDMADE")

    static let henna = Offer(
        id: .sample(6, group: 2), title: "Free kids' henna with a bridal booking", itemName: "Bridal henna",
        business: hennaHouse, originalPrice: 25.000, discountPercent: 0,
        endsAt: .now.addingTimeInterval(-7 * 86_400), symbol: "hand.raised",
        pickupAvailable: false, badge: "FREE", terms: "Home visits in Budaiya and Saar")

    static let eidHenna = Offer(
        id: .sample(7, group: 2), title: "Eid henna, 2 hands for BD 8", itemName: "Eid henna",
        business: hennaHouse, originalPrice: 10.000, discountPercent: 20,
        endsAt: .now.addingTimeInterval(10 * 86_400), symbol: "hand.raised",
        pickupAvailable: false, terms: "Book 2 days ahead · Home visits only")

    static let karakBreakfast = Offer(
        id: .sample(8, group: 2), title: "Free karak with any breakfast tray", itemName: "Breakfast tray",
        business: saffronBreakfast, originalPrice: 4.500, discountPercent: 10,
        endsAt: .now.addingTimeInterval(14 * 3600), symbol: "cup.and.saucer",
        badge: "FREE", terms: "7–11 AM · Pickup or delivery")

    static let rangina = Offer(
        id: .sample(9, group: 2), title: "Rangina tray, 2 for BD 5", itemName: "Rangina tray",
        business: ranginaHouse, originalPrice: 3.500, discountPercent: 28,
        endsAt: .now.addingTimeInterval(3 * 86_400), symbol: "takeoutbag.and.cup.and.straw",
        badge: "2 FOR 5", terms: "Pickup only")

    static let mathrooba = Offer(
        id: .sample(10, group: 2), title: "10% off a mathrooba pot", itemName: "Mathrooba pot",
        business: ummAli, originalPrice: 4.000, discountPercent: 10,
        endsAt: .now.addingTimeInterval(3 * 86_400), symbol: "frying.pan",
        terms: "Order a day ahead", noticeDays: 1)

    static let mahashi = Offer(
        id: .sample(11, group: 2), title: "Free mahashi with a family meal", itemName: "Family meal",
        business: mahashiCorner, originalPrice: 9.000, discountPercent: 15,
        endsAt: .now.addingTimeInterval(2 * 86_400), symbol: "leaf",
        badge: "FREE", terms: "Back next week")

    /// Every offer, including expired ones (F08 keeps expired saved offers visible).
    static let offers: [Offer] = [
        machboos, halwaSample, lugaimatBox, bakhoor, saduBag, henna,
        eidHenna, karakBreakfast, rangina, mathrooba, mahashi,
    ]

    // MARK: Items made at home

    /// Fixed ids (group 3) match the menu documents BackendSeeder writes, so a menu item's
    /// sample photo (SampleMedia) is found in demo mode and live.
    static let items: [MenuItem] = [
        MenuItem(id: .sample(1, group: 3), name: "Mathrooba pot", price: 4.000, business: ummAli,
                 details: "Slow-cooked wheat and chicken, finished with ghee.", symbol: "frying.pan"),
        MenuItem(id: .sample(2, group: 3), name: "Date bites box", price: 2.000, business: lugaimat,
                 details: "Twenty bite-size date balls rolled in sesame.", symbol: "birthday.cake"),
        MenuItem(id: .sample(3, group: 3), name: "Mahashi", price: 1.500, business: ummAli,
                 details: "Stuffed vegetables in a spiced tomato sauce.", symbol: "leaf"),
        MenuItem(id: .sample(4, group: 3), name: "Ramadhan Box, 1 kg", price: 5.000, business: baitAlHalwa,
                 details: "Traditional Bahraini halwa with saffron and nuts.", symbol: "shippingbox"),
        MenuItem(id: .sample(5, group: 3), name: "Rangina tray", price: 3.500, business: ranginaHouse,
                 details: "Dates layered with toasted flour, cardamom and butter.",
                 symbol: "takeoutbag.and.cup.and.straw"),
        MenuItem(id: .sample(6, group: 3), name: "Oud bakhoor jar", price: 6.000, business: noorBakhoor,
                 details: "Hand-mixed bakhoor with oud and rose.", symbol: "flame"),
        MenuItem(id: .sample(7, group: 3), name: "Balaleet breakfast", price: 2.500, business: saffronBreakfast,
                 details: "Sweet saffron vermicelli with an omelette on top.", symbol: "cup.and.saucer"),
    ]

    // MARK: Vouchers (F04 – Abbas Naser)

    /// Vouchers the customer has won in the mini-game (F04 – Abbas Naser). The second one
    /// has a minimum order, so the "For orders of …" message can be tested in Review Order.
    static let vouchers: [Voucher] = [
        Voucher(title: "BD 1.000 off any pickup order", amount: 1.000, code: "WFR-DEMO01",
                expiresAt: .now.addingTimeInterval(30 * 86_400)),
        Voucher(title: "BD 0.500 off orders of BD 5 or more", amount: 0.500, code: "WFR-DEMO02",
                minimumOrder: 5.000),
    ]

    // MARK: Pickup slots (F09 – screen 9.5)

    /// Pickup slots for today, normally read from the seller's pickup settings.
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

extension UUID {
    /// Stable identifiers for sample data, so favourites survive relaunches.
    static func sample(_ number: Int) -> UUID {
        sample(number, group: 0)
    }

    /// Stable identifiers by kind (BE-0): group 0 businesses, 2 offers, 3 menu items.
    /// The same ids are used for the demo data in Firestore, so a saved offer or an order
    /// points at the same offer in demo mode and live.
    static func sample(_ number: Int, group: Int) -> UUID {
        UUID(uuidString: String(format: "5A3B1E00-%04d-4000-8000-%012d", group, number))!
    }
}
