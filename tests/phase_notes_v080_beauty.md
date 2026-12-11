# Phase Notes — v0.9.0 Update 1: Beauty Mode / Framing / Zone / Boulder / Floating Houses

Worker 3 (beauty/framing/zone/boulder/houses). Godot 4.7.2, project `~/workspace/aaa-open-world/`.
All work Medium quality, booster OFF, 1920×1080. **No zip, no video built** (per plan change — screenshots + probe log + phase notes only).

## 1. Code changes (all `--check-only` clean, verified live)

### Beauty mode — `scripts/beauty.gd` (NEW, class_name BeautyMode)
- `BeautyMode.enable(root)` hides every visible CanvasLayer under root (walks the tree), returns the hidden list; `disable(hidden)` restores exactly those (skips freed instances). No `hud.gd` edit (another worker owns it). 3D world untouched.
- Verified live in every run: `BEAUTY: hid 1 CanvasLayer(s)` (HUD only — Home already hidden in gameplay) / `BEAUTY: restored 1 CanvasLayer(s)`.
- Caveat found by viewing: the "New Mission!" text visible in `v080_house_city_street_beauty.png` is a **3D floating label** in the world (above an NPC/mission point), not a CanvasLayer — beauty mode cannot hide it. It is small and distant; acceptable, but a true clean beauty shot would need the mission label hidden too (owner: missions/npc worker).

### Zone label — `scripts/zone_logic.gd`
- Added `MEADOW` to `enum Zone` (value 6, after SEA; stored zone ints 0–5 unchanged).
- New `meadow_mask(x, z)`: blob centred (-1900, 1500). `zone_at` considers meadow after coast.
- `zone_name(MEADOW)` → "Meadow"; `zone_welcome(MEADOW)` → "Wildflower meadow — flowers everywhere".
- **Verified live, HUD + log**: every meadow shot logs `zone= Meadow`; `screenshots/v080_meadow_b.png` (normal mode) shows the HUD zone label **"Meadow"**, subtitle "Wildflower meadow — flowers everywhere", and the bottom toast "Welcome to Rakib Open World — Meadow". The v0.7.0 bug (meadow labelled "City") is FIXED.
- Note: the mission panel still says "Welcome to the City" — that is **mission 1's name**, not the zone label; correct as-is. The quality label in the same shot reads "Med 100%" (correct for Medium; the stale-label fix belongs to the HUD worker).

### Boulder grounding — `scripts/props.gd`
- Root cause (headless probe `tests/probe_rocks_aabb.gd`): the merged `rocks_lowpoly.glb` template AABB bottom is exactly y=0 — the template does NOT float. The float came from **centre-only height sampling**: on the ridge crest the flat-based rock overhangs the downhill drop.
- Added optional `max_drop: float = -1.0` to `_place_cluster` and `_place_multimesh`: when > 0, sample terrain at 8 points around the footprint, sink the base to the LOWEST point (`y = low - 0.1`), skip spots where centre-minus-low > max_drop. Footprint radius from template AABB.
- Enabled `max_drop 0.8` on ALL rocks placements (peak cluster, mountain/river/coast multimesh, river + beach clusters).
- **Verified live**: `v080_peak_e_beauty.png` — the grey columnar cluster sits in the valley floor, rocks meeting the grass, **no gap underneath, no floating**. Peak rocks cluster count fell 40 → 21 (steep ridge rejects >0.8 m drops) — fewer rocks, all grounded.
- Open: `vegetation.gd` merged-mesh boulders/bushes still centre-sample on steep slopes (outside my allowed files). Flag for its owner if a floating cluster is still visible anywhere.

### House grounding — `scripts/props.gd` (added scope, v0.9.0 Update 1)
- Root cause: same centre-sampling as boulders, worse for houses (footprints 7–30 m) on rolling village terrain. All house template AABBs verified bottom ≈ y 0.0 (`tests/probe_house_aabb.gd`).
- New helper `_ground_low(x, z, half_w)`: min terrain height over centre + 8 footprint points.
- Enabled `max_drop 2.5` on ALL house cluster/multimesh calls; city blocks use `_ground_low` for GLB houses and procedural box houses; `_place_fixed` grounds fountain/shops/apartments/skyline/school/mosque/village pack/autumn houses/lighthouse/hay bales (shared vars passed to `_roof_for`); jungle huts grounded (half 13.0, keeping -0.5 sink), stalls half 2.5. Bridge (+1.0 over river) and dock (fixed y=0.4) intentionally untouched.
- **Verified live — zero floating houses in all 3 verification shots** (see §4):
  - `v080_house_city_street_beauty.png`: apartment block + shops flush with the grass, no gap.
  - `v080_house_village_street_beauty.png`: white modern house, yellow house, thatched hut, barn — all flush with the grass.
  - `v080_house_village_aerial_beauty.png`: weak shot (village too distant, sea dominates the top) — do not use as verification; street-level shots are the proof.
- Trade-off to know: `max_drop 2.5` culled ~40% of village houses (house_single cluster 24 → 14, houses_free 10 → 6, 4 → 2; medieval 6 → 4, farmhouse 6 → 4, log_cabin 3 → 2, barn 5 → 3). The village still reads as a village, but if the parent wants the full v0.6.0 count back, raise `max_drop` or flatten village terrain — do not just remove the grounding.

## 2. Framing — what failed, what won (all candidates viewed personally)

| Scene | Failed candidates (why) | Winner |
|---|---|---|
| Town | town_a (-1500,500,300): town too small, frame mostly empty field + sky | **town_b** (-500,420,500, yaw -2.46, pitch -0.38, fog OFF): dense town fills frame, streets + coloured roofs read |
| Meadow | meadow_a: big orange tree dominates left third | **meadow_b** (same XZ, yaw -1.85): orange tree only a corner accent, flowers + grass across frame |
| Peak | v080 peak (crest, eye 2, yaw 3.14): rock wall fills left half. peak_c (500,-3250, eye 15): against the ridge face. peak_d (500,-3120, eye 40): INSIDE a rock (cluster spread 250 m covers the whole ridge) | **peak_e** (500,-2800, eye 25, yaw 0, pitch +0.08): 600 m south — green valley + grounded cluster + snowy peaks behind |
| Jungle | jungle_a (-2420,-1340, eye 2): 95% brown trunk blur. jungle_b (-2310,-1215, eye 2): inside a dark hut/structure | **jungle_d** (-2400,-1300, eye 12, yaw -2.44, pitch -0.20): dirt path leads into village, huts + stalls + river visible. jungle_c (eye 25) also usable but flatter |
| Lesson | Eye-level positions in jungle/peak are unreliable (trees/rocks at the camera). Raised or pulled-back positions work. Any camera within ±250 m of (500,-3400) risks a rock in the face. | |

## 3. The 8 side-by-sides (all built by `tests/make_compares_v080.py`)

```
screenshots/compare_town_v080.png        screenshots/compare_town_v080_hud.png
screenshots/compare_meadow_v080.png      screenshots/compare_meadow_v080_hud.png
screenshots/compare_peak_v080.png        screenshots/compare_peak_v080_hud.png
screenshots/compare_jungle_v080.png      screenshots/compare_jungle_v080_hud.png
```
Game side = beauty winner (beauty) / same position with HUD live (hud). References in `references/*.webp`.

## 4. Honest scores vs photo references (by how the picture actually looks — not inflated)

| Scene | Score | What I actually saw |
|---|---|---|
| Town | **~25%** | Oblique aerial reads as a town (streets, blocks, coloured roofs, sea band at horizon) — much better than v0.7.0's top-down coloured dots (~15%). But flat bright green, pastel roof confetti, no river/bridge in frame, no tree canopy, almost no height variation. Reference is a photoreal town with river + bridge + varied houses + trees. |
| Meadow | **~20%** | Flowers (orange/purple/white daisies), grass tufts and two blob trees across the frame; orange tree corner accent. But foreground flowers are sparse on flat bright green, trees are cartoon blobs, one white statue-like object at right. Reference is a dense photoreal wildflower meadow at flower height. |
| Peak | **~18%** | Real mountain-valley composition: green valley, pines, grounded boulder cluster, snowy peaks behind. But the rock walls are flat brick-textured slabs, foreground is flat green, peaks are jagged white wedges, no forest. Reference is a photoreal snowy vista with a hiker and layered forested ridges. |
| Jungle | **~18%** | Path leads into a village: huts, stalls, river, dense green. But everything is flat-shaded low-poly, tree canopies render as flat horizontal slabs at this angle, one blob tree in the right foreground. Reference is a photoreal jungle village with thatched wooden huts and dappled light. |
| **Overall** | **~20%** | Up from v0.7.0's honest ~13% — the gain is almost entirely framing (clear subjects, no blocked shots) plus the grounded boulders/houses. Still far from photoreal; the ceiling is the asset tier (flat textures, low-poly trees, no forest density), not the camera. |

## 5. House before/after (floating-houses bug)

- BEFORE: `screenshots/v070_city_spawn.png` (street level, city — buildings look grounded at that angle, no obvious float), `screenshots/v070_village_market.png` (distant houses, one dark line under a white house — inconclusive), `screenshots/v070_topdown_city.png` (straight-down 1200 m, coloured dots — cannot judge grounding).
- AFTER: `screenshots/v080_house_city_street_beauty.png` (apartment + shops flush, zero gap), `screenshots/v080_house_village_street_beauty.png` (4 house types flush, zero gap), `screenshots/v080_house_village_aerial_beauty.png` (weak — village too small).
- The bug was mechanism-certain (centre-sampling + flat bases on rolling terrain) and the fix is visually confirmed at street level in two zones.

## 6. Run history — 5 OOM kills (why this took 6 runs)

A Medium world build + 9 chunks peaks at **~4.4 GB RSS** on this 8 GB VM. Any concurrent sibling Godot build (siblings routinely run 1.5–4.5 GB) exhausts memory and the OOM killer SIGKILLs the largest/active process — 5 times, always mid-run, no partial files left except the missing shots:
- Run 1 `shot_v080` (~08:04): killed after meadow_a beauty. Produced town_a/b beauty+normal.
- Run 2 `shot_v080_resume` (~08:16): killed after meadow_a beauty. Produced meadow_a beauty (house-fixed world).
- Run 3 `shot_v080_batch` (~08:30): killed DURING the build (props phase). Produced nothing.
- Batch-2 (same script, ~08:40): killed during town_b beauty. Produced meadow_a/b, peak, jungle_a/b beauty.
- Fix run `shot_v080_fix` (~08:48): died during house_village_street (service restart / OOM; log survives). Produced peak_c/d, jungle_c/d, house_city_street beauty.
- Final run `shot_v080_final` (~09:00): killed during meadow_b normal. Produced peak_e, house_village_street, house_village_aerial, town_b beauty (house-fixed retake).
- **Normals-only run `shot_v080_normals` (~09:08): COMPLETED** — build 205 s, all 4 normal shots saved, `W3-V080H: DONE`. The normals-only runner never hides the HUD, so it has no hide/restore cycle and is the shortest possible run (~4 min).
- Lesson for the orchestrator: **sequence the big Godot runs** — a Medium screenshot/video run needs a quiet VM (≥5 GB free at launch). Do not start two full runs at once. The `/tmp/v080*.log` run logs are lost on service restart; the durable logs are `tests/e2e_v080_*.log`.

## 7. Shot runners + probe logs (all under `tests/`)

- `shot_v080.gd/.tscn` (original 7-pos runner, run 1), `shot_v080_resume.gd/.tscn` (run 2), `shot_v080_batch.gd/.tscn` (batched, single hide/restore), `shot_v080_fix.gd/.tscn` (peak/jungle re-frame), `shot_v080_final.gd/.tscn` (peak_e + house village + town_b retake), `shot_v080_normals.gd/.tscn` (normals only — the one that finished).
- `probe_rocks_aabb.gd/.tscn`, `probe_house_aabb.gd/.tscn` (headless AABB probes, ran 2026-12-10).
- `make_compares_v080.py` (builds the 8 compares; CHOICE = town_b / meadow_b / peak_e / jungle_d).
- Logs: `tests/e2e_v080_beauty.log`, `e2e_v080_resume.log`, `e2e_v080_batch.log`, `e2e_v080_fix.log`, `e2e_v080_final.log`, `e2e_v080_normals.log` (zone lines: meadow=Meadow, peak=Mountain, jungle=Jungle, town=City, village=Village).

## 8. Screenshots for the video worker

All v080 raws in `screenshots/` (beauty + normal for the 4 winners, plus all failed candidates, plus the 3 house shots) and the 8 compares in §3. The v0.7.0 set (`v070_*.png`, `compare_*.png`) remains as fallback. **No "32-screenshot set" list exists anywhere in the repo** (checked `video/`, `tests/*.md`, TEST_REPORT.md) — the video worker should use the v080 winners + compares + v0.7.0 set. Do NOT use the failed candidates (jungle_a/b, peak a/c/d) — they are inside trees/rocks.

## 9. Still open (not mine or not fixable here)

- `vegetation.gd` merged boulders/bushes still centre-sampled (owner: vegetation worker).
- `scripts/fullscreen_map.gd:217` startup SCRIPT ERROR (`_apply_transform`: invalid assignment of 'scale' on Nil) + anchor warning at :313 — appears in every run via hud.bind → touch_controls._ready → fullscreen_map._ready; non-fatal, game continues. Owner: the fullscreen-map worker. May affect minimap/fullscreen-map, not my shots.
- 3D "New Mission!" floating label visible in beauty shots (see §1).
- Village house count reduced ~40% by `max_drop 2.5` (see §1).
- Flat-slab tree canopies at raised angles (jungle_c/d) and brick-textured rock walls (peak_e) — asset/texture limits, not framing.
- Phone FPS / touch / sound unmeasured (VM ~1 fps llvmpipe is NOT phone fps; the meadow normal shot shows "FPS 7" on this VM — do not report as phone fps). No APK.
