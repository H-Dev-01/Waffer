//
//  MerchantOffer.swift
//  Waffer
//
//  F05 – Merchant Offer and Promotional-Media Management
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//
//  An offer as the seller manages it, with its lifecycle:
//  Draft -> Pending review -> Live (approved by an admin, F07) -> Expired,
//  or Rejected (with the admin's reason) -> edited and resubmitted.
//

import Foundation

enum MerchantOfferStatus: String, CaseIterable, Identifiable, Hashable {
    case live = "Live"
    case pending = "Pending review"
    case draft = "Draft"
    case expired = "Expired"
    case rejected = "Rejected"

    var id: Self { self }

    /// Short name for the filter chips.
    var chipTitle: String { self == .pending ? "Pending" : rawValue }
}

/// A photo or a short video for the offer, shown full screen in Reels (9:16).
struct OfferMedia: Hashable {
    enum Kind: Hashable { case photo, video }

    var kind: Kind
    /// JPEG data of the photo, or a frame from the video used as its thumbnail.
    var previewImageData: Data?
    /// The video: a file on this phone, or its link on Cloudinary once it was sent (BE-6).
    var videoURL: URL?
    var duration: TimeInterval?
    /// The photo, or a video's first frame, on Cloudinary (BE-6).
    var photoURL: URL?

    var durationText: String? {
        guard let duration else { return nil }
        let seconds = Int(duration.rounded())
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }
}

struct MerchantOffer: Identifiable, Hashable {
    private(set) var id: UUID
    var title: String = ""
    var category: BusinessCategory = .homeFood
    var originalPrice: Double?
    var offerPrice: Double?
    var startDate: Date = Calendar.current.startOfDay(for: .now)
    var endDate: Date = Calendar.current.date(byAdding: .day, value: 14, to: Calendar.current.startOfDay(for: .now)) ?? .now
    var terms: String = ""
    var pickupAvailable = true
    var media: OfferMedia?

    /// The stored status; `status(at:)` adds Expired for offers past their end date.
    var storedStatus: MerchantOfferStatus = .draft
    var rejectionReason: String?
    var submittedAt: Date?
    var views = 0
    var orders = 0

    /// True while a change to this offer waits for review or was rejected, and customers still
    /// see the approved version (BE-6). Never set in demo mode.
    var hasLiveVersion = false

    init(id: UUID = UUID()) { self.id = id }

    func withID(_ id: UUID) -> MerchantOffer {
        var copy = self
        copy.id = id
        return copy
    }

    /// True when everything the seller can edit is the same. The status and the time it was sent
    /// don't count, because Firestore and the admin change those.
    func hasSameContent(as other: MerchantOffer) -> Bool {
        let calendar = Calendar.current
        let hasSameMedia = media == other.media || (media?.links != nil && media?.links == other.media?.links)
        return title == other.title && category == other.category
            && originalPrice == other.originalPrice && offerPrice == other.offerPrice
            && calendar.isDate(startDate, inSameDayAs: other.startDate)
            && calendar.isDate(endDate, inSameDayAs: other.endDate)
            && terms == other.terms && pickupAvailable == other.pickupAvailable && hasSameMedia
    }

    func status(at now: Date = .now) -> MerchantOfferStatus {
        if (storedStatus == .live || storedStatus == .pending), endOfEndDate <= now { return .expired }
        return storedStatus
    }

    /// Approved, but customers only see it from its start date.
    func isScheduled(at now: Date = .now) -> Bool {
        status(at: now) == .live && Calendar.current.startOfDay(for: startDate) > now
    }

    /// Offers run until the end of their last day.
    var endOfEndDate: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: endDate)) ?? endDate
    }

    /// Calculated from the two prices (screen 5.2, element 5).
    var discountPercent: Int? {
        guard let originalPrice, let offerPrice, originalPrice > 0, offerPrice < originalPrice, offerPrice >= 0 else {
            return nil
        }
        return Int(((originalPrice - offerPrice) / originalPrice * 100).rounded())
    }

    var badge: String {
        guard let discountPercent else { return "OFFER" }
        return discountPercent == 100 ? "FREE" : "\(discountPercent)% OFF"
    }

    /// "19 – 31 Oct"
    var dateRangeText: String {
        let calendar = Calendar.current
        if calendar.isDate(startDate, equalTo: endDate, toGranularity: .month) {
            return "\(startDate.formatted(.dateTime.day())) – \(endDate.formatted(.dateTime.day().month(.abbreviated)))"
        }
        return "\(startDate.formatted(.dateTime.day().month(.abbreviated))) – \(endDate.formatted(.dateTime.day().month(.abbreviated)))"
    }

    // MARK: Validation (screen 5.2)

    enum Field: Hashable { case title, prices, startDate, dates }

    /// Problems with the form, keyed by the field they appear under.
    func validationErrors(now: Date = .now) -> [Field: String] {
        var errors: [Field: String] = [:]
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count < 5 {
            errors[.title] = trimmed.isEmpty ? "Add a title customers will see." : "Use at least 5 characters."
        } else if trimmed.count > 60 {
            errors[.title] = "Use 60 characters or fewer."
        }

        if originalPrice == nil || offerPrice == nil {
            errors[.prices] = "Enter both prices in BD."
        } else if let originalPrice, originalPrice <= 0 {
            errors[.prices] = "The original price must be more than BD 0."
        } else if let originalPrice, let offerPrice, offerPrice >= originalPrice {
            errors[.prices] = "The offer price must be lower than the original price."
        } else if let offerPrice, offerPrice < 0 {
            errors[.prices] = "The offer price can't be negative."
        }

        if mustStartFromToday, startDate < Calendar.current.startOfDay(for: now) {
            errors[.startDate] = "Must be today or later."
        }
        if endDate < startDate {
            errors[.dates] = "Must be on or after the start date."
        } else if endOfEndDate <= now {
            errors[.dates] = "The end date has already passed."
        }
        return errors
    }

    /// A draft or rejected offer hasn't run yet, so it can't start in the past
    /// (Ali's F05 test on #60). A live or pending one keeps the day it started.
    var mustStartFromToday: Bool { storedStatus == .draft || storedStatus == .rejected }

    func isValid(now: Date = .now) -> Bool { validationErrors(now: now).isEmpty }

    /// Why "Save draft" is refused: a draft may leave a price empty, but it can't keep
    /// wrong prices (an offer price that isn't lower than the original, or a zero
    /// or negative price). A live or pending offer keeps its status when saved,
    /// so it always needs both prices (bug #121). nil when the prices are fine.
    var draftPriceError: String? {
        let needsBothPrices = storedStatus == .live || storedStatus == .pending
        guard needsBothPrices || (originalPrice != nil && offerPrice != nil) else { return nil }
        return validationErrors()[.prices]
    }

    /// The customer-facing offer published once an admin approves it. `current` is the version
    /// customers have now, if any: what the form doesn't ask for (the item's name, "Fresh today",
    /// "Only 6 left", order a day ahead) is kept from it, so an approved change doesn't drop it.
    func customerOffer(business: Business, replacing current: Offer? = nil) -> Offer {
        // An offer made in the app uses its title as the item's name, so that one follows a new title.
        let itemName = current.map { $0.itemName == $0.title ? title : $0.itemName } ?? title
        return Offer(id: current?.id ?? id, title: title, itemName: itemName, business: business,
              originalPrice: originalPrice ?? 0, discountPercent: discountPercent ?? 0,
              startsAt: Calendar.current.startOfDay(for: startDate), endsAt: endOfEndDate, symbol: category.symbol, pickupAvailable: pickupAvailable,
              badge: badge, terms: terms,
              quantityLeft: current?.quantityLeft, featuredTag: current?.featuredTag,
              // The exact price the seller set: the rounded percent alone turned 7.000 → 5.000
              // into BD 4.970 for customers (Abbas's review on #60, Offer.exactOfferPrice by Ali).
              exactOfferPrice: offerPrice, noticeDays: current?.noticeDays ?? 0)
    }
}
