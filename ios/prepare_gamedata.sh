#!/bin/bash
set -euo pipefail

IOS_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="$IOS_DIR/gamedata"
BUILD_DIR="$IOS_DIR/build"

if [ $# -lt 1 ]; then
  echo "Usage:"
  echo "  $0 <path-to-KaM_Remake_Installer.exe>"
  echo "  $0 <path-to-existing-KaM_Remake-folder>"
  exit 1
fi

SRC="$1"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR" "$BUILD_DIR"

if [ -f "$SRC" ]; then
  command -v innoextract >/dev/null 2>&1 || { echo "Install innoextract first: brew install innoextract"; exit 1; }
  TMP_EXT="$BUILD_DIR/tmp_extract"
  rm -rf "$TMP_EXT"
  mkdir -p "$TMP_EXT"
  echo "== [1/3] Extracting installer with innoextract..."
  innoextract -s -d "$TMP_EXT" "$SRC"
  if [ -d "$TMP_EXT/app" ]; then
    cp -R "$TMP_EXT/app/"* "$OUT_DIR/"
  else
    cp -R "$TMP_EXT/"* "$OUT_DIR/"
  fi
  rm -rf "$TMP_EXT"
elif [ -d "$SRC" ]; then
  echo "== [1/3] Copying game data from directory..."
  cp -R "$SRC/"* "$OUT_DIR/"
else
  echo "Error: '$SRC' not found."
  exit 1
fi

echo "== [2/3] Converting AVI cutscenes to iOS-compatible MP4 (H.264 + AAC)..."
if command -v ffmpeg >/dev/null 2>&1; then
  find "$OUT_DIR" -iname "*.avi" | while read -r avi; do
    mp4="${avi%.*}.mp4"
    echo "   Converting: $(basename "$avi") -> $(basename "$mp4")"
    ffmpeg -nostdin -y -i "$avi" -c:v libx264 -pix_fmt yuv420p -crf 20 -c:a aac -b:a 128k "$mp4" -loglevel error
  done
else
  echo "Warning: ffmpeg not found (brew install ffmpeg). AVI cutscenes will be skipped on iOS."
fi

echo "== [3/3] Packing gamedata.zip for Apple Files / Lite IPA..."
rm -f "$BUILD_DIR/gamedata.zip"
(cd "$IOS_DIR" && zip -qr "$BUILD_DIR/gamedata.zip" gamedata)
ls -lh "$BUILD_DIR/gamedata.zip"
echo "Done! Copy ios/build/gamedata.zip to On My iPad -> KaM Remake or run INCLUDE_DATA=1 ./ios/build_ipa.sh"
