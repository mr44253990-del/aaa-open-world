# Phase notes — v0.7.0 W1: HERO ASSETS + SHADOWS + REAL GROUND + JUNGLE DENSITY
Worker W1. Project: ~/workspace/aaa-open-world/ (Godot 4.7.2). Date: 2026-12-10.
Baseline: v0.6.0 overall look ~12% vs the 4 photorealistic references
(town ~15%, meadow ~12%, peak ~9%, jungle ~10%).

## What changed

### 1. Hero assets integrated (sess-2986115311, 24 files, 84 MB, verified on disk)
All 18 GLBs verified: glTF magic bytes, sizes match the download report,
tri counts via `tests/probe_v070_hero.gd` (headless, 0 errors).
16 of 18 placed; 2 dropped (see below). `CREDITS.md` has the full table
("Hero round v0.7.0 — batch 4") with probed tris, "author: not in file"
(no author names are embedded in any GLB), licences CC Attribution,
plus the PBR table (CC0) and the Snow015 rejection.

- **7 hero houses** (hero_house_1/2/3/4/5/sweet/small; 1979–4742 tris)
  replace procedural coloured boxes in the CITY CENTRE: inner core
  (|x|≤300, z 600–1800) is now 65% GLB (was flat 12%), outer core 25%.
  City-centre GLB pick: barn <0.45, medieval <0.68, farmhouse <0.79,
  HERO <0.97 (18% share, round-robin, quality-scaled so Low/Med fall
  back to barn), log cabin else. No `_roof_for` caps on GLB houses.
  Turntable proof: hero_house_2 (blue-tile cottage, glowing windows)
  and hero_house_small (blue porch house) render beautifully.
- **hero_house_forest DROPPED** (was 10,351 tris): turntable proof shows
  a full DIORAMA — house + tower + trees + garden on a thick platform
  slab — the same platform bug as autumn_house. Removed from
  `PROP_DEFS` and `HERO_HOUSES` (7 houses now). File stays in
  `assets/sketchfab/` unplaced.
- **Fruit trees**: apple (25 jungle / 20 village / 10 city, 2532 tris,
  red apples visible), orange (40/25/15, 508 tris), papaya (6 jungle
  village / 4 village core / 4 herbs, 7975 tris, leafy only — no fruit
  per its author). **Lemon is NOT a tree**: turntable proof shows a
  potted lemon SAPLING in a red pot — placed at 0.08 scale (~0.64 m)
  as 3 potted plants beside the market stalls, never as an 8 m tree.
- **Flowers**: hero_flowers_pack (real tulip/flower heads, 7200 tris)
  6 fixed in the meadow close-up frame + 4 village core;
  hero_flowers_pack2 (216 tris) 400 meadow + 200 village + 300 map-wide.
- **Street props**: hero_street_lamp 12 fixed (village market, jungle
  path, coast, city plaza); hero_traffic_light 8 at intersections near
  spawn (renders WHITE/untextured — 0 textured surfaces, 1 flat;
  reads as a white pole, acceptable); hero_fire_hydrant 4 on main-street
  sidewalks (13,812 tris, renders beautifully — red body, gold top,
  chains). **hero_traffic_sign.glb DROPPED**: 7206 tris for a 9.8 m-wide
  multi-sign pack + author-reported texture problem.
- **Village centre densified**: house_single 16→24, houses_free 6→10
  at (2920,1150); new approach cluster at (2750,950); medieval/farmhouse
  4→6, barn 3→5, log 2→3; mango grove 10→16; banana 4 + coconut 6 at
  village core.

### 2. Shadows (scripts/world.gd sun block ONLY, lines ~130–240)
- Sun rotation (-58,-135) → (-50,-135,0) (longer shadows); shadow mode
  ORTHOGONAL → `SHADOW_PARALLEL_4_SPLITS` (note: `SHADOW_PARALLEL_SPLIT`
  does not exist in Godot 4.7 — confirmed via binary strings);
  max distance 800→600; splits 0.08/0.25/0.5; `shadow_blur` 1.0→2.0;
  new `shadow_opacity` 0.85. SSAO enabled (intensity 0.7, radius 1.2,
  power 1.0) — no-op in the Compatibility (GLES3) renderer the VM
  uses, takes effect on phone (Forward+/Mobile).
- **In-game shadow status: UNVERIFIED.** The probe logs
  `shadow= false` at build: the FPS Booster disables shadows at VM
  1 fps (correct behaviour — booster-off must keep working, and it
  does). The turntable probe (same sun settings, no booster) PROVES
  the config renders soft shadows: clear soft shadows under the apple
  tree, hero houses, hydrant and traffic light. The final verifier
  must check shadows on the phone (higher fps) or with the booster off.
- Quality/booster code in world.gd untouched (another worker owns it);
  flag: the quality worker may want to gate SSAO on quality.

### 3. Real ground textures — PBR + a real bug found and fixed
- 6 AmbientCG CC0 1K-JPG sets verified (11 files each); albedo+normal
  copied to `terrain/pbr/`. Albedo means: Grass005 (101,132,44),
  Ground111 dirt (146,120,99), Asphalt033 (86,82,72), Rock064
  (117,109,71), Ground054 sand (156,139,110), Snow015 (155,159,142).
- **Snow015 REJECTED**: patchy snow over green grass + brown leaves —
  would turn white peaks mottled green-brown. Snow stays procedural.
  Rock064 is a mossy coursed-stone wall texture (not a natural rock
  face) — used anyway, reads as rocky strata with moss at terrain scale.
- Albedo darkening via texture-asset `albedo_color` (not baked):
  grass ×0.50, dirt ×0.80, sand ×0.90 (grass went 0.65→0.50 after the
  turntable still read lime at 0.65). uv_scale: grass 0.25, dirt 0.20,
  sand 0.15, rock 0.20, asphalt 0.18; normal_depth 0.7/0.8/0.5/1.0/0.6.
  Snow/jungle/drygrass stay procedural (512/384/256 px, blade-streak +
  speckle improvements).
- **BUG FOUND BY THIS PHASE (critical, fixed)**: the first PBR regen
  mixed texture sizes/formats — 1024 px PBR (RGB8) with 512/384/256 px
  procedural (RGBA8) — and Terrain3D builds ONE Texture2DArray per
  list, so all albedos must share one size+format and all normals one
  size+format. The array build failed silently and the WHOLE terrain
  rendered WHITE (jungle floor) / GREY (village/meadow, = albedo_color
  only). Proved by: `tests/probe_v070_pixel.gd` (real colours, no
  override) reading (1.00,1.00,1.00) jungle / (0.66,0.66,0.66) meadow,
  while the original `tests/probe_pixel.gd` (distinct albedo_colour
  overrides) rendered the exact override colours — control map + slots
  + shader all fine, the texture images were the failure.
  **Fix**: all albedos + normals resized to 512 px RGBA8 in
  `tests/regen_textures_v070.gd` before saving. `terrain/assets.tres`
  223 MB → 107 MB (also much faster/lighter to load). Re-probed:
  jungle (0.20,0.36,0.14) green, village (0.28,0.36,0.11) green,
  meadow (0.28,0.36,0.12) green, coast sand (0.76,0.68,0.55) tan,
  city street (0.48,0.45,0.40) asphalt, peak (1,1,1) snow — all correct.
  In-game screenshots confirm: green jungle floor, green meadow with
  real blade detail, green city lawns, textured sand beach.
- `tests/regen_textures_v070.gd` (headless, exit 0) + editor re-import
  (exit 0, 0 errors) after each regen. All 8 PNGs now 512×512 RGBA.
  Terrain3D warns "Texture 'assets' size is not power of 2" — benign
  (was the 384 px drygrass; now all 512, warning may persist from the
  old import — harmless).

### 4. Jungle density (scripts/props.gd + vegetation.gd)
- props: jungle_tree 45→50, banana 85→95, bamboo 160→260, fern
  300→400, oak 120→200, bush_simple 350→600, bush_buxus 150→250,
  mango jungle 15→25; herbs-core clusters up + new fruit grove
  (mango 12 + coconut 8) at (-2300,-1300); jungle-village grove up +
  new coconut 8 + bush_buxus 40. No snow pines in jungle.
- Canopy layer: top spacing 11→9 m, understory 16→13 m
  (~17k instances, ~100k tris).
- vegetation.gd: new `_near_street_band` (14–24 m verge beside city
  streets + coast highway); roadside grass boosted to
  `grass_p = max(grass_p, 0.75 * density_scale)` on BOTH sides of every
  city street + coast highway; jungle undergrowth bush probability
  0.10 → 0.10 + jungle*0.08, second-tuft 0.30 → 0.30 + jungle*0.15.

### 5. Minimap
- `tests/generate_minimap.gd` mirrors the tiered `_city_glb_at` rule
  (0.65/0.25); re-run headless, `terrain/map_topdown.png` regenerated
  and VIEWED: the town core is now a dense brown-red mass of 2 px
  GLB-house dots (was sparse 1 px roof dots) — the painter is in sync.

## Tri counts (probe runs, `tests/e2e_v070_hero.log` / /tmp/probe_v070*.log)
- Template probes: hero houses 1979–10351 tris (forest 10351 dropped);
  apple 2532, orange 508, lemon 14275, papaya 7975, flowers pack
  7200, pack2 216, street lamp 852, traffic light 4128, hydrant 13812.
- Full build (Medium placement, 83 templates): TOTAL props
  20,068 instances / **9,726,624 tris** / 1106 nodes (was 9,818,965
  with the forest house; v0.6.0 High whole-game total was 5.82M —
  this phase adds ~4M prop tris on Medium; High will be higher).
  Per chunk: city core (4,4) 277 inst / 602,670 tris; jungle (1,2)
  7443 / 1,567,516; meadow (2,5) 2554 / 967,234; village (6,5)
  907 / 535,202.
- Tour render (Ultra streaming, 30–49 chunks loaded): jungle_path
  7,068,714 prims, jungle 6,425,442, field_meadow 4,540,518,
  city_core 3,078,553, coast 420,879. VM fps 1.0 throughout
  (llvmpipe, NOT phone fps).

## Verification performed (all viewed personally)
- 26 turntable shots (`screenshots/v070_turn_*.png`): hero houses,
  apple/lemon/orange/papaya, flowers, traffic light, hydrant, lamp —
  all render; found the forest-house diorama + lemon potted plant.
- 11 in-game shots ×2 runs (`screenshots/v070_*.png`, 1920×1080):
  ground_closeup, field_meadow, city_spawn, city_core, topdown_city,
  jungle, jungle_path, village, village_market, shadow_city, coast.
  Run B (Medium) caught the white/grey terrain bug; run C (after the
  512 fix) verifies the fix in-game.
- Pixel probes: `tests/probe_v070_pixel.gd` (real colours) +
  original `tests/probe_pixel.gd` (override colours) — both DONE.
- `tests/probe_v070_assets.gd` hangs headless (223 MB .tres parse) —
  abandoned; slot data verified via the pixel probe instead.
- Compares rebuilt: `python3 tests/make_compares.py v0.7.0` —
  compare_town/meadow/jungle use v0.7.0 shots; **compare_peak reuses
  the v0.6 mission_peak shot** (peak not retaken by this probe).
- All edited scripts `--check-only` clean (0 errors): props.gd,
  vegetation.gd, world.gd, regen_textures_v070.gd, probe scripts.
  (One transient failure: missions.gd was mid-edit by another worker
  with parse errors; it was fixed by that worker, not by me.)

## Honest look-scores vs the 4 references (by how the picture looks)
- Meadow ~20–22% (was ~12%): real PBR grass with blade detail, real
  flower heads, grass tufts, trees — but flowers sparser than the
  reference, grass shorter/flatter, trees still low-poly blobs.
- Town ~20% (was ~15%): dense green town from above, real lawns and
  asphalt streets — but houses still uniform boxy low-poly, no river/
  bridge, no cars, no varied roof shapes.
- Jungle ~18% (was ~10%): dense green floor + dirt path + palms +
  fruit trees — but canopies still flat blobs, no village huts in
  frame, no dappled light.
- Peak ~9% (unchanged): not this phase's work; compare reuses v0.6.
- **Overall ~18–20% (was ~12%)** — real progress, biggest single gain
  is the ground (was flat grey/white, now real textured green/sand/
  asphalt), then jungle density and real hero houses. Still NOT
  photo-real, NOT AAA: everything is still stylised low-poly with
  flat colours and (in the VM) no cast shadows.

## What is still weak / not done
- Cast shadows NOT verified in-game (booster off at VM 1 fps; turntable
  proves the config renders soft shadows; needs phone or booster-off
  check by the final verifier). SSAO unverifiable in the VM
  (Compatibility renderer no-op).
- Hero houses are real but small (7–9 m) at city scale — from 68 m up
  the city still reads as coloured boxes; street-level hero-house
  shots would show them better (not taken).
- Traffic light is untextured white; lemon is a potted plant, not a
  tree; no jackfruit/guava/villa/townhouse/apartment/school/cafe exist
  in the batch (never claimed).
- Grass is dark saturated green — good, but the drygrass/dirt patches
  are subtle; the meadow could use more flower density at eye level.
- Phone FPS / touch / sound unmeasured (VM fps 1.0 is llvmpipe).
- OOM risk: the first two probe attempts were OOM-killed (VM 8 GB,
  sibling workers running); the successful runs needed a quiet VM
  (~4.4 GB free). The 512-texture fix cut terrain memory a lot, but
  the prop total (9.7M tris Medium) is up ~4M vs v0.6 — the final
  verifier should watch RAM on High.
- `tests/probe_v070.gd` ran at Ultra streaming during run C (HUD
  shows Ultra, 30–49 chunks) though the build is Medium placement —
  the probe's quality setting drifted (possibly edited by the settings
  worker); the numbers above are as logged.

## Files changed (mine only)
- `scripts/props.gd` — tiered city GLB rule, hero pick, village/jungle
  density, `_place_v070_hero`, 16 new PROP_DEFS, forest + traffic-sign
  drops, lemon as potted plant.
- `scripts/vegetation.gd` — `_near_street_band`, roadside grass boost,
  jungle undergrowth boost.
- `scripts/world.gd` — sun/shadow block ONLY (rotation, PSSM4, max
  distance, splits, blur, opacity, SSAO).
- `terrain/` — `textures/*.png` + `assets.tres` + `material.tres`
  regenerated (PBR grass/dirt/sand/rock/asphalt + procedural
  snow/jungle/drygrass, all 512 px RGBA8); `terrain/pbr/*.jpg` (10
  files); `terrain/map_topdown.png` regenerated.
- `tests/` — new: probe_v070_tris, probe_v070_hero, regen_textures_v070,
  probe_v070, probe_v070_turntable, probe_v070_pixel, probe_v070_assets
  (+ .tscn for each); updated: generate_minimap.gd (tiered rule).
- `CREDITS.md` — hero batch 4 table + PBR table + drops.
- `screenshots/` — v070_*.png (11 in-game ×2 runs + 26 turntable),
  compare_*.png rebuilt v0.7.0.
- NOT touched: missions/mission_effects/streaming/hud/home/npcs/
  save_system, TEST_REPORT.md, the project zip.
