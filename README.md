# Knights and Merchants — KaM Remake for iOS & iPadOS

Native 64-bit ARM (`arm64`) port of **KaM Remake** (*Knights and Merchants: The Shattered Kingdom* & *The Peasants Rebellion*) for **iOS and iPadOS** — running natively on Apple Silicon (`A-series` and `M-series` chips) without emulation.

> **Disclaimer — No Game Data Included:** This repository contains source code, native iOS host wrappers, and build scripts only. You must supply your own legal copy of *Knights and Merchants* and the official *KaM Remake* Windows installer from [kamremake.com](https://kamremake.com).

---

## Credits & Acknowledgments

This port builds directly upon the work of the original creators and the open-source community:

- **Joymania Entertainment / TopWare Interactive** — creators of the original 1998 real-time strategy classic *Knights and Merchants*.
- **KaM Remake Team (`Kromster80`, `reyandme`, and contributors)** — for reverse-engineering and rewriting the entire game engine from scratch in Delphi/Free Pascal ([`reyandme/kam_remake`](https://github.com)).
- **Vadim170 (`kam-remake-android`)** — for the ARM64 Free Pascal cross-compilation pipeline, `gl4es` rendering bridge, OpenAL/BASS audio layer, and mobile touch input framework ([`Vadim170/kam-remake-android`](https://github.com)).

---

## Key Features on iOS & iPadOS

- **100% Native ARM64 Execution:** Cross-compiled directly to `aarch64-ios` using Free Pascal 3.2.2 and linked against Apple `UIKit`, `OpenGLES`, `CoreAudio`, `AudioToolbox`, and `AVKit`.
- **Hardware-Accelerated Graphics (`gl4es` + VBO Batching):** Translates the engine's OpenGL 2.1 renderer to OpenGL ES 2.0 on Apple Silicon GPUs with `LIBGL_BATCH=1` enabled for smooth 60 FPS battlefield rendering and sharp Retina scaling.
- **Complete Audio & Native Cutscenes:** In-game music and positional sound effects powered by **OpenAL Soft** (`CoreAudio` backend) and a custom **BASS** compatibility shim (`libogg`, `libvorbis`, `minimp3`), plus full-screen campaign cutscenes via Apple's **`AVPlayerViewController` (`AVKit`)** with automated `.avi` → `.mp4` conversion.
- **Full Campaign & Tutorial Scripting:** Native ARM64 `PascalScript` execution supporting all official campaign triggers, AI difficulty scaling (`difficulty.script`), and interactive tutorial scroll messages.
- **Built-in Diagnostic & Crash Reporter:** Includes an on-device signal crash handler (`SIGSEGV`/`SIGABRT`) and a 3-finger log viewer for effortless debugging without Xcode attached.

## Touch & Gesture Controls

| Gesture | Action | In-Game Behavior |
| :--- | :--- | :--- |
| **Single Tap** | Left Click | Select units, buildings, menu buttons, or issue move/attack orders |
| **Long Press (Hold)** | Right Click | Rotate building plans, cancel current action, or inspect targets |
| **One-Finger Drag** | Pan / Scroll | Move the camera smoothly across the map (or drag-select troops) |
| **Two-Finger Pinch** | Zoom In / Out | Smoothly zoom the battlefield camera in and out |
| **Two-Finger Tap** | `Esc` / Back | Close open dialogs, deselect, or open the in-game pause menu |
| **Three-Finger Triple Tap** *(3 fingers x 3 taps)* | Diagnostic Log | Opens the native iOS Share Sheet with `latest.log` / `last_crash.log` |

---

## Quick Start

1. **Build the iOS cross-compiler and static libraries (once on macOS, ~15–20 min):**
   ```bash
   ./ios/setup_ios_toolchain.sh
   ```
2. **Extract game assets & convert `.avi` cutscenes to `.mp4`:**
   ```bash
   ./ios/prepare_gamedata.sh ~/Downloads/KaM_Remake_Installer.exe
   ```
3. **Compile the Pascal engine & package the `.ipa`:**
   ```bash
   ./ios/build_ios_core.sh
   ./ios/build_ipa.sh
   ```
4. **Sideload & play:** Install `ios/build/KaMRemake-lite.ipa` on your iPad/iPhone via SideStore, AltStore, or Sideloadly, copy `ios/build/gamedata.zip` into **Files -> On My iPad -> KaM Remake**, and tap to extract it.

- **Detailed Build & GitHub CLI Guide:** [ios/BUILD_IOS.md](ios/BUILD_IOS.md)
- **Technical Post-Mortem & Platform Fixes:** [ios/PORT_POSTMORTEM.md](ios/PORT_POSTMORTEM.md)
- **Troubleshooting & On-Device Logs:** [ios/TROUBLESHOOTING.md](ios/TROUBLESHOOTING.md)

---

## AI Development Disclosure

This iOS/iPadOS port — including its cross-compilation scripts, Objective-C/C native host bridge (`ios/app/main.m`, `ios/native/bass_ios.c`), engine compatibility fixes, video pipeline, and documentation — was created through **human-directed AI pair programming**. Architecture decisions, hardware testing on iPad, log diagnostics, and iterative refinements were guided by the repository maintainer in collaboration with an AI coding assistant.

---

## License

This project is distributed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** in accordance with the upstream *KaM Remake* license. See [LICENSE.txt](LICENSE.txt) for the complete license text.
