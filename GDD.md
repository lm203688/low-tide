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
- **Save:** `user://low_tide_save.json` (v3) — collected page ids, assembled memory ids, current district, per-district truth flags (waterfront / hill / vault), settings. Loads re-validate recipes so a hand-edited save cannot claim an unearned memory, and a locked district falls back to the waterfront; v1 (1.0 slice) and v2 saves load with progress intact. Capture/screenshot runs isolate the save path.
- **Tests:** `tests/test_state.gd` (626 checks: data integrity across 3 districts, adaptive layout, progression, gate rules, save round-trip, v1/v2 migration, forged/corrupt save, reset) and `tests/test_playthrough.gd` (107 checks: drives the real scene end-to-end through all 3 districts — locked gates, walking and collecting all 27 pages (including lantern-hidden pages in the Chapel Vault), assembling 9 memories, opening all truths/settings overlays, tapping the bench, and returning to the waterfront).
- **CI lane (`.github/workflows/ci.yml`):** Linux headless import + unit tests + playthrough + Xvfb screenshot capture at three sizes (phone 9:16, tall iPhone 19.5:9, iPad 13"), uploading 10 PNGs per layout. iOS export/signing runs in `lm203688/followdeck-ios` workflows.

## Scope & roadmap
| Milestone | What | Exit criterion |
|---|---|---|
| **M0 — Slice (done)** | One street, 9 pages, 3 memories, truth, save/settings, tests, screenshots | `test_state` + `test_playthrough` pass; 4 clean screenshots |
| **M1 — Touch & layout (done 2026-12-17)** | Adaptive `expand` layout: column on tall iPhones, right control rail on iPad 13", centered margins on iPad 11"/mini; 40-logical-px Settings target; page tap radius 28; verified with phone + iPad captures | Layout rects unit-tested, tap mapping tested, captures verified; 2nd district drafted below |
| **M2 — Chapter 1 content (done 2026-12-17; accessibility pass still todo)** | 3 districts (Waterfront, School Hill, Chapel Vault), 27 pages, 9 memories, 3 district truths + chapter finale *The Invitation*, lantern-window mechanic, per-district wave ambience pitch, v3 saves with v1/v2 migration, 626 unit + 107 integration checks, 10 captures at 3 layouts. Todo: accessibility (dynamic text/VoiceOver basics), 1.1 store screenshots/binary | 27 pages / 9 memories playable end-to-end; CI green on all three layouts |
| **M3 — Ship (submitted 2026-12-17)** | Godot iOS export, signing, ASC record/metadata/screenshots/$3.99/age rating/privacy/174-territory availability (mainland China off), review submission | Build 1 VALID + attached; submitted `WAITING_FOR_REVIEW`; live TestFlight/real-device run still to do |

## Chapter 1 expansion — District 2: School Hill (M2, implemented 2026-12-17)

Built for the 1.1 content update (keeps the 1.0 slice intact while review is pending). Implementation notes: single-screen 360x640 hill scene with schoolhouse facade, bell tower, classroom annex, memory bench at bottom-centre and a lit side gate ("TO WATERFRONT") at the lower left; the waterfront entrance is the school door on School Road (tap rect around it) and is locked until *I. The School Bell* is assembled. The lantern-window light mechanic below is still a draft for a later pass.

- **Entry:** the School Road gate in the waterfront opens once *I. The School Bell* is assembled; a "Walk up to School Hill" prompt appears at the school door. Returning uses the same gate.
- **Space:** a second single-screen 360x640 street, terraced uphill — schoolhouse, bell yard, boarded terrace and the hill steps. Reuses `world_data.gd` screen structure (walk rect, obstacles, bench), so each district is just another data block; `game_state` gains a `district` field plus per-district fragments and a save migration that defaults old saves to the waterfront.
- **9 memory pages:** Attendance Ledger, Bell Rope End, Chalk Map, Teacher's Coat, Fire Drill Slip, Rooftop Kite, Evac Whistle, Missing Shoe, The Ninth Desk.
- **3 memories:** IV. *The Roll Call* · V. *The Evacuation* · VI. *The Bell Ringer's Name* — resolving who rang the bell and why the ninth name was rubbed out.
- **Light mechanic (new):** the player's lantern circle brightens dark windows; pages inside dark windows only appear when walked past with the lantern. Reduce Motion keeps the light static.
- **Status:** implemented; 9 pages / 3 memories in-game (18/6 before District 3); playthrough test walks both later districts and returns; v1/v2 save migration tested; 10 captures at phone 9:16, tall iPhone 19.5:9 and iPad 13" verified (01–04 waterfront, 05–07 School Hill, 08–10 Chapel Vault).

## Chapter 1 expansion — District 3: The Chapel Vault (M2, implemented 2026-12-17)

Completes Chapter 1 at 27 pages / 9 memories.

- **Entry:** School Hill's center schoolhouse door (top of the hill screen) opens once all three hill memories are assembled (*requires_district: school_hill*). The chapel vault's lower-right stairs return to School Hill.
- **Space:** a single 360x640 flooded undercroft (`assets/background_chapel_vault.png`): three dark stained-glass lancet windows along the top wall, altar beneath the centre window, stone-flag floor with shallow pools, two side pews (obstacles), Memory Bench bottom-centre and stairs back up.
- **9 memory pages:** visible — Votive Candle, Torn Hymn Book, Chapel Register, Undercroft Key, Empty Ring Box, Tide Chart; **lantern-hidden** (inside the dark windows, `hidden: true`) — Name in the Glass, Waterline Etching, Glass Boat.
- **3 memories:** VII. *The Chapel Vigil* · VIII. *The Water Below* · IX. *The Door Below*; chapter truth *The Invitation* (long body auto-shrinks to fit the truth panel).
- **Lantern mechanic:** districts with `lantern_radius > 0` show an additive glow around the player (gentle flicker; static under Reduce Motion). Hidden fragments are invisible, untappable and uncollectable outside the 64 px lantern radius and reveal instantly within it.
- **Status:** implemented and covered by unit + playthrough tests and captures 08–10; 1.1 store frames (6 iPhone + 6 iPad) composed into `store/shots/` from the new layout captures; accessibility pass, 1.1 binary upload and ASC screenshot swap remain (waiting on 1.0 review).

## Risks & mitigations
- **Art content volume** → procedural generator + strict palette; every new prop is a function in `gen_assets.py`.
- **Story-on-a-small-screen readability** → short clue lines, 280 px wrap, 11–12 px body type in 360×640 logical space (22–24 px on device); verify on screenshots each build.
- **Click-to-move stopping on incidental pickups** → intentional feedback; the next tap resumes. Test playthrough re-taps after interruptions.
- **Apple review** → offline, no accounts, no data collection, no third-party content; English-only store copy; mainland China supply switched off.