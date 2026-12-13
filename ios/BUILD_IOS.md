# Building Knights and Merchants (KaM Remake) for iOS & iPadOS

This guide covers setting up the cross-compilation toolchain on **macOS**, extracting game assets and converting legacy `.avi` videos to iOS-native `.mp4`, building either a **Lite** or **Standalone Full** `.ipa`, and publishing a clean repository via GitHub CLI (`gh`).

---

## 1. Prerequisites (macOS)

Install Xcode Command Line Tools (or full Xcode with the iPhoneOS SDK) and the required Homebrew packages:

```bash
xcode-select --install
brew install fpc cmake ninja innoextract ffmpeg
```

| Tool | Purpose |
| :--- | :--- |
| `fpc` | Host Free Pascal compiler used to bootstrap the `aarch64-ios` cross-compiler |
| `cmake` & `ninja` | Builds `gl4es`, `libogg`, `libvorbis`, and `OpenAL Soft` static libraries |
| `innoextract` | Unpacks the official *KaM Remake* Windows `.exe` installer |
| `ffmpeg` | Converts legacy DivX/Xvid `.avi` cutscenes into H.264 + AAC `.mp4` for Apple `AVKit` |

---

## 2. Clone Repository & Build the iOS Toolchain

```bash
git clone --recurse-submodules https://github.comWahadinho/Knights-and-Merchants-iOS-Port.git
cd kam-remake-ios
./ios/setup_ios_toolchain.sh
```

What `setup_ios_toolchain.sh` builds inside `toolchain-ios/`:
1. **Free Pascal 3.2.2 (`ppcrossa64`):** Cross-compiler and RTL/FCL units targeting `aarch64-ios` (iOS 14.0+).
2. **Lazarus 3.0 `LazUtils`:** UTF-8, XML, and file utilities compiled for `aarch64-ios`.
3. **`PascalScript` ARM64 Patch:** Applies `pascalscript-aarch64.patch` and enables `PS_KMR_UNICODE_STRING` for iOS.
4. **`gl4es` (`libgl4es.a`):** OpenGL 2.1 -> OpenGL ES 2.0 translation layer built with `-DNOEGL=ON -DNOX11=ON -DSTATICLIB=ON`.
5. **Audio Libraries (`libogg.a`, `libvorbis.a`, `libvorbisfile.a`, `minimp3`, `libopenal.a`):** Static audio stack backed by Apple `CoreAudio`.

---

## 3. Extract Game Data & Convert Cutscene Videos

Run `ios/prepare_gamedata.sh` by passing either the official *KaM Remake* Windows installer (`.exe`) or an existing installed *KaM Remake* directory:

```bash
./ios/prepare_gamedata.sh ~/Downloads/KaM_Remake_Installer.exe
```

What `prepare_gamedata.sh` performs automatically:
1. Extracts `data/`, `Campaigns/`, `Maps/`, `MapsMP/`, `Tutorials/`, and `Music/` into `ios/gamedata/`.
2. Finds every `.avi` video file across `data/gfx/video/` and `Campaigns/` and transcodes it with `ffmpeg` (`libx264`, `yuv420p`, `aac`) into an `.mp4` sibling file so `AVPlayerViewController` can play it natively on iOS.
3. Archives the entire prepared folder into `ios/build/gamedata.zip`.

> **Tip:** To enable cutscene playback in-game, open **Options**, check **Videos**, and tap **Test Video**.

## 4. Compile the Engine & Build the `.ipa`

### Option A: Lite `.ipa` + External `gamedata.zip` (Recommended for Sideloading)

Builds a lightweight (~15 MB) `.ipa` that signs and installs quickly via SideStore, AltStore, or Sideloadly:

```bash
./ios/build_ios_core.sh
./ios/build_ipa.sh
```

**Artifacts produced:**
- `ios/build/KaMRemake-lite.ipa`
- `ios/build/gamedata.zip`

**How to install on iPad / iPhone:**
1. Sideload `ios/build/KaMRemake-lite.ipa` onto your device.
2. Launch **Knights and Merchants** once so iOS initializes the app container (`On My iPad -> KaM Remake`).
3. Open the Apple **Files** app, copy `ios/build/gamedata.zip` into **On My iPad -> KaM Remake**, and tap `gamedata.zip` to extract it (verify the path is `KaM Remake/gamedata/data/...`, not nested `gamedata/gamedata/`).
4. Re-launch **Knights and Merchants** and play.

### Option B: Standalone Full `.ipa` (All Assets Bundled)

Embeds `ios/gamedata/` directly inside `KaMRemake.app/gamedata` (copied automatically to `Documents/gamedata` on first boot):

```bash
./ios/build_ios_core.sh
INCLUDE_DATA=1 ./ios/build_ipa.sh
```

