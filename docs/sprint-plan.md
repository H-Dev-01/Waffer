# Waffer sprint plan

Five one-week sprints from **21 November to 25 December 2026**. Every card is an issue on the [Waffer project board](https://github.com/users/H-Dev-01/projects/11), with its sprint as the milestone, a `size:` label and *Blocked by* links for its dependencies.

## How the cards are set up

- **Developer and tester** come from the design document's feature table and feature details. Nobody tests their own feature.
- **Reviewer** is a third member who is neither the developer nor the tester, rotated so each member reviews one or two features.
- **Size**: XS = 1 pt (under 2 h) · S = 2 pt (half a day) · M = 3 pt (about a day) · L = 5 pt (2–3 days) · XL = 8 pt (most of a sprint).
- **Dependencies**: a card is never planned in an earlier sprint than a card it depends on. Each card lists *Blocked by* and *Blocks*, and the same links are set in GitHub's issue relationships.
- **Testing**: each feature has a `Test Fxx` card owned by its tester, blocked by all of the feature's tasks.
- Templates for new cards (Task, Feature test, Bug) and the pull-request template are in `.github/`.

## Roles per feature

| Feature | Developer | Tester | Reviewer |
|---|---|---|---|
| F01 Deals Browsing, Search, Filters and Offer Details | Ali Khalifa | Hasan Abbas | Mohamed Aswad |
| F02 Deals Reels Viewing and Linked-Offer Navigation | Hasan Abbas | Husain Jaafar | Ali Khalifa |
| F03 Customer Pickup Order Placement and Status | Husain Jaafar | Abbas Naser | Hussain Mohammed |
| F04 Mini-Game and Reward Claim/Redemption | Abbas Naser | Mohamed Aswad | Husain Jaafar |
| F05 Merchant Offer and Promotional-Media Management | Mohamed Aswad | Ali Khalifa | Abbas Naser |
| F06 Nearby-Deals Map and List (advanced) | Ali Khalifa | Hussain Mohammed | Hasan Abbas |
| F07 Administrator Listing Review and Report Handling | Hasan Abbas | Abbas Naser | Mohamed Aswad |
| F08 Saved Offers and Expiry Visibility | Husain Jaafar | Mohamed Aswad | Hasan Abbas |
| F09 Merchant Pickup Order Queue and Status Updates | Abbas Naser | Ali Khalifa | Hussain Mohammed |
| F10 Merchant Reward Campaign and Eligibility Settings | Mohamed Aswad | Hasan Abbas | Husain Jaafar |
| AUTH Accounts: sign-in, onboarding and profile settings | Hussain Mohammed | Husain Jaafar | Abbas Naser |
| F11 Basket and checkout (Figma prototype) | Hussain Mohammed | Mohamed Aswad | Husain Jaafar |
| F12 Business account sign-up and admin applications (Figma prototype) | Hussain Mohammed | Hasan Abbas | Ali Khalifa |
| F13 Merchant posts and insights (Figma prototype) | Mohamed Aswad | Ali Khalifa | Hussain Mohammed |
| RTL Arabic language and right-to-left layout (Figma prototype) | Abbas Naser | Hussain Mohammed | Hasan Abbas |

## Sprint 1: 2026-11-21 → 2026-11-27 (9 cards, 29 pt)

Goal: Foundations: project, design system, data, app shell; first screen of each feature.

| Card | Task | Size | Developer / owner | Tester | Reviewer | Blocked by |
|---|---|---|---|---|---|---|
| #5 `F01-1` | Home: area, banner carousel, Homemade favourites and deals feed with category pills | L | Ali Khalifa | Hasan Abbas | Mohamed Aswad | #3, #4 |
| #6 `F02-1` | Reels feed: full-screen vertical player with swipe | L | Hasan Abbas | Husain Jaafar | Ali Khalifa | #3, #4 |
| #7 `F05-1` | Merchant My Offers list by status | M | Mohamed Aswad | Ali Khalifa | Abbas Naser | #3, #4 |
| #8 `F09-1` | Pickup settings: location, hours, slot length, orders per slot, on/off | M | Abbas Naser | Ali Khalifa | Hussain Mohammed | #3, #4 |
| #2 `SETUP-2` | Design system: colours, typography, buttons, cards and shared components | M | Husain Jaafar | Ali Khalifa | Abbas Naser | #1 |
| #3 `SETUP-3` | Shared data models and sample data | M | Ali Khalifa | Hasan Abbas | Husain Jaafar | #1 |
| #4 `SETUP-4` | App shell: customer tabs, navigation router, seller and admin shells | M | Husain Jaafar | Hussain Mohammed | Abbas Naser | #2 |
| #9 `F07-1` | Admin Home: pending listings and open reports | S | Hasan Abbas | Abbas Naser | Mohamed Aswad | #4 |
| #1 `SETUP-1` | Create the Xcode project, folder structure and repo conventions | S | Husain Jaafar | Ali Khalifa | Abbas Naser | – |

## Sprint 2: 2026-11-28 → 2026-12-04 (8 cards, 34 pt)

Goal: Core flows: offer form, search, business page, review order, listing review, rewards home.

| Card | Task | Size | Developer / owner | Tester | Reviewer | Blocked by |
|---|---|---|---|---|---|---|
| #10 `F01-2` | Search with filters, chips and empty state | L | Ali Khalifa | Hasan Abbas | Mohamed Aswad | #5 |
| #15 `F03-1` | Review order: quantity, pickup slots and price summary | L | Husain Jaafar | Abbas Naser | Hussain Mohammed | #14, #8 |
| #11 `F04-1` | Rewards home: points, tier progress, quick actions and daily check-in | L | Abbas Naser | Mohamed Aswad | Husain Jaafar | #4 |
| #12 `F05-2` | New offer form with validation | L | Mohamed Aswad | Ali Khalifa | Abbas Naser | #7 |
| #13 `F07-2` | Review a pending listing: approve or reject with a reason | L | Hasan Abbas | Abbas Naser | Mohamed Aswad | #9, #12 |
| #14 `F01-3` | Business page: photo, rating, badge, fulfilment, offer terms and countdown | M | Ali Khalifa | Hasan Abbas | Mohamed Aswad | #5 |
| #16 `F02-2` | Following feed and follow suggestions | M | Hasan Abbas | Husain Jaafar | Ali Khalifa | #6 |
| #17 `F08-1` | Save offers and Saved Offers list sorted by end date | M | Husain Jaafar | Mohamed Aswad | Hasan Abbas | #14 |

## Sprint 3: 2026-12-05 → 2026-12-11 (16 cards, 48 pt)

Goal: Connected flows: submit and approve offers, place orders, order queue, reports, redeem points.

| Card | Task | Size | Developer / owner | Tester | Reviewer | Blocked by |
|---|---|---|---|---|---|---|
| #62 `AUTH-1` | Sign in, create account, verify and forgot password | L | Hussain Mohammed | Husain Jaafar | Abbas Naser | #2, #4 |
| #63 `AUTH-2` | Onboarding: interests, area and notifications | M | Hussain Mohammed | Husain Jaafar | Abbas Naser | #62 |
| #18 `F02-3` | Like, comment, save and share a reel | M | Hasan Abbas | Husain Jaafar | Ali Khalifa | #6 |
| #19 `F02-4` | Offer chip to business page and report a reel | M | Hasan Abbas | Husain Jaafar | Ali Khalifa | #6, #14 |
| #20 `F03-2` | Place order: order number and 4-digit pickup code | M | Husain Jaafar | Abbas Naser | Hussain Mohammed | #15 |
| #21 `F04-2` | Redeem points for vouchers, wallet and voucher code | M | Abbas Naser | Mohamed Aswad | Husain Jaafar | #11 |
| #22 `F05-3` | Add a photo or a video up to 60 seconds with 9:16 preview | M | Mohamed Aswad | Ali Khalifa | Abbas Naser | #12 |
| #23 `F05-4` | Submit for review; edit and resubmit a rejected offer | M | Mohamed Aswad | Ali Khalifa | Abbas Naser | #22, #13 |
| #24 `F06-1` | Location permission and Choose Area | M | Ali Khalifa | Hussain Mohammed | Hasan Abbas | #3, #5 |
| #25 `F07-3` | Reports queue: grouped reasons and content preview | M | Hasan Abbas | Abbas Naser | Mohamed Aswad | #9, #19 |
| #26 `F09-2` | Order queue with waiting time | M | Abbas Naser | Ali Khalifa | Hussain Mohammed | #8, #20 |
| #27 `F10-1` | Merchant Rewards tab and new campaign: offer and game type | M | Mohamed Aswad | Hasan Abbas | Husain Jaafar | #23 |
| #67 `F11-1` | Basket: add to basket, items per business and empty state | M | Hussain Mohammed | Mohamed Aswad | Husain Jaafar | #14, #15 |
| #29 `QA-F01` | Test F01: Deals Browsing, Search, Filters and Offer Details | M | Hasan Abbas | Ali Khalifa | Mohamed Aswad | #10, #28 |
| #28 `F01-4` | Redeem offer code and Order for pickup entry | S | Ali Khalifa | Hasan Abbas | Mohamed Aswad | #14 |
| #30 `F08-2` | Remove with undo, expired section and empty state | S | Husain Jaafar | Mohamed Aswad | Hasan Abbas | #17 |

## Sprint 4: 2026-12-12 → 2026-12-18 (15 cards, 59 pt)

Goal: Advanced and end-to-end: order status, handover, Play & Win, campaigns, nearby map.

| Card | Task | Size | Developer / owner | Tester | Reviewer | Blocked by |
|---|---|---|---|---|---|---|
| #31 `F06-2` | Nearby map: pins with offer badges, user position and category filter | XL | Ali Khalifa | Hussain Mohammed | Hasan Abbas | #24, #14, #8 |
| #64 `AUTH-3` | Profile and account settings, including Appearance | L | Hussain Mohammed | Husain Jaafar | Abbas Naser | #62 |
| #33 `F03-3` | My Orders and status tracking | L | Husain Jaafar | Abbas Naser | Hussain Mohammed | #20, #32 |
| #35 `F04-3` | Play & Win: campaigns, rules, spin wheel and result | L | Abbas Naser | Mohamed Aswad | Husain Jaafar | #21, #34 |
| #32 `F09-3` | Order detail: accept or reject with a reason, mark Ready | L | Abbas Naser | Ali Khalifa | Hussain Mohammed | #26 |
| #34 `F10-2` | Campaign rules, cost estimate and launch | L | Mohamed Aswad | Hasan Abbas | Husain Jaafar | #27 |
| #68 `F11-2` | Checkout: pickup time, pay cash or BenefitPay, place the order | L | Hussain Mohammed | Mohamed Aswad | Husain Jaafar | #67, #20 |
| #36 `F07-4` | Resolve a report: dismiss, warn the seller or hide content | M | Hasan Abbas | Abbas Naser | Mohamed Aswad | #25 |
| #37 `F08-3` | Expiry reminders settings and notifications | M | Husain Jaafar | Mohamed Aswad | Hasan Abbas | #17, #21 |
| #38 `F10-3` | Campaign summary: plays, rewards issued and used; pause or end | M | Mohamed Aswad | Hasan Abbas | Husain Jaafar | #34, #35 |
| #71 `F13-1` | Merchant Posts tab: list, delete with confirmation | M | Mohamed Aswad | Ali Khalifa | Hussain Mohammed | #7 |
| #39 `QA-F05` | Test F05: Merchant Offer and Promotional-Media Management | M | Ali Khalifa | Mohamed Aswad | Abbas Naser | #23 |
| #65 `AUTH-4` | Staff sign-in for the Admin console | S | Hussain Mohammed | Husain Jaafar | Abbas Naser | #62, #9 |
| #40 `F02-5` | Saved reels in Profile | S | Hasan Abbas | Husain Jaafar | Ali Khalifa | #18 |
| #41 `F03-4` | Apply a voucher from the wallet in Review Order | S | Husain Jaafar | Abbas Naser | Hussain Mohammed | #15, #21 |

## Sprint 5: 2026-12-19 → 2026-12-25 (18 cards, 58 pt)

Goal: Testing, fixes, accessibility, report and demo.

| Card | Task | Size | Developer / owner | Tester | Reviewer | Blocked by |
|---|---|---|---|---|---|---|
| #69 `F12-1` | Business account sign-up: account type, details, verify and status | L | Hussain Mohammed | Hasan Abbas | Ali Khalifa | #62 |
| #53 `REL-1` | End-to-end integration and regression pass | L | Husain Jaafar | Ali Khalifa | Mohamed Aswad | #29, #44, #45, #46, #39, #47, #48, #52, #49, #50 |
| #73 `RTL-1` | Arabic language and right-to-left layout | L | Abbas Naser | Hussain Mohammed | Hasan Abbas | #64 |
| #42 `F06-3` | Business cards carousel synced with the map | M | Ali Khalifa | Hussain Mohammed | Hasan Abbas | #31 |
| #43 `F09-4` | Handover: pickup code, Collected, points and voucher used | M | Abbas Naser | Ali Khalifa | Hussain Mohammed | #32, #21 |
| #70 `F12-2` | Admin: review business applications (approve or decline with a reason) | M | Hussain Mohammed | Hasan Abbas | Ali Khalifa | #69, #9 |
| #44 `QA-F02` | Test F02: Deals Reels Viewing and Linked-Offer Navigation | M | Husain Jaafar | Hasan Abbas | Ali Khalifa | #16, #19, #40 |
| #45 `QA-F03` | Test F03: Customer Pickup Order Placement and Status | M | Abbas Naser | Husain Jaafar | Hussain Mohammed | #33, #41 |
| #46 `QA-F04` | Test F04: Mini-Game and Reward Claim/Redemption | M | Mohamed Aswad | Abbas Naser | Husain Jaafar | #35 |
| #47 `QA-F06` | Test F06: Nearby-Deals Map and List (advanced) | M | Hussain Mohammed | Ali Khalifa | Hasan Abbas | #42 |
| #48 `QA-F07` | Test F07: Administrator Listing Review and Report Handling | M | Abbas Naser | Hasan Abbas | Mohamed Aswad | #36 |
| #49 `QA-F09` | Test F09: Merchant Pickup Order Queue and Status Updates | M | Ali Khalifa | Abbas Naser | Hussain Mohammed | #43 |
| #50 `QA-F10` | Test F10: Merchant Reward Campaign and Eligibility Settings | M | Hasan Abbas | Mohamed Aswad | Husain Jaafar | #38 |
| #51 `REL-2` | Accessibility and dark mode pass | M | Hussain Mohammed | Hasan Abbas | Husain Jaafar | #33, #42, #35, #64 |
| #54 `REL-3` | Implementation and testing report | M | Mohamed Aswad | Abbas Naser | Hussain Mohammed | #53 |
| #55 `REL-4` | Demo video and presentation | M | Hasan Abbas | Abbas Naser | Ali Khalifa | #53 |
| #72 `F13-2` | Reel and photo insights | S | Mohamed Aswad | Ali Khalifa | Hussain Mohammed | #71, #6 |
| #52 `QA-F08` | Test F08: Saved Offers and Expiry Visibility | S | Mohamed Aswad | Husain Jaafar | Hasan Abbas | #30, #37 |

## Points per member and sprint

| Member | S1 | S2 | S3 | S4 | S5 | Total |
|---|---|---|---|---|---|---|
| Husain Jaafar | 8 | 8 | 5 | 10 | 8 | 39 |
| Ali Khalifa | 8 | 8 | 5 | 11 | 6 | 38 |
| Hasan Abbas | 7 | 8 | 12 | 5 | 6 | 38 |
| Abbas Naser | 3 | 5 | 6 | 10 | 14 | 38 |
| Mohamed Aswad | 3 | 5 | 9 | 11 | 10 | 38 |
| Hussain Mohammed | 0 | 0 | 11 | 12 | 14 | 37 |

## Notes

- **F07 is developed by Hasan Abbas** (decided 2 Dec, matching the design document's workload paragraph and Hasan's existing work). F06 is still tested by Hussain Mohammed, as in the feature table.
- **AUTH cards** (sign-in, onboarding, profile and account settings, staff sign-in) were added on 2 Dec. They aren't one of the design document's ten features, but the app needs them. Developer: Hussain Mohammed; tester: Husain Jaafar; reviewer: Abbas Naser.
- **Figma-only screens** (F11 basket and checkout, F12 business account and applications, F13 merchant posts, RTL Arabic layout) were added on 2 Dec: F11 and F12 to Hussain Mohammed, F13 to Mohamed Aswad and RTL to Abbas Naser. They are in the final Figma prototype but not in the design document's ten features.
- Owner of a card = the person it is assigned to on GitHub (the developer, or the tester for `Test` cards).
