# v0.9.0 Update 2 — VERIFIER phase notes (independent verification)
# Date: 2026-12-10. Runner: tests/verify_v090.gd + tests/verify_v090.tscn
# (V090_MODE=missions|daynight|nightjump|shots). Consolidated log:
# tests/e2e_v090.log (169 lines). No zip, no video (Update 4).

## How the verification ran (and why it is split)
- The task asked for ONE uninterrupted full E2E run. The first attempt
  (full build, all sections) was SIGTERM-killed at 483 s while playing
  the generated missions — the VM kills long execs around ~8 min, and a
  full run needs ~15 min (build ~100 s + teleports at ~0.12 fps).
- Split into 4 runs, each rebuilding the world from scratch and each
  logging to its own file, then concatenated into tests/e2e_v090.log:
  1. missions — LITE build (terrain+sky+NPCs+missions real, no prop
     merge / vegetation streamer; same lite build as probe_map_v090).
     Mission mechanics do not depend on props/vegetation. 16 min.
  2. daynight — FULL build. 400 s. Produced 3 FAILs that are
     VERIFIER-PROBE artifacts (see below), superseded by run 3.
  3. nightjump — FULL build, corrected re-run of the night/dawn
     checks with frame waits and correct assertions. 10/10 PASS.
  4. shots — FULL build, all 12 screenshots. 16/16 PASS.
- Lock protocol used for every Godot run; no concurrent runs; lock
  released each time (verified absent after each run).

## Verifier results (quote ONLY these runs)
- missions: 38 PASS / 1 FAIL, GODOT_EXIT=0.
  "V090: SUMMARY pass= 38 fail= 1 gold= 450 active_idx= 115"
  Original 6 all PASS (incl. peak NOT done at 40 m, herbs 5/5);
  generated 6-15 all PASS; one jump-play per NEW template all PASS:
  115 night/Mountain, 101 beach/Coast, 102 chain/City,
  108 help2/Village, 114 collect2/Jungle. Pedestrians 14/14 moved
  in 5 s. Beach 7 present in daylight. Save/load: gold 450 + active
  115 round-trip through the real save file.
- daynight: 7 PASS / 3 FAIL (ARTIFACTS — see below), GODOT_EXIT=0.
- nightjump: 10 PASS / 0 FAIL, GODOT_EXIT=0.
  "V090: SUMMARY pass= 10 fail= 0"
  Night state (20:00 jump): is_night, nf=1.0; beach root hidden;
  flashlight toggles on; night screenshot saved 1920x1080; dawn
  (07:00 jump): day, beach root visible again.
- shots: 16 PASS / 0 FAIL, GODOT_EXIT=0. All 12 screenshots saved
  1920x1080, err=0.

## The 1 real FAIL — beacon buried underground (NEW finding)
- "V090: FAIL beacon label on screen (not cut off)
  scr=(637.5784, 4416.633)" — active mission 115, target
  (-1000, 0, -2800) "Moonlight at High Pass".
- Root cause PROVEN in code + on disk: missions.gd `_update_beacon`
  sets `_beacon.position = tp` where `tp` is the mission def's raw
  position with y=0 (missions.gd:511; defs carry y=0, e.g. PEAK_POS
  (500,0,-3400)). The 8 m beam spans y 0..8 and the label sits at
  y 8. Terrain heights measured by tests/probe_ground_v090.gd
  (headless, Terrain3D data): High Pass 544.0 m, Mountain Peak
  569.5 m, city centre 12.0 m, village pond 18.1 m, beach 0.97-2.17 m.
  So the beacon is buried under terrain for EVERY reach/night/
  visit2/collect objective (any def-pos target) — in the city too
  (ground 12 m > beam top 8 m). Only NPC-target missions (talk /
  deliver / chain / help) show it, because NPC positions carry real y.
- This is PRE-EXISTING (the old 40 m beam was buried the same way),
  not introduced by Update 2 — but Update 2's beacon work (shorter
  beam, smaller label) made it worse in one way: an 8 m beam at y=0
  is invisible even where a 40 m beam used to poke out of low ground.
- What WAS verified about the beacon: beam 8.0 m, label pixel_size
  0.006, text "◆" at check time (the race exists — missions.gd
  rewrites 2x/s — but the SIZE guarantee holds: est width 0.25 m),
  beauty mode hides it (visible=false, label alpha 0.0). W1's
  screenshots/v090_hud_minimap.png shows it live for an NPC target:
  short thin gold column + tiny label, nothing cut off, clear of the
  FPS text. My own v090_hud_beacon.png could NOT show it: the player
  spawned 60 m east of Rahim facing west into a tall timber building
  that blocks the line of sight (occlusion, inconclusive — not a
  second FAIL, the log check already covers it).
- FIX (for Update 3): in _update_beacon, set the beacon Y to
  ground_height(tp.x, tp.z) (world.ground_height exists) before
  placing it; same for the accept/complete burst positions.

## The 3 daynight artifact FAILs (my probe bugs, not game bugs)
1. Natural day->night watch: 90 s wall moved the hour only
   19.00 -> 19.05. Measured clock rate (run 2): wall 32.3 s,
   4 frames, delta_sum 0.54 s, hour rate 0.00033 h/s vs design
   0.02 h/s — the engine clock runs ~60x slower than wall time on
   this VM (full build renders at ~0.12 fps; the sandbox's virtual
   clock advances only while the process runs). A 20-min cycle
   would take ~20 h wall here. The natural transition was therefore
   never going to flip in 90 s. On a phone at real frame rates the
   cycle should run at design speed — UNVERIFIED on a real device.
2. "beach empties": I checked beach_count() == 0, but beach_count()
   is the ARRAY size (always 7); the beach empties by hiding
   _beach_root. W4's probe checked visibility correctly. Corrected
   in nightjump: root hidden at night, visible at dawn. PASS.
3. Dawn jump: I jumped to 05:00, which is still night (NIGHT_END
   is 5.5). Corrected in nightjump: 07:00 = day. PASS.
- Night danger (stalkers + drone) was NOT re-triggered by me: the
  danger timer runs on engine delta, so 30-120 s design = 30-120
  min wall on this VM. W4's headless probe verified it (61/61,
  stalkers 3, approach, flashlight flee, drone -14 dB). Rely on
  that; phone re-check pending.

## Per-worker verification
- W1 fixes (beacon tamer, map cover-fit, route line, labels 7/9,
  joystick ~200 px, UI clicks): log tests/e2e_v090_map_controls.log
  re-read — 37 PASS lines, 0 FAIL, "V090: DONE fails= 0".
  Independently confirmed by me: beam 8.0 / pixel 0.006 / "◆" /
  beauty-hide in my missions run; fullscreen map in my
  v090_map_fullscreen.png fills the full width with 7 labels at 1x
  (Jungle Lake, Jungle, River, Meadow, City, Village, Coast) and
  the route ending at the objective marker; joystick ~200 px in
  HUD shots. The beacon-label text race is real (missions.gd
  rewrites it 2x/s) but the size guarantee holds. The runtime tame
  is still a workaround — the proper fix belongs in missions.gd
  _build_beacon/_update_beacon.
- W2 missions (300 total, duck_brief, real chime, save/load):
  log tests/e2e_v090_missions.log re-read — 74 PASS lines, 0 FAIL,
  "M090: SUMMARY pass= 74 fail= 0 gold= 570 active_idx= 106".
  Independently confirmed by my missions run (original 6 + gen
  6-15 + all 5 new templates + save/load gold 450). Night missions
  confirmed ungated in code (missions.gd:250,729 — night IS reach
  mechanics; no is_night check anywhere in missions.gd).
- W3 trees/roads (6 of 7 GLBs, banyan dropped, roof palette,
  meadow patches, 521 dirt-road quads): log
  tests/probe_v090_verify.log re-read — counts match the notes
  (palm 121, tropical 20, willow 26, banana 94, pine 210, cherry 6;
  "VERIFY_V090: DONE"). Banyan proof re-read in
  tests/probe_v090_banyan2.log — 24 TaroLeaf meshes with node
  y-scale 0.002264 (flat ground-cover patch, not a tree); dropping
  it is correct. Minimap PNG REGENERATED by me
  (tests/generate_minimap.tscn, exit 0, "MINIMAP: saved
  res://terrain/map_topdown.png", 1024x1024, 2,295,145 bytes):
  dirt roads visible in crops — bridge crossing over the river,
  village connector from the city grid, jungle-path extension to
  the grid; district roof colours visible. Streaming edge stubs
  confirmed present in streaming.gd (grid to z 2400/2600).
- W4 living world (water shader, beach people, day/night, night
  danger, flashlight, NPC daily life, clouds): log
  tests/probe_living_world.log re-read — 61 PASS, 0 FAIL,
  "LIVING-PROBE: DONE pass=61 fail=0". Independently confirmed
  by me: beach 7 in daylight (Maya/Arman/Nusrat/Tanvir/Kalam +
  2 volleyball), beach root hidden at night / visible at dawn,
  night dark (nf=1.0), flashlight toggles (SpotLight3D, energy
  3.0 per W4's probe), night shot shows the lit sand wash.
  Flashlight has NO touch button — confirmed: no "flashlight" in
  touch_controls.gd or hud.gd. Time of day NOT saved — confirmed:
  no hour/time key in save_system.gd. Water is fresnel fake, not
  true reflection (documented by W4; visible in the close-up as
  blurry large-scale blobs, no foam line at the shoreline).

## Screenshots viewed personally (all 1920x1080) — honest scores
# Scores are by how the picture actually looks vs the photorealistic
# reference, same scale as before (Update 1 overall ~15%).
- Town: 18% — coherent grid + per-block roof districts (pink/teal/
  blue/tan blocks read as districts now, confetti gone), but houses
  are flat coloured slabs from 420 m up, ground is flat saturated
  green, the sea is a flat blue band with a dotted pattern, and a
  big flat white cloud billboard hangs oddly over the horizon.
  Best single gain of the round is the district palette.
- Meadow: 14% — real flowers (white/purple/orange/pink) + dense
  grass tufts + cherry blossom are genuinely there, but a GIANT
  faceted brown boulder dominates the right half of the frame
  (a rock prop at the meadow spot, far too big for the scene),
  the ground is flat saturated green, flowers read as small
  plastic toys on sticks, and the cherry canopy is a pink blob
  with a visible hole. The boulder is the worst single visual
  defect in this round's shots.
- Peak: 16% — a real valley vista: snowy peaks in the distance,
  green slopes, pines, rock clusters, good composition. But the
  slopes are smooth plastic green cones, the right cliff face
  shows obvious repeating stripe/brick texture tiling, snow is
  flat white with hard edges, trees are tiny low-poly cones.
- Jungle: 15% — denser varied trees (banana/palm/blob oak) + a
  clearly visible dirt path leading in + a hut; but trees are
  flat-shaded low-poly blobs, ground is flat saturated green,
  the path is a flat red ribbon with hard edges, and a grey-white
  flat patch (ground-texture seam) sits mid-frame with a tree on
  it. The path connection itself is a real improvement.
- OVERALL: ~16% (Update 1 ~15%). Update 2's gains are in systems
  and content (300 missions, living world, trees, roads, map),
  not in photorealism. Free low-poly assets + flat ground + no
  atmosphere still cap the look; nothing here closes the gap to
  the references.
- Beach (day): lighthouse model is good, palms good, sand + sea
  present, but beach people are tiny dots at this framing (beach
  life not readable), and the grass->sand edge is a hard zigzag
  step. No feet in water seen: min beach y observed 1.0 m (Maya;
  ground at her spot 0.97 m — feet on sand). man_sitting scale
  (1.8 m seated, W4) NOT visually verified at this distance.
- Water close-up: wave bands visible (second scrolling normal
  layer reads), but up close it is blurry large-scale blue/white
  blobs on a flat pale wash, no foam line at the shoreline, hard
  smooth sand edge. Stylised-decent from afar, weak up close.
- Night + flashlight: genuinely dark (black sky, dark sea), beach
  empty, lighthouse visible; the flashlight reads as a broad soft
  pale wash on the sand, not a tight cone. Works, but subtle.
- Fullscreen map: the biggest visual win — full-width cover-fit,
  7/9 labels at 1x, textured terrain, river + Jungle Lake + Coast
  + city grid + red/brown house dots all readable; route ends at
  the objective marker. Mountain Peak + Sea need a pan (by design).
- Clouds: flat white billboard cards — visible in town/meadow/
  jungle shots, read as flat cut-outs against a flat blue sky.

## Files produced / changed by the verifier
- tests/verify_v090.gd + tests/verify_v090.tscn (runner, 4 modes)
- tests/e2e_v090_missions.log, e2e_v090_daynight.log,
  e2e_v090_nightjump.log, e2e_v090_shots.log (per-run logs)
- tests/e2e_v090.log (consolidated, 169 lines)
- tests/verify_missions_stdout.log, verify_daynight_stdout.log,
  verify_nightjump_stdout.log, verify_shots_stdout.log
- tests/probe_ground_v090.gd/.tscn (beacon ground-height proof)
- tests/make_compares_v090.py (side-by-sides)
- screenshots/v090_town_beauty.png, v090_meadow_beauty.png,
  v090_peak_beauty.png, v090_jungle_beauty.png,
  v090_town.png, v090_meadow.png, v090_peak.png, v090_jungle.png,
  v090_beach_day.png, v090_water_closeup.png,
  v090_night_flashlight.png, v090_hud_beacon.png,
  v090_map_fullscreen.png
- screenshots/compare_v090_{town,meadow,peak,jungle}.png (+ _hud)
- terrain/map_topdown.png REGENERATED (was 2026-12-10 02:54, now
  2026-12-10 11:29 Dhaka; backup of the old PNG at
  /tmp/map_topdown_before_v090.png)

## Still open (verifier's list)
1. Beacon buried underground for all def-pos objectives (reach /
   night / visit2 / collect) — fix: ground-height the beacon Y in
   _update_beacon (and burst positions). NEW, worst open item.
2. Beacon fix is still a runtime tame from mission_effects.gd;
   missions.gd still builds a 40 m beam + 0.02 px label and rewrites
   the label text 2x/s. Move the tame into missions.gd.
3. Flashlight has no touch button (F key / API only).
4. Time of day is not saved (resume restarts at 10:00).
5. Night missions have no time-of-day gate (completable in daylight).
6. Banyan dropped (correctly — flat ground-cover patch, not a tree).
7. Streaming edge stubs are dead-end cul-de-sacs (NS to z 2600,
   EW past x ±900); needs a streaming.gd owner decision.
8. Jungle path dips to the river's edge near (-2500,-1450) —
   visible on the regenerated minimap; needs bridge vs reroute.
9. Meadow boulder: giant faceted brown rock dominates the meadow
   shot at (-1800,1800) — scale/placement defect, not verified
   against its prop def.
10. Water: no visible foam at the shoreline in the close-up;
    up-close normals are blurry large-scale blobs.
11. Clouds are flat billboards — read as cut-outs; fine from afar.
12. Night danger not re-triggered by the verifier (VM clock ~60x
    slow makes the 30-120 s timer 30-120 min wall); W4's probe
    stands as the evidence. Phone re-check pending.
13. VM clock: ALL delta-based systems run ~60x slower than wall
    time on this VM (measured 0.00033 h/s vs 0.02 design, 4 frames
    in 32.3 s wall). Any future VM timing claim must use frame
    counts, not wall seconds. VM fps ~0.12 (full build) is NOT
    phone fps. Phone FPS/touch/sound still unmeasured.
14. man_sitting scale (1.8 m seated) not visually verified.
