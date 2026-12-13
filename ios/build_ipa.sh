#!/bin/bash
set -euo pipefail
IOS_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD="$IOS_DIR/build"
LIBS="$BUILD/lib"
APP="$BUILD/Payload/KaMRemake.app"
IPA="$BUILD/KaMRemake-lite.ipa"
IOS_SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
CLANG_IOS="$(xcrun --sdk iphoneos --find clang)"

rm -rf "$BUILD/Payload" "$IPA"
mkdir -p "$APP"

"$CLANG_IOS" -arch arm64 -isysroot "$IOS_SDK" -miphoneos-version-min=14.0 \
  -O2 -fobjc-arc -Wall "$IOS_DIR/app/main.m" -o "$APP/KaMRemake" \
  -Wl,-export_dynamic -Wl,-no_fixup_chains \
  -Wl,-force_load,"$LIBS/libgl4es.a" -Wl,-force_load,"$LIBS/libopenal.a" \
  "$LIBS/libkamcore.a" "$LIBS/libbass_ios.a" "$LIBS/libvorbisfile.a" "$LIBS/libvorbis.a" "$LIBS/libogg.a" \
  -lc++ -liconv -lz \
  -framework UIKit -framework Foundation -framework GLKit -framework OpenGLES \
  -framework QuartzCore -framework CoreGraphics -framework CoreText -framework CoreFoundation \
  -framework AudioToolbox -framework CoreAudio -framework AVFoundation -framework AVKit

cp "$IOS_DIR/app/Info.plist" "$APP/Info.plist"
if [ -f "$IOS_DIR/app/icon.png" ]; then
  cp "$IOS_DIR/app/icon.png" "$APP/icon.png"
  sips -z 120 120 "$IOS_DIR/app/icon.png" --out "$APP/AppIcon60x60@2x.png" >/dev/null
  sips -z 180 180 "$IOS_DIR/app/icon.png" --out "$APP/AppIcon60x60@3x.png" >/dev/null
  sips -z 152 152 "$IOS_DIR/app/icon.png" --out "$APP/AppIcon76x76@2x~ipad.png" >/dev/null
  sips -z 167 167 "$IOS_DIR/app/icon.png" --out "$APP/AppIcon83.5x83.5@2x~ipad.png" >/dev/null
fi
printf "APPL????" > "$APP/PkgInfo"
[ -f "$IOS_DIR/../KaM_Remake.mes" ] && cp "$IOS_DIR/../KaM_Remake.mes" "$APP/KaM_Remake.mes"

if [ "${INCLUDE_DATA:-0}" = "1" ] && [ -d "$IOS_DIR/gamedata/data" ]; then
  cp -R "$IOS_DIR/gamedata" "$APP/gamedata"
fi

(cd "$BUILD" && zip -qr "$IPA" Payload)
ls -lh "$APP/KaMRemake" "$IPA"
