# Update 3 — Worker 4: settings + performance (texture quality, streaming, RAM)

Scope: texture-quality setting, Godot Asset Library / plugin check,
streaming extended to props + NPCs + sounds, Low-preset measurement.
Project: Godot 4.7.2, `~/workspace/aaa-open-world/`. No zip, no video, no APK.

## 1. Texture quality (High / Med / Low)

New module `scripts/texture_quality.gd` (`class_name TextureQuality`).
Mechanism chosen: **pre-generated downsampled texture files**, not
`RenderingServer.texture_set_shrink_all_x2_on_set_data` and not import
variants. Reasons: deterministic and provable (bound texture width is
readable in the probe), no reimport, no effect on already-uploaded
textures, and it works on the Compatibility renderer the VM uses.

- Full textures: 512x512 PNGs in `terrain/textures/` (8 albedo + 8 normal).
- Variants generated with PIL Lanczos: `terrain/textures/med/` 256x256
  (2.1 MB on disk), `terrain/textures/low/` 128x128 (540 KB on disk).
- High: 512 px albedo + 512 px normals. Med: 256 px + 256 px normals.
  Low: 128 px albedo only — normal maps are dropped entirely.
- `apply_to_assets()` swaps the 8 `Terrain3DTextureAsset` albedo/normal
  textures (runtime-only; the `.tres` on disk is never rewritten) and
  `apply_to_material()` swaps the streamer's road materials
  (asphalt / sand / grass). `World.apply_texture_quality(level)` calls both.

Measured texture memory (computed from the sizes actually bound,
RGBA8 = 4 bytes/px; terrain 8 albedo + 8 normal, roads 3 albedo):

| Level | Terrain | Roads | Total | vs High |
|-------|---------|-------|-------|---------|
| High (512) | 16.00 MiB | 3.00 MiB | 19.00 MiB | 1x |
| Med (256)  | 4.00 MiB  | 0.75 MiB | 4.75 MiB  | 4x less |
| Low (128, no normals) | 0.50 MiB | 0.19 MiB | 0.69 MiB | 27.5x less |

Probe proof: at Low the bound terrain albedo width reads 128 px, at Med
256 px (`tests/probe_u3_perf.log`). The live
`RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED` counter is logged
alongside; on the headless Compatibility renderer it under-reports, so
the computed bound-bytes are the authoritative proof.

Limit (honest): GLB prop / NPC textures are embedded in the `.glb`
files and cannot be swapped this way — only terrain + road textures
are covered. The foam mask (1024 px, one mask texture) is also untouched.

Wiring + persistence:
- `SaveSystem`: new `settings.texture_quality` key (default Med = 1),
  in `save_settings()` (5th arg, `-1` = leave alone so old callers never
  reset it), `load_settings()` and `load_game()`. Old `save.cfg` files
  without the key load as Med.
- `World.texture_quality` + `World.apply_texture_quality()`; applied at
  the end of `build()` and on every change.
- Home: "Textures:" picker (High/Med/Low) in the settings card,
  `texture_quality_changed` signal, saved on change.
- HUD: "TEXTURES" row (High/Med/Low buttons) in the pause panel;
  `_gfx_texture_quality` synced both ways with Home and saved on change.
- Main: wires `home.texture_quality_changed`; on play applies the Home
  pick, or the saved value on Continue.

## 2. Plugin check (Asset Library / official plugins)

Checked 2026-12-10 via the Godot Asset Library + project pages:

| Candidate | Verdict |
|-----------|---------|
| Terrain3D Scatter (GDExtension, aL1-robot) | NOT adopted. Editor-side scatter that bakes instances into Terrain3D storage; needs Terrain3D 1.1.0 (project is on 1.0.2), would require re-authoring all vegetation placement and a Terrain3D upgrade for zero runtime gain over the existing chunk streamer. |
| TCA Weather System (Asset Library) | NOT adopted. A whole environment system (its own Gerstner water, sky, day/night, weather) duplicating the working custom water shader + DayNight; heavy, paid-scope, high regression risk. |
| Water Shader v2.3.0 by artjosh (itch.io) | NOT adopted. Stylized water presets; would replace the working custom shader + baked foam mask for no measured gain. |
| ScatterFlow (Blender-linked) | NOT adopted. Paid Blender↔Godot workflow plugin; the project has no Blender pipeline. |

Result: **adopt nothing**. The project already has the three things
plugins would provide (custom water shader + foam mask, MultiMesh
vegetation streaming, NPC system); every candidate duplicates working
code or demands a risky re-authoring step. Terrain3D itself stays as the
one addon (already in use).

## 3. Streaming extension — props, NPCs, sounds

Props were ALREADY chunk-streamed since v0.6.0 Phase 6
(`build_prop_chunk`, freed with the chunk). What was not streamed:

**NPCs** (`scripts/npcs.gd`, `scripts/streaming.gd`):
- `World.build()` now wires `streamer.npcs = npcs`.
- `NPCBuilder.apply_chunk_visibility(loaded_chunks)` runs whenever the
  loaded chunk set changes: named NPCs, pedestrians and beach people
  whose chunk is not loaded are hidden (`visible = false`). They are
  NOT freed — quest state, daily-life mode and pedestrian waypoints
  survive. Hidden walkers stop walking (`_update_pedestrians` already
  skips invisible nodes); hidden named NPCs skip bob/turn (daily-life
  walking to home/post still runs while hidden, so they arrive on time);
  hidden beach people skip bob/walk.
- Night rule composes with streaming: pedestrians are visible only if
  their chunk is loaded AND (day OR one of the first 3); beach people
  stay gated by `_beach_root` at night.
- Streamer tracks `chunks_loaded_total` / `chunks_unloaded_total`
  (including `rebuild()` frees), predictive loads, behind-unloads and
  NPC visible/hidden counts (`stream_stats()`).

**Sounds** (`scripts/sound.gd`):
- Was: all 15 tracks (2.56 MB OGG) loaded eagerly at boot, kept forever.
- Now: boot loads only the always-needed 5 (UI click, 2 footstep loops,
  music, mission chime = ~0.73 MB). Zone ambience loads in
  `_stream_zone_tracks()` when the player enters the zone and unloads
  when leaving (players holding an unloaded stream are stopped first).
  Night drone loads only at night. `stream_stats()` reports loaded
  tracks + bytes; `streaming_enabled` can turn it off for comparison.
- Compatible with the v0.9.0 sound probe: `all_streams_looping()` only
  checks loaded streams, and both one-shots stay always loaded.

## 4. Measurement — Low preset (probe `tests/probe_u3_perf.gd`)

Probe builds once at Low, samples city spawn + jungle, switches to Med
in-memory and re-samples both spots, then walks east 2000 m + south
1000 m in 100 m steps at 6 m/s. Log: `tests/probe_u3_perf.log`.
ALL 14 probe checks PASS, 0 script errors.

Two runs were needed: the first (headless) reported draws/tris/
texture-mem as 0 — the headless dummy renderer draws nothing, so those
counters are meaningless there. The numbers below are from the second
run under `xvfb-run` (real GL via llvmpipe, so the counters are real).
VM fps is NOT phone fps and VM RSS is NOT phone RAM (llvmpipe keeps
all buffers in process memory); draws/tris are the portable numbers.

| Spot | Preset | Draw calls | Tris | Objects | RSS (VM) |
|------|--------|-----------|------|---------|----------|
| City spawn | Low | 650 | 1,376,890 | 1,268 | 3,851,480 KB |
| City spawn | Med | 1,612 | 4,782,150 | 2,236 | 4,546,148 KB |
| Jungle | Low | 442 | 1,753,030 | 1,154 | 4,269,376 KB |
| Jungle | Med | 1,166 | 11,081,655 | 1,798 | 4,723,104 KB |

Low vs Med: city draws −60% (650 vs 1612), tris −71%; jungle draws
−62% (442 vs 1166), tris −84% (1.75M vs 11.08M — vegetation density
dominates the jungle). VM RSS: Low city 3.76 GiB vs Med 4.44 GiB
(−695 MB, −15%); Low jungle 4.17 GiB vs Med 4.61 GiB (−454 MB, −10%).

Texture memory: computed managed-texture bytes High 19,922,944 →
Med 4,980,736 → Low 720,896 (27.6x High→Low; the table in §1 used
19.0/4.75/0.69 MiB with slightly different rounding — the probe's
exact bytes are 19.00 / 4.75 / 0.69 MiB). Live
`RenderingServer` texture mem: Low 1,801,718,947 B vs Med
1,819,488,771 B (−17.8 MB). The live counter covers ALL textures
(incl. GLB prop/NPC textures the setting cannot touch, ~1.7 GB), so
the managed-texture delta is small against it — reported honestly.

Sound streaming: boot loads 5 tracks / 727,301 B (eager was 15 tracks /
2,563,210 B, −72%); city zone 6 tracks / 942,470 B; jungle 7 tracks /
1,185,960 B (forest + birds layer).

Walk test (east 2000 m + south 1000 m, 100 m steps, 6 m/s):
chunks loaded 77 total (+11 during walk), unloaded 71 (+14 during
walk), predictive loads 10, behind-unloads 14, **leaked chunks 0**
(`verify_want()` empty at every step), peak VM RSS 4,723,980 KB
(4.61 GiB, llvmpipe — not phone RAM). NPC visibility at walk end:
0 visible / 25 hidden (all far NPCs hidden); Low city 10 visible /
15 hidden; Low jungle 1 visible / 24 hidden.

Bug found + fixed during the probe: NPC visible/hidden stats lagged
one quality preset behind (the streamer only re-applied visibility
when the chunk set changed, and `apply_quality` runs before
`set_pedestrian_count`). Fix: `ChunkStreamer.refresh_npc_visibility()`
+ a call at the end of `HUD.apply_graphics_settings()`. After the fix
the totals are exact (Low: 10 named + 7 beach + 8 pedestrians = 25;
Med: 10 + 7 + 14 = 31).

## 5. Concurrency note (2026-12-10)

Sibling Update 3 workers were editing `scripts/home.gd` at the same
time (picture-button home + sub-panels). The first headless import
after my edits failed because the sibling's new code used two enum
names that do not exist in Godot 4.7.2 (`TextureButton.EXPAND_IGNORE_SIZE`
— TextureButton has no `expand_mode` at all; `TextureRect.STRETCH_COVER`
— correct name is `STRETCH_KEEP_ASPECT_COVERED`, verified with a
runtime property probe). I fixed those two lines minimally (deleted the
bogus `expand_mode` line; corrected the stretch name) so the project
imports again, and re-applied my texture-quality wiring to the new
home layout (settings card). Another agent concurrently re-added the
same `texture_quality` var/signal to home.gd; duplicates were removed
(one signal, one var, one picker remain). Headless import afterwards:
exit 0, 0 script errors.

## 6. Still open

- GLB prop/NPC textures are not covered by the texture-quality setting
  (embedded in `.glb`); a future pass would need re-imported LOD variants.
- Phone FPS / touch / sound are still unmeasured (VM fps ~1 is not phone
  fps); the numbers here are draws/tris/memory only.
- No APK built (out of scope for this worker).
