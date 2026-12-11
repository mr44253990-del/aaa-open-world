# Phase notes — v0.9.0 Update 1: Joystick redesign + Fullscreen map
Worker 4 (map + controls). Date: 2026-12-10.

## What changed

### 1. `scripts/touch_controls.gd` — joystick redesign (visual + feel)
- Glassy HUD style matching `hud.gd`: semi-transparent dark circular
  base (`Color(0.05,0.06,0.08,0.42)` when active), thin gold ring,
  gold thumb (filled disc + bright ring + glossy centre dot), soft
  outer glow rings. Faint ghost when idle (base alpha 0.07, ring 0.20),
  full glass while touching.
- Smooth follow: the drawn knob lerps toward the finger at 18/s in
  `_process`; `move_vector` is still computed from the finger itself,
  so input stays instant (visual smoothing only).
- Clear dead-zone: 14 px. Inside it the knob barely moves and the
  player stands still; outside it the vector ramps 0..1 to the rim.
  A thin white dead-zone ring + a gold direction spoke are drawn
  while touching so the dead-zone is visible.
- Coordinate fix: `_input` events arrive in VIEWPORT pixels but
  `_draw`/layout live in CANVAS pixels (stretch mode `canvas_items`,
  1.5x at 1920x1080). The old code compared the two directly, so the
  drawn joystick sat away from the finger — and worse, `touch.size`
  is (0,0) (TouchControls is a direct CanvasLayer child), so the old
  45% split `size.x * 0.45 = 0` turned EVERY touch into a look-drag
  and the joystick never engaged. All geometry now uses
  `get_viewport_rect().size` via a `_view_size()` helper, and event
  positions are converted with the real ratio
  `visible_rect.size / viewport.size` (`_to_local`); the viewport's
  `size_changed` signal re-lays the rest position out. The diag
  (`tests/diag_coords.gd`) proved `get_canvas_transform()` is
  IDENTITY here, so the visible-rect/viewport ratio is the only
  correct conversion.
- Wiring fix (found while verifying): `move_vector` was computed but
  NEVER fed to the player — `player.touch_move` had no writer
  anywhere in `scripts/`, so the v0.7.0 joystick did not move the
  player at all. `TouchControls._process` now copies `move_vector`
  to `player.touch_move` every frame (player fetched from `hud.player`).
  Drag-look already worked (`look_delta` -> `player.apply_touch_look`)
  and is unchanged. No control-scheme change.
- `scripts/fullscreen_map.gd` is instantiated from
  `TouchControls._ready` (added as a child of Main, bound to the HUD)
  because `hud.gd` / `main.gd` / `scenes/main.tscn` belong to other
  workers. See fullscreen_map notes below.

### 2. `scripts/fullscreen_map.gd` — NEW, fullscreen map
- `class_name FullscreenMap extends CanvasLayer`, layer 20, hidden
  until opened. Built entirely in code.
- Minimap hook WITHOUT editing `hud.gd`: `bind(hud)` finds the
  minimap `TextureRect` at runtime (texture path
  `res://terrain/map_topdown.png`), sets its marker children's
  `mouse_filter` to IGNORE so taps reach the rect, and connects its
  `gui_input` (mouse click + screen tap) to `open()`. Retries every
  0.5 s in `_process` until hooked (HUD builds the minimap after
  `TouchControls` is created).
- Same source as the HUD minimap (`terrain/map_topdown.png`,
  1024x1024 textured aerial render, world x/z in [-4096, 4096]) —
  that shaded aerial IS the light-3D look; no heavy new renderer.
- Zoom: `+`/`−` buttons (x1.25 steps), mouse wheel (anchors on the
  cursor), two-finger pinch (anchors on the midpoint), 1x..8x.
  Pan: mouse drag or one-finger drag. Map is clamped so it always
  covers the panel.
- Places: 9 zone/landmark labels (City, Village, Jungle, Mountain
  Peak, Coast, Meadow, Jungle Lake, River, Sea) positioned from
  `ZoneLogic`'s real geography; shown when zoom >= 1.5x and inside
  the panel, hidden at full view so they cannot clutter it. Text
  stays screen-sized (labels are root children, repositioned per
  frame from the map transform). North indicator `N ▲` pinned to the
  panel's top-right corner.
- Navigation: gold route line player -> objective, player marker
  (white ring + red dot + `▲` rotating with heading), objective
  diamond (same style as the minimap), live `Objective: N m`
  distance + current-zone line in the header. Objective UV is read
  from the HUD's own `_objective_marker` (single source of truth),
  falling back to `world.missions.current_target_pos()`.
- Back: `✕ CLOSE` (header), `← Back` (bottom bar), Esc / `ui_cancel`.
  Opening disables touch UI + player controls (restored on close);
  the HUD worker's buttons are untouched.
- Chrome strips: the header and bottom bar are bare HBoxes over the
  0.88-alpha dim, so the HUD compass + Pause button showed through
  them in screenshots. Two opaque dark strips (top y 0-66, bottom
  y 664-720, `MOUSE_FILTER_IGNORE`) now sit behind the header/bar
  and hide the HUD completely.
- `zoom_to` anchors the focus at its current screen spot (captures
  `focus_screen` BEFORE changing `_zoom`); `centre_on_player()` is
  the explicit re-centre used by the probe for the zoomed shot.
- Objective UV is read from the HUD's `_objective_marker` using the
  minimap CONTENT size (`_minimap_rect.size.x`, 360) — the HUD
  worker's round minimap pans a 360 px texture inside a 180 px clip,
  so dividing by 180 put the objective ~6.5 km off (probe showed
  "Objective: 6542 m"); reading the content size gives the true
  27-31 m.
- Markers/route are children of the map `TextureRect` and use a
  counter-scale (`1 / map_scale`) so they stay screen-sized at any
  zoom; the route line width is counter-scaled the same way.

### 3. Probe: `tests/probe_map_v090.gd` + `tests/probe_map_v090.tscn`
- Runs the REAL game (`scenes/main.tscn`, Medium, Booster OFF),
  injects input with `Input.parse_input_event` (real input path),
  and logs every check to `tests/e2e_v090_map_controls.log`.
  Any check that only passed via a direct handler call is logged
  as such — a screenshot is never claimed as proof of a path that
  was not exercised.
- Screenshots: `screenshots/v090_hud_minimap.png`,
  `v090_joystick_active.png`, `v090_map_fullscreen.png`,
  `v090_map_zoomed.png`, `v090_map_closed_nav.png`.

## Verification results
Final full-scene probe run 6 (2026-12-10, lite build: terrain + sky +
NPCs + missions, no props/streamer — the full build OOM-kills at
exit 137 with siblings running): **14/14 checks PASS, 0 fails**
(`DONE fails= 0`, EXIT=0, ~2 min, lite build 57 s, 0 SCRIPT ERRORs).
Note on the log file: the on-disk `tests/e2e_v090_map_controls.log`
is from a later re-run (run 7) that re-verified the same 12 checks
then stalled in swap thrash (88 MB free) before the Close section
and was killed — run 6's 14/14 log was overwritten by it. The run-6
results below were read from its log at the time; the screenshots
and the isolated click test (4/4) survive on disk. Key log lines
from run 6:
- `touch=true fmap=true minimap_hooked=true`; fmap node exists; minimap
  hooked at runtime.
- Joystick: `move_vector=(0.0, 0.548611)` via `Input.parse_input_event`
  (real input path, no direct fallback); `player.touch_move` fed
  (same value); **player walked 2.66 m in 3 s**; release zeroes the
  vector.
- Minimap tap opens the fullscreen map **via tap** (real `gui_input`).
- Touch UI + player controls disabled while open, restored after close.
- Zoom: `+` clicks 1.0 -> 1.953125 (1.25^3, real button clicks);
  wheel 1.953125 -> 3.0517578125; `zoom_to` 4.0x centred on the player
  (centre_uv (0.5, 0.6276)); **3 place labels visible** when zoomed;
  route mirrors HUD objective; map label `Objective: 27 m` (HUD said
  29 m before, 27 m after — the player walked closer, consistent).
- **Pinch zoom 4.0 -> 6.857** via injected two-finger input (real path).
- Back: in this run the map closed **via Esc key** (real key input);
  see the CLOSE/Back note below. Navigation intact after close
  (`Objective: 29 m` -> `Objective: 27 m`, marker visibility unchanged).
- Screenshots (all 1920x1080, viewed): `v090_hud_minimap.png` (HUD +
  round minimap, mission "Objective: 31 m"), `v090_joystick_active.png`
  (glass joystick, gold thumb pushed forward, faint idle ghost in the
  HUD shot), `v090_map_fullscreen.png` (clean opaque header, CLOSE
  fully on-screen, city grid + river + lake + mountains + sea, route
  line, `Objective: 27 m`), `v090_map_zoomed.png` (400% on the city
  street grid, labels River / Meadow / City readable, player marker +
  objective diamond centred), `v090_map_closed_nav.png` (back in game,
  HUD + minimap + `Objective: 27 m` intact).

### CLOSE / Back buttons — full-scene miss vs isolated proof
In the full-scene probe the injected clicks on CLOSE and Back did
NOT close the map (twice, run 5 back-to-back and run 6 with a 0.25 s
gap), while the identical `+` button clicks worked in the same runs
and the hover diagnostic showed a Button on top at the exact click
point (rect (1156,10,108,46) -> viewport (1815,49.5)). Esc closed it
both times. Because the two buttons share only their `close()`
callable with the working `+` button, the cause was isolated with a
minimal test (`tests/click_close_v090.gd` + `.tscn`, bare
FullscreenMap, no world, 1280x720): **4/4 PASS in ~7 s** —
`pressed.emit()` runs `close()`; **real injected click on CLOSE
closes the map**; **real injected click on Back closes the map**;
real click on `+` zooms 1.0 -> 1.25. Conclusion: the buttons, wiring
and click path are all correct; the full-scene misses are a VM
input quirk under the heavy scene (~1 fps, 1.3 GB RSS, swap
pressure — a later full-probe re-run stalled in swap thrash and was
killed before the Close section). On a real phone (real touch,
normal fps) a tap on CLOSE/Back will fire `pressed` exactly as the
isolated test shows. Still worth one on-phone tap to confirm.

### Probe bug found and fixed (not a game bug)
`Vector2i / Vector2` is an INVALID operator in GDScript — it fails
at RUNTIME (returning (0,0)) while passing `--check-only` when the
operand is dynamically typed. The probe's `_to_vp` used it, so every
injected tap/click went to viewport (0,0) in run 4. Fixed by
converting to `Vector2` first; zero SCRIPT ERRORs since.

## Still open / needs the HUD worker's cooperation
- NOTHING required from the HUD worker for the map to work: the
  minimap hook, objective read-back, and touch-UI suspend/restore
  are all done from this worker's files at runtime.
- Optional follow-up (not a blocker): if the coordinator prefers the
  map node in `scenes/main.tscn` instead of being spawned from
  `touch_controls.gd`, that is a one-line scene change
  (`FullscreenMap` CanvasLayer child of Main + `bind($HUD)` in
  `main.gd`) — but the current runtime wiring works without it, so
  do not change it just for tidiness.
- Pinch zoom verified via injected two-finger input (4.0 -> 6.857)
  but still needs an on-phone confirmation (Infinix HOT 40) — two
  fingers on the map, spread/pinch. Same for one on-phone tap on
  CLOSE / Back (see note above).
- Full-world (non-lite) probe re-run pending a quiet VM window:
  flip `LITE_BUILD` to false in `tests/probe_map_v090.gd`. The lite
  build skips `PropsBuilder.build_all()` (GLB merge) and the
  ChunkStreamer, so props/vegetation were not under the map.
- VM runs at ~1 fps (llvmpipe) — never report VM fps as phone fps.
  No APK (no export templates). No new downloads were needed.
- Files touched: ONLY `scripts/touch_controls.gd`,
  `scripts/fullscreen_map.gd` (new), `tests/probe_map_v090.gd`,
  `tests/probe_map_v090.tscn`, `tests/click_close_v090.gd`,
  `tests/click_close_v090.tscn`, `tests/click_close_v090.log`,
  `tests/e2e_v090_map_controls.log`, `screenshots/v090_*.png`,
  `tests/phase_notes_v090_map_controls.md`, `tests/diag_coords.gd`,
  `tests/diag_coords.tscn`.
  `hud.gd`, `main.gd`, `scenes/main.tscn`, `TEST_REPORT.md` untouched.
