# CREDITS — RAKIB OPEN WORLD

## Engine & libraries
- **Godot Engine 4.7.2** — MIT License — https://godotengine.org
- **Terrain3D v1.0.2-stable** by Tokisan Games (Cory Petkovsek, Roope Palmroos & contributors) — MIT License — https://github.com/TokisanGames/Terrain3D
  - File: `addons/terrain_3d/` (full text: `addons/terrain_3d/LICENSE.txt`)
  - Physics: Godot's built-in **Jolt Physics** (no extension needed in 4.4+).

## Sketchfab models — all CC Attribution (credit required), downloaded via Sketchfab
Author names below are the Sketchfab usernames as shown on each model page.

### City / Village / Real estate
| File | Author | Licence | Notes |
|---|---|---|---|
| autumn_house.glb (5.6 MB, 8k tris) | Zhenya | CC Attribution | Village houses |
| simple_low_poly_village_buildings.glb (1.9 MB, 36.1k tris) | jeebs | CC Attribution | Village building pack |
| low_poly_-_soviet__apartment_building_8k.glb (3.0 MB, 10.4k tris) | Colin.Greenall | CC Attribution | City apartments |
| low_poly_night_city_building_skyline.glb (4.1 MB, 6.1k tris, 12 buildings) | 99.Miles | CC Attribution | City skyline backdrop |
| asian_shop_pack_free_gameready.glb (22 MB, 39.2k tris) | abhayexe | CC Attribution | City shops — LARGEST file; Android export compresses its textures to ETC2/ASTC |
| low_poly__school_building.glb (423 KB, 4.3k tris) | Vigneshwar | CC Attribution | City school |
| mosque_low_poly.glb (1.2 MB, 8k tris) | hamzaunity3d | CC Attribution | City mosque |
| bridge.glb (5.0 MB, 5k tris) | atillakurt | CC Attribution | Bridge over the river |

### Water props
| File | Author | Licence | Notes |
|---|---|---|---|
| stylized_rowboat__wooden_dock.glb (1.3 MB, 22.2k tris) | pixelzedge | CC Attribution | Coast dock + rowboat |
| boat.glb (4.9 MB, 939 tris) | DJMaesen | CC Attribution | Sea boats (bobbing) |
| fountain.glb (4.3 MB, 3k tris) | yorre.detavernier | CC Attribution | City centre plaza |
| low_poly_waterfall_diorama.glb (711 KB, 8.3k tris) | MrEliptik | CC Attribution | Mountain waterfall |
| the_lighthouse.glb (11 MB, 13.3k tris) | cotman sam | CC Attribution | Coast lighthouse |

### Nature (second batch — verified, not duplicates)
| File | Author | Licence | Notes |
|---|---|---|---|
| mountain_low_poly_for_distant_mountains.glb (2.9 MB) | — | CC Attribution | Far north mountain rim |
| cliff.glb (4.7 MB) | — | CC Attribution | Mountain cliffs |
| low_poly_stone_cave.glb (1.9 MB) | — | CC Attribution | Mountain caves |
| handpainted_pine_tree.glb (290 KB) | — | CC Attribution | Jungle/village pines (MultiMesh). Note: a Sketchfab comment reports flipped trunk normals — the game renders this tree double-sided as a workaround. |
| palm_trees.glb (1.7 MB) | — | CC Attribution | Coast/river palms (MultiMesh) |
| free_pack_-_stylized_hay_bale.glb (2.6 MB, 4.4k tris) | PolyOne Studio | CC Attribution | Village field hay bales |

### Jungle / Village — batch 2 (9 files, verified on disk 2026-12-09, 28 GLBs total)
| File | Author | Licence | Notes |
|---|---|---|---|
| banana_tree_low_poly.glb (1.2 MB, 9.4k tris) | EmiyaSyahriel | CC Attribution | Jungle bananas (MultiMesh) |
| bamboo_bush.glb (1.2 MB, 1.1k tris) | sujirour | CC Attribution | Jungle bamboo (MultiMesh) |
| jungle_tree.glb (3.4 MB, 13.7k tris) | KirillSeO | CC Attribution | Jungle hero tree (MultiMesh, 30 only — heavy) |
| stylized_bush.glb (572 KB, 988 tris) | Daniel | CC Attribution | Jungle/village ground cover (MultiMesh) |
| fern_grass_02.glb (502 KB, 2.1k tris, 512 texture) | POLYSCAN | CC Attribution | Jungle floor ferns (MultiMesh) |
| old_well_with_hanging_bucket.glb (2.2 MB, 7.3k tris) | Glowbox 3D | CC Attribution | Village centre well — NoAI tag (no AI-training use; normal in-game use is fine) |
| low_poly_wooden_cart.glb (3.5 MB, 16.5k tris) | ClintonAbbott.Art | CC Attribution | Village carts |
| fence_pack_-_low_poly_game_ready.glb (6.1 MB, 13.4k tris) | TampaJoey | CC Attribution | Village fence runs — NoAI tag (no AI-training use; normal in-game use is fine) |
| low_poly_traditional_market_stall.glb (13 MB, 8.4k tris) | Nisa Nurul Azizah | CC Attribution | Village + city market stalls |

> The second download batch first claimed 15 models, but only ONE new file was actually on disk at that point (the hay bale pack); the other 5 files it captured (mountain, cliff, cave, pine, palm) were duplicates of batch-1 files and are counted once above. The 9 remaining models were re-downloaded and verified on disk 2026-12-09 (28 GLBs, 109 MB total in sess-107458501/) — all 9 are integrated above. No downloads are pending for this round.

## Palworld round v0.6.0 — batch 3 (18 files, verified on disk 2026-12-09, 80 MB total in `~/workspace/browser_downloads/sess-630061060/`)
All 18 are CC Attribution per the download report. **Author names are NOT recoverable from the files** — the GLB metadata carries no copyright field (only the Sketchfab exporter version, e.g. Sketchfab-12.68.0), and no model-page notes were saved with the downloads. Author is therefore recorded as "not in file" below; the model name + source session + licence are recorded instead, as the honest record. If an author name is found later (e.g. from the Sketchfab model pages), this table should be updated with it.

| File (in `assets/sketchfab/`) | Author | Licence | Size / tris (probed in Godot) | Notes |
|---|---|---|---|---|
| tuft_of_grass.glb | not in file | CC Attribution | 4.0 MB / 28,688 | Real grass tuft — HERO ONLY (3 at meadow close-up); 28.7k tris per instance is far too heavy for map-wide use. Duplicate of an earlier download batch (go-dot-game sess-3236821621), new to THIS project. |
| stylized_grass_tuft.glb | not in file | CC Attribution | 368 KB / 224 | Leafy-rosette ground cover (reads as a small succulent-like plant, not blade grass) — cheap workhorse, 700 placed. |
| spring_lungwort.glb | not in file | CC Attribution | 4.8 MB / 35,096 | Purple/blue flowering plant — HERO ONLY (3 at meadow close-up); 35.1k tris per instance. |
| stylized_flowers_dandelions.glb | not in file | CC Attribution | 584 KB / 1,816 | Orange flower + dandelion patch (3.4 m wide per instance), 100 placed in meadows/village. |
| sakura_tree_01_-_low_poly_model.glb | not in file | CC Attribution | 2.2 MB / 7,007 | DUPLICATE — byte-identical (same md5) to the existing `sakura_tree.glb`, already integrated in v0.4. NOT re-copied, counted once. |
| coconut_tree.glb | not in file | CC Attribution | 1.9 MB / 1,412 | Renders correctly — leaf texture uses alpha MASK, so the Sketchfab page comment about missing alpha does NOT apply to this file. 45 placed (coast + river). |
| mango_tree.glb | not in file | CC Attribution | 96 KB / 1,476 | Simple green-blob canopy + orange trunk + visible mangoes; cheap fruit-tree variety, 50 placed. |
| medieval_house.glb | not in file | CC Attribution | 3.3 MB / 693 | Half-timbered house, tiled roof + dormers, own roof. Village + city yards. |
| farmhouse.glb | not in file | CC Attribution | 3.5 MB / 2,479 | White 2-storey house, green roof, porch + side annex (16 m span). Village + city yards. |
| log_cabin.glb | not in file | CC Attribution | 14 MB / 8,776 | Real wood-plank cabin, shingled roof. Largest file in the batch (16 × 1024² textures — not bloated in resolution, just many of them; Android export compresses to ETC2/ASTC per project convention). Village + jungle village + city yards. |
| barn.glb | not in file | CC Attribution | 881 KB / 253 | Thatched-roof timber barn, own roof. Village + city yards. |
| windmill.glb | not in file | CC Attribution | 82 KB / 704 | Actually a MODERN white wind TURBINE (3 blades, no sails) — 1 placed on an open hill west of the city, NOT in the village. |
| stone_lantern.glb | not in file | CC Attribution | 8.4 MB / 3,140 | Japanese stone lantern, 13 × 1024² textures (heavy file for a small prop) — 6 placed. |
| park_bench.glb | not in file | CC Attribution | 6.0 MB / 4,796 | Wooden-slat bench, iron legs — 6 placed. Duplicate of an earlier download batch (go-dot-game sess-3236821621), new to THIS project. |
| grass_pack_15.glb | not in file | CC Attribution | 3.5 MB / 513 | 15 grass tufts (fresh/dry/tall) — merged with `["Ground", "Man ref"]` excludes: without them the template is the Sketchfab checkerboard display platform + a human scale figure. 250 placed. |
| big_old_tree.glb | not in file | CC Attribution | 6.1 MB / 31,532 | Gnarled hero tree — AUTUMN orange/red leaves, NOT green. 2 accents only (meadow + village). |
| aztec_temple.glb | not in file | CC Attribution | 7.0 MB / 24,416 | Stone temple complex with columns + sun-face idol. Scaled to 12 m tall (36 m span) and placed in the village fields (2500,1500) — the mountain-foothills spot was probed at 53 m height range over 70 m, far too steep for the flat platform. |
| stone_pack.glb | not in file | CC Attribution | 11.6 MB / 46,704 | 20 separate stones (426–6,082 tris each); mixed-template placement uses the 17 under 4,000 tris and radius < 3.0 m. 24 placed (mountains + coast). |

## Hero round v0.7.0 — batch 4 (18 GLBs + 6 PBR sets, verified on disk 2026-12-10, 84 MB total in `~/workspace/browser_downloads/sess-2986115311/`)
Same convention as the v0.6.0 batch: author names are NOT recoverable from the files (GLB metadata carries no copyright field, only the Sketchfab exporter version). The houses are low-poly STYLISED with visible roofs, not photorealistic (realistic houses under 50k tris were scarce; a modern house at 1.2M tris was skipped by the download task). PBR ground sets are CC0 from AmbientCG (ambientcg.com). No jackfruit/guava/villa/townhouse/apartment/school/cafe was found within limits — none is claimed here.

| File (in `assets/sketchfab/`) | Author | Licence | Size / tris (probed in Godot) | Notes |
|---|---|---|---|---|
| hero_house_1.glb | not in file | CC Attribution | 272 KB / 4,742 | Low-poly house, own roof — city-centre GLB pick (18% hero share, quality-scaled). |
| hero_house_2.glb | not in file | CC Attribution | 1.1 MB / 1,979 | Low-poly house, own roof — city-centre GLB pick. |
| hero_house_forest.glb | not in file | CC Attribution | 627 KB / 10,351 | DROPPED — NOT placed: turntable proof shows a full diorama (house + tower + trees + garden on a thick platform slab), the same platform bug as autumn_house. File stays in `assets/sketchfab/` unplaced. |
| hero_house_3.glb | not in file | CC Attribution | 234 KB / 4,278 | Low-poly house, own roof — city-centre GLB pick. |
| hero_house_4.glb | not in file | CC Attribution | 275 KB / 4,503 | Low-poly house, own roof — city-centre GLB pick. |
| hero_house_5.glb | not in file | CC Attribution | 269 KB / 4,690 | Low-poly house, own roof — city-centre GLB pick. |
| hero_house_sweet.glb | not in file | CC Attribution | 1.9 MB / 3,700 | "Sweet home", own roof, narrow footprint (r 2.7 m) — city-centre GLB pick. |
| hero_house_small.glb | not in file | CC Attribution | 266 KB / 2,012 | Small low-poly house, flat-colour materials (no albedo textures) — city-centre GLB pick. |
| apple_tree.glb | not in file | CC Attribution | 305 KB / 2,532 | Low-poly apple tree, visible apples — jungle 25, village 20, city 10. |
| orange_tree.glb | not in file | CC Attribution | 20 KB / 508 | Simple stylised orange tree, flat colours — cheapest fruit tree; jungle 40, village 25, city 15. |
| lemon_tree.glb | not in file | CC Attribution | 3.6 MB / 14,275 | NOT a tree — turntable proof shows a potted lemon SAPLING in a red pot. Placed at 0.08 scale (~0.64 m) as 3 potted plants beside the market stalls, never as an 8 m tree. |
| papaya_tree.glb | not in file | CC Attribution | 3.9 MB / 7,975 | Papaya trees — NO fruit/flowers per its author, leafy tree only; clusters only (6 jungle village + 4 village core + 4 herbs). |
| hero_flowers_pack.glb | not in file | CC Attribution | 6.9 MB / 7,200 | Low-poly flowers pack — HERO ONLY (6 meadow close-up + 4 village core); 7.2k tris per instance. |
| hero_flowers_pack2.glb | not in file | CC Attribution | 780 KB / 216 | Flowers pack 2 — cheap mass flower (216 tris); 400 meadow + 200 village core + 300 map-wide. The 2 missing textures reported by a commenter do NOT break the merge (4 textured surfaces, renders). |
| hero_street_lamp.glb | not in file | CC Attribution | 476 KB / 852 | Simple street lamp — 12 placed (village market, jungle path, coast, city plaza). |
| hero_traffic_light.glb | not in file | CC Attribution | 219 KB / 4,128 | Low-poly traffic light — 8 placed at intersections near spawn. |
| hero_fire_hydrant.glb | not in file | CC Attribution | 5.6 MB / 13,812 | Low-poly fire hydrant — HERO ONLY (4 on main-street sidewalks); 13.8k tris per instance. |
| hero_traffic_sign.glb | not in file | CC Attribution | 3.9 MB / 7,206 | DROPPED — NOT integrated: 7.2k tris for a 9.8 m-wide multi-sign pack + author-reported texture problem. File left in the download session only. |

### PBR ground textures (CC0, AmbientCG — `terrain/pbr/`, applied in `tests/regen_textures_v070.gd`)
| Set | Used as | Licence | Notes |
|---|---|---|---|
| Grass005_1K-JPG | grass (albedo + NormalGL) | CC0 | Real grass blades; albedo darkened ×0.50 via the texture asset (photo albedos render bright under sun 1.45 + ambient 0.95; the turntable still read lime at 0.65). uv_scale 0.25. |
| Ground111_1K-JPG | dirt (albedo + NormalGL) | CC0 | Reddish gravelly dirt; darkened ×0.80. uv_scale 0.20. |
| Asphalt033_1K-JPG | asphalt (albedo + NormalGL) | CC0 | Dark asphalt; uv_scale 0.18. |
| Rock064_1K-JPG | rock (albedo + NormalGL) | CC0 | Mossy coursed-stone wall texture — reads as rocky strata with moss at terrain scale, not a natural rock face; noted honestly. uv_scale 0.20. |
| Ground054_1K-JPG | sand (albedo + NormalGL) | CC0 | Pale sand; darkened ×0.90. uv_scale 0.15. |
| Snow015_1K-JPG | REJECTED | CC0 | NOT used: patchy snow over green grass + brown leaves — it would turn the white peaks mottled green-brown. Snow stays procedural (bright white + sparkle). |

## Trees round v0.9.0 Update 2 — batch 5 (7 GLBs, verified on disk 2026-12-10, 21 MB total in `~/workspace/browser_downloads/sess-3765608656/`)
Same convention as the v0.6.0 batch: author names are NOT recoverable from the files (GLB metadata carries no copyright field, no `generator` string at all on these files). Licence is recorded as "Sketchfab, free licence — verify" per the download task's instruction, since no model-page notes were saved with the downloads; the model name + source session are recorded instead, as the honest record. If an author name is found later (e.g. from the Sketchfab model pages), this table should be updated with it. **No car files from this session were copied** (v12_goblin, ferrari_roma, porsche_911, off_road_jeep + car sounds) — cars are Update 4, held separately.

| File (in `assets/sketchfab/`) | Author | Licence | Size / tris (probed in Godot) | Notes |
|---|---|---|---|---|
| palm_tree_v090.glb | not in file | Sketchfab, free licence — verify | 4.5 MB / 571 | Cheap palm (571 tris) — coast/river map-wide + city street palm row. |
| tropical_palm_tree.glb | not in file | Sketchfab, free licence — verify | 1.1 MB / 3,460 | Tropical palm — jungle lake shore + coast clusters. |
| willow_tree.glb | not in file | Sketchfab, free licence — verify | 4.5 MB / 6,258 | Willow (661 meshes merged) — river-bank + lake-shore clusters only; 6.3k tris per tree is too heavy for map-wide use. |
| banana_plant.glb | not in file | Sketchfab, free licence — verify | 7.7 MB / 4,342 | Banana plant — jungle + village fruit groves. |
| pine_tree_v090.glb | not in file | Sketchfab, free licence — verify | 1.6 MB / 2,173 | A DIFFERENT model from the existing `pine_tree.glb` (different md5), so it keeps its own name instead of overwriting it — mountain lower slopes + city parks. |
| cherry_blossom_tree.glb | not in file | Sketchfab, free licence — verify | 897 KB / 7,920 | Cherry blossom (269 meshes, flat colours, no textures) — HERO ONLY (2 meadow + 3 village core + 1 city plaza); 7.9k tris per tree. |
| banyan_tree.glb | not in file | Sketchfab, free licence — verify | 1.1 MB / 2,784 | DROPPED — NOT placed: the file is 24 flat TaroLeaf meshes squashed to 0.02 m tall (a ground-cover patch, not a tree — see `tests/probe_v090_banyan2.log`); scaling it to 18 m tall makes it 4.5 km wide. File stays in `assets/sketchfab/` unplaced. |

## NPC characters — real Sketchfab models (v0.2, verified on disk 2026-12-09, 10 GLBs, 18 MB in `assets/npcs/`)
9 × CC Attribution + 1 × Free Standard. All placed in-game (see `scripts/npcs.gd`).

| File | In-game role | Author | Licence | Notes |
|---|---|---|---|---|
| the_adventurer.glb (4.3 MB, 5.1k tris) | Arif, Jungle Explorer | cotman sam | CC Attribution | Jungle guide |
| the_noble_craftsman.glb (2.3 MB, 7k tris) | Karim, Shopkeeper | olmopotums | CC Attribution | City market |
| low_poly_farmer_man.glb (952 KB, 12.7k tris) | Jamal, Farmer | chroma3d | Free Standard | Village fields |
| fisherman_low_poly.glb (22 KB, 344 tris) | Rafiq, Fisherman | MacacoPaulo | CC Attribution | Coast/dock — VERY blocky/crude, used as a simple placeholder, not presented as a detailed character; a Godot fishing rod was added |
| low_poly_queenskings_guard.glb (668 KB, 5.4k tris) | Rahim, City Guard | FPReloads | CC Attribution | City gate/bridge — rigged, British royal guard look, shown in static rest pose |
| low-poly_cartoon_boy_character.glb (470 KB, 7.2k tris) | Rafi, Village Child | Shovon Sardar | CC Attribution | Village |
| hiker.glb (7.2 MB, 42.6k tris) | Tenzing, Mountaineer | doctortex | CC Attribution | Mountain base — heaviest model, only ONE instance in the game |
| simple_low-poly_woman_villager.glb (150 KB, 2.2k tris) | Amina, Village Woman | hd98001 | CC Attribution | Village — minimal clothing in the source model, so a Godot-made sari overlay (torso + skirt + scarf) is added over her in-game |
| desi_villager.glb (1.4 MB, 2.2k tris) | Sakib, Village Man | Wreck Studios | CC Attribution | Village, traditional dress |
| old_village_granny.glb (245 KB, 617 tris) | Dadi, Village Elder (granny) | Imagine | CC Attribution | Village — rigged; this is a GRANNY (female elder), not an old man |

## Beach people — v0.9.0 Update 2 (6 files, verified on disk 2026-12-10, 14.6 MB in `assets/npcs/`, session `~/workspace/browser_downloads/sess-3765608656/`)
All 6 are CC Attribution per the download report. **Author names are NOT recoverable from the files** — the GLB metadata carries no copyright field (only the Sketchfab exporter version), and no model-page notes were saved with the downloads. Author is therefore recorded as "not in file" below; the model name + source session + licence are recorded instead, as the honest record (same convention as the Palworld round above). If an author name is found later (e.g. from the Sketchfab model pages), this table should be updated with it. Integrated in `scripts/npcs.gd` (beach walkers, runner, sitter, volleyball court).

| File | In-game role | Author | Licence | Notes |
|---|---|---|---|---|
| woman_walking.glb (3.2 MB, 14.8k tris) | Maya, Beach Walker | not in file | CC Attribution | Walks the sand; heaviest walker, 1 instance |
| male_character_ps1.glb (100 KB, 952 tris) | Arman, Beach Stroller | not in file | CC Attribution | PS1-style low-poly man, walks the beach |
| low_poly_african_girl.glb (194 KB, 2.2k tris) | Nusrat, Beach Girl | not in file | CC Attribution | Walks the beach |
| child_base_model.glb (114 KB, 3.8k tris) | Tanvir, Beach Boy | not in file | CC Attribution | Runs a small loop on the sand |
| man_sitting.glb (7.0 MB, 33.9k tris) | Kalam, Beach Sitter | not in file | CC Attribution | Seated pose, faces the sea; heaviest beach model, 1 instance, has 1 animation |
| volleyball_player.glb (3.5 MB, 9.3k tris) | Volleyball Players ×2 | not in file | CC Attribution | Two players + net + bouncing ball on the beach court |

## Procedural assets (made in-project, no licence needed)
- Terrain textures — grass/dirt/sand/rock/asphalt are real AmbientCG PBR sets (CC0, see above); snow/jungle/dry-grass are generated mottled PNGs in `terrain/textures/` (v0.7.0, `tests/regen_textures_v070.gd`).
- Placeholder vegetation (merged low-poly trees/rocks/grass) — generated at runtime by `scripts/vegetation.gd`.
- Water shader — `shaders/water.gdshader`.
- NPC clothing overlay (sari) + fisherman's rod — made in Godot in `scripts/npcs.gd`.

## Project
- **Rakib Open World** — Rakib Friend Group. Godot 4.7.2, Forward+ renderer, Jolt Physics, Terrain3D v1.0.2-stable.
- Map: 8000 m x 8000 m ("8K map" = 8000 metres, NOT 8000 km — one Terrain3D heightfield maxes at 65.5 km and no phone could run an 8000 km map).

## Drivable cars — v0.9.0 Update 4 (merged from the aaa-car-sim CREDITS.md, 2026-12-10)

Credit the authors below wherever the cars/sounds are used. Licences are per-file. Doors, steering wheels and the Porsche's wheels are procedural (built in `scripts/drive_car.gd`) — they did NOT come with the models.

### Cars (Sketchfab, downloaded 2026-12-10, all free)

| Car | Model | Author | Licence | File |
|---|---|---|---|---|
| V12 Goblin | Fictional supercar - V12 Goblin | ollitei | CC Attribution | `assets/cars/goblin_fixed.glb` (root scale fixed 0.0247 -> 1.0; the original imported 25 cm long and is NOT copied into this project) |
| Ferrari Roma | Low Poly Ferrari Roma | kulonee | CC Attribution | `assets/cars/roma.glb` |
| Porsche 911 | Low Poly Porsche 911 | kulonee | Free Standard (+ NoAI tag — no AI-training use; normal in-game use is fine) | `assets/cars/porsche.glb` |
| Off-Road Jeep | Off_Road Jeep_LowPoly | AqibGulzar_41 | CC Attribution | `assets/cars/jeep.glb` |

### Sounds (Mixkit, Mixkit Licence — free, no attribution required but credited here)

| Sound | Mixkit file | Used as |
|---|---|---|
| Engine start (14 s) | mixkit-cars-starting-1561.wav | Goblin engine loop + start jingle on every car |
| Fast car drive-by (3.8 s) | mixkit-fast-car-drive-by-1538.wav | Roma engine loop |
| Car engine start (2.6 s) | mixkit-car-engine-start-1566.wav | Porsche engine loop |
| ATV engine hum (34 s) | mixkit-atv-engine-motor-hum-1553.wav | Jeep engine loop |
| Classic car horn | mixkit-classic-car-horn-1565.wav | Goblin horn |
| Car double horn | mixkit-car-double-horn-719.wav | Roma + Jeep (Jeep at pitch 0.7) horns |
| Car horn | mixkit-car-horn-718.wav | Porsche horn |

All WAVs were converted to OGG Vorbis in `assets/sounds/` (same names, `.ogg`).

### Missing sounds (NOT in this project — do not claim they exist)

- **Tyre screech / brake squeal**: no free version was available on Mixkit. Needs a Freesound login to download.
- **Long horn**: all Mixkit car horns are ~1 s. The horn loops while held instead.
