# v1.0.0 Update 1 — Compression Audit (W1, read-only)

**Project:** Rakib's AAA open-world FPS game, Godot 4.7.2 — `~/workspace/aaa-open-world/`
**Date:** 2026-12-11 (Dhaka)
**Scope:** read-only audit. No project file was modified except this report.
**Method:** `find`/`du` size inventory, Python `zipfile` inspection of the existing zip,
Python `struct`/`json` GLB parsing (JSON chunk + BIN chunk, PNG/JPEG headers),
SHA-256/MD5 hashing for duplicate detection, `grep` over all `.gd`/`.tscn`/`.tres`
for asset references. No file was opened in a browser; no Godot import was run
(running `godot --headless --import` would rewrite `.godot/`, so it was deliberately
avoided — see §9 Caveats).

## 0. Headline

| | |
|---|---|
| Zip on disk | `~/workspace/aaa-open-world-project.zip` — **686,248,552 bytes = 654.46 MiB**, **2,297 entries** |
| Uncompressed payload in zip | **824.90 MB** (865,003,631 bytes on disk for the same 2,297 files) |
| Overall zip ratio | 79.3% (only ~171 MB saved by deflate — most bytes are already-compressed PNG/JPEG/GLB) |
| Project folder on disk | 2.9 GB total, but **1.1 GB `.godot/` + 978 MB `screenshots/` + 57 MB `video/` are NOT in the zip** |

**Where the zip MB lives (compressed, i.e. what you actually download):**

| Category | Zip MB | Share of zip |
|---|---|---|
| GLB files (118) | 270.1 | 41.3% |
| Loose PNG files (488) | 249.4 | 38.1% |
| JPG files (103) | 50.2 | 7.7% |
| Terrain `.res` data (20 files: 16 terrain + 4 demo… see §5) | 43.4 | 6.6% |
| `terrain/assets.tres` (1 file) | 15.9 | 2.4% |
| Terrain3D native binaries + brushes (addons) | ~13.4 | 2.0% |
| WEBP references (4) | 3.9 | 0.6% |
| OGG audio (22) | 3.2 | 0.5% |
| Everything else (`.gd`, `.tscn`, `.import`, `.md`, logs…) | ~5.5 | 0.8% |

**The single biggest fact: ~247 MB (38% of the whole zip) is exact duplication.**
518 loose `*_N.png` / `*.jpg` files sitting next to the GLBs are byte-identical
(SHA-256) to textures already embedded inside those same GLBs. Nothing in the
game references the loose copies. Delete them and the zip drops by ~247 MB with
zero visual change. Textures overall are ~65% of the raw payload; GLB geometry
is only ~67 MB.

## 1. The 50 biggest files (excluding `.godot/`, `screenshots/`, `video/`, `exports/`)

Exact byte sizes, measured 2026-12-11. MiB = bytes / 1,048,576.

| # | Bytes | MiB | File |
|---|---|---|---|
| 1 | 107,419,333 | 102.44 | `terrain/assets.tres` |
| 2 | 22,706,084 | 21.65 | `assets/sketchfab/asian_shop_pack_free_gameready.glb` |
| 3 | 14,632,408 | 13.95 | `assets/sketchfab/log_cabin.glb` |
| 4 | 12,603,896 | 12.02 | `assets/sketchfab/low_poly_traditional_market_stall.glb` |
| 5 | 12,160,276 | 11.60 | `assets/sketchfab/stone_pack.glb` |
| 6 | 10,634,608 | 10.14 | `assets/sketchfab/the_lighthouse.glb` |
| 7 | 8,805,528 | 8.40 | `assets/sketchfab/stone_lantern.glb` |
| 8 | 7,737,552 | 7.38 | `assets/sketchfab/banana_plant.glb` |
| 9 | 7,471,032 | 7.12 | `assets/npcs/hiker.glb` |
| 10 | 7,319,936 | 6.98 | `assets/sketchfab/aztec_temple.glb` |
| 11 | 7,144,472 | 6.81 | `assets/npcs/man_sitting.glb` |
| 12 | 7,109,996 | 6.78 | `assets/sketchfab/hero_flowers_pack.glb` |
| 13 | 6,931,172 | 6.61 | `assets/sketchfab/tree_unknown.glb` |
| 14 | 6,383,104 | 6.09 | `assets/sketchfab/big_old_tree.glb` |
| 15 | 6,335,276 | 6.04 | `assets/sketchfab/fence_pack_-_low_poly_game_ready.glb` |
| 16 | 6,259,780 | 5.97 | `assets/sketchfab/park_bench.glb` |
| 17 | 5,821,508 | 5.55 | `assets/sketchfab/autumn_house.glb` |
| 18 | 5,692,816 | 5.43 | `assets/sketchfab/hero_fire_hydrant.glb` |
| 19 | 5,370,692 | 5.12 | `assets/cars/goblin_fixed.glb` |
| 20 | 5,169,112 | 4.93 | `assets/sketchfab/bridge.glb` |
| 21 | 5,073,816 | 4.84 | `assets/sketchfab/boat.glb` |
| 22 | 5,026,672 | 4.79 | `assets/sketchfab/spring_lungwort.glb` |
| 23 | 4,908,128 | 4.68 | `assets/sketchfab/cliff.glb` |
| 24 | 4,851,616 | 4.63 | `assets/sketchfab/maple_tree.glb` |
| 25 | 4,544,560 | 4.33 | `assets/sketchfab/willow_tree.glb` |
| 26 | 4,467,572 | 4.26 | `assets/sketchfab/palm_tree_v090.glb` |
| 27 | 4,466,396 | 4.26 | `assets/npcs/the_adventurer.glb` |
| 28 | 4,443,964 | 4.24 | `assets/sketchfab/fountain.glb` |
| 29 | 4,303,780 | 4.10 | `assets/cars/jeep.glb` |
| 30 | 4,293,196 | 4.09 | `assets/sketchfab/city_buildings.glb` |
| 31 | 4,222,548 | 4.03 | `assets/sketchfab/houses_free.glb` |
| 32 | 4,220,416 | 4.02 | `addons/terrain_3d/bin/libterrain.windows.debug.x86_64.dll` |
| 33 | 4,214,148 | 4.02 | `assets/sketchfab/low_poly_night_city_building_skyline.glb` |
| 34 | 4,186,576 | 3.99 | `assets/sketchfab/tuft_of_grass.glb` |
| 35 | 4,092,276 | 3.90 | `demo/data/terrain3d_00-02.res` |
| 36 | 4,081,900 | 3.89 | `assets/sketchfab/house_pack_8.glb` |
| 37 | 4,020,614 | 3.83 | `demo/data/terrain3d_00-01.res` |
| 38 | 4,010,460 | 3.82 | `assets/sketchfab/hero_traffic_sign.glb` |
| 39 | 3,949,672 | 3.77 | `assets/sketchfab/papaya_tree.glb` |
| 40 | 3,894,964 | 3.71 | `demo/data/terrain3d_00_00.res` |
| 41 | 3,876,864 | 3.70 | `addons/terrain_3d/bin/libterrain.linux.debug.x86_64.so` |
| 42 | 3,720,264 | 3.55 | `assets/sketchfab/lemon_tree.glb` |
| 43 | 3,712,868 | 3.54 | `assets/sketchfab/farmhouse.glb` |
| 44 | 3,694,596 | 3.52 | `assets/sketchfab/bush_buxus.glb` |
| 45 | 3,643,988 | 3.48 | `assets/sketchfab/low_poly_wooden_cart.glb` |
| 46 | 3,627,136 | 3.46 | `assets/sketchfab/grass_pack_15.glb` |
| 47 | 3,572,392 | 3.41 | `addons/terrain_3d/bin/libterrain.android.debug.arm64.so` |
| 48 | 3,549,184 | 3.38 | `addons/terrain_3d/bin/libterrain.windows.release.x86_64.dll` |
| 49 | 3,538,968 | 3.38 | `addons/terrain_3d/bin/libterrain.android.debug.arm32.so` |
| 50 | 3,538,520 | 3.37 | `assets/npcs/volleyball_player.glb` |

Top 50 sum ≈ 300 MB raw (~36% of the 825 MB payload). Note #1 alone is 102 MB —
12% of the whole zip's raw size — and it is 96% ASCII overhead (see §4).

## 2. The existing zip

- File: `~/workspace/aaa-open-world-project.zip`, 686,248,552 bytes (654.46 MiB), dated 2026-12-10 20:10 Dhaka.
- Entries: **2,297** — exactly matches the current on-disk count of zip-eligible files
  (all files except `.godot/`, `screenshots/`, `video/`, `exports/`), and a filename-by-filename
  diff found **zero files in the zip that are not on disk and zero on disk that are not in the zip**.
  The zip is a faithful snapshot of the project as of 20:10 Dec 10 (only `TEST_REPORT.md`
  changed after, at 20:11).
- All entries live under the `aaa-open-world/` prefix.
- **Zero** entries from `screenshots/`, `video/`, `.godot/`, `exports/` — confirmed by prefix scan.
- Uncompressed 824.90 MB → compressed 654.07 MiB payload (+ ~0.4 MB zip overhead).

### 20 biggest zip entries (uncompressed size; all match disk byte-for-byte)

| # | Bytes | MiB | Zip entry |
|---|---|---|---|
| 1 | 107,419,333 | 102.44 | `aaa-open-world/terrain/assets.tres` |
| 2 | 22,706,084 | 21.65 | `aaa-open-world/assets/sketchfab/asian_shop_pack_free_gameready.glb` |
| 3 | 14,632,408 | 13.95 | `aaa-open-world/assets/sketchfab/log_cabin.glb` |
| 4 | 12,603,896 | 12.02 | `aaa-open-world/assets/sketchfab/low_poly_traditional_market_stall.glb` |
| 5 | 12,160,276 | 11.60 | `aaa-open-world/assets/sketchfab/stone_pack.glb` |
| 6 | 10,634,608 | 10.14 | `aaa-open-world/assets/sketchfab/the_lighthouse.glb` |
| 7 | 8,805,528 | 8.40 | `aaa-open-world/assets/sketchfab/stone_lantern.glb` |
| 8 | 7,737,552 | 7.38 | `aaa-open-world/assets/sketchfab/banana_plant.glb` |
| 9 | 7,471,032 | 7.12 | `aaa-open-world/assets/npcs/hiker.glb` |
| 10 | 7,319,936 | 6.98 | `aaa-open-world/assets/sketchfab/aztec_temple.glb` |
| 11 | 7,144,472 | 6.81 | `aaa-open-world/assets/npcs/man_sitting.glb` |
| 12 | 7,109,996 | 6.78 | `aaa-open-world/assets/sketchfab/hero_flowers_pack.glb` |
| 13 | 6,931,172 | 6.61 | `aaa-open-world/assets/sketchfab/tree_unknown.glb` |
| 14 | 6,383,104 | 6.09 | `aaa-open-world/assets/sketchfab/big_old_tree.glb` |
| 15 | 6,335,276 | 6.04 | `aaa-open-world/assets/sketchfab/fence_pack_-_low_poly_game_ready.glb` |
| 16 | 6,259,780 | 5.97 | `aaa-open-world/assets/sketchfab/park_bench.glb` |
| 17 | 5,821,508 | 5.55 | `assets/sketchfab/autumn_house.glb` |
| 18 | 5,692,816 | 5.43 | `aaa-open-world/assets/sketchfab/hero_fire_hydrant.glb` |
| 19 | 5,370,692 | 5.12 | `aaa-open-world/assets/cars/goblin_fixed.glb` |
| 20 | 5,169,112 | 4.93 | `aaa-open-world/assets/sketchfab/bridge.glb` |

### Zip weight by extension (raw → compressed)

| Ext | Count | Raw MB | Zip MB | Zip ratio |
|---|---|---|---|---|
| glb | 118 | 314.94 | 270.08 | 85.8% |
| png | 488 | 249.95 | 249.40 | 99.8% |
| tres | 10 | 102.46 | 15.86 | 15.5% |
| jpg | 103 | 50.87 | 50.15 | 98.6% |
| res | 20 | 45.08 | 43.35 | 96.2% |
| so | 6 | 18.90 | 5.84 | 30.9% |
| exr | 35 | 10.97 | 4.74 | 43.2% |
| dll | 2 | 7.41 | 2.56 | 34.5% |
| wasm | 2 | 4.29 | 0.80 | 18.7% |
| webp | 4 | 3.95 | 3.89 | 98.4% |
| ogg | 22 | 3.22 | 3.17 | 98.4% |
| dylib/debug/release + rest | ~290 | ~13.2 | ~4.2 | ~32% |
| **Total** | **2,297** | **824.90** | **654.07** | **79.3%** |

Reading: PNG/JPG/GLB/RES barely compress (96–100% ratio) — every raw MB deleted
saves ~1 MB of zip. Only `.tres` (ASCII decimal arrays) and native binaries compress well.

## 3. Texture inventory — top 15 GLBs

Parsed directly from each GLB's JSON + BIN chunks (image count, embedded byte length,
PNG/JPEG magic + dimensions). 118 GLBs total: 114 in `assets/` + 4 in `demo/assets/models/`.

| GLB | File MB | Images | Embedded tex MB | Max texture | Formats | Notes |
|---|---|---|---|---|---|---|
| asian_shop_pack_free_gameready.glb | 21.65 | 28 | 18.95 | 1024×1024 | PNG 25, JPEG 3 | 41 meshes |
| log_cabin.glb | 13.95 | 16 | 13.02 | 1024×1024 | JPEG 6, PNG 10 | |
| low_poly_traditional_market_stall.glb | 12.02 | 22 | 11.49 | 1024×1024 | JPEG 6, PNG 16 | |
| stone_pack.glb | 11.60 | 14 | 9.78 | 1024×1024 | PNG 14 | |
| the_lighthouse.glb | 10.14 | 29 | 9.28 | 1024×1024 | JPEG 26, PNG 3 | 119 meshes — mesh-heavy |
| stone_lantern.glb | 8.40 | 13 | 8.09 | 1024×1024 | PNG 13 | |
| banana_plant.glb | 7.38 | 15 | 7.18 | 1024×1024 | PNG 15 | |
| hiker.glb | 7.12 | 15 | 4.87 | 1024×1024 | PNG 15 | |
| aztec_temple.glb | 6.98 | 6 | 4.70 | 1024×1024 | PNG 6 | 46 meshes |
| man_sitting.glb | 6.81 | 15 | 4.70 | 1024×1024 | PNG 15 | |
| hero_flowers_pack.glb | 6.78 | 12 | 6.26 | 1024×1024 | PNG 12 | |
| tree_unknown.glb | 6.61 | 6 | 6.41 | 1024×1024 | PNG 6 | |
| big_old_tree.glb | 6.09 | 4 | 2.82 | 1024×1024 | PNG 3, JPEG 1 | **1,502 meshes / 6,009 accessors — geometry-heavy outlier** |
| fence_pack_-_low_poly_game_ready.glb | 6.04 | 3 | 4.74 | 1024×1024 | PNG 3 | 112 meshes |
| park_bench.glb | 5.97 | 9 | 5.71 | 1024×1024 | JPEG 2, PNG 6 | |
| **Top 15 total** | **137.2** | **207** | **118.01** | — | **mostly PNG** | **textures = 86% of these files** |

**All 114 GLBs under `assets/`: 314.6 MB total = 247.1 MB embedded textures (79%) + 67.5 MB geometry/animations/rest.**
(The 4 demo GLBs add <1 MB and were not texture-profiled.)

**Oversized textures: NONE found in the top 15 — no 2K/4K textures at all.**
Max embedded texture anywhere in the top 15 is 1024×1024. The bloat is not resolution;
it is (a) lossless PNG where JPEG/WebP would do (most of these are opaque, photographic
Sketchfab textures — PNG is the wrong codec), and (b) sheer count (207 images in 15 files).
Downscaling is therefore NOT the first lever for these models — re-encoding is.
The one geometry exception is `big_old_tree.glb` (only 2.82 MB textures in a 6.09 MB file;
1,502 meshes) and secondarily `the_lighthouse.glb` (119 meshes) and `fence_pack…` (112 meshes)
— candidates for mesh merge / Draco compression, not texture work.

## 4. Duplicate textures

### (a) Loose files vs GLB-embedded textures — THE finding
- Loose images under `assets/` (excluding `assets/ui/`): **527 files, 247.09 MB raw**
  (365 in `assets/sketchfab/` = 191.35 MB; 60 in `assets/npcs/` = 19.70 MB;
  remainder in `assets/cars/` and elsewhere).
- SHA-256 comparison against all 513 distinct embedded texture blobs across all GLBs:
  **518 of 519 checked loose images are byte-identical to a texture embedded in a GLB —
  247.08 MB of exact duplicates.** Only `assets/canopy_leaf.png` (15,771 bytes) is unique.
- Spot-check before the full run: 51/51 loose PNGs across 5 sampled GLBs matched byte-for-byte.
- **Zero references:** no `.gd`, `.tscn` or `.tres` anywhere in the project references a loose
  `assets/sketchfab/*.png`, `assets/npcs/*.png` or `assets/cars/*.png/.jpg`. GLBs are loaded
  by basename (`scripts/props.gd`: `SKETCHFAB_DIR = "res://assets/sketchfab/"` + `"barn.glb"` etc.)
  and carry their textures internally. The loose files are Sketchfab-download leftovers.
- Each loose image also has a `.import` file (755 `.import` files in the zip, 0.75 MB raw) —
  deleting the images deletes their `.import` files too.
- **Expected saving if deleted: ~247 MB of zip (PNG/JPG zip ratio ~99%, so raw saving ≈ zip saving).**

### (b) Duplicate textures embedded across different GLBs
- **Essentially none.** Across the top 15 GLBs, the only repeated hash was a 222-byte PNG
  duplicated twice *inside* `aztec_temple.glb` itself (0 MB). No shared texture was found
  between different models. (Caveat: comparison is by exact bytes; visually identical
  textures re-encoded at different quality would not match — not measured.)

### (c) Duplicate files on disk (MD5 over all 2,299 zip-eligible files)
- Only **8 duplicate groups, 1.14 MB wasted** in total. The only material one:
  `assets/sketchfab/stylized_bush.glb` == `assets/sketchfab/bush_stylized.glb` (0.56 MB each)
  plus their matching `stylized_bush_0.png` / `bush_stylized_0.png` (0.53 MB each).
  `bush_stylized.glb` is also the **only GLB with no mention anywhere in code** (§7).
  The rest are tiny duplicate test logs and 4 identical 1×1-ish `hero_house_*_0.png` files.
- The four 1,581,369-byte Terrain3D brush EXRs (`texture3/4/5/stones.exr`) have identical
  sizes but **different hashes** — not duplicates, verified.

## 5. Terrain — `terrain/assets.tres` (107,419,333 bytes = 102.44 MB)

**What is inside it:** a `Terrain3DAssets` resource with **8 texture slots**
(grass, dirt, sand, rock, snow, asphalt, jungle, drygrass — ids 0–7), each with an
albedo + normal texture = **16 embedded 512×512 RGBA8 images with mipmaps**.
Each image's raw data is 1,398,100 bytes (512×512×4 × 4/3 mip chain) = **21.33 MB of
real pixel data in total**. The file is 107.42 MB because Godot's text `.tres` writer
stores every byte as an ASCII decimal number (`PackedByteArray(136, 148, 76, 255, …)`),
roughly 5× expansion. ~86 MB of the file is pure text overhead.

**Proof it duplicates files already on disk:** the first embedded image's raw RGBA
pixels SHA-256-match `terrain/textures/grass.png` exactly (verified for grass; the
other 15 follow the same pattern — same 8 names, same 512×512, same albedo/normal
pairing). The same 8 materials exist in **three** places:
1. embedded raw in `assets.tres` — 102.44 MB raw / **15.86 MB in the zip** (deflate loves ASCII);
2. `terrain/textures/*.png` (16 files, 512×512) — ~8 MB, **live and referenced**;
3. `terrain/pbr/*.jpg` (10 files, 1024×1024) — ~18 MB, **generator inputs only, not referenced at runtime** (§7).

**Why it is that big:** `tests/regen_textures_v070.gd` built it with `ResourceSaver.save()`
from in-memory `Image`s — Godot serialised the images inline as decimal arrays instead
of referencing external files. It is live (`scripts/world.gd:114` loads
`res://terrain/assets.tres`), so it cannot just be deleted — but it can be re-saved
with external texture references (the PNGs already exist) or as binary `.res`.

**Expected saving if re-saved with external refs: ~15.8 MB of zip** (the `.tres` shrinks
to a few KB; the PNGs it would point at are already shipped).

**Terrain3D texture slots (from `assets.tres`):** grass (uv 0.25), dirt (0.2), sand (0.15),
rock (0.2), snow (0.08), asphalt (0.18), jungle (0.12), drygrass (0.12) — all 512×512
albedo + normal. `texture_quality.gd` swaps these at runtime for 256×256 (`med/`) and
128×128 (`low/`) pre-generated variants in `terrain/textures/med|low/` (2.2 MB + 0.6 MB) —
those variants are live and must be kept.

**Terrain heightmap `.res` files:** 16 files in `terrain/`, ~2.1–2.4 MB each, **34.2 MB total**,
all with unique MD5s. BUT they cover only **9 distinct regions** — the filenames are
separator variants of the same region coordinates, e.g. region (1,1) exists as
`terrain3d-01-01.res`, `terrain3d_01-01.res`, `terrain3d-01_01.res` AND `terrain3d_01_01.res`.
`scripts/world.gd:106` sets `data_directory = "res://terrain"`, so Terrain3D discovers
these by filename convention; which separator variant(s) it actually reads could **not**
be verified read-only (the C++ loader source is not shipped in the addon — only compiled
binaries — and running the editor import was out of scope). **~7 files ≈ 15 MB are
probably stale duplicates of the same regions — VERIFY in the editor before deleting.**
If confirmed, saving ≈ 15 MB of zip (`.res` zip ratio 96%).

**Other terrain files:** `terrain/map_topdown.png` (2,207,318 bytes, 1024×1024) — live,
used by HUD minimap + fullscreen map (`scripts/hud.gd`, `scripts/fullscreen_map.gd`).
`terrain/material.tres` is an empty `Terrain3DMaterial` (a few dozen bytes). `height_stats.txt` trivial.

## 6. Audio — confirmed clean

- **Zero WAV files in the project. Zero MP3s. OGG only — 22 files, 3.22 MB raw / 3.17 MB zip.**
- 10 biggest OGGs:

| # | Bytes | File |
|---|---|---|
| 1 | 502,815 | `assets/sounds/engine_jeep.ogg` |
| 2 | 407,098 | `assets/sounds/music_serene_view.ogg` |
| 3 | 234,465 | `assets/sounds/ambient_forest.ogg` |
| 4 | 230,154 | `assets/sounds/ambient_crickets.ogg` |
| 5 | 225,397 | `assets/sounds/ambient_waves_rough.ogg` |
| 6 | 224,194 | `assets/sounds/ambient_birds.ogg` |
| 7 | 216,892 | `assets/sounds/ambient_river.ogg` |
| 8 | 215,169 | `assets/sounds/ambient_city.ogg` |
| 9 | 212,948 | `assets/sounds/ambient_waves_calm.ogg` |
| 10 | 157,059 | `assets/sounds/engine_goblin.ogg` |

Audio is 0.5% of the zip. Nothing to do here; do not spend Update 1 effort on sound.

## 7. Dead weight (unused / shippable-elsewhere)

All "unused" verdicts are by `grep` over every `.gd` / `.tscn` / `.tres` / `project.godot`
for the filename, basename, or stem. GLBs are loaded by basename string in `props.gd` /
`npcs.gd` / `vegetation.gd` / `car_data.gd`, so basename mentions count as used.

| Item | Raw size | Zip cost | Verdict |
|---|---|---|---|
| Loose `*_N.png` / `*.jpg` next to GLBs (518 files) | 247.08 MB | ~247 MB | **Dead — byte-identical to embedded GLB textures, zero references (§4a)** |
| `demo/` — Terrain3D addon demo (scenes, 3 terrain `.res`, 12 MB textures, 4 GLBs) | 24.85 MB | ~23 MB | **Dead — zero references from game code/scenes** |
| `terrain/pbr/*.jpg` (10 files, 1024²) | ~18 MB | ~17.7 MB | **Dead at runtime — inputs to one-time generator `tests/regen_textures_v070.gd` only**; keep in repo history, not in the distribution zip |
| `assets/ui/btn_play.png`, `btn_missions.png`, `btn_settings.png`, `btn_garage.png` (2240×1120 masters) | 11.24 MB | ~11.2 MB | **Dead — superseded.** `scripts/home.gd` uses the `btn_*_btn.png` copies (PLAY 1120×560, row 352×176, ~1.3 MB total); the 2240×1120 masters have zero references. (The header comment in `home.gd` still claims the masters are used — it is stale.) |
| `terrain/terrain3d*.res` separator-variant duplicates (~7 files) | ~15 MB | ~15 MB | **Probably dead — UNVERIFIED, editor check required (§5)** |
| `references/*.webp` (4 AI reference images) | 3.95 MB | 3.89 MB | Unused at runtime (zero references); visual-comparison refs, not game assets |
| `tests/` (86 logs + scripts, 3.7 MB total incl. `TEST_REPORT.md` 171 KB) | 3.7 MB | ~0.7 MB | Not game content; excludable from the distribution zip (logs compress well) |
| `addons/terrain_3d/bin/` non-Android binaries (Windows/Linux/macOS/iOS/Web, debug + release) | ~35 MB of 40 MB | ~10 MB | Dead for this project: export preset is **Android arm64-v8a only** (`export_presets.cfg`). Keep `libterrain.android.release.arm64.so` (+ debug arm64 for dev). Editor still needs a desktop lib for local runs — keep one desktop release lib if the team edits on PC |
| `addons/terrain_3d/brushes/*.exr` (35 files) | 10.97 MB | 4.74 MB | Editor-only brush textures; not needed at runtime or in the zip |
| `assets/sketchfab/bush_stylized.glb` (+ `bush_stylized_0.png`) | 0.56 + 0.53 MB | ~1.1 MB | Unused AND a byte-duplicate of `stylized_bush.glb` (§4c) |
| **Dead-weight total (excluding unverified `.res` variants)** | **~316 MB raw** | **~315 MB zip** | dominated by the 247 MB loose-image duplicates |

Also small: 755 `.import` files (0.75 MB raw) and 200 `.uid` files — negligible; they shrink
automatically when their source images are deleted. `exports/` is empty (0 bytes).
`scenes/` contains only `main.tscn` (4 KB) — everything else is built at runtime from scripts.

## 8. Excluded from the zip — stated explicitly

These are **NOT counted as zip weight** and are **NOT part of the 655 MB**:

| Directory | Size | Files | In zip? |
|---|---|---|---|
| `screenshots/` | 978 MB (1,021,832,404 bytes) | 1,032 | **No — verified, zero entries** |
| `video/` | 57 MB (59,010,788 bytes) | 16 | **No — verified, zero entries** |
| `.godot/` (import cache) | 1.1 GB (1,147,715,722 bytes) | — | **No — verified, zero entries** |
| `exports/` | 0 bytes (empty) | 0 | n/a |

If any future zip accidentally includes `screenshots/`, it would nearly triple in size.
Recommend an explicit exclude list in the zip script.

## 9. Top-10 biggest files — before / after skeleton

Fill in the "After" column once compression work lands. "After" targets below are the
audit's estimates, not measurements.

| # | File | Before (bytes) | After (bytes) | Action |
|---|---|---|---|---|
| 1 | `terrain/assets.tres` | 107,419,333 | ~5,000 (est.) | Re-save with external texture refs |
| 2 | `assets/sketchfab/asian_shop_pack_free_gameready.glb` | 22,706,084 | TBD | Re-encode embedded PNG→JPEG/WebP; delete loose `asian_shop_*_N.png` |
| 3 | `assets/sketchfab/log_cabin.glb` | 14,632,408 | TBD | Same as #2 |
| 4 | `assets/sketchfab/low_poly_traditional_market_stall.glb` | 12,603,896 | TBD | Same as #2 |
| 5 | `assets/sketchfab/stone_pack.glb` | 12,160,276 | TBD | Same as #2 (all-PNG) |
| 6 | `assets/sketchfab/the_lighthouse.glb` | 10,634,608 | TBD | Same as #2; also mesh-heavy (119 meshes) |
| 7 | `assets/sketchfab/stone_lantern.glb` | 8,805,528 | TBD | Same as #2 (all-PNG) |
| 8 | `assets/sketchfab/banana_plant.glb` | 7,737,552 | TBD | Same as #2 (all-PNG) |
| 9 | `assets/npcs/hiker.glb` | 7,471,032 | TBD | Same as #2 (all-PNG) |
| 10 | `assets/sketchfab/aztec_temple.glb` | 7,319,936 | TBD | Same as #2 (all-PNG) |
| — | Loose images beside the above GLBs (not in top 10 individually, ~247 MB combined) | ~247,080,000 | 0 | Delete — byte-identical duplicates (§4a) |

## 10. Top 5 compression recommendations (ranked by expected zip saving)

### 1. Delete the 518 loose duplicate images next to the GLBs — ~247 MB saved (~38% of the zip)
Zero risk to visuals: SHA-256-verified byte-identical to textures already embedded in the
GLBs, zero code references. Delete the `*_N.png` / `*.jpg` files in `assets/sketchfab/`,
`assets/npcs/`, `assets/cars/` (keep the 16 KB `assets/canopy_leaf.png` — the one unique
loose image — and confirm it is actually loaded before keeping it) plus their `.import`
files. Verify afterwards with one editor import + in-game spot check that props/NPCs/cars
still render. **This one action takes the zip from 654 MB to ~407 MB.**

### 2. Re-encode GLB embedded textures PNG → JPEG (opaque) / WebP (alpha) — est. 80–130 MB saved
Embedded textures are 247.1 MB, ~79% of all GLB bytes, mostly lossless PNG at 1024².
Opaque Sketchfab textures re-encoded as quality-85 JPEG typically shrink 60–75%; textures
needing alpha go to WebP. Even a conservative 40% average = ~99 MB zip saving. Requires a
GLB rebuild pipeline (gltf-transform / Blender batch) and a **visual gate**: screenshot
compare before/after, since this is the only recommendation that can change how the game
looks. Do NOT downscale first — there are no 2K/4K textures; resolution is not the problem.
Geometry side-note: run Draco/mesh-opt on the mesh-heavy outliers (`big_old_tree.glb`,
`the_lighthouse.glb`, `fence_pack…glb`) — geometry is only 67.5 MB total, so this is a
second-order win (~10–20 MB at best).

### 3. Exclude dead weight from the distribution zip — est. ~60–70 MB saved
`demo/` (~23 MB zip), `terrain/pbr/*.jpg` (~17.7 MB), unused 2240×1120 UI masters (~11.2 MB),
`references/*.webp` (~3.9 MB), `tests/` logs (~0.7 MB zip), non-Android Terrain3D binaries +
brush EXRs (~15 MB zip combined). None of it is loaded by the game. Implement as a zip
exclude-list (keep the files in the repo) rather than deleting, except the UI masters which
can be deleted outright. If the `.res` separator variants (§5) are confirmed dead, add ~15 MB.

### 4. Re-save `terrain/assets.tres` with external texture references — ~15.8 MB saved
The 8 materials already exist as `terrain/textures/*.png` (live, referenced). Re-running the
generator to emit external refs (or saving as binary `.res`) removes ~102 MB raw / ~15.8 MB
zip of ASCII decimal arrays. Free saving, no visual change — but the `.tres` is load-bearing
(`world.gd:114`), so regenerate it with the same slot names/ids/uv_scales and re-test terrain.

### 5. Re-encode the live UI + terrain PNGs that remain — est. 5–10 MB saved
After #1–#4, the remaining big PNGs are the `_btn` home-screen buttons (~1.3 MB),
`terrain/textures/*.png` + `med/` + `low/` (~11 MB), and `map_topdown.png` (2.2 MB).
These are small individually; converting the opaque ones to JPEG/WebP or running them
through a PNG optimiser (oxipng/zopfli) is worth ~5–10 MB. Lowest priority — do it last,
and keep the `low/`/`med/` variants in sync with `texture_quality.gd`.

**Projected total:** 654 MB → ~407 MB after #1 → ~330 MB after #3+#4 → **~230–250 MB after #2**
(about a 60–65% reduction). Ranges are estimates: #1 and #4 are measured quantities;
#2 depends on codec/quality choices; #3 depends on the exclude list. Audio needs no work
(3.2 MB total, OGG only, no WAVs shipped).

## 11. Caveats — what could NOT be measured

1. **Terrain `.res` separator variants (§5):** ~7 files (~15 MB) look like stale duplicates,
   but which variant Terrain3D loads is not determinable from files on disk (native loader
   source not shipped). Needs an editor load test. Do not delete on this audit's word alone.
2. **Cross-GLB texture duplicates by appearance:** only exact-byte matches were checked.
   Visually identical textures saved at different encodings would not match; the true
   shareable-texture saving could be slightly higher than the 0 MB measured.
3. **Runtime texture memory (VRAM):** not measured — this audit is about zip bytes, not
   GPU memory. `texture_quality.gd` already documents 19.0 → 4.75 → 0.69 MiB for terrain+roads.
4. **Godot import behaviour:** deleting loose PNGs was verified safe by reference search only,
   not by an editor re-import (avoided to stay read-only). A re-import after deletion is the
   required confirmation step.
5. **`.godot/` cache (1.1 GB):** excluded from the zip; its size was not audited file-by-file.
6. **APK size impact:** this audit covers the source zip only. The Android export (`arm64-v8a`,
   `export_filter = all_resources`) will carry the same assets plus its own packaging; the
   same deletions will shrink the APK, but by a different amount — measure separately.
