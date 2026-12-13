# iOS / iPadOS Port Post-Mortem & Engineering Fixes

Porting **KaM Remake** from Linux/Android ARM64 to Apple iOS/iPadOS (`arm64`) required resolving seven distinct platform incompatibilities between Linux/Android and Apple Darwin. Each issue, root cause, and permanent fix is documented below.

---

## 1. Darwin `CLOCK_MONOTONIC` Mismatch (`10x` Simulation Speed & Autosave Loop)
- **Symptom:** Upon entering any mission, the simulation ran ~10x faster than real time (executing 40,800 game ticks in ~5 seconds), triggering `autosave.sav` every half-second, saturating CPU/disk I/O, and causing instant AI defeat.
- **Root Cause:** `src/utils/KM_CommonUtils.pas` declared `CLOCK_MONOTONIC = 1` (the Linux/Android syscall constant). On Apple Darwin/iOS (`<time.h>`), `1` is not `CLOCK_MONOTONIC` (`CLOCK_MONOTONIC` on Darwin is `6`), causing `MonotonicUsec` / `TimeGet` to return huge elapsed deltas on every frame.
- **Fix:** Updated `CLOCK_MONOTONIC = {$IFDEF IOS}6{$ELSE}1{$ENDIF}` in `src/utils/KM_CommonUtils.pas` so the game loop runs at a locked `10 ticks/sec` (`1.0x` normal speed).

---

## 2. OpenGL ES 2.0 Internal Texture Formats & GPU Batching (`gl4es`)
- **Symptom:** Immediate `SIGSEGV` (`SIGNAL 11`) inside `gl4es` when uploading sprite atlases (`Trees.rxa`, `Houses.rxa`, `Units.rxa`), followed by low initial frame rates when drawing thousands of map elements individually.
- **Root Cause:** Apple's OpenGL ES 2.0 driver requires `internalformat` to match `format` (`GL_RGBA`) when `type = GL_UNSIGNED_BYTE`, rejecting `GL_RGB5_A1` and `GL_ALPHA` internal formats. Additionally, without VBO batching enabled, `gl4es` submitted thousands of separate draw calls per frame.
- **Fix:** Updated `TKMRender.UpdateTexture` (`src/render/KM_Render.pas`) to pass `GL_RGBA` as `internalformat` under `{$IFDEF IOS}` and enabled `LIBGL_BATCH=1` in `ios/app/main.m`.

---

## 3. Synchronous Sprite Loading (`-dNO_ASYNC_LOAD`)
- **Symptom:** Spawning the background loader thread (`TTGameResourceLoader`) raised `EThread: Thread error` on iOS, aborting texture generation before `Trees`, `Houses`, and `Units` atlases were uploaded — resulting in either a `SIGSEGV` in `RenderMapElement1` or terrain-only maps with invisible buildings and units.
- **Root Cause:** FreePascal's `TThread` priority/termination helpers conflict with iOS pthread scheduling rules, and `TKMSpritePack.GenerateTexturesFromLoadedRXZ` was gated behind `{$IFDEF LOAD_GAME_RES_ASYNC}`.
- **Fix:** Compiled the engine with `-dNO_ASYNC_LOAD`, guarded `TThread.CheckTerminated` with `(GetCurrentThreadId <> MainThreadID)`, and enabled `GenerateTexturesFromLoadedRXZ(True)` synchronously inside `LoadRXASpritesAndGenTextures`.

---

## 4. APFS Case-Sensitivity & App Bundle Assets
- **Symptom:** Missing localization strings (`KaM_Remake.mes`), fonts, maps, and saves on startup because iOS sandboxes reside on case-sensitive APFS volumes.
- **Root Cause:** Game scripts and resources reference mixed-case paths (`Maps/`, `Saves/`, `Fonts/`), and `ParamStr(0)` on iOS points inside the signed `.app` bundle rather than the writable `Documents/gamedata/` directory.
- **Fix:** Implemented case-insensitive path resolution fallback in `src/utils/io/KM_FileIO.pas`, bundled `KaM_Remake.mes` inside `KaMRemake.app`, and routed `ExeDir` to `Documents/gamedata/`.

## 5. `PascalScript` ARM64 & Unicode Strings
- **Symptom:** Campaign missions (`TSK01.script`) and tutorial scripts failed to compile with `Script compile errors: BOOLEAN`.
- **Root Cause:** `PascalScriptFPC.inc` defined `PS_KMR_UNICODE_STRING` only under `{$IFDEF ANDROID}`, leaving `string` mapped to `AnsiString` instead of `UnicodeString` on `{$IFDEF IOS}`. Additionally, `pascalscript-aarch64.patch` needed to be applied cleanly so `aarch64.inc` and `aarch64methods.inc` were active.
- **Fix:** Applied `pascalscript-aarch64.patch` in `setup_ios_toolchain.sh` and enabled `PS_KMR_UNICODE_STRING` for `{$IF DEFINED(ANDROID) or DEFINED(IOS)}` so all campaign and tutorial scripts compile and execute natively.

---

## 6. Save Checkpoints on Free Pascal (`TKMSavePointCollection`)
- **Symptom:** Crash at tick `18000` inside `TKMSavePointCollection.Save` when periodic replay savepoints were serialized.
- **Root Cause:** `TKMWorkerThread` is implemented only for Delphi (`{$IFDEF WDC}`) and is a no-op stub on Free Pascal.
- **Fix:** Disabled `SaveCheckpoints` on `{$IFDEF IOS}` in `src/game/KM_Game.pas` while preserving manual saves and periodic `.sav` autosaves.

---

## 7. Native Video Playback (`AVKit` + `.mp4` Transcoding)
- **Symptom:** Original `.avi` (DivX/Xvid) cutscenes displayed a crossed-out Play icon in iOS media views, and dismissing the player with the `X` button left the engine waiting for `kam_video_finished()`.
- **Fix:** Implemented `KaMPlayerViewController` (subclassing `AVPlayerViewController` in `ios/app/main.m`) wired to `gHostPlayVideo` and `kam_video_finished()` (firing reliably both on playback completion and `viewDidDisappear:`), paired with automatic `.avi` -> `.mp4` (H.264/AAC) conversion in `ios/prepare_gamedata.sh`.
