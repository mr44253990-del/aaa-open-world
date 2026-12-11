# v1.0.0 Update 3 — Worker 2 (Part B): No Floating Vegetation + Meadow Camera
## Section for TEST_REPORT.md (coordinator: merge this in; do NOT append to TEST_REPORT.md from this worker)

**Worker:** W2 (vegetation + meadow camera). **Date:** 2026-12-11 (Dhaka).
**Scope:** all vegetation in all zones grounded; meadow compare camera moved off the playground;
jungle seam verdict. **Result: DONE — recensus 0 floaters / 0 buried over 10,643 MultiMesh
vegetation instances (was 303 floating).**

## 1. The fix (one root cause, one edit)

**File changed:** `scripts/props.gd`, `_merge_glb()` (per-group loop, after the mn/mx corner loop).

**Root cause:** `_merge_glb` rebased merged GLB vertices by the AABB-**corner** minimum y
(`mn.y`). A rotated sub-mesh's AABB corner dips **below** its real lowest vertex, so the
rebase lifted the whole merged template by (true vertex min − corner min) × scale.
Placement then put the template origin at `ground_y − 0.1`, so the trunk base floated.

**Measured (audit `tests/probe_v100_u3_w2_veg2.gd`, log `tests/probe_v100_u3_w2_veg2.log`,
run on the pre-fix build):**

| Template | min_vertex_y (merged units) | Effect |
|---|---|---|
| `pine_tree.glb` | **1.719** | **294/294 instances floating, worst clearance 2.48 m** (scale 1.5) |
| `willow_tree.glb` | **0.573** | **9/14 instances floating, worst clearance 0.61 m** |
| `tree_unknown.glb` | 0.270 | 0.22–0.35 m float (below the 0.5 m census threshold) |
| `bush_simple.glb` | 0.045 | negligible |
| `hero_flowers_pack.glb` | 0.014 | negligible |
| all other 38 veg templates | 0.000 | clean |

Map-wide census (pre-fix): **10,643 MM veg instances, 303 floating > 0.5 m, 0 buried.**
Zone centres (350 m): meadow 2 floaters (both willow, clr 0.60–0.61), jungle 0,
village 0, mountain 14 (pine, clr up to 2.47), coast 0.

**Fix:** after the corner loop, compute the **true** minimum transformed vertex y over the
group's items and set `mn.y = vmin_y` before the rebase. Corner mn.y is always ≤ the true
vertex min, so the merged mesh only ever moves **down** toward the ground, never up;
`h_raw` shrinks so the merge scale grows and the final height still hits its target
(pine becomes 12.0 m tall instead of 9.38 m, base at y=0). Houses also use `_merge_glb`
— the shift only ever grounds them more. No placement code changed; no instance moved
or hidden.

**Verification (after run `tests/shot_v100_u3_w2_after.gd`, log
`tests/shot_v100_u3_w2_after.log`):** template min-vertex-y check — no template above
0.05; **recensus: total 10,643, floating > 0.5 m = 0, buried < −1 m = 0. Pass 9 / fail 0.**

**Side effect to know:** because `h_raw` shrinks, affected templates get slightly larger
(merged scale up ~5–28%): pine 9.38 → 12.0 m tall, willow 11.34 → 12.0 m. This is the
intended target height (`target_h`), so it is correct — but it means before/after shots
differ by a rescale + drop, not a pure vertical shift (see §4).

## 2. Golden-bowl flower bush — GONE (re-verified)

- Code: `cherry_blossom_tree.glb` (a garden diorama: "Tree Base" mound ~9 m across — that
  was the golden bowl) was already swapped to `sakura_tree.glb` in v0.9.0 Update 4 and is
  no longer placed anywhere; the meadow `big_old_tree` instance was also removed then.
- Visual: the new meadow compare shot (`screenshots/compare_v100_u3_meadow.png`) and the
  old-camera after shot show **no golden bowl, no pink flower bush on a mound** anywhere
  in the meadow. The meadow's worst v0.9.0 defect is confirmed gone.

## 3. Meadow dark rosette plants — identified, grounded, NOT a floater

The dark teal star-shaped plants scattered in the meadow are a variant inside
`grass_pack_9_vars.glb` (229 instances within 60 m of the old meadow camera; template
min_vertex_y = 0.000, so they sit on the ground). They read as odd black stars at
distance, but that is an art issue, not floating vegetation — out of scope for this round.

## 4. Before/after shots (Medium, 1920×1080, all viewed)

| Pair | Before | After | Verdict |
|---|---|---|---|
| Pine (mountain) | `screenshots/v100_u3_veg_pine_before.png` | `screenshots/v100_u3_veg_pine_after.png` | **Proven.** Camera (480,0,-3251) yaw -1.57 pitch +0.10 eye 2.0, looking east along the flat bench. Target pine `pine_tree.glb` at (544,257,-3251), scale 1.49, clr 2.47. BEFORE: bare trunk hangs in the air, gap under it. AFTER: trunk reaches the ground, tree taller/fuller. Cropped side-by-side: `screenshots/v100_u3_veg_pine_target_compare.png`. Note: the bright light-green pine in the foreground of both frames is a *different* (never-floating) species — it correctly does not move. |
| Pine backup angle | `screenshots/v100_u3_veg_pine_before_b.png` | `screenshots/v100_u3_veg_pine_after_b.png` | **Inconclusive.** Steep up-shot (500,-3230) pitch +0.70 shows a palm-like tree under a cliff face, not the target pine. Kept on disk; not used as evidence. The first pine cameras (500,-3200 eye 8 / 480,-3180 eye 15) showed only a grass slope — the pine is 48–58° above horizontal from there, above the frame — and were replaced by the bench camera. |
| Willow (meadow/river) | `screenshots/v100_u3_veg_willow_before.png` | `screenshots/v100_u3_veg_willow_after.png` | **Proven.** Camera (-1795,0,1655) yaw -2.32 pitch -0.05 eye 1.7. BEFORE: willow at (-1779,1670) clr 0.60, trunk base visibly lifted. AFTER: trunk planted, foliage hangs to the ground. (Pixel diff is confounded by drifting clouds + regen texture repaint; the census is the proof.) |
| Meadow, OLD camera | `screenshots/v100_u3_veg_meadow_old_before.png` | `screenshots/v100_u3_veg_meadow_old_after.png` | **Playground untouched.** Both frames still show the swing's red posts filling the foreground — the playground was NOT moved or deleted. |
| Meadow, NEW camera | `screenshots/v100_u3_veg_meadow_new_test.png` (+ `..._test2.png` candidate B) | `screenshots/compare_v100_u3_meadow.png` (+ `screenshots/v100_u3_veg_meadow_after.png`, same aim) | **Clean.** No posts in frame (§5). |
| Jungle | `screenshots/v100_u3_veg_jungle_before.png` | `screenshots/compare_v100_u3_jungle.png` (+ `screenshots/v100_u3_veg_jungle_after.png`, same aim) | Unchanged framing; trees grounded, path, canopy as before. No seam patch in this frame. |
| Jungle topdown | `screenshots/v100_u3_veg_jungle_topdown_before.png` | `screenshots/v100_u3_veg_jungle_topdown_after.png` | River + pale sand east bank + canopy splats + dirt path, unchanged (§6). |

**Confound (recorded honestly):** the BEFORE shots were taken on Worker 1's regen #2 terrain,
the AFTER shots on regen #3 terrain (W1's trail regen passed 00:56–01:01 UTC + editor
reimport). Vegetation placement seeds are unchanged, so instance positions match; only
terrain texture painting differs slightly (dirt dither squares, minimap trail line now
visible) and clouds drifted between runs. The pine/willow proof rests on the census +
the cropped pine comparison, not on pixel-perfect terrain match.

**Audit note:** the per-label `worst_abs=` values in the audit log are wrong
(`snappedf(x, 2)` snaps to multiples of 2, not 2 decimals — the old probe had the same
bug, which is why it printed pine clr=2.0 / willow clr=0.0). The float counts and the
`worst` list (printed with `%.2f`) are correct: pine worst 2.48 m, willow worst 0.61 m.

## 5. Meadow compare camera — MOVED (playground kept)

- **Old:** `(-1800, 0, 1800)`, yaw -1.85, pitch -0.12, eye 1.7 — stood **inside** the
  Update 2 playground swing frame (`SWING_POS = (-1800, 0, 1800)`, `scripts/activities.gd:37`).
  Red swing posts filled the foreground of the compare shot.
- **New:** `(-1850, 0, 1650)`, yaw **-1.57** (due east), pitch -0.12, eye 1.7.
  158 m NW of the swing; the swing is ~71° off-axis, out of frame. Foreground: hero
  flowers + grass tufts; mid-ground: willow (centre-right) + sakura; vista: river valley
  ~205 m east, snow peaks + city skyline on the horizon. Ground height at the new spot
  10.4 m (regen #3). Candidate B (-1880,1700) was tested and rejected — emptier
  foreground, willow smaller, a white rock mid-frame.
- **Harnesses updated:** `tests/e2e_v100_u2a.gd:454` and `tests/e2e_v100_u2a_part2.gd:447`
  (`_take_shots`, `compare_v100_u2a_meadow`), with a comment block explaining the move.
  Older harnesses (`e2e_v100_u1.gd`, `e2e_v100_u1_part2.gd`, `e2e_v090_final.gd`,
  `screenshot_runner.gd`, `shot_v080.gd`, `shot_u4_fixes.gd`, `probe_u2_visual2.gd`) still
  aim at (-1800,1800) — they produce historical-version shots, left as-is.
- **New deliverables:** `screenshots/compare_v100_u3_meadow.png`,
  `screenshots/compare_v100_u3_jungle.png`.

## 6. Jungle grey-white seam patch — NOT vegetation; terrain texture (deferred)

- **Verdict:** the patch is **not** a vegetation/placement issue. It is the river-valley
  sand band painted by terrain texture rules.
- **Evidence:** seam grid re-checked on the new terrain
  (`tests/probe_v100_u3_w2_veg2.log`, x -2450..-2050, z -1500..-1100): texture 6 (jungle)
  everywhere except a wide band of texture **2 (sand)** along the river (the `2`s in the
  grid, e.g. z=-1200..-1100 rows), plus `0` (grass) holes and `1` (dirt) path dither.
  The topdown after shot shows the same pale sand strip on the river's east bank.
- **Exact cause:** `tests/generate_terrain.gd`, `_texture_for()`, ~line 518:
  `if h < 2.5 and (coast_mask>0.25 or river_mask>0.3 or lake_mask>0.3): return 2` (sand).
  The river winds diagonally through the jungle frame; its <2.5 m valley floor paints a
  wide pale sand band, while the river water itself is hidden behind trees/canopy at eye
  level — so the band reads as a grey-white seam patch. Texture ids (`terrain/assets.tres`
  order): 0 grass, 1 dirt, 2 sand, 3 rock, 4 snow, 5 asphalt, 6 jungle, 7 drygrass.
- **Fix deferred (NOT mine — Worker 1 owns `generate_terrain.gd` + the regen):**
  narrow the rule, e.g. `h<1.0` for river/lake (keep 2.5 only for coast), or
  `river_mask>0.6`, or feather sand→jungle with hash dither (as Update 4 did for dirt).
  Needs a terrain regen + new compare shot to verify.

## 7. Canopy discs — by design, not fixed

391 canopy discs within 120 m of the jungle camera (37 within 40 m above eye−2 m;
`scripts/props.gd` `_place_canopy_layer`, ground +6–21 m over jungle core). They read as
torn green paper shreds across the top of the jungle frame because the compare camera
(eye 12 m) sits **inside** the canopy layer. That is the intended treetop layer, not
floating vegetation — no change made. If Update 4 wants a better jungle look, the canopy
discs need real 3D crowns or a lower camera, not grounding.

## 8. Honest visual scores (by look, not feature presence)

- **Meadow: ~18%** (was ~16%). The new camera removes the posts — the compare shot is
  now a clean wide meadow: flowers, grass, willow, sakura, mountains, city. Still held
  back by flat saturated-green mid-ground, sparse flowers at distance, and the dark
  rosette blobs (`grass_pack_9_vars` variants) reading as black stars.
- **Jungle: ~17%** (was ~17%, unchanged). Dense green, trees grounded, dirt path reads;
  but canopy shreds still cross the top of the frame and the ground is flat bright green
  between trees. The sand seam is unchanged (deferred, §6).
- **Overall honest look: ~17%** (unchanged) — the vegetation grounding fixes a real
  defect (all pines were floating up to 2.5 m) but does not by itself move photorealism.

## 9. Files changed

- `scripts/props.gd` — `_merge_glb`: true-min-vertex-y rebase (the fix).
- `tests/e2e_v100_u2a.gd`, `tests/e2e_v100_u2a_part2.gd` — meadow compare camera moved.
- New probe/harness scripts (tests/): `probe_v100_u3_w2_veg2.gd/.tscn` (audit + before
  shots), `shot_v100_u3_w2_before2.gd/.tscn` (pine before, take 2),
  `shot_v100_u3_w2_after.gd/.tscn` (recensus + after shots). Logs:
  `probe_v100_u3_w2_veg2.log`, `shot_v100_u3_w2_before2.log`, `shot_v100_u3_w2_after.log`.
- New screenshots (screenshots/): `compare_v100_u3_meadow.png`, `compare_v100_u3_jungle.png`,
  `v100_u3_veg_pine_before(_b).png`, `v100_u3_veg_pine_after(_b).png`,
  `v100_u3_veg_pine_target_compare.png`, `v100_u3_veg_willow_before/after.png`,
  `v100_u3_veg_meadow_old_before/after.png`, `v100_u3_veg_meadow_new_test(_2).png`,
  `v100_u3_veg_meadow_after.png`, `v100_u3_veg_jungle_before/after.png`,
  `v100_u3_veg_jungle_topdown_before/after.png`.
- This report: `tests/report_u3_w2_vegetation.md`. TEST_REPORT.md NOT touched.

## 10. Still open (not mine / next round)

1. Jungle sand seam — needs the `generate_terrain.gd` rule narrowed + regen (Worker 1).
2. Canopy discs read as torn paper at eye level — needs real crowns or a lower jungle
   camera (Update 4).
3. Meadow rosettes (`grass_pack_9_vars` variants) read as black stars — art variant issue.
4. Pine before/after pair: the bench camera works, but the mountain framing is cluttered
   (dark cliff face fills the left half); a valley-floor pine on gentler ground would
   make a cleaner pair if Update 4 wants one.
5. No APK; phone FPS/touch/sound unmeasured (standing limit).
6. Worker 1's regen #3 passed (worst trail grade 15.7%) and its editor reimport passed —
   terrain on disk is now the regen #3 output; the audit numbers above were measured on
   it (pine ground (544,-3251) = 257.25, unchanged from regen #2).
