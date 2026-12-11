# Phase notes — v0.9.0 Update 4: CAR INTEGRATION (car worker)

Date: 2026-12-10. Worker: car integration only. Do NOT edit `TEST_REPORT.md`
(this file is the record). The coordinator does final E2E / zip / video.

## 1. What was built

The 4 drivable cars from the finished car sim (`~/workspace/aaa-car-sim/`,
76 PASS / 0 FAIL, 19 per car) are integrated into the open world. Handover
guide followed: `~/workspace/aaa-car-sim/README_HANDOVER.md`.

### Files added (all under `~/workspace/aaa-open-world/`)
- `scripts/car_manager.gd` (class_name CarManager) — spawns the 4 cars on
  the NS city road x=0 near spawn (0,1050); parking spots (3.6,1024),
  (-3.6,1036), (3.6,1048 prime), (-3.6,1060); the garage-picked car takes
  the prime spot. Owns enter/exit (GET IN button / E key, C camera,
  F doors, G gear, Esc exit), the drive touch UI on its own CanvasLayer
  layer 6 (GAS/BRAKE/STEER L/R/GEAR/DOOR/HORN/CAMERA/EXIT + speed label),
  single-writer `set_drive_input()` for the test runner + touch buttons,
  the bridge collision deck, `repark()`, `is_setup()`,
  `enter_car_by_id()`. While driving it syncs the hidden player position
  to the car (streaming/minimap/missions follow) and calls
  `world.streamer.update_streaming()` directly (World._process gates
  streaming on `player.controls_enabled`).
- `scripts/car_data.gd`, `scripts/drive_car.gd` — copied verbatim from
  the sim, then patched (see §2).
- `assets/cars/` — goblin_fixed.glb, roma.glb, porsche.glb, jeep.glb +
  `.import` files + goblin_fixed_*.png textures + jeep_0.jpg/jeep_1.png
  (MD5s verified identical to the sim). Original `goblin.glb`
  deliberately NOT copied (imports at ~25 cm).
- `assets/sounds/` — all 8 OGGs + `.import` files (4 engine loops,
  start jingle, 3 horns).
- `tests/test_cars_world.gd` + `.tscn` (full world test), `tests/probe_bridge_aabb.gd/.tscn`,
  `tests/probe_bridge_deck.gd/.tscn`, `tests/probe_terrain_heights.gd/.tscn`,
  `tests/probe_bridge_drive.gd/.tscn` (bridge-only trace probe),
  `tests/run_cars_world.sh`, `tests/run_bridge_probe.sh`.

### Files changed
- `scripts/home.gd` — garage no longer "coming soon": subtitle now
  "All four cars are drivable — pick your ride, and it will be parked
  beside you when you start."; row note "• Drivable" (green);
  GARAGE_CARS rows gained a car-id 4th element; new `selected_car_id()`
  helper. (My edits survived the other worker's later home.gd edit —
  texture hint line.)
- `scripts/main.gd` — creates CarManager in `_ready`; `setup()` after
  world build with `home.selected_car_id()`; `repark()` on re-entry
  after quit-to-home; `resume_game()` keeps the player disabled while
  driving; `save_and_home()` / `quit_to_home()` / `_notification` exit
  the car before saving; welcome toast mentions the garage car parked
  beside spawn.
- `CREDITS.md` — car table merged (ollitei CC-BY Goblin; kulonee CC-BY
  Roma; kulonee Free Standard + NoAI Porsche; AqibGulzar_41 CC-BY Jeep)
  + Mixkit sounds table + missing-sounds section (tyre screech, long horn).

### Files NEVER touched (other worker's)
`mission_board.gd`, `mission_effects.gd`, `hud.gd` (minimap/board layout),
`vegetation.gd`, `water.gd`, `texture_quality.gd`, `day_night.gd`.
Changes needed there are recorded in §7 instead of edited.

## 2. Patches to the sim code (open-world copies only — the sim is untouched)

- `drive_car.gd`: added `driving` flag + `set_driving()`; parked cars
  take no input and hold brake 8000 (the sim version read WASD
  unconditionally — parked cars would have driven away while walking).
  Steering wheel torus shrunk (inner 0.14→0.11, outer 0.20→0.17, spokes
  0.34→0.30) — round 2 interior showed the wheel filling ~77° of the
  frame; now ~41°, road visible through it.
- `car_data.gd`: `wheel_pos.z` +0.20 m per car (goblin 0.15→0.35, roma
  0.10→0.30, porsche 0.15→0.35, jeep 0.00→0.20) so the interior camera
  sees road through the wheel.
- `drive_car.gd` (round 4): centre of mass now at the AXLE MIDPOINT,
  not the body centre — see §5 (the Jeep bridge-veeer root cause).
- `drive_car.gd` (round 4): interior camera pitch -0.12 → -0.03 rad.
- `car_data.gd` (round 4): `cam_interior` raised/moved back for roma
  (y 1.05→1.10), porsche (y 1.12→1.18, z -0.10→-0.18), jeep
  (y 1.38→1.44, z -0.25→-0.30); goblin unchanged (already good).
- `car_manager.gd` (round 4): `BRIDGE_DECK_WIDTH` 7.0 → 9.0 m
  (safety margin — see §5).

## 3. Per-car facts (from the sim agent — followed exactly)

- V12 Goblin 205 km/h, Ferrari Roma 180, Porsche 911 169, Off-Road Jeep
  129. All drive +Z; wheel nodes sit at suspension top, +0.30 rest
  length. Positive engine_force drives toward +Z. Brake never reverses
  — real D/R/N gears.
- NO car has separate door/steering meshes — doors (hinged panels ±70°)
  and turning steering wheel are procedural in `drive_car.gd`.
- Porsche wheels MERGED (one Tire + one Rims mesh) — hidden, procedural
  wheels fitted.
- Jeep front was backwards (spare tyre on +Z end) — `visual_yaw: PI`,
  wheels/pivots flipped, spin sign −1.0.
- Sounds are OGG: engine_goblin/roma/porsche/jeep.ogg, horn_classic/
  double/single.ogg, start.ogg. **Tyre screech is STILL MISSING — do
  NOT claim it exists** (no free Mixkit version; needs a Freesound login).
- Physics (proven): rest_length 0.30, travel 0.35, stiffness 200,
  max_force 22000, damping_compression 2.5, damping_relaxation 3.5,
  friction slip 2.2, roll influence 0.08. Body-level API only.

## 4. Test rounds (full world test: `tests/car_test_world_log.txt`)

109 checks per run: world 5 + 4 cars × 25 + bridge 3 (+ touch_ui checks).

- **Round 1 — 70 PASS / 31 FAIL.** Root cause: the hidden player
  capsule (layer 1) parked at the car origin inside the car's collision
  box + re-synced every frame — the engine fought the capsule
  (goblin/roma/porsche crept ~1 m/s), the jeep catapulted 242 m. Also
  the drive GAS button overlapped the HUD JUMP button.
- **Round 2 — 107 PASS / 2 FAIL.** Fixed: ghost player while driving
  (collision layer+mask 0, velocity zeroed on enter, restored on exit)
  and drive UI hides the walk touch buttons via `hud.set_touch_ui(false)`
  on enter / restores on exit (HUD's own API, no hud.gd edit). All 4
  cars drove properly: goblin 48.5 m/s (175 km/h) in 4 s, roma 42.6,
  porsche 40.0, jeep 28.9; steer/brake/reverse/handbrake/doors/cameras/
  horn/exit all PASS. The 2 fails were bridge only: the jeep teleported
  to rx+75 at TERRAIN height (3.8 m below the ramp surface) so it drove
  under the deck through the river (screenshot confirmed: jeep on the
  sandy riverbed, zone "Sea").
- **Round 3 — 107 PASS / 2 FAIL.** Bridge test fixed to start east of
  the ramp on the ground (rx+130), drive 12 s. Jeep crossed to
  min_x=−1742 (west deck end −1770.9) but fell off the west half:
  dy −11.62..+6.02. Interior wheel fix verified in screenshot (wheel
  now sensible size, dash + road visible through it). A bridge-only
  trace probe then proved the car tracked the deck with dy≈0.00 until
  the deck-end joints, then launched off both crests (dy +5.05 east at
  t≈4.25 s, +4.48 west at t≈10.25 s) — caused by the +1.5 m box
  extensions forming lips at slope-change joints. Fix applied:
  exact-length boxes, then a smoothed deck (see §5).
- **Round 4 (first full run after cosine smoothing) — 106 PASS / 3 FAIL.**
  All 3 fails were the bridge: min_x=−1705.2, dy −12.37..+2.35, lowest
  y above riverbed 0.02 m. The jeep fell in the river and ended at
  (−1669.17, 4.24, 1141.31), facing south in the screenshot. No trace
  existed in that run — cause unknown at the time.
- **Round 4b — 109 PASS / 0 FAIL** (`tests/car_test_world_log_round4.txt`,
  screenshots `screenshots/round4_final/`, wall 672 s). Bridge crossed
  cleanly: trace yaw −1.57 throughout, z 1200.00→1200.22, dy max +2.85
  (brief crest air), lowest y above riverbed 9.95 m, exited at
  (−1813.44, 6.67, 1203.02).
- **Round 6 (confirmation re-run) — 106 PASS / 3 FAIL**, with the
  bridge numbers BYTE-IDENTICAL to round 4 (min_x=−1705.2, dy
  −12.37..+2.35, river 0.02 m) — and this time the trace (added after
  round 4) caught it: see §5. Log preserved as
  `tests/car_test_world_log_round6_bridgefail.txt`.
- **Final verification run (after the §5 CoM + deck-width fixes and the
  §6 interior fix) — PENDING at time of writing; result appended below.**

### Round 4b per-car results (109/109 run — the numbers)
| car | drive 4 s | top speed | wheel spin | pitch idle→drive | road dy | steer L/R | brake | reverse | handbrake | door |
|---|---|---|---|---|---|---|---|---|---|---|
| Goblin | 48.5 m/s, 116.9 m | 48.5 / 62.0 | −313.8 rad | 0.75→1.76 | −0.03..0.02 | +0.84 / −0.97 | 0.28 m/s | −8.04, R | 13.7→0.3 | 1.15→0.00 |
| Roma | 42.6 m/s, 102.6 m | 42.6 / 55.0 | +291.2 rad | 0.91→1.75 | −0.01..−0.01 | +0.92 / −0.93 | −0.41 m/s | −7.99, R | 11.3→0.3 | 1.15→0.00 |
| Porsche | 40.0 m/s, 96.6 m | 40.0 / 52.0 | +217.9 rad | 0.87→1.74 | −0.01..−0.01 | +0.99 / −1.00 | −0.47 m/s | −8.10, R | 10.2→0.2 | 1.15→0.00 |
| Jeep | 29.4 m/s, 69.2 m | 29.4 / 36.0 | −137.4 rad | 0.78→1.80 | −0.04..−0.02 | +0.97 / −0.74 | −0.00 m/s | −7.97, R | 6.8→0.1 | 1.15→0.00 |

All 4 cars also PASS: enter, engine_started, touch_ui_hidden/restored,
camera_chase/hood/interior/orbit, horn_on/off, exit, parked_grounded
(goblin y=11.58/ground 11.62, roma 11.61/11.63, porsche 11.71/11.72,
jeep 11.85/11.87). Garage pick (Porsche 911) verified parked at the
prime spot (3.60, 11.71, 1048.00).

## 5. The bridge — measurements, the deck, and the Jeep veer

### Measured (not guessed)
- Bridge GLB AABB (local): pos (−6.41, −8.17, −27.69), size
  (12.82, 16.33, 55.39). Props `_merge_glb` scales by 130/55.39 =
  2.3469, base (local −8.167) at placement y = riverbed + 1.0. Deck
  profile from mesh centreline max-y per Z bin: ends local +0.14 avg,
  centre −4.4. Scaled: deck ends place_y+19.50, centre place_y+8.90.
- Terrain heights probed 2026-12-10 (Terrain3D data only): spawn
  11.74; parking spots 11.62–11.87; road south x=0 stays 11.3–12.3;
  river centre (−1711,1200) riverbed −3.61; east bank (−1640,1200)
  11.42; west bank (−1780,1200) 7.46. river_x formula (same as
  ZoneLogic/props): −1900 + 500·sin(z/1400) + 250·sin(z/520+1.7); at
  z=1200, rx ≈ −1712.5, place_y = −2.61, deck ends 16.89, deck centre
  6.29.
- **Bridge deck ends float 5.5 m (east) / 9.2 m (west) above the
  banks** — the visual bridge hangs in the air (confirmed in
  `screenshots/bridge.png`). CarManager builds an invisible collision
  deck (StaticBody3D "BridgeDeck", layer 1) following the measured sag
  + approach ramps from bank ground to deck ends. Lowering the bridge /
  raising the banks is a props-side fix for the other worker — NOT done
  here.

### Deck construction history
- v1: 8 sloped boxes + 2 ramps with +1.5 m length extension → lips at
  joints launched the car (probe dy +5.05 east, +4.48 west).
- v2: exact-length boxes → car crossed fully but still caught air over
  the 20°+ crests (dy +4.16).
- v3: Catmull-Rom smoothed curve → **overshot at the crests**: a
  31° bump east and a 51° wall west that stopped the Goblin dead
  (probe: goblin speed 0 at x=−1756.4 against the west bump); the
  Jeep veered left off the ramp (yaw −1.57 → +2.2, fell in the river).
  The Goblin on the same CR deck tracked perfectly straight
  (yaw −1.57 throughout) — proving the veer was car + deck shape, not
  the deck alone.
- v4 (current): **cosine interpolation** through the measured points
  (h(t) = h1 + (h2−h1)·(0.5−0.5·cos(πt)) per span — C1-smooth, zero
  slope at each control point, h NEVER leaves the span, so it cannot
  overshoot). Sampled every ~5 m, ~40 boxes/side, exact length. The
  standalone probe crossed cleanly: jeep rx+130 → −1814.7, yaw −1.57,
  z drift 0.85 m, dy −0.59..+3.72 (brief crest air at ~90 km/h — a
  real car flies over a 10 m hump bridge at that speed too).

### The Jeep veer — root cause found in round 6
The round-6 trace (steer 0.00, gear D throughout) shows the Jeep
drifting sideways from t≈3.25 s (x≈−1635, on the east ramp, 26 m/s):
yaw −1.57 → −1.54 → −1.65 → −1.83 → −2.20 → −2.72 by t=6.50 s, z
1200.00 → 1201.78 → then off the north edge (z 1194.29 at t=6.25),
falling into the river (y −3.59) and driving north along the riverbed
to (−1667.4, 4.25, 1143.21). The start state was byte-identical to the
passing round-4b run (pos (−1582.485, 11.31, 1200.00), yaw −1.57,
gear D, steer 0.00) — the veer is a marginally-stable behaviour, not a
scripting error: it grows from a tiny initial drift in 2 of 3 runs and
recovers in 1.

Root cause: **the Jeep's centre of mass is almost over its rear
axle.** The sim set CoM = (0, 0.25, 0) for every car, which is fine
when the axles are symmetric around the origin — front axle load:
goblin 52%, roma 51%, porsche 52% — but the Jeep's flipped wheels put
its axles at +1.91 / −0.26, so z=0 leaves **12% of the weight on the
front wheels and 88% on the rear**. No front grip: on the bridge ramp
(upslope + full throttle unloads the front further) the Jeep cannot
hold a straight line. The Goblin (balanced) never drifts on the same
deck. The sim never caught it because its test track was flat.

Fix (round 4, `drive_car.gd` `build_car`): CoM z = axle midpoint
(FL.z + BL.z) / 2 for every car — goblin −0.06, roma −0.04, porsche
−0.07 (unchanged in practice), jeep +0.83 (50/50). The sim itself is
NOT modified (not my folder); the fix lives in the open-world copy.
Safety net (`car_manager.gd`): `BRIDGE_DECK_WIDTH` 7.0 → 9.0 m — a
1 m invisible margin each side of the ~7 m visual planks, so a
residual drift cannot tip the car off the edge. The bridge test's
`bridge_on_deck` check allows dy −2.5..+4.5 (measured against the
linear 5-point profile while the collision surface is the cosine
curve: the curve sits up to ~1 m off the chord on the ramps, and the
car catches brief air over the crests at ~90 km/h — max +3.72 in the
probe, +2.85 in round 4b).

## 6. Screenshots (viewed by eye)

Round 4b set in `screenshots/round4_final/` (14 shots; the live
`screenshots/u4_*.png` are overwritten by later runs):
- `u4_<car>_parked/driving/interior` × 4 + `u4_goblin_door_open` +
  `u4_bridge_drive` (+ `u4_bridge_drive2`).
- Viewed: goblin parked (good, on road, garage toast visible), goblin
  driving at 178 km/h (good), goblin interior round 3 (fixed — wheel
  sensible size, dash + road visible), porsche driving 147 km/h (good —
  centred on the road, trees/houses both sides), bridge round 4b (jeep
  centred on the deck planks, driving west, 78 km/h), bridge round 6
  FAIL (`u4_bridge_drive_FAIL_run6.png` — jeep on the deck but already
  turned; the trace is the real evidence there).
- Interiors round 4b: goblin GOOD (road + houses through/above the
  wheel); roma DECENT (road visible through the wheel and below the
  dash); porsche POOR (wheel + black dash fill the frame, road a slit —
  the roof/headliner fills the top); jeep POOR (giant wheel + tan seat,
  road a slit at the top). Fix applied (round 4): interior pitch
  −0.12 → −0.03 rad and cam_interior raised/moved back for roma/
  porsche/jeep (goblin unchanged). Final-run verification (§8): roma
  GOOD, jeep MUCH BETTER (road/houses/trees clearly visible), porsche
  BETTER but still weakest (road visible through the wheel and at the
  bottom, roof still fills the top ~40% — polish item).
- `u4_goblin_door_open.png` does NOT show the door: the chase camera
  (8.5 m behind the car) ends up inside a house wall next to where the
  car stopped, so the wall fills the frame. The door itself is verified
  by the log (door_open PASS angle=1.15, door_close PASS angle=0.00),
  not by that shot. The chase camera has no collision avoidance — a
  known camera quirk, not a car bug.
- Compass note (for the other worker, hud.gd — NOT edited): while
  driving, the HUD compass shows the ghost player's stale yaw, not the
  car's heading (it read ~174–183° "S" while the trace proves the car
  faced west, yaw −1.57). Cosmetic only.

## 7. Open items / notes for the coordinator and the other worker

- **Tyre screech / brake squeal missing** (no free Mixkit version;
  needs a Freesound login) — do not claim it exists.
- **Bridge deck ends float above the banks** (visual bridge placement,
  props-side): invisible ramps make it crossable, but the climb is
  visibly onto a floating bridge — flag for the other worker/coordinator.
- **VM fps ~1 (llvmpipe) is NOT phone fps; no APK; phone FPS/touch/
  sound unmeasured** — test on the Infinix HOT 40 with FPS Booster ON +
  Low first.
- While driving, chunk streaming is driven by CarManager calling
  `world.streamer.update_streaming()` (World._process gates on
  `player.controls_enabled`) — works, noted here.
- NPCs are layer-1 CharacterBodies; a driven car can collide with them
  (gameplay, untested — no NPC was on the bridge in the traced runs).
- Drive UI hides walk touch buttons via `hud.set_touch_ui(false)` while
  driving; restored on exit (verified by `touch_ui_hidden` /
  `touch_ui_restored` checks).
- Garage pick test used Porsche 911 (set `home.selected_car` before
  play; verified parked at prime spot (3.6, 11.71, 1048.0)).
- Godot run lock: `mkdir ~/workspace/aaa-open-world/.godot_run_lock`
  (atomic) before ANY Godot run; `rmdir` when done. Never delete
  another worker's lock. The other worker held it for long stretches
  (e.g. 930 s wait on 2026-12-10 ~17:00 UTC). `/tmp/godot_bin`
  vanished 2026-12-10 ~15:14 UTC; fallback binary (identical size
  146,414,384 bytes): `/home/hatch/workspace/go-dot-game/tools/
  Godot_v4.7.2-stable_linux.x86_64` — executed read-only; the
  go-dot-game project itself untouched. Runner scripts use `$GODOT_BIN`
  with that fallback. Launch detached via `setsid` (plain nohup died
  with session cleanup once). `pgrep -f "run_cars_world.sh"` matches
  the waiting shell's own command line — use `pgrep -f
  "[r]un_cars_world.sh"`.
- `--check-only` single-script mode reports false "Could not find type
  DriveCar/CarManager" errors (global class cache not loaded in
  isolation) — not real errors; full project runs parse fine.

## 8. Final verification run (after CoM + deck-width + interior fixes)

**109 PASS / 0 FAIL** — `tests/car_test_world_log_final.txt`,
screenshots `screenshots/round_final/` (15 shots), wall 692 s, run
started 2026-12-10T17:28:56 UTC. Godot exit 0.

Bridge (jeep, trace): yaw EXACTLY −1.57 at every 0.25 s sample (no
wobble at all, vs ±0.06 in round 4b and the −2.72 veer in round 6);
z drift 1200.00 → 1200.12 (0.12 m, vs 0.7–0.85 m before the CoM fix);
dy 0.00 almost everywhere, max +2.60 at the east crest, min −0.01
(the car is glued to the deck); crossed to min_x=−1844.7 (past the
west ramp end −1827.5, onto the far bank, still driving at 29.1 m/s).
`bridge_crossed` PASS, `bridge_on_deck` PASS (dy −0.08..+2.96),
`bridge_never_in_river` PASS (lowest y above riverbed 8.99 m).

The CoM fix also restored the Jeep's general handling (it was broken
everywhere, the bridge just exposed it): drive_forward 35.9 m/s
(129 km/h — exactly its top speed; was 29.4 m/s / 106 km/h, 69.2 m in
round 4b; now 105.5 m), steer_left dyaw +1.90 (was +0.97),
steer_right −2.38 (was −0.74), handbrake before 15.2 m/s (was 6.8),
engine pitch idle 0.94 → 2.00 (was 0.78→1.80). The other three cars
are byte-identical to round 4b (goblin 48.5, roma 42.6, porsche 40.0
m/s), confirming the CoM change only affected the Jeep, as designed.

Interiors (final-run screenshots, viewed): goblin good (unchanged);
roma GOOD (road clearly visible through the wheel and below the dash);
jeep MUCH BETTER (road, houses and trees visible through the
windscreen and wheel at 130 km/h; tan seat no longer dominates);
porsche BETTER but still the weakest — the wheel is smaller and the
road is visible through it and at the bottom, but the roof still fills
the top ~40% of the frame. Acceptable for driving, flagged as a polish
item (a further camera raise / move forward would help).

Bridge screenshot (`u4_bridge_drive.png`, final run): jeep centred on
the deck planks driving west at 65 km/h, suspension cables visible,
water both sides — clean crossing.

Test history summary: round 1 70/101 → round 2 107/109 → round 3
107/109 → round 4 106/109 (bridge veer) → round 4b 109/109 → round 6
106/109 (same veer, traced to the Jeep CoM) → final 109/109.
