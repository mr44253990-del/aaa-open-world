# Phase notes — v0.8.0 W2 (Update 1): HUD banner / mission board / quality label / buttons / minimap

Worker scope: `scripts/hud.gd` + `scripts/mission_board.gd` only (plus new
files under `tests/` and `screenshots/`). No zip, no video (Update 1
deliverable is screenshots + probe log + these notes).

## 1. What was wrong (v0.7.0 evidence)

### Banner — grew with its text, overlapped minimap + tracker
- `screenshots/npc_dialogue.png` (1920x1080): the HUD banner `★ Mission
  Complete!` at design y 130–178, plus a huge cut-off `Mission Complete!`
  across the top edge overlapping the compass strip.
- Mech probe (`tests/probe_v080_mech.gd`, no world build) measured the
  cause: a 105-char `New Mission:` title made the banner label grow to
  **1832 px wide** (rect `(240,130) 1832x48`) — a Label's minimum size is
  its text width, and `set_size` clamps UP to the minimum. The text drew
  from x 240 to x 2072 (design coords), across the minimap column
  (x ≥ 928) and the tracker panel (x ≤ ~330), and off the right edge.
- The huge top-edge text is a **Label3D float text from
  `scripts/mission_effects.gd:299`** (`_float_text("Mission Complete!")`,
  font 128, pixel_size 0.005, 6 m ahead of the player) — NOT the HUD
  banner and NOT in this worker's edit scope. It needs a one-line fix in
  `mission_effects.gd` (smaller pixel_size / further away / remove);
  flagged as still open below.

### Mission board — rendered taller than the designed 640
- `screenshots/v070_final_mission_board_open.png` / `mission_board.png`:
  panel top at design y 40, side borders running past the bottom of the
  720-tall screen (no bottom border visible) — panel ≥ 680 tall instead
  of 640. The DONE list ran off the bottom instead of scrolling.
- **Root cause (found by experiment, not guessed):** the autowrap
  title/desc labels report a huge minimum HEIGHT until they have been
  laid out once — they wrap per-character at ~zero width, so the panel's
  combined minimum height spikes to **~2154 px** right after `refresh()`
  populates the board, and `PanelContainer.set_size` clamps UP to it.
  The panel then never shrinks back. Measured in the mech probe:
  min `(632, 2127)` right after populate → sync `_place_panel()` →
  size `(720, 2127)`; after 1 frame the min settles to 408 but the size
  stays 2127. In the real game the panel measured exactly
  `(720, 2154)` with a settled min of `(632, 435)` (runs 3, 4, 6).
  - Two earlier fixes did NOT cure it: (a) `_clear()` with `free()`
    instead of `queue_free()` + refresh change-detection (kills the
    transient double-content spike — the mech probe measured a 2592 px
    same-frame min spike with `queue_free` churn — but the spike was
    not the driver; the autowrap min was); (b) deferred placement +
    retry in `open_board()` (run 4 still measured 2154 — a single
    deferred place can run before the layout pass settles the minimum,
    and retries kept re-clamping to the still-inflated minimum).
  - The cure is pinning the autowrap labels' wrap width (see §2):
    mech probe board4 — min `(648, 408)` right after populate, sync
    place → exactly `(720, 640)`.
- Long titles clipped mid-word: next/done chip rows use `clip_text`
  with no ellipsis; the current title had no wrap/clip at all.
- The header's real strings (`★ 250 gold • সোনা`, `16/100 done •
  সম্পন্ন`) made the header minimum width ~699 px — 3 px over the
  696 px inner width, so the panel could also clamp 3 px too wide.
- First fix attempt (clip on the header gold/done labels) BACKFIRED:
  `clip_text` drops a Label's minimum width to 1, so the HBox gave the
  gold/done labels 1 px and they vanished. Reverted; see §2.
- Correction to an earlier note: `refresh()` does NOT run every frame.
  It is called only on mission events (`missions.gd:365` complete,
  `:387` activate, `:455` `_set_progress` when the board is open). The
  per-frame churn theory was wrong; the autowrap minimum is the driver.

### Quality label — stale (read the saved value, not the running one)
- `hud.gd` `_process` built the FPS label from `_gfx_quality`, which is
  set once from Home / `save.cfg` at bind time. v0.7.0 run 3: save said
  High (2) while the runner had forced `world.quality = 1` (Medium) —
  the label kept saying "High". It also showed no resolution %.
- `world.quality` (0 Low / 1 Med / 2 High) is the live value;
  `get_viewport().scaling_3d_scale` is the live render scale (the
  Booster's dynamic scale when it drives it).

### Buttons + minimap (added scope)
- JUMP / SPRINT / INTERACT / PAUSE mixed sizes (96x96 / 96x56 / 110x52),
  radii and alphas; PAUSE was a plain `_mk_button`.
- Minimap was a square card; the old VBox also stretched it wide (the
  v0.7.0 minimap rendered ~307x183 design px, map horizontally
  stretched). It showed the whole 8 km map — streets unreadable.
- No route line exists in this codebase (searched `scripts/` for
  "route": zero hits). Navigation on the minimap = gold objective
  diamond + red player dot + ▲ facing arrow + the mission distance
  label — those are what the zoom change must keep correct.

## 2. What changed

### `scripts/hud.gd`
- **Banner** (`_build`, `show_banner`, `_update_banner`, `show_dialogue`):
  moved to a slim lower-centre bar — design rect `(160,488) 960x44`,
  font 30, `clip_text` + `OVERRUN_TRIM_ELLIPSIS`, so a long title elides
  (`…`) instead of growing. Clear of the minimap (top-right column
  x ≥ 928), the tracker (x ≤ ~330), the touch buttons (SPRINT top y 540,
  INTERACT bottom y 480, JUMP left x 1156) and the talk/toast lines
  (y 590 / 630). Hold 2.5 s + 0.8 s fade, single pending slot (unchanged
  `_process` delta-timer pattern, no tweens).
  - Dialogue deferral: `show_banner` parks the banner as pending while
    dialogue is open; `_update_banner` re-delays a queued banner while
    dialogue is open; `show_dialogue` stashes a currently-visible banner
    into pending (new `_banner_color` remembers its colour). The banner
    fires ~0.5 s after the dialogue closes and can never draw over the
    dialogue panel.
- **Quality label** (`_live_quality()`, `_process` FPS block): the label
  now reads `world.quality` (live) + Ultra only when the streamer is
  really in `ultra_mode`, and the real viewport 3D scale:
  `FPS 7 • 0 km/h • Med 80%`. Falls back to `_gfx_quality` before the
  world is built. The quality-button highlight is synced to the live
  quality in the same 0.5 s block.
- **Buttons** (new `_mk_touch_button(text, size, radius)`): glassy —
  semi-transparent dark `Color(0.04,0.05,0.08,0.55)`, thin gold border
  (2 px, 0.65 alpha), gold text, generous padding (20/12), soft drop
  shadow, gold hover/pressed. JUMP is a 104x104 circle (radius 52);
  SPRINT 120x64, INTERACT 132x64 pills (radius 18); PAUSE uses the same
  style. Positions re-laid out so none touches the banner (gaps ≥ 8 px).
- **Minimap** (new consts `MINIMAP_SIZE 180`, `MAP_ZOOM 2.0`,
  `MINIMAP_CONTENT 360`; new `_make_minimap_mask()`):
  - Map content (TextureRect + markers) is 360x360 and pans inside a
    180x180 `clip_contents` wrapper so the player stays centred; the pan
    is clamped so no empty space shows past the map edges.
  - A generated 180x180 mask texture on top (transparent inside, gold
    ring at r 84–88, dark opaque corners) turns the square viewport into
    a round dial. The clip uses `SIZE_SHRINK_CENTER` — without it the
    VBox stretched the clip to ~340 px wide and the dial rendered as an
    ellipse (seen in the first mech shot, fixed).
  - All marker math (`set_objective_uv`, `_process` marker/arrow block,
    initial marker positions) now uses `MINIMAP_CONTENT` instead of the
    hard-coded 180, so the objective diamond, player dot and facing
    arrow pan with the zoomed map.

### `scripts/mission_board.gd`
- **Root-cause fix — autowrap labels pin their wrap width:** the four
  autowrap labels in `refresh()` (title, title_bn, desc, desc_bn) now
  set `custom_minimum_size = Vector2(600, 0)` (card inner width is
  ~664). Their minimum height is then computed by wrapping at 600 px —
  sane (~408 px panel minimum) IMMEDIATELY, with no layout pass needed,
  so `_place_panel()` can never clamp the panel past 640. Mech probe
  board4 proved it: min `(648, 408)` right after populate, sync place
  → exactly `(720, 640)`. Panel minimum width is now 648 px (< 720).
- `_clear()`: `free()` at once instead of `queue_free()` — kills the
  transient double-content / 2592 px minimum-size spike (kept as
  hygiene; it was not the height driver).
- `refresh()`: change detection — rebuilds only when
  `active_idx|gold|done_n|progress|all_done` changes (was: rebuild on
  every mission-event call). It no longer calls `_place_panel()` (that
  call, right after the rebuild, was the clamp that locked in the
  inflated height).
- `open_board()`: placement is deferred (`_place_and_show`, with a
  retry loop capped at 5 that re-checks the size and keeps the panel
  hidden until it sticks on 720x640) — belt-and-braces on top of the
  root-cause pin, plus an `_open` guard so a fast open/close cannot
  re-show the panel.
- Current title + Bengali title: `AUTOWRAP_WORD_SMART` (long titles wrap
  instead of overflowing the card).
- Chip rows (`_chip_row`): `text_overrun_behavior =
  OVERRUN_TRIM_ELLIPSIS` — long titles end with "…" instead of a
  mid-word cut.
- Header done text shortened to `"%d/%d • সম্পন্ন"` (was `"%d/%d done •
  সম্পন্ন"`); header minimum width is now 638 px < 696 px inner width,
  so the panel can never clamp wider than 720. (The `clip_text` attempt
  on the header labels was reverted — it shrank them to 1 px wide.)

## 3. Verification

### Fast mechanics probe — `tests/probe_v080_mech.gd` (+ `.tscn`)
Log: `tests/probe_v080_mech.log`.
Run: `xvfb-run Godot --path . --resolution 1920x1080 --rendering-driver opengl3 res://tests/probe_v080_mech.tscn`
(no world build; HUD + real MissionBoard with synthetic long content).

Measured (design coords 1280x720, screenshots 1920x1080 = 1.5x):
- Banner with a 105-char title: rect `(160,488) 960x44` — was
  `(240,130) 1832x48` before the fix. Width capped, lower-centre. PASS
- Touch buttons: JUMP `(1156,496) 104x104`, SPRINT `(1032,540) 120x64`,
  INTERACT `(1128,416) 132x64` — all clear of the banner (gaps ≥ 8 px). PASS
- Minimap: clip 180x180 (`clip_contents`, `SHRINK_CENTER`), content
  360x360, markers at content centre. PASS
- Board root-cause experiments (runs 9–11):
  - board2 (sync place, unpinned): min `(632,2127)` → size
    `(720,2127)`; min settles to 408 after 1 frame but size stays 2127.
    Reproduces the real-game bug exactly.
  - board2 retry (`_place_and_show`, deferred): 2127 → `(720,640)`,
    visible, stable after 1 frame.
  - board3 (single deferred place, unpinned): `(720,640)` — a single
    deferred place works in the mech probe but did NOT work in the real
    game (run 4 still measured 2154), which is why the pin was needed.
  - board4 (autowrap labels pinned to 600 px min width): min
    `(648,408)` right after populate, sync place → exactly `(720,640)`.
    This is the fix that shipped.
- Screenshot `screenshots/v080_mech_hud.png` (viewed): round gold-ring
  minimap dial (2x zoom, streets/grid readable, red player marker
  centred); header `★ 250 gold • সোনা  16/100 • সম্পন্ন` fully visible;
  board bottom border at image y ~1019 (= 640 design px); chip rows end
  with "…"; glassy gold JUMP circle + SPRINT/INTERACT pills + PAUSE;
  long banner elided (`…`) behind the open board panel.

### Full in-game probe — `tests/probe_v080_hud.gd` (+ `.tscn`)
Log: `tests/probe_v080_hud.log`. Builds the real world once (Low, fast)
and checks: long banner rect/alpha, banner+dialogue deferral, quality
label stale case (save High / world forced Med → `Med 80%`, then real
High → `High 100%`), board open with real missions (panel exactly
720x640, chip ellipsis, titles fit), minimap navigation (player marker
centred, objective diamond at zoomed uv, distance label), buttons
in-game.
Shots: `screenshots/v080_banner_long.png`, `v080_banner_complete.png`,
`v080_banner_dialogue.png`, `v080_banner_after_dialogue.png`,
`v080_quality_med.png`, `v080_quality_high.png`,
`v080_board_open.png`, `v080_minimap.png`, `v080_buttons.png`.

Run history (each run = one full world build, ~235–343 s, plus tests):
- Run 3: banner + dialogue PASS; quality label FAIL (read `Low 80%`
  after forcing Med, `Med 80%` after real High) — probe read the label
  1.5 s after the change, but the FPS label refreshes every 0.5 s of
  accumulated delta, which is several WALL seconds in this VM under
  load, so the read caught the previous update. Probe timing, not the
  label code. Board FAIL `(720,2154)`.
- Run 4: quality label PASS with 12 s waits (`Med 80%`, `High 100%`);
  board still FAIL `(720,2154)` — the single deferred placement did not
  cure it. All else PASS. fails=1.
- Run 5: killed by a runtime restart mid-build (no log, no shots).
- Run 6: banner-after-dialogue FAIL (alpha 0.0 at the 1.5 s read — the
  banner fired later; visible firing in the later screenshots), quality
  High FAIL (`Med 80%` after 12 s — the label's refresh cadence is
  bursty: zero refreshes in a 12 s window under concurrent load), board
  FAIL `(720,2154)` (retry exhausted), minimap "diamond at zoomed uv"
  FAIL (the check compared against the probe's fake uv while the HUD
  `_process` had already overwritten the marker with the LIVE target uv
  — the probe's bug, not the minimap's). fails=5. The run-6 board
  screenshot shows the FPS label reading `High 100%` by then, proving
  the label code correct and the failures timing artifacts.
- Run 7: banner + dialogue PASS, then the process was SIGKILLed
  (exit 137, OOM under concurrent workers) before the quality section.
- **Run 8 (final, machine idle): DONE fails=1 — all checks PASS except
  one probe-timing caveat (see below).**
  - World built in 235 s, `world.quality=0`, `hud_gfx_quality=2`
    (stale-save setup reproduced).
  - Banner: rect `(160,488) 960x44`, alpha 1.0 — PASS x3.
  - Banner during dialogue: alpha 0.0, pending — PASS; after close:
    alpha 1.0, `★ Mission Complete!` — PASS (polling fix).
  - Quality label: after forcing Med → `FPS 7 • 0 km/h • Med 80%`
    (`world.quality=1`, viewport 0.8) — PASS x2; after real High →
    `FPS 7 • 0 km/h • High 100%` (`world.quality=2`, viewport 1.0) —
    PASS x2 (polling fix).
  - **Board: panel rect `(208,40) 720x640`, min `(648,435)`,
    header min `(608,41)` — PASS.** Bottom border verified by pixel
    scan: gold border rows at image y 67–1012 (design y ~45–675).
    Chip ellipsis PASS, current titles fit PASS.
  - Minimap: player marker centred `(90,90)` — PASS; objective diamond
    inside dial — PASS; distance label `Objective: 31 m` at spawn,
    `Objective: 1006 m` after the teleport — correct. The "diamond at
    zoomed uv" check FAILed only on read timing (see §4 caveat).

Screenshots viewed (run 8):
- `v080_board_open.png`: panel exactly 720x640 with a visible gold
  bottom border; header, current card (`Welcome to the City`, Bengali,
  descs, meta, target), NEXT x3, DONE (0) all inside; the FPS label
  reads `High 100%` behind the panel edge; round minimap dial; glassy
  JUMP/SPRINT/INTERACT.
- `v080_minimap.png`: round gold-ring dial, 2x zoom (streets/grid
  readable), red player marker centred, gold objective diamond
  left-of-centre (target is west of the player — correct), `FPS 7 •
  0 km/h • High 100%`, `Objective: 1006 m`, glassy buttons, banner
  `★ Mission Complete!` in the lower-centre clear of everything.
- `v080_buttons.png`: same HUD, banner clear of compass/minimap/
  tracker/buttons; JUMP circle + SPRINT/INTERACT pills glassy gold.
- `v080_quality_high.png`: `FPS 7 • 0 km/h • High 100%` clearly
  readable; Quality buttons with High highlighted. (A large world-space
  mission-beacon text `◆ Welcome to the Ci…` crosses the middle of the
  frame behind the FPS label — that is a Label3D beacon in the world,
  not the HUD; see §4.)

## 4. Still open / out of scope
- **Huge cut-off `Mission Complete!` float text** (`npc_dialogue.png`
  top edge): root cause is the Label3D in `scripts/mission_effects.gd:299`
  (`_float_text("Mission Complete!", GOLD, true)`, font 128,
  pixel_size 0.005, spawned ~6 m ahead of the player) — it fills the top
  of the screen and overlaps the compass. NOT in this worker's edit scope
  (`hud.gd` + `mission_board.gd` only). Needs a one-line fix in
  `mission_effects.gd` (smaller `pixel_size`, further spawn, or drop the
  big text since the HUD banner already announces it). The HUD banner
  side is fixed and verified; the Label3D side is untouched.
- **Mission-beacon world text**: `v080_quality_high.png` shows a large
  world-space `◆ Welcome to the City` beacon label crossing the frame
  (it runs behind the FPS label in that camera angle). It is a 3D world
  marker, not a HUD element, and not in this worker's scope. Flagged
  for the parent, not fixed.
- **Minimap "diamond at zoomed uv" check — probe timing caveat, not a
  minimap bug:** the HUD `_process` overwrites the objective marker
  from the LIVE target position on its own cadence, while the probe sets
  a manual uv. Run 6 read the marker at the LIVE uv
  `(174.4,218.8)` (proving the 2x zoom mapping `uv*360-6` for the live
  target); run 8 read it at the MANUAL uv `(195.6,210.0)` (proving the
  same mapping for the manual uv). In both runs the marker sat exactly
  at `uv * MINIMAP_CONTENT - 6` for the uv active at read time, the
  player marker stayed centred, the diamond stayed inside the dial,
  and the run-8 screenshot shows the diamond left-of-centre exactly
  where the live target (west of the player) belongs. The zoom math and
  navigation are verified; the single FAIL is which uv was active in
  the 1 s window before the read. A future probe should accept either
  uv, or wait for the `_process` overwrite before reading.
- **VM timing flakiness (probe design, not game code):** the FPS label
  refreshes every 0.5 s of accumulated engine delta, which is several
  WALL seconds (and bursty — zero refreshes in a 12 s window in run 6)
  in this VM under concurrent load. The full probe now POLLS the label
  (up to 20 s) and the banner alpha (up to 6 s) instead of single fixed
  reads. The label code itself reads live values (proven by run 4 and
  run 8).
- **Intermittent startup error in another worker's file** (observed in
  mech runs 6–8, not in runs 1–5 or 9–11): `SCRIPT ERROR: Invalid
  assignment of property or key 'scale' ... on a base object of type
  'Nil'` at `scripts/fullscreen_map.gd:217` (`_apply_transform`,
  `_map_rect` null). `fullscreen_map.gd` was being edited by another
  worker at the time (mtime 08:08 UTC). Not touched; does not block
  this probe (exit 0).
- Run 7 was SIGKILLed (exit 137) while other workers' probes ran
  concurrently — the VM's 6 GB is tight with several Godot processes.
  Run 8 on the idle machine completed cleanly.
- VM fps is ~1 (llvmpipe) — never phone fps. No APK. No zip/video built
  (per the Update 1 plan; the final worker owns those).
- Phone FPS / touch / sound on the real device remain unmeasured.
