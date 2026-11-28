#!/bin/bash
set -euo pipefail
# Only this app's empty UI: no ReplayKit capture, user content, accounts or screenshots.
SIM_ID=$(xcrun simctl list devices available -j | python3 -c 'import json,sys; d=json.load(sys.stdin); print(next(x["udid"] for runtime,items in d["devices"].items() if "iOS" in runtime for x in items if x.get("isAvailable") and "iPhone" in x["name"]))')
xcrun simctl boot "$SIM_ID"
xcrun simctl bootstatus "$SIM_ID" -b
xcodebuild -project LazyTranslator.xcodeproj -scheme LazyTranslatorLive -configuration Release -sdk iphonesimulator -destination "id=$SIM_ID" -derivedDataPath build-ui CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY='' build
xcrun simctl install "$SIM_ID" build-ui/Build/Products/Release-iphonesimulator/LazyTranslatorLive.app
xcrun simctl status_bar "$SIM_ID" override --time '9:41' --batteryState charged --batteryLevel 100
xcrun simctl launch "$SIM_ID" org.lazyenen.lazytranslator.live
sleep 3
xcrun simctl io "$SIM_ID" screenshot build-ui/live-home.png

xcrun simctl terminate "$SIM_ID" org.lazyenen.lazytranslator.live
# UserDefaults launch arguments are ephemeral and simulator-only. No translated capture is fabricated.
xcrun simctl launch "$SIM_ID" org.lazyenen.lazytranslator.live -pipDisplayMode subtitles -subtitleFontSize 90
sleep 3
xcrun simctl io "$SIM_ID" screenshot build-ui/live-subtitles.png

xcrun simctl terminate "$SIM_ID" org.lazyenen.lazytranslator.live
xcrun simctl launch "$SIM_ID" org.lazyenen.lazytranslator.live -pipDisplayMode overlay -overlayTextScale 3 -overlayBold YES -overlayOpacity 0.85
sleep 3
xcrun simctl io "$SIM_ID" screenshot build-ui/live-overlay-style.png
