#!/usr/bin/env bash
# build_apk.sh — packs the LÖVE game into a signed, installable Android APK.
# No Android SDK / Gradle needed: we reuse the official LÖVE 11.5 runtime APK,
# replace its payload with our game.love, then zipalign + apksigner.
#
#   ./build_apk.sh            → dist/EchoesOfTheEngine.apk
#   KEYSTORE=my.keystore ./build_apk.sh
set -euo pipefail
cd "$(dirname "$0")"

BT="${BUILD_TOOLS:-/tmp/bt/android-14}"          # aapt2, zipalign, apksigner
APK_BASE="${APK_BASE:-$HOME/.local/games/love-android.apk}"
KEYSTORE="${KEYSTORE:-dist/debug.keystore}"
KS_PASS="${KS_PASS:-android}"
OUT="dist/EchoesOfTheEngine.apk"

if [ ! -x "$BT/apksigner" ]; then
  echo "build-tools not found at $BT — download them first:" >&2
  echo "  curl -LO https://dl.google.com/android/repository/build-tools_r34-linux.zip" >&2
  echo "  unzip build-tools_r34-linux.zip -d /tmp/bt" >&2
  exit 1
fi
if [ ! -f "$APK_BASE" ]; then
  echo "LÖVE runtime APK not found at $APK_BASE" >&2
  echo "  curl -L -o $APK_BASE https://github.com/love2d/love/releases/download/11.5/love-11.5-android.apk" >&2
  exit 1
fi

mkdir -p dist
echo "▸ packing game.love"
rm -f game.love
(cd game && zip -q -X -r ../game.love . -x "save.json" -x "*.DS_Store")

echo "▸ unpacking LÖVE runtime"
rm -rf /tmp/echoes-apk && mkdir -p /tmp/echoes-apk
(cd /tmp/echoes-apk && unzip -q "$APK_BASE" && rm -f META-INF/*.SF META-INF/*.RSA META-INF/*.MF)

echo "▸ injecting payload"
mkdir -p /tmp/echoes-apk/assets
cp game.love /tmp/echoes-apk/assets/game.love
cp game.love /tmp/echoes-apk/game.love

echo "▸ repacking"
rm -f /tmp/echoes-unsigned.apk /tmp/echoes-aligned.apk
(cd /tmp/echoes-apk && zip -q -r -X /tmp/echoes-unsigned.apk .)
"$BT/zipalign" -f -p 4 /tmp/echoes-unsigned.apk /tmp/echoes-aligned.apk

echo "▸ signing"
if [ ! -f "$KEYSTORE" ]; then
  mkdir -p "$(dirname "$KEYSTORE")"
  keytool -genkeypair -keystore "$KEYSTORE" -storepass "$KS_PASS" -keypass "$KS_PASS" \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Echoes Debug,O=EngineRelay,C=IQ"
fi
"$BT/apksigner" sign --ks "$KEYSTORE" --ks-pass "pass:$KS_PASS" --key-pass "pass:$KS_PASS" \
  --ks-key-alias androiddebugkey --out "$OUT" /tmp/echoes-aligned.apk

echo "▸ verifying"
"$BT/apksigner" verify "$OUT" >/dev/null && echo "  signature: valid"
"$BT/aapt2" dump badging "$OUT" | head -2
sha256sum "$OUT"
echo "✅ done → $OUT"
