#!/bin/bash
set -euo pipefail
scheme="${1:?Pass LazyTranslator or LazyTranslatorExperimental}"
case "$scheme" in
  LazyTranslator|LazyTranslatorExperimental|LazyTranslatorLive) ;;
  *) echo 'Unknown scheme' >&2; exit 1 ;;
esac
app="build/Build/Products/Release-iphoneos/$scheme.app"
test -d "$app"
mkdir -p dist
package_dir="$(mktemp -d "${TMPDIR:-/tmp}/lazytranslator-package.XXXXXX")"
trap 'rm -rf "$package_dir"' EXIT
mkdir -p "$package_dir/Payload"
ditto "$app" "$package_dir/Payload/$scheme.app"
if [[ "$scheme" == LazyTranslator ]]; then
  test ! -d "$app/PlugIns"
elif [[ "$scheme" == LazyTranslatorLive ]]; then
  test -d "$app/PlugIns/LiveBroadcast.appex"
else
  test -d "$app/PlugIns/BroadcastUpload.appex"
  /usr/libexec/PlistBuddy -c 'Print :NSExtension:NSExtensionPointIdentifier' \
    "$app/PlugIns/BroadcastUpload.appex/Info.plist" | grep -qx 'com.apple.broadcast-services-upload'
fi
output="$PWD/dist/$scheme-unsigned.ipa"
(cd "$package_dir" && /usr/bin/zip -qr "$package_dir/$scheme-unsigned.ipa" Payload)
cp "$package_dir/$scheme-unsigned.ipa" "$output"
unzip -t "$output"
echo 'Unsigned build/package only. Installation, provisioning, PiP and ReplayKit are NOT device-verified.'
