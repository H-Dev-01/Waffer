# Waffer

Waffer is an iOS app (SwiftUI) for finding local deals, watching deal reels, ordering for pickup and earning rewards. Customers, merchants and administrators each have their own part of the app.

IT8108 Mobile Programming group project.

## Team

| Member | GitHub | Develops | Tests |
|---|---|---|---|
| Husain Jaafar (lead) | @H-Dev-01 | F03, F08 | F02, AUTH |
| Ali Khalifa | @AliKhalifa05 | F01, F06 | F05, F09, F13 |
| Hasan Abbas | @HassanAbbas5766 | F02, F07 | F01, F10, F12 |
| Abbas Naser | @Abbas-prog-dev | F04, F09, RTL Arabic | F03, F07 |
| Mohamed Aswad | @MohdAswad | F05, F10, F13 posts | F04, F08, F11 |
| Hussain Mohammed | @hussainmrq | AUTH, F11 basket, F12 business account, REL-2 | F06, RTL |

Reviewers, sizes, sprints and dependencies for every card are in [docs/sprint-plan.md](docs/sprint-plan.md).

## Planning

- **Board:** [Waffer project](https://github.com/users/H-Dev-01/projects/11) (private to the team). Columns: Todo → In Progress → In Review → Testing → Done.
- **Sprints:** five one-week milestones, 21 Nov – 25 Dec 2026.
- **Cards:** every task is an issue with its requirements, acceptance criteria, test guide and *Blocked by* links. Start a card only when the cards blocking it are done.

## How to work on a card

1. Move the card to **In Progress** and pull the latest `main`.
2. Create a branch from `main`:
   `feature/<your-name>-<card>`, for example `feature/ali-F01-1`.
3. Put your code in `Waffer/Features/<Fxx Feature Name>/`. Change shared files (`Waffer/Shared/`, `ContentView.swift`, `WafferApp.swift`) only when needed, and say why in the PR.
4. Commit in small steps with clear messages, then push the branch.
5. Open a pull request into `main`. The template asks for the card number (`Closes #12`), screenshots, a test guide and the checklist.
6. The reviewer on the card reviews and approves; the card moves to **Testing**.
7. The tester follows the test guide and records results on the feature's test card.
8. The PR is merged and the card moves to **Done**.

Never push directly to `main`.

## Before you run it

- Xcode 27, with an iPhone or iPad simulator on iOS 27 or later. The first build downloads Firebase, so it needs the internet.
- **Real data:** the app uses our Firebase project and Cloudinary. Create an account on the welcome page to use it.
- **Demo mode (no internet or account needed):** in Xcode choose **Product > Scheme > Edit Scheme > Run > Arguments** and add `-waffer.backend.demoMode YES`. The app then uses only the sample data, and the demo sign-ins are shown on the sign-in screens.
- **Arabic:** Profile > Language. Names, offers and descriptions that businesses write stay in the language they were written in.

## Running the app

Open `Waffer.xcodeproj` in Xcode, choose an iPhone simulator and press **Run** (⌘R).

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
