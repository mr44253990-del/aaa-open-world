# v1.0.0 Update 1 — Compression Changes (W2)

**Date:** 2026-12-11 (Dhaka). **Worker:** W2 (compression). **Audit read first:**
`tests/u1_audit.md` (W1). No model, sound, mission or feature was deleted.
Nothing was appended to `TEST_REPORT.md`. No final zip was built. No missions
E2E was run (verifier W3 does that).

## Headline measurement (disk, zip-eligible source files)

| | Bytes | Files |
|---|---|---|
| Before | 865,034,424 | 2,309 |
| After | 761,354,183 | 2,319 |
| **Saved** | **103,680,241 bytes = 103.7 MB (98.9 MiB)** | — |

Scope of "zip-eligible": everything except `.godot/`, `screenshots/`, `video/`,
`exports/` — the same set the deliverable zip packs (audit §2). The 103.7 MB is
the DONE number in `tests/u1_compression_done.txt`.

## 1. `terrain/assets.tres`: 107,419,333 -> 3,899 bytes (saved 107,415,434)

The 8 Terrain3D texture slots (grass, dirt, sand, rock, snow, asphalt, jungle,
drygrass) each carried an albedo + normal 512x512 RGBA8 image with mipmaps
embedded as ASCII decimal `PackedByteArray(...)` — ~102 MB of text for 21.33 MB
of real pixels. All 16 embedded images were verified pixel-IDENTICAL to the
external PNGs in `terrain/textures/` (extracted + compared with PIL, 16/16
identical), so the `.tres` was rewritten to reference those PNGs via
`ExtResource` (`res://terrain/textures/<name>.png` / `<name>_n.png`). All other
properties preserved verbatim per slot: `name`, `id`, `albedo_color`,
`normal_depth`, `roughness`, `uv_scale` (verified by script: every non-texture
property line present in the new file).

Verified with `tests/u1_probe_assets.gd`: loads, 8 slots, same names/order,
same uv_scale/roughness, all albedo+normal present 512x512
`CompressedTexture2D`, and `TextureQuality.apply_to_assets()` still works at
all 3 levels (High 512 / Med 256 / Low 128 albedo-only, stats 19.0 / 4.75 /
0.69 MiB — exactly as documented in `texture_quality.gd`). Zip saving ~15.8 MB
(the old `.tres` deflated to 15.86 MB in the zip).

- Backup: original file copied to `/tmp/assets.tres.bak` (107,419,333 bytes);
  fully reconstructable from `terrain/textures/*.png` + the property values
  recorded in the probe log `tests/u1_probe_assets.log`.
- Original size: 107,419,333 bytes. New size: 3,899 bytes.

## 2. Dead UI masters deleted: 11,787,440 bytes

`assets/ui/btn_play.png` (3,425,970), `btn_missions.png` (3,170,356),
`btn_settings.png` (2,846,504), `btn_garage.png` (2,344,610) — 2240x1120
masters, plus their 4 `.import` files (~3,781 bytes total). `scripts/home.gd`
uses only the `btn_*_btn.png` copies (lines 337-354, verified by grep — zero
references to the master filenames in any `.gd`/`.tscn`/`.tres` except a stale
header comment, now fixed). The masters were superseded art, not game content.
Backups in `/tmp/u1_backups/ui_masters/`. `home.gd` comment updated to match.

## 3. Duplicate `bush_stylized.glb` deleted: 1,135,867 bytes

`assets/sketchfab/bush_stylized.glb` (585,288) is byte-identical (MD5
`60ea2c625eed403e2c46030918f9df9e`) to `stylized_bush.glb`, which is the one
`scripts/props.gd:43` actually loads. Its loose texture `bush_stylized_0.png`
(550,579) is likewise identical (MD5 `698e2bc2d29860f99834645442fadd89`) to
`stylized_bush_0.png`. Deleted the GLB + PNG + both `.import` files
(1,170 + 1,032 bytes). Only `tests/probe_templates.gd` (old probe data table)
ever named it; no game code loads it. Backups in `/tmp/u1_backups/bush/`.

## 4. VRAM texture imports for Android (ETC2/ASTC): 517 files

All loose 3D textures under `assets/sketchfab/` (446), `assets/npcs/` (60),
`assets/cars/` (11) — 517 files, 258,531,200 bytes of source images — had
`compress/mode=0` (lossless WebP `.ctex`). Switched to `compress/mode=2`
(VRAM Compressed). `project.godot` already had
`textures/vram_compression/import_etc2_astc=true`, so Android gets ETC2/ASTC
and desktop gets S3TC/BPTC. Full reimport took 44.6 s, exit 0, producing
517 `.etc2.ctex` + 517 `.s3tc.ctex`.

Measured per-platform shipped texture payload (the `.ctex` the exporter packs
for one platform):

| | Bytes |
|---|---|
| Lossless base `.ctex` for the 517 (before) | 333,517,500 |
| ETC2 variants (Android) / S3TC variants (desktop) | 281,669,052 |
| **Saved per platform** | **51,848,448 bytes = 51.8 MB (-15.5%)** |

Only 15.5% (not the ~66% seen on 1024x1024 photographic samples) because
most of these textures are 512x512 or smaller, where lossless WebP already
packs flat low-poly colours well. Runtime GPU-memory benefit is larger than
the disk number (ETC2 4bpp vs RGBA8 32bpp on opaque textures).

Verified loading after the switch (probe `tests/u1_probe_glb.gd`, headless):
banana_plant 5/5 materials with albedo, boat 2/2, hiker 7/7, goblin_fixed 11
textured + 5 by-design untextured (clearcoat + 4 tyres, plain colours, no
load errors). Re-verified banana + assets after the orphan cleanup below.

Deliberately NOT switched (and why):
- `terrain/textures/*.png` + `med/` + `low/` — `texture_quality.gd` loads them
  via `load().get_image()` and requires lossless RGBA8; VRAM compression
  would break the High/Med/Low swap (documented in that file's header).
- `assets/ui/*` (buttons, backdrops), `terrain/map_topdown.png` (1024x1024
  minimap/fullscreen map), `terrain/foam_mask.png` — 2D, seen up close.
- `assets/canopy_leaf.png` (16 KB, unique loose image) — negligible, skipped.
- `references/*.webp`, `demo/*` — not game textures.

Backups: original `.import` files in `/tmp/u1_backups/vram_imports/`
(506 files) and `/tmp/u1_backups/vram_test/` (10 test files + banana).
The switch is one line per file (`compress/mode=0` -> `2`), reversible from
those backups. Full file list with original sizes in Appendix A below.

Local `.godot/imported` cache note (NOT shipped, NOT in the zip): the reimport
kept both variants per texture, so the cache grew 1,157,321,710 ->
1,378,201,046 bytes (+220,879,336). The 522 orphaned old base `.ctex` files
(342,458,768 bytes, unreferenced by any `.import`) were deleted as part of
this work; 47 pre-existing stale/editor `.ctex` files were left alone.

## 5. Audio: verified clean, nothing to do

Zero WAV files, zero MP3s in the project. 22 OGG files, 3.22 MB total
(`assets/sounds/`). No conversion needed.

## 6. Export settings: pck/zip compression + exclude filter

- There is **no pck-compression toggle in Godot 4.7 export presets** (checked
  against Godot 4.7 docs/export guides): the `.pck` itself is not deflated;
  shipped-build compression comes from VRAM texture formats (§4 above) and
  from what the preset packs. `project.godot` already sets
  `textures/vram_compression/import_etc2_astc=true`.
- `export_presets.cfg`: set
  `exclude_filter="screenshots/*, video/*, tests/*, references/*, demo/*"`.
  Previously empty with `export_filter="all_resources"`, which would have
  packed ~1,052 MB of non-game files into the Android APK: `screenshots/`
  (~962 MB remaining after §7), `video/` (57 MB), `demo/` (24.9 MB),
  `references/` (4 MB), `tests/` (3.7 MB). All verified unreferenced at
  runtime by grep over `scripts/`, `scenes/`, `project.godot` (only comments
  mention `tests/`). Editor run after the edit: preset parses, file unchanged
  by the editor. Original size 1,065 bytes, new size 1,118 bytes.

## 7. Cinematic backdrops moved so the export keeps them: +16,521,189 bytes in zip

`scripts/home.gd` loads 5 screenshots as the home/loading cinematic backdrop
(`CINE_SHOTS`, 1920x1080 each, ~16.0 MB total). They lived in `screenshots/`,
which the export now excludes (§6) and the zip already excluded — so a fresh
unzip / exported build would silently lose the backdrop
(`ResourceLoader.exists()` guard skips missing files, no crash, but a flat
backdrop). Moved to `assets/ui/backdrop_town|jungle|meadow|peak|beach.png`
(+ their `.import` files, `source_file` updated), updated `home.gd`
`CINE_SHOTS` to the new paths, reimported. Verified with
`tests/u1_probe_backdrop.gd`: all 5 load, 1920x1080 `CompressedTexture2D`.
`home.gd` itself loads/instantiates clean (`tests/u1_probe_home.gd`).
Backups in `/tmp/u1_backups/backdrops/`. This ADDS ~16.0 MB to the zip (the
files were previously excluded from it) but keeps ~962 MB of other screenshots
OUT of the APK — the zip is now self-consistent (backdrop works from a fresh
unzip). Original paths/sizes:
`screenshots/v090_town_beauty.png` (2,770,170),
`v090_jungle_beauty.png` (3,387,463), `v090_meadow_beauty.png` (3,091,261),
`v090_peak_beauty.png` (4,587,851), `v090_beach_day.png` (2,685,444).

## 8. What was NOT done (audit items checked and rejected, with evidence)

- **Loose 518 duplicate images next to the GLBs (audit §4a, ~247 MB) — NOT
  deleted.** Tested on `banana_plant.glb` first: after deleting its 15 loose
  PNGs + `.import` files, the cached `.scn` fails to load textures
  ("Resource file not found: res://assets/sketchfab/banana_plant_0.png",
  UID invalid), because the `.scn` references the loose files by UID and the
  editor does NOT re-extract them on rescan (verified: `--editor --quit`
  left the PNGs missing and the scene then failed to load entirely until the
  files were restored + editor re-scan). Deleting them would break the
  verifier's in-place run (it runs the game directly, no editor import).
  The files were restored and re-verified (`TEXTURES_OK` 5/5). Safe path for
  that 247 MB is either a fresh-cache flow (delete `.godot/`, full reimport,
  then zip — verifier/parent decision) or re-encoding the textures inside
  the GLBs (see below).
- **Terrain `.res` "separator-variant duplicates" (audit §5, ~15 MB) — NOT
  deleted; the audit is wrong here.** All 16 files are distinct regions of a
  4x4 grid (x in {-2,-1,0,1}, y in {-2,-1,0,1}); runtime log confirms
  `terrain regions= 16` (`TEST_REPORT.md:1156`). Deleting any would corrupt
  the terrain.
- **GLB embedded texture re-encode PNG->JPEG/WebP (audit rec. #2, est.
  80-130 MB) — NOT done.** It changes what a fresh import renders, but the
  in-place verifier runs from the cached `.scn` + loose PNGs, so its
  screenshots cannot gate the visual change. Needs a fresh-import visual
  gate; left as the recommended follow-up.
- **`terrain/pbr/*.jpg` (10 files, ~18 MB) — kept.** Generator inputs for
  `tests/regen_textures_v070.gd`, not runtime content, but deleting them
  removes the ability to regenerate terrain textures. Recommend zip-exclude
  instead of delete (parent/verifier decision).
- **`demo/`, `references/`, `tests/`, `video/` — kept on disk**, excluded
  from the Android export only (§6).
- **Terrain3D non-Android binaries + brush EXRs — kept.** Editor/dev use;
  out of scope for this task.
- **No downscaling of GLB textures** — audit found no 2K/4K textures (max
  1024x1024); resolution is not the problem. The only oversized files were
  the dead UI masters (§2, deleted, not downscaled).

## 9. Files added by this worker (probes, all small, in `tests/`)

`u1_probe_glb.gd/.tscn` (+`.log`), `u1_probe_assets.gd/.tscn` (+`.log`),
`u1_probe_mats.gd/.tscn`, `u1_probe_backdrop.gd/.tscn`,
`u1_probe_home.gd/.tscn`, plus this file and `u1_compression_done.txt`.
They re-run the checks above (GLB texture load, assets.tres slots + texq
swap, backdrop paths, home.gd load). Total ~10 KB.

## 10. Verification log (this worker)

- `tests/u1_probe_glb.log`: banana 5/5, boat 2/2, hiker 7/7, goblin 11+5
  by-design — all `TEXTURES_OK`, zero "Resource file not found" errors.
- `tests/u1_probe_assets.log`: `ASSETS_OK` (8 slots, texq levels 0/1/2).
- Backdrop probe: `BACKDROP_OK` (5/5, 1920x1080). Home probe: `home.gd`
  loads, `CINE_SHOTS` = new paths.
- `TEST_REPORT.md` untouched (md5 `ce7b81c0da0fcbd8070abfb6e84686c6`,
  mtime 2026-12-10 20:11). No zip built. No missions E2E run.
- Work confined to `~/workspace/aaa-open-world/`; `go-dot-game/` and
  `aaa-car-sim/` untouched.

## Appendix A — VRAM-switched `.import` files (517)

One line per file (`compress/mode=0` -> `compress/mode=2`). The size column is
the source image's size (the `.import` files themselves are ~1.1 KB each).
Backups in `/tmp/u1_backups/vram_imports/`.

| File | Original size (bytes) | Change |
|---|---|---|
| `assets/sketchfab/apple_tree_0.jpg` | 112070 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_0.png` | 662700 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_1.png` | 439031 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_10.png` | 858641 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_11.png` | 1280211 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_12.png` | 837588 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_13.png` | 852280 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_14.jpg` | 1154241 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_15.png` | 1567106 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_16.jpg` | 760488 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_17.png` | 1355936 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_18.png` | 792983 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_19.png` | 570768 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_2.png` | 685715 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_20.png` | 343762 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_21.png` | 469863 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_22.png` | 463410 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_23.png` | 237164 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_24.png` | 353998 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_25.png` | 430131 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_26.png` | 144346 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_27.png` | 668944 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_3.png` | 438014 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_4.png` | 702261 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_5.png` | 446984 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_6.png` | 684419 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_7.png` | 1041609 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_8.png` | 806715 | mode 0 -> 2 |
| `assets/sketchfab/asian_shop_pack_free_gameready_9.jpg` | 823617 | mode 0 -> 2 |
| `assets/sketchfab/autumn_house_0.png` | 758063 | mode 0 -> 2 |
| `assets/sketchfab/autumn_house_1.png` | 815206 | mode 0 -> 2 |
| `assets/sketchfab/autumn_house_2.png` | 1084438 | mode 0 -> 2 |
| `assets/sketchfab/autumn_house_3.png` | 859372 | mode 0 -> 2 |
| `assets/sketchfab/autumn_house_4.png` | 1529972 | mode 0 -> 2 |
| `assets/sketchfab/aztec_temple_0.png` | 1086631 | mode 0 -> 2 |
| `assets/sketchfab/aztec_temple_1.png` | 222 | mode 0 -> 2 |
| `assets/sketchfab/aztec_temple_2.png` | 1129651 | mode 0 -> 2 |
| `assets/sketchfab/aztec_temple_3.png` | 1019180 | mode 0 -> 2 |
| `assets/sketchfab/aztec_temple_4.png` | 222 | mode 0 -> 2 |
| `assets/sketchfab/aztec_temple_5.png` | 1696441 | mode 0 -> 2 |
| `assets/sketchfab/bamboo_bush_0.png` | 1162550 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_0.png` | 2005291 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_1.png` | 701299 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_10.png` | 23436 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_11.png` | 67980 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_12.png` | 98675 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_13.png` | 28672 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_14.png` | 49203 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_2.png` | 1190113 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_3.png` | 542573 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_4.png` | 170206 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_5.png` | 890371 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_6.png` | 598134 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_7.png` | 191733 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_8.png` | 894439 | mode 0 -> 2 |
| `assets/sketchfab/banana_plant_9.png` | 79544 | mode 0 -> 2 |
| `assets/sketchfab/banana_tree_low_poly_0.png` | 457844 | mode 0 -> 2 |
| `assets/sketchfab/banana_tree_low_poly_1.png` | 195838 | mode 0 -> 2 |
| `assets/sketchfab/banana_tree_low_poly_2.png` | 31869 | mode 0 -> 2 |
| `assets/sketchfab/banana_tree_low_poly_3.png` | 35023 | mode 0 -> 2 |
| `assets/sketchfab/banyan_tree_0.jpg` | 118907 | mode 0 -> 2 |
| `assets/sketchfab/barn_0.png` | 584461 | mode 0 -> 2 |
| `assets/sketchfab/barn_1.png` | 290934 | mode 0 -> 2 |
| `assets/sketchfab/big_old_tree_0.png` | 1113723 | mode 0 -> 2 |
| `assets/sketchfab/big_old_tree_1.jpg` | 784776 | mode 0 -> 2 |
| `assets/sketchfab/big_old_tree_2.png` | 119842 | mode 0 -> 2 |
| `assets/sketchfab/big_old_tree_3.png` | 937216 | mode 0 -> 2 |
| `assets/sketchfab/birch_tree_0.png` | 534635 | mode 0 -> 2 |
| `assets/sketchfab/birch_tree_1.png` | 55806 | mode 0 -> 2 |
| `assets/sketchfab/birch_tree_2.png` | 56140 | mode 0 -> 2 |
| `assets/sketchfab/birch_tree_3.png` | 53738 | mode 0 -> 2 |
| `assets/sketchfab/boat_0.png` | 1950952 | mode 0 -> 2 |
| `assets/sketchfab/boat_1.png` | 1113801 | mode 0 -> 2 |
| `assets/sketchfab/boat_2.png` | 1932431 | mode 0 -> 2 |
| `assets/sketchfab/bridge_0.png` | 1937097 | mode 0 -> 2 |
| `assets/sketchfab/bridge_1.png` | 667868 | mode 0 -> 2 |
| `assets/sketchfab/bridge_2.png` | 1863294 | mode 0 -> 2 |
| `assets/sketchfab/bush_buxus_0.png` | 1217122 | mode 0 -> 2 |
| `assets/sketchfab/bush_buxus_1.png` | 479181 | mode 0 -> 2 |
| `assets/sketchfab/bush_buxus_2.png` | 1924990 | mode 0 -> 2 |
| `assets/sketchfab/bush_simple_0.png` | 204334 | mode 0 -> 2 |
| `assets/sketchfab/bush_simple_1.png` | 53520 | mode 0 -> 2 |
| `assets/sketchfab/city_buildings_0.jpg` | 707472 | mode 0 -> 2 |
| `assets/sketchfab/city_buildings_1.png` | 963754 | mode 0 -> 2 |
| `assets/sketchfab/city_buildings_2.png` | 561029 | mode 0 -> 2 |
| `assets/sketchfab/city_buildings_3.png` | 1217011 | mode 0 -> 2 |
| `assets/sketchfab/cliff_0.png` | 1345303 | mode 0 -> 2 |
| `assets/sketchfab/cliff_1.png` | 1384557 | mode 0 -> 2 |
| `assets/sketchfab/cliff_2.png` | 1898355 | mode 0 -> 2 |
| `assets/sketchfab/coconut_tree_0.png` | 680781 | mode 0 -> 2 |
| `assets/sketchfab/coconut_tree_1.png` | 437517 | mode 0 -> 2 |
| `assets/sketchfab/coconut_tree_2.png` | 466733 | mode 0 -> 2 |
| `assets/sketchfab/coconut_tree_3.png` | 282777 | mode 0 -> 2 |
| `assets/sketchfab/cypress_tree_0.jpg` | 308557 | mode 0 -> 2 |
| `assets/sketchfab/farmhouse_0.jpg` | 214345 | mode 0 -> 2 |
| `assets/sketchfab/farmhouse_1.png` | 291754 | mode 0 -> 2 |
| `assets/sketchfab/farmhouse_2.png` | 593386 | mode 0 -> 2 |
| `assets/sketchfab/farmhouse_3.jpg` | 407371 | mode 0 -> 2 |
| `assets/sketchfab/farmhouse_4.png` | 714868 | mode 0 -> 2 |
| `assets/sketchfab/farmhouse_5.jpg` | 18682 | mode 0 -> 2 |
| `assets/sketchfab/farmhouse_6.png` | 934718 | mode 0 -> 2 |
| `assets/sketchfab/fence_pack_-_low_poly_game_ready_0.png` | 1524277 | mode 0 -> 2 |
| `assets/sketchfab/fence_pack_-_low_poly_game_ready_1.png` | 1682224 | mode 0 -> 2 |
| `assets/sketchfab/fence_pack_-_low_poly_game_ready_2.png` | 1765576 | mode 0 -> 2 |
| `assets/sketchfab/fern_grass_02_0.png` | 173416 | mode 0 -> 2 |
| `assets/sketchfab/fern_grass_02_1.png` | 43368 | mode 0 -> 2 |
| `assets/sketchfab/fern_grass_02_2.png` | 166819 | mode 0 -> 2 |
| `assets/sketchfab/flower_single_0.png` | 35217 | mode 0 -> 2 |
| `assets/sketchfab/flowers_daisies_0.png` | 135 | mode 0 -> 2 |
| `assets/sketchfab/fountain_0.png` | 1156938 | mode 0 -> 2 |
| `assets/sketchfab/fountain_1.png` | 1081450 | mode 0 -> 2 |
| `assets/sketchfab/fountain_2.png` | 1663276 | mode 0 -> 2 |
| `assets/sketchfab/fountain_3.png` | 289461 | mode 0 -> 2 |
| `assets/sketchfab/fountain_4.png` | 77897 | mode 0 -> 2 |
| `assets/sketchfab/free_pack_-_stylized_hay_bale_0.png` | 922340 | mode 0 -> 2 |
| `assets/sketchfab/free_pack_-_stylized_hay_bale_1.png` | 159061 | mode 0 -> 2 |
| `assets/sketchfab/free_pack_-_stylized_hay_bale_2.png` | 1409175 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_0.png` | 371665 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_1.png` | 320295 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_2.png` | 410511 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_3.png` | 881745 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_4.png` | 389840 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_5.png` | 986645 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_6.png` | 11436 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_15_7.png` | 181624 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_9_vars_0.png` | 838445 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_9_vars_1.png` | 421643 | mode 0 -> 2 |
| `assets/sketchfab/grass_pack_9_vars_2.png` | 795429 | mode 0 -> 2 |
| `assets/sketchfab/grass_patches_0.png` | 789441 | mode 0 -> 2 |
| `assets/sketchfab/grass_patches_1.png` | 303440 | mode 0 -> 2 |
| `assets/sketchfab/grass_patches_2.png` | 379211 | mode 0 -> 2 |
| `assets/sketchfab/handpainted_pine_tree_0.png` | 285301 | mode 0 -> 2 |
| `assets/sketchfab/hero_fire_hydrant_0.jpg` | 1028043 | mode 0 -> 2 |
| `assets/sketchfab/hero_fire_hydrant_1.png` | 1866948 | mode 0 -> 2 |
| `assets/sketchfab/hero_fire_hydrant_2.png` | 2201891 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack2_0.png` | 165145 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack2_1.png` | 140701 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack2_2.png` | 154966 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack2_3.png` | 47095 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack2_4.png` | 142526 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack2_5.png` | 118725 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_0.png` | 833350 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_1.png` | 620101 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_10.png` | 1075157 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_11.png` | 986787 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_2.png` | 986476 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_3.png` | 70523 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_4.png` | 116710 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_5.png` | 77045 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_6.png` | 290245 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_7.png` | 339407 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_8.png` | 343323 | mode 0 -> 2 |
| `assets/sketchfab/hero_flowers_pack_9.png` | 824026 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_1_0.png` | 926 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_2_0.jpg` | 456398 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_2_1.jpg` | 39549 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_2_2.png` | 420283 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_2_3.jpg` | 138217 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_3_0.png` | 926 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_4_0.png` | 926 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_5_0.png` | 926 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_forest_0.png` | 8398 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_forest_1.jpg` | 65123 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_sweet_0.png` | 865541 | mode 0 -> 2 |
| `assets/sketchfab/hero_house_sweet_1.png` | 556378 | mode 0 -> 2 |
| `assets/sketchfab/hero_street_lamp_0.jpg` | 456976 | mode 0 -> 2 |
| `assets/sketchfab/hero_traffic_sign_0.jpg` | 754674 | mode 0 -> 2 |
| `assets/sketchfab/hero_traffic_sign_1.png` | 612783 | mode 0 -> 2 |
| `assets/sketchfab/hero_traffic_sign_2.png` | 2029886 | mode 0 -> 2 |
| `assets/sketchfab/house_single_0.png` | 295080 | mode 0 -> 2 |
| `assets/sketchfab/house_single_1.png` | 408577 | mode 0 -> 2 |
| `assets/sketchfab/house_single_2.png` | 869499 | mode 0 -> 2 |
| `assets/sketchfab/houses_free_0.png` | 1729919 | mode 0 -> 2 |
| `assets/sketchfab/houses_free_1.png` | 324021 | mode 0 -> 2 |
| `assets/sketchfab/houses_free_2.png` | 2603 | mode 0 -> 2 |
| `assets/sketchfab/houses_free_3.png` | 618805 | mode 0 -> 2 |
| `assets/sketchfab/jungle_tree_0.jpg` | 496275 | mode 0 -> 2 |
| `assets/sketchfab/jungle_tree_1.png` | 779905 | mode 0 -> 2 |
| `assets/sketchfab/jungle_tree_2.png` | 466129 | mode 0 -> 2 |
| `assets/sketchfab/jungle_tree_3.png` | 923876 | mode 0 -> 2 |
| `assets/sketchfab/lemon_tree_0.png` | 265863 | mode 0 -> 2 |
| `assets/sketchfab/lemon_tree_1.jpg` | 1081468 | mode 0 -> 2 |
| `assets/sketchfab/lemon_tree_2.jpg` | 1346910 | mode 0 -> 2 |
| `assets/sketchfab/lemon_tree_3.png` | 544744 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_0.jpg` | 804666 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_1.png` | 1343674 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_10.png` | 549729 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_11.png` | 1847146 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_12.png` | 983827 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_13.png` | 635738 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_14.jpg` | 306651 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_15.png` | 644498 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_2.jpg` | 773356 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_3.png` | 681277 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_4.png` | 1519208 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_5.jpg` | 860746 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_6.jpg` | 603174 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_7.png` | 280090 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_8.png` | 1169729 | mode 0 -> 2 |
| `assets/sketchfab/log_cabin_9.jpg` | 652147 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_-_soviet__apartment_building_8k_0.jpg` | 616124 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_-_soviet__apartment_building_8k_1.png` | 451128 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_-_soviet__apartment_building_8k_2.png` | 1159613 | mode 0 -> 2 |
| `assets/sketchfab/low_poly__school_building_0.png` | 155390 | mode 0 -> 2 |
| `assets/sketchfab/low_poly__school_building_1.png` | 8562 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_night_city_building_skyline_0.png` | 1390708 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_night_city_building_skyline_1.png` | 407716 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_night_city_building_skyline_2.png` | 783913 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_night_city_building_skyline_3.png` | 847958 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_night_city_building_skyline_4.png` | 190125 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_stone_cave_0.jpg` | 432451 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_stone_cave_1.png` | 152302 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_stone_cave_2.jpg` | 17476 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_stone_cave_3.png` | 669090 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_0.jpg` | 255546 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_1.png` | 657245 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_10.png` | 283716 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_11.png` | 965554 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_12.png` | 190178 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_13.png` | 12937 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_14.png` | 932057 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_15.png` | 311408 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_16.png` | 23059 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_17.jpg` | 312303 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_18.jpg` | 92514 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_19.jpg` | 209681 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_2.png` | 940667 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_20.png` | 383045 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_21.png` | 526414 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_3.png` | 711420 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_4.png` | 1016497 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_5.jpg` | 758477 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_6.jpg` | 947957 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_7.png` | 575672 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_8.png` | 896999 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_traditional_market_stall_9.png` | 1044327 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_wooden_cart_0.png` | 1220219 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_wooden_cart_1.png` | 379021 | mode 0 -> 2 |
| `assets/sketchfab/low_poly_wooden_cart_2.png` | 1377893 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_0.jpg` | 49001 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_1.png` | 61808 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_2.jpg` | 481973 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_3.png` | 581347 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_4.jpg` | 99466 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_5.png` | 126073 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_6.png` | 169735 | mode 0 -> 2 |
| `assets/sketchfab/maple_tree_7.png` | 57918 | mode 0 -> 2 |
| `assets/sketchfab/medieval_house_0.png` | 1311289 | mode 0 -> 2 |
| `assets/sketchfab/medieval_house_1.png` | 376248 | mode 0 -> 2 |
| `assets/sketchfab/medieval_house_2.png` | 1356605 | mode 0 -> 2 |
| `assets/sketchfab/medieval_house_3.png` | 370987 | mode 0 -> 2 |
| `assets/sketchfab/mosque_low_poly_0.jpg` | 423975 | mode 0 -> 2 |
| `assets/sketchfab/mosque_low_poly_1.jpg` | 418518 | mode 0 -> 2 |
| `assets/sketchfab/mountain_low_poly_for_distant_mountains_0.png` | 1082508 | mode 0 -> 2 |
| `assets/sketchfab/mountain_low_poly_for_distant_mountains_1.png` | 336008 | mode 0 -> 2 |
| `assets/sketchfab/mountain_low_poly_for_distant_mountains_2.png` | 1331879 | mode 0 -> 2 |
| `assets/sketchfab/old_well_with_hanging_bucket_0.jpg` | 544809 | mode 0 -> 2 |
| `assets/sketchfab/old_well_with_hanging_bucket_1.png` | 660091 | mode 0 -> 2 |
| `assets/sketchfab/old_well_with_hanging_bucket_2.png` | 740350 | mode 0 -> 2 |
| `assets/sketchfab/palm_tree_v090_0.png` | 838565 | mode 0 -> 2 |
| `assets/sketchfab/palm_tree_v090_1.png` | 645033 | mode 0 -> 2 |
| `assets/sketchfab/palm_tree_v090_2.png` | 212206 | mode 0 -> 2 |
| `assets/sketchfab/palm_tree_v090_3.png` | 1437996 | mode 0 -> 2 |
| `assets/sketchfab/palm_tree_v090_4.png` | 985376 | mode 0 -> 2 |
| `assets/sketchfab/palm_tree_v090_5.png` | 316614 | mode 0 -> 2 |
| `assets/sketchfab/palm_trees_0.jpg` | 204968 | mode 0 -> 2 |
| `assets/sketchfab/palm_trees_1.png` | 245032 | mode 0 -> 2 |
| `assets/sketchfab/palm_trees_2.png` | 227971 | mode 0 -> 2 |
| `assets/sketchfab/palm_trees_3.png` | 246995 | mode 0 -> 2 |
| `assets/sketchfab/palm_trees_4.jpg` | 215637 | mode 0 -> 2 |
| `assets/sketchfab/palm_trees_5.jpg` | 183708 | mode 0 -> 2 |
| `assets/sketchfab/palm_trees_6.jpg` | 269393 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_0.png` | 48678 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_1.png` | 37135 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_10.png` | 4198 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_11.png` | 71014 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_12.png` | 37004 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_13.png` | 37800 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_14.png` | 72464 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_15.png` | 39540 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_16.png` | 70267 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_17.png` | 30653 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_18.png` | 33562 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_19.png` | 35772 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_2.png` | 108388 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_20.png` | 45758 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_21.png` | 37564 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_22.png` | 35007 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_23.png` | 38985 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_24.png` | 68557 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_25.png` | 37327 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_26.png` | 35524 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_27.png` | 32643 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_28.png` | 35912 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_29.png` | 35783 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_3.png` | 32723 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_30.png` | 34986 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_31.png` | 38669 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_32.png` | 34050 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_33.png` | 39292 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_34.png` | 32958 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_35.png` | 80566 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_36.png` | 81151 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_37.png` | 38031 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_38.png` | 36420 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_39.png` | 34117 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_4.png` | 33257 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_40.png` | 34353 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_41.png` | 33421 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_42.png` | 122398 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_43.png` | 80590 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_44.png` | 41167 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_45.png` | 82225 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_46.png` | 39984 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_47.png` | 26271 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_48.png` | 74239 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_49.png` | 111805 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_5.png` | 75619 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_50.png` | 101424 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_51.png` | 96054 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_52.png` | 84816 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_53.png` | 64142 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_54.png` | 84363 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_6.png` | 80112 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_7.png` | 42046 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_8.png` | 39028 | mode 0 -> 2 |
| `assets/sketchfab/papaya_tree_9.png` | 209430 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_0.jpg` | 190491 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_1.png` | 1142995 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_2.png` | 881255 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_3.jpg` | 641471 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_4.png` | 1194539 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_5.png` | 1109915 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_6.jpg` | 243079 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_7.png` | 58250 | mode 0 -> 2 |
| `assets/sketchfab/park_bench_8.png` | 523529 | mode 0 -> 2 |
| `assets/sketchfab/pine_small_0.png` | 127679 | mode 0 -> 2 |
| `assets/sketchfab/pine_small_1.png` | 2824 | mode 0 -> 2 |
| `assets/sketchfab/pine_tree_0.png` | 740108 | mode 0 -> 2 |
| `assets/sketchfab/pine_tree_1.png` | 255189 | mode 0 -> 2 |
| `assets/sketchfab/pine_tree_v090_0.png` | 345552 | mode 0 -> 2 |
| `assets/sketchfab/pine_tree_v090_1.png` | 416855 | mode 0 -> 2 |
| `assets/sketchfab/pine_tree_v090_2.png` | 667828 | mode 0 -> 2 |
| `assets/sketchfab/rocks_lowpoly_0.jpg` | 300690 | mode 0 -> 2 |
| `assets/sketchfab/rocks_lowpoly_1.png` | 71883 | mode 0 -> 2 |
| `assets/sketchfab/rocks_lowpoly_2.png` | 3514 | mode 0 -> 2 |
| `assets/sketchfab/sakura_tree_0.png` | 1073914 | mode 0 -> 2 |
| `assets/sketchfab/sakura_tree_1.png` | 694430 | mode 0 -> 2 |
| `assets/sketchfab/simple_low_poly_village_buildings_0.png` | 1266 | mode 0 -> 2 |
| `assets/sketchfab/simple_low_poly_village_buildings_1.png` | 1303 | mode 0 -> 2 |
| `assets/sketchfab/simple_low_poly_village_buildings_2.png` | 1278 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_0.png` | 168256 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_1.png` | 145630 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_10.png` | 118754 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_2.png` | 408418 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_3.png` | 36549 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_4.png` | 87631 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_5.png` | 392930 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_6.png` | 35265 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_7.png` | 85205 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_8.png` | 521008 | mode 0 -> 2 |
| `assets/sketchfab/spring_lungwort_9.png` | 48785 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_0.png` | 728785 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_1.png` | 624401 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_10.png` | 161326 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_11.png` | 222 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_12.png` | 263340 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_2.png` | 1145821 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_3.png` | 1485995 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_4.png` | 1245911 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_5.png` | 1349784 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_6.png` | 531087 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_7.png` | 224083 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_8.png` | 722565 | mode 0 -> 2 |
| `assets/sketchfab/stone_lantern_9.png` | 222 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_0.png` | 1242156 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_1.png` | 451690 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_10.png` | 325222 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_11.png` | 20507 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_12.png` | 801926 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_13.png` | 54749 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_2.png` | 1223204 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_3.png` | 1301784 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_4.png` | 464755 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_5.png` | 1186686 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_6.png` | 1034573 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_7.png` | 322806 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_8.png` | 801865 | mode 0 -> 2 |
| `assets/sketchfab/stone_pack_9.png` | 1027630 | mode 0 -> 2 |
| `assets/sketchfab/stylized_bush_0.png` | 550579 | mode 0 -> 2 |
| `assets/sketchfab/stylized_flowers_dandelions_0.png` | 502944 | mode 0 -> 2 |
| `assets/sketchfab/stylized_grass_tuft_0.jpg` | 99173 | mode 0 -> 2 |
| `assets/sketchfab/stylized_grass_tuft_1.png` | 222 | mode 0 -> 2 |
| `assets/sketchfab/stylized_grass_tuft_2.png` | 263340 | mode 0 -> 2 |
| `assets/sketchfab/stylized_rowboat__wooden_dock_0.png` | 14228 | mode 0 -> 2 |
| `assets/sketchfab/stylized_rowboat__wooden_dock_1.png` | 429003 | mode 0 -> 2 |
| `assets/sketchfab/stylized_rowboat__wooden_dock_2.png` | 206480 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_0.jpg` | 601113 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_1.jpg` | 535853 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_10.jpg` | 88030 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_11.png` | 968942 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_12.jpg` | 116882 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_13.jpg` | 109246 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_14.jpg` | 110959 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_15.jpg` | 401827 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_16.jpg` | 133771 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_17.jpg` | 461897 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_18.jpg` | 365976 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_19.jpg` | 449675 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_2.jpg` | 258457 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_20.jpg` | 142345 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_21.jpg` | 123451 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_22.jpg` | 70210 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_23.jpg` | 153783 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_24.jpg` | 122824 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_25.jpg` | 111107 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_26.jpg` | 92383 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_27.jpg` | 83708 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_28.png` | 1011338 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_3.jpg` | 90559 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_4.png` | 1675670 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_5.jpg` | 530106 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_6.jpg` | 608911 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_7.jpg` | 74127 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_8.jpg` | 31494 | mode 0 -> 2 |
| `assets/sketchfab/the_lighthouse_9.jpg` | 203273 | mode 0 -> 2 |
| `assets/sketchfab/tree_unknown_0.png` | 1302136 | mode 0 -> 2 |
| `assets/sketchfab/tree_unknown_1.png` | 564080 | mode 0 -> 2 |
| `assets/sketchfab/tree_unknown_2.png` | 1707684 | mode 0 -> 2 |
| `assets/sketchfab/tree_unknown_3.png` | 363349 | mode 0 -> 2 |
| `assets/sketchfab/tree_unknown_4.png` | 1021074 | mode 0 -> 2 |
| `assets/sketchfab/tree_unknown_5.png` | 1766482 | mode 0 -> 2 |
| `assets/sketchfab/tropical_palm_tree_0.jpg` | 108643 | mode 0 -> 2 |
| `assets/sketchfab/tropical_palm_tree_1.jpg` | 271531 | mode 0 -> 2 |
| `assets/sketchfab/tropical_palm_tree_2.jpg` | 326251 | mode 0 -> 2 |
| `assets/sketchfab/tropical_palm_tree_3.png` | 178175 | mode 0 -> 2 |
| `assets/sketchfab/tuft_of_grass_0.png` | 721294 | mode 0 -> 2 |
| `assets/sketchfab/tuft_of_grass_1.png` | 477672 | mode 0 -> 2 |
| `assets/sketchfab/tuft_of_grass_2.png` | 934178 | mode 0 -> 2 |
| `assets/sketchfab/tuft_of_grass_3.png` | 347879 | mode 0 -> 2 |
| `assets/sketchfab/willow_tree_0.jpg` | 529635 | mode 0 -> 2 |
| `assets/sketchfab/willow_tree_1.png` | 225975 | mode 0 -> 2 |
| `assets/sketchfab/willow_tree_2.jpg` | 1041945 | mode 0 -> 2 |
| `assets/sketchfab/willow_tree_3.png` | 435108 | mode 0 -> 2 |
| `assets/sketchfab/willow_tree_4.png` | 364980 | mode 0 -> 2 |
| `assets/sketchfab/willow_tree_5.png` | 807309 | mode 0 -> 2 |
| `assets/npcs/desi_villager_0.png` | 146489 | mode 0 -> 2 |
| `assets/npcs/desi_villager_1.png` | 1115062 | mode 0 -> 2 |
| `assets/npcs/fisherman_low_poly_0.png` | 1237 | mode 0 -> 2 |
| `assets/npcs/hiker_0.png` | 1202745 | mode 0 -> 2 |
| `assets/npcs/hiker_1.png` | 538033 | mode 0 -> 2 |
| `assets/npcs/hiker_10.png` | 50497 | mode 0 -> 2 |
| `assets/npcs/hiker_11.png` | 508484 | mode 0 -> 2 |
| `assets/npcs/hiker_12.png` | 291169 | mode 0 -> 2 |
| `assets/npcs/hiker_13.png` | 3277 | mode 0 -> 2 |
| `assets/npcs/hiker_14.png` | 126 | mode 0 -> 2 |
| `assets/npcs/hiker_2.png` | 881053 | mode 0 -> 2 |
| `assets/npcs/hiker_3.png` | 302160 | mode 0 -> 2 |
| `assets/npcs/hiker_4.png` | 111 | mode 0 -> 2 |
| `assets/npcs/hiker_5.png` | 274320 | mode 0 -> 2 |
| `assets/npcs/hiker_6.png` | 319792 | mode 0 -> 2 |
| `assets/npcs/hiker_7.png` | 38355 | mode 0 -> 2 |
| `assets/npcs/hiker_8.png` | 385525 | mode 0 -> 2 |
| `assets/npcs/hiker_9.png` | 307520 | mode 0 -> 2 |
| `assets/npcs/low-poly_cartoon_boy_character_0.png` | 190583 | mode 0 -> 2 |
| `assets/npcs/low_poly_african_girl_0.png` | 34872 | mode 0 -> 2 |
| `assets/npcs/male_character_ps1_0.png` | 34119 | mode 0 -> 2 |
| `assets/npcs/man_sitting_0.png` | 1313720 | mode 0 -> 2 |
| `assets/npcs/man_sitting_1.png` | 362629 | mode 0 -> 2 |
| `assets/npcs/man_sitting_10.png` | 44274 | mode 0 -> 2 |
| `assets/npcs/man_sitting_11.png` | 341469 | mode 0 -> 2 |
| `assets/npcs/man_sitting_12.png` | 243226 | mode 0 -> 2 |
| `assets/npcs/man_sitting_13.png` | 4382 | mode 0 -> 2 |
| `assets/npcs/man_sitting_14.png` | 382054 | mode 0 -> 2 |
| `assets/npcs/man_sitting_2.png` | 868805 | mode 0 -> 2 |
| `assets/npcs/man_sitting_3.png` | 322770 | mode 0 -> 2 |
| `assets/npcs/man_sitting_4.png` | 54334 | mode 0 -> 2 |
| `assets/npcs/man_sitting_5.png` | 312237 | mode 0 -> 2 |
| `assets/npcs/man_sitting_6.png` | 108692 | mode 0 -> 2 |
| `assets/npcs/man_sitting_7.png` | 67370 | mode 0 -> 2 |
| `assets/npcs/man_sitting_8.png` | 225810 | mode 0 -> 2 |
| `assets/npcs/man_sitting_9.png` | 272513 | mode 0 -> 2 |
| `assets/npcs/old_village_granny_0.png` | 76506 | mode 0 -> 2 |
| `assets/npcs/old_village_granny_1.png` | 74677 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_0.jpg` | 593740 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_1.jpg` | 328449 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_2.jpg` | 237584 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_3.jpg` | 393170 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_4.jpg` | 367939 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_5.jpg` | 185303 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_6.png` | 1168279 | mode 0 -> 2 |
| `assets/npcs/the_adventurer_7.png` | 830133 | mode 0 -> 2 |
| `assets/npcs/the_noble_craftsman_0.jpg` | 347469 | mode 0 -> 2 |
| `assets/npcs/the_noble_craftsman_1.jpg` | 557322 | mode 0 -> 2 |
| `assets/npcs/the_noble_craftsman_2.jpg` | 24248 | mode 0 -> 2 |
| `assets/npcs/the_noble_craftsman_3.png` | 1062093 | mode 0 -> 2 |
| `assets/npcs/the_noble_craftsman_4.png` | 18634 | mode 0 -> 2 |
| `assets/npcs/the_noble_craftsman_5.jpg` | 7239 | mode 0 -> 2 |
| `assets/npcs/volleyball_player_0.png` | 578244 | mode 0 -> 2 |
| `assets/npcs/volleyball_player_1.png` | 83788 | mode 0 -> 2 |
| `assets/npcs/volleyball_player_2.png` | 834241 | mode 0 -> 2 |
| `assets/npcs/volleyball_player_3.png` | 523667 | mode 0 -> 2 |
| `assets/npcs/volleyball_player_4.png` | 130152 | mode 0 -> 2 |
| `assets/npcs/volleyball_player_5.png` | 971959 | mode 0 -> 2 |
| `assets/npcs/woman_walking_0.png` | 1637922 | mode 0 -> 2 |
| `assets/npcs/woman_walking_1.png` | 1112535 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_0.png` | 309765 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_1.png` | 595019 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_2.png` | 87947 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_3.png` | 161057 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_4.png` | 191514 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_5.png` | 183193 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_6.png` | 340 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_7.png` | 29935 | mode 0 -> 2 |
| `assets/cars/goblin_fixed_8.png` | 18601 | mode 0 -> 2 |
| `assets/cars/jeep_0.jpg` | 360526 | mode 0 -> 2 |
| `assets/cars/jeep_1.png` | 1174226 | mode 0 -> 2 |
## Appendix B — Deleted files (full backup list)

| File | Original size (bytes) | Backup |
|---|---|---|
| `terrain/assets.tres` | 107,419,333 | `/tmp/assets.tres.bak` (rewritten, not deleted; see §1) |
| `assets/ui/btn_play.png` | 3,425,970 | `/tmp/u1_backups/ui_masters/` |
| `assets/ui/btn_missions.png` | 3,170,356 | `/tmp/u1_backups/ui_masters/` |
| `assets/ui/btn_settings.png` | 2,846,504 | `/tmp/u1_backups/ui_masters/` |
| `assets/ui/btn_garage.png` | 2,344,610 | `/tmp/u1_backups/ui_masters/` |
| `assets/ui/btn_play.png.import` | 938 | `/tmp/u1_backups/ui_masters/` |
| `assets/ui/btn_missions.png.import` | 950 | `/tmp/u1_backups/ui_masters/` |
| `assets/ui/btn_settings.png.import` | 949 | `/tmp/u1_backups/ui_masters/` |
| `assets/ui/btn_garage.png.import` | 944 | `/tmp/u1_backups/ui_masters/` |
| `assets/sketchfab/bush_stylized.glb` | 585,288 | `/tmp/u1_backups/bush/` |
| `assets/sketchfab/bush_stylized_0.png` | 550,579 | `/tmp/u1_backups/bush/` |
| `assets/sketchfab/bush_stylized.glb.import` | 1,170 | `/tmp/u1_backups/bush/` |
| `assets/sketchfab/bush_stylized_0.png.import` | 1,032 | `/tmp/u1_backups/bush/` |
| `.godot/imported/*` orphan base `.ctex` (522 files) | 342,458,768 | None — regenerable import cache, unreferenced by any `.import` |

Moved (not deleted): the 5 backdrop PNGs + `.import` files (§7), originals in `/tmp/u1_backups/backdrops/`.
Edited (not deleted): `scripts/home.gd` (30,041 -> 30,270 bytes), `export_presets.cfg` (1,065 -> 1,118 bytes), 517 `.import` files (§4, Appendix A).
