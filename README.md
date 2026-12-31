# Waffer (وفّر)

**Deals, rewards and pickup from Bahraini home businesses.**

Waffer is an iOS app built with Swift and SwiftUI for IT8108 Mobile Programming (Semester A, 2026–2027), group **S6-G2**. *Waffer* means "save" in Arabic. Customers find home businesses near them, watch short deal reels, order for pickup and earn rewards. Home businesses publish offers and videos, run their pickup orders and create reward campaigns. Waffer staff approve every listing before it goes live and handle reports.

The app runs on iPhone and iPad, in light and dark mode, in English and Arabic (right to left).

## Contents

- [The problem](#the-problem)
- [Features](#features)
- [Team](#team)
- [Requirements](#requirements)
- [Running the app](#running-the-app)
- [Test accounts and test data](#test-accounts-and-test-data)
- [Architecture](#architecture)
- [Backend: Firebase and Cloudinary](#backend-firebase-and-cloudinary)
- [Design, accessibility and languages](#design-accessibility-and-languages)
- [Libraries, frameworks and references](#libraries-frameworks-and-references)
- [Known limitations](#known-limitations)
- [Sample photos and videos](#sample-photos-and-videos)
- [How we worked](#how-we-worked)

## The problem

Bahraini home businesses (home kitchens, sweets, bakhoor, crafts) mostly sell through their own Instagram, TikTok and Snapchat accounts. To buy, a customer has to know the account, follow it and message it. Offers are posted as stories that disappear after a day, prices are often unclear, and there is no single place to find nearby businesses, see which ones are licensed, or order for an agreed time. Small businesses also can't afford a loyalty programme, so regular customers get nothing back.

Waffer puts these businesses in one app, with clear offers and terms, a registered-business badge, pickup at a chosen time, and shared rewards that the businesses fund through campaigns.

## Features

Fifteen assigned features across three roles. F06 is the advanced feature, confirmed by the tutor. The list matches the **Final Feature List** submitted on Moodle.

| ID | Feature | Role | Developer | Tester |
|---|---|---|---|---|
| AUTH | Accounts, sign-in and profile: sign-up, mobile verification, sign-in, password reset, onboarding, profile and settings (appearance, language), staff sign-in | All | Hussain Mohammed | Husain Jaafar |
| F01 | Deals Browsing, Search, Filters and Offer Details | Customer | Ali Khalifa | Hasan Abbas |
| F02 | Deals Reels Viewing and Linked-Offer Navigation | Customer | Hasan Abbas | Husain Jaafar |
| F03 | Customer Pickup Order Placement and Status | Customer | Husain Jaafar | Abbas Naser |
| F04 | Mini-Game and Reward Claim/Redemption | Customer | Abbas Naser | Mohamed Aswad |
| F05 | Merchant Offer and Promotional-Media Management | Merchant | Mohamed Aswad | Ali Khalifa |
| F06 | Nearby-Deals Map and List (advanced) | Customer | Ali Khalifa | Hussain Mohammed |
| F07 | Administrator Listing Review and Report Handling | Administrator | Hasan Abbas | Abbas Naser |
| F08 | Saved Offers and Expiry Visibility | Customer | Husain Jaafar | Mohamed Aswad |
| F09 | Merchant Pickup Order Queue and Status Updates | Merchant | Abbas Naser | Ali Khalifa |
| F10 | Merchant Reward Campaign and Eligibility Settings | Merchant | Mohamed Aswad | Hasan Abbas |
| F11 | Basket and Checkout | Customer | Hussain Mohammed | Mohamed Aswad |
| F12 | Business Account Sign-Up and Verification | Merchant, Administrator | Hussain Mohammed | Hasan Abbas |
| F13 | Merchant Posts and Insights | Merchant | Mohamed Aswad | Ali Khalifa |
| RTL-1 | Arabic Language and Right-to-Left Layout | All | Abbas Naser | Hussain Mohammed |

What each feature does, in short:

- **AUTH:** create an account, verify the mobile number with a code, sign in with email or mobile, reset a password, choose interests, area and alerts, and manage the profile (appearance, language, privacy).
- **F01:** Home feed with featured offers and categories, search, filters and sort, and the business page with the registered badge, offer terms, countdown and a refreshing offer code. Customers can report an offer.
- **F02:** full-screen reels with *For you* and *Following* feeds; like, comment, save, share and report a reel; delete your own comments and report other people's; the offer button opens the business page.
- **F03:** order an offer for a pickup time, apply a voucher, get an order number, pickup code and QR code, and follow the order from Placed to Collected. Cancel before the seller accepts; see the reason if it is rejected.
- **F04:** points, Silver and Gold tiers, daily check-in, redeeming points for vouchers, the voucher wallet, and Play & Win (spin wheel and scratch card).
- **F05:** create and edit offers with a photo or a video of up to 60 seconds and start and end dates, submit them for review, see them by status, and fix and resubmit a rejected offer. While a change to a live offer waits for review, customers keep seeing the approved version.
- **F06:** an Apple MapKit map of nearby businesses from the user's location or a chosen area, with offer pins, a category filter and business cards.
- **F07:** approve pending offers or reject them with a reason, and handle reports (dismiss, record a warning against the business, hide the content).
- **F08:** saved offers sorted by how soon they end, an ending-soon badge, an expired section, remove with undo, expiry reminders and notification settings.
- **F09:** pickup settings (location, hours, time slots), the order queue, accept or reject with a reason, mark ready, and hand over with the customer's pickup code.
- **F10:** Play & Win campaigns linked to a live offer, with prizes, winners cap, plays per day, minimum order, validity and a cost estimate; pause or end a campaign.
- **F11:** a basket of items from one business, pickup or delivery time, pay at pickup or with BenefitPay, one order that the seller receives in F09.
- **F12:** a home business applies for a merchant account and follows its status; staff approve or decline with a reason.
- **F13:** the seller's Posts tab with their reels and photos; edit the caption, hide a post from the feed or delete it, and see its likes, comments and saves. (Views are shown for the sample posts only; live views aren't counted in Firestore.)
- **RTL-1:** the whole customer app in English or Arabic, mirrored right to left (Profile › Language).

## Team

| Student ID | Name | GitHub | Develops | Tests |
|---|---|---|---|---|
| 202303186 | Husain Jaafar (group leader) | [@H-Dev-01](https://github.com/H-Dev-01) | F03, F08 | AUTH, F02 |
| 202303526 | Ali Khalifa | [@AliKhalifa05](https://github.com/AliKhalifa05) | F01, F06 | F05, F09, F13 |
| 202305766 | Hasan Abbas | [@HassanAbbas5766](https://github.com/HassanAbbas5766) | F02, F07 | F01, F10, F12 |
| 202300580 | Abbas Naser | [@Abbas-prog-dev](https://github.com/Abbas-prog-dev) | F04, F09, RTL-1 | F03, F07 |
| 202402183 | Hussain Mohammed | [@hussainmrq](https://github.com/hussainmrq) | AUTH, F11, F12 | F06, RTL-1 |
| 202303626 | Mohamed Aswad | [@MohdAswad](https://github.com/MohdAswad) | F05, F10, F13 | F04, F08, F11 |

Tutor: Haetham Alhaddad.

## Requirements

- macOS with **Xcode 27** (the project was created with Xcode 27.0).
- iOS **27.0** or later. Runs on iPhone and iPad simulators (tested on iPhone 18 Pro and iPad).
- An internet connection the first time, so Xcode can download the Firebase package. The app itself also works offline in demo mode.
- **Real data:** the app uses our Firebase project and Cloudinary. Create an account on the welcome page, or use the test accounts below.

## Running the app

1. Clone the repository:
   ```
   git clone https://github.com/H-Dev-01/Waffer.git
   ```
2. Open `Waffer.xcodeproj` in Xcode. Xcode downloads the Firebase iOS SDK through Swift Package Manager (File › Packages › Resolve Package Versions if it doesn't start by itself).
3. Choose an iPhone or iPad simulator and press **Run** (⌘R).

### Live mode and demo mode

The app has two modes, decided when it starts (`Waffer/Backend/Backend.swift`):

| Mode | When | Data |
|---|---|---|
| **Live** | `GoogleService-Info.plist` is in the app (it is in this repo) | Firebase Authentication, Cloud Firestore and Cloudinary. Orders, approvals, reports and campaigns pass between the customer, seller and staff apps in real time. |
| **Demo** | No plist, or demo mode forced | The sample data in `SampleData.swift`, stored on the device. Nothing goes online. |

To force demo mode (for example with no internet), add this launch argument in Xcode › Product › Scheme › Edit Scheme… › Run › Arguments:
```
-waffer.backend.demoMode YES
```

### Setting up a new Firebase project (only if you don't use ours)

The repo already points at our Firebase project (`waffer-cf5bc`). To use your own instead:

1. Create a Firebase project with an iOS app whose bundle ID is `Husain.Waffer`, and turn on **Authentication** (Email/Password and Anonymous) and **Cloud Firestore**.
2. Replace `Waffer/GoogleService-Info.plist` with your project's file.
3. Publish `firestore.rules` (Firestore Database › Rules) and add a `staff/{uid}` document for each staff account. The steps are at the top of that file.
4. Seed the sample catalogue: sign in as staff, add the launch argument `-seedFirestore`, run once, then remove it. `-seedReels` does the same for the sample reels.
5. For uploads, create a Cloudinary **unsigned** upload preset and set the cloud name and preset in `Waffer/Backend/CloudinaryUploader.swift`.

## Test accounts and test data

Demo mode has these accounts (password `waffer123` for all of them):

| Role | Account | What you can do |
|---|---|---|
| Customer | `ahmed@example.com` (or mobile 3312 4821) | Browse, reels, save, order, basket, rewards, Play & Win |
| Seller | `ummali@example.com` | Welcome › I already have an account › **Business sign in**: Umm Ali's Kitchen's offers, orders, campaigns and posts |
| Waffer staff | `staff@waffer.bh` | Profile › Admin console: review offers, reports and business applications |

In live mode the accounts are Firebase Authentication users. The team's live demo accounts are kept out of this public repo; staff accounts are the users listed in `staff/{uid}`.

The sample data has nine Bahraini home businesses with menus and offers (`Waffer/Shared/SampleData.swift`, photos and videos in `SampleMedia.swift`), six reels with videos, sample orders, vouchers, reward campaigns, reports and business applications (in each feature's store), so every feature can be shown without setting anything up. In live mode the same catalogue is copied into Firestore with `-seedFirestore` and `-seedReels`.

## Architecture

The app follows **MVVM** with SwiftUI and the Observation framework.

| Layer | What it is | Examples |
|---|---|---|
| **Model** | Plain `struct`s and `enum`s, `Codable` where they are stored | `Offer`, `Business`, `PickupOrder`, `Reel`, `RewardCampaign`; Firestore records in `Backend/Records.swift` |
| **ViewModel** | One `@Observable` store per feature. It owns the feature's state, its rules and its Firestore listeners | `DiscoveryStore` (F01/F06), `ReelStore` (F02), `OrderStore` (F03), `RewardsStore` (F04), `BasketStore` (F11), `AccountStore` (AUTH) |
| **View** | SwiftUI views that read a store and send user actions to it | `HomeView`, `ReelsView`, `OrderStatusView`, `NearbyMapView` |
| **Services** | Shared code with no UI | `Backend` (Firebase setup and mode), `FirestorePath`, `CloudinaryUploader`, `LocationService`, `ExpiryReminderScheduler` |

State management:

- The stores are created once in `WafferApp` with `@State` and passed down with `.environment(...)`. Views read them with `@Environment(StoreType.self)`.
- Views keep their own screen state (a text field, a selected tab, a sheet) in `@State`, and pass it to child views with `@Binding` or `@Bindable`.
- Small preferences (appearance, language, notification settings, demo mode) are in `@AppStorage` / `UserDefaults`. The signed-in session is kept by Firebase Authentication.
- Navigation uses `NavigationStack` with typed destinations (`AppRouter`, `MerchantRouter`), sheets and full-screen covers. Lists use `List`, `LazyVStack` and `LazyVGrid`; settings and sign-up use `Form`-style sections.

Folder layout:

```
Waffer/
├── WafferApp.swift          app entry: creates the stores, starts Firebase
├── ContentView.swift        customer, seller or admin app; splash; language and appearance
├── Backend/                 Firebase setup, Firestore paths and records, Cloudinary, seeding
├── Shared/                  theme, sample data and media, routers, accessibility helpers, splash
├── Features/
│   ├── Account/             AUTH
│   ├── F01 Deals/ … F13 Merchant Posts/   one folder per feature
├── Assets.xcassets          app icon, launch screen, colours, sample photos
└── Localizable.xcstrings    English and Arabic text
firestore.rules              Firestore security rules
```

## Backend: Firebase and Cloudinary

**Firebase Authentication** holds customer, seller and staff accounts (email and password). Before sign-in the app opens an anonymous session so the security rules always see a user.

**Cloud Firestore** collections:

| Collection | Used by |
|---|---|
| `users/{uid}` (+ saved offers, likes, follows, vouchers, points) | AUTH, F02, F04, F08 |
| `businesses/{id}` (+ `menu`, `slots`) | F01, F06, F09, F12 |
| `offers/{id}` | F01, F05, F07 |
| `orders/{id}`, `counters/orders` | F03, F09, F11 |
| `reels/{id}` (+ `comments`) | F02, F05, F13 |
| `reports/{id}` | F01, F02, F07 |
| `applications/{id}` | F12 |
| `posts/{id}` | F13 |
| `campaigns/{id}` (+ `plays`) | F04, F10 |
| `staff/{uid}` | staff role (set in the Firebase console only) |

Stores listen with snapshot listeners, so a change on one phone (a new order, an approval, a hidden reel) appears on the others straight away. `firestore.rules` gives each role only what it needs: customers own their own data, sellers change only their own business, and only staff approve, hide or verify.

**Cloudinary** stores the photos and videos that sellers upload (offers, reels, posts). The app uploads with an **unsigned upload preset**, so no API secret is in the app, and saves the returned URL in Firestore. Images are requested resized (`w_…, c_limit, q_auto, f_auto`) and videos get a poster frame from Cloudinary.

**On the device:** `UserDefaults` / `@AppStorage` for preferences and settings, and local notifications for expiry reminders and the verification code.

## Design, accessibility and languages

- Built from our Figma prototype, with the brand colours from the Bahraini flag (red `#CE1126`, white) and gold for rewards. Every screen has a light and a dark version.
- The app icon and launch screen show the khatam (eight-point) star with the W. The splash continues the launch screen and opens the app through the star.
- iPhone and iPad: layouts adapt to the screen size and text size (grids change their column count at large text sizes, reels and forms keep a readable width on iPad), in portrait and landscape.
- Apple's Human Interface Guidelines: system navigation and controls, Dynamic Type up to the largest accessibility sizes, VoiceOver labels, hints and announcements, 44-point tap targets and Reduce Motion support (REL-2).
- English and Arabic (RTL-1, Profile › Language): all customer text is in `Localizable.xcstrings`; in Arabic the layout is mirrored and numbers and prices follow the app's language. Names, offers and descriptions that businesses write stay in the language they were written in.

## Libraries, frameworks and references

**Third-party**

| Library / service | How it is used | Added through |
|---|---|---|
| [Firebase iOS SDK](https://github.com/firebase/firebase-ios-sdk) 13.3.0: FirebaseCore, FirebaseAuth, FirebaseFirestore | Accounts, sign-in, the online database and live updates | Swift Package Manager |
| [Cloudinary Upload API](https://cloudinary.com/documentation/image_upload_api_reference) | Uploading and delivering seller photos and videos | Direct HTTPS requests (`CloudinaryUploader.swift`), no SDK |

The Firebase package brings in its own Google dependencies (GoogleUtilities, gRPC, abseil, leveldb, nanopb, Promises, GTMSessionFetcher, AppCheck), listed in `Package.resolved`.

**Apple frameworks**

| Framework | Used for |
|---|---|
| SwiftUI, Observation | All screens and the `@Observable` stores |
| UIKit | The mobile-number field (`NumberField`, AUTH), light and dark theme colours, resizing F05 photos before upload, and right-to-left system controls in Arabic |
| MapKit, CoreLocation | F06 nearby map, F09 pickup location |
| AVKit, AVFoundation | F02 reels and F05 video offers |
| PhotosUI, UniformTypeIdentifiers | F05 picking photos and videos |
| UserNotifications | F08 expiry reminders, AUTH verification code |
| Core Image | F03 pickup QR code |
| CryptoKit | Hashing demo-mode passwords on the device |
| OSLog | Logging |

**Design and media references**

- Figma prototype and Design Document (S6-G2, submitted 22 October 2026).
- Apple Human Interface Guidelines: <https://developer.apple.com/design/human-interface-guidelines>
- Sample photos and videos: see [Sample photos and videos](#sample-photos-and-videos).

## Known limitations

- **Seller and staff screens are in English only.** RTL-1 covers the customer app.
- **The mobile verification code** is delivered as a local notification, not a real SMS (an SMS service needs a paid provider). Debug builds also show it on screen for testing.
- **BenefitPay is simulated:** the payment screen and refund flow work, but no real payment is taken.
- **Reels can take up to about 3 seconds to start** the first time, because each video streams from Cloudinary when its reel comes on screen (there is no preloading).
- **Demo mode keeps its data on the device.** Orders, saved offers, saved reels and vouchers are shared between the demo accounts on the same device. In live mode they belong to each account.
- **Deleting an account** removes the profile, saved offers, vouchers and points history. The orders (so sellers can finish them), the lists of liked and saved reels and followed businesses, reel comments with the author's name, and the daily Play & Win counts stay in Firestore.
- Three colour pairs are below the WCAG 4.5:1 contrast ratio for small text: grey text in light mode (3.9:1), white on red buttons in dark mode (4.1:1) and red text on dark cards (4.3:1). We kept the prototype's colours, as agreed in the REL-2 accessibility review.

## Sample photos and videos

The sample businesses, offers, menu items and reels show real photos and short videos
(`Waffer/Shared/SampleMedia.swift`). Seven photos and the six reel videos are on our
Cloudinary account under `waffer/sample`. The other photos are the ones in
`Assets.xcassets/Posts`, which also work offline. A photo a seller uploads always
replaces the sample one.

Credits:

- Balaleet: "Homemade Balaleet, 2023" by Mohamed Toorani, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), via [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Homemade_Balaleet,_2023.jpg). Resized, otherwise unchanged.
- Sadu textile: Rhodapenmarck, CC0, via [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Textile_Al_Sadu,_Egypte,_collection_privée_de_Ariane_Mawaffo.jpg).
- The other photos and the six reel videos come from free stock libraries (Pexels,
  Unsplash and Pixabay), whose licences allow use in an app without credit. The karak
  photo is a frame from the karak reel.

## How we worked

- **Planning:** five one-week sprints (21 Nov – 25 Dec 2026) on a GitHub project board. Every task is an issue with requirements, acceptance criteria, a test guide, a size and *Blocked by* links. Developers, testers and reviewers for every card are in [docs/sprint-plan.md](docs/sprint-plan.md).
- **Branches and pull requests:** each card is built on its own branch from `main` (`feature/<name>-<card>`) and merged through a pull request. Nothing is merged until the feature's **tester** has tested it and its **reviewer** has approved it. Only the group leader merges into `main`, and nobody pushes to it directly.
- **Testing:** each feature has a test card owned by its tester; results and bugs are recorded on GitHub. The full results are in the [implementation and testing report](docs/implementation-and-testing-report.md) (REL-3).

### Working on a card

1. Move the card to **In Progress** and pull the latest `main`.
2. Create a branch from `main`, for example `feature/ali-F01-1`.
3. Put your code in `Waffer/Features/<Fxx Feature Name>/`. Change shared files (`Waffer/Shared/`, `Waffer/Backend/`, `ContentView.swift`, `WafferApp.swift`) only when needed, and say why in the PR.
4. Commit in small steps with clear messages, then push the branch.
5. Open a pull request into `main`. The template asks for the card number (`Closes #12`), screenshots, a test guide and the checklist.
6. The reviewer reviews and approves; the tester follows the test guide and records the results.
7. The group leader merges the PR and the card moves to **Done**.
