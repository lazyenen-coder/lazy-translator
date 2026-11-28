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
| Beta 0.3.1 Chinese Vision OCR on device | Passed, user-reported | Actual Douban group/member/user/date/title recognized; some noise remains |
| Prior Phase 3 OCR execution | User-reported attempts=19, changes=14, skipped=0 | Diagnostic showed final text 28 after app switch; completed/failed were not measured separately |
| Prior Phase 3 Chinese recognition | NOT confirmed | Enabled Chinese languages and a numeric result do not prove Chinese OCR |
| Beta 0.3.1 RAM Chinese sample retention | Passed, user-reported | completed=19/19, errors=0, hanFrames=18, qualified=17, kept=2, changes=2, elapsed=20s, maxOCR=1.9s |
| System diagnostic presentation timing | Unresolved on device | Added elapsed/maxOCR/finishRequested and count-only OSLog; see OCR-DIAGNOSTICS-TH.md |
| Ordering/paragraphs, static-frame skipping, resource use | Unverified | Real-device test required |
| Free-account App Group provisioning | Unknown | No group ID supplied |
| Extension-to-host text delivery | Unverified | Requires provisioned optional App Group build |
| OCR text in Beta PiP | Unverified | Synthetic display test is insufficient |
| Top-half capture excludes bottom-half PiP | Unverified | Must maintain prescribed PiP placement |
| Start/Stop and stale-message handling | Unverified | Test system controls and optional mailbox controls |

Instructions and privacy limitations: [Phase 3 Thai guide](PHASE3-TH.md).

## Phase 4 provisioning gate

- Apple web portal: BLOCKED. User screenshot confirms Access Unavailable for Certificates, Identifiers & Profiles with the existing free account.
- Actual App Group ID/profile grants: not available yet. No group was fabricated or registered by this agent.
- Windows Sideloadly v0.72: UI inspected read-only; custom entitlement input exists, but official documentation limits the custom-entitlement feature to Developer Program/Patreon. Preservation/automatic group provisioning with the existing free account remains untested.
- Signed-IPA structural checker: 8 local regression tests passed. This is not Apple CMS/signature trust validation.
- Continuous OCR mailbox branch exists already; runtime IPC/PiP delivery is unverified.
- No new Phase 4 runtime IPA built: waiting for a legitimate provisioning route and actual registered group ID.
- No basic/PiP/standalone runtime source modified during this provisioning preparation.

See [Thai Phase 4 steps and limitations](PHASE4-TH.md).

## AltStore Live provisioning-test preparation

- User verified: AltStore installed on iPhone, My Apps opens, both prior Lazy Translator apps still launch.
- New separate LazyTranslatorLive target requests group registration through the signer's normal provisioning flow. Group registration, host/extension container access and live OCR-to-PiP are still UNVERIFIED.
- CI uses an explicitly labeled ad-hoc entitlement request for Live, with no Apple credentials/certificates. Existing basic and standalone configurations remain unchanged.
- Installation gate: three existing sideloaded apps may fill the free-device limit. No app is deactivated/deleted/replaced automatically; user must choose a test slot or another device first.

## Live text verification and visual prototype

- User verified: Douban scrolling changes PiP text; continuous 60 seconds without OCR DISCONNECTED. Existing free account + AltStore provisioning/text IPC works on this device.
- Live 0.5.0: new image channel, Thai overlays, background translation, orientation/alignment/resource use remain UNVERIFIED on iPhone. See VISUAL-TH.md.
- Historical Unknown/Unverified provisioning entries above are superseded only for this user's tested text build; no universal free-account capability claim.


## Live visual screenshot and lower-screen fix

- User screenshot shows Douban image and Thai overlays inside PiP. This confirms an observed visual result, not continuous visual operation, translation accuracy or resource use.
- User reported bottom comments cannot be scrolled into the top crop. Live 0.5.1 adds session-fixed bottom 48% capture, requiring PiP in the opposite top half. New bottom-region device test pending.

## Live 0.6.0 display changes

- New large Thai subtitle mode, font slider, automatic long-text paging, refreshed Live UI and alternate icons: device verification pending. Original overlay mode and custom region remain available.
- CI subtitle selection tests check current-frame-only translations and reading order; icon check examines compiled Info.plist and Assets.car, not device switching.
