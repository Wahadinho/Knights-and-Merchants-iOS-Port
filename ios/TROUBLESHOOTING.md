# iOS / iPadOS Troubleshooting Guide

## Built-in On-Device Diagnostic Log Viewer
Anywhere inside the app (even on a black screen or frozen menu), tap the screen with **three fingers three times (`3 fingers x 3 taps`)** to open the iOS **Share Sheet** with `Documents/gamedata/Logs/latest.log`.

If the engine ever catches a fatal signal (`SIGSEGV`, `SIGABRT`, `SIGBUS`), it writes a full backtrace to `Documents/gamedata/Logs/last_crash.log` and prompts you to share it on the next launch.

---

## Common Issues & Solutions

### 1. "Game data missing" Screen on Launch
- **Cause:** The `gamedata` folder is missing or nested one level too deep (e.g., `KaM Remake/gamedata/gamedata/data`).
- **Fix:** Open Apple **Files -> On My iPad -> KaM Remake** and verify that `gamedata` directly contains `data/`, `Campaigns/`, `Maps/`, `MapsMP/`, `Tutorials/`, and `Music/`.

### 2. Cutscene Videos Show a Crossed-Out Play Icon
- **Cause:** Only the original `.avi` files were copied to the iPad; Apple `AVPlayer` requires `.mp4` (H.264 + AAC).
- **Fix:** Run `./ios/prepare_gamedata.sh` on your Mac (with `ffmpeg` installed) to generate `.mp4` versions next to every `.avi` file, then copy the updated `gamedata` folder to your iPad.

### 3. App Closes During Initial Map Load on Older Devices
- **Cause:** Sideloaded apps without extended memory entitlements are subject to iOS Jetsam limits (~1.4–1.8 GB RAM).
- **Fix:** Close heavy background apps before launching very large custom maps.

### 4. Metal Performance HUD Does Not Appear
- **Cause:** Apple's Developer Metal HUD only attaches to views backed directly by `CAMetalLayer`. `KaMRemake` renders via `GLKView` (`CAEAGLLayer` + `gl4es`).
