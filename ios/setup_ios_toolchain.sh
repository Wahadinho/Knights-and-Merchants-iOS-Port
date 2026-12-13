#!/bin/bash
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
TC="${KAM_IOS_TOOLCHAIN:-$REPO/toolchain-ios}"
ANDROID_SETUP="$REPO/android/toolchain/setup_toolchain.sh"
PATCHES="$REPO/ios/patches"
JOBS="$(sysctl -n hw.ncpu)"

IOS_SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
IOS_MIN="14.0"
CLANG_IOS="$(xcrun --sdk iphoneos --find clang)"
AR_IOS="$(xcrun --sdk iphoneos --find ar)"
RANLIB_IOS="$(xcrun --sdk iphoneos --find ranlib)"

FPC_TAG=release_3_2_2
LAZARUS_TAG=lazarus_3_0
GL4ES_COMMIT=a025615bc79ac43ec911dced8fe5b8eb45a0b72d
MINIMP3_COMMIT=ea99364f61c14656440e8d77e9c233ccf3124633
OGG_TAG=v1.3.5
VORBIS_TAG=v1.3.7

# Izvlačimo URL-ove iz android/toolchain/setup_toolchain.sh
FPC_URL=$(grep -o 'https://[^"]*\$FPC_TAG[^"]*\.tar\.gz' "$ANDROID_SETUP" | sed "s/\$FPC_TAG/$FPC_TAG/g")
LAZ_URL=$(grep -o 'https://[^"]*lazarus\.git' "$ANDROID_SETUP")
GL4ES_URL=$(grep -o 'https://[^"]*gl4es\.git' "$ANDROID_SETUP")
OGG_URL=$(grep -o 'https://[^"]*ogg\.git' "$ANDROID_SETUP")
VORBIS_URL=$(grep -o 'https://[^"]*vorbis\.git' "$ANDROID_SETUP")
MINIMP3_URL=$(grep -o 'https://[^"]*minimp3\.git' "$ANDROID_SETUP")

mkdir -p "$TC" "$TC/bin" "$TC/ios-libs/lib" "$TC/ios-libs/include"
echo "iOS Toolchain dir: $TC"
echo "iPhoneOS SDK: $IOS_SDK"

# --- Binutils omotači za FPC (aarch64-ios-) ---
cat > "$TC/bin/aarch64-ios-as" << PY
#!/bin/bash
exec "$CLANG_IOS" -arch arm64 -isysroot "$IOS_SDK" -miphoneos-version-min=$IOS_MIN -c -x assembler "\$@"
PY
chmod +x "$TC/bin/aarch64-ios-as"

cat > "$TC/bin/aarch64-ios-ld" << PY
#!/bin/bash
exec "$(xcrun --sdk iphoneos --find ld)" -syslibroot "$IOS_SDK" -iphoneos_version_min $IOS_MIN "\$@"
PY
chmod +x "$TC/bin/aarch64-ios-ld"

ln -sf "$AR_IOS" "$TC/bin/aarch64-ios-ar"
ln -sf "$RANLIB_IOS" "$TC/bin/aarch64-ios-ranlib"

export PATH="$TC/bin:$PATH"
export SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"

# --- 1. Free Pascal 3.2.2 cross-kompajler za aarch64-ios ---
if [ ! -x "$TC/fpc-3.2.2/compiler/ppcrossa64" ] || [ ! -d "$TC/fpc-3.2.2/rtl/units/aarch64-ios" ]; then
  echo "== [1/5] Preuzimam i kompajliram FPC $FPC_TAG za aarch64-ios..."
  rm -rf "$TC/fpc-3.2.2"
  curl -fsSL "$FPC_URL" | tar -xz -C "$TC"
  mv "$TC/source-$FPC_TAG" "$TC/fpc-3.2.2"
  make -C "$TC/fpc-3.2.2" -j"$JOBS" crossall OS_TARGET=ios CPU_TARGET=aarch64 \
    BINUTILSPREFIX=aarch64-ios- \
    CROSSOPT="-XR$IOS_SDK -WP$IOS_MIN" \
    OPT="-Fl$SDKROOT/usr/lib" \
    PP="$(command -v fpc)" > "$TC/fpc-ios-build.log" 2>&1 \
    || { echo "GRESKA pri bildovanju FPC-a! Poslednjih 40 linija:"; tail -40 "$TC/fpc-ios-build.log"; exit 1; }
fi

# --- 2. Lazarus 3.0 (LazUtils) ---
if [ ! -d "$TC/lazarus/components/lazutils" ]; then
  echo "== [2/5] Preuzimam Lazarus $LAZARUS_TAG (LazUtils)..."
  rm -rf "$TC/lazarus"
  git clone -q --depth 1 --branch "$LAZARUS_TAG" "$LAZ_URL" "$TC/lazarus"
fi

# --- 3. PascalScript aarch64 patch ---
PS="$REPO/src/ext/pascalscript_submodule"
[ -f "$PS/Source/uPSRuntime.pas" ] || git -C "$REPO" submodule update --init src/ext/pascalscript_submodule
if [ ! -f "$PS/Source/aarch64methods.inc" ]; then
  echo "== [3/5] Primenjujem PascalScript aarch64 patch..."
  git -C "$PS" apply "$PATCHES/pascalscript-aarch64.patch"
  sed -i '' 's/{$IFDEF ANDROID}/{$IF DEFINED(ANDROID) or DEFINED(IOS)}/' "$PS/Source/PascalScriptFPC.inc"
fi

# --- 4. gl4es (statička biblioteka libgl4es.a za iOS) ---
if [ ! -f "$TC/ios-libs/lib/libgl4es.a" ]; then
  echo "== [4/5] Kompajliram gl4es (statički za iOS)..."
  rm -rf "$TC/gl4es" "$TC/build-gl4es"
  git clone -q "$GL4ES_URL" "$TC/gl4es"
  git -C "$TC/gl4es" checkout -q "$GL4ES_COMMIT"
  git -C "$TC/gl4es" apply --include="src/gl/listdraw.c" "$PATCHES/gl4es-android-host-context.patch"
  sed -i '' 's/#ifdef __GNUC__/#if defined(__GNUC__) \&\& !defined(__APPLE__)/' "$TC/gl4es/src/gl/attributes.h"

  cmake -Wno-dev -S "$TC/gl4es" -B "$TC/build-gl4es" -G Ninja \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_SYSROOT="$IOS_SDK" \
    -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$IOS_MIN" \
    -DSTATICLIB=ON \
    -DNOX11=ON \
    -DNOEGL=ON \
    -DNO_INIT_CONSTRUCTOR=ON \
    -DCMAKE_C_FLAGS="-D__APPLE__ -DIOS" -DCMAKE_C_VISIBILITY_PRESET=default \
    -DCMAKE_BUILD_TYPE=Release > /dev/null
  ninja -C "$TC/build-gl4es" > /dev/null
  cp "$TC/gl4es/lib/libGL.a" "$TC/ios-libs/lib/libgl4es.a"
  cp -r "$TC/gl4es/include/"* "$TC/ios-libs/include/"
fi

# --- 5. Audio biblioteke: libogg, libvorbis, minimp3 (statički za iOS) ---
[ -d "$TC/libogg" ] || git clone -q --depth 1 --branch "$OGG_TAG" "$OGG_URL" "$TC/libogg"
[ -d "$TC/libvorbis" ] || git clone -q --depth 1 --branch "$VORBIS_TAG" "$VORBIS_URL" "$TC/libvorbis"
if [ ! -d "$TC/minimp3" ]; then
  git clone -q "$MINIMP3_URL" "$TC/minimp3"
  git -C "$TC/minimp3" checkout -q "$MINIMP3_COMMIT"
fi

if [ ! -f "$TC/ios-libs/lib/libvorbisfile.a" ]; then
  echo "== [5/5] Kompajliram libogg i libvorbis (statički za iOS)..."
  PREFIX="$TC/ios-libs"
  COMMON=(-Wno-dev -G Ninja
    -DCMAKE_SYSTEM_NAME=iOS
    -DCMAKE_OSX_SYSROOT="$IOS_SDK"
    -DCMAKE_OSX_ARCHITECTURES=arm64
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$IOS_MIN"
    -DCMAKE_BUILD_TYPE=Release
    -DCMAKE_INSTALL_PREFIX="$PREFIX"
    -DCMAKE_FIND_ROOT_PATH="$PREFIX"
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5)

  rm -rf "$TC/build-ogg"
  cmake -S "$TC/libogg" -B "$TC/build-ogg" "${COMMON[@]}" -DBUILD_SHARED_LIBS=OFF -DINSTALL_DOCS=OFF -DBUILD_TESTING=OFF > /dev/null
  ninja -C "$TC/build-ogg" install > /dev/null
  rm -rf "$TC/build-ogg"

  rm -rf "$TC/build-vorbis"
  cmake -S "$TC/libvorbis" -B "$TC/build-vorbis" "${COMMON[@]}" -DBUILD_SHARED_LIBS=OFF -DOGG_INCLUDE_DIR="$PREFIX/include" -DOGG_LIBRARY="$PREFIX/lib/libogg.a" > /dev/null
  ninja -C "$TC/build-vorbis" install > /dev/null
  rm -rf "$TC/build-vorbis"
fi

echo "GOTOVO! iOS toolchain i biblioteke su spremni u: $TC"

# --- 6. OpenAL Soft (statički za iOS sa CoreAudio backend-om) ---
if [ ! -f "$TC/ios-libs/lib/libopenal.a" ]; then
  echo "== [6/6] Kompajliram OpenAL Soft (CoreAudio, statički za iOS)..."
  OPENAL_URL=$(grep -o 'https://[^"]*openal-soft\.git' "$ANDROID_SETUP")
  [ -d "$TC/openal-soft" ] || git clone -q --depth 1 --branch 1.24.3 "$OPENAL_URL" "$TC/openal-soft"
  rm -rf "$TC/build-openal"
  cmake -Wno-dev -S "$TC/openal-soft" -B "$TC/build-openal" -G Ninja \
    -DCMAKE_SYSTEM_NAME=iOS \
    -DCMAKE_OSX_SYSROOT="$IOS_SDK" \
    -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_OSX_DEPLOYMENT_TARGET="$IOS_MIN" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$TC/ios-libs" \
    -DLIBTYPE=STATIC \
    -DALSOFT_UTILS=OFF \
    -DALSOFT_EXAMPLES=OFF \
    -DALSOFT_TESTS=OFF \
    -DALSOFT_INSTALL_CONFIG=OFF \
    -DALSOFT_INSTALL_HRTF_DATA=OFF \
    -DALSOFT_INSTALL_AMBDEC_PRESETS=OFF \
    -DALSOFT_BACKEND_COREAUDIO=ON \
    -DALSOFT_REQUIRE_COREAUDIO=ON \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 > /dev/null
  ninja -C "$TC/build-openal" install > /dev/null
  rm -rf "$TC/build-openal"
fi
echo "OpenAL Soft spreman!"
