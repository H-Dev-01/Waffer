# QA evidence, 18 Dec 2026 (Hasan Abbas)

Images only, not for merging. iPhone 18 Pro simulator, iOS 27.2, Xcode 27.3 on a lab iMac.

| Folder | Build | Run |
|---|---|---|
| `f10/` | PR #60 @ `031ffa5`: QA-F10 retest (card #50) | 09:28–09:40 |
| `f01/` | PR #97 @ `9639cc9`: QA-F01 retest (card #29) | 09:41–09:55 |
| `f07/` | PR #60 @ `031ffa5` + F07 review patch (`f07r-01`–`09`), then + the action-button fix (`f07r-10`–`12`) | 09:57–10:03 |

`f01r-35`–`38` (bug #96) come from a test-only copy of #97 where the Luqaimat Lulu offer ends 150 s after launch (`SampleData.swift` line 95). That change was never committed.
