//
//  AddMediaView.swift
//  Waffer
//
//  F05 – Screens 5.3 Add Media and 5.4 Sent for Review
//  Figma: OfferMedia_Mohamed_202303626, OfferSubmitted_Mohamed_202303626
//  Developer: Mohamed Aswad (202303626) · Tester: Ali Khalifa (202303526)
//

import SwiftUI
import PhotosUI
import AVKit
import UniformTypeIdentifiers

// MARK: - Media rules

enum MediaRules {
    static let maxVideoDuration: TimeInterval = 60
    static let videoTypes: [UTType] = [.mpeg4Movie, .quickTimeMovie]
    static let summary = "Video up to 60 seconds (MP4 or MOV) or a photo (JPG or PNG). Shown full screen in Reels."
}

enum MediaError: LocalizedError, Equatable {
    case videoTooLong(TimeInterval)
    case unsupportedVideo
    case unreadable

    var errorDescription: String? {
        switch self {
        case .videoTooLong(let duration):
            let seconds = Int(duration.rounded())
            return "That video is \(seconds / 60):\(String(format: "%02d", seconds % 60)). Videos must be 60 seconds or shorter."
        case .unsupportedVideo:
            return "That video format isn't supported. Use an MP4 or MOV file."
        case .unreadable:
            return "That file couldn't be opened. Try another photo or video."
        }
    }
}

/// A video picked from the library, copied into the app's temporary folder.
nonisolated struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let destination = URL.temporaryDirectory
                .appending(path: "offer-\(UUID().uuidString).\(received.file.pathExtension.lowercased())")
            try FileManager.default.copyItem(at: received.file, to: destination)
            return PickedMovie(url: destination)
        }
    }
}

enum MediaLoader {
    /// Reads the picked item, applies the rules and returns media ready to preview.
    static func load(_ item: PhotosPickerItem) async throws -> OfferMedia {
        let isVideo = item.supportedContentTypes.contains { $0.conforms(to: .movie) }
        if isVideo {
            guard item.supportedContentTypes.contains(where: { type in
                MediaRules.videoTypes.contains { type.conforms(to: $0) }
            }) else { throw MediaError.unsupportedVideo }
            guard let movie = try await item.loadTransferable(type: PickedMovie.self) else { throw MediaError.unreadable }

            let asset = AVURLAsset(url: movie.url)
            let duration = try await asset.load(.duration).seconds
            guard duration <= MediaRules.maxVideoDuration + 0.5 else { throw MediaError.videoTooLong(duration) }

            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            let frame = try? await generator.image(at: CMTime(seconds: min(1, duration / 2), preferredTimescale: 600)).image
            let thumbnail = frame.flatMap { UIImage(cgImage: $0).jpegData(compressionQuality: 0.8) }
            return OfferMedia(kind: .video, previewImageData: thumbnail, videoURL: movie.url, duration: duration)
        }

        // Photos (HEIC from the camera roll is converted to JPEG).
        guard let data = try await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data),
              let jpeg = image.jpegData(compressionQuality: 0.85) else { throw MediaError.unreadable }
        return OfferMedia(kind: .photo, previewImageData: jpeg)
    }
}

// MARK: - 5.3 Add Media

struct AddMediaView: View {
    @Environment(MerchantOfferStore.self) private var store
    @Environment(MerchantRouter.self) private var router

    let offerID: UUID

    @State private var pickerItem: PhotosPickerItem?
    @State private var isLoading = false
    @State private var mediaError: MediaError?
    @State private var player: AVPlayer?
    @State private var sendError: OfferSendError?

    /// Set while the photo or video is being uploaded and sent (BE-6).
    private var upload: OfferUpload? { store.uploads[offerID] }
    private var offer: MerchantOffer? { store.editableOffer(id: offerID) }

    var body: some View {
        // Worked out here, on the main actor: the picker's label closure is nonisolated,
        // and comparing OfferMedia there was a Swift 6 isolated-conformance warning.
        let chooseTitle = offer?.media == nil ? "Choose photo or video" : "Choose another photo or video"
        ScrollView {
            VStack(spacing: 16) {
                // 2 Choose button
                PhotosPicker(selection: $pickerItem, matching: .any(of: [.images, .videos]),
                             preferredItemEncoding: .current) {
                    Text(chooseTitle)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(WafferTheme.ink)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(WafferTheme.card, in: .rect(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(WafferTheme.border))
                }
                .disabled(upload != nil)

                // 3 Reel preview (9:16)
                reelPreview

                // 4 File rules
                Text(MediaRules.summary)
                    .font(.caption)
                    .foregroundStyle(WafferTheme.muted)
                    .multilineTextAlignment(.center)

                // 5 Upload error
                if let message = mediaError?.errorDescription ?? sendError?.errorDescription {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.circle")
                        Text(message)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WafferTheme.red)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WafferTheme.redSoft, in: .rect(cornerRadius: 12))
                }

                // 6 Submit for review
                if let upload {
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: upload.fraction).tint(WafferTheme.red)
                        Text(upload.text).font(.subheadline.weight(.semibold))
                        Text("Keep Waffer open until it's sent.").font(.caption).foregroundStyle(WafferTheme.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .wafferCard()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(upload.text)
                    .accessibilityAddTraits(.updatesFrequently)
                }
                Button(sendError == nil ? "Submit for review" : "Try again", action: submit)
                    .buttonStyle(.wafferPrimary)
                    .disabled(offer?.media == nil || isLoading || upload != nil)
                if offer?.media == nil {
                    Text("Add a photo or video to submit.").font(.caption).foregroundStyle(WafferTheme.muted)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(16)
        }
        .wafferScreen("Add media")
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await load(item) }
        }
        .animation(.default, value: upload)
        .onChange(of: upload) { _, upload in
            if let upload { AccessibilityNotification.Announcement(upload.text).post() }
        }
        .onAppear(perform: preparePlayer)
        .onDisappear { player?.pause() }
    }

    @ViewBuilder
    private var reelPreview: some View {
        ZStack(alignment: .bottomLeading) {
            if isLoading {
                RoundedRectangle(cornerRadius: 18).fill(WafferTheme.beige)
                ProgressView().tint(WafferTheme.red).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let media = offer?.media {
                if media.kind == .video, let player {
                    VideoPlayer(player: player)
                        .clipShape(.rect(cornerRadius: 18))
                } else if let data = media.previewImageData, let image = UIImage(data: data) {
                    Color.clear
                        .overlay { Image(uiImage: image).resizable().scaledToFill() }
                        .clipShape(.rect(cornerRadius: 18))
                } else if let offer {
                    ArtworkView(symbol: offer.category.symbol, cornerRadius: 18)
                        .overlay { if let url = media.photoURL { RemotePhoto(url: url, width: 1080) } }
                        .clipShape(.rect(cornerRadius: 18))
                }
                Text(media.kind == .video ? "Reel preview · \(media.durationText ?? "")" : "Reel preview · Photo")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    // Its own background, so it can be read over the picture at the largest text sizes.
                    .background(.black.opacity(0.55), in: .capsule)
                    .padding(12)
                    .allowsHitTesting(false)
            } else {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(WafferTheme.border, style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                    .background(WafferTheme.beige.opacity(0.5), in: .rect(cornerRadius: 18))
                VStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled").font(.largeTitle)
                    Text("Your photo or video appears here, as customers will see it in Reels.")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.5)   // the 9:16 box doesn't grow with the text size
                }
                .foregroundStyle(WafferTheme.muted)
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .aspectRatio(9 / 16, contentMode: .fit)
        .frame(maxHeight: 380)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Reel preview")
    }

    private func load(_ item: PhotosPickerItem) async {
        isLoading = true
        mediaError = nil
        sendError = nil
        defer { isLoading = false }
        do {
            let media = try await MediaLoader.load(item)
            store.attachMedia(media, for: offerID)
            preparePlayer()
        } catch let error as MediaError {
            mediaError = error
        } catch {
            mediaError = .unreadable
        }
        pickerItem = nil
    }

    private func preparePlayer() {
        if let url = offer?.media?.videoURL {
            player = AVPlayer(url: url)
        } else {
            player = nil
        }
    }

    private func submit() {
        player?.pause()
        sendError = nil
        Task {
            do {
                try await store.send(id: offerID)
                // Replace the form and media steps with the success screen, unless the seller has
                // gone somewhere else while the video uploaded.
                if router.path.last == .offerMedia(offerID) { router.reset(to: [.offerSubmitted(offerID)]) }
            } catch {
                let problem = OfferSendError(error)
                sendError = problem
                AccessibilityNotification.Announcement(problem.errorDescription ?? "").post()
            }
        }
    }
}

// MARK: - 5.4 Sent for Review

struct OfferSubmittedView: View {
    @Environment(MerchantOfferStore.self) private var store
    @Environment(MerchantRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var typeSize

    let offerID: UUID

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // 1–2 Success icon and next-step message
                Image(systemName: "checkmark")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 72, height: 72)
                    .background(WafferTheme.red, in: .circle)
                    .accessibilityHidden(true)
                Text("Sent for review").wafferHeadlineFont().multilineTextAlignment(.center)
                Text("A Waffer admin checks every offer before it goes live. My offers shows when it's approved or if anything needs changing, usually within 24 hours.")
                    .font(.subheadline)
                    .foregroundStyle(WafferTheme.muted)
                    .multilineTextAlignment(.center)

                // 3 Offer summary
                if let offer = store.offer(id: offerID) {
                    // Under each other at accessibility text sizes, like the rows of My offers (#122).
                    (typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                  : AnyLayout(HStackLayout(spacing: 12))) {
                        OfferMediaThumbnail(offer: offer, size: 50)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(offer.title).font(.subheadline.weight(.semibold))
                            Text("\(offer.dateRangeText) · Pickup \(offer.pickupAvailable ? "on" : "off")")
                                .font(.caption).foregroundStyle(WafferTheme.muted)
                        }
                        if !typeSize.isAccessibilitySize { Spacer(minLength: 8) }
                        MerchantStatusBadge(status: offer.status())
                    }
                    .wafferCard(padding: 12)
                }

                // 4 Back to my offers, or to My posts when the offer was started there (F13)
                Button(router.selectedTab == .posts ? "Back to my posts" : "Back to my offers") { router.popToRoot() }
                    .buttonStyle(.wafferPrimary)
            }
            .padding(16)
            .padding(.top, 40)
        }
        // MerchantRootView draws the seller tab bar over this pushed screen; keep its height
        // free, so the button can scroll clear of it at large text sizes.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MerchantTabBar(selection: .constant(router.selectedTab)).hidden()
        }
        .background(WafferTheme.cream.ignoresSafeArea())
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: offerID)
    }
}

#Preview {
    let store = MerchantOfferStore()
    return NavigationStack { AddMediaView(offerID: store.offers[2].id) }
        .environment(store)
        .environment(MerchantRouter())
}
