# v0.9.0 Update 3 — Worker 2 phase notes (world-visual fixes)

Worker: Update 3 W2. Scope: the 7 visual defects from the Update 2
review (honest look ~16%). Do NOT edit TEST_REPORT.md.

## Reference evidence (viewed before fixing)
- `screenshots/compare_v090_meadow.png` — giant faceted brown boulder
  dominates the right third; pink cherry-blossom crown floats cut-off
  at top-right, trunk hidden behind the boulder.
- `screenshots/compare_v090_jungle.png` — light-grey/pale slab at
  bottom-right; dirt path saturated red-orange.
- `screenshots/compare_v090_peak.png` — right cliff wall shows
  obvious horizontal stripe tiling; valley vista is good.
- `screenshots/compare_v090_town.png` — houses are coherent pink/teal
  districts (confetti gone) but flat slabs from above; no river/bridge.
- `screenshots/v090_water_closeup.png` — wave bands visible, NO
  shoreline foam at the sand edge; near-field water washed pale by
  fresnel sky reflection.

## Probes (identification)
- `tests/probe_u3_w2_terrain.gd` (headless, 9 s): terrain texture map
  around the jungle spot; height map around the meadow (max 13.5 m —
  NO terrain spike, so the meadow boulder is a PROP, not terrain);
  jungle path points sit 39 m / 52 m from the river centre (river
  mask fades out at 60 m) — path runs on the river's edge.
- `tests/probe_u3_w2_slab.gd` (headless): 10 m texture+height maps
  over x -2650..-2150, z -1300..-900. The pale "slab" area is the
  RIVER + its wide sand banks + a big rectangular DIRT clearing in
  the control map (sharp straight edges) rendered in the OLD pale
  red-blotch dirt texture — that is why it read as a grey-pink slab.
  No large rectangular texture patch exists in the control map.
- `tests/probe_u3_w2_world.gd` (xvfb, full build): dumps every big
  MeshInstance3D / MultiMesh instance near the meadow + a top-down
  shot `screenshots/u3w2_meadow_topdown.png`. FIRST run failed:
  main.gd/home.gd had parse errors from a CONCURRENT Update 3
  worker's mid-edit (W4 picture-button work: `EXPAND_IGNORE_SIZE`
  on TextureButton, `STRETCH_COVER`); that worker fixed them at
  ~17:39 Dhaka and all scripts now pass `--check-only`. Re-ran.
  **BOULDER IDENTIFIED**: one MultiMesh instance at
  (-1766.2, 11.6, 1765.7), scale 1.1, mesh AABB 32.3 x 18.0 x 31.9
  — that is the `big_old_tree` "AUTUMN orange hero tree" placed by
  `_place_cluster(..., Vector2(-1800,1800), 80.0, 1.0, 1.2, 216)`:
  a single 18 m tree with a 32 m wide brown canopy, 34 m from the
  beauty camera. It is a TREE, not a rock — but it reads as a giant
  brown boulder because the canopy is a huge faceted brown mass
  with no visible trunk from the camera. The probe also confirmed
  the moved cherries are now at (-1750,1830)/(-1700,1770) (AABB
  10.2 x 8.2 x 10.4). The probe's top-down ALSO exposed a
  self-inflicted bug (see Fixes 3/5): my first texture regen wrote
  256x256 images while all other terrain textures are 512x512 —
  Terrain3D logged "Texture ID 1/3 ... doesn't match size of first
  texture (512,512)" and rendered the terrain as a grey
  checkerboard. Fixed by regenerating at 512.

## Fixes
1. MEADOW BOULDER — the "boulder" is the `big_old_tree` hero tree
   (see Probes). `scripts/props.gd`: its meadow cluster moved from
   centre (-1800,1800) r=80 scale 1.0-1.2 to (-1600,1700) r=60
   scale 0.9-1.1 — 200+ m east of the beauty camera, a background
   autumn accent that can never dominate the frame. Verified in the
   after-shot: the tree is now a small distant orange tree at the
   frame's left edge; the village instance at (2920,1150) is
   untouched. Dump confirms it landed at (-1574.7,1674.3).
2. CHERRY BLOSSOM — `scripts/props.gd` `_place_v090_trees`: the two
   meadow cherries moved from (-1790,1810)/(-1820,1770) (10-15 m from
   the beauty camera, crowns cut off, trunks hidden) to
   (-1750,1830)/(-1700,1770) (50-100 m east, in the vista, whole
   trees with visible trunks). Verified: both cherries are whole
   pink trees in the after-shot (one reads as a brown-gold lower
   canopy with a pink crown — that is the cherry GLB's own shape,
   a tree, not a rock).
3. JUNGLE PATH COLOUR — `terrain/textures/dirt.png` regenerated
   (the disk PNG was stale: brick-red blotches; new avg RGB
   (101,73,47), plain brown, no red) via
   `tests/regen_u3_w2_textures.gd`; path vertex colours in
   `scripts/props.gd` (`_place_jungle_village` + `_dirt_road`) toned
   from red-brown (0.62,0.45,0.28) to neutral dirt brown
   (0.58,0.50,0.40)/(0.53,0.46,0.37). REGRESSION NOTE: the first
   regen wrote 256x256 images; Terrain3D requires all textures
   the same size and the rest are 512 — the terrain rendered as a
   grey checkerboard until regenerated at 512 (re-ran, verified
   all four textures 512x512). The dirt regen ALSO fixed the
   "slab": the pale slab was the big rectangular dirt clearing
   rendered in the old pale red dirt texture; it now reads as a
   brown dirt clearing (see jungle top-down). The planned control-
   map repaint (`tests/repaint_u3_w2_slab.gd`, written but NOT run)
   was therefore unnecessary — do not run it.
4. JUNGLE PATH REROUTE — `scripts/props.gd` `_place_jungle_village`:
   (-2650,-1650)->(-2540,-1650), (-2500,-1450)->(-2470,-1450) (now
   71 m / 82 m from the river centre, on dry land); the westernmost
   hut moved (-2520,-1480)->(-2440,-1470) to stay beside the path.
   Mirrored in `tests/generate_minimap.gd` `jpath`; minimap
   regenerated (`terrain/map_topdown.png`, 12:55 Dhaka) — the new
   path shows on the minimap. Verified in the jungle top-down: the
   brown path runs on green grass well east of the river.
5. PEAK STRIPED CLIFFS — `terrain/textures/rock.png` regenerated
   (old texture had horizontal `sin(y*0.25)` strata bands + brown-grey
   strata lerps = the brick-wall stripes; new texture is isotropic
   blotches + irregular crack ridges, avg RGB (124,119,114)).
   Both new textures pushed into the inline ImageTextures of
   `terrain/assets.tres` (`tests/regen_u3_w2_textures.gd`).
   Verified: the right cliff wall in the after-shot is smooth
   vertical rock with no horizontal banding; valley vista kept.
   Honest note: the cliff is now a smooth grey-blue gradient — the
   stripes are gone, but the rock detail is subtle at this
   distance/lighting; it reads as rock, not as detailed strata.
6. TOWN AERIAL — `tests/verify_v090.gd` both town `_aim` lines
   reframed from (-500,420,500) yaw -2.46 (grid only) to
   (300,450,2600) yaw 0.35 pitch -0.35 (town grid in frame, river +
   bridge ~35 deg left of centre). Roofs: NEW `MeshBuilder.
   add_gable_roof()` in `scripts/vegetation.gd` (triangular prism:
   two shaded slopes + gable ends, ridge on the long axis, small
   eave overhang); `scripts/props.gd` `_place_city_blocks`
   procedural houses now use it instead of the 4-seg pyramid cone
   that read as a flat diamond from above. Verified: the after-shot
   shows the river + bridge + sea + snow mountains AND the houses
   have clear 3D gable roofs (ridges, two-tone slopes) from above.
7. SHORELINE FOAM — `terrain/foam_mask.png` re-baked from terrain
   heights with the generator's exact formula
   (`tests/regen_u3_w2_foam.gd`; 15,698 nonzero px, ~the original
   14,793 — the first dilated version, 33,542 px, was too wide and
   the /tmp backup was lost when /tmp was cleaned);
   `shaders/water.gdshader`: multi-tap max sampling, ripple floor
   raised (never zeroes the foam), soft outer wash, core mix 1.0;
   sun glint 0.9 -> 1.15 + broad secondary glint (pow 18, *0.18).
   Water reflection stays a fresnel fake (honest limit). Foam
   verified by a RED-FOAM diagnostic (`tests/probe_u3_w2_foamred`,
   deleted after use): the foam block executes and the mask samples
   correctly, but the first version was a ~90 m wide striped wash
   (width from the dilated mask, stripes from the SPATIAL pulse
   sin(x*0.35+z*0.5)); fixed to a narrow solid band — re-baked
   mask (1-2 px), time-only pulse (0.85+0.15*sin(TIME*0.9)), no
   ripple term on the core. Final red test: a narrow solid band
   hugging the shoreline. In the final white water shot the shore
   reads as a white surf edge; at eye level it merges with the
   fresnel whitening (honest limit of this shader tier).
8. CLOUDS — `scripts/world.gd`: each cloud is now a group (main quad
   + smaller offset "puff" quad, same shared texture/material) so
   the silhouette has two lobes instead of one flat slab.
   `scripts/day_night.gd`: drift speed varies per cloud (4-10 m/s);
   cloud-material lookup fixed for the new group structure
   (first `Main` descendant). Verified in the after-shots: clouds
   read as layered white puffs, less flat than before. Honest
   limit: they are still billboards — softer/layered, not volumetric.

## BLOCKER FOUND + FIXED (W4 texture-quality system)
While verifying, every after-shot came out with the terrain as a
GREY CHECKERBOARD. Root cause, proven by isolation probes
(`tests/probe_u3_w2_iso.gd`):
- The isolated terrain (only `_build_terrain`, original inline
  textures, NO texture-quality swap) renders GREEN.
- Calling `assets.update_texture_list()` ALONE on that healthy
  terrain turns it checkerboard instantly.
- Applying W4's texture-quality swap at ANY level (High/Med/Low)
  then checkerboards it, and no later swap restores it.
- Applying the swap BEFORE the terrain node is assigned the assets
  renders GREEN (identical pixels to baseline).
So: Terrain3D builds its texture arrays once, at assignment; any
later `update_texture_list()` rebuilds them EMPTY. W4's system
called it on every build and every settings change, so EVERY
Update 3 run had a checkerboard terrain (W4's probe only measured
the bound texture width, never rendered a frame). Fix (W2, in
W4's files — W4 to review):
- `scripts/texture_quality.gd`: `apply_to_assets` now loads variant
  PNGs as Images (RGBA8 + generated mipmaps, the same shape as the
  working inline textures) instead of the imported
  CompressedTexture2D, and NO LONGER calls
  `assets.update_texture_list()` (commented, with the proof).
- `scripts/world.gd` `_build_terrain`: applies the texture quality
  to the assets BEFORE `terrain_node.assets = assets`, so the
  initial array build uses the chosen level.
- `scripts/world.gd` `apply_texture_quality`: no longer swaps the
  terrain assets at runtime (it only records the level + swaps the
  streamer's road materials, which are plain StandardMaterial3D and
  work at runtime). LIMITATION: a texture-quality change made
  mid-game now takes effect on the NEXT build/load for the terrain
  (roads change immediately). The setting still applies at build
  time from `home.texture_quality` (default Med).
- Verified: full after-shot run has green terrain at Med; the
  W4 perf probe's bind measurements are unaffected (it calls
  `apply_to_assets` directly and reads the bound sizes).

## After-shots (all taken with `tests/shots_u3_w2.gd`, Low geometry
## — see the OOM note below; terrain texture quality Med)
- `screenshots/v090_u3_meadow_fixed.png` — boulder gone, green
  meadow, whole cherry trees, distant autumn tree at frame edge.
- `screenshots/v090_u3_jungle_fixed.png` — brown path, no pale
  slab, river at frame edge, layered clouds.
- `screenshots/v090_u3_peak_fixed.png` — no stripes on the right
  cliff, valley vista kept.
- `screenshots/v090_u3_town_aerial_fixed.png` — river + bridge +
  sea + mountains in frame, gable roofs visible from above.
- `screenshots/v090_u3_water_foam.png` — blue sea offshore, white
  surf edge at the sand (foam proven solid by the red test;
  eye-level read merges with fresnel — honest limit).
- `screenshots/v090_u3_meadow_topdown.png` — no boulder, cherries
  as small pink canopies, river + riverside path at right.
- `screenshots/v090_u3_jungle_topdown.png` — river + thin sand
  fringe, brown path on dry land east of the river, brown dirt
  clearing (pre-existing control-map patch, now brown not pale).
- Extra diagnostics: `screenshots/u3w2_foam_steep.png` (steep
  shoreline), `screenshots/u3w2_foam_close.png` (eye-level surf),
  `screenshots/u3w2_iso_meadow.png` + `u3w2_iso_texq_*.png`
  (isolation proofs), `screenshots/u3w2_min_meadow.png`,
  `screenshots/u3w2_texq_high.png` (pre-fix checkerboard).

## Environment notes (for the next worker)
- The host is shared with other Update 3 workers; Medium world
  builds get OOM-killed (exit 137) when another worker's Godot
  runs at the same time (3 OOM kills this session). The after-shots
  were therefore taken at LOW geometry (quality 0) — all 7 W2 fixes
  are quality-independent, but the vegetation is sparser than the
  Medium reference shots. Re-shoot at Medium when the host is quiet
  if a pixel-matched comparison is needed.
- Headless import check: `godot --headless --editor --quit --path .`
  exits 0 with 0 script errors (re-run after the final edits).
- Do NOT run `tests/repaint_u3_w2_slab.gd` (slab fix was the dirt
  texture regen, not a repaint).
- Deleted after use: `shaders/water_test_red.gdshader`,
  `tests/probe_u3_w2_foamred.*` (red-foam diagnostic).
- Concurrent-worker caution: W4 was editing main.gd/home.gd while
  this worker ran; do not touch their files (home/loading/buttons).

## Still open / TODO
- Re-shoot the 7 after-shots at Medium geometry when the host is
  quiet (Low was used for OOM safety; fixes are proven but the
  vegetation density differs from the Medium references).
- The jungle dirt clearing (big brown rectangle, control-map patch)
  has sharp straight edges — pre-existing, not a W2 item, but it is
  the most artificial-looking terrain patch left in the jungle
  frame; a feathered edge would help if someone touches terrain.
- The water surface still shows a strong blue/white checker wave
  pattern at steep angles (pre-existing wave-normal aliasing, not
  a W2 item).
- W4 to review the texture-quality fix (pre-assignment swap +
  no runtime rebuild) and decide the UX for mid-game texture
  changes (currently: terrain textures apply on next load).
- No zip/video built (per task).
