#!/bin/bash
set -euo pipefail

IOS_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$IOS_DIR/.." && pwd)"
TC="${KAM_IOS_TOOLCHAIN:-$REPO/toolchain-ios}"
FPC_SRC="$TC/fpc-3.2.2"
LAZ="$TC/lazarus/components/lazutils"
LIBS="$TC/ios-libs"
BUILD="$IOS_DIR/build"
UNITS="$BUILD/units_main"
LAZ_OUT="$BUILD/lazutils"

IOS_SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
IOS_MIN="14.0"
CLANG_IOS="$(xcrun --sdk iphoneos --find clang)"
AR_IOS="$(xcrun --sdk iphoneos --find ar)"
RANLIB_IOS="$(xcrun --sdk iphoneos --find ranlib)"

export PATH="$TC/bin:$PATH"
export SDKROOT="$IOS_SDK"
rm -rf "$UNITS" "$LAZ_OUT"
mkdir -p "$UNITS" "$LAZ_OUT" "$BUILD/lib"

echo "== [1/3] Kompajliram libbass_ios.a..."
"$CLANG_IOS" -arch arm64 -isysroot "$IOS_SDK" -miphoneos-version-min="$IOS_MIN" \
  -O2 -Wall -Wno-unused-function -fvisibility=default \
  -I"$TC/minimp3" -I"$LIBS/include" \
  -c "$IOS_DIR/native/bass_ios.c" -o "$BUILD/bass_ios.o"
"$AR_IOS" rcs "$BUILD/lib/libbass_ios.a" "$BUILD/bass_ios.o"
"$RANLIB_IOS" "$BUILD/lib/libbass_ios.a"

echo "== [2/3] Kompajliram LazUtils za aarch64-ios..."
FU_LAZ=()
for p in univint rtl-objpas rtl-generics fcl-base fcl-process rtl-unicode fcl-xml fcl-json fcl-registry; do
  FU_LAZ+=(-Fu"$FPC_SRC/packages/$p/units/aarch64-ios")
done
cat << 'PAS' > "$LAZ_OUT/lazutils_all.pas"
unit lazutils_all;
interface
uses LazUTF8, LConvEncoding, LazFileUtils, FileUtil, Laz2_DOM, Laz2_XMLRead, Laz2_XMLWrite, UTF8Process;
implementation
end.
PAS
"$FPC_SRC/compiler/ppcrossa64" -Tios -Paarch64 -CX -MObjFPC -Scghi -O2 -g \
  -XR"$IOS_SDK" -WP"$IOS_MIN" \
  -Fu"$FPC_SRC/rtl/units/aarch64-ios" "${FU_LAZ[@]}" -Fu"$LAZ" -Fi"$LAZ" -FU"$LAZ_OUT" "$LAZ_OUT/lazutils_all.pas"

echo "== [3/3] Kompajliram KaM Remake endzin u libkamcore.a..."
FU=()
FU+=(-Fu"$IOS_DIR/pascal/shims" -Fi"$IOS_DIR/pascal/shims")
for d in $(cd "$REPO/src" && find . -type d \
    -not -path './forms*' -not -path './ext/Virtual-TreeView*' -not -path './ext/BGRABitmap*' \
    -not -path './ext/Overbyte*' -not -path './ext/LazarusOpenGL*' -not -path './ext/pascalscript_submodule*' \
    -not -path './unused*' | sort); do
  FU+=(-Fu"$REPO/src/$d" -Fi"$REPO/src/$d")
done
FU+=(-Fu"$REPO/src/ext/pascalscript_submodule/Source" -Fi"$REPO/src/ext/pascalscript_submodule/Source")
FU+=(-Fu"$LAZ_OUT")
for p in univint rtl-objpas rtl-generics rtl-extra fcl-image fcl-base fcl-json fcl-xml fcl-process paszlib hash regexpr fcl-net rtl-unicode pthreads fcl-registry; do
  FU+=(-Fu"$FPC_SRC/packages/$p/units/aarch64-ios")
done

"$FPC_SRC/compiler/ppcrossa64" -Tios -Paarch64 -Cn -MDelphi -Sh -Sa \
  -dIOS -dANDROID_PORT -dNO_ASYNC_LOAD -dNO_ASYNC_LOAD -dDBG_SKIP_SECURE_AUTH -dNO_MULTIPLAYER_UI \
  -XR"$IOS_SDK" -WP"$IOS_MIN" \
  -XPaarch64-ios- \
  -Fu"$FPC_SRC/rtl/units/aarch64-ios" \
  -Fi"$REPO" "${FU[@]}" \
  -FU"$UNITS" -FE"$BUILD" \
  -O2 -g -vewn -vm5023,5024,5025,5026,5027,5028,5057,5058,5059,5060,5089,5090,5091,5092,5093,6058,3123,3124,4055,4056,4079,4080,4081,4082,5036,5037,4035,4105,4104 \
  "$REPO/ios/pascal/kamcore.lpr"

echo "== Pakujem sve Pascal RTL/Packages/Engine .o fajlove u libkamcore.a..."
rm -f "$BUILD/lib/libkamcore.a"
find "$UNITS" "$LAZ_OUT" "$FPC_SRC/rtl/units/aarch64-ios" "$FPC_SRC/packages" -name "*.o" \
  ! -name "prt0.o" ! -name "dllprt0.o" > "$BUILD/objs.list"
"$AR_IOS" rcs "$BUILD/lib/libkamcore.a" $(cat "$BUILD/objs.list")
"$AR_IOS" d "$BUILD/lib/libkamcore.a" lazutils_all.o
"$RANLIB_IOS" "$BUILD/lib/libkamcore.a"

cp "$LIBS/lib/"*.a "$BUILD/lib/"
ls -lh "$BUILD/lib/"
echo "USPEH! Sve staticke biblioteke su spremne u $BUILD/lib/"
