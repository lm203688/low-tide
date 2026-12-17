# Hidden Ones: Low Tide — One-Page GDD (v0.1)

**Pitch:** A drowned town leaves one page behind each time the tide retreats. Walk the wet streets, gather nine memory pages, and assemble three true memories at the harbor bench to learn why Marrow Bay went under.

**Platform & business:** iPhone + iPad (portrait), Godot 4.8, English only, one-time purchase **$3.99**, no ads / IAP / accounts / analytics. Available in all App Store territories except mainland China. Offline, autosave, 360×640 base pixel art (720×1280 nearest-neighbour output).

## Core loop (30 seconds to fun)
1. **Walk** the low-tide street: tap anywhere to move, or WASD / arrows on desktop. Buildings block movement; the area label names School Road, Chapel Row, or Harbor Lane.
2. **Gather** glowing memory pages by walking into them (or tapping a page directly). Each pickup shows its title, count, and stores a clue in the journal-less "show, don't tell" flow via toast + bench card.
3. **Assemble** at the Memory Bench (tap the bench or the bottom button): three specific pages unlock one recovered memory. The bench shows which pages are found (+) or still missing (???).
4. **Read** the recovered memory page; when all three memories are assembled, the final truth, *The Night the Water Came*, unlocks and replays from the bench.

## Vertical slice content (implemented)
| Item | Count / detail |
|---|---|
| District | Marrow Bay waterfront — one screen, three named lanes |
| Memory pages | 9: Cut Bell Rope, Chalk Outline, Vigil Note, Torn Ferry Ticket, Tidekeeper's Log, Teacher's Slip, Chapel Lamp Key, Hymn Sheet, Ferryman's Note |
| Memories | 3 × 3 pages: I. The School Bell · II. The Last Ferry · III. The Chapel Lamp |
| Finale | 5-paragraph truth overlay + "Slice Complete" state |
| Systems | Tap-to-walk with obstacle sliding, proximity pickup, bench assembly, memory/truth overlays, JSON autosave, settings (Sound, Reduce Motion, two-step Reset Progress) |
| Session length | ~10–15 min for the code slice; full Chapter 1 target 25–30 min with 3 districts / 9 memories / 27 pages |
| Input | Touch/mouse point-and-click + keyboard WASD/arrows |

## Narrative frame
- **World:** Marrow Bay, a town erased from maps after a flat, moonless flood. Every low tide, pages from the night of the flood surface.
- **Player:** a tidewalker with a lantern and a yellow raincoat; the ninth name on the vigil list, rubbed out.
- **Truth beats:** bell at 03:12 → last ferry at 03:20 → chapel lamp kept burning → the tide was called up on purpose to keep "the hidden ones" below → someone below is remembering the way up.
- **Tone:** quiet, cold, brass-warm lights; no gore, no jump scares; suitable for 12+.

## Art & audio direction
- **Palette:** deep ink navy / teal sea / slate cobble / paper cream / amber lantern. One accent (amber = memory) + one cool (teal = sea/UI).
- **Art:** procedural pixel art (360×640) generated deterministically by `tools/gen_assets.py`; crisp nearest-neighbour scaling; buildings drawn once in code, animated tide glints via a canvas shader over the horizon.
- **Audio:** procedural 4-second surf loop + two chime cues (`chime_collect`, `chime_assemble`); no licensed library; Sound toggle mutes the Master bus; Reduce Motion freezes shader time, page bobbing, and pulsing glows and holds the walk frame.

## Technical architecture
- **Engine:** Godot 4.8, GL Compatibility renderer, `canvas_items` stretch, `expand` aspect with adaptive layout (`scripts/adaptive_layout.gd`): column on phones (9:16 to 19.5:9) and a right control rail on iPad 13", centered pixel-exact margins on iPad 11"/mini.
- **Data/logic:** `scripts/world_data.gd` (fragments, memories, truth, walk rect, obstacles, player start, bench rect) and `scripts/game_state.gd` (progression, recipe validation, save/load, settings). Both are engine-node-free and unit-testable.
- **Presentation:** `scripts/main.gd` builds world + UI in code; `scenes/Main.tscn` is a single root node. `shaders/tide.gdshader` animates sea glints on the horizon strip.
- **Save:** `user://low_tide_save.json` (v2) — collected page ids, assembled memory ids, current district, per-district truth flags, settings. Loads re-validate recipes so a hand-edited save cannot claim an unearned memory, and a locked district falls back to the waterfront; v1 (1.0 slice) saves load on the waterfront with progress intact. Capture/screenshot runs isolate the save path.
- **Tests:** `tests/test_state.gd` (428 checks: data integrity, adaptive layout, progression, district gate, save round-trip, v1 migration, forged/corrupt save, reset) and `tests/test_playthrough.gd` (65 checks: drives the real scene end-to-end by tapping positions, walking, collecting all 9 waterfront pages, assembling 3 memories, opening truth/settings overlays, tapping the bench, entering School Hill through the gate, collecting and assembling all 9 hill pages / 3 hill memories, opening the hill truth, and returning to the waterfront).
- **CI lane (`.github/workflows/ci.yml`):** Linux headless import + unit tests + playthrough + Xvfb screenshot capture at three sizes (phone 9:16, tall iPhone 19.5:9, iPad 13"), uploading 7 PNGs per layout. iOS export/signing runs in `lm203688/followdeck-ios` workflows.

## Scope & roadmap
| Milestone | What | Exit criterion |
|---|---|---|
| **M0 — Slice (done)** | One street, 9 pages, 3 memories, truth, save/settings, tests, screenshots | `test_state` + `test_playthrough` pass; 4 clean screenshots |
| **M1 — Touch & layout (done 2026-12-17)** | Adaptive `expand` layout: column on tall iPhones, right control rail on iPad 13", centered margins on iPad 11"/mini; 40-logical-px Settings target; page tap radius 28; verified with phone + iPad captures | Layout rects unit-tested, tap mapping tested, captures verified; 2nd district drafted below |
| **M2 — Chapter 1 content (in progress; District 2 done 2026-12-17)** | 3 districts, 27 pages, 9 memories, full truth, more ambient audio, accessibility (dynamic text/VoiceOver basics). Done: District 2 "School Hill" — 18 pages / 6 memories total, gated transition, v2 save migration, 428 unit + 65 integration checks, 3-layout captures. Todo: District 3 (to reach 27/9), lantern-window mechanic, ambient audio, accessibility pass | 25–30 min playthrough; 3 memory arcs + finale; store screenshots ready (target 1.1) |
| **M3 — Ship (submitted 2026-12-17)** | Godot iOS export, signing, ASC record/metadata/screenshots/$3.99/age rating/privacy/174-territory availability (mainland China off), review submission | Build 1 VALID + attached; submitted `WAITING_FOR_REVIEW`; live TestFlight/real-device run still to do |

## Chapter 1 expansion — District 2: School Hill (M2, implemented 2026-12-17)

Built for the 1.1 content update (keeps the 1.0 slice intact while review is pending). Implementation notes: single-screen 360x640 hill scene with schoolhouse facade, bell tower, classroom annex, memory bench at bottom-centre and a lit side gate ("TO WATERFRONT") at the lower left; the waterfront entrance is the school door on School Road (tap rect around it) and is locked until *I. The School Bell* is assembled. The lantern-window light mechanic below is still a draft for a later pass.

- **Entry:** the School Road gate in the waterfront opens once *I. The School Bell* is assembled; a "Walk up to School Hill" prompt appears at the school door. Returning uses the same gate.
- **Space:** a second single-screen 360x640 street, terraced uphill — schoolhouse, bell yard, boarded terrace and the hill steps. Reuses `world_data.gd` screen structure (walk rect, obstacles, bench), so each district is just another data block; `game_state` gains a `district` field plus per-district fragments and a save migration that defaults old saves to the waterfront.
- **9 memory pages:** Attendance Ledger, Bell Rope End, Chalk Map, Teacher's Coat, Fire Drill Slip, Rooftop Kite, Evac Whistle, Missing Shoe, The Ninth Desk.
- **3 memories:** IV. *The Roll Call* · V. *The Evacuation* · VI. *The Bell Ringer's Name* — resolving who rang the bell and why the ninth name was rubbed out.
- **Light mechanic (new):** the player's lantern circle brightens dark windows; pages inside dark windows only appear when walked past with the lantern. Reduce Motion keeps the light static.
- **Status:** 18 pages / 6 memories in-game; playthrough test walks both districts and returns; v1 save migration tested; 7 captures at phone 9:16, tall iPhone 19.5:9 and iPad 13" verified (05-school-hill, 06-hill-bench, 07-hill-truth). Remaining for full M2 exit: District 3 to reach 27 pages / 9 memories, lantern mechanic, accessibility pass.

## Risks & mitigations
- **Art content volume** → procedural generator + strict palette; every new prop is a function in `gen_assets.py`.
- **Story-on-a-small-screen readability** → short clue lines, 280 px wrap, 11–12 px body type in 360×640 logical space (22–24 px on device); verify on screenshots each build.
- **Click-to-move stopping on incidental pickups** → intentional feedback; the next tap resumes. Test playthrough re-taps after interruptions.
- **Apple review** → offline, no accounts, no data collection, no third-party content; English-only store copy; mainland China supply switched off.