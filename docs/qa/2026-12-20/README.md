# QA evidence, 20 Dec 2026 (Hasan Abbas)

Images only, not for merging. iPhone 18 Pro simulator, iOS 27.2, Xcode 27.3 on a lab iMac.

| Folder | Build | Run |
|---|---|---|
| `f10/` | PR #60 @ `e9b59e9` + my F07 fix `97afd62`: QA-F10 retest of steps 15 and 17 (bugs #109, #110) | 13:13–13:24 |
| `f07/` | Same build: Mohamed's two points from his 20 Dec #59 review | 13:11–13:12 |
| `f01/` | PR #97 @ `d463cab`: retest of bug #111 (card #29) | 13:28–13:29 |

Both builds: 0 errors, 0 warnings.

The strips in this folder (`f10-109-*.jpg`, `f10-110-*.jpg`, `f10-normal.jpg`, `f07-20dec.jpg`, `f01-111.jpg`) are the images used in the GitHub comments.

VoiceOver was checked with its Caption Panel, which shows on screen what VoiceOver reads. `f10-10`–`12` are at the largest text size, where the caption is cut off. `f10-16`–`19` repeat the check at the normal size. The Linked offer caption had scrolled to its end when `f10-19` was saved, so the "start" row in `f10-110-captions.jpg` is cropped from the live screen at the same moment.
