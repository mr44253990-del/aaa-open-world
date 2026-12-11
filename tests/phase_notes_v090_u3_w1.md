# v0.9.0 Update 3 — Worker 1 phase notes: missions/systems code fixes
# Date: 2026-12-10. Worker scope (5 items from the Update 2 review).
# Do NOT edit TEST_REPORT.md. Probe logs: tests/probe_u3_beacon.log,
# tests/probe_u3_time_save.log, tests/probe_u3_stream.log.

## Files changed
- `scripts/missions.gd` — beacon grounding, night gate, chime cleanup
- `scripts/mission_effects.gd` — synth chime path REMOVED (clean fix)
- `scripts/save_system.gd` — time of day persisted
- `scripts/main.gd` — time restored on load; one save path `_save_now()`
- `scripts/streaming.gd` — road edge stubs trimmed
- `tests/generate_minimap.gd` — painter mirrors the new road rules
- `tests/mission_sample_v090.gd` — `_check_sound_wiring` updated to the
  clean chime expectations (it asserted the old -80 dB workaround)
- `tests/probe_u3_w1_missions.gd/.tscn`, `tests/probe_u3_w1_timesave.gd/.tscn`,
  `tests/probe_u3_w1_stream.gd/.tscn` — new probes (this worker)

## 1. Beacon buried underground (TOP FIX)
- Root cause (as diagnosed by the verifier): `missions.gd:_update_beacon`
  placed the beacon at the def's raw y=0 while terrain is 12 m (city)
  to ~569 m (peak).
- Fix: new `missions.gd:_grounded(pos)` — `World.ground_height()`
  (the same Terrain3D sampling the world uses; `terrain.get_height`
  fallback, 12.0 on NaN). Applied in `current_target_pos()` to EVERY
  def-position return (reach/night, visit2 stall/well + generated
  landmarks, help/help2 landmarks, collect fallback) AND defensively
  in `_update_beacon()` itself, so no future target path can bury the
  beacon again. Progress puffs at def positions (`STALL_POS`,
  generated visit2/help2 landmarks) are grounded too. NPC-target
  missions were already fine (NPC positions carry real y) and are
  untouched.
- Probe: `tests/probe_u3_w1_missions.gd` (log `tests/probe_u3_beacon.log`).

## 2. Time of day saved / restored
- `SaveSystem.save_game(..., time_hour)` — new optional last param;
  writes `[time] hour` only when >= 0 (settings-style rule: never
  clobbers when not passed). `load_game()` returns `time_hour`
  (default 10.0, the fresh-start time).
- `main.gd`: new `_save_now()` — the ONE save path (used by
  `save_and_home()` and the close-request handler); passes
  `day_night.hour()`. `_on_play_requested()` restores with
  `day_night.set_time(float(s.get("time_hour", 10.0)))` after the
  mission load, once the cycle is set up.
- Probe: `tests/probe_u3_w1_timesave.gd` (log `tests/probe_u3_time_save.log`).

## 3. Night-mission gate
- `missions.gd`: lazy `_day_night()` lookup (same tree-wide pattern as
  `_sound()`), `_is_night_now()` (true when no DayNight node exists, so
  a mission can never soft-lock for lack of a cycle). In `_process`,
  a "night" mission whose radius is reached in daylight is BLOCKED:
  toast "Too early — this mission can only be completed at night. Come
  back after dark (19:30–05:30)!" (5 s cooldown) + a BLOCKED log line,
  no progress, no completion. At night the same frame completes it
  normally. "reach" missions are unaffected.
- Probe: set_time jumps only (VM clock ~60x slow — never verified by
  waiting), in `tests/probe_u3_w1_missions.gd`.

## 4. Clean chime fix (synth path REMOVED)
- `mission_effects.gd`: `_tone()` (sine-wave AudioStreamWAV synth) and
  the synth accept/progress/complete entries are DELETED. `_build_sounds()`
  now loads `mission_complete.ogg` once and assigns it to accept,
  progress AND complete — one real recording, one player
  ("MissionChime", -14 dB). If the OGG is missing the chimes are silent
  with a WARNING — never a synthesised fallback.
- `missions.gd`: `_chime_player` / `_chime_real` / `_wire_real_chime()` /
  `_play_real_chime()` and all 10 call sites REMOVED. The -80 dB mute of
  "MissionChime" is gone with it. `_duck()` calls stay; the chime now
  plays only from `MissionEffects` (accept_burst / progress_puff /
  complete_burst).
- Grep proof: no `_tone`, `AudioStreamWAV`, `MissionRealChime`,
  `_chime_player`, `_play_real_chime` in `scripts/missions.gd` or
  `scripts/mission_effects.gd` (only comments documenting the removal).
  The remaining "-80" hits in `scripts/` are in `sound.gd` ONLY — the
  night-drone / footstep / ambience loop idle floors (a looping track
  idles at -80 dB and fades in via `_process`), NOT a chime mute.
  `zone_logic.gd` / `props.gd` "-80" hits are coordinates (-800 etc.).
- `tests/mission_sample_v090.gd::_check_sound_wiring` updated: the old
  checks asserted `missions._chime_player` and the -80 dB mute (the
  workaround); they now assert no second player, MissionChime not
  muted, all three kinds are the same AudioStreamOggVorbis, and the
  chime plays on accept.
- Probe: chime assertions in `tests/probe_u3_w1_missions.gd`.

## 5. Streaming edge stubs (dead-end cul-de-sacs)
- `scripts/streaming.gd::_build_roads`: NS roads now end at the last EW
  road (z=2400) — only x=0 continues to z=2600, where it meets the
  highway to the coast. EW roads now end at the last NS road (x=±900).
  No connection is lost: the dirt-road connectors in `props.gd`
  (`_place_v090_roads`) start at (±900, 1200) — bridge west, village
  approach east — so every road now ends at a cross street or a real
  connector. Crosswalks (ix ±900, iz ≤2400) and parks are inside the
  trimmed bounds, untouched.
- `tests/generate_minimap.gd`: painter mirrors the new rules (NS to
  2400 except x=0 to 2600; EW to ±900), so the regenerated map stays in
  sync. The shipped PNG itself is regenerated by the verifier.
- Probe: `tests/probe_u3_w1_stream.gd` (log `tests/probe_u3_stream.log`):
  geometry proof (chunk (5,5) + (2,5) hold NO asphalt; chunk (4,6) has
  no road vertex past z=2410 off the x=0 connector, which still reaches
  z≥2590) + walk to all 4 edges + 4 corners and back (200 m steps,
  6 m/s; leak-free want set + ahead chunk loaded every step; edge chunk
  unloads after walking back). The probe disables `player.controls_enabled`
  during the walk so World._process's auto streaming (which zeroes the
  ahead shift on a >150 m teleport-guard jump) cannot unload the ahead
  chunk between the probe's explicit update and its check.

## Validation
- Headless import: `Godot --headless --editor --quit --path .` → exit 0,
  0 script errors (re-run after sibling fixes — see note below).
- `--check-only` on all 10 edited/created scripts → exit 0, 0 errors.
- Probe A — beacon + night gate + chime (`tests/probe_u3_w1_missions.gd`,
  log `tests/probe_u3_beacon.log`, one uninterrupted run, Low, world
  built in 120 s): **27 PASS / 0 FAIL, GODOT_EXIT=0, 0 script errors.**
  Beacon y == terrain y exactly in all 4 spots: peak (500,-3400)
  569.5/569.5, lighthouse (-1750,2950) 0.7583/0.7583, night/City idx 100
  (300,1400) 12.414/12.414, night/Jungle idx 110 (-2400,-1400)
  15.664/15.664; all visible. Night gate: gen_100 NOT completed at
  12:00 (active_idx stayed 100, completed=false), completed at 22:00
  (active_idx 101, completed=true). Chime: accept/progress/complete
  all AudioStreamOggVorbis, one shared recording; MissionChime vol
  -14 dB (not muted); no MissionRealChime; chime plays on accept.
  (First run: 26/1 — the 1 FAIL was a probe artifact: the "beacon NOT
  at y=0" check used a >5.0 m threshold, wrong for the beach
  lighthouse at ground 0.76 m. Threshold fixed to `by != 0.0`, re-run
  27/0. A concurrent sibling run starved a middle re-run into a 300 s
  build timeout — no code failure, see note below.)
- Probe B — time save/load (`tests/probe_u3_w1_timesave.gd`, log
  `tests/probe_u3_time_save.log`, Low, built in 110 s):
  **5 PASS / 0 FAIL, GODOT_EXIT=0, 0 script errors.** Fresh start
  10:00; 22:00 round-trip: disk 22.00539 == live-at-save 22.00539,
  resumed 22.00539 (clock 22:00); 03:30 round-trip: disk 3.50042,
  resumed 3.50042 (clock 03:30). Both through the real save file and
  the real `_on_play_requested(true)` resume path.
- Probe C — streaming stubs + edge walk (`tests/probe_u3_w1_stream.gd`,
  log `tests/probe_u3_stream.log`, Low, built in 86 s):
  **13 PASS / 0 FAIL, GODOT_EXIT=0, 0 script errors.** Geometry:
  chunk (5,5) and (2,5) hold NO asphalt; chunk (4,6) max road z
  off-axis 2406.0 (≤2410) and on-axis 2600.0 (highway connector
  survives). Walk: all 4 edges + 4 corners out and back, 0 failed
  steps, 0 leaks, edge chunk unloads on return (pred_loads 112,
  behind_unloads 104).
- TOTAL: 45 PASS / 0 FAIL across the three probes (each one
  uninterrupted run). VM fps ~1 is NOT phone fps; no APK; no zip/video.

## Notes for the verifier / coordinator
- SIBLING BREAKAGE (not mine, fixed by the owners while I worked):
  at ~17:36 Dhaka the project did NOT import clean — `main.gd` failed
  on `var tex_q := home.texture_quality` (W4, untyped inference) and
  `home.gd` failed on `TextureButton.EXPAND_IGNORE_SIZE` (TextureButton
  has NO expand_mode in Godot 4.7.2 — verified by probe script) and
  `TextureRect.STRETCH_COVER` (correct: STRETCH_KEEP_ASPECT_COVERED).
  Both owners fixed their own lines while I worked; the import re-run
  after their fixes is exit 0, 0 script errors. I changed nothing in
  their code. (W4's `tex_q` is now `var tex_q: int = ...`; home.gd:185
  notes the TextureButton fix.)
- SIBLING CONCURRENCY: W2 (world probe, perf probe, texture regen) and
  the home-button worker ran Godot concurrently through my session;
  the VM sat at ~250–850 MB available, so my heavy probes had to wait
  for a gap (one world build at Low needs ~1.9 GB peak RSS; concurrent
  builds OOM-kill, per v0.7.0 notes). No lock dir protocol is in use by
  the Update 3 workers (`/tmp/aaa-godot*` never existed while their
  runs were live) — worth re-establishing for Update 4. One of my
  re-runs (missions, run 3) hit its 300 s build timeout purely because
  a sibling texq probe started mid-build and starved the CPU; the
  re-run in a free window passed 27/0. The probe's own `_log` had a
  bug in run 1 (widened signature left the loop body referencing the
  shadowed param `p`, so all 35 lines logged blank — the run's real
  evidence survived in the stdout log); fixed and re-run.
- VM fps ~1 is NOT phone fps; no APK; no zip/video (per task).
