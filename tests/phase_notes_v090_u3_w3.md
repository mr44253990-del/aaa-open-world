# v0.9.0 Update 3 — Worker 3 phase notes: picture-button home + cinematic + flashlight button
# Date: 2026-12-10. Worker: W3 (home / cinematic / flashlight).
# Probes: tests/probe_u3_home_buttons.gd (40 PASS / 0 FAIL) +
# tests/probe_u3_world.gd (24 PASS run 1 + 25 PASS run 2, 0 FAIL) +
# tests/probe_u3_flash.gd (12 PASS / 0 FAIL, no world build).
# Logs: tests/probe_u3_home_buttons.log, tests/probe_u3_world.log,
# tests/probe_u3_flash.log.
# Shots: screenshots/v090_u3_home.png, v090_u3_loading.png,
# v090_u3_cinematic_home.png, v090_u3_cinematic_mission.png,
# v090_u3_flashlight_button.png, v090_u3_cinematic_home_3d.png (bonus).
# No zip, no video (Update 4). TEST_REPORT.md NOT touched.

## What was built

### 1. Picture-button home screen (scripts/home.gd)
- Artwork: AI image generation (media.generate_image), 4 pictures with
  the text BAKED IN, all verified by eye — correct spelling, gold 3D
  letters, gold frames:
  - assets/ui/btn_play.png (2240x1120 master) — valley city, "▶ PLAY"
  - assets/ui/btn_settings.png — brass gears, "⚙ SETTINGS"
  - assets/ui/btn_garage.png — supercar + jeep, "GARAGE"
  - assets/ui/btn_missions.png — beacon + map, "★ MISSIONS"
  - assets/ui/btn_*_btn.png — 2x display-size copies (PLAY 1120x560,
    row 352x176) actually used as textures (see the min-size bug below).
- The four are real TextureButtons (ignore_texture_size = true,
  STRETCH_SCALE, hover brighten / press dim); tapping the picture
  itself fires the action. Text fallback (gold Button + label) if an
  art file is ever missing.
- PLAY emits play_requested(false); Continue (when a save exists)
  emits play_requested(true). SETTINGS opens the settings panel
  (quality / touch / FPS Booster / resolution / dynamic res — moved
  out of the menu into its own panel; W4's texture-quality row lives
  there too). GARAGE opens the garage panel: the 4 cars proven in
  aaa-car-sim (V12 Goblin 205 / Ferrari Roma 180 / Porsche 911 169 /
  Jeep 129 km/h), each Select-able; the pick persists in
  user://garage.cfg and is labelled "Update 4 — coming soon" (no car
  meshes live in this project yet; driving arrives with Update 4).
  MISSIONS opens the mission list: the 6 story missions + "300 total".
  Every panel has a ← Back button to the menu.
- Two real bugs found by screenshot + fixed:
  a) TextureButton minimum size IS its texture size — the 2240x1120
     masters blew the menu card off-screen (first v090_u3_home.png).
     Fixed with 2x display-size textures + ignore_texture_size.
  b) (Probe A, first run) the VM clock runs ~60x slow, so wall waits
     never fired the spinner / Ken Burns timers — the probe now drives
     the accumulators directly instead of waiting wall seconds.

### 2. Animated loading screen (scripts/home.gd)
- Same moving-picture backdrop as the menu (real beauty shots), with
  an animated spinner (◐◑◒◓, 0.15 s/frame), a pulsing gold progress
  bar, big % + status + rotating tips. show_loading / set_progress
  API unchanged. Verified: bar 0.62, "62%", status text, spinner
  frame changes, 1920x1080 shot. Title glyphs sampled: exactly gold
  (255,214,77) — the dark look in the downscaled preview is an
  artifact, not a bug.

### 3. Cinematic view (scripts/cinematic.gd — NEW, class CinematicCamera)
- Two modes, both _process delta timers (never tweens):
  - HOME (first launch, world not built): Ken Burns drift over the 5
    real beauty shots (town / jungle / meadow / peak / beach), slow
    zoom 1.10 -> 1.18, crossfade every 8 s. Verified: zoom grows,
    crossfade starts + completes, two home shots show different
    backdrops/framings.
  - HOME 3D (world built, after quit_to_home): slow live orbit
    (radius 600 m, ~38 s/lap) over the real city; Main starts it,
    home.set_cinematic_3d(true) hides the picture backdrop so the 3D
    shows through. Bonus shot v090_u3_cinematic_home_3d.png.
  - MISSION SWEEP (~3 s orbit, radius 42 m, +18 m, ~66 deg arc) on
    mission accept and on mission complete, hooked in missions.gd
    (_activate when banner_delay == 0, _complete_active). Takes the
    player camera, disables controls during the sweep, restores both.
    Target heights come from world.ground_height() — never the raw
    def y=0 (the buried-beacon bug would have filmed dirt).
- Main (scripts/main.gd) creates the camera, hands it to Missions
  after the world builds, stops it on PLAY, starts the orbit on
  quit_to_home.

### 4. Flashlight touch button (scripts/touch_controls.gd)
- A real Button ("🔦 OFF" / "🔦 ON", glassy gold, same style as the
  HUD pills) in TouchControls, toggling the SAME SpotLight3D as the
  F key (player.toggle_flashlight()). Its label is re-synced from
  player.flashlight_on every frame, so F and the button never
  disagree (probe: F toggle -> label follows).
- Probe log proof (tests/probe_u3_world.log, 25/25): press -> ON,
  energy 0.0 -> 3.0, label "🔦 ON"; press -> OFF, energy 0.0, label
  "🔦 OFF"; F-key toggle re-syncs the label.
- Layout bug found by screenshot + fixed TWICE: spot 1 (directly
  above INTERACT, -152,-444) sat UNDER the HUD's top-right quality
  row — the button worked but was invisible. Spot 2 (-500,-444,
  bottom-right anchored) was ALSO invisible: TouchControls itself
  has size (0,0) (direct CanvasLayer child, proven by diag), so a
  bottom-right anchor resolves against a 0x0 parent and lands at
  negative coordinates, off-screen. Spot 3 (final): ABSOLUTE canvas
  coords, top-left anchor + _view_size() math, re-laid out on
  resize — canvas (780,276), 132x56. Proven by
  tests/probe_u3_flash.gd (12/12, no world build): position, size,
  global rect on-screen and clear of the top-right column, press
  toggles the real SpotLight3D. The v090_u3_flashlight_button.png
  shot shows the gold "🔦 ON" pill mid-right, clear of the quality
  row and the touch cluster (HUD over the pre-build sky — the
  in-game toggle was proven separately in the 25/25 world run; a
  full world rebuild just to re-shoot the pill was OOM-killed by 4
  concurrent Godot processes from other workers).

## Verification (all headless xvfb, 1920x1080, opengl3, /tmp/godot_bin)
- Headless import: exit 0, 0 script errors (last run).
- Probe A (Home alone, no world): 40 PASS / 0 FAIL, exit 0.
  Every button verified by emitted pressed -> real handler -> real
  effect (signal / panel visible / saved pick / listed missions).
- Probe B (real main scene, Low build): run 1: 24 PASS / 0 FAIL,
  exit 0 (build 140 s); run 2: 25 PASS / 0 FAIL, exit 0 (after
  the button-position check was added). Flashlight on/off + label
  sync, accept sweep (camera takeover + restore + controls
  restore), complete sweep, home orbit. A third run (after the
  absolute-position fix) built fine in 175 s but was OOM-killed
  by 4 concurrent Godot processes before its checks ran — see the
  note appended to tests/probe_u3_world.log.
- Screenshots (all 1920x1080, err=0): v090_u3_home.png (menu + PLAY
  art + row, jungle backdrop), v090_u3_loading.png (62% + spinner +
  tip, town backdrop), v090_u3_cinematic_home.png (crossfaded jungle
  framing), v090_u3_cinematic_mission.png (high sweep over the city,
  "New Mission" banner, NPC + beacon visible), v090_u3_flashlight_
  button.png (gold "🔦 ON" pill mid-right in the HUD, pre-build sky
  behind — see the flashlight note above),
  v090_u3_cinematic_home_3d.png (menu over the live orbiting city,
  Continue visible).

## Cross-worker notes (concurrent Update 3 workers share these files)
- W4 (texture quality) is editing home.gd / main.gd / hud.gd /
  save_system.gd / world.gd at the same time. Their main.gd:127
  reads home.texture_quality and hud.gd connects to
  home.texture_quality_changed — both now exist in home.gd (var +
  signal + settings-row picker + set_graphics tex_q param). A
  mid-edit W4 state briefly broke import (duplicate signal/var after
  the merge; a transient sound.gd get_length error) — all resolved,
  import is clean now. Do NOT remove texture_quality from home.gd.
- Godot binary: there is no `godot` on PATH in this VM. The only
  copy is ~/workspace/go-dot-game/tools/Godot_v4.7.2-stable_linux.x86_64
  — it was COPIED to /tmp/godot_bin and run from there; go-dot-game/
  itself was not modified. Re-copy after a reboot (/tmp is ephemeral).
- Other workers run Godot concurrently (up to 3 at once seen); the
  shared VM has ~1.5 CPUs, so probes that take 30 s alone can take
  400+ s under contention. Nothing in this worker's code depends on
  wall time (all timers are delta-based; probes drive accumulators).

## Still open / for Update 4
- Garage cars are selectable + persisted, but not drivable — no car
  meshes in this project until Update 4 integrates the car sim.
- The mission sweep is a fixed 42 m orbit; a per-mission framing
  (e.g. closer for talk targets, wider for peak/beach) is not done.
- On-phone check still pending: picture-button tap targets, the
  flashlight pill position on a real phone screen, and the home orbit
  frame rate on the Infinix HOT 40 (VM fps ~1-7 is NOT phone fps).
- Home card is ~644 px tall — fits 1080p with room; on a short
  landscape phone screen (720p) it fits but with small margins.
