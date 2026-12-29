//
//  SellerDraftStorage.swift
//  Waffer
//
//  BE-6 – keeps a seller's drafts and unsent changes on this phone, with their photo or
//  video, so they are still there after the app closes. They go to Firestore only when the
//  seller submits them, so nobody else can read an unfinished offer.
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import Foundation
import OSLog

/// One offer in drafts.json.
nonisolated private struct SellerDraft: Codable {
    var id: UUID
    var title: String
    var category: String
    var originalPrice: Double?
    var offerPrice: Double?
    var startDate: Date
    var endDate: Date
    var terms: String
    var pickupAvailable: Bool

    // Photo or video. File names, not full paths: the app's folder can move after an update.
    var isVideo: Bool?
    var photoFile: String?
    var videoFile: String?
    var photoURL: URL?
    var videoURL: URL?
    var duration: Double?
}

nonisolated private struct SellerDraftList: Codable {
    var drafts: [SellerDraft] = []
    /// Unsent changes to offers that were already submitted.
    var edits: [SellerDraft] = []
}

/// Application Support/SellerDrafts/{businessID}
struct SellerDraftStorage {
    private let folder: URL
    private var listURL: URL { folder.appending(path: "drafts.json") }

    init(businessID: UUID) {
        folder = URL.applicationSupportDirectory.appending(path: "SellerDrafts").appending(path: businessID.uuidString)
    }

    func load() -> (drafts: [MerchantOffer], edits: [UUID: MerchantOffer]) {
        guard let data = try? Data(contentsOf: listURL),
              let saved = try? JSONDecoder().decode(SellerDraftList.self, from: data) else { return ([], [:]) }
        let edits = saved.edits.map(offer)
        return (saved.drafts.map(offer), Dictionary(edits.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }))
    }

    /// Saves both lists and removes photos and videos that no draft uses any more.
    func save(drafts: [MerchantOffer], edits: [MerchantOffer]) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let saved = SellerDraftList(drafts: try drafts.map { try record($0, name: "draft") },
                                    edits: try edits.map { try record($0, name: "edit") })
            try JSONEncoder().encode(saved).write(to: listURL, options: .atomic)
            removeUnusedFiles(saved)
        } catch {
            Backend.log.error("Drafts not saved: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Moves a picked video out of the temporary folder, which iOS can empty at any time.
    func keepingVideo(_ media: OfferMedia) -> OfferMedia {
        guard let source = media.videoURL, source.isFileURL, !isInFolder(source) else { return media }
        var media = media
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appending(path: "\(UUID().uuidString).\(source.pathExtension.lowercased())")
            try FileManager.default.moveItem(at: source, to: destination)
            media.videoURL = destination
        } catch {
            Backend.log.error("Video not kept: \(error.localizedDescription, privacy: .public)")
        }
        return media
    }

    // MARK: Converting

    private func record(_ offer: MerchantOffer, name: String) throws -> SellerDraft {
        var saved = SellerDraft(id: offer.id, title: offer.title, category: offer.category.rawValue,
                               originalPrice: offer.originalPrice, offerPrice: offer.offerPrice,
                               startDate: offer.startDate, endDate: offer.endDate,
                               terms: offer.terms, pickupAvailable: offer.pickupAvailable)
        guard let media = offer.media else { return saved }
        saved.isVideo = media.kind == .video
        saved.duration = media.duration
        saved.photoURL = media.photoURL
        if let data = media.previewImageData {
            let file = "\(name)-\(offer.id.uuidString).jpg"
            let url = folder.appending(path: file)
            if (try? Data(contentsOf: url)) != data { try data.write(to: url, options: .atomic) }
            saved.photoFile = file
        }
        if let video = media.videoURL {
            if video.isFileURL { saved.videoFile = video.lastPathComponent } else { saved.videoURL = video }
        }
        return saved
    }

    private func offer(_ saved: SellerDraft) -> MerchantOffer {
        var offer = MerchantOffer(id: saved.id)
        offer.title = saved.title
        offer.category = BusinessCategory(rawValue: saved.category) ?? .homeFood
        offer.originalPrice = saved.originalPrice
        offer.offerPrice = saved.offerPrice
        offer.startDate = saved.startDate
        offer.endDate = saved.endDate
        offer.terms = saved.terms
        offer.pickupAvailable = saved.pickupAvailable
        if let isVideo = saved.isVideo {
            offer.media = OfferMedia(kind: isVideo ? .video : .photo,
                                     previewImageData: saved.photoFile.flatMap { try? Data(contentsOf: folder.appending(path: $0)) },
                                     videoURL: saved.videoFile.map { folder.appending(path: $0) } ?? saved.videoURL,
                                     duration: saved.duration, photoURL: saved.photoURL)
        }
        return offer
    }

    private func isInFolder(_ url: URL) -> Bool {
        url.deletingLastPathComponent().standardizedFileURL.path() == folder.standardizedFileURL.path()
            || url.deletingLastPathComponent().lastPathComponent == folder.lastPathComponent
    }

    private func removeUnusedFiles(_ saved: SellerDraftList) {
        let used = Set((saved.drafts + saved.edits).flatMap { [$0.photoFile, $0.videoFile].compactMap(\.self) })
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.lastPathComponent != listURL.lastPathComponent && !used.contains(file.lastPathComponent) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
