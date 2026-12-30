//
//  CloudinaryUploader.swift
//  Waffer
//
//  Uploads photos and videos to Cloudinary with the unsigned upload preset.
//  The app never holds the Cloudinary API secret: the preset only allows new
//  uploads into the "waffer" folder, with random names, and never overwrites.
//
//  Use:
//      let upload = try await CloudinaryUploader.uploadImage(jpegData, folder: "offers")
//      offerRecord.photoURL = upload.secureURL.absoluteString
//

import Foundation
import OSLog

enum CloudinaryUploader {

    /// Cloudinary account and unsigned preset (BE-0). Not secret: they appear in every image link.
    static let cloudName = "pxjgxx4t"
    static let uploadPreset = "waffer_unsigned"

    /// Keep reels short: the free plan has 25 credits a month.
    static let maxVideoBytes = 30 * 1024 * 1024
    static let maxImageBytes = 10 * 1024 * 1024

    enum ResourceType: String { case image, video }

    nonisolated struct Upload: Decodable, Sendable {
        let publicID: String
        let secureURL: URL
        let width: Int?
        let height: Int?
        let bytes: Int?
        let duration: Double?

        enum CodingKeys: String, CodingKey {
            case publicID = "public_id"
            case secureURL = "secure_url"
            case width, height, bytes, duration
        }
    }

    enum UploadError: LocalizedError {
        case demoMode
        case tooLarge(limitMB: Int)
        case server(String)
        case badResponse

        var errorDescription: String? {
            switch self {
            case .demoMode: "Uploads are off in demo mode."
            case .tooLarge(let limit): "This file is too large. The limit is \(limit) MB."
            case .server(let message): "The upload failed: \(message)"
            case .badResponse: "The upload failed. Please try again."
            }
        }
    }

    /// Uploads a JPEG or PNG. `folder` names the feature and is saved as a tag, e.g. "offers", "profiles", "posts".
    static func uploadImage(_ data: Data, folder: String, fileName: String = "photo.jpg") async throws -> Upload {
        guard data.count <= maxImageBytes else { throw UploadError.tooLarge(limitMB: maxImageBytes / 1_048_576) }
        return try await upload(data, type: .image, folder: folder, fileName: fileName, mimeType: "image/jpeg")
    }

    /// Uploads a short video (reels). `folder` names the feature and is saved as a tag, e.g. "reels".
    static func uploadVideo(_ data: Data, folder: String, fileName: String = "reel.mp4") async throws -> Upload {
        guard data.count <= maxVideoBytes else { throw UploadError.tooLarge(limitMB: maxVideoBytes / 1_048_576) }
        return try await upload(data, type: .video, folder: folder, fileName: fileName, mimeType: "video/mp4")
    }

    /// A smaller, automatically compressed copy of an uploaded image, for lists and thumbnails.
    /// e.g. `CloudinaryUploader.resized(url, width: 400)`
    /// Always JPEG: Cloudinary's f_auto answers vary by User-Agent, which can keep iOS from reusing them offline.
    static func resized(_ url: URL, width: Int) -> URL {
        let text = url.absoluteString
        guard let range = text.range(of: "/upload/") else { return url }
        let transformed = text.replacingCharacters(in: range, with: "/upload/w_\(width),c_limit,q_auto,f_jpg/")
        return URL(string: transformed) ?? url
    }

    // MARK: Request

    private static func upload(_ data: Data, type: ResourceType, folder: String,
                               fileName: String, mimeType: String) async throws -> Upload {
        guard Backend.isLive else { throw UploadError.demoMode }

        let endpoint = URL(string: "https://api.cloudinary.com/v1_1/\(cloudName)/\(type.rawValue)/upload")!
        let boundary = "Boundary-\(UUID().uuidString)"
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        func field(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n")
        }
        field("upload_preset", uploadPreset)
        // The preset puts every upload in the "waffer" folder; the tag says which feature it came from.
        field("tags", folder)
        body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        body.append("Content-Type: \(mimeType)\r\n\r\n")
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n")

        let (responseData, response) = try await URLSession.shared.upload(for: request, from: body)
        guard let http = response as? HTTPURLResponse else { throw UploadError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: responseData))?.error.message
            Backend.log.error("Cloudinary upload failed (\(http.statusCode)): \(message ?? "no message", privacy: .public)")
            throw UploadError.server(message ?? "status \(http.statusCode)")
        }
        return try JSONDecoder().decode(Upload.self, from: responseData)
    }

    nonisolated private struct ErrorBody: Decodable {
        struct Detail: Decodable { let message: String }
        let error: Detail
    }
}

private extension Data {
    mutating func append(_ text: String) {
        append(Data(text.utf8))
    }
}
