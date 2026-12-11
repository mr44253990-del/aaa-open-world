# Real Loading Screen + Picture Settings — v1.0.0 Final, Worker 5

The LAST build worker. The user's most specific requirement: the old
loading was fake — the whole game loaded first and the loading screen
was just shown on top, crushing the phone. The new loading is real:
at boot only the loading UI exists, and on PLAY the world streams in
in stages with a live progress bar and stage text.

Probe: `tests/probe_loading.gd` + `tests/probe_loading.tscn` (run 4:
**48 PASS / 0 FAIL**, `tests/probe_loading.log`,
`tests/probe_loading_stdout4.log`). Screenshots:
`screenshots/loading_full.png` (loading screen mid-build, inspected
by eye), `screenshots/loading_play.png` (in-game after the staged
load, inspected by eye). Backup of the pre-change files:
`~/workspace/aaa-open-world-backup-main-v100final/` (main.gd,
main.tscn, home.gd, world.gd, props.gd, hud.gd). TEST_REPORT.md was
NOT touched, per the brief — this file is the full Worker 5 section.

## 1. Boot flow — before / after

### Before

`scenes/main.tscn` already instantiated an *empty* World node at boot
(the world was only built in `Main._on_play_requested`), so boot was
lighter than the user feared — but nothing PROVED it, and the load
itself was monolithic: `World.build()` ran each stage as one
synchronous block (props GLB merge alone ~10.8 s on the VM) with only
a single awaited frame between stages, so the loading screen froze
solid mid-stage. The loading view was a small 700×340 card floating
over the menu backdrop, and `Main._built` flipped to true the moment
`world.build()` returned — while cars + day/night were still loading
silently afterwards (the bar sat at 100% / "Ready" during real work).
There was also no sound UI anywhere, and settings rows were plain
text (OptionButtons / thin sliders).

### After

- **Boot is light and proven.** `Main._ready` prints a `BOOT:` line
  (`world children=0 built=false terrain_data=<null>
  terrain_nodes=0 ms=125` in probe run 4) and the probe asserts the
  same counts: 0 children under World, `built=false`,
  `terrain_data=null`, no Terrain3D node anywhere, no props/NPCs/
  missions, menu visible, loading hidden, HUD hidden, render scale
  1.0, `menu_mode` on. Boot instantiates the empty World node, the
  Player, the HUD and the Home UI — and nothing else. No Terrain3D,
  no terrain data, no GLBs, no NPCs, no cars, no sounds are in
  memory at boot. The loading screen is a *view* of Home
  (CanvasLayer 10), not a second scene: the boot scene already IS
  light, so a second scene would only add a load of its own.
- **The world loads on demand, in stages** (see §2). `Main._built`
  now flips ONLY after the last stage ("Ready") — probe run 1
  caught the old order (bar 0.93, status "Loading cars..." while
  `_built` was already true).
- **One progress funnel.** Every stage — World stages AND Main's
  cars/sounds/Ready stages — travels through the single
  `World.build_progress` signal (`World.emit_load_progress()`,
  forwarded by `Main._on_build_progress` to `Home.set_progress`).
  Probe run 3 caught a split funnel: Main called
  `home.set_progress("Loading sounds...")` directly, so a signal
  listener never saw that stage. All stages now go through the
  signal, so nothing can be skipped.

## 2. Staged load — design + stage list

`World.build()` (`scripts/world.gd`) yields repeatedly *while* each
stage works, so the spinner, Ken Burns drift, progress bar, stage
text and rotating tip stay alive:

| # | Stage (exact loading text) | Bar | How it stays alive |
|---|---|---|---|
| 1 | Loading terrain... (+ "material" / "textures" sub-steps) | 0.05–0.25 | `ResourceLoader.load_threaded_request` for `material.tres` + `assets.tres`, status polled once per frame, bar moves with the polled fraction (`World._load_threaded`, with a blocking-load fallback if threaded loading errors) |
| 2 | Loading sky and sea... | 0.25–0.32 | environment, sun, water, clouds, moon; awaited frame before/after |
| 3 | Loading props... (+ per-GLB file name, then per-group name) | 0.32–0.58 | `PropsBuilder.merge_templates()` coroutine: one awaited frame per GLB (97 GLBs — the list is far bigger than the "13" in the old comment), `merge_progress` per file; `place_all()` coroutine: one frame between each of 13 placement groups, `placement_progress` per group |
| 4 | Loading vegetation... | 0.58–0.68 | streamer setup + first pass; awaited frame |
| 5 | Loading people & missions... / Loading activities... | 0.68–0.85 | NPC build, missions setup, activities setup, one awaited frame between each |
| 6 | Applying quality... | 0.85–0.92 | apply_quality / textures / extras |
| 7 | Loading cars... | 0.92–0.93 | `CarManager.setup` in Main, with an awaited frame so the text paints first |
| 8 | Loading sounds... → Ready | 0.93–1.00 | `DayNight.setup` in Main, same pattern; `_built = true` only after "Ready" |

Honest limits of the staging (not hidden):

- **Terrain3D region files still load synchronously** inside
  `_build_terrain` — Terrain3D loads its data directory when the node
  enters the tree and offers no threaded API for that. That part is
  ~5.5 s of the terrain stage on the VM (see §3) and is the next
  bottleneck after props, not something this worker could thread.
- **Threaded loading did not make the small files faster on the VM.**
  `assets.tres` (3,994 bytes after the Worker 4 fix) took 2,933 ms
  threaded in run 4 vs 176–424 ms blocking in Worker 4's probe B —
  the poll loop can only observe completion on the next frame, and a
  VM frame is ~2.5 s wall on llvmpipe. The threaded load's value is
  keeping the UI alive while a load runs, not raw speed; on the phone
  (real GPU, fast frames) the poll granularity is a real frame, not
  2.5 s. The fallback to a blocking load is kept so a loader quirk
  can never block the game from starting.
- **Individual placement groups are still synchronous blocks**
  (e.g. "City blocks" alone spans ~1.5 s of VM wall). The UI yields
  *between* groups, not inside them; splitting a group internally
  would mean rewriting the placement code, out of scope here.

## 3. Probe results — run 4 (48 PASS / 0 FAIL)

`tests/probe_loading.log`, `tests/probe_loading_stdout4.log`
(xvfb-run, 2408×1080, opengl3, Low + Booster ON + Tex Low).
VM numbers are wall ms on this 1.5-CPU llvmpipe box — never phone
load time (only Rakib's Infinix can prove the 5–7 min load is gone).

### 3.1 Boot (9 checks, all PASS)

World children 0, not built, terrain_data null, no Terrain3D node,
no props/NPCs/missions, menu visible + loading hidden, HUD hidden,
scale 1.0, menu_mode on. Boot instantiate: 2,283 ms (run 1; mostly
the Home UI + backdrop art loads).

### 3.2 Staged load (10 checks, all PASS)

- 112 distinct stage texts recorded from the `build_progress`
  signal (8 named stages + 97 per-GLB names + 13 placement-group
  names + sub-steps) — every stage's text changed while loading.
- All 8 named stages seen; final status "Ready"; bar reaches 1.0;
  checklist all ✓ (`_stage_current` = 8).
- Ken Burns zoom never over 1.04 (max 1.0400 — Worker 4's cap kept).
- Render scale stayed 1.0 through the whole load (menu_mode).
- Loading screen fullscreen (1605×720 canvas = full visible rect).
- After the load: player controls enabled, HUD visible, home
  hidden, player spawned at (0.0, 12.8, 1050.0), NPCs built
  (8 pedestrians), missions built, cars parked (CarManager 6
  children), day/night set up. `screenshots/loading_play.png`
  confirms by eye: city street, Goblin parked beside the player,
  Porsche ahead, crisp HUD, mission banner, minimap.

### 3.3 Stage timings (VM wall ms, first-seen from PLAY)

| Stage | First seen (ms) | Stage wall (LOADTIME) |
|---|---|---|
| Loading terrain... (material) | 214 | — |
| Loading terrain... (textures) | 495 | terrain total 5,514 (assets.tres threaded 2,933; regions + markers the rest) |
| Loading sky and sea... | 5,729 | 97 |
| Loading props... | 8,729 | **211,745** (merge ~199 s + placement ~15 s) |
| Loading vegetation... | 223,733 | 660 |
| Loading people & missions... | 225,467 | 3,613 (NPCs + missions + activities) |
| Applying quality... | 230,101 | 9 |
| Loading cars... | 231,116 | — |
| Loading sounds... | 232,268 | — |
| Ready | 233,002 | **build DONE 231,120 total** |

Per-GLB merge is ~2.5–3 s each on the VM (97 GLBs); placement
groups ~1–1.5 s each. **Props is 91% of the whole VM load**
(211.7 s of 231.1 s). The load is now *visible* instead of frozen,
but it is not *short* on the VM — and the VM's ~2.5 s frames make
every awaited frame expensive here. On the phone the same stages
run on a real GPU with fast frames, so the per-stage yields cost
almost nothing there; only the phone can prove the total.

### 3.4 How the earlier probe runs failed (and what each fixed)

- **Run 1: 43 PASS / 5 FAIL.** All five were one real bug + one
  probe bug: `_built` flipped before the cars/sounds stages
  (bar 0.93, "Loading cars...", checklist 6/8 — fixed by moving
  `_built = true` to after "Ready" in `main.gd`), and the
  fullscreen check compared canvas px (1605×720) against viewport
  px (2408×1080) — probe bug, fixed to compare against
  `get_visible_rect().size`.
- **Run 2: 47 PASS / 1 FAIL.** "Loading sky and sea..." missed —
  the stage lasts ~49 ms, under one VM frame, and the probe polled
  the label once per frame. Fixed by recording stages from the
  `build_progress` signal instead of polling.
- **Run 3: 47 PASS / 1 FAIL.** "Loading sounds..." missed — Main
  called `home.set_progress` directly, bypassing the signal the
  probe listened to. Fixed with the single funnel
  (`World.emit_load_progress`, §1).
- **Run 4: 48 PASS / 0 FAIL.** No game-code change was needed
  between run 3 and run 4 except the funnel; the run-4 pass is the
  verification of the final code.

## 4. Loading screen presentation (verified by eye)

`screenshots/loading_full.png` (taken mid-build, 13%): fullscreen,
"RAKIB OPEN WORLD" + big gold "LOADING WORLD", spinner + large
stage text ("Loading terrain... textures"), wide gold progress bar
(26 px tall) + big "13%", an 8-row stage checklist (running stage
"… Terrain" in gold, done stages ✓ green, waiting stages "·" dim),
rotating tip at the bottom — all over the generated mountain/town
vista drifting with the Ken Burns zoom capped at 1.00 → 1.04.
The checklist column sits slightly left of centre inside the
900 px column (labels are left-aligned) — cosmetic, readable, left
as-is.

## 5. Settings — picture presentation + new sound settings

### 5.1 Every setting now has a picture

`Home._mk_pic_tile()` (and `HUD._mk_pic_tile()` for the pause
panel): a 44 px tile of the game's own backdrop art at the left of
every settings row — the same idea as the home screen's picture
buttons. Mapping: Quality → peak vista, Resolution → town,
Textures → meadow, Shadows → jungle, Clouds → beach sky, People →
town, Draw distance → peak, Music → game icon (`icon_192.png`),
Ambient → beach. Probe: **9 picture tiles counted inside the
settings card** (PASS).

### 5.2 New settings (genuinely missing)

Sound had **no UI at all** — `SoundSystem` already had
`set_music_volume` / `set_ambient_volume` / `set_music_muted` with
persistence in `sound/settings.cfg`, and a code comment saying
"UI hookup is a later worker's job". That worker is this one:

- **Music volume** (slider, 0–100%), **Ambient volume** (slider),
  **Mute music** (check) — in the Home settings card AND in the
  pause panel, both with picture tiles, both driving the same
  `SoundSystem` through `Home.sound_changed` → `Main._on_sound_changed`
  (Main pushes the persisted values into Home at boot via
  `Home.set_sound`). Home ↔ pause panel stay in sync both ways
  (HUD `_on_home_sound_changed` + HUD handlers calling
  `Home.set_sound`, with `_syncing` guards so programmatic sets do
  not re-emit).
- Probe verification (all PASS, real slider/check sets, not direct
  calls): music 0.5 applies, ambient 0.3 applies, mute applies,
  unmute applies; from the pause panel while paused: music 0.6
  applies + Home mirrors 0.6, ambient 0.4 applies; resume works
  after.

### 5.3 Worker 4 fixes kept + two of its open items closed

- Resolution rules verified intact: slider min 0.7, booster floor
  0.75 (`BOOSTER_MIN_SCALE`), Low preset 0.75 (`LOW_PRESET_SCALE`),
  scale 1.0 during loading, Ken Burns ≤ 1.04 (all PASS).
- Worker 4 extras re-verified live (all PASS): Shadows Off →
  `sun.shadow_enabled=false`; Clouds Off → clouds hidden; People
  Few → 6 pedestrians; Draw Far → streamer radius 3.
- **Thick sliders (Worker 4 open item: "visually faint, hard to
  see/drag")**: `Home._mk_slider` / `HUD._mk_slider` — 10 px gold
  track, thick fill, big 28 px gold-disc grabber icon (drawn
  procedurally; HSlider draws the grabber from a theme *icon*, not
  a stylebox — a stylebox override alone leaves the tiny default
  knob). Applied to the resolution slider (both screens) and both
  sound sliders. Probe: grabber icon present (PASS).
- **Settings card transparency (Worker 4 open item)**: card alpha
  0.82 → 0.90 in `_card_style()` (all cards — settings, garage,
  missions — gain contrast; the backdrop wash still shows through).
  Settings card grew 640 → 660 px to fit the sound rows.

## 6. Files changed

- `scripts/main.gd` — BOOT proof line + `_count_nodes_of_type`;
  staged cars/sounds via `emit_load_progress`; `_built` only after
  "Ready"; `sound_changed` wiring + `Home.set_sound` push.
- `scripts/world.gd` — staged `build()` with threaded terrain load
  (`_load_threaded`), per-GLB/per-group progress signals,
  `emit_load_progress` funnel.
- `scripts/props.gd` — `build_all` split into coroutine
  `merge_templates()` (per-GLB yield + `merge_progress`) and
  `place_all()` (per-group yield + `placement_progress`);
  `build_all()` keeps its old call shape; `rebuild()` (quality
  changes) still uses the synchronous `_run_placement` untouched.
- `scripts/home.gd` — fullscreen loading card + stage checklist +
  `set_progress` checklist marking; picture tiles on every settings
  row; sound rows + `sound_changed` signal + `set_sound`; thick
  sliders; card alpha 0.90.
- `scripts/hud.gd` — sound section in the pause panel (picture
  tiles, thick sliders, mute check), two-way sync with Home,
  `_sync_pause_controls` syncs sound too, resolution slider
  replaced with the thick one.
- `tests/probe_loading.gd` + `tests/probe_loading.tscn` — new probe
  (boot-light proof, signal-driven stage recording, fullscreen /
  zoom / scale checks, playable checks, picture-tile + sound +
  extras verification).
- `scenes/main.tscn` — NOT changed (no change needed: the boot
  scene already only instantiates the light nodes).

## 7. Still open

- **Phone load time NOT proven.** The load is now staged, visible
  and honest on the VM (231 s wall, 91% props), but only Rakib's
  Infinix can prove the 5–7 min load is gone — he needs to re-time
  the load on the phone after the next build. The VM's ~2.5 s frames
  inflate every stage here; the phone's fast frames will make the
  yields nearly free, but the per-GLB merge CPU cost is real work
  that also exists on the phone (just faster).
- **Props merge is the load.** 97 GLBs merged at load, ~2.5–3 s
  each on the VM. If the phone load is still long, the next lever
  is caching merged templates to disk (or trimming the GLB list),
  not more staging — staging made the wait visible, it did not
  remove the work. Terrain3D region loads (~5.5 s VM) are the
  second lever and cannot be threaded with the current API.
- **Fast stages flash by.** A stage that lasts <1 frame (sky, 49 ms
  VM) is barely readable as text on a fast device. The checklist
  still shows it as done, which is the durable record — but if the
  user wants every stage *readable*, a minimum display time per
  stage would be needed (not added: it would fake slowness).
- **Checklist column sits left of centre** (cosmetic, §4).
- **White triangle artifact top-right in-game** (visible in
  `loading_play.png`, pre-existing, Worker 4 already noted it —
  likely a cloud quad edge-on, not mine).
- **Pre-existing engine note** (not mine): `ERROR: Another
  resource is loaded from path 'res://terrain/map_topdown.png'
  (possible cyclic resource inclusion)` during `Main._ready` —
  minimap texture double-load, harmless here.
- **Generator patch NOT applied** (`tests/generate_terrain.gd`
  ~line 755, Worker 4) — any future terrain regen without it
  re-embeds the images and the 102 MB `assets.tres` comes back.
- No APK in this task; phone FPS / touch / sound still unmeasured.
