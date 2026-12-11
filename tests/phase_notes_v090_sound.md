# v0.9.0 Update 1 — SOUND BASE phase notes (Worker 5)

Real recordings only. Nothing in this round is synthesised except the two
sounds explicitly listed under "Still synthesised". Sound cannot be HEARD
on this VM (no audio output) — all verification is by logs + file checks,
not by listening. VM runs at ~1 fps (llvmpipe); never report VM fps as
phone fps. No APK, no zip, no video in this round (coordinator's job).

## Files changed (only these)

- `scripts/sound.gd` (NEW) — `SoundSystem`, the whole sound base.
- `scripts/main.gd` — minimal hook only: creates the `Sound` node in
  `_ready()` and feeds it the zone + player speed once per frame in
  `_process()`. No other main.gd changes.
- `scripts/mission_effects.gd` — complete-chime only: loads the real
  `mission_complete.ogg` when present, falls back to the tone if missing.
  Accept/progress tones untouched.
- `assets/sounds/` (NEW) — 14 trimmed OGG loops/one-shots, 2.5 MB total.
- `tests/sound_probe_v090.gd` / `.tscn` / `.log` / `_console.log`,
  `tests/sound_import_v090.log` — probe + run logs.
- Did NOT touch: hud.gd, npcs.gd, mission_board.gd, world.gd,
  zone_logic.gd, missions.gd, touch_controls.gd, TEST_REPORT.md,
  go-dot-game (other project entirely).

## Source recordings (all Mixkit Licence, real recordings)

Round 1 — session `~/workspace/browser_downloads/sess-3236821621/`:
- mixkit-morning-birds-2472.wav (3:29, 53 MB)
- mixkit-wind-blowing-ambience-2658.wav (1:01, 11 MB)
- mixkit-river-water-flowing-2454.wav (3:00, 46 MB)
- mixkit-city-traffic-background-ambience-2930.wav (1:07, 12 MB)
- mixkit-crickets-at-night-in-nature-2475.wav (1:30, 23 MB)
- mixkit-european-forest-ambience-1213.wav (2:41, 28 MB)

Round 2 — session `~/workspace/browser_downloads/sess-3765608656/`
(34 files, 205 MB; car sounds in the same session belong to Update 4
and were NOT used here):
- mixkit-small-waves-harbor-rocks-1208.wav (1:17, 20 MB)
- mixkit-rough-sea-waves-loop-1194.wav (1:10, 12 MB)
- mixkit-morning-birds-2472.wav (3:29, 53 MB — same recording as round 1)
- mixkit-crickets-at-night-in-nature-2475.wav (1:30, 23 MB — same recording)
- mixkit-wind-blowing-ambience-2658.wav (1:01, 11 MB — same recording)
- mixkit-footsteps-on-tall-grass-532.wav (0:23, 3.9 MB)
- mixkit-crunchy-road-fast-walking-loop-1274.wav (0:23, 3.9 MB)
- mixkit-select-click-1109.wav (0:01, 0.19 MB)
- mixkit-winning-chimes-2015.wav (0:02, 0.44 MB)
- mixkit-drone-terror-ambience-2749.wav (1:29, 22.7 MB)

## Trimmed OGGs in res://assets/sounds/ (ffmpeg, libvorbis -q:a 4)

Loops got 2 s fade in/out for a seamless loop; footsteps 0.3 s fades
(short, so steps are not smeared); one-shots untrimmed, no fade, no loop.
Total: 2.5 MB (budget was ~5 MB). No raw WAVs shipped.

| File | Source trim | Length | Size |
|---|---|---|---|
| ambient_birds.ogg | birds 30–45 s | 15.0 s | 219 KB |
| ambient_wind.ogg | wind 10–25 s | 15.0 s | 136 KB |
| ambient_river.ogg | river 20–35 s | 15.0 s | 212 KB |
| ambient_city.ogg | city 5–20 s | 15.0 s | 210 KB |
| ambient_crickets.ogg | crickets 10–25 s | 15.0 s | 225 KB |
| ambient_forest.ogg | forest 20–35 s | 15.0 s | 229 KB |
| ambient_waves_calm.ogg | calm waves 10–25 s | 15.0 s | 208 KB |
| ambient_waves_rough.ogg | rough waves 10–25 s | 15.0 s | 220 KB |
| ambient_drone_night.ogg | drone 10–25 s | 15.0 s | 129 KB |
| footsteps_grass.ogg | grass steps 2–10 s | 8.0 s | 129 KB |
| footsteps_road.ogg | road steps 2–10 s | 8.0 s | 126 KB |
| ui_click.ogg | click, full | 1.1 s | 16 KB |
| mission_complete.ogg | chimes, full | 2.6 s | 41 KB |
| music_serene_view.ogg | Serene View MP3 10–40 s | 30.0 s | 397 KB |

Birds/crickets/wind were re-trimmed from the round-2 session (same Mixkit
recordings as round 1, same trim windows); river/city/forest/music are
unchanged from round 1. Sources: round 1 sess-3236821621, round 2
sess-3765608656, music sess-178428323 (`mixkit-serene-view-443.mp3`).

## Zone → track mapping (SoundSystem.tracks_for_zone, day / night)

| Zone | Day primary + layer | Night primary + layer |
|---|---|---|
| City | city traffic | city traffic |
| Village | forest + birds | crickets |
| Jungle | forest + birds | forest + crickets |
| Mountain | wind | wind |
| Coast | calm waves | calm waves |
| Sea | rough waves | rough waves |
| Meadow | birds + forest | crickets + forest |

Crossfade 2.5 s (sine ease) between two ambient players on zone change.
Music: Serene View loop, -18 dB, mute/volume persisted to
`user://sound_settings.cfg` (`set_music_muted`, `set_music_volume`,
`set_ambient_volume`). Ducking: `duck_brief()` drops ambient+music
-10 dB for 1.2 s. The call site in missions.gd is NOT wired yet
(missions.gd is owned by another worker) — one line,
`Main.sound.duck_brief()`, at mission-complete; the probe calls it
directly and verifies the drop (-12.0 → -22.0 dB) and release.

Night: `set_night(bool)` is the hook Update 2's day/night cycle will
call. BUG FOUND + FIXED in round 2: the first probe's night test failed
because Main's per-frame `update_zone(zone, false)` clobbered the night
flag on the next frame. The night flag is now stored state in
SoundSystem; only `set_night()` changes it.

## Action → sound mapping

| Action | Sound | Status |
|---|---|---|
| Walk on grass | footsteps_grass.ogg loop, -16 dB, volume follows `player.speed_now` | WIRED (Main._process) |
| Walk on road/street | footsteps_road.ogg loop, -16 dB | WIRED (Main._process) |
| UI button press | ui_click.ogg one-shot via `SoundSystem.play_click()` | API READY — button call sites NOT wired (hud.gd/home.gd owned by other workers; each button needs one `Main.sound.play_click()` line) |
| Mission complete | mission_complete.ogg (real Mixkit chimes) | WIRED in mission_effects.gd (falls back to tone if file missing) |
| Mission accept / progress | synthesised sine tones | STILL SYNTHESISED (see below) |
| Night danger | ambient_drone_night.ogg trimmed + stored | NOT WIRED — Update 2 work; verified no zone maps to it |

Footstep surface is a HEURISTIC, not a real surface query (the player
has no road query): City/Village zones count as road, everything else
as grass. City grass and meadow roads will sound wrong — documented,
not hidden. Footsteps fade to -80 dB when still or paused.

## Still synthesised (do NOT claim these are recordings)

- Mission accept + progress chimes (`mission_effects.gd` `_tone()`:
  sine PCM, 880/1318 Hz and 660 Hz). No real recording on disk for them.
- NOTHING else is synthesised in the sound system.

## Missing sounds (exact list — needs a browser download)

- Tyre screech — NOT available free on Mixkit; stays missing. Do not
  claim it exists. (Needed for Update 4 cars / drift.)
- Mission accept + progress chimes — no real recording yet (could reuse
  a short chime file, but none was supplied; do not fake one).
- Nothing else is missing from the Update 1 sound brief: footsteps,
  UI click, mission-complete chime and ocean waves are all CLOSED.

## Unused but present

- `ambient_river.ogg` — loaded, but no zone maps to it (no zone means
  "on the river"). Kept for a future river-proximity layer.
- `ambient_drone_night.ogg` — loaded, stored for Update 2 night danger.
- Car sounds in sess-3765608656 (fast-car-drive-by, cars-starting,
  car-engine-start, ATV engine hum, 3 horns) and in sess-178428323
  (classic horn, ATV engine, gearshift) — Update 4, untouched here.

## Verification (headless Godot 4.7.2, tests/sound_probe_v090.log)

Probe: `tests/sound_probe_v090.gd` — boots main.tscn, builds the world
on Low, teleports to City/Jungle/Coast/Mountain/Meadow/Village,
checks zone label + primary track + player actually playing +
crossfade finished; night toggle in jungle; duck drop/release;
footsteps grass/road/still; UI click count; complete-chime stream type.

Final run: **PASS 69 / FAIL 0** (see `tests/sound_probe_v090.log`,
`DONE pass=69 fail=0`, console `PROBE_EXIT=0`). Excerpts:

- `SOUND: ready tracks=["birds", "wind", "river", "city", "crickets",
  "forest", "waves_calm", "waves_rough", "music", "footsteps_grass",
  "footsteps_road", "click", "mission_complete", "drone"] missing=[]`
- City → `primary='city' playing=true vol=-12.0 dB`, Jungle →
  `primary='forest' ... layer='birds' layer_playing=true`, Coast →
  `primary='waves_calm'`, Mountain → `primary='wind'`, Meadow →
  `primary='birds' layer='forest'`, Village → `primary='forest'
  layer='birds'`; every crossfade finished (`crossfading=false`).
- Sea mapping checked statically: `["waves_rough", ""]`.
- Night jungle: `layer='crickets'`; back to day: `layer='birds'`.
- Duck: `-12.0 -> -22.0 dB`, restored to `-12.0 dB`.
- Footsteps: grass run `grass=-16.0 road=-80.0 dB`, road run
  `grass=-80.0 road=-16.0 dB`, still `grass=-80.0 road=-80.0 dB`.
- Click: `clicks=1`. Chime: `stream=(res://assets/sounds/
  mission_complete.ogg):<AudioStreamOggVorbis…>`, `playing=true`;
  accept/progress confirmed `AudioStreamWAV` (synthesised).

First full run (round 2) was 68/69: one timing flake — the Mountain
crossfade was caught mid-flight at -69 dB after the fixed 6 s wall
wait (VM load + chunk streaming after teleport). The fade itself is
fine (it completed before the Meadow check); the probe now waits for
the fade to finish with a 15 s cap instead of a fixed wait, and the
re-run is 69/69.

Pre-existing, NOT mine: exactly 1 `SCRIPT ERROR` in the probe console,
`FullscreenMap._apply_transform (scripts/fullscreen_map.gd:217)` —
invalid `scale` assignment on Nil during HUD build. That file belongs
to another Update 1 worker; I did not touch it. No script errors from
sound.gd, main.gd or mission_effects.gd. (The `PagedAllocator` /
leaked-buffer lines at exit are known Godot headless-GL shutdown noise.)

## Known limits / honest notes

- Sound cannot be heard on this VM — loop seamlessness, volumes and
  the real feel of the waves/footsteps/chime must be checked on the
  phone. The 2 s fades make the loops *likely* seamless; a click or
  thump at the loop point can only be caught by listening.
- Footstep surface is the City/Village heuristic above, not ground truth.
- UI click is API-only until HUD/Home button handlers call
  `play_click()` (other workers' files).
- Ducking call site in missions.gd is still pending (one line).
- Music is a 30 s excerpt of Serene View looped, not the full 1:53 track.
