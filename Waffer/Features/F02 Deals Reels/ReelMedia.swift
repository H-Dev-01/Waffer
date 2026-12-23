//
//  ReelMedia.swift
//  Waffer
//
//  BE-3 – keeps an approved offer's video or photo on the phone until it is on
//  Cloudinary, so a failed or interrupted upload can be tried again, and makes
//  videos small enough to upload.
//  Developer: Hasan Abbas (202305766) · Tester: Abbas Naser (202300580)
//

import AVFoundation
import Foundation

// MARK: - Waiting uploads

/// The video or photo of a published reel that isn't on Cloudinary yet.
nonisolated struct PendingReelMedia: Codable, Identifiable, Hashable, Sendable {
    /// reels/{id}
    let id: UUID
    let businessName: String
    let title: String
    let isVideo: Bool
    /// The file's name inside the reel's folder. Not a full path: the app's folder can move after an update.
    let fileName: String
    let createdAt: Date

    var fileURL: URL { Self.folder(for: id).appending(path: fileName) }
}

/// Saved in Application Support, one folder per reel, so it is kept when the app closes.
nonisolated extension PendingReelMedia {
    private static let infoName = "info.json"

    private static var root: URL { URL.applicationSupportDirectory.appending(path: "PendingReelMedia") }

    private static func folder(for id: UUID) -> URL { root.appending(path: id.uuidString) }

    /// Oldest first.
    static func loadAll() -> [PendingReelMedia] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return folders
            .compactMap { try? Data(contentsOf: $0.appending(path: infoName)) }
            .compactMap { try? JSONDecoder().decode(PendingReelMedia.self, from: $0) }
            .sorted { $0.createdAt < $1.createdAt }
    }

    static func saveVideo(_ source: URL, reelID: UUID, businessName: String, title: String) throws -> PendingReelMedia {
        let media = PendingReelMedia(id: reelID, businessName: businessName, title: title, isVideo: true,
                                     fileName: "video.\(source.pathExtension.lowercased())", createdAt: .now)
        try media.save { try FileManager.default.copyItem(at: source, to: $0) }
        return media
    }

    static func savePhoto(_ data: Data, reelID: UUID, businessName: String, title: String) throws -> PendingReelMedia {
        let media = PendingReelMedia(id: reelID, businessName: businessName, title: title, isVideo: false,
                                     fileName: "photo.jpg", createdAt: .now)
        try media.save { try data.write(to: $0) }
        return media
    }

    private func save(_ writeFile: (URL) throws -> Void) throws {
        let folder = Self.folder(for: id)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            try writeFile(fileURL)
            try JSONEncoder().encode(self).write(to: folder.appending(path: Self.infoName))
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    func delete() {
        try? FileManager.default.removeItem(at: Self.folder(for: id))
    }
}

// MARK: - Smaller videos

nonisolated enum ReelVideo {
    /// 720p first. A long video can still be too big, so smaller sizes follow.
    private static let presets = [AVAssetExportPreset1280x720, AVAssetExportPreset960x540, AVAssetExportPresetMediumQuality]

    /// The video as an MP4 of at most `maxBytes`. Throws when no size fits or the video can't be converted.
    static func compressed(_ source: URL, maxBytes: Int) async throws -> Data {
        let asset = AVURLAsset(url: source)
        var lastError: Error = CloudinaryUploader.UploadError.tooLarge(limitMB: maxBytes / 1_048_576)
        for preset in presets {
            guard let session = AVAssetExportSession(asset: asset, presetName: preset) else { continue }
            session.shouldOptimizeForNetworkUse = true
            // Everyone can open the video, so the place where it was filmed (often a home) is left out.
            session.metadataItemFilter = .forSharing()
            let output = URL.temporaryDirectory.appending(path: "reel-\(UUID().uuidString).mp4")
            defer { try? FileManager.default.removeItem(at: output) }
            do {
                try await session.export(to: output, as: .mp4)
                let size = try output.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? .max
                if size <= maxBytes { return try Data(contentsOf: output) }
            } catch {
                try Task.checkCancellation()
                lastError = error
            }
        }
        throw lastError
    }
}
