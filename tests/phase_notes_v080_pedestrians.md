# v0.8.0 / v0.9.0 Update 1 — Pedestrian proof + real walking fix

Worker 1. Probe: `tests/ped_probe_v080.gd` (+ `.tscn`), log:
`tests/ped_probe_v080.log` (post-fix run). Pre-fix run log kept as
`tests/ped_probe_v080_prefix.log`. All runs: Godot 4.7.2
`--headless --path . tests/ped_probe_v080.tscn`, Medium quality,
player stationary at the city spawn unless the stress phase teleports it.

## What was broken (root cause, proven with numbers)

Walking itself was NEVER broken. The v0.7.0 probe failure
(1/5 walkers moved >1 m in 25 s wall, 32 respawns) had two causes:

1. **Respawn storm — REAL bug, in `scripts/npcs.gd`.**
   `_random_block_loop()` picked a RANDOM corner of a RANDOM block
   near the player, and `_update_pedestrians()` respawned any walker
   >420 m from the player. A block corner can be ~950 m from the
   player, so a fresh spawn often respawned on the very next frame,
   and the re-pick could fail again the same way. Pre-fix probe:
   - **36 respawns** between world build and the first snapshot
     (20 walkers, ~2 s wall).
   - Teleport stress: teleport 0 batch **32 respawns in 2 frames**
     (should be ≤20, one per walker), then **14 more respawns in the
     5 s settle**, one walker teleported **5 times**. Teleport 2:
     batch 26, settle 4, max 3 teleports per walker. Only teleport 1
     was clean by luck (batch 20, settle 0).
2. **Wall-time measurement — probe artifact, not a game bug.**
   The v0.7.0 probe measured 25 s of WALL time on a VM running
   Godot at ~1 fps through llvmpipe, where the engine delta is
   decoupled from wall time (world.gd already documents delta ~0.1 s
   vs ~0.9 s wall frames). Walkers move `speed × delta`, so ~1 m in
   25 s wall is exactly what correct code produces when sim time
   crawls. Headless, sim/wall = 1.0 (post-fix run: 30.0 sim-s in
   30.0 s wall, 2284 frames, avg delta 0.016 s). The probe therefore
   measures in SIM time (30 sim-s window), not wall time. On a phone
   at 30 fps delta ≈ wall time, so this artifact does not exist there.

## What was changed — `scripts/npcs.gd` ONLY

No other file edited. Named NPCs (Karim/Arif/Rahim, all 10 defs),
`PEDESTRIAN_FILES` (3 single-person bodies), speeds (1.0–2.0 m/s),
waypoint radius (1.5 m), wait behaviour and terrain-height sampling
are untouched.

- **L103–105 — new constants:** `PED_RESPAWN_DIST` 420 → **800.0**,
  `PED_SPAWN_MAX_DIST := 300.0`, `PED_RESPAWN_COOLDOWN := 5.0`.
  800 m exceeds the farthest a walker can ever get while walking its
  own loop (nearest corner ≤300 m + loop diagonal 284·√2 ≈ 402 m
  ≈ 702 m), so a fresh spawn can never re-trigger a respawn.
- **L110:** `_ped_repaths` counter (stuck re-paths, not respawns).
- **L368–410 — `_random_block_loop()` rewritten:** tries up to 8
  candidate blocks (same 3×3 bias around the player), keeps the one
  whose nearest corner is closest to the player, stops early once a
  corner is within 300 m, and returns the loop **rotated so loop[0]
  is the nearest corner**. Callers spawn/respawn at loop[0].
- **L413–435 — `_spawn_one_pedestrian()`:** spawns at `loop[0]`
  (was: random corner) with `wp_idx = 0` (was: random), plus new
  per-walker fields `respawn_t`, `stuck_t`, `stuck_anchor`.
- **L461–463 — `pedestrian_repaths()`** getter; `pedestrian_debug()`
  now also reports `respawns`/`repaths`.
- **L474–545 — `_update_pedestrians()`:** respawn only if beyond
  800 m **and** ≥5 sim-s since that walker's last respawn; on
  respawn the stuck state resets. **Stuck detection (L517–535):**
  if a walker has moved <0.5 m in 5 sim-seconds (compared against a
  position snapshot from 5 s ago, NOT per-frame progress, so tiny
  headless deltas can never false-trigger), it skips to the next
  waypoint and counts a repath instead of standing forever or
  respawning. Waiting/arrival resets the stuck timer + anchor.

## Probe results — BEFORE (pre-fix, `tests/ped_probe_v080_prefix.log`)

World built 285 s, 20 peds (HUD Medium never applied — see caveat).
Walk window (30 sim-s): **20/20 moved >1 m** (32.9–58.6 m),
0 respawns in window, 0 diorama walkers. Named NPCs OK.
**Spawn storm: 36 respawns since build. Stress: teleport 0 batch 32
/ settle 14 / max 5 teleports per walker; teleport 1 batch 20 /
settle 0; teleport 2 batch 26 / settle 4 / max 3.** Final walk 20/20.
VERDICT: **FAIL (storm YES)**.

## Probe results — AFTER (post-fix, `tests/ped_probe_v080.log`)

World built 237 s, 10 named NPCs, **14 peds (Medium)**.
Walk window (30 sim-s): **14/14 moved >1 m** (30.4–60.0 m, path ≈
displacement, 0 teleports), **0 respawns, 0 repaths, 0 diorama**.
Stress, all 3 teleports: **batch 14 (= exactly one per walker),
settle 0, max 1 teleport per walker**. Final walk after stress:
**14/14**, max walker distance from player 187.7 m.
Named NPCs: Rahim dxz 0.0, Karim dxz 0.0, Arif dxz 0.0, 3 lines
each, quest-mark toggle on Karim works.
VERDICT: **PASS (moved 14/14, respawns 0, diorama 0, named_npcs OK,
storm NO, final_walk 14/14)**.

## Notes / caveats

- **14 respawns "since build" in the post-fix run are legitimate,
  not a storm:** the world builds while the player is still at the
  build position; when play starts the player appears at the city
  spawn (0, 1050) ~1050 m away, so each of the 14 surviving walkers
  respawns exactly once. Zero respawns in the 30 s walk window after
  that, and zero in every stress settle window.
- **Stuck re-paths: 0 in both runs.** The safety net never fired
  (walkers have no physics bodies, so true stuck is not expected);
  it is implemented, counted, and visible to the probe, not proven
  by a live trigger.
- **Concurrent-worker interference (pre-fix run 2):** another worker
  edited `scripts/sound.gd` mid-run (invalid `AudioStreamOgg` type
  at 08:12), which broke `main.gd` compilation, `Main._ready`, and
  the HUD bind — that is why that run stayed at 20 peds and logged
  HUD toast/zone Nil errors. The pedestrian numbers from that run
  are still valid (`npcs.gd` was untouched), and the post-fix run
  was done after `sound.gd`/`main.gd` parsed clean again. I did not
  touch `sound.gd`/`hud.gd`/`main.gd` (out of scope).
- **VM fps is NOT phone fps** (headless sim/wall = 1.0 here; the
  v0.7.0 rendered run crawled). Phone FPS/touch/sound still
  unmeasured — needs the on-device test.
- No zip or video built (per the v0.9.0 plan change: probe log +
  phase notes only; no final zip after Update 1).
