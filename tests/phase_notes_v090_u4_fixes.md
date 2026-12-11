# v0.9.0 Update 4 Part A — fix notes (worker: fixes, NOT cars)

Scope: Update 3 OPEN items 1–7 only. Project `~/workspace/aaa-open-world/`.
Car files untouched (scripts/car_data.gd, scripts/drive_car.gd,
assets/cars/, car OGGs, garage car list, main.gd car-spawn code).
No zip / video built here (later worker). TEST_REPORT.md NOT edited.

## Reference evidence (viewed before fixing)
- `screenshots/v090_u3_meadow_vfy.png` — golden-brown bowl with a
  pink crown, floating centre-right with sky underneath.
- `screenshots/v090_u3_jungle_vfy.png` — big brown dirt rectangle,
  razor-straight edges, lower right.
- `screenshots/v090_u3_cinematic_mission_vfy.png` — apartment block
  under a giant green pyramid (~52 m wide over a ~10 m building).
- `screenshots/v090_u3_night_flashlight_vfy.png` — road uniformly
  dark blue, no warm pool/beam.
- `screenshots/v090_u3_water_foam_vfy.png` — whole near sea washed
  white; no distinct foam edge.
- `screenshots/v090_u3_beach_people_vfy.png` — empty white sand,
  people as dots at the horizon; sea band shows white streaks.
- `screenshots/v090_u3_town_vfy.png` — sea at top-left shows the
  steep-angle wave checker.

## Fixes (code)
1. **Board/minimap** — `scripts/mission_board.gd` `_place_panel`:
   panel right edge now stops 8 px short of the top-right column
   (was flush). `scripts/hud.gd`: the minimap pan is now an
   AtlasTexture REGION on a fixed 180x180 rect instead of a moved
   360x360 content rect — the rect IS the visible dial, so its
   global rect is always 180x180 and on-screen, and the board can
   never touch it at any viewport size or player position. Visible
   window is pixel-identical to the old pan (512 px of the 1024 px
   map, player-centred, clamped at the edges). Markers moved to
   dial-local coords (`_minimap_uv_to_local` /
   `minimap_uv_from_rect_pos`). `scripts/fullscreen_map.gd`:
   `_find_minimap` also matches the rect by name ("MinimapRect"),
   and the objective fallback converts through the HUD helper.
2. **Meadow bowl** — `scripts/props.gd`: the meadow `big_old_tree`
   cluster REMOVED entirely (the U3 move to (-1600,1700) did not fix
   it — the 32 m flat-bottomed canopy IS a bowl by shape; no sink
   can ground it). Village instance (2920,1150) kept. Meadow
   cherries (-1750,1830)/(-1700,1770) untouched.
3. **Apartment roof** — `scripts/props.gd`: `_merge_glb` now records
   the real footprint (`foot_w`/`foot_d`); `_roof_for` sizes the
   roof from the footprint (never from the pack AABB radius), and
   `_build_roofs` builds a footprint-sized GABLE (same roof the
   procedural block houses use) sunk 0.5 m into the building top.
   Root cause of the 52 m pyramid: `_build_roofs` passed `w*0.9`
   as `add_cone`'s RADIUS (so the cap came out 1.8*w across) on
   top of `w = radius*1.9` from the pack span.
4. **Flashlight** — `scripts/player.gd`: energy 3.0 -> 10.0, cone
   35 deg -> 24 deg, range 30 -> 45 m, lamp pitched 7 deg down so
   the pool lands on the road 8-20 m ahead, colour warmed.
5. **Water** — `shaders/water.gdshader`: fresnel pow 3 -> 4 and sky
   mix 0.35 -> 0.12 (threshold 0.25 -> 0.45) so near water stays
   deep blue; broad glint 0.18 -> 0.08; crest foam 0.18 -> 0.10;
   0.35-freq wave at half strength and the rip2 sin*sin product
   replaced by travelling waves (steep-angle checker); foam is now
   BANDED surf (travelling stripe modulates core 0.7-1.0 and the
   outer wash 0.06, was a flat 0.12 wash).
6. **Jungle dirt / clouds / beach** —
   - `tests/generate_terrain.gd` `_texture_for`: jungle dirt
     feathered (n2 band -0.70..-0.40 dithered; 20 m cells only
     55% core dirt); jungle-edge transition band (mask > 0.2)
     stays green with 25% dirt speckle; open steep-slope dirt
     dithered 60/40. `_map_color` jungle branch mirrors the
     feather. `tests/generate_minimap.gd` slope rule mirrors it.
   - Repaint (no full regen): `tests/repaint_u4_jungle.gd` applies
     the new rules to dirt samples in the jungle box and saves the
     terrain directory.
   - Clouds: `scripts/world.gd` — third quad per cloud (wide, low,
     soft alpha 0.5 base puff) + a soft shared material; 3 lobes
     per cloud instead of a flat slab + bump. Drift unchanged
     (day_night.gd per-cloud speeds).
   - Beach: `scripts/npcs.gd` BEACH_DEFS tightened around the
     volleyball court (-1750,2880): Maya (-2050,2720) ->
     (-1860,2830), Arman (-1500,2900) -> (-1680,2920); all five
     now within ~150 m of the court (was spread over 580 m).
7. **Texture quality** —
   - UX note in both settings UIs: Home picker hint now reads
     "Low = 128 px, no normal maps • terrain applies on next
     load" (`scripts/home.gd`); pause panel adds "Terrain textures
     apply on next load • GLB textures unaffected" (`scripts/hud.gd`).
   - GLB textures untouched: already documented in
     `scripts/texture_quality.gd` header (embedded in .glb, cannot
     be swapped) — no code change needed there.
   - `texture_quality.gd:74` warning: `_load_image_texture` now
     loads the IMPORTED texture (`load()` + `get_image()`) instead
     of `Image.load_from_file()` — same RGBA8 pixels (imports are
     lossless, compress/mode=0, no VRAM compression), same
     convert/mipmap/ImageTexture steps, so the Terrain3D array
     shape is unchanged. TO VERIFY with tests/verify_u3_texq.gd.

## Probes / verification
- `tests/probe_u4_diag.gd` — RAN 2026-12-10 ~15:07-15:13 Dhaka
  (PROBE_EXIT=0, 123 U4DIAG lines, log /tmp/u4_diag3.log).
  - World built in 115 s (Medium).
  - Templates: apartment 10.7 x 18.0 x 26.0 m (radius 13.0);
    school 26.0 x 12.0 x 25.9; mosque 31.4 x 20.0 x 41.6;
    village 31.3/24.2/34.5 x 6.0; big_old_tree 32.3 x 18.0 x 31.9.
  - Roofs: 44 entries, w = old max-span field (apartment 26.04,
    mosque 41.56, village up to 34.50). The shot runner now checks
    foot_w/foot_d instead (mosque is the widest legit span, 41.6 m).
  - big_old_tree: ONE instance left, at (2937.9, 16.1, 1266.9)
    (village) — meadow instance GONE. No cherry/sakura lines
    printed for the meadow box (buckets may key them differently;
    the meadow beauty shot decides).
  - Jungle dirt: 96 cells at 20 m sampling, bbox x -2580..-1400,
    z -1400..-400 (touches all edges of the probe map); dirt is
    SCATTERED singles (n2 patches + slope dirt), not one solid
    slab at this sampling. The 'sss' diagonal band is the river.
    Repaint box widened to x -2700..-1200, z -1500..-300.
  - Board/minimap: 1920 panel (200,40,720,640), minimap
    (992,65,180,180), overlap=false, on-screen=true. 1280:
    identical rects, overlap=false, on-screen=true. Screenshot
    v090_u4_board_1920.png viewed: panel ends well clear of the
    dial, minimap fully on-screen. ITEM 1 PASS (numbers + visual).
  - Flashlight: energy=10.0 range=45 angle=24 atten=1.0,
    global_basis_z=(0, 0.169, 0.986) (cone forward + slightly
    down, correct), pos=(0, 11.92, 1099.8). BUT the pixel paradox:
    OFF road-centre (0.110, 0.314, 0.469) vs ON (0.012, 0.011,
    0.043) — ON is 10x DARKER, and the ON shot shows no warm
    pool (road black, only yellow dashes visible).
  - Flashlight mini-probe `tests/probe_u4_flash2.gd` (cycle FROZEN,
    env values printed): OFF time=22.0 sun=0.18 ambient=0.18
    sky_top=(0.015,0.03,0.08) flash=0.0, centre (0.145,0.328,
    0.454); ON identical env values, flash=10.0, centre (0.142,
    0.320, 0.437), near-road (0.070,0.259,0.431) vs OFF (0.072,
    0.267,0.445). So with the clock frozen the environment does
    NOT change and the lamp adds ZERO visible light — the diag
    probe's 10x-dark ON frame was a capture glitch (bad frame at
    ~1 fps), not the lamp. ROOT CAUSE (from main.tscn + the diag
    global_pos): the lamp was a child of Head at (0,-0.1,-0.2),
    but Head sits at the player's FEET (Head has no offset; the
    Camera3D is at +1.62 inside Head) — the lamp was at ANKLE
    height, 0.1 m UNDER the ground (lamp y 11.92 = ground 12.02
    - 0.1), firing its cone into the dirt; only the cone's faint
    top edge grazed the road. FIX in scripts/player.gd: the lamp
    is now a child of the CAMERA (eye height 1.62 m) and energy
    raised 10 -> 25 so the warm pool reads against the 0.18
    moonlight. To be re-verified by tests/shot_u4_fixes.gd.
  - Beach: 7 people, all near the court (-1803,2706)..(-1650,2820)
    plus 2 volley players at (-1755/-1745, 2880). ITEM 6 beach
    placement confirmed in data.
- `tests/repaint_u4_jungle.gd` — RAN headless (exit 0):
  dirt_before=12535 repainted=5196 kept=7339 dirt_after=7339
  (41% of the dirt in the box x -2700..-1200, z -1500..-300
  removed/feathered; the rest is the dithered new-rule dirt).
  Terrain directory saved.
- `tests/generate_minimap.gd` — RAN headless (exit 0): minimap
  regenerated and saved res://terrain/map_topdown.png (the HUD
  minimap now matches the repainted control map).
- `tests/shot_u4_fixes.gd` — roof check fixed (max <= 42 m, plus
  an apartment 10.7x26.0 fit check). Not yet run (lock held by
  the car worker again since 15:28).
- `tests/verify_u3_texq.gd` — builds the world once at
  --level=1 (Med), logs bound albedo width + normals, samples
  the meadow/town shots for checkerboard. Not yet run (lock).

## Lock / parallel-worker notes (2026-12-10)
- The .godot_run_lock found at 14:24:40 UTC was STALE: no Godot
  process observed across 6 checks over ~20 min, no project file
  activity, and the car worker's own runner
  (tests/run_cars_world.sh, PID 2297) was WAITING on that same
  lock (not holding it). Removed it and immediately re-acquired
  (14:53:27 UTC) so no two Godot runs could overlap; the car
  worker's waiter then waited on MY lock instead.
- My first probe run died on the car worker's in-progress main.gd:
  it references CarManager (new, scripts/car_manager.gd, created
  14:17) but .godot/global_script_class_cache.cfg was last
  written 13:01 and had no CarManager entry, so main.gd failed
  to parse and the probe's _ready aborted (log /tmp/u4_diag2.log).
  Fixed by a headless editor rescan (--headless --editor --quit,
  60 s): cache rewritten 15:05:44 with CarManager at line 19.
  This unblocks the car worker's test too (it loads main.tscn).
  The probe was re-run after the rescan and passed.
- The car worker holds the lock since ~15:14 for their car test
  (Goblin/Roma/Porsche/Jeep); their Godot was on car 2 (Roma) at
  ~15:20. My repaint / minimap / shots / texq runs wait for it.

## Files changed (so far)
- scripts/mission_board.gd, scripts/hud.gd, scripts/fullscreen_map.gd
- scripts/props.gd, scripts/player.gd, scripts/npcs.gd, scripts/world.gd
- scripts/home.gd, scripts/texture_quality.gd
- shaders/water.gdshader
- tests/generate_terrain.gd, tests/generate_minimap.gd
- tests/probe_u4_diag.gd/.tscn, tests/shot_u4_fixes.gd/.tscn,
  tests/repaint_u4_jungle.gd/.tscn (new)

## Meadow bowl — IDENTIFIED + FIXED (2026-12-10 ~16:15 UTC)
- The golden bowl was STILL in v090_u4_meadow.png AND in
  v090_u3_texq_med_meadow.png (15:50) after the big_old_tree
  removal. The shot-runner check (0 big_old_tree in the meadow
  box) passed, so the bowl was never a big_old_tree.
- Identification: the bowl sits directly under the pink cherry at
  (-1750, 1830), 58 m ESE of the meadow camera (-1800,1800),
  yaw -1.85 — ~150 px wide in frame = ~8.5 m across at that
  distance. The meadow probe only dumped _mm_buckets (MultiMesh);
  the cherries are _inst records, so the probe never saw them.
- Root cause: cherry_blossom_tree.glb is NOT a tree — it is a
  garden DIORAMA (535 nodes, 269 meshes): "Tree Base", "Cliff",
  "Garden Stones", "Lamp", "Leaves on the floor". Its wide
  golden-brown faceted "Tree Base" mound (~9 m across) IS the
  golden bowl; the pink blossom grows out of its top. Verified
  by parsing the GLB JSON chunk (Python, no Godot run):
  node names listed above; wide flat accessors ~19 units across.
- Fix (scripts/props.gd, cherry block ~line 1841): the 7 fixed
  cherry placements (2 meadow, 3 village, 1 frontage (40,1400))
  now use templates["sakura_tree.glb"] — same 9 m pink tree,
  clean bark + canopy only, no diorama base. The
  cherry_blossom_tree template stays in the table (old probes
  reference it); it is just no longer placed.
- Verification pending: re-run tests/shot_u4_fixes.tscn (lock
  held by the car worker since 16:09, probe_bridge_drive.tscn)
  and confirm the meadow frame has no golden bowl; the pink
  cherries should read as whole trees on the ground.

## FINAL VERIFICATION — shot runner re-run 3 (2026-12-10 ~16:51-17:00 UTC)
- Lock: acquired 16:41 (after the car worker's probe_bridge_drive
  run ended ~16:39; the earlier 30-min lock-wait loop was cut
  off by a runtime restart at ~16:41 — no lock was held at that
  point, NO_LOCK + no Godot process on recovery, so I re-acquired
  cleanly). Released after run 2; re-acquired 16:51 for run 3;
  released 17:00. No concurrent Godot runs at any point.
- Run 2 (16:41-16:50, log /tmp/u4_shots2.log, saved as
  tests/e2e_v090_u4_fixes_run2.log): SUMMARY pass=15 fail=0.
  Flashlight ON [0.718, 0.582, 0.440] vs OFF [0.139, 0.342,
  0.503] — warmth R/B = 1.63 (was 1.08 in run 1, threshold
  1.15): the energy-35 + warmer-colour fix PASSES numerically.
- Run 2 screenshot review (all viewed personally):
  * meadow: GOLDEN BOWL GONE. The cherry at (-1750,1830) now
    reads as a whole pale-lavender sakura tree with a visible
    trunk standing on the ground; the second cherry (x~490) too.
    Item 2 PASS.
  * night_flashlight: big warm cream elliptical pool on the road
    ahead, clearly distinct from the blue night. Item 4 PASS
    (no volumetric beam in the air — pool only — noted).
  * roof (new aim 400,420 eye 25 pitch -0.30): all gables fit
    their buildings; no oversized pyramid anywhere in the
    neighbourhood; data check max 41.56 m / apartment 10.7x26.0.
    Item 3 PASS.
  * beach_close (new aim -1750,2905 yaw 0.0): 4 figures visible
    as standing people (~50 px, head+body) around the net, white
    volleyball in the air, palms + lighthouse rocks. They read as
    people, not dots — but they are dark backlit silhouettes and
    the foreground is 25 m of empty sand. Item 6 beach PASS
    (marginal; composition residual noted).
  * water_foam: near sea is DEEP BLUE (pale wash gone); shoreline
    foam is a narrower banded edge with white oval surf patches,
    no texel grid, no flat wash. Item 5 PASS (marginal; white
    oval patches on the near water still broad).
  * jungle: dirt is patchy irregular clearings + a winding path,
    no straight-edged rectangle; clouds are soft layered puffs.
    Item 6 jungle/clouds PASS. (Jungle tree leaf-cards still
    smear horizontally at some angles — pre-existing, not the
    dirt item.)
  * town: dense blocks, all roofs fit, river + sea deep blue,
    no white checker pattern. No regression.
  * board (run 2): the shot caught the panel CLOSED — the runner
    closed it in _check_board before the shot. Rect data still
    passed (see below). Runner bug, fixed for run 3.
- Run 3 (16:51-17:00, log /tmp/u4_shots3.log, saved as
  tests/e2e_v090_u4_fixes.log): runner fixed to re-open the board
  before the board shot (tests/shot_u4_fixes.gd). SUMMARY
  pass=15 fail=0 again. v090_u4_board.png (16:57) now shows the
  MISSIONS panel OPEN (720x640) ending well clear of the minimap
  dial, which sits fully on-screen top-right with a clear gap.
  Item 1 PASS, visually confirmed in the final run.
- Per-item verdicts (see final report for the full table):
  1 board/minimap PASS, 2 meadow bowl PASS, 3 roof PASS,
  4 flashlight PASS, 5 foam PASS (marginal), 6 jungle/clouds/
  beach PASS (beach marginal), 7 texture-quality PASS
  (UX notes added; load()+get_image() fix verified at Med,
  bound albedo 256, normals present — see texq run 15:50).
- Residuals / open (for the coordinator's E2E, not blockers):
  * Beach people are backlit dark silhouettes; foreground sand
    is empty for 25 m. A closer aim (10 m) would read better.
  * Foam white-oval patches on the near water still broad.
  * Flashlight shows a pool, not a volumetric beam in the air.
  * Jungle leaf-cards smear horizontally at some angles.
  * Board panel covers the HP/ST mission-status panel while
    open (modal overlay — expected, not the minimap item).
  * VM fps ~1 (llvmpipe) is NOT phone fps; no APK; phone
    FPS/touch/sound unmeasured.
- No zip/video built. TEST_REPORT.md not edited. No car files
  touched. Car worker's runs (probe_bridge_drive) overlapped in
  time but never in Godot execution (lock respected both ways).

## Files changed (final, all under ~/workspace/aaa-open-world/)
- scripts/mission_board.gd, scripts/hud.gd, scripts/fullscreen_map.gd
- scripts/props.gd (incl. the cherry->sakura bowl fix, ~line 1841)
- scripts/player.gd, scripts/npcs.gd, scripts/world.gd
- scripts/home.gd, scripts/texture_quality.gd
- shaders/water.gdshader
- tests/generate_terrain.gd, tests/generate_minimap.gd
- tests/shot_u4_fixes.gd (board re-open fix + roof/beach aims)
- New: tests/probe_u4_diag.gd/.tscn, tests/shot_u4_fixes.gd/.tscn,
  tests/repaint_u4_jungle.gd/.tscn, tests/probe_u4_flash2.gd/.tscn,
  tests/probe_u4_meadow.gd/.tscn
- Logs: tests/e2e_v090_u4_fixes.log (run 3),
  tests/e2e_v090_u4_fixes_run2.log (run 2)
- Terrain data: terrain/ control map repainted (jungle feather),
  terrain/map_topdown.png regenerated.
