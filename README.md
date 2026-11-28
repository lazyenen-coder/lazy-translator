#
Current: user verified live text changes for 60 seconds with no disconnect. Live 0.5.0 adds RAM-only cropped images and Apple Translation Thai overlays (iOS 18+); new image/translation behavior needs device testing. See [Thai visual test steps](docs/VISUAL-TH.md). Historical provisioning notes below describe earlier gates.
 Lazy Translator

Phase 4 now has a separate AltStore Live provisioning-test build; see [AltStore Live Thai steps](docs/ALTSTORE-LIVE-TH.md). It is an ad-hoc entitlement request, NOT a provisioned IPA. Installing AltStore and keeping both previous apps working is user-verified. Live group provisioning/IPC still requires device verification. Phase 4 is gated on real App Group provisioning. See [Thai provisioning findings and next steps](docs/PHASE4-TH.md). No live IPC IPA is claimed ready; basic PiP and standalone OCR remain unchanged.

**Beta 0.3.1 diagnostics:** [Thai test guide](docs/OCR-DIAGNOSTICS-TH.md). Retains up to six distinct Chinese samples in RAM, reports Vision execution separately from Han recognition evidence, and does not replace valid Chinese with a final numeric-only frame. System error-dialog timing is not controlled by this app. The previous iPhone result (`attempts=19`, final `28`) did not establish successful Chinese recognition.

Independent native Swift/SwiftUI iOS 16+ project developed from Windows. The basic Phase 1 PiP app remains unchanged. The experimental target is now **Lazy Translator Beta**, with Chinese Vision OCR inside the Broadcast Extension. Basic and standalone Beta do not translate. Live 0.5.0 adds an experimental on-device image/Thai overlay path; no image storage, image upload or backend.

**Read [Phase 3 Thai testing instructions](docs/PHASE3-TH.md) first.** Default Beta is a 20-second standalone OCR diagnostic and cannot deliver live text to PiP without a provisioned App Group. Optional App Groups are an explicit manual workflow input, never assumed available with free signing.

User-reported device verification: basic PiP passed above Douban including resizing/repositioning and background frame updates; the previous ReplayKit probe passed with 30 valid screen frames using free Apple Account signing and Sideloadly v0.72. New Phase 3 OCR/IPC/Beta PiP behavior remains unverified on hardware. The earlier Phase 1 build and IPA packaging passed GitHub Actions; consult each new Actions run for current compilation results.

## Build variants

| Scheme | Purpose | Embedded extension | App Groups |
| --- | --- | --- | --- |
| `LazyTranslator` | Initial free-account sideload and synthetic PiP test | None | None |
| `LazyTranslatorExperimental` | Beta Chinese OCR + PiP test UI | `BroadcastUpload` | Off by default; explicit opt-in overlay |

`project.yml` is the source of truth. XcodeGen generates `LazyTranslator.xcodeproj` and Info.plists. The app display name is **Lazy Translator**. Both apps use the background audio mode needed for PiP and a playback audio session; they do not capture microphone/camera or play a silent audio track. PiP uses `AVSampleBufferDisplayLayer`, a host-clock timebase, Core Video buffers and `AVPictureInPictureSampleBufferPlaybackDelegate`. Fixed Chinese/Thai text plus a changing frame counter are rendered at 5 fps. Background continuation and PiP eligibility require real-device testing.

The experimental app has a different bundle ID so both variants can be installed separately. The extension ID must always start with its host ID plus a dot. Before distributing or signing, replace the `org.example` IDs in `project.yml` with your own unique IDs, keeping that relationship. The picker derives the extension ID from the installed host's bundle ID; verify that the signer preserves the `.broadcast` suffix.

## Windows → GitHub Actions → iPhone

1. Install Git for Windows. Work **inside this directory**. This is its own Git repository; never run initialization or source edits in the parent project.
2. Create an empty GitHub repository and push only this folder. For example, in PowerShell:

   ```powershell
   Set-Location E:\Projects\ChinesePractice\LazyTranslator
   git add .
   git commit -m "Create minimal native iOS PiP experiment"
   git remote add origin https://github.com/YOUR-NAME/LazyTranslator.git
   git push -u origin main
   ```

3. Open **Actions → Build unsigned iOS IPA**. Pushes to `main`, pull requests, and manual runs build both schemes on the standard `macos-15` GitHub-hosted runner. XcodeGen is installed using Homebrew. `xcodebuild` targets a generic physical iOS device with signing disabled. The packaging script checks extension presence/absence and ZIP integrity before uploading artifacts. No certificate or Apple ID is needed for CI.
4. Download `LazyTranslator-unsigned` first and extract the artifact ZIP to get its `.ipa`. An unsigned IPA cannot install directly. Do not rename the artifact ZIP to `.ipa`.
5. Install the Windows version of [Sideloadly from its official site](https://sideloadly.io/). Follow its current Windows prerequisites; its site currently asks for the web versions of iTunes and iCloud. Use the download links on that site. Choose local anisette if offered; this project does not require a third-party signing/anisette server.
6. Connect an iPhone/iPad by USB, unlock it and Trust the PC. Open Sideloadly, choose the device, load the basic IPA, enter your Apple ID locally and click Start. Complete Apple's authentication prompts. Never put credentials in this repository or Actions secrets. Do not enable any option that silently strips required entitlements.
7. Trust the developer profile under **Settings → General → VPN & Device Management**, if requested. On iOS 16+, enable **Settings → Privacy & Security → Developer Mode** when required, restart and confirm. Labels may vary by iOS version.
8. Open the app and complete the device checklist below. Free-account signatures generally expire after **7 days**; re-sign/reinstall or configure Sideloadly refresh. Keep the same bundle IDs when refreshing.

Xcode/XcodeGen cannot build an iOS app natively on Windows. No Mac is needed locally for this workflow, but Apple SDK compilation happens on GitHub's macOS runner. Use a public repository with eligible free standard-runner usage, or stay within your account's included private-repository allowance. Check your GitHub Actions billing settings; this project requires no paid runner, subscription or service. Phase 1 CI has passed; Phase 3 status is recorded per Actions run.

## Free Apple account and entitlements

Build success does not prove that a Personal Team can provision, Sideloadly can sign, or iOS can run an extension. Free provisioning has expiration and app/App-ID limits; multiple variants and an extension consume additional identifiers. App Store/TestFlight distribution is outside free Personal Team use.

App Groups are **optional and unused in the default build**. The Phase 3 optional overlay is described in docs/PHASE3-TH.md; the following paragraph describes the original Phase 1 probe. The frame probe runs entirely inside the extension and has no host communication. There are no group entitlements to remove and no shared container to configure. Do not assume a free account/signer supports every capability: consult Apple's current [capability matrix](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) and the actual provisioning result. In particular, Xcode Personal Team support and a third-party signer's support can differ. This phase does not claim App Groups are universally unavailable to free accounts.

For the explicit Phase 3 App Groups variant (see the Thai guide), explicitly add `com.apple.security.application-groups` to entitlement files for **both** host and extension, use the same provisioned group identifier, and reference both files using `CODE_SIGN_ENTITLEMENTS`. Verify the final signed app and extension entitlements/profiles. If provisioning rejects the capability, report the error and leave that feature unverified. Do not strip entitlements to make a feature appear to work. Selecting this phase's basic variant is an explicit build choice, not an entitlement workaround.

## Real-device checks and ReplayKit diagnosis

Historical Phase 1 procedure below. Basic PiP and the former frame probe are now user-verified on iPhone. For the new Beta use docs/PHASE3-TH.md; Phase 3 live OCR and IPC remain device-unverified. A green CI run proves compilation/packaging only.

1. Install the basic IPA. Confirm dark UI and readable `你好`, `nǐ hǎo`, `สวัสดี` in the inline video with a changing counter.
2. Wait for `Ready for PiP`, tap Start PiP, then go Home and open another app. Verify the floating video, Thai/Chinese glyphs and changing counter for at least 30 seconds. Test PiP pause/resume, close, return-to-app and repeated starts. Check portrait/landscape and interruptions. Record iOS/device and exact failures. If eligibility never becomes ready, check device PiP support and **Settings → General → Picture in Picture**, relaunch, and record the result. Synthetic sample-buffer PiP must be treated as experimental until observed on hardware.
3. Only then sideload the experimental IPA. Ensure Sideloadly signs **both host and extension**, keeps the extension embedded, and preserves the bundle-ID relationship. If signing fails, retain the error; this is not evidence about ReplayKit callbacks.
4. Tap the visible system broadcast picker. Select **Lazy Translator Frame Probe**, then Start Broadcast. No private programmatic button tapping is used. After the countdown, view ordinary non-protected app content. Microphone capture is disabled in the picker; audio callbacks are ignored.
5. The extension checks for valid video buffers and stops intentionally at 30 frames using `finishBroadcastWithError`. A system message containing **`FRAME_PROBE_PASS: received 30 valid screen video frames`** is positive callback evidence. The error-style stop is intentional diagnostics, not a crash. It proves callback delivery, not OCR, cross-process transport or PiP integration. iOS may present a generic stop message; a generic message alone is **inconclusive**.
6. If the picker omits the extension, inspect the experimental IPA for `Payload/LazyTranslatorExperimental.app/PlugIns/BroadcastUpload.appex`, its `NSExtension` plist, signatures and profiles. If the picker launches but no pass marker appears, stop using the system recording indicator/Control Center; do not leave it running. Record whether the countdown appeared and any exact signing/system errors. Protected content may be blank.
7. For deeper diagnosis, the extension logs only lifecycle and counts using OSLog, including `FRAME_PROBE_PASS`. Collect device console logs if a suitable tool is available; Xcode/Console on a borrowed Mac is an optional diagnostic route, not a prerequisite for building. Without the exact message or logs, mark callback receipt **unverified**. There is no shared-file fallback, local HTTP server or notification IPC.

Captured sample buffers are inspected for validity and discarded without reading pixel bytes, retaining them, writing images, or sending data. Only fixed synthetic frames enter PiP. Do not enable screen recording/logging tools that save captured images as part of this probe. Stopping a broadcast before the threshold is not a callback failure by itself.

## Optional macOS commands / CI equivalent

```bash
brew install xcodegen
xcodegen generate --spec project.yml
xcodebuild -project LazyTranslator.xcodeproj -scheme LazyTranslator \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY='' build
bash scripts/package-ipa.sh LazyTranslator
```

For the extension build replace the scheme and script argument with `LazyTranslatorExperimental`. Generated files/build artifacts are ignored. No signing identity, team ID, remote URL or credentials are hardcoded.

## Read-only reuse review

Inspected the parent `README.md`, `package.json`, `src/App.jsx`, `src/tts.js` and `electron/main.js` without modifying them. The parent is an Electron/React vocabulary practice app, with browser `localStorage`, spreadsheet import, Web Speech and Windows speech fallback. No reusable native translation engine or standalone dictionary was found in those sources. User vocabulary held in browser storage was not accessed.

Only the compatible seed text `你好` / `nǐ hǎo` / `สวัสดี` was reused in `DemoText.swift`. No React, Electron, spreadsheet importer, TTS or translation logic was copied. At inspection the parent was not a Git repository (`git rev-parse --show-toplevel` reported that neither it nor its ancestors was a repository); the child is initialized independently. No parent files were changed.

References: [Apple sample-buffer PiP content source](https://developer.apple.com/documentation/avkit/avpictureinpicturecontroller/contentsource-swift.class/init(samplebufferdisplaylayer:playbackdelegate:)), [ReplayKit sample handler](https://developer.apple.com/documentation/replaykit/rpbroadcastsamplehandler), [XcodeGen specification](https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md), [Sideloadly FAQ](https://sideloadly.io/faq).

