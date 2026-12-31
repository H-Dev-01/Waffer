# Waffer: implementation and testing report

IT8108 Mobile Programming, group project · REL-3 ([#54](https://github.com/H-Dev-01/Waffer/issues/54))

Written by Mohamed Aswad · Tester of this report: Abbas Naser · Reviewer: Hussain Mohammed

Status on 31 December 2026, `main` at `dadfaa5`

## 1. Summary

Waffer is an iOS app in SwiftUI. Customers find deals from home businesses in Bahrain, watch deal reels, order for pickup and earn rewards. Sellers and administrators each have their own part of the app.

- **All ten planned features (F01–F10) are built and in `main`.** So are accounts (AUTH), the business account (F12), merchant posts (F13) and Arabic (RTL-1). So are the basket and checkout (F11), Arabic for every customer screen ([#159](https://github.com/H-Dev-01/Waffer/issues/159)), the app icon ([#148](https://github.com/H-Dev-01/Waffer/issues/148)) and the launch screen ([#161](https://github.com/H-Dev-01/Waffer/issues/161)).
- **Every feature was tested by a team member who did not write it.** Testers opened 23 bug issues. All 23 are closed.
- **All ten test cards are closed.** F04 ([#46](https://github.com/H-Dev-01/Waffer/issues/46)) passed its final test on 30 December. F09 ([#49](https://github.com/H-Dev-01/Waffer/issues/49)) passed the same day; its VoiceOver swipe check was not run, and the team agreed to close the card with that written here.
- **The seller backend ([#146](https://github.com/H-Dev-01/Waffer/issues/146)) and the accessibility pass ([#154](https://github.com/H-Dev-01/Waffer/issues/154)) passed their tests** and are in `main`.
- **The end-to-end pass ([#53](https://github.com/H-Dev-01/Waffer/issues/53)) ran on 30 December on a clean install, and every step works.** It found one bug: in demo mode, the customer lost the points of an order after log out. It was fixed in [#147](https://github.com/H-Dev-01/Waffer/issues/147) and passed the retest the same day. Section 6 has the result. On 31 December, Ali Khalifa ran it again on a clean install on an iPad, with the last three fixes, and every step passed.

| Feature | Developer | Tester | Last recorded result | Test card |
|---|---|---|---|---|
| F01 Deals, search and offers | Ali Khalifa | Hasan Abbas | Passed, 20 Dec | [#29](https://github.com/H-Dev-01/Waffer/issues/29), closed |
| F02 Deals reels | Hasan Abbas | Husain Jaafar | Passed, 15 Dec | [#44](https://github.com/H-Dev-01/Waffer/issues/44), closed |
| F03 Pickup orders | Husain Jaafar | Abbas Naser | Passed, 5 Dec | [#45](https://github.com/H-Dev-01/Waffer/issues/45), closed |
| F04 Rewards and games | Abbas Naser | Mohamed Aswad | Passed, 30 Dec | [#46](https://github.com/H-Dev-01/Waffer/issues/46), closed |
| F05 Merchant offers | Mohamed Aswad | Ali Khalifa | Passed, 26 Dec | [#39](https://github.com/H-Dev-01/Waffer/issues/39), closed |
| F06 Nearby map | Ali Khalifa | Hussain Mohammed | Passed, 23 Dec; Arabic map 30 Dec | [#47](https://github.com/H-Dev-01/Waffer/issues/47), closed |
| F07 Admin review | Hasan Abbas | Abbas Naser | Passed; review approved 21 Dec | [#48](https://github.com/H-Dev-01/Waffer/issues/48), closed |
| F08 Saved offers | Husain Jaafar | Mohamed Aswad | Passed, 21 Dec | [#52](https://github.com/H-Dev-01/Waffer/issues/52), closed |
| F09 Merchant orders | Abbas Naser | Ali Khalifa | Passed, 30 Dec; VoiceOver swipe check not run | [#49](https://github.com/H-Dev-01/Waffer/issues/49), closed |
| F10 Reward campaigns | Mohamed Aswad | Hasan Abbas | Passed, 20 Dec | [#50](https://github.com/H-Dev-01/Waffer/issues/50), closed |

## 2. Implementation

| Part | What we used |
|---|---|
| App | SwiftUI, Swift 5 language mode, Xcode 27, iOS 27; 105 Swift files, about 28,500 lines |
| Structure | One folder per feature in `Waffer/Features`, shared models and theme in `Waffer/Shared` |
| Backend | Firebase Authentication and Cloud Firestore; Cloudinary for photos and videos |
| Demo mode | The app also runs with sample data and no Firebase connection |
| Teamwork | GitHub board, one branch per task, 72 pull requests (70 closed; this report and [#169](https://github.com/H-Dev-01/Waffer/issues/169) are the last two) |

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
| 30 Dec, [#160](https://github.com/H-Dev-01/Waffer/issues/160), iPad | Reels with sample videos passed: no size change when a video starts, and no black screen without a connection |
| 30 Dec, `main` `5890c3a` with the settings of [#167](https://github.com/H-Dev-01/Waffer/issues/167), iPhone 18 Pro Max simulator, demo mode | All six reels play and loop, with no black screen and no size change. The two landscape videos show whole and the vertical ones fill the screen. A reel starts within 3 seconds the first time, and within about 2 seconds after coming back to it. After switching tabs, the same reel plays again from its beginning |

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
| 30 Dec, `main` `685160e` with [#147](https://github.com/H-Dev-01/Waffer/issues/147) | Check-in, the wheel and the voucher passed. The points of an order were lost after log out in demo mode |
| 30 Dec, retest of `ba704e8` | Passed. 20 points from the check-in and 48 from the order gave 68 after signing in again |

**Fixed:** a new customer on the same phone got the previous customer's points and vouchers ([#138](https://github.com/H-Dev-01/Waffer/issues/138)). With [#147](https://github.com/H-Dev-01/Waffer/issues/147), each account keeps its own points, in demo mode and with Firebase. In demo mode, orders, the wallet and saved offers are still shared.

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
| 30 Dec, [#164](https://github.com/H-Dev-01/Waffer/issues/164), iPhone 11 | Passed in Arabic and English: a pin tap opens its own card, a swipe moves one card, and the back arrow points right |
| 30 Dec, [#166](https://github.com/H-Dev-01/Waffer/issues/166), iPhone 11 and iPad | Going back from a business keeps the same card and place on the map. On the iPad, checked by the developer, Home, Search, the map and Rewards stay below the tab bar after going back |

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
| 30 Dec, `main` `fd6cdaf`, iPhone and iPad | Settings, queue, reject, accept and handover passed in light, dark and largest text. A wrong pickup code is refused |

The results of 30 December are on the test card ([#49](https://github.com/H-Dev-01/Waffer/issues/49)), and the reviewer approved them. The VoiceOver swipe check was not run; the labels were only read with the accessibility inspector.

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

Husain Jaafar tested 11 steps on [#77](https://github.com/H-Dev-01/Waffer/issues/77). Ten passed. Appearance failed because the app stayed light; it was fixed and passed the retest. Ali Khalifa tested the Firebase version ([#139](https://github.com/H-Dev-01/Waffer/issues/139)) on a real iPhone. His first test found that the next customer saw the previous customer's orders. The retest passed together with [#145](https://github.com/H-Dev-01/Waffer/issues/145). On 28 December he ran the remaining steps he could do with one phone, and they passed: the area chosen at sign-up, changing the password, and signing in or out with no connection. On 30 December Abbas Naser tested [#163](https://github.com/H-Dev-01/Waffer/issues/163) on an iPad set to Arabic, on live Firebase: the mobile number shows while typing in Create account and Business sign-up, and every step passed.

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

Hasan Abbas tested sign-up, review, decline, resubmit and approval on an iPad ([#69](https://github.com/H-Dev-01/Waffer/issues/69), [#70](https://github.com/H-Dev-01/Waffer/issues/70)). All steps passed. Two sheets failed at the largest text size and were changed in [#77](https://github.com/H-Dev-01/Waffer/issues/77). Hussain Mohammed checked the Decline sheet again at the largest text with [#154](https://github.com/H-Dev-01/Waffer/issues/154), and it fits. The cards do not show a retest of the other sheet. On 29 December Abbas Naser tested [#150](https://github.com/H-Dev-01/Waffer/issues/150) on an iPad with Firebase: approving an application creates the seller's own business, and it shows in search and on the map.

### F13 Merchant posts and insights

![F13 My posts](report/f13-posts.jpg)

![F13 Insights](report/f13-insights.jpg)

*From [#125](https://github.com/H-Dev-01/Waffer/issues/125), iPhone 18 Pro simulator, demo mode.*

Ali Khalifa's first test found four problems, for example a deleted post that stayed hidden after a new approval. All four were fixed, and he approved the retest.

### RTL-1 Arabic and right-to-left

The app switches to Arabic and back from Welcome or from Profile, with no restart. Every customer screen is in Arabic. The first six were Welcome, Home, Reels, Following, Rewards and Profile ([#149](https://github.com/H-Dev-01/Waffer/issues/149)). [#159](https://github.com/H-Dev-01/Waffer/issues/159) added the rest, such as the business page, search, map, basket, checkout, orders and saved offers. The seller and staff screens are in English. Names and offers stay as the sellers wrote them.

[#157](https://github.com/H-Dev-01/Waffer/issues/157) changed the app's Arabic name to وفّر. Prices follow the app's language (BD 4.800 or 4.800 د.ب), and ratings, distances and points always use Western digits, as in the Figma frames.

![RTL-1 Welcome, Home, Reels, Following, Rewards and Profile in Arabic](report/rtl-arabic.jpg)

*28 December, `main` with [#144](https://github.com/H-Dev-01/Waffer/issues/144), iPhone 18 Pro simulator, demo mode.*

Developer: Abbas Naser. Hussain Mohammed tested [#149](https://github.com/H-Dev-01/Waffer/issues/149) on an iPhone 11 on 28 December and approved it. Switching to Arabic and back, all six screens, the back arrow, the scratch card, a restart, and light and dark mode passed. He did not test VoiceOver or the largest text sizes in Arabic.

| Run | Result |
|---|---|
| 30 Dec, [#159](https://github.com/H-Dev-01/Waffer/issues/159), iPhone 11 | Hussain Mohammed: map, area search, all customer screens and the offer code passed in Arabic. Home and the map passed in English |
| 30 Dec, [#159](https://github.com/H-Dev-01/Waffer/issues/159), iPad | Ali Khalifa, the developer: a full order in Arabic passed, also at the largest text size. On the map, the first tap in Arabic opened the wrong card. [#164](https://github.com/H-Dev-01/Waffer/issues/164) fixed it, and his retest on the iPad passed |
| 30 Dec, [#157](https://github.com/H-Dev-01/Waffer/issues/157), iPad | Ali Khalifa: the Arabic name, prices and digits passed in both languages |

## 5. Backend

| Task | Pull request | State | Test result |
|---|---|---|---|
| BE-0 Firebase and Cloudinary setup | [#115](https://github.com/H-Dev-01/Waffer/issues/115) | Merged | Used by all later tests |
| BE-1 Accounts | [#139](https://github.com/H-Dev-01/Waffer/issues/139) | Merged | Passed live on an iPhone, with [#145](https://github.com/H-Dev-01/Waffer/issues/145) |
| BE-2 Businesses and offers | [#118](https://github.com/H-Dev-01/Waffer/issues/118) | Merged | Passed live on an iPad |
| BE-3 Reels and moderation | [#126](https://github.com/H-Dev-01/Waffer/issues/126) | Merged | Steps 1 to 5 passed live on an iPad |
| BE-4 Orders and saved offers | [#116](https://github.com/H-Dev-01/Waffer/issues/116) | Merged | Passed live on an iPad |
| BE-5 Rewards and order queue | [#142](https://github.com/H-Dev-01/Waffer/issues/142), [#147](https://github.com/H-Dev-01/Waffer/issues/147) | Merged | Passed in demo mode. The developer checked [#147](https://github.com/H-Dev-01/Waffer/issues/147) live on an iPad: each account keeps its own points |
| BE-6 Seller offers, campaigns, posts | [#146](https://github.com/H-Dev-01/Waffer/issues/146) | Merged | The first live test found 3 problems. All are fixed. The live retests passed on an iPad and an iPhone |
| BE-7 Security rules | [#140](https://github.com/H-Dev-01/Waffer/issues/140) | Merged | 35 of 35 checks passed in the local emulator. The two-device test has no result yet |

## 6. Known issues and open work

**Not finished on 31 December**

| Item | What is missing |
|---|---|
| End-to-end pass ([#53](https://github.com/H-Dev-01/Waffer/issues/53)) | Passed in demo mode, see below. The same journey with Firebase was not run in one pass |
| Accessibility pass ([#51](https://github.com/H-Dev-01/Waffer/issues/51)) | [#154](https://github.com/H-Dev-01/Waffer/issues/154) is merged. VoiceOver in the basket, checkout and admin screens was not tested |
| Seller backend ([#146](https://github.com/H-Dev-01/Waffer/issues/146)) | Merged. Two devices at once and the new rules are not tested. A like and a comment stayed after every approval, but not every case of the likes fix was tested |
| Security rules ([#140](https://github.com/H-Dev-01/Waffer/issues/140)) | Merged. [#150](https://github.com/H-Dev-01/Waffer/issues/150) is merged, so they can be published. Then they need a test with two devices |
| Last pull request ([#169](https://github.com/H-Dev-01/Waffer/issues/169)) | Corrects one sample price, updates the README and removes the GitHub build check. It is merged after this report |

On 29 December, Mohamed Aswad merged the ten pull requests that were open into one local copy of `main`. Only [#147](https://github.com/H-Dev-01/Waffer/issues/147) had a conflict, in `WafferApp.swift`. The app built with no errors and ran in demo mode on the iPhone 18 Pro simulator. With the two lines for [#138](https://github.com/H-Dev-01/Waffer/issues/138), each account kept its own points after log out. This copy was not pushed.

**End-to-end result, 30 December**

Clean install, iPhone 18 Pro Max simulator, iOS 27, demo mode, light mode. The build was `main` `685160e` with the seven pull requests that were open then, merged in a local copy.

| Step | Result |
|---|---|
| Seller sends a new offer with a photo for review | Passed |
| Staff see the right price, dates and photo, and approve it | Passed |
| Customer finds the offer and orders it | Passed. BD 5.000 − 1.000 = 4.000 |
| Seller accepts, marks ready and confirms the pickup code | Passed |
| Customer gets the points | Failed first: 0 points after signing in again. Passed after the fix in [#147](https://github.com/H-Dev-01/Waffer/issues/147): 68 points, 20 from the check-in and 48 from the order |
| Daily check-in | Passed, 0 to 20 points |
| Play and win | Passed. The 20% voucher is in the wallet |

The launch screen ([#161](https://github.com/H-Dev-01/Waffer/issues/161)) also passed: first launch, Arabic text, dark mode, Reduce Motion and opening from the background. It was not tested on an iPad. In the evening, `main` and all open pull requests were merged again in a local copy. There were no conflicts, and Xcode built the app with no warnings.

**Clean-install run, 31 December**

Ali Khalifa, tester. iPad, iPadOS 27, demo mode, app deleted first. The build was `main` `5890c3a` with [#163](https://github.com/H-Dev-01/Waffer/issues/163), [#167](https://github.com/H-Dev-01/Waffer/issues/167) and [#168](https://github.com/H-Dev-01/Waffer/issues/168), merged in a local copy before they went into `main`, with no errors and no warnings.

| Step | Result |
|---|---|
| First screens in English and Arabic, and the mobile number while typing | Passed |
| Seller edits a rejected offer and sends it, and staff approve it | Passed |
| Customer orders the offer for BD 5.000 | Passed |
| Seller accepts and marks ready. A wrong pickup code is refused and the right one completes the order | Passed, 50 points |
| Daily check-in | Passed, 20 points |
| Play and win, then the voucher used on an order | Passed |
| Log out and sign in with another account | Passed: a clean Home, an empty basket and its own points |
| The first customer signs in again | Passed, the 70 points are still there |
| Dark mode and largest text on Home, Profile and Rewards | Passed |

Hussain Mohammed tested [#168](https://github.com/H-Dev-01/Waffer/issues/168) on an iPhone 11: signing out, the empty basket, the Arabic texts and Order placed passed. The last commit of [#168](https://github.com/H-Dev-01/Waffer/issues/168), for an empty gap at the top on an iPad after signing in, came after the clean-install run. Ali tested it separately on the iPad: 10 of 10 sign-ins had no gap.

**Known issues**

- In demo mode, orders, the wallet and saved offers are shared between accounts on the same phone. The team accepted this as a limit of demo mode ([#138](https://github.com/H-Dev-01/Waffer/issues/138)). If two customers order before the handover, the points go to the one who logged out last ([#147](https://github.com/H-Dev-01/Waffer/issues/147)).
- [#159](https://github.com/H-Dev-01/Waffer/issues/159) hides the reel of a reported offer that staff hide, and of an offer that has not started. Both were checked in the code only, not on a device.
- When a hidden offer is approved again, its reel stays hidden ([#159](https://github.com/H-Dev-01/Waffer/issues/159)).
- A reel can take up to 3 seconds to start. The videos stream from Cloudinary, and the next one is not loaded in advance.
- On some reels, the red artwork shows for a moment before the video starts. On the two landscape reels, it also shows around the video for up to about half a second. On the white karak reel, "For you" and "Following" are partly under the 4.5:1 contrast target ([#160](https://github.com/H-Dev-01/Waffer/issues/160)).
- When the app starts slowly, the splash animation can be cut short ([#161](https://github.com/H-Dev-01/Waffer/issues/161)).
- At the largest text size, a label overlaps the drawing on Add media ([#39](https://github.com/H-Dev-01/Waffer/issues/39)), and some words split on the seller's Orders screen ([#125](https://github.com/H-Dev-01/Waffer/issues/125)).
- After logging out with no connection, offers and reels may not update until the app is opened again ([#139](https://github.com/H-Dev-01/Waffer/issues/139)).
- Three colours are a little under the 4.5:1 contrast target: grey text in light mode (3.9:1), white on red buttons in dark mode (4.1:1) and red text on dark cards (4.3:1). They come from the Figma design, so the team kept them ([#154](https://github.com/H-Dev-01/Waffer/issues/154)).
- [#163](https://github.com/H-Dev-01/Waffer/issues/163) fixed the mobile number field, which stayed empty while typing on an iPad set to Arabic ([#156](https://github.com/H-Dev-01/Waffer/issues/156)). Other number fields, such as the seller's pickup code and prices, may still have that problem.
- On an iPad, a saved reel opened full screen leaves an empty gap at the top after changing tab and coming back, until the next tab change ([#168](https://github.com/H-Dev-01/Waffer/issues/168)).
- On Home, a new offer is listed under the category of its business, not under its own category. The map names one offer for each business ([#53](https://github.com/H-Dev-01/Waffer/issues/53)).
- In the sample data, the date bites box costs BD 2.000 on the menu, but its offer and its reward use BD 3.000 ([#53](https://github.com/H-Dev-01/Waffer/issues/53)). [#169](https://github.com/H-Dev-01/Waffer/issues/169) changes the menu to BD 3.000. The live database keeps the old price until it is changed there too.
- Deleting an account removes the profile, saved offers, vouchers and points history. Some data stays in Firestore: the orders, so sellers can finish them, the lists of liked and saved reels and followed businesses, the reel comments with the author's name, and the daily play counts ([#139](https://github.com/H-Dev-01/Waffer/issues/139)).
- In Arabic, the daily check-in shows 20+ instead of +20 ([#149](https://github.com/H-Dev-01/Waffer/issues/149)).
- The offer page still says "Taking orders" while the seller has paused pickup. The business page does the same late in the evening, when no pickup times are left. The Review order screen does say that no times are available ([#49](https://github.com/H-Dev-01/Waffer/issues/49)).
- There is no push notification when an order is accepted or ready, only the status in the app ([#49](https://github.com/H-Dev-01/Waffer/issues/49)).
- Views, shares and followers are not counted in Firestore.
- The automatic iOS build check on GitHub never ran, because GitHub has no `macos-27` runner. Builds were checked in Xcode and with xtool, and [#169](https://github.com/H-Dev-01/Waffer/issues/169) removes the check.

**Not tested**

- Two customers ordering at the same moment from two devices.
- A real reminder arriving, and an offer ending while Saved offers is open.
- VoiceOver on the basket, checkout and business application screens on a real device, and the swipe check on the seller's order screens (F09).
- A campaign, order or seller journey on two devices at once with the new security rules. This includes the daily play limit of a game on two phones at once ([#106](https://github.com/H-Dev-01/Waffer/issues/106)).

## 7. Future work

1. Send push notifications for order status and offer decisions.
2. Connect real BenefitPay payments, Sign in with Apple and Google Sign-In.
3. Translate the seller and staff screens to Arabic.
4. Add automated tests to the Xcode project, and a GitHub build check on a Mac runner that GitHub offers.
5. Count real views, shares and followers for seller insights.
6. Load the next reel in advance, so it starts at once.
7. Remove or anonymise all of a customer's data when they delete their account.

## 8. Evidence

The full results are on the test cards linked in section 1. More screenshots are in these branches, which hold images only and are not for merging: `qa/evidence-14-dec`, `qa/evidence-15-dec-mohamed`, `qa/evidence-16-dec-husain`, `qa/evidence-24-dec-hasan` and `qa/evidence-30-dec-ali`.
