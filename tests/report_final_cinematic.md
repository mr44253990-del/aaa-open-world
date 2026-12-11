# v1.0.0 FINAL — Cinematic quality + fix open problems (Worker 3)

**Date:** 2026-12-11 (Dhaka). **Project:** `~/workspace/aaa-open-world/`, Godot 4.7.2.
**Scope:** part (2) of the user's ONE combined final update — cinematic + fixes only.
Compression (part 1) was done by others; real loading screen + settings (part 3)
is a separate worker after this one. **This report does NOT touch `TEST_REPORT.md`.**

## Verdict in one line

The cinematic grade is real and measurable (golden hour genuinely looks golden;
night is dark; Low still renders cleanly), the HUD-driving bug is fixed, and the
trail survived the terrain regen — but the three hard visual defects (peak wall,
Porsche interior, flashlight shaft) are **not** fixed, and the honest look is
still **~17%** overall. Details and proof below; nothing is inflated.

## Honest scores vs the 4 photo references (all shots viewed by the agent)

| Shot | Score | Prior | Note |
|---|---|---|---|
| Town (`compare_v100_final_town`) | ~20% | ~19–20% | Grid + river + mountains read as a town; houses still flat coloured boxes from above, ground flat saturated green, river flat blue. |
| Meadow (`compare_v100_final_meadow`) | ~16% | ~15–16% | Camera unblocked (no more playground beams, boulder gone), real flowers visible; ground still flat bright green, trees are stacked green slabs, dark "flowers" read as black pinwheels. |
| Peak (`compare_v100_final_peak`) | ~16% | ~17% | Snow stripes are gone, but the wall is now a smooth purple-grey sheet with vertical streaks — the defect changed colour, not character. |
| Jungle (`compare_v100_final_jungle`) | ~17% | ~16–17% | 3D blob crowns read better at mid-distance; canopy quads still read as torn green paper at the frame edges. |
| **Overall** | **~17%** | **~17%** | Unchanged. The grade lifts the mood, not the geometry. |
| Golden-hour shot (`compare_v100_final_golden`) | ~25% as a shot | — | Best frame in the set: warm pink-orange sky, long house shadows, letterbox bars. Still low-poly boxes underneath, but the light genuinely sells it. |

## Part 1 — cinematic techniques (from `tests/cinematic_research.md`)

1. **ACES tonemapping + exposure** — DONE. `scripts/world.gd`: `tonemap_white = 6.0`;
   exposure keyed per time of day in `scripts/day_night.gd` `KEYS` (8th column:
   day 1.05, dawn/dusk 0.95, night 0.85). Probe A (Med 10:00): exposure 1.05 ✓.
2. **Low warm sun + long soft shadows** — DONE via day/night. Golden factor
   (smoothstep around 06:30 and 18:00) drives `sun.shadow_blur` 2.0 → 3.5 at
   golden hour (probe A 17.8: 3.46 ✓). PSSM cascades unchanged (already set up).
3. **Coloured height / aerial-perspective fog** — DONE. `fog_aerial_perspective`
   0.35 day → 0.50 golden → 0.15 night; `fog_height_density = 0.0004`;
   `fog_density` 0.00008 day → 0.00012 golden → 0.00005 night (probe A ✓).
4. **Volumetric fog, gated to Med+** — DONE. `world.gd` `_apply_cinematic_fx()`:
   Low OFF, Med ON (density 0.015), High ON. Verified OFF on Low (probe B).
5. **HDR-threshold bloom** — DONE. Glow `bloom = 0.1`, `hdr_threshold = 1.0`,
   `strength = 1.2`, `blend_mode = SOFTLIGHT`; Low OFF, Med 0.6, High 0.8.
6. **Per-time-of-day colour grading** — DONE (single Environment, so per-zone
   grading was NOT possible — no cold peak grade). `day_night.gd` keys saturation
   1.12 day → 1.18 golden → 0.85 night, contrast 1.04 → 1.06 golden → 1.0 night,
   brightness 1.0 → 0.92 night (probe A 17.8: sat 1.18 ✓).
7. **SSAO + subtle SSR** — DONE, gated. Low: both OFF; Med: SSAO ON, SSR OFF;
   High: SSAO ON + SSR ON. Verified in probe A (Med: ssao true, ssr false) and
   probe B (Low: both false).
8. **DoF on the cinematic camera only** — DONE, with a correction. The research
   note named the right properties on the **wrong class**: in Godot 4,
   `dof_blur_far_*` live on `CameraAttributesPractical` — assigning them on the
   base `CameraAttributes` (probe A run 1) **and** on `CameraAttributesPhysical`
   (probe A2 run 1) both throw `SCRIPT ERROR: Invalid assignment...`. Fixed by
   using `CameraAttributesPractical` (also keeps the camera's FOV control;
   Physical would lock FOV to its focal length). Default far blur 60 m /
   transition 40 m / amount 0.12; `_set_focus(d)` sets far distance = 1.3× and
   transition = 0.5× the shot's subject distance (sweep 42 m, golden orbit
   520 m → far 676 m ✓, probe A2 11/11 PASS, 0 script errors). The gameplay
   camera has NO attributes, so it stays sharp at every preset. **Limit:**
   DoF is Forward+/Mobile only — a no-op in the VM's Compatibility renderer,
   so it is verified here by attributes + a clean render, not by visible blur.
   The blur itself will only show on the phone.
9. **Vignette + grain** — vignette DONE, grain NOT done. `scripts/hud.gd`:
   generated 480×270 radial texture (transparent centre, up to 0.22 black at
   corners), first child so all UI draws above it; letterbox bars (86 px
   top/bottom, `hud.set_letterbox()`). Grain was **not** added: Godot has no
   built-in grain, and a fullscreen grain shader costs a pass on Low.
10. **Cinematic camera language** — DONE. `scripts/cinematic.gd`:
    `start_golden_orbit(center)` (dolly radius 520 → 340 m over ~45 s, height
    110 m) and `play_golden_sweep(target, 6 s)` (radius 60 m, height 9 m,
    low-angle hero); focus follows the subject distance per shot.

## Part 2 — performance guardrails (probe B, 15/15 PASS)

Low preset + FPS Booster ON: volumetric fog OFF, SSAO OFF, glow OFF, SSR OFF,
flashlight beam OFF, sun shadows OFF — all verified by env flags, and
`v100_final_low_town.png` renders correctly (centre mean RGB sum 1.08, not
black, no checkerboard; visually the same town as Medium, slightly flatter
light). Every expensive effect is gated by quality preset in
`world.gd::_apply_cinematic_fx()`.

## Part 3 — the 9 open problems

1. **Peak striped-cliff wall — NOT FIXED (visually).** Terrain regen
   (`tests/generate_terrain.gd`): snow rock line 2.2 → 1.6, so near-vertical
   ridge-cusp faces now paint rock instead of snow — the white zebra stripes
   are gone. But the peak compare shot shows the same wall as a smooth
   purple-grey sheet with vertical streaks: the geometric ridge fins are still
   there, now in rock. Ridge-amplitude reduction was tried twice and reverted
   (460 → 330: mountain check 201.8 FAIL, trail grade 28.2% FAIL, 226 m fill
   embankment; 460 → 420: mountain 239.75 FAIL, trail 18.4% PASS) — ridge stays
   460. Next step (not done here): reshape the ridge term under a
   trail-preserving constraint, or give the rock texture more variation.
   Backup: `~/workspace/aaa-open-world-backup-terrain-v100u3` (163 MB).
   Regen log: `tests/regen_final_cine3.log` — OVERALL PASS (mountain 256.5,
   trail worst grade 15.7%, summit 570.0, trailhead 12.8). Trail re-verified
   after regen: `tests/probe_u3_trail_final_cine.log` — **5/5 PASS**,
   worst 10 m grade 16.3%, 347/347 grounded.
   New observation: a small green/red blob floats against the cliff mid-frame
   in the peak shot (possible floating tree/rock — not confirmed, needs a
   closer look).
2. **Jungle grey-white seam patch — APPLIED, not visually confirmed.**
   Sand rule narrowed in `_texture_for()`: coast keeps `h<2.5 and
   coast_mask>0.25`; river/lake full sand only at `h<1.0 and (river>0.6 or
   lake>0.3)`; outer band feathers via hash. Regen PASS. The jungle compare
   shot does not show the river valley floor, so the seam fix has no visual
   confirmation in this round.
3. **Flat canopy billboards — PARTIAL.** `scripts/props.gd`: canopy is now a
   "tent" — flat horizontal quad shrunk to 4.5 m + a second quad pitched ~35°
   + 2 vertical crossed quads (6 → 8 tris/instance). Mid-distance crowns read
   more 3D; at the frame edges the flat quads still read as torn green paper.
   Real 3D crowns would need new assets.
4. **Beach people as backlit silhouettes — PARTIAL.** Day ambient 0.95 → 1.05
   (`day_night.gd`), beach shots at 10:00 front-lit. 7/7 beach people spawned
   with positions (probe A). The visible figures read as people with coloured
   clothing (blue shirt by the volleyball net), not black shapes — but both
   beach shots keep them small and distant, and the sand is still a vast flat
   slab. Better-lit shot: `v100_final_beach_east.png` (figure by the net).
5. **HUD compass stale yaw + 0 km/h while driving — FIXED.** `scripts/hud.gd`
   `_process`: while `car_manager.driving`, speed comes from
   `car.speed_kmh()` and heading from the car's basis Z. Probe B run 2:
   HUD 46 km/h vs live car 59.5 km/h (|diff| 13.5, within the 0.5 s label
   refresh lag), compass 179° live; the Porsche interior shot shows
   "46 km/h" and 179° while driving (v0.9.0 showed 0 km/h and stale 323°).
   (Probe B run 1's FAIL was a probe bug: it compared the label to the car's
   top speed the instant the car crossed 40 km/h, but the label only refreshes
   every 0.5 s — the code was already correct.)
6. **Porsche interior weakest — NOT FIXED, REGRESSION.** `scripts/drive_car.gd`:
   interior camera pitch 0.05 / FOV 62, new warm interior OmniLight, and
   `scripts/car_data.gd`: `cam_interior` → (−0.42, 1.24, −0.30). The shot is
   worse: roof fills the top ~55% (was ~40%), the windshield shows BLACK (no
   road at all), and the giant black steering wheel dominates the centre. The
   camera moved up/back into the roof shell (the 911 GLB has no separate
   interior meshes). Next step: camera lower/forward, or hide the roof mesh in
   interior view.
7. **Bridge deck ends floating 5.5 m / 9.2 m above banks — PARTIAL.**
   `scripts/props.gd` `_place_bridge_ramps()`: dirt ramps replicate
   `CarManager.BRIDGE_PROFILE` + bank points (east d=115, west d=140) with
   cosine smoothing, chunked per ~5 m. The bridge shot shows the near ramp
   meeting the grass at ground level — the ends are grounded. But the ramps
   read as a staircase of beige boxes, not a road, and the far end is hidden
   behind the suspension towers.
8. **Flashlight pool-not-beam — PARTIAL.** `scripts/player.gd`: visible beam —
   two additive cones (outer 2.4 m / 26 m / alpha 0.10, inner core 1.3 m /
   16 m / alpha 0.16), gated by preset (`set_flashlight_beam_enabled`,
   Low OFF). Measured: pool 0.057 → 0.619 (11× brighter, warm R>B), beam
   region 0.080 → 0.691 (probe A, all 3 flashlight checks PASS). Visually the
   pool is big and warm, but the cones read as a brown haze washing out the
   night sky rather than a crisp shaft. Next step: narrower cone,
   distance-faded alpha, or a gradient-billboard shaft.
9. **Foam patches still broad — PARTIAL.** `tests/generate_terrain.gd`: foam
   mask band `|fh+0.4|/1.6 → /0.8`, hash breakup 0.25 → 0.4; `shaders/water.gdshader`:
   surf stripe sharpened 0.7+0.3 → 0.55+0.45 sin, shore foam × 0.85. The beach
   waterline now shows a thin white line (narrower); the river surface still
   reads as broad white/blue stripes.

## New observations (not in the original 9, seen in these shots)

- The "✦ New Mission: Welcome to the City" banner still appears as a LARGE gold
  line across the middle-lower frame in every compare shot (town/meadow/peak/
  jungle/golden). It no longer covers the compass, but it is not the small
  bottom bar it was reported as in Update 2.
- Night with the flashlight OFF looks good (dark navy sky, readable road,
  moonlit mountains). Night with it ON turns the sky brown — see fix #8.
- The meadow's tall tree is a stack of flat green slabs; the dark "flowers"
  read as black pinwheels.

## Verification log (all in `tests/`)

| Probe | Result | Log |
|---|---|---|
| Terrain regen #3 (final) | OVERALL PASS | `tests/regen_final_cine3.log` |
| Trail re-verification | 5/5 PASS, 347/347 grounded | `tests/probe_u3_trail_final_cine.log` |
| Probe A (cinematic env + beach + bridge + flashlight) | 23 PASS / 3 FAIL — all 3 understood: DoF property on wrong class (fixed, see A2), golden exposure 0.96 and blur 3.46 are correct interpolations (checks were too strict; relaxed to ranges) | `tests/probe_v100_final_cine.log`, `tests/probe_v100_final_cine_stdout.log` |
| Probe A2 (DoF re-verify + golden/peak retake) | **11/11 PASS**, 0 script errors | `tests/probe_v100_final_cine_a2.log` |
| Probe B (Porsche drive + HUD + Low guardrails) | **15/15 PASS** (run 2; run 1 had 1 probe-check bug, fixed) | `tests/probe_v100_final_cine_b.log` |

## Files changed

- `tests/generate_terrain.gd` — snow rock line 2.2 → 1.6; sand rule narrowed
  (river/lake); foam band /1.6 → /0.8, hash breakup 0.25 → 0.4.
- `scripts/world.gd` — ACES white 6.0, grading defaults, aerial fog 0.35,
  height density 0.0004, glow HDR threshold 1.0 / strength 1.2 / softlight,
  volfog density 0.015; new `_apply_cinematic_fx()` quality gating.
- `scripts/day_night.gd` — exposure keyed (8th column), ambient 0.95 → 1.05,
  golden factor drives fog/aerial/saturation/contrast/brightness/shadow blur.
- `scripts/cinematic.gd` — `CameraAttributesPractical` DoF (far 60/40, amount
  0.12), per-shot `_set_focus()`; `start_golden_orbit()` dolly 520 → 340 m;
  `play_golden_sweep()` low-angle hero.
- `scripts/hud.gd` — vignette texture + letterbox bars; driving compass/speed
  from live car.
- `scripts/player.gd` — visible flashlight beam cones + `set_flashlight_beam_enabled()`.
- `scripts/drive_car.gd` — interior camera pitch/FOV + warm interior light.
- `scripts/car_data.gd` — Porsche `cam_interior` → (−0.42, 1.24, −0.30).
- `scripts/props.gd` — canopy tent (8 tris/instance); bridge ramps.
- `shaders/water.gdshader` — foam × 0.85, sharper surf stripe.
- Probes: `tests/probe_v100_final_cine.gd/.tscn`,
  `tests/probe_v100_final_cine_a2.gd/.tscn`,
  `tests/probe_v100_final_cine_b.gd/.tscn`.

## Screenshots viewed (all 1920×1080, Medium unless noted)

`compare_v100_final_{town,meadow,peak,jungle}.png`,
`compare_v100_final_golden.png` (17.8 golden orbit, letterboxed),
`v100_final_beach_{west,east}.png`, `v100_final_bridge.png`,
`v100_final_flash_off.png`, `v100_final_night_flashlight.png`,
`v100_final_porsche_interior.png`, `v100_final_low_town.png` (Low + Booster).

## Still open (for the parent / next workers)

1. Peak wall: stripes persist as purple vertical bands (geometry + flat rock).
2. Porsche interior: camera buried in roof — windshield black, roof ~55%.
3. Flashlight shaft reads as brown haze, not a beam; night sky degrades when ON.
4. Jungle seam fix has no visual confirmation (river valley out of frame).
5. Canopy still flat paper at frame edges; bridge ramps read as stairs.
6. "New Mission" banner still a large gold line mid-frame in compare shots.
7. Tyre screech still missing (pre-existing). No APK; phone FPS/touch/sound
   unmeasured (VM ~1–7 fps is not phone fps).
8. DoF blur is Forward+/Mobile only — invisible in the VM; needs a phone check.
