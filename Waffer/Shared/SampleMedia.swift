//
//  SampleMedia.swift
//  Waffer
//
//  Real photos and videos for the sample businesses, offers, menu items and
//  reels, so the demo looks like a real marketplace instead of icons.
//
//  Two kinds of picture:
//  • Cloudinary – uploaded to waffer/sample on our Cloudinary account.
//  • Bundled – the photos already in Assets.xcassets/Posts (F13), which also
//    work with no connection.
//
//  Both are keyed by the fixed sample ids (UUID.sample), which are the same in
//  demo mode and in Firestore (BE-0). A photo a seller uploads themselves
//  always wins: ArtworkView only falls back to these when there is none.
//
//  Credits (also in README.md):
//  • Balaleet – Mohamed Toorani, CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/),
//    via Wikimedia Commons; resized, otherwise unchanged.
//  • Sadu textile – Rhodapenmarck, CC0, via Wikimedia Commons.
//  • Other photos and the six reel videos – free stock libraries (Pexels,
//    Unsplash, Pixabay); karak is a frame from the karak reel.
//

import Foundation

enum SampleMedia {

    /// Where a sample picture comes from.
    enum Photo: Equatable {
        /// A photo on Cloudinary.
        case remote(URL)
        /// An image in the asset catalogue, e.g. "Posts/machboos".
        case bundled(String)
    }

    /// The sample picture for a business, offer or menu item, if it has one.
    static func photo(for id: UUID) -> Photo? { photos[id] }

    /// The video and poster frame for a sample reel, if it has one.
    static func reelMedia(for id: UUID) -> (video: URL, poster: URL)? {
        guard let path = reelVideos[id] else { return nil }
        let video = URL(string: videoBase + path + ".mp4")!
        // Cloudinary makes a JPEG when .mp4 becomes .jpg; so_0 takes the first frame, so the
        // picture doesn't jump when the video starts (by default it's a frame from the middle).
        let poster = URL(string: posterBase + path + ".jpg")!
        return (video, poster)
    }

    // MARK: Cloudinary

    private static let imageBase = "https://res.cloudinary.com/\(CloudinaryUploader.cloudName)/image/upload/"
    /// Videos are served at 720 px wide at most, so a reel streams quickly on mobile data.
    private static let videoBase = "https://res.cloudinary.com/\(CloudinaryUploader.cloudName)/video/upload/w_720,c_limit,q_auto/"
    private static let posterBase = "https://res.cloudinary.com/\(CloudinaryUploader.cloudName)/video/upload/so_0,w_720,c_limit/"

    private static func cloud(_ path: String) -> Photo {
        .remote(URL(string: imageBase + path + ".jpg")!)
    }

    private static let halwa = cloud("v1798480822/waffer/sample/ryfarw32fqfjfwfn9ys8")
    private static let luqaimat = cloud("v1798480829/waffer/sample/w1vxrdp2bbuyhtpqh8rl")
    private static let bakhoor = cloud("v1798480817/waffer/sample/m7xcnsxju80cekjsrzmq")
    private static let sadu = cloud("v1798480836/waffer/sample/zixr4c7hvp0hqjvq5pue")
    private static let henna = cloud("v1798480825/waffer/sample/e8jdtcomcnlciak5x0dv")
    private static let balaleet = cloud("v1798480820/waffer/sample/otro0n30uko70jlucnuc")
    private static let karak = cloud("v1798480827/waffer/sample/c5sbwh5dskvtkvaxxxww")

    // MARK: Bundled (Assets.xcassets/Posts)

    private static let machboos = Photo.bundled("Posts/machboos")
    private static let dateBites = Photo.bundled("Posts/date-bites")
    private static let rangina = Photo.bundled("Posts/rangina")
    private static let mathrooba = Photo.bundled("Posts/mathrooba")
    private static let mahashi = Photo.bundled("Posts/mahashi")
    private static let ramadhanBox = Photo.bundled("Posts/ramadhan-box")

    // MARK: Which picture goes where

    private static let photos: [UUID: Photo] = [
        // Businesses (SampleData, group 0)
        .sample(1): machboos,            // Umm Ali's Kitchen
        .sample(2): halwa,               // Bait Al Halwa
        .sample(3): luqaimat,            // Luqaimat Lulu
        .sample(4): bakhoor,             // Noor Bakhoor
        .sample(5): sadu,                // Sadu by Fatima
        .sample(6): henna,               // Henna by Maryam
        .sample(7): balaleet,            // Saffron Breakfast
        .sample(8): rangina,             // Rangina House
        .sample(9): mahashi,             // Mahashi Corner

        // Offers (group 2)
        .sample(1, group: 2): machboos,  // Machboos tray
        .sample(2, group: 2): halwa,     // Halwa sample box
        .sample(3, group: 2): dateBites, // Date bites box
        .sample(4, group: 2): bakhoor,   // Bakhoor set
        .sample(5, group: 2): sadu,      // Sadu tote bag
        .sample(6, group: 2): henna,     // Bridal henna
        .sample(7, group: 2): henna,     // Eid henna
        .sample(8, group: 2): karak,     // Breakfast tray with free karak
        .sample(9, group: 2): rangina,   // Rangina tray
        .sample(10, group: 2): mathrooba, // Mathrooba pot
        .sample(11, group: 2): mahashi,  // Family meal with mahashi

        // Menu items (group 3, in SampleData.items order)
        .sample(1, group: 3): mathrooba,   // Mathrooba pot
        .sample(2, group: 3): dateBites,   // Date bites box
        .sample(3, group: 3): mahashi,     // Mahashi
        .sample(4, group: 3): ramadhanBox, // Ramadhan Box, 1 kg
        .sample(5, group: 3): rangina,     // Rangina tray
        .sample(6, group: 3): bakhoor,     // Oud bakhoor jar
        .sample(7, group: 3): balaleet,    // Balaleet breakfast
    ]

    /// Reel id → Cloudinary video path, without the extension.
    private static let reelVideos: [UUID: String] = [
        .sample(101): "v1798480860/waffer/sample/eddsi3artxxgwwbaisfe", // Luqaimat Lulu – date bites frying
        .sample(102): "v1798480866/waffer/sample/bmo2axwb367skoqbuy3f", // Umm Ali – machboos
        .sample(103): "v1798480841/waffer/sample/yomv6ejfzuln6ibaos1e", // Noor Bakhoor – incense smoke
        .sample(104): "v1798480849/waffer/sample/dtxrff5eqh5gxmx03jss", // Bait Al Halwa – stirring halwa
        .sample(105): "v1798480871/waffer/sample/j6ux1op8ibypzmf5giy4", // Sadu by Fatima – weaving
        .sample(106): "v1798480855/waffer/sample/oyshd5kpumcag0bmnbso", // Saffron Breakfast – karak
    ]
}
