# v0.9.0 Update 2 — LIVING WORLD phase notes (Worker 4)

Realistic water, beach life, day/night cycle + night danger, NPC daily
life, realistic clouds + cinematic light. No zip, no video in this
round (coordinator's job). VM runs at ~1 fps (llvmpipe); never report
VM fps as phone fps. Sound cannot be HEARD on this VM (no audio
output) — verification is by logs + file checks, not listening.

## Files changed (only these)

- `scripts/water.gd` (NEW) — `WaterFX`: procedural cloud + moon
  textures (generated at runtime, no downloads) and
  `apply_light()` pushing time-of-day light into the water shader.
- `scripts/day_night.gd` (NEW) — `DayNight`: 24 h cycle (20 real
  minutes), sun/moon light, sky + fog colours, water light, cloud
  tint + drift, moon billboard, night-danger scheduling.
- `scripts/world.gd` — ONLY `_build_sky_water` (surgical edit):
  18 drifting billboard clouds + moon billboard at the end of the
  function. No other world.gd function touched (`_build_terrain`
  belongs to another worker).
- `shaders/water.gdshader` — one added block: second TIME-scrolling
  normal-detail layer. Everything else untouched.
- `scripts/npcs.gd` — beach life (BEACH_DEFS, volleyball court,
  `_spawn_beach`, `_update_beach`), daily life (`set_time_of_day`,
  home-walking, Karim shop sign, night pedestrians), night stalkers
  (`spawn/clear_night_stalkers`, `_update_stalkers`). Named quest
  NPC defs, pedestrian spawn/respawn logic and `_load_model`/`_fit`
  untouched.
- `scripts/sound.gd` — wave proximity attenuation
  (`update_water_proximity`, `waves_attenuation_db`) and night-danger
  drone layer (`set_danger`, drone player). Zone mapping, crossfade,
  footsteps, ducking untouched.
- `scripts/player.gd` — flashlight: SpotLight3D on the head, F key
  toggle, `toggle_flashlight()` / `set_flashlight()` API.
- `scripts/main.gd` — creates the DayNight node, wires it after the
  world build, feeds wave proximity ~once per second
  (`_distance_to_water`, 8 directions x 20 m steps).
- `assets/npcs/` — 6 beach GLBs copied in (14.6 MB, see CREDITS.md).
  NO car files copied (cars are Update 4, held).
- `CREDITS.md` — beach-people table (author "not in file", see below).
- `tests/probe_living_world.gd` / `.tscn` / `.log` — probe + run log.
- Did NOT touch: TEST_REPORT.md, missions*, hud.gd, home.gd,
  touch_controls.gd, vegetation.gd, props.gd, streaming.gd,
  zone_logic.gd, save_system.gd, fullscreen_map.gd, mission_board.gd,
  mission_effects.gd, beauty.gd, project.godot, go-dot-game,
  aaa-car-sim.

## 1. Realistic water — research summary

Options considered (Godot 4 water tutorials / godotshaders.com
stylised-water write-ups / Godot docs on spatial shaders):
- Planar reflection (a second render of the scene mirrored under
  the water plane) or screen-space reflections: true reflections,
  but a second full scene render per frame. On a 16 km plane on
  Low + a phone GPU that is not affordable — rejected.
- Normal-mapped scrolling water (a normal texture scrolled in two
  directions, fresnel sky mix, sun specular): the standard cheap
  approach, and the one the project already had in
  `shaders/water.gdshader` (per-pixel analytic wave normals +
  fresnel sky reflection + sun glint + baked shore-foam mask).
- What this round added: (a) a second detail-normal layer whose UVs
  scroll with TIME, so the surface never reads as a static pattern
  when the player stands still; (b) time-of-day light pushed into
  the shader every frame by DayNight (sky_reflect_color follows the
  sky horizon, sun_glint_color follows the sun/moon colour, sun_dir
  follows the real light direction). The river/sea/lake still share
  the one plane at y=0 — no geometry change.
- Honest limit: the "reflection" is still a fresnel sky-colour mix,
  not a true reflection of trees/buildings. That is the documented
  cheap approach; true reflections need the planar pass above.

## 2. Beach life

6 real Sketchfab GLBs from `~/workspace/browser_downloads/
sess-3765608656/` (car files in the same session NOT copied):
woman_walking (Maya, walks), male_character_ps1 (Arman, walks),
low_poly_african_girl (Nusrat, walks), child_base_model (Tanvir,
runs), man_sitting (Kalam, sits facing the sea), volleyball_player
(×2 players + net + bouncing ball). All spawn on sand (probe: min
y = 0.60 m — one person stands at the water's edge, ankle-deep;
acceptable, it is the shoreline). Walkers loop the sand, the boy
runs a smaller loop, the sitter bobs facing the sea, the ball arcs
between the two players (probe: moved 2.55 m in 3 s). The beach
empties at night (people "go home"). Author/licence: GLB metadata
carries no copyright field (only the Sketchfab exporter version),
so CREDITS.md records "not in file" + CC Attribution, same honest
convention as the Palworld round. Update the table if author names
are found on the Sketchfab model pages later.
Caveat: man_sitting is 33.9k tris / 7.0 MB (heaviest beach model,
1 instance); woman_walking 14.8k tris. Total beach cost 14.6 MB.

## 3. Day/night cycle

`DayNight` (20 real minutes per 24 h game day, starts 10:00).
Keyframed light: night (moon, dim blue 0.18), dawn/dusk (golden
orange), noon (existing blue sky, sun 1.45). Drives the single
DirectionalLight as sun by day / moon by night, sky + ground +
fog colours, ambient energy, water uniforms, cloud tint (white →
golden at dusk → dark slate at night) and the moon billboard
(visible at night only, positioned high opposite the sun).
Night danger: 30–120 s after nightfall (random, once per night) 3
dark stalkers with glowing red eyes spawn 60–90 m from the player
and approach at 2.3 m/s; they circle at ~7 m; if one reaches 4 m
it attacks (player −10 health, stalker knocked back to 16 m). The
real `ambient_drone_night.ogg` fades in (−14 dB) while danger is
active and a red banner warns the player. Stalkers vanish at dawn.
Flashlight (F key, or `toggle_flashlight()` for a future touch
button): SpotLight3D, 30 m range, 35° cone, warm, no shadows
(cheap on Low). A lit stalker within 45 m flees until 70 m away.
Probe found the first flee design broken (a plain radius check
made the stalker hover exactly on the 22 m boundary instead of
retreating); fixed with a latched fleeing state (flee to 70 m).

## 4. NPC daily life

- Day: pedestrians walk the city (14/20 default), beach people
  out, Karim's shop sign reads OPEN.
- Night: named NPCs with homes (Amina, Sakib, Jamal, Tenzing,
  Rafi, Dadi) walk home at dusk and back at dawn; pedestrians thin
  to 3 night walkers; the beach empties; Karim's sign reads CLOSED.
- Quest safety: Karim, Arif and Rahim stay at their posts 24 h so
  missions always work (Karim's sign flips but he stays — the
  trade-off is documented, not hidden). Rafiq keeps fishing at the
  coast at night, so someone is always doing something, plus the
  3 night walkers and the stalkers.
- Someone is always doing some activity somewhere: day = walkers /
  beach / volleyball / fishermen; night = night walkers + Rafiq
  fishing + stalkers.

## 5. Clouds + cinematic light

ProceduralSkyMaterial has no clouds and a raymarched sky shader is
too heavy for Low, so: 18 large soft billboard clouds (one shared
procedural texture, one shared unshaded material), drifting 6 m/s
with the wind, tinted by time of day. Cinematic light = the
day/night keyframes above (sun/moon colour + intensity, sky/fog,
water glint all follow the hour).

## 6. Sound wiring

- Waves: Main samples the distance to the nearest water (~1/s)
  and SoundSystem attenuates the Coast/Sea waves primary with it:
  full volume within 50 m, −45 dB at 350 m+. Probe: at the beach
  dist 60 m / att −1.5 dB with primary `waves_calm`; in the city
  dist 400 m / att −45 dB. The attenuation applies ONLY to the
  waves primaries (a first version applied it to every zone track —
  caught in review before running, fixed).
- Night drone: dedicated looping player for the real
  `ambient_drone_night.ogg`, silent at −80 dB until a danger event
  fades it to −14 dB. Probe: drone −14.0 dB during danger.
- No new sound files: all loops were already in `assets/sounds/`.

## Verification — tests/probe_living_world.log

Headless run with the lock protocol, Low quality, full world build
(82 s). Final run: **61 PASS / 0 FAIL** (`LIVING-PROBE: DONE
pass=61 fail=0`). Key evidence: beach 7 spawned on land with all
4 behaviours; ball moves; clouds 18 + drift (x 2178.6 → 2196.6);
noon sun 1.45 / blue sky vs midnight 0.18 / dark sky; water glint
changes day→night; 20:00 night → beach hidden, 3 night walkers,
sign CLOSED, Amina leaves post; stalkers 3 spawn, approach
59.9 → 48.5 m (light off), flee with light on, drone −14 dB;
flashlight toggle 0 ↔ 3.0 energy; waves beach 60 m / −1.5 dB vs
city 400 m / −45 dB; dawn clears stalkers/danger, beach + OPEN
sign + moon hidden again. Earlier runs caught 2 real bugs, both
fixed and re-probed: (1) `_waves_att_db()` called but the function
was named `waves_attenuation_db()` (compile error); (2) stalker
flee hovered on the radius boundary (see §3). The only log noise
is pre-existing Terrain3D texture warnings + engine object-leak
notes at headless exit (not from this round).

## Open issues / not done

- Flashlight has NO touch button yet: the API
  (`player.toggle_flashlight()`) is ready, but `touch_controls.gd`
  is owned by another worker — that worker (or Update 3) needs to
  wire a button. Keyboard F works now.
- Time of day is NOT saved: `save_system.gd` is owned by another
  worker, so quitting and resuming restarts at 10:00. DayNight
  exposes `set_time()` / `hour()` for the save worker.
- `man_sitting` is a seated pose scaled to 1.8 m tall — he reads
  large for a seated man; his 1 animation was not verified
  playing (the NPC pose pass only plays the first animation if an
  AnimationPlayer exists; no error, just unverified).
- One beach person stands at y = 0.60 m (water's edge). On sand,
  but the lowest of the group — if the verifier's beach shot shows
  feet in water, nudge that start point inland.
- Water reflection is still fresnel fake, not true reflection
  (see §1). Clouds are billboards, not volumetric — they read well
  at 1920×1080 but will look flat from directly underneath.
- Night danger has no HUD health-bar feedback beyond the banner
  (hud.gd owned by another worker); the attack only logs + drops
  `player.health`. The verifier should check the banner shows.
- Phone FPS / touch / sound unmeasured (VM only, as always).
