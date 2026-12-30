//
//  OfferUpload.swift
//  Waffer
//
//  BE-6 – puts an offer's photo or video on Cloudinary before it is sent for review, and
//  says in the seller's words what went wrong when it can't.
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import Foundation
import FirebaseFirestore
import UIKit

/// Where an offer's photo or video is on Cloudinary. `photoURL` is a video's first frame.
nonisolated struct OfferMediaLinks: Hashable, Sendable {
    var photoURL: URL?
    var videoURL: URL?
}

/// What Submit for review is doing now, shown on Add media (5.3).
struct OfferUpload: Hashable {
    enum Step: String, Hashable {
        case preparing = "Making the video smaller"
        case uploadingVideo = "Uploading the video"
        case uploadingPhoto = "Uploading the photo"
        case sending = "Sending it for review"
    }

    private let steps: [Step]
    private(set) var step: Step

    /// Only the steps this photo or video still needs.
    init(for media: OfferMedia) {
        steps = switch media.kind {
        case .video: media.links == nil ? [.preparing, .uploadingVideo, .sending] : [.sending]
        case .photo: media.links == nil ? [.uploadingPhoto, .sending] : [.sending]
        }
        step = steps[0]
    }

    mutating func move(to step: Step) { self.step = step }

    private var number: Int { (steps.firstIndex(of: step) ?? 0) + 1 }
    /// Steps finished so far, for the progress bar. The one that is running counts as half.
    var fraction: Double { (Double(number) - 0.5) / Double(steps.count) }
    /// "Step 2 of 3 · Uploading the video"
    var text: String { steps.count == 1 ? step.rawValue : "Step \(number) of \(steps.count) · \(step.rawValue)" }
}

extension OfferMedia {
    /// The links of a photo or video that is already online; nil when it still has to be uploaded.
    var links: OfferMediaLinks? {
        switch kind {
        case .photo: photoURL.map { OfferMediaLinks(photoURL: $0) }
        case .video: videoURL.flatMap { $0.isFileURL ? nil : OfferMediaLinks(photoURL: photoURL, videoURL: $0) }
        }
    }

    /// Uploads the photo or video. `onStep` is called before each step.
    func upload(onStep: (OfferUpload.Step) -> Void) async throws -> OfferMediaLinks {
        if let links { return links }
        switch kind {
        case .photo:
            guard let previewImageData else { throw OfferSendError.mediaMissing(isVideo: false) }
            onStep(.uploadingPhoto)
            let photo = await Self.smaller(previewImageData)
            return OfferMediaLinks(photoURL: try await CloudinaryUploader.uploadImage(photo, folder: "offers").secureURL)
        case .video:
            guard let videoURL, videoURL.isPlayableMedia else { throw OfferSendError.mediaMissing(isVideo: true) }
            onStep(.preparing)
            let data = try await ReelVideo.compressed(videoURL, maxBytes: CloudinaryUploader.maxVideoBytes)
            onStep(.uploadingVideo)
            let video = try await CloudinaryUploader.uploadVideo(data, folder: "offers").secureURL
            // Cloudinary makes a picture of the video when its link ends in .jpg.
            return OfferMediaLinks(photoURL: video.deletingPathExtension().appendingPathExtension("jpg"), videoURL: video)
        }
    }

    /// At most 2,048 points on the long side. A photo straight from a new iPhone can be over
    /// Cloudinary's 10 MB limit, and Reels never shows more than the screen's size.
    private static func smaller(_ data: Data) async -> Data {
        guard let image = UIImage(data: data) else { return data }
        let longSide = max(image.size.width, image.size.height) * image.scale
        guard longSide > 2048 else { return data }
        let factor = 2048 / longSide
        let size = CGSize(width: image.size.width * image.scale * factor, height: image.size.height * image.scale * factor)
        guard let small = await image.byPreparingThumbnail(ofSize: size),
              let jpeg = small.jpegData(compressionQuality: 0.85) else { return data }
        return jpeg
    }
}

enum OfferSendError: LocalizedError, Equatable {
    case incomplete
    case mediaMissing(isVideo: Bool)
    case offline
    case notAllowed
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .incomplete: "Some details are missing or no longer valid. Go back and check the form."
        case .mediaMissing(let isVideo): "The \(isVideo ? "video" : "photo") is no longer on this phone. Choose it again."
        case .offline: "There's no connection. Your offer is saved on this phone; try again when you're online."
        case .notAllowed: "This account can't change this business's offers. Sign in with the seller's account."
        case .failed(let reason): reason
        }
    }

    /// Any error from Cloudinary or Firestore as something the seller can act on.
    init(_ error: Error) {
        if let error = error as? OfferSendError { self = error; return }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            self = .offline
        } else if nsError.domain == FirestoreErrorDomain {
            self = switch FirestoreErrorCode.Code(rawValue: nsError.code) {
            case .unavailable, .deadlineExceeded: .offline
            case .permissionDenied, .unauthenticated: .notAllowed
            default: .failed("The offer couldn't be sent. Please try again.")
            }
        } else if error is CloudinaryUploader.UploadError {
            self = .failed(error.localizedDescription)
        } else {
            self = .failed("The photo or video couldn't be prepared. Try again or choose another one.")
        }
    }
}
