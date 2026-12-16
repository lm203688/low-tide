# Hidden Ones: Low Tide

Pixel-art narrative exploration slice in **Godot 4.8** for iPhone/iPad. Walk a drowned seaside town at low tide, collect nine glowing memory pages, and assemble three recovered memories at the harbor bench to unlock the night's truth.

See [`GDD.md`](GDD.md) for the one-page design and roadmap.

## Run

1. Install Godot 4.8+ (standard build).
2. Open `project.godot`, or from this folder: `godot --path .`
3. Controls: **tap/click** the street to walk, **tap a glowing page** to walk to it, or use **WASD / arrow keys**. Tap the **Memory Bench** (in-world or bottom button) to assemble. `SETTINGS` toggles sound and reduce-motion and resets progress.

The slice includes a gentle intro toast, not a popup tutorial. Progress autosaves to `user://low_tide_save.json`.

## Project layout

```
project.godot            Godot 4.8 config (GL Compatibility, 360x640 base, portrait, nearest filter)
scenes/Main.tscn         single root Node2D with scripts/main.gd
scripts/world_data.gd    fragments, memories, truth, walk area, obstacles, bench rect
scripts/game_state.gd    pure rules + save/load/settings (no engine nodes)
scripts/main.gd          world + UI assembled in code, input, animation, overlays
shaders/tide.gdshader    animated glints over the horizon sea band
assets/                  generated pixel art + procedural WAV audio
tools/gen_assets.py      deterministic asset generator (Pillow + numpy)
tests/test_state.gd      142-check data/rules/save suite
tests/test_playthrough.gd  end-to-end scene test (tap-walk, pick up 9, assemble 3, truth)
scripts/capture_shots.gd deterministic 720x1280 screenshot lane
shots/                   captured screenshots (01-street … 04-truth)
.github/workflows/ci.yml Linux headless import + tests + playthrough + Xvfb screenshots
```

## Test & captures

```bash
# unit tests (142 checks)
godot --headless --path . -s res://tests/test_state.gd

# scene playthrough (24 checks; isolated save)
godot --headless --fixed-fps 60 --path . -s res://tests/test_playthrough.gd -- --capture

# screenshots -> shots/*.png (needs a display; on CI use xvfb-run)
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . \
  --rendering-driver opengl3 --audio-driver Dummy \
  -s res://scripts/capture_shots.gd -- --capture

# regenerate pixel art + audio
python3 tools/gen_assets.py
```

`--capture` switches the save path to an isolated file so screenshot/test runs never read or overwrite a player's progress.

## Status

- **Done (M0):** one waterfront district, 9 pages, 3 memories, final truth, autosave, settings, procedural art/audio, passing unit + integration tests, verified screenshots.
- **iOS build proven (2026-12-17):** upgraded to Godot 4.8 because iOS 27 terminates apps that do not adopt the UIScene lifecycle (Godot 4.3 crashed with `UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`). CI workflows live in `lm203688/followdeck-ios`: `lowtide-ios-archive.yml` exports the Xcode project, archives with the App Store profile, and produces a signed arm64 IPA for `com.lixing.lowtide` 1.0 (1), min iOS 16.0, with `UIApplicationSceneManifest` in Info.plist. The official 4.8 templates ship broken simulator slices (arm64 sim objects are x86_64, AccessKit only arm64 sim), so the simulator lane is not usable; the signed IPA lane is the working path.
- **Not yet:** real-device / TestFlight run, iPad re-layout, App Store Connect app record, upload and submission. Those are M1–M3 in `GDD.md`.

All UI and narrative text is English only. No ads, IAP, accounts, analytics, or third-party art/audio.