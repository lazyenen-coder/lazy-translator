#!/bin/bash
set -euo pipefail
app="build/Build/Products/Release-iphoneos/LazyTranslatorLive.app"
extension="$app/PlugIns/LiveBroadcast.appex"
test -d "$extension"
# Ad-hoc seals are only an entitlement REQUEST for AltStore to discover.
# They contain no Apple certificate/profile and do not authorize installation.
codesign --force --sign - --entitlements Config/LiveBroadcast-Entitlements.plist --generate-entitlement-der "$extension"
codesign --force --sign - --entitlements Config/Live-Entitlements.plist --generate-entitlement-der "$app"
codesign --verify --deep --strict "$app"
for bundle in "$app" "$extension"; do
  codesign -d --entitlements :- "$bundle" > /tmp/lazy-live-entitlements.plist
  /usr/libexec/PlistBuddy -c 'Print :com.apple.security.application-groups:0' /tmp/lazy-live-entitlements.plist |
    grep -qx 'group.org.lazyenen.lazytranslator.live'
done
echo 'Ad-hoc request prepared. Registration, Apple provisioning and live IPC NOT verified.'
