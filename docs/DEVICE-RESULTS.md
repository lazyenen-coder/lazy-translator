# Verification record

Do not mark a stage passed based on an earlier stage. Never attach screen images.

| Stage | Status | Evidence |
| --- | --- | --- |
| Static source/config review | Completed on Windows | See README; not a compiler check |
| Phase 1 basic macOS device build + IPA | Passed | Actions run 46152326784, commit 0c7b456 |
| Phase 1 experimental macOS device build + IPA | Passed | Actions run 46152326784, commit 0c7b456 |
| Basic free-account signing/install | Passed, user-reported | Free Apple Account via Sideloadly |
| Inline sample video and glyphs | Not tested | Record device and iOS version |
| PiP above Douban, resize/reposition, background counter | Passed, user-reported | Real iPhone; pause/resume not explicitly confirmed |
| Phase 1 extension signing/install | Passed, user-reported | Free Apple Account; Sideloadly v0.72 |
| Phase 1 ReplayKit picker/launch | Passed, user-reported | Real iPhone |
| Phase 1 valid screen buffers | Passed, user-reported | Exact FRAME_PROBE_PASS: received 30 valid screen video frames |

For every device attempt record date, Git commit, scheme, device model, iOS version, Sideloadly version, Apple account tier (no Apple ID), result and exact non-sensitive error text. A generic broadcast stop is inconclusive. No captured image data belongs in this repository or CI artifacts.

## Phase 3 (new implementation)

| Stage | Status | Evidence |
| --- | --- | --- |
| macOS OCR layout unit tests | Pending CI | See current Actions run |
| Phase 3 Beta build/package | Pending CI | See current Actions run |
| Chinese Vision OCR on device | Unverified | Must test zh-Hans and zh-Hant |
| Ordering/paragraphs, static-frame skipping, resource use | Unverified | Real-device test required |
| Free-account App Group provisioning | Unknown | No group ID supplied |
| Extension-to-host text delivery | Unverified | Requires provisioned optional App Group build |
| OCR text in Beta PiP | Unverified | Synthetic display test is insufficient |
| Top-half capture excludes bottom-half PiP | Unverified | Must maintain prescribed PiP placement |
| Start/Stop and stale-message handling | Unverified | Test system controls and optional mailbox controls |

Instructions and privacy limitations: [Phase 3 Thai guide](PHASE3-TH.md).
