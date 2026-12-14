//
//  DealFilters.swift
//  Waffer
//
//  F01 – Deals Browsing, Search, Filters and Offer Details
//  Developer: Ali Khalifa (202303526) · Tester: Hasan Abbas (202305766)
//
//  The filter state used by Search (1.3), Filters (1.4) and No Results (1.5).
//

import Foundation

enum DealSort: String, CaseIterable, Identifiable {
    case nearest = "Nearest"
    case endingSoon = "Ending soon"
    case biggestDiscount = "Biggest %"

    var id: Self { self }
}

struct DealFilters: Equatable {
    var categories: Set<BusinessCategory> = []
    var pickupOnly = false
    var endingToday = false
    var sort: DealSort = .nearest

    var isEmpty: Bool { categories.isEmpty && !pickupOnly && !endingToday }

    /// One removable chip per active filter (screen 1.5, element 2).
    enum Chip: Hashable, Identifiable {
        case category(BusinessCategory)
        case pickupOnly
        case endingToday

        var id: Self { self }

        var title: String {
            switch self {
            case .category(let category): category.rawValue
            case .pickupOnly: "Pickup only"
            case .endingToday: "Ending today"
            }
        }
    }

    var chips: [Chip] {
        BusinessCategory.allCases.filter { categories.contains($0) }.map { Chip.category($0) }
            + (pickupOnly ? [.pickupOnly] : [])
            + (endingToday ? [.endingToday] : [])
    }

    mutating func remove(_ chip: Chip) {
        switch chip {
        case .category(let category): categories.remove(category)
        case .pickupOnly: pickupOnly = false
        case .endingToday: endingToday = false
        }
    }

    /// Clears every filter but keeps the sort order.
    mutating func clear() {
        categories = []
        pickupOnly = false
        endingToday = false
    }
}
