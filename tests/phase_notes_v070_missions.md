# Phase notes — v0.7.0 MISSIONS (100 missions, data-driven)
Worker W2. Files owned: `scripts/missions.gd` (extended), `scripts/missions_data.gd` (new),
`scripts/mission_board.gd` (new), `tests/mission_sample_runner.gd` + `.tscn` (new),
`tests/probe_height.gd` (new, analytic height validator).
Log: `tests/e2e_v070_missions.log`. Console mirror: `tests/m070_run3_console.log` / `tests/m070_run4_console.log`.

## 1. Template design (data-driven, not 100 hand-written stories)
`MissionsData.build_generated()` (static, deterministic — no `randf`, so ids/titles
are identical every run and saves stay stable) builds 94 missions, idx 6–99,
from 6 templates × 10 NPCs × 5 zones:

| Template | Count | Flow (completion condition) | Reward |
|---|---|---|---|
| talk | 16 | Talk to the NPC (INTERACT within 4.5 m XZ) | 10 gold |
| deliver | 16 | Pick up parcel from NPC A, deliver to NPC B | 40 gold |
| collect | 16 | Walk over 3 glowing orbs near a zone anchor (XZ < 3 m) | 30 gold |
| reach | 16 | Walk within the landmark radius (XZ, 25–40 m) | 15 gold |
| visit2 | 15 | Visit landmark 1, then landmark 2 (XZ < 15 m each) | 25 gold |
| help | 15 | Talk to NPC, then reach the zone landmark (2 steps) | 35 gold |

- Template cycles every 6 missions; zone cycles every 6-mission block; NPCs and
  landmarks rotate with coprime steps so neighbours differ.
- Talk flavours (5, EN+BN): say hello / ask about the road / hear a story /
  ask about the weather / check in. Help tasks (4, EN+BN): fetch fresh water /
  find the lost basket / carry the heavy bag / check the old path.
- Collect items per zone (orb colour matches): City Coin (gold), Village Wheat
  (yellow), Jungle Herb (green), Mountain Crystal (white-blue), Coast Shell (pink).
  Orbs scatter around the zone anchor (+14,+10 / −16,+8 / +8,−18).
- Landmarks: 4 per zone, all on verified dry land (NPC spots, herb spots, peak /
  lighthouse / beach from the v0.6.0 E2E run). Every generated target position
  is validated against `world.ground_height() > 0.5` by the sample runner.
- Every mission dict: `id` (`gen_06`…`gen_99`), `idx`, `title`/`title_bn`,
  `desc`/`desc_bn`, `type`, `npc`/`npc2`, `pos`/`pos2`, `count`, `radius`,
  `zone`/`zone_bn`, `reward_gold`, `reward_text`, `target_text`, `generated=true`.
- Distribution (validated): per-zone City 22 / Village 18 / Jungle 18 /
  Mountain 18 / Coast 18; per-type talk 16 / deliver 16 / collect 16 /
  reach 16 / visit2 15 / help 15.

## 2. How the 100 fit together (missions.gd)
- The 6 original DEFS are UNTOUCHED (same ids, order, flow, strings, toasts).
  `ALL_DEFS = DEFS + GEN_DEFS`; `completed` grows to 100 bools; the HUD
  "all done" text is now "100/100" and prints say "(n/100)".
- Sequential unlock: after the original 6, generated missions activate one at
  a time (`_activate(active_idx + 1)`). The board always shows the current
  mission + the next 3 + all completed.
- Reused systems (nothing rewritten): HUD tracker + gold beacon + minimap
  diamond + XZ distance (the v0.3 lesson), `mission_effects.gd` accept /
  progress / complete bursts + chimes (called from the same hooks), and the
  save via `save_state()` / `load_state()` (new keys only: `gold`,
  `gen_a_done`, `gen_b_done`, `gen_collected`, `gen_taken`).
- New runtime state: `gold` (total earned), `gen_a_done`/`gen_b_done`
  (two-step flags for visit2/help), `gen_collected` + `_gen_collect` (orb
  nodes for the active generated collect mission — same visuals as the
  jungle herbs, tinted per zone item). `_activate` resets gen state on the
  normal path and skips the reset on the silent load path; `load_state`
  rebuilds collect orbs with the saved taken flags. A finished deliver
  mission drops the parcel so the next deliver starts empty-handed.
- Board helpers on Missions: `mission_count()`, `mission_def_at(i)`,
  `mission_state(i)` (0 locked / 1 active / 2 done), `mission_progress_text(i)`.

## 3. Mission board UI (scripts/mission_board.gd)
- Created in code, instanced from `missions.gd` `setup()` and added as a child
  of the HUD CanvasLayer. `hud.gd` / `home.gd` / `main.gd` NOT touched.
- Open button "★ Missions • মিশন" top-left below the tracker (16,210).
  Panel 720×640, gold border, dark bg. Header: MISSIONS • মিশন + gold total +
  "n/100 done" + Close button. Current mission card (gold border): title EN+BN,
  desc EN+BN (wrapped), type chip (coloured ●), zone, progress, reward, target.
  Next 3 (dimmed rows). DONE list (scrollable, newest first, ✓ rows).
- Opens with the button, the Close button, or the M key; opening closes any
  open dialogue first and shows the mouse; closing restores captured look (PC).
- Placement (v0.3 lesson): explicit viewport math in `_place_panel()`,
  re-placed on every open. Right edge stops at the HUD's top-right column
  (viewport_width − 352) so the minimap is never covered; bottom-right touch
  buttons are clear (panel right edge < 1127 in 1280 space). It DOES cover
  part of the mission tracker + compass while open — a menu overlay; the board
  shows the same info. When closed, nothing is visible and nothing intercepts
  input (root mouse_filter IGNORE).
- Original missions have no `desc`/`zone`/`reward_text`/`target_text` keys in
  DEFS, so the board fills them from its own `ORIG_INFO` table (`_disp()`) —
  DEFS stays untouched.

## 4. Bugs found by the sample runner (and fixed)
1. **Board panel half off-screen (run 1).** `PRESET_CENTER` + `position` on a
   fresh Control computed anchors from a zero size → panel at (−390,−320),
   cut off top-left. Fixed with explicit viewport math (`_place_panel()`).
2. **Board crashed on original missions (run 1).** `refresh()` read
   `d["desc"]` / `d["reward_text"]` which the original 6 DEFS lack →
   `SCRIPT ERROR: Invalid access…` on every activation (missions still
   completed; the board just rendered empty). Fixed with `ORIG_INFO` + `_disp()`.
3. **3 landmarks in water (run 1: 12 missions).** Banana Grove (−2200,−900)
   sits in the jungle lake (ground −2.34); Fishing Spot (−1900,2700) and
   South Pier (−1500,3200) are in the sea (−1.87 / −4.43). Replaced with
   Deep Jungle (−2900,−1500, verified herb spot), Fishing Spot (−1750,2700),
   West Beach (−1900,2950). Run 2: West Beach STILL water (−3.13) — the sea
   reaches further west than guessed. Moved to (−1650,2950), 100 m east of
   the verified-dry lighthouse, inland direction. (Run 3 validates.)
4. **"Collect 3 Wheats"** — plural built as item+"s". Fixed with a plural
   field per item (Wheat → Wheat).
5. **visit2 titles too long** ("Tour the Mountain: Mountain Peak & Mountain
   Base" overflowed the HUD tracker). Shortened to "Tour: …" (zone is in the
   meta row anyway).
6. **Run 2 was killed by a VM/runtime restart** during the board test
   (after `mission_complete.png`, before the summary). The in-game log file
   was 0 bytes — Godot buffers `FileAccess` writes and the kill lost them.
   Fixed: `_logf.flush()` after every line, and the runner's stdout is now
   mirrored to `tests/m070_run3_console.log` (inside the project, survives
   restarts). Run-2 evidence below is from the console greps taken before
   the restart, plus the surviving screenshots.

## 5. Sample results
### Run 1 (before fixes) — `tests/e2e_v070_missions.log` (overwritten by run 2)
43 PASS / 1 FAIL. The FAIL was the 12 water targets. Everything else passed:
original 6 E2E, gen 06–15 in sequence, 4 jump-plays, save/load incl.
mid-collect, board geometry (with the off-screen panel). Screenshots viewed:
board was cut off (bug 1), `mission_complete.png` showed the "★ Mission
Complete!" banner + confetti + tracker + Missions button correctly.
### Run 2 (after fixes 1, 2, 4, 5; before fix 3-final) — killed by restart
Console greps before the restart: validation bad=3 (only West Beach);
0 SCRIPT ERRORs; original 6 all PASS; board opens/closes on mission 0 PASS;
gen 06–15 all PASS; jump-plays gen 20 (Jungle collect), gen 27 (Mountain
reach), gen 31 (Coast deliver), gen 22 (Jungle visit2) all PASS; save/load
all PASS (100 entries, gold 360, restore active/gold, mid-collect 1 orb
picked / 1 hidden after load / completes after load). Screenshots viewed:
`mission_board_start.png` — board renders beautifully (see §6); the
geometry PASS/FAIL lines and `mission_board_done.png` were lost with the
restart. `mission_board_done.png` on disk is STALE (run 1).
### Run 3 (after all fixes) — OOM-KILLED during apply_quality
The world build took 302 s (three Godot processes at once) and the runner's
300 s build-wait timed out (it continued anyway); the process was then
OOM-killed by the Linux OOM killer (`oomKills: 1`) while stuck in
`apply_quality(1)` — three parallel workers had exhausted the 8 GB VM.
The in-game log survived this time (3 lines, thanks to `flush()`), but no
validation ran. Lesson: never run the full runner while other workers run
Godot; the VM cannot hold 3 world builds at once.
### Run 4 (after all fixes) — KILLED BY ME to protect another worker
Launched when 6.1 GB was free; mid-build the other worker's process
ballooned to 54% mem and available memory fell to 216 MB. I killed my own
run (SIGTERM) rather than let the OOM killer take the other worker's
process. No validation ran.
### Height probe (analytic, calibrated) — PASS, West Beach validated
`tests/probe_height.gd` (`Godot --headless --path . --script ...`) evaluates
the generator's own `height_at()` (verbatim copy, same FastNoiseLite
seeds/frequencies/octaves + ZoneLogic masks) with NO world build (~100 MB).
Calibration vs in-game `ground_height()` measured in runs 1–2: city plaza
12.0 vs 12.0, village 14.01 vs 14.0, jungle 24.27 vs 24.3, beach 1.75 vs
1.8, lighthouse 0.76 vs 1.0, old West Beach −3.13 vs −3.125, old South Pier
−4.43 vs −4.434, old Banana Grove −2.35 vs −2.344, old Fishing Spot −1.87
vs −1.865 — max diff 0.25 m. Result: **new West Beach (−1650,2950) =
3.8 m, dry** (3.3 m above the 0.5 threshold, 13× the max calibration
error); **all 125 generated targets pass, bad=0**, worst 0.76 m at gen_34
(the Lighthouse itself, dry in-game too). This closes the last data
question. A standalone Terrain3D probe was tried first and ABANDONED —
`get_height()` returned NaN outside a full world build (regions never
load without the game running); the analytic probe above is the valid one.
### What is still NOT re-run end-to-end after the final fix
No single clean full-run log exists on disk: run 1's log was overwritten
by run 2's truncation, run 2's log was lost in a runtime restart (0 bytes —
fixed since with `flush()` + console mirror), run 3 OOM-killed, run 4
self-killed. What the evidence DOES cover, across runs 1+2 + probe:
every mission play (6 original + 10 sequential + 4 jump-played), save/load
incl. mid-collect, board geometry + screenshots, 0 script errors in run 2,
and all 125 targets dry (probe). To get one clean log when the machine is
quiet, re-run: `xvfb-run -a -s "-screen 0 1920x1080x24" <Godot> --path
~/workspace/aaa-open-world --resolution 1920x1080 --rendering-driver
opengl3 res://tests/mission_sample_runner.tscn` — do NOT run it while
other workers run Godot (8 GB VM, OOM). The run-2 board screenshots are
backed up in `screenshots/run2_keep/` (run 3/4 never reached a screenshot,
so the on-disk shots ARE the run-2 ones).

## 6. Honest assessment of the mission UI (from viewed screenshots)
- `mission_board_start.png` (run 2, mission 0): genuinely good — clean dark
  panel, gold border, readable EN+BN everywhere, current card with type/zone/
  progress/reward/target, next 3, empty-done state with a friendly line.
  Minimap, Pause, Quality row, INTERACT/JUMP/SPRINT and the Missions button
  are all fully visible; the panel covers part of the tracker + compass
  while open (documented trade-off, §3).
- `mission_complete.png` (run 1): "★ Mission Complete!" banner + green
  confetti render well; the shot happened on a snowy peak so the world
  behind is mostly white fog — the burst itself is hard to judge there.
- Weak spots, honestly:
  - Long generated titles (esp. visit2/help) still make the HUD tracker
    panel very wide; shortened once already, could shorten more.
  - The board's done-list rows clip long titles at the panel edge
    (clip_text) instead of wrapping — readable, but not pretty for the
    longest titles.
  - The panel covers the tracker/compass while open (by design, §3) — on a
    phone the 720×640 panel in a 1280×720 logical space leaves little world
    visible around it; acceptable for a menu, but it is a big overlay.
  - Gold has no spend use yet — it is only a total. A shop/sink is a
    future round, not this phase.
  - The board has no per-mission distance display (static target text
    only); the HUD tracker + beacon already cover distance live.
  - Not verified on a real phone: touch scrolling of the done list,
    M-key (no M key on Android — the button is the way in), and board
    legibility at phone DPI are all unmeasured. VM fps = 1, as usual.

## 7. What is still weak / not done
- Only 20 missions were played end-to-end (6 original + 10 sequential +
  4 jump-played). The other 74 generated missions are validated statically
  (ids/text/types/zones/NPCs/ground-height) but NOT played — they share the
  same 6 code paths, so the risk is in data (a bad landmark/NPC pair), and
  the validator covers exactly that. A full 100-mission playthrough would
  take ~1–2 h of VM time and was not run.
- No single clean full-run log on disk (see §5 run 3/4). The evidence is
  spread across run 1's log (read into the worker's context, 43 PASS/1 FAIL),
  run 2's console greps + viewed screenshots, and the calibrated height
  probe. One quiet-machine re-run of the sample runner closes this gap.
- The board panel renders TALLER than its designed 640 (it fills the screen
  height in both viewed screenshots — top at y=40 logical, bottom past the
  viewport edge) despite `_place_panel()` setting size 720×640. Cause not
  yet root-caused (likely minimum-size enforcement on the PanelContainer);
  it looks good and violates nothing (minimap/buttons clear), but the
  designed rect is not what renders — worth one look by whoever owns the
  UI next.
- No APK / phone test (same as the rest of v0.7.0 — another worker owns the build).
- `TEST_REPORT.md` NOT updated (owned by the final verifier) and the project
  zip NOT rebuilt (owned by the coordinator).
