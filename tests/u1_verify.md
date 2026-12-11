# v1.0.0 Update 1 — VERIFICATION (W3)

**Date:** 2026-12-11 (Dhaka). **Verifier:** W3. **Compression worker:** W2
(`tests/u1_compression_done.txt`: "DONE 103.7 MB saved on disk";
`tests/u1_compression_changes.md`).

**Verdict: PASS — compression broke nothing. 76 checks PASS, 0 FAIL across
the two runs below. No checkerboard / grey / pink textures in any
screenshot. No zip built. `TEST_REPORT.md` not appended to (verifier
appends it).**

## How the verification ran (read this first — one interruption)

- **Run 1** (`tests/e2e_v100_u1.log`, script `tests/e2e_v100_u1.gd`):
  waited for `tests/u1_compression_done.txt` (landed 20:34 UTC, ~20 min
  after this worker started), then ran the missions E2E sample in **one
  uninterrupted run**: original 6 + 2 per new template (night, beach,
  chain, help2, collect2; night played AT NIGHT via `set_time`) + night
  jump + full goblin car test. **55 PASS / 0 FAIL.** Then the VM/runtime
  restarted and killed the Godot process mid-jeep (after `jeep enter` +
  `jeep engine_started` PASS). No SUMMARY line exists for run 1 because
  it was killed externally — the 55/0 tally is by `grep` of the log.
- **Run 2 — completion run** (`tests/u1_car_drive.log`, script
  `tests/e2e_v100_u1_part2.gd`): fresh process, world rebuilt at Medium,
  full jeep test + OGG sound load check + the 4 compare screenshots.
  **SUMMARY pass=21 fail=0, wall 993 s.**
- The runtime restart also wiped `/tmp`, so the first launch of run 2
  failed (`/tmp/godot471` gone) and was relaunched from the persistent
  copy `~/.local/bin/godot471` (Godot 4.7.2.stable.official.ed1daf0bf).
  **Side effect worth flagging to the parent: W2's `/tmp` backups are
  gone too** — `/tmp/u1_backups/` (deleted UI masters, bush files, VRAM
  `.import` backups) and `/tmp/assets.tres.bak`. The `.tres` is
  reconstructable from `terrain/textures/*.png` per W2's doc; the
  deleted UI-master/bush files have no remaining backup on this VM.

## PASS/FAIL table

| Check | Result | Evidence |
|---|---|---|
| Missions sample, one uninterrupted run (run 1) | **PASS 26/26 mission checks** | orig 6: 9 checks + welcome-start; new templates: 10 missions played (night 115, 140; beach 101, 106; chain 102, 127; help2 108, 133; collect2 114 + 2nd) + night-at-night gates + found-2 ×5; gold 0 → 360+ |
| Night mission at night via set_time | **PASS** | 21:00, `is_night`, `night_factor=1.0`, both night missions completed while night, back to 10:00 day after |
| Night jump / day-night / beach | **PASS 6/6** | 20:00 = night, beach empties at night, night dark (nf>0.7), flashlight toggles on, 07:00 = day, beach people back at dawn |
| Setup: 300 defs, 4 cars, morning 10:00 | **PASS** | defs=300, cars=4, hour=10.003 |
| Texture quality after compression | **PASS** | Med bound terrain albedo width == 256 in BOTH runs — the `assets.tres` rewrite (embedded images → external PNG refs) did not break the High/Med/Low swap |
| World build time | **PASS (faster)** | 56 s (run 1) / 45 s (run 2) vs 94 s in the Update 3 verify |
| Goblin car (run 1) | **PASS 14/14** | enter, engine_started (sound wired, pitch 0.85), forward 48.3 m/s = 174 km/h, top_speed_near, wheel spin, pitch rises 0.85→1.76, no sink, steer L/R, brake to 0.29 m/s, reverse −7.46 m/s (R), horn on/off, exit |
| Jeep car (runs 1+2) | **PASS 14/14** | enter, engine_started (pitch 0.76–0.80), forward 36.1 m/s = 130 km/h (v090: 129), top_speed_near, wheel spin, pitch rises 0.76→2.00, no sink, steer L/R, brake to −0.02 m/s, reverse −7.86 m/s (R), horn on/off, exit |
| Sounds: all OGG load | **PASS 22/22** | `all OGG sounds load loaded=22 bad=[]` (run 2); engine + horn `playing` verified live in both car tests |
| Sounds: stdout errors | **PASS** | 0 missing-file / load errors in either run's stdout. Only 2 `ERROR` lines per run, both pre-existing in v090 logs: ALSA `ERR_CANT_OPEN` (VM has no audio device; dummy driver fallback, also in v090) and `map_topdown.png` cyclic-resource warning (also in v090) |
| Screenshots saved 1920×1080 | **PASS 5/5** | `v100_u1_home.png` + `compare_v100_u1_{town,meadow,peak,jungle}.png`, all 1920×1080, err=0 |
| Visual: no checkerboard / grey / pink | **PASS (all 5 viewed)** | 0 pink/magenta pixels in a pixel scan of all 5 shots; town/meadow/peak/jungle/home all viewed by the verifier |
| Home screen after UI-master deletion | **PASS** | RAKIB OPEN WORLD title, PLAY / SETTINGS / GARAGE / MISSIONS picture buttons all render with art — the deleted dead masters were not the ones in use |

## Visual notes (honest, pre-existing — NOT compression regressions)

- Town: city grid, roads, river, snow peaks all render; houses still
  colourful dots from above (known since v090).
- Jungle: canopy tops still flat green streaky billboards (known v090
  defect); trees/path/ground all textured.
- Meadow: flowers/grass/trees textured; the giant boulder is gone
  (Update 3 fix held). One small white/blue figure at the right edge,
  unidentified, pre-existing prop scale.
- Peak: snow cliffs, green slopes, dirt, pines all textured; the pale
  striped cliff wall (known v090 defect) is still there.
- Home: buttons + art intact; world visible behind the panel.

## Still open / not measured (unchanged from v090)

- Tyre screech still missing (Freesound login needed). VM fps ~1 is
  NOT phone fps; no APK; phone FPS/touch/sound unmeasured — test on
  the Infinix HOT 40 with FPS Booster ON + Low first.
- Zip-eligible source size now 761,509,903 bytes (W2's "after" was
  761,354,183; +~155 KB is this worker's test scripts/logs).

## Files

- `tests/e2e_v100_u1.log` — run 1 (missions sample + goblin + partial jeep), 55 PASS / 0 FAIL
- `tests/e2e_v100_u1_stdout.log` — run 1 Godot stdout (2 pre-existing ERROR lines only)
- `tests/u1_car_drive.log` — run 2 (jeep + sounds + shots), 21 PASS / 0 FAIL
- `tests/e2e_v100_u1_part2_stdout.log` — run 2 Godot stdout (same 2 pre-existing ERROR lines)
- `tests/e2e_v100_u1.gd` / `.tscn`, `tests/e2e_v100_u1_part2.gd` / `.tscn` — the two harnesses
- `screenshots/v100_u1_home.png`, `screenshots/compare_v100_u1_town.png`,
  `screenshots/compare_v100_u1_meadow.png`, `screenshots/compare_v100_u1_peak.png`,
  `screenshots/compare_v100_u1_jungle.png` — all 1920×1080
