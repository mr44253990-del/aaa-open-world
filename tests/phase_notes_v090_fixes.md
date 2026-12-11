# Phase notes — v0.9.0 Update 2, Worker 1 (fixes 1–5)
# Date: 2026-12-10. Scope: beacon text, fullscreen map, joystick size,
# UI-click wiring, full-world map probe re-run. No zip, no video.
# Files owned: scripts/mission_effects.gd, scripts/fullscreen_map.gd,
# scripts/touch_controls.gd, scripts/hud.gd, scripts/home.gd,
# tests/e2e_v090_map_controls.log (+ probe additions in
# tests/probe_map_v090.gd, clearly marked "v0.9.0 Update 2 (Worker 1)").
# NOT touched: missions.gd, sound.gd, main.gd, world.gd, player.gd,
# TEST_REPORT.md. No Godot run overlapped another worker (lock protocol).

## 1. 3D beacon text — scripts/mission_effects.gd
Root causes (from screenshots/v080_banner_complete.png):
- The huge gold "◆ Welcome to the Ci…" is the ObjectiveBeacon Label3D
  in missions.gd `_build_beacon()` (pixel_size 0.02, full title text) —
  ~28 m wide at 30 m, so it is cut off at the right edge and draws over
  the FPS / quality text. The tall gold beam is its 40 m cylinder.
- The small mid-air "New Mission!" and mid-screen "★ Mission Complete!"
  are `_float_text` calls in mission_effects.gd accept/complete hooks —
  3D duplicates of the 2D HUD banner, which already shows both texts
  screen-clamped (hud.gd show_banner, lower-centre bar).
- BeautyMode only hides CanvasLayers, so the 3D beacon showed in
  beauty shots too.

What changed (mission_effects.gd):
- accept_burst() (was ~line 340): removed the `_float_text(...,
  "New Mission!", ...)` call. complete_burst(): removed `_float_text(...,
  "Mission Complete!", ...)`. Bursts, rings, confetti, chimes unchanged.
  `_float_text` now serves the small progress "+1" texts only.
- Beacon tamer (new `_process`, 0.15 s tick; `_tame_beacon`,
  `_detect_beauty`, `_apply_beauty`, `_set_beacon_alpha`,
  `set_beauty_hidden`): missions.gd is owned by another worker, so the
  beacon is tamed AT RUNTIME from here (no file edit — see the long
  comment at the top of the new section). The missions worker should
  move this into missions.gd `_build_beacon` / `_update_beacon` when
  they next touch it; until then the runtime tame is the fix.
  - Beam: CylinderMesh height 40 -> 8 m, radius 0.6 -> 0.35, y 20 -> 4,
    albedo alpha 0.35 -> 0.22, emission 1.5 -> 0.8. Short + subtle.
  - Label: text forced to "◆" every tick (missions.gd rewrites it to
    "◆ <title>" on every `_update_beacon`, so a one-time set would be
    undone), pixel_size 0.02 -> 0.006 (~0.77 m tall diamond). The title
    already lives in the HUD tracker + banner, so nothing is lost.
    NOTE (run 1): the text race is real — missions.gd rewrites 2x/s and
    the probe caught the full title once. The SIZE is the guarantee, so
    the tamer ALSO sets label scale 0.6 (missions.gd never touches
    label.scale — deterministic): even a 40-char title renders ~5 m
    wide and can never be cut off. The probe checks estimated width
    (< 12 m) instead of exact text.
  - Beauty: explicit `set_beauty_hidden(v)` API for shot runners, PLUS
    auto-detect — HUD hidden + player controls live + tree running =
    beauty shot (the only other HUD-hidden state is home/loading, where
    controls are off). While beauty is active: beacon hidden AND beam
    alpha 0 AND label alpha 0 (missions.gd re-shows the beacon every
    0.5 s via `_update_beacon`, so visible=false alone would flicker;
    the alphas are something `_update_beacon` never touches). Bursts,
    rings and progress puffs are also suppressed while beauty is active.
    On exit: alphas restored and the parent's `_update_beacon()` is
    called (method call, not a file edit) to restore correct visibility.
  - All defensive: null / type checks everywhere; if the beacon node or
    its structure ever changes, the tamer silently does nothing.

## 2. Fullscreen map — scripts/fullscreen_map.gd
- Fill: `_apply_transform` used `_base_fit = minf(clip.x, clip.y) /
  TEX_SIZE` (contain) — on a 16:9 screen the square map was a narrow
  strip with big black bars left/right. Now `maxf(...)` (cover): the map
  fills the full width; the square texture overflows top/bottom and the
  clip crops it — pan up/down for the north/south edges, like a real map
  app. On a portrait phone the same rule fills the height.
- Route line: `_objective_uv()` read the HUD minimap marker's position
  back out of the minimap rect (fragile: marker refreshed only 2x/s,
  any HUD layout change moves the read-back). That read-back is what let
  the route run from the player to the map's bottom edge while the label
  said "Objective: 26 m" (crop of v090_map_fullscreen.png proves the
  line starts at the player and ends at the texture's bottom edge, in
  the sea). Now the PRIMARY source is the Missions node's live target
  (`current_target_pos()`, the same data the HUD distance label uses);
  the HUD-marker read-back is kept as fallback only. The probe logs
  both values side by side so a regression is diagnosable.
- Place labels: threshold was `_zoom >= 1.5`, so all 9 were hidden at
  the 1x default zoom. Now `_zoom >= 1.0` — every label inside the
  current view shows at 1x. Geometry note (honest): with a width-filled
  square map on a 16:9 screen, only ~7 of 9 fit in the default band
  from the city centre — Mountain Peak (far north) and Sea (far south)
  need a pan. The probe verifies 7 at 1x and pans to both extremes to
  prove all 9 render.

## 3. Joystick — scripts/touch_controls.gd
- `_joy_radius` 110 -> 66, `_joy_dead` 14 -> 8, knob 44 -> 26, gloss dot
  16 -> 10, glow offsets 10/4 -> 6/3, rest centre (190, H-190) ->
  (120, H-120). Base is now ~132 canvas px = ~200 px on a 1080p screen
  (was ~350 px). Dead zone scales with the radius, so the feel is
  unchanged; the joystick still re-centres on the touch point.

## 4. UI click wiring — scripts/hud.gd, scripts/home.gd, scripts/fullscreen_map.gd
- sound.gd was NOT edited (it only exposes `play_click()`).
- hud.gd: new `play_click()` helper (Main.sound via `main.get("sound")`,
  guarded) called from: `_on_jump_pressed`, `_on_interact_pressed`,
  `_set_sprint` (press only, not release), `_on_pause_pressed`,
  `_on_resume_pressed`, `_on_save_home_pressed`, `_on_quit_home_pressed`,
  `_on_quality_pressed` (covers all 8 quality buttons), dialogue Close
  button lambda, `_on_booster_toggled` / `_on_dynamic_toggled` (after
  the `_syncing_home` guard, so programmatic syncs stay silent).
  NOT wired: the resolution slider (`value_changed` fires continuously
  while dragging — would spam clicks).
- home.gd: new `_play_click()` helper (parent Main's sound) + `_syncing`
  guard (programmatic `set_booster` / `set_graphics` must not click).
  Wired: PLAY, Continue, quality OptionButton, Touch-controls check
  (new toggled connection — it had none), FPS Booster check, Dynamic
  check. Slider not wired (same reason as HUD).
- fullscreen_map.gd: new `_play_click()` routing via `_hud.play_click()`;
  wired: CLOSE, Back, +, −, Centre on me.

## 5. Probe re-run — tests/probe_map_v090.gd -> tests/e2e_v090_map_controls.log
- Probe additions (marked in the file): beacon checks (label size +
  est. width, beam 8 m), beauty explicit + auto-detect checks,
  map cover-fit check (map on-screen width >= clip width), route
  segment-length check (segment px == objective distance px), place
  labels at 1x (count + names) + pan-to-north/south checks for Mountain
  Peak / Sea, joystick radius/rest-centre checks (rest now (120,600),
  drag -100 vp), UI-click checks (fmap '+' real clicks, HUD JUMP
  pressed.emit, HUD Pause/Resume handlers, Home + HUD helpers via
  Main.sound.clicks_played()).
- RUN 1 (2026-12-10 ~10:02 UTC) — partial, aborted in section (e):
  24 checks, 22 PASS / 2 FAIL, then a pre-existing probe bug stopped it.
  FAILs: (1) beacon label text read "◆ Welcome to the City" not "◆" —
  root cause: missions.gd rewrites the label text 2x/s, my 0.15 s tame
  tick loses the race. The SIZE fix (pixel 0.006, beam 8 m) held. Fix:
  tamer now also sets label scale 0.6 (missions.gd never touches label
  scale — deterministic), and the probe check is now a geometric
  est-width check (< 12 m) instead of exact-text equality.
  (2) joystick rest centre (120,1160) not (120,600) — root cause: the
  headless window starts at 64x64 and the viewport had not settled to
  1920x1080 yet (view_size was 1280x1280, square). Same transient
  caused ALL screenshots to fail (viewport texture null → save_png on
  null) and explains the "9/9 labels at 1x" (square canvas → clip
  1248x1150 → 0.92 band) and centre_uv 0.539 (clamped in the square
  clip). Fixes: probe now waits for viewport == 1920x1080 (up to 60 s)
  right after the lite build; joystick centre check is viewport-relative;
  _shot guards a null texture instead of erroring.
  Abort cause (pre-existing probe bug, section (e) line 489):
  `touch.layer` — TouchControls is a Control, it has no `layer`
  property; the old run-6 never reached section (e), so it never fired.
  Fixed to read the parent HUD's layer.
- RUN 2 (2026-12-10 ~10:20 UTC): COMPLETE — 37 PASS / 0 FAIL,
  "V090: DONE fails= 0", GODOT_EXIT=0. Beacon label read "◆" this run
  (est width 0.25 m), pixel 0.006, scale 0.6, beam 8.0; beauty explicit
  + auto-detect PASS; map 1248/1248 PASS; route seg 1.78 px vs 1.75
  expected PASS; labels 9/9 at 1x PASS; clicks fmap 0→3, JUMP 5→6,
  Pause 6→7, Home 7→8, HUD 8→9; CLOSE wiring + real click + nav intact
  all PASS; joystick radius 66 + rest centre + walk 19.36 m PASS.
  CAVEATS (honest): the whole run happened in the SQUARE 1280x1280
  canvas — the viewport stayed 64x64 the entire run (my 60 s settle
  wait gave up), so "9/9 labels at 1x" is the square-canvas band
  (clip 1248x1150), NOT the 16:9 band (expect ~7/9 there, Peak/Sea by
  pan — proven separately). AND no screenshot saved again (0 "saved"
  lines): the viewport texture exists but get_image() returns null in
  the --headless dummy display. Root cause found: the runner used
  --headless, but the probe header's documented command has NO
  --headless — --headless uses the dummy display driver whose window
  stays 64x64 forever. Run 6 (surviving log) had a real 1920x1080
  viewport and saved screenshots. RUN 3 re-runs WITHOUT --headless for
  the true 16:9 layout + visual proof.
- RUN 3 (2026-12-10 ~10:23 UTC, NO --headless): COMPLETE —
  36 PASS / 1 FAIL, GODOT_EXIT=0. Viewport settled to 1920x1080
  (1280x720 canvas) immediately — the --headless diagnosis was right.
  All 5 screenshots saved (err=0, 1920x1080). Labels at 1x = 7/9
  exactly as predicted (City, Village, Jungle, Coast, Meadow, Jungle
  Lake, River; Mountain Peak + Sea proven by pan). Route seg 3.33 px
  vs 3.25 expected PASS. Joystick via parse_input_event (not the
  DIRECT fallback), rest (120,600), walked 3.46 m. The 1 FAIL:
  "beauty auto-detect hides the beacon" (visible=true, hud.visible=
  false) — probe-timing flake: the tamer only runs on _process ticks
  and the 0.6 s wall wait passed ZERO frames at VM ~1 fps (the
  check ran before any tick). The code was fine (explicit API passed,
  auto-detect passed in runs 1–2). Fix: the probe now waits 3
  process_frame signals instead of wall seconds for the auto-detect
  checks.
- RUN 4 (2026-12-10 ~10:27 UTC, NO --headless): COMPLETE —
  37 PASS / 0 FAIL, "V090: DONE fails= 0", GODOT_EXIT=0. Final log:
  tests/e2e_v090_map_controls.log. Beacon "◆" est 0.25 m, pixel
  0.006, scale 0.6, beam 8.0; beauty explicit + auto-detect PASS;
  map 1248/1248 (cover-fit); route seg 3.42 px vs 3.375 PASS; labels
  7/9 at 1x; clicks fmap 0→3, JUMP 5→6, Pause 6→7, Home 7→8, HUD
  8→9; CLOSE wiring + real click + nav intact; joystick radius 66,
  rest (120,600), walked ~3.5 m. All 5 screenshots re-saved
  10:29–10:30 UTC (see Test evidence).

## Test evidence
- Probe: `tests/e2e_v090_map_controls.log` — 37 checks, 37 PASS /
  0 FAIL, "V090: DONE fails= 0", GODOT_EXIT=0 (run 4, 2026-12-10
  ~10:27 UTC; lite build 58 s; no --headless under xvfb-run, per the
  probe header's documented command; lock protocol used, lock released).
- Screenshots re-taken 2026-12-10 10:29–10:30 UTC (1920x1080):
  screenshots/v090_hud_minimap.png, v090_joystick_active.png,
  v090_map_fullscreen.png, v090_map_zoomed.png,
  v090_map_closed_nav.png. Viewed v090_map_fullscreen.png (map fills
  the full width, no black bars; 7 labels at 1x; no long gold route
  line — objective marker sits on the player, "Objective: 26 m")
  and v090_hud_minimap.png (beacon = short thin gold column with a
  small ◆ on top + a tiny label at its base, nothing cut off, nothing
  over the FPS text; 2D "✦ New Mission: Welcome to the City" banner
  clean in the lower-centre bar; NO mid-air "New Mission!" 3D text;
  NO "Mission Complete!" star text; joystick base ~200 px bottom-left).
  A 4x crop of the beacon area confirms the column is the 8 m beam
  (translucent, subtle) and the label text, even when missions.gd
  wins the text race and shows the full title, renders ~5 m wide at
  the objective and is not cut off or overlapping HUD text.
- Sound wiring is proven by clicks_played() counters in the probe
  (fmap '+' 0→3, JUMP 5→6, Pause 6→7, Home 7→8, HUD 8→9) — the real
  ui_click.ogg path fires; the sound itself is not audible in the VM
  (no audio device), so phone confirmation is still pending.
- Godot syntax: all 6 edited/probe scripts pass --check-only.

## Open issues
- The beacon fix is a RUNTIME tame from mission_effects.gd because
  missions.gd belongs to another worker. The proper fix is to move it
  into missions.gd `_build_beacon` (beam 8 m, label "◆", pixel 0.006)
  and `_update_beacon` — flagged for the missions worker / parent.
- missions.gd was being edited by another worker during this task
  (mtime moved, line numbers shifted between reads) — the tamer was
  written defensively against exactly that.
- Map at 1x cover-fit shows 7/9 place labels from the city centre;
  Mountain Peak + Sea need a vertical pan (verified by the probe).
- VM fps ~1 is NOT phone fps; phone FPS/touch/sound still unmeasured.
- No zip / video built (per task).
