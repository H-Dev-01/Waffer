# Waffer: implementation and testing report

IT8108 Mobile Programming, group project · REL-3 ([#54](https://github.com/H-Dev-01/Waffer/issues/54))

Written by Mohamed Aswad · Tester of this report: Abbas Naser · Reviewer: Hussain Mohammed

Status on 30 December 2026, `main` at `685160e`

## 1. Summary

Waffer is an iOS app in SwiftUI. Customers find deals from home businesses in Bahrain, watch deal reels, order for pickup and earn rewards. Sellers and administrators each have their own part of the app.

- **All ten planned features (F01–F10) are built and in `main`.** So are accounts (AUTH), the business account (F12), merchant posts (F13) and Arabic (RTL-1). So are the basket and checkout (F11), with the button that opens them from a business page ([#144](https://github.com/H-Dev-01/Waffer/issues/144)).
- **Every feature was tested by a team member who did not write it.** Testers opened 23 bug issues. 22 are closed and one is open ([#138](https://github.com/H-Dev-01/Waffer/issues/138)).
- **Two test cards are still open.** F04 ([#46](https://github.com/H-Dev-01/Waffer/issues/46)) waits for [#147](https://github.com/H-Dev-01/Waffer/issues/147). F09 ([#49](https://github.com/H-Dev-01/Waffer/issues/49)) has passing results and approvals, but the card was not closed.
- **The seller backend ([#146](https://github.com/H-Dev-01/Waffer/issues/146)) and the accessibility pass ([#154](https://github.com/H-Dev-01/Waffer/issues/154)) passed their tests** and are in `main`.
- **The end-to-end pass ([#53](https://github.com/H-Dev-01/Waffer/issues/53)) ran on 30 December on a clean install.** Every step worked except one: in demo mode, the customer lost the points of the order after log out. The fix is written and tested, and waits in [#147](https://github.com/H-Dev-01/Waffer/issues/147). Section 6 has the result.

| Feature | Developer | Tester | Last recorded result | Test card |
|---|---|---|---|---|
| F01 Deals, search and offers | Ali Khalifa | Hasan Abbas | Passed, 20 Dec | [#29](https://github.com/H-Dev-01/Waffer/issues/29), closed |
| F02 Deals reels | Hasan Abbas | Husain Jaafar | Passed, 15 Dec | [#44](https://github.com/H-Dev-01/Waffer/issues/44), closed |
| F03 Pickup orders | Husain Jaafar | Abbas Naser | Passed, 5 Dec | [#45](https://github.com/H-Dev-01/Waffer/issues/45), closed |
| F04 Rewards and games | Abbas Naser | Mohamed Aswad | Works, 1 open bug, 30 Dec | [#46](https://github.com/H-Dev-01/Waffer/issues/46), open |
| F05 Merchant offers | Mohamed Aswad | Ali Khalifa | Passed, 26 Dec | [#39](https://github.com/H-Dev-01/Waffer/issues/39), closed |
| F06 Nearby map | Ali Khalifa | Hussain Mohammed | Passed, 23 Dec | [#47](https://github.com/H-Dev-01/Waffer/issues/47), closed |
| F07 Admin review | Hasan Abbas | Abbas Naser | Passed; review approved 21 Dec | [#48](https://github.com/H-Dev-01/Waffer/issues/48), closed |
| F08 Saved offers | Husain Jaafar | Mohamed Aswad | Passed, 21 Dec | [#52](https://github.com/H-Dev-01/Waffer/issues/52), closed |
| F09 Merchant orders | Abbas Naser | Ali Khalifa | Passed (results in [#75](https://github.com/H-Dev-01/Waffer/issues/75)) | [#49](https://github.com/H-Dev-01/Waffer/issues/49), open |
| F10 Reward campaigns | Mohamed Aswad | Hasan Abbas | Passed, 20 Dec | [#50](https://github.com/H-Dev-01/Waffer/issues/50), closed |

## 2. Implementation

| Part | What we used |
|---|---|
| App | SwiftUI, Swift 5 language mode, Xcode 27, iOS 27; 102 Swift files, about 27,800 lines |
| Structure | One folder per feature in `Waffer/Features`, shared models and theme in `Waffer/Shared` |
| Backend | Firebase Authentication and Cloud Firestore; Cloudinary for photos and videos |
| Demo mode | The app also runs with sample data and no Firebase connection |
| Teamwork | GitHub board, one branch per task, 65 pull requests (58 closed, 7 open) |

Each task had a developer, a tester and a reviewer. The tester followed the test guide on the card, recorded pass or fail, and opened a bug issue for each problem. After the fix, the same tester tested again.

Screens were tested on the iPhone 18 Pro and iPhone 18 Pro Max simulators and on real iPhones and iPads. The project has no automated test target. The logic tests for F03 and F07 were run outside the Xcode project, on the team's own files.

## 3. The ten features

### F01 Deals browsing, search, filters and offer details

Home shows the area, a banner, homemade favourites and a deals feed with category pills. Customers can search, filter, open a business page, show an offer code or order for pickup.

![F01 Home, search, filters, empty category and dark mode](report/f01-browse.jpg)

![F01 Business page, item, offer code, ended offer and largest text](report/f01-offer.jpg)

*18 December, except largest text (20 December). iPhone 18 Pro simulator, [#97](https://github.com/H-Dev-01/Waffer/issues/97).*

| Run | Result |
|---|---|
| 14 Dec, `d369bf0` | 18 passed, 9 failed, 2 not run |
| 18 Dec, [#97](https://github.com/H-Dev-01/Waffer/issues/97) | 10 of 11 retest checks passed |
| 20 Dec, [#97](https://github.com/H-Dev-01/Waffer/issues/97) | Last bug ([#111](https://github.com/H-Dev-01/Waffer/issues/111)) fixed. All 11 checks pass |

Bugs found and fixed: [#87](https://github.com/H-Dev-01/Waffer/issues/87) to [#96](https://github.com/H-Dev-01/Waffer/issues/96) and [#111](https://github.com/H-Dev-01/Waffer/issues/111). Examples are the wrong offer code on a favourite ([#89](https://github.com/H-Dev-01/Waffer/issues/89)), no result for a curly apostrophe ([#88](https://github.com/H-Dev-01/Waffer/issues/88)) and an ended offer that could still be redeemed ([#96](https://github.com/H-Dev-01/Waffer/issues/96)).

### F02 Deals reels

Full-screen reels with like, comment, save, share, report and a link to the offer. Customers can follow businesses and see their saved reels in Profile.

![F02 Reels, comments, share, report, following and saved reels](report/f02-reels.jpg)

*6 December, iPhone 18 Pro simulator, first test run ([#44](https://github.com/H-Dev-01/Waffer/issues/44)).*

| Run | Result |
|---|---|
| 6 Dec | 11 of 13 passed. Dark mode was blocked and largest text failed ([#79](https://github.com/H-Dev-01/Waffer/issues/79)) |
| 10 and 14 Dec | Dark mode passed. New large-text bugs [#83](https://github.com/H-Dev-01/Waffer/issues/83), [#85](https://github.com/H-Dev-01/Waffer/issues/85) and [#86](https://github.com/H-Dev-01/Waffer/issues/86) |
| 15 Dec | All checks pass, no open F02 bugs |
| 24 Dec, iPad | Largest text and VoiceOver passed on the Firestore version ([#126](https://github.com/H-Dev-01/Waffer/issues/126)) |

### F03 Pickup orders

The customer picks a quantity, a pickup time and a voucher, then gets an order number and a 4-digit pickup code. My orders shows the status until the order is collected.

![F03 Review order, order placed, status, rejected order and My orders](report/f03-orders.jpg)

*28 December, iPhone 18 Pro simulator, demo mode.*

| Run | Result |
|---|---|
| First run | 18 of 20 passed. Two low-severity rules were missing in the store |
| 5 Dec, iPad, [#74](https://github.com/H-Dev-01/Waffer/issues/74) | Both fixed. All checks pass |
| 22 and 23 Dec, iPad, live Firestore, [#116](https://github.com/H-Dev-01/Waffer/issues/116) | Live status, full time slots, voucher return and order numbers passed |

One more bug was found during the F08 test: the second pickup time was always refused. It was fixed, and the time was accepted in the test on 20 December ([#77](https://github.com/H-Dev-01/Waffer/issues/77)).

### F04 Mini-game and rewards

Customers collect points, check in daily, redeem points for vouchers and play a spin wheel or scratch card.

![F04 Points, check-in, redeem, voucher code and wallet](report/f04-rewards.jpg)

![F04 Play and win, spin wheel, prize, and a prize used in an order](report/f04-play-and-win.jpg)

![F04 Dark mode](report/f04-dark.jpg)

*Play and win, the wheel and the prize: 28 December. Other pictures: mid-December test of [#75](https://github.com/H-Dev-01/Waffer/issues/75). iPhone 18 Pro simulator, demo mode.*

| Run | Result |
|---|---|
| 14 and 15 Dec, [#75](https://github.com/H-Dev-01/Waffer/issues/75) | Main steps worked. Points and vouchers were not saved after a restart |
| 23 Dec, [#75](https://github.com/H-Dev-01/Waffer/issues/75) | Passed, with notes on the largest text size |
| 25 Dec, `main` `4515aaa` | 11 of 13 checks passed. Largest text was waiting for [#129](https://github.com/H-Dev-01/Waffer/issues/129), now merged. Account change failed ([#138](https://github.com/H-Dev-01/Waffer/issues/138)) |
| [#142](https://github.com/H-Dev-01/Waffer/issues/142), demo mode | Passed after rewards moved to Firestore |
| 30 Dec, `main` `685160e` with [#147](https://github.com/H-Dev-01/Waffer/issues/147) | Check-in, the wheel and the voucher passed. Points of an order were lost after log out in demo mode; passed with the fix |

**Still open:** in demo mode, a new customer on the same phone gets the previous customer's points and vouchers ([#138](https://github.com/H-Dev-01/Waffer/issues/138)). The fix is in [#147](https://github.com/H-Dev-01/Waffer/issues/147), which is not merged yet. The end-to-end test found that this fix also needs the customer who logged out to receive the points of the handover. That change is written and tested, and posted on [#147](https://github.com/H-Dev-01/Waffer/issues/147).

### F05 Merchant offers

Sellers create an offer, add a photo or a video of up to 60 seconds, and send it for review. A rejected offer shows the reason and can be sent again.

![F05 My offers, form, media, sent for review, rejected offer and dark mode](report/f05-offers.jpg)

*New offer: 28 December, simulator. Other pictures: 21 December, iPhone ([#39](https://github.com/H-Dev-01/Waffer/issues/39)). The "Sent for review" text was changed later in [#141](https://github.com/H-Dev-01/Waffer/issues/141).*

| Run | Result |
|---|---|
| 11 Dec, [#60](https://github.com/H-Dev-01/Waffer/issues/60) | Main steps passed. Dark mode and prices in Arabic digits failed, then passed on 17 Dec |
| 21 Dec, [#59](https://github.com/H-Dev-01/Waffer/issues/59) | All passed except [#120](https://github.com/H-Dev-01/Waffer/issues/120), [#121](https://github.com/H-Dev-01/Waffer/issues/121) and [#122](https://github.com/H-Dev-01/Waffer/issues/122) |
| 21 Dec, [#124](https://github.com/H-Dev-01/Waffer/issues/124) | All three bugs fixed, in light, dark and largest text |
| 26 Dec, [#141](https://github.com/H-Dev-01/Waffer/issues/141) | Start dates and edits to live offers passed on `main` |
| 28 and 29 Dec, live Firebase, [#146](https://github.com/H-Dev-01/Waffer/issues/146) | Offers with photo and video, approval, rejection and price changes passed on an iPad and an iPhone |

### F06 Nearby map

A map shows businesses with their offers. Customers can use their location or choose an area, and filter by category. The cards and pins move together.

![F06 Map, filtered map and Choose area](report/f06-map.jpg)

*23 December, iPhone 11 ([#47](https://github.com/H-Dev-01/Waffer/issues/47)).*

| Run | Result |
|---|---|
| 11 Dec, [#80](https://github.com/H-Dev-01/Waffer/issues/80) | 11 of 11 passed |
| 23 Dec, `main` | 11 of 11 passed, plus dark mode, largest text and VoiceOver on the phone |

The empty state could not be tested, because every category has a business in the sample data. Driving time and directions ([#136](https://github.com/H-Dev-01/Waffer/issues/136)) were added after this run and are not part of this result.

### F07 Administrator review and reports

Staff approve or reject listings with a reason, and handle reports by dismissing them, warning the seller or hiding the content.

![F07 Admin home, listings, review, reports and dark mode](report/f07-admin.jpg)

*First four screens: 28 December. Report and dark mode: 18 December.*

| Run | Result |
|---|---|
| First run | 11 of 12 passed. The store accepted a rejection without a reason |
| Retest of `97afd62`, iPad | Passed, with the largest text size |
| 21 Dec, [#59](https://github.com/H-Dev-01/Waffer/issues/59) | Review build passed. An empty rejection reason is refused |
| 22 Dec, iPad, live Firestore, [#126](https://github.com/H-Dev-01/Waffer/issues/126) | Report, hide, reject and approve passed |

### F08 Saved offers and expiry

Saved offers are sorted by end date, with an expired section and undo. The app can remind the customer before an offer ends.

![F08 Saved offers, edit, undo, empty state and dark mode](report/f08-saved-offers.jpg)

![F08 Notification permission and settings](report/f08-notifications.jpg)

*List: 14 December test. Notifications: 19 December, [#98](https://github.com/H-Dev-01/Waffer/issues/98).*

| Run | Result |
|---|---|
| 14 Dec | Works, with 5 points to fix. Example: reminders did not start for most users |
| 21 Dec, `main` | All 14 checks passed and all 5 points fixed |

Not tested: waiting for a real reminder to arrive.

### F09 Merchant pickup orders

Sellers set opening hours and pickup slots, accept or reject orders with a reason, mark them ready, and confirm the pickup code.

![F09 Orders, settings, order detail, reject, wrong code and collected](report/f09-orders.jpg)

*20 December, iPhone ([#75](https://github.com/H-Dev-01/Waffer/issues/75)).*

| Run | Result |
|---|---|
| 20 Dec, [#75](https://github.com/H-Dev-01/Waffer/issues/75) | All 13 steps passed, with three small issues |
| 22 Dec | Two handover problems found: "Confirm collected" ignored taps, and Arabic digits were refused |
| Retest of `36a4397` | Both fixed. Approved by the tester |

The results are in [#75](https://github.com/H-Dev-01/Waffer/issues/75). The table in the test card ([#49](https://github.com/H-Dev-01/Waffer/issues/49)) is still empty.

### F10 Reward campaigns

Sellers link a game to a live offer and set the prize, the winners cap and the rules. They see a cost estimate and the results, and can pause or end the campaign.

![F10 Campaigns, form, error, summary, dark mode and largest text](report/f10-campaigns.jpg)

*18 December, except largest text (20 December). iPhone 18 Pro simulator, [#60](https://github.com/H-Dev-01/Waffer/issues/60).*

| Run | Result |
|---|---|
| 14 Dec | 11 passed, 5 failed, 2 blocked |
| 18 Dec | 14 passed, 2 failed ([#109](https://github.com/H-Dev-01/Waffer/issues/109), [#110](https://github.com/H-Dev-01/Waffer/issues/110)), 2 blocked |
| 20 Dec | 16 passed, 0 failed, 2 blocked |

The two blocked steps needed the customer game (F04). They were checked in the F04 test on 23 December: a new campaign appears in Play and win, and a paused one is locked.

## 4. Extra features from the Figma prototype

### AUTH Accounts

![AUTH Welcome, sign in, create account, profile, settings and account management](report/auth-accounts.jpg)

*28 December, iPhone 18 Pro simulator, demo mode.*

Husain Jaafar tested 11 steps on [#77](https://github.com/H-Dev-01/Waffer/issues/77). Ten passed. Appearance failed because the app stayed light; it was fixed and passed the retest. Ali Khalifa tested the Firebase version ([#139](https://github.com/H-Dev-01/Waffer/issues/139)) on a real iPhone. His first test found that the next customer saw the previous customer's orders. The retest passed together with [#145](https://github.com/H-Dev-01/Waffer/issues/145). On 28 December he ran the remaining steps he could do with one phone, and they passed: the area chosen at sign-up, changing the password, and signing in or out with no connection.

### F11 Basket and checkout

![F11 View basket button, basket, checkout, BenefitPay, order confirmed and a second business](report/f11-basket.jpg)

![F11 Delivery order and its status](report/f11-checkout-delivery.jpg)

*Basket and BenefitPay: 28 December, `main` with [#144](https://github.com/H-Dev-01/Waffer/issues/144). Delivery: 21 December ([#77](https://github.com/H-Dev-01/Waffer/issues/77)). iPhone 18 Pro simulator, demo mode.*

| Run | Result |
|---|---|
| 15 Dec, [#77](https://github.com/H-Dev-01/Waffer/issues/77) | No delivery order could be placed |
| 20 Dec, [#77](https://github.com/H-Dev-01/Waffer/issues/77) | Delivery passed. One live offer was missing in the basket |
| 21 Dec, [#77](https://github.com/H-Dev-01/Waffer/issues/77) | All remaining points passed |
| 28 Dec, [#144](https://github.com/H-Dev-01/Waffer/issues/144) with `main` | All 5 steps passed: add, view basket, checkout and back, second business, empty basket. Starting a new basket and paying also passed |

Mohamed Aswad tested F11. The BenefitPay payment is simulated and asks for no card details.

### F12 Business account

![F12 Account type, sign-up, status, applications, review and decline](report/f12-business.jpg)

*28 December, iPhone 18 Pro simulator, demo mode.*

Hasan Abbas tested sign-up, review, decline, resubmit and approval on an iPad ([#69](https://github.com/H-Dev-01/Waffer/issues/69), [#70](https://github.com/H-Dev-01/Waffer/issues/70)). All steps passed. Two sheets failed at the largest text size and were changed in [#77](https://github.com/H-Dev-01/Waffer/issues/77). Hussain Mohammed checked the Decline sheet again at the largest text with [#154](https://github.com/H-Dev-01/Waffer/issues/154), and it fits. The cards do not show a retest of the other sheet. On 28 December he also tested [#150](https://github.com/H-Dev-01/Waffer/issues/150) on an iPad with Firebase: approving an application creates the seller's own business, and it shows in search and on the map.

### F13 Merchant posts and insights

![F13 My posts](report/f13-posts.jpg)

![F13 Insights](report/f13-insights.jpg)

*From [#125](https://github.com/H-Dev-01/Waffer/issues/125), iPhone 18 Pro simulator, demo mode.*

Ali Khalifa's first test found four problems, for example a deleted post that stayed hidden after a new approval. All four were fixed, and he approved the retest.

### RTL-1 Arabic and right-to-left

The app switches to Arabic and back from Welcome or from Profile, with no restart. Six screens and the tab bar are in Arabic: Welcome, Home, Reels, Following, Rewards and Profile. Digits stay Western, as in the Figma frames. Names and offers stay as the sellers wrote them.

![RTL-1 Welcome, Home, Reels, Following, Rewards and Profile in Arabic](report/rtl-arabic.jpg)

*28 December, `main` with [#144](https://github.com/H-Dev-01/Waffer/issues/144), iPhone 18 Pro simulator, demo mode.*

Developer: Abbas Naser. Hussain Mohammed tested [#149](https://github.com/H-Dev-01/Waffer/issues/149) on an iPhone 11 on 28 December and approved it. Switching to Arabic and back, all six screens, the back arrow, the scratch card, a restart, and light and dark mode passed. He did not test VoiceOver or the largest text sizes in Arabic.

## 5. Backend

| Task | Pull request | State | Test result |
|---|---|---|---|
| BE-0 Firebase and Cloudinary setup | [#115](https://github.com/H-Dev-01/Waffer/issues/115) | Merged | Used by all later tests |
| BE-1 Accounts | [#139](https://github.com/H-Dev-01/Waffer/issues/139) | Merged | Passed live on an iPhone, with [#145](https://github.com/H-Dev-01/Waffer/issues/145) |
| BE-2 Businesses and offers | [#118](https://github.com/H-Dev-01/Waffer/issues/118) | Merged | Passed live on an iPad |
| BE-3 Reels and moderation | [#126](https://github.com/H-Dev-01/Waffer/issues/126) | Merged | Steps 1 to 5 passed live on an iPad |
| BE-4 Orders and saved offers | [#116](https://github.com/H-Dev-01/Waffer/issues/116) | Merged | Passed live on an iPad |
| BE-5 Rewards and order queue | [#142](https://github.com/H-Dev-01/Waffer/issues/142) | Merged | Passed in demo mode. The developer also checked his follow-up fixes live ([#147](https://github.com/H-Dev-01/Waffer/issues/147)) |
| BE-6 Seller offers, campaigns, posts | [#146](https://github.com/H-Dev-01/Waffer/issues/146) | Merged | The first live test found 3 problems. All are fixed. The live retests passed on an iPad and an iPhone |
| BE-7 Security rules | [#140](https://github.com/H-Dev-01/Waffer/issues/140) | Merged | 35 of 35 checks passed in the local emulator. The two-device test has no result yet |

## 6. Known issues and open work

**Not finished on 30 December**

| Item | What is missing |
|---|---|
| End-to-end pass ([#53](https://github.com/H-Dev-01/Waffer/issues/53)) | Done in demo mode, see below. After [#147](https://github.com/H-Dev-01/Waffer/issues/147) is merged, the points step needs a short check on `main` |
| Accessibility pass ([#51](https://github.com/H-Dev-01/Waffer/issues/51)) | [#154](https://github.com/H-Dev-01/Waffer/issues/154) is merged. VoiceOver in the basket, checkout and admin screens was not tested |
| Seller backend ([#146](https://github.com/H-Dev-01/Waffer/issues/146)) | Merged. Two devices at once and the new rules are not tested. A like and a comment stayed after every approval, but not every case of the likes fix was tested |
| Security rules ([#140](https://github.com/H-Dev-01/Waffer/issues/140)) | Merged. [#150](https://github.com/H-Dev-01/Waffer/issues/150) is merged, so they can be published. Then they need a test with two devices |
| Rewards follow-up ([#147](https://github.com/H-Dev-01/Waffer/issues/147)) | The fix for [#138](https://github.com/H-Dev-01/Waffer/issues/138) passed on an iPad with Firebase. It waits for a last merge of `main` and the points fix for demo mode |
| Other open pull requests | Approved: [#148](https://github.com/H-Dev-01/Waffer/issues/148) app icon, [#159](https://github.com/H-Dev-01/Waffer/issues/159) Arabic for all customer screens and last fixes, [#160](https://github.com/H-Dev-01/Waffer/issues/160) reels fixes, [#161](https://github.com/H-Dev-01/Waffer/issues/161) launch screen, [#162](https://github.com/H-Dev-01/Waffer/issues/162) README |

On 29 December, Mohamed Aswad merged the ten pull requests that were open into one local copy of `main`. Only [#147](https://github.com/H-Dev-01/Waffer/issues/147) had a conflict, in `WafferApp.swift`. The app built with no errors and ran in demo mode on the iPhone 18 Pro simulator. With the two lines for [#138](https://github.com/H-Dev-01/Waffer/issues/138), each account kept its own points after log out. This copy was not pushed.

**End-to-end result, 30 December**

Clean install, iPhone 18 Pro Max simulator, iOS 27, demo mode, light mode. The build was `main` `685160e` with the seven open pull requests merged in a local copy.

| Step | Result |
|---|---|
| Seller sends a new offer with a photo for review | Passed |
| Staff see the right price, dates and photo, and approve it | Passed |
| Customer finds the offer and orders it | Passed. BD 5.000 − 1.000 = 4.000 |
| Seller accepts, marks ready and confirms the pickup code | Passed |
| Customer gets the points | Failed: 0 points after signing in again. Passed with the fix: 36 points for a second order |
| Daily check-in | Passed, 0 to 20 points |
| Play and win | Passed. The 20% voucher is in the wallet |

The launch screen ([#161](https://github.com/H-Dev-01/Waffer/issues/161)) also passed: first launch, Arabic text, dark mode, Reduce Motion and opening from the background. It was not tested on an iPad.

**Known issues**

- In demo mode, accounts on the same phone share points and check-ins until [#138](https://github.com/H-Dev-01/Waffer/issues/138) is fixed. Orders, the wallet and saved offers stay shared; the team accepted this as a limit of demo mode.
- A scheduled offer can still appear in Reels before its start date ([#39](https://github.com/H-Dev-01/Waffer/issues/39)).
- When staff hide a reported offer, its reel stays in Reels ([#146](https://github.com/H-Dev-01/Waffer/issues/146)). [#159](https://github.com/H-Dev-01/Waffer/issues/159) is meant to fix this.
- When a hidden offer is approved again, its reel stays hidden ([#159](https://github.com/H-Dev-01/Waffer/issues/159)).
- When the app starts slowly, the splash animation can be cut short ([#161](https://github.com/H-Dev-01/Waffer/issues/161)).
- At the largest text size, a label overlaps the drawing on Add media ([#39](https://github.com/H-Dev-01/Waffer/issues/39)), and some words split on the seller's Orders screen ([#125](https://github.com/H-Dev-01/Waffer/issues/125)).
- After logging out with no connection, offers and reels may not update until the app is opened again ([#139](https://github.com/H-Dev-01/Waffer/issues/139)).
- Three colours are a little under the 4.5:1 contrast target: grey text in light mode (3.9:1), white on red buttons in dark mode (4.1:1) and red text on dark cards (4.3:1). They come from the Figma design, so the team kept them ([#154](https://github.com/H-Dev-01/Waffer/issues/154)).
- The mobile number did not show while typing on an iPad ([#156](https://github.com/H-Dev-01/Waffer/issues/156)). It is fixed in [#154](https://github.com/H-Dev-01/Waffer/issues/154), but not checked again on that iPad.
- In Arabic, the daily check-in shows 20+ instead of +20, and a few labels are still in English ([#149](https://github.com/H-Dev-01/Waffer/issues/149)).
- Views, shares and followers are not counted in Firestore.
- The automatic iOS build check on GitHub never ran. It stayed in the queue, so builds were checked in Xcode and with xtool.

**Not tested**

- Two customers ordering at the same moment from two devices.
- A real reminder arriving, and an offer ending while Saved offers is open.
- VoiceOver on the basket, checkout and business application screens on a real device.
- A campaign, order or seller journey on two devices at once with the new security rules.

## 7. Future work

1. Send push notifications for order status and offer decisions.
2. Connect real BenefitPay payments, Sign in with Apple and Google Sign-In.
3. Translate the remaining screens to Arabic.
4. Add automated tests to the Xcode project and get the GitHub build check running.
5. Count real views, shares and followers for seller insights.

## 8. Evidence

The full results are on the test cards linked in section 1. More screenshots are in these branches, which hold images only and are not for merging: `qa/evidence-14-dec`, `qa/evidence-15-dec-mohamed`, `qa/evidence-16-dec-husain` and `qa/evidence-24-dec-hasan`.
