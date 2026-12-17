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

### Adaptive layouts (M1)

`window/stretch/aspect="expand"` keeps the 360x640 world pixel-exact and gives the
extra room to the UI instead of letterboxing:

- **Tall iPhones** (e.g. 19.5:9 -> logical 360x782): `column` mode centers the world
  vertically, keeps the HUD at the top and anchors the Memory Bench button to the bottom.
- **iPad 13" portrait** (2064x2752 -> logical 480x640): `rail` mode pins the world to
  the left and places counters, Settings, area readout, hint and Memory Bench in a
  dedicated right-hand control rail.
- **iPad 11" / mini** (~447x640 logical): not wide enough for a rail, so the world and
  HUD stay centered with pixel-exact margins instead of stretching.

Layout rects live in `scripts/adaptive_layout.gd` (pure math, unit-tested) and taps are
mapped back into world coordinates. Capture any layout by passing `--resolution`:

```bash
xvfb-run -a -s "-screen 0 1320x2868x24" godot --path . --resolution 1320x2868 \
  --rendering-driver opengl3 --audio-driver Dummy \
  -s res://scripts/capture_shots.gd -- --capture
xvfb-run -a -s "-screen 0 2100x2800x24" godot --path . --resolution 2064x2752 \
  --rendering-driver opengl3 --audio-driver Dummy \
  -s res://scripts/capture_shots.gd -- --capture
```

## Status

- **Done (M0):** one waterfront district, 9 pages, 3 memories, final truth, autosave, settings, procedural art/audio, passing unit + integration tests, verified screenshots.
- **iOS build proven (2026-12-17):** upgraded to Godot 4.8 because iOS 27 terminates apps that do not adopt the UIScene lifecycle (Godot 4.3 crashed with `UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`). CI workflows live in `lm203688/followdeck-ios`: `lowtide-ios-archive.yml` exports the Xcode project, archives with the App Store profile, and produces a signed arm64 IPA for `com.lixing.lowtide` 1.0 (1), min iOS 16.0, with `UIApplicationSceneManifest` in Info.plist. The official 4.8 templates ship broken simulator slices (arm64 sim objects are x86_64, AccessKit only arm64 sim), so the simulator lane is not usable; the signed IPA lane is the working path.
- **M1 (2026-12-17):** adaptive layout (`scripts/adaptive_layout.gd`): column mode for tall iPhones, right control rail for iPad 13", centered margins for iPad 11"/mini; 40-logical-px Settings target; larger page tap radius; adaptive layout + tap mapping covered by 21 new checks.
- **M2 — Chapter 1 content, Districts 2–3 (2026-12-17):**
  - **District 2 "School Hill"** (`assets/background_school_hill.png`): 9 pages, 3 memories (*IV. The Roll Call*, *V. The Evacuation*, *VI. The Bell Ringer's Name*), truth *The Ninth Name*. The waterfront's School Road door opens after *I. The School Bell*; a side gate walks back down.
  - **District 3 "The Chapel Vault"** (`assets/background_chapel_vault.png`): 9 pages, 3 memories (*VII. The Chapel Vigil*, *VIII. The Water Below*, *IX. The Door Below*), chapter truth *The Invitation*. Entered through the School Hill schoolhouse door once all three hill memories are assembled; stairs return to the hill. Introduces the **lantern window mechanic**: three pages live in dark stained-glass panes and only render/tap/collect within the lantern radius (64 px) around the player; the player glow flickers gently, static with Reduce Motion.
  - **Chapter totals:** 3 districts, 27 pages, 9 memories, 3 per-district truths plus a chapter finale. Saves are v3 with migration from v1 (1.0 slice) and v2 (hill) saves that keep progress and fall back to the waterfront if a saved district is locked; HUD counts, hints, gates, bench and truth overlays are per district; long truth bodies auto-fit their panel; wave ambience pitch is tuned per district.
  - **Tests & captures:** 626 unit checks + 107 integration checks (walks both later districts end-to-end including locked gates, lantern reveal and return loop); 10 screenshots captured at phone 9:16, tall iPhone 19.5:9 and iPad 13" (01–04 waterfront, 05–07 School Hill, 08–10 Chapel Vault).
  - **1.1 store screenshots prepared locally:** `tools/make_store_shots.py` now composes from the tall-iPhone and iPad-rail captures; `store/shots/` holds 6 iPhone (1320×2868) + 6 iPad (2064×2752) captioned frames (waterfront, School Hill, Chapel Vault lantern, truths), ready to upload after 1.0 clears review.
- **M3 (2026-12-17):** ASC app record created, build 1 VALID and attached, metadata / $3.99 / age rating / 8 screenshots / review notes written, privacy questionnaire published, availability set to 174 territories (mainland China off), version 1.0 submitted (`WAITING_FOR_REVIEW`).
- **Not yet:** real-device / TestFlight run; accessibility pass (dynamic text / VoiceOver basics); 1.1 store screenshots/binary and submission after 1.0 clears review.

All UI and narrative text is English only. No ads, IAP, accounts, analytics, or third-party art/audio.