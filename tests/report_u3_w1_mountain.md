# v1.0.0 Update 3 — Worker 1: Climbable Snow Mountain (Part A)

## Verdict
- **Trail: DONE and VERIFIED walkable end-to-end** (walk probe 5/5 PASS, twice — once per terrain regen).
- **Summit flag / cairn / trailhead sign: DONE and VERIFIED visually.**
- **Striped-cliff-wall: NOT FIXED.** Two genuine attempts (texture bands removed; vista-wedge edge widened) did not change the peak compare frame. Root cause is now pinned down with data (below) — it is geometric, not textural. This is the remaining open item for Update 4 (cinematic).
- **Honest peak score vs the mountain-peak photo reference: ~17%** — unchanged from Update 3's ~17%. The fog-off frame is clearer than the old fog haze, but the pale striped walls still dominate it.

## What changed

### Terrain generator — `tests/generate_terrain.gd`
- `TRAIL_WAYPOINTS` (9 points): (500,−1450) trailhead → (−600,−1850) → (600,−2050) → (−600,−2325) viewpoint 1 → (−900,−2550) → (−200,−2750) → (−900,−2950) viewpoint 2 → (0,−3200) → (500,−3400) summit. Real switchbacks, not a ramp.
- `height_at()`: trail-band ramp stretch — inside x ±1400..1800 (feathered), z −2900..−1300, the mountain mask is evaluated at `zs = −1600 + (z+1600)/1.5`, so full mountain height is reached at z=−2800 instead of −2400 (face ~30–40% instead of ~65%).
- `_carve_trail()` (after pass 1, before height/control images): box-blur (radius 25 px, 2 iterations) over x −2000..2000, z −3600..−1200; profile from blurred heights at waypoints (monotonic, grade 2–15%, smoothed, ends forced to trailhead raw height and 570); reshapes a 150 m band toward the blurred field shifted to meet the profile at the centreline, then benches the centreline to the profile (full weight within 5 m, feather to 25 m); flattens only the summit pad (12 m full, 25 m feather); builds `_trail_mask` (1 = dirt core ≤6 m, 2 = dither edge ≤9 m); writes `tests/trail_waypoints.txt` (693 centreline samples, every 10 m). Two-pass nearest-segment carve (pass A records per-pixel nearest segment; pass B applies only that segment's transform) — the naive per-segment loop fought itself near turns.
- Viewpoint pads REMOVED (W1c): a constant-height pad disc on a trail rising at up to 18% created a 39% grade spike at the pad edge. The trail is already benched flat across its width.
- `_texture_for()` / `_map_color()`: trail mask paints dirt (texture id 1) along the centreline, including above the snowline; the minimap shows the trail as a dirt line.
- `_ground_texture()`: rock strata `sin(y)` bands and brown-grey strata bands removed (irregular blotch darkening/paling + crack ridges instead); snow blue-tint patches removed (fine brightness variation + sparkle kept). Texture size 256→512 px.
- **Regen 4 (this session): vista-wedge edge widened** `smoothstep(0.45, 0.65, ang)` → `smoothstep(0.40, 0.80, ang)` — see "Striped wall" below. The trail stays clear (at z=−2750 the wedge edge reaches x=−121, the trail is at x≤−200 there).

### Runtime markers — `scripts/world.gd` (mountain section only)
- `build()` calls `_build_trail_markers()` after `_build_terrain()`.
- `_build_trail_markers()`: summit flag (wood pole 4.5 m + red flag 1.4×0.8 m at (500,−3404.5), 4.5 m north of `VIEW_POS` so it clears the viewpoint stone circle and the south-facing photo), stone cairn (3 stacked stones at (503,−3403)), trailhead sign at (500,−1450) with a billboarded Label3D ("SUMMIT TRAIL / 7 km to the top"). All grounded via `ground_height()`. Syntax checked OK.

### Terrain data — `terrain/` (regenerated; final = regen 4)
- Regen 4: `tests/regen_u3_w1d.log`, 164 s, OVERALL PASS, REGEN_EXIT=0. Trail checks identical to regen 3: worst grade 15.7%, summit 570.0 m, trailhead 12.8 m, cut max 234.0 m, fill max 171.2 m (band-reshaping magnitudes off-trail, not trail defects).
- Editor import after regen 4: `tests/editor_import_u3_w1d.log`, IMPORT_EXIT=0.
- Med/low texture variants regenerated with `tests/regen_tex_variants.py` (PIL Lanczos, all 8 textures albedo + normal, med 256 / low 128) — required because Med (the default quality) reads the med/ variants.
- Backup of pre-regen terrain: `~/workspace/aaa-open-world-backup-terrain-v100u2` (64 MB, verified identical before regen 1).

## Trail probe — VERIFIED (`tests/probe_u3_trail.log`)
Probe: `tests/probe_u3_trail.gd` + `.tscn` (terrain-only, real `Player` controller, capsule r=0.4 h=1.8, walk 6 m/s, `floor_max_angle` 50°). Final run on regen-4 terrain (walk probe 6):
- **Grade check PASS**: worst 10 m grade **16.3%** at sample 399 (−897,−2548) — limit 20%.
- **Walk segments PASS** (real walking via `touch_move`, no stalls): bottom 45.0 m in 16 s (end_y 21.1 = ground 21.1); middle 45.0 m in 15 s (end_y 244.7 = ground 244.7); summit approach 45.0 m in 17 s (end_y 562.5 = ground 562.5).
- **Teleport sweep PASS**: 347/347 sampled points (every 20 m) grounded, worst dy **0.0 m**.
- **SUMMARY: pass=5 fail=0 PASS**, 65 s wall, 1739 frames (~27 fps bare terrain; the full game runs ~1 fps on this VM — neither is phone fps).
- Trail: **6922 m, climb 557 m, avg grade 8.1%**, summit 570.0 m, trailhead 12.8 m. Waypoint heights (blur/profile): (500,−1450) 12/13; (−600,−1850) 67/80; (600,−2050) 148/165; (−600,−2325) 284/253; (−900,−2550) 430/309; (−200,−2750) 531/414; (−900,−2950) 445/481; (0,−3200) 550/530; (500,−3400) 522/570.
- Probe fixes this session: player creation now uses an untyped local + `set_script()` before assigning to the Player-typed member (bare `CharacterBody3D.new()` fails the static check); teleport settle now waits up to 10 physics frames for `is_on_floor()` (1 frame was not enough — the player was still falling, dy 0.4–0.6 m, at every sample; that was a settle artifact, not a terrain defect).
- Process note: a VM service restart mid-task killed one probe run, wiped `/tmp/godot_bin` (symlink to `~/workspace/go-dot-game/tools/Godot_v4.7.2-stable_linux.x86_64` — recreated), and left a stale `tests/godot.lock` (removed after confirming no Godot process was running). After any VM restart, recreate the symlink and check the lock for staleness.

## Screenshots (Medium, 1920×1080) — all viewed
- `screenshots/v100_u3_summit.png` — summit, looking south. Snow summit with the dirt trail strip crossing it, viewpoint stone circle (white boxes), boulders, sea on the horizon. The dirt looks wider than the 12 m strip in the near field — that is perspective (eye 1.7 m), not a paint bug: the control map confirms the summit is snow (tex 4) with only a narrow dirt strip (tex 1) along the trail (diag2).
- `screenshots/v100_u3_trail_view1.png` — viewpoint 1 (−600,−2325), looking south. A real vista: dirt trail in the foreground, green hills, river, sea, clouds. The saturated BLUE slab on the right is a rock face (tex 3, confirmed by diag2) rendered blue by shadow/fog/ambient light — a lighting effect, not a texture bug.
- `screenshots/v100_u3_trail_view2.png` — viewpoint 2 (−900,−2950), looking south. **63% near-white: the frame is a snow wall.** Diagnosis (diag1 heights): the ground south of the viewpoint RISES to 607 m (480.8 → 501.6 → 542.5 → 592.0 → 606.8 over 125 m south) — the trail switchback sits below the western ridge crest, so the south view is a snow slope (tex 4, confirmed by diag2). The viewpoint's vista is west/north, not south; the trail itself is fine there.
- `screenshots/compare_v100_u3_peak.png` — reference left, fog-off game shot right, same camera as v100_u1 (500,−2800, eye 25 m, yaw 0). Fog-off works (no white haze, clouds hidden) — but see "Striped wall".
- `screenshots/v100_u3_summit_flag.png` — summit, looking NORTH. **Red flag on its pole, clearly visible 4.5 m ahead; cairn (3 stacked stones) at bottom-right; stone circle + boulders; snow slope rising north.** Flag verified visually and by node dump (`tests/probe_u3_flag.log`: TrailMarkers, 8 children, pole (500, 572.25, −3404.5), flag (500.75, 574.0, −3404.5), stones (503, 570.22/570.67/571.12, −3403), sign post/board/label at (500, ~13.9/15.0, −1450)).

## Striped-cliff-wall — NOT FIXED (honest)
What was tried:
1. **Texture bands removed** (regen 3): rock strata `sin(y)` bands + snow blue patches removed, textures regenerated at 512 px + med/low variants. Pixel stats were inconclusive (old rock row-mean std 1.56 vs new 1.75; old snow blue-tint frac 0.896 vs new 0.899) — and the fog-off frame was unchanged. The bands were not the main cause.
2. **Vista-wedge edge widened** (regen 4): 0.45–0.65 → 0.40–0.80 rad. The compare frame is visually unchanged (mean RGB (75,129,105) vs (73,126,103) before; near-white frac 0.003 vs 0.001). Why it did not work: the edge width scales with distance from the peak, so near the peak (pdist 200–400 m, where the compare camera sits) the transition is still only 80–160 m wide and the grade is still ~150–300% — still a wall.

Root cause (pinned by diagnostics `tests/diag_u3_terrain.gd` / `diag_u3_terrain2.gd`, control ids via `get_control_base_id`):
- The walls are near-vertical faces from the ridge term (`h += m * (140 + r*r*460)`, knife-edge cusps 40–80° at 25 m scale) plus the vista-wedge sides. Their wide slope (20 m stencil) is ~1.7, just under the snow rule's 2.2 rock line, so they paint uniform SNOW (tex 4).
- The vertical streaks are geometric (ridge fins) plus Terrain3D's world-XZ texture projection stretching any per-pixel variation into vertical streaks on a steep face.
- The blue cast is shadowed-face lighting/fog on snow/rock, not the texture (snow albedo is (221,226,242), rock is (127,123,118)).

Next steps (for Update 4 cinematic — NOT attempted here, global mountain change with regression risk):
- Reduce the ridge-term amplitude (`r*r*460`) so faces are not knife-edge, and/or lower the snow rock line (2.2 → ~1.2) so steep faces paint rock — but the v0.5 lesson warns the peaks lose all snow; test on a copy first.
- Consider moving the peak compare camera or the wedge itself if the wall framing persists.

## What is still open
- Striped-cliff-wall defect (above) — the top remaining mountain issue.
- Viewpoint 2's south view is a snow wall by construction; re-aim it west/north or move it to a real vista (e.g. the ridge crest). The trail is walkable there regardless.
- Trail is 6.9 km (~19 min walk at 6 m/s) — long for a game hike; consider a fast-travel point or a shorter variant.
- The summit flag stands north of the viewpoint, so it is out of the south-facing summit photo by design (the flag shot proves it exists).
- No APK; phone FPS/touch/sound unmeasured; VM fps ~1 (full game) is not phone fps.
- Worker 2's vegetation work runs in parallel; terrain `.res` files were regenerated four times during this task (final = regen 4, 164 s, OVERALL PASS) — any result predating regen 4 is against stale terrain.
