//
//  ReportRecord.swift
//  Waffer
//
//  BE-3 – how customer reports are stored in Firestore: reports/{id}, one
//  document per report. The admin queue groups them by reel or offer.
//  Developer: Hasan Abbas (202305766) · Tester: Abbas Naser (202300580)
//

import Foundation

nonisolated struct ReportRecord: Codable, Sendable {
    nonisolated enum TargetType: String, Codable, Sendable { case reel, offer }

    var targetType: TargetType
    /// reels/{id} or offers/{id}
    var targetID: String
    var title: String
    /// businesses/{id}
    var businessID: String
    var symbol: String
    /// ReportReason raw value, e.g. "Offer has expired".
    var reason: String
    var details: String
    /// users/{uid} of the customer who reported it.
    var reporterUID: String
    var createdAt: Date
    /// ReportResolution raw value; nil while the report is open.
    var resolution: String?
    var resolvedAt: Date?
}

/// The app models are main-actor types, so converting to them happens on the main actor.
@MainActor
extension ReportRecord {
    var target: ReportTarget? {
        guard let id = UUID(uuidString: targetID) else { return nil }
        return targetType == .reel ? .reel(id) : .offer(id)
    }

    /// Groups reports about the same reel or offer. Reports that were resolved together stay
    /// together, and a report that arrives after a decision opens a new case.
    static func cases(from entries: [(id: UUID, record: ReportRecord)], businesses: [UUID: Business]) -> [ReportCase] {
        struct Key: Hashable { let target: ReportTarget; let resolvedAt: Date? }
        var groups: [Key: [(id: UUID, record: ReportRecord)]] = [:]
        for entry in entries {
            guard let target = entry.record.target else { continue }
            groups[Key(target: target, resolvedAt: entry.record.resolvedAt), default: []].append(entry)
        }
        return groups.compactMap { key, group in
            let sorted = group.sorted {
                $0.record.createdAt == $1.record.createdAt
                    ? $0.id.uuidString < $1.id.uuidString : $0.record.createdAt < $1.record.createdAt
            }
            // The oldest report names the case, so its id stays the same when more reports arrive.
            guard let first = sorted.first,
                  let businessID = UUID(uuidString: first.record.businessID),
                  let business = businesses[businessID] else { return nil }
            return ReportCase(id: first.id, target: key.target, title: first.record.title,
                              business: business, symbol: first.record.symbol,
                              reports: sorted.map { entry in
                                  Report(id: entry.id, reason: ReportReason(rawValue: entry.record.reason) ?? .other,
                                         details: entry.record.details, date: entry.record.createdAt)
                              },
                              resolution: first.record.resolution.flatMap(ReportResolution.init(rawValue:)),
                              resolvedAt: first.record.resolvedAt)
        }
    }
}
