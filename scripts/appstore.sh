#!/bin/bash
# Signs the iPhone app that GitHub built (artifact "ios-store" of the ios workflow) and makes the .ipa to upload:
#   scripts/appstore.sh <Cove-unsigned.zip> [out folder]
# The certificate never leaves this Mac. It doesn't upload or submit.
set -euo pipefail
KEYS=${KEYS:-$HOME/.appstoreconnect}; ZIP=$1; OUT=$(mkdir -p "${2:-build}" && cd "${2:-build}" && pwd)
PROFILE=$KEYS/cove/IOS.mobileprovision
WORK=$(mktemp -d); KC="$WORK/sign.keychain-db"; KP=$(uuidgen)
BEFORE=$(security list-keychains -d user | tr -d '" ')
cleanup() { security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true; rm -rf "${WORK:?}"; }
trap cleanup EXIT

mkdir "$WORK/Payload"; ditto -x -k "$ZIP" "$WORK/Payload"; APP="$WORK/Payload/Cove.app"
[ "$(defaults read "$APP/Info.plist" CFBundleIdentifier)" = com.heyitsmejosh.cove ] || { echo "not Cove"; exit 1; }
# On macOS 13 a new keychain sometimes can't find Apple's chain, so each one is tried on a small file first
keys() {
  security list-keychains -d user -s $BEFORE; security delete-keychain "$KC" 2>/dev/null || true
  KC="$WORK/sign$(uuidgen).keychain-db"
  security create-keychain -p "$KP" "$KC"; security unlock-keychain -p "$KP" "$KC"; security set-keychain-settings "$KC"
  security import "$KEYS/ios/dist.p12" -k "$KC" -P "$(cat "$KEYS/ios/dist.p12.pass")" -T /usr/bin/codesign > /dev/null
  security import "$KEYS/wwdr-g3.cer" -k "$KC" > /dev/null
  security set-key-partition-list -S apple-tool:,apple: -s -k "$KP" "$KC" > /dev/null
  security list-keychains -d user -s "$KC" $BEFORE
  WHO=$(security find-identity -v -p codesigning "$KC" | awk '/Apple Distribution/ {print $2; exit}')
  [ -n "$WHO" ] || { echo "a signing certificate is missing"; exit 1; }
  cp /bin/ls "$WORK/try"; codesign --force -s "$WHO" "$WORK/try" 2> /dev/null
}
for n in 1 2 3 4 5 6 7 8 9 10; do keys && break; [ $n = 10 ] && { echo "codesign can't use the certificate"; exit 1; }; sleep 15; done
cp "$PROFILE" "$APP/embedded.mobileprovision"; xattr -cr "$APP"; chmod -R a+rX "$APP"
security cms -D -i "$PROFILE" > "$WORK/p.plist"; plutil -extract Entitlements xml1 -o "$WORK/e.plist" "$WORK/p.plist"
codesign --force --timestamp --entitlements "$WORK/e.plist" -s "$WHO" "$APP"
codesign --verify --strict "$APP"
(cd "$WORK" && rm -f "$OUT/Cove.ipa" && zip -qry "$OUT/Cove.ipa" Payload)
echo "ready: $OUT/Cove.ipa"
