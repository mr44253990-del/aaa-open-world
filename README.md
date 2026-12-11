# RAKIB OPEN WORLD — AAA open-world first-person Android game

**Godot 4.7.2 • Forward+ • Jolt Physics (built-in) • Terrain3D v1.0.2**

First-person open world for Android: **8000 m x 8000 m map** ("8K map" = 8000
metres — NOT 8000 km; one Terrain3D heightfield maxes at 65.5 km and no phone
could run an 8000 km map). 5 zones, 300 missions, 4 drivable cars, day/night,
living NPCs, fishing / bazaar / playground / viewpoint activities.

## Map — 5 zones
| Zone | Where | Terrain |
|---|---|---|
| City | centre-south, flat ~12 m | Asphalt streets, skyline, apartments, shops, school, mosque, fountain plaza |
| Village | east, rolling | Village buildings, autumn houses, hay bales in fields |
| Jungle | north-west, hills | Dense pines + trees, lake |
| Mountain | far north, up to 620 m | Snow above 400 m, cliffs, caves, waterfall, climbable trail to the summit |
| Coast / Sea | south-west + south edge | Beach, dock + rowboat, boats, lighthouse, palms; sea level 0 |

River winds north→south west of the city into the sea; a bridge crosses it at z=1200.

## Gameplay
- **300 missions** (6 original + 94 generated + 200 new: night, beach, 3-stop chains, help, collect), Bengali + English, gold rewards, sequential unlock, mission board.
- **4 drivable cars** — V12 Goblin, Ferrari Roma, Porsche 911, Off-Road Jeep. Walk up → GET IN → drive (D/R/N gears, 4 cameras incl. interior, per-car engine sounds + horns).
- **Living world** — 20-min day/night cycle, night stalkers, flashlight, NPC daily life (home at night, shop OPEN/CLOSED), beach people, drifting clouds, real water shader.
- **Activities** — fishing (pier), bazaar (3 stalls), playground (swing + football), viewpoint (summit photo).
- **Home screen** — fullscreen picture-buttons (PLAY / SETTINGS / GARAGE / MISSIONS), animated loading screen with staged loading (terrain → zones → NPCs → cars → sounds, with progress text).
- **Graphics** — Low / Med / High / Ultra + resolution slider 0.5–1.0 + FPS Booster + dynamic resolution + texture quality. UI always renders at native resolution.

## Controls
- **PC:** WASD move, mouse look, Shift sprint, Space jump, E talk, F flashlight, Esc pause.
- **Android:** left virtual joystick, right-side drag to look, JUMP / SPRINT / INTERACT buttons, pause button, GET IN button near cars.
- HUD: health, stamina, compass, round minimap + fullscreen map (1×–8× zoom, route line), zone name, FPS + quality toggle.
- Save: `user://save.cfg` — Continue on the home screen.

## Tech
- Terrain: Terrain3D 1.0.2, 4x4 regions of 1024 verts @ 2.0 m spacing.
- Physics: Jolt (built-in since Godot 4.4) — no extension installed.
- Streaming: walk-forward chunk streaming (NPCs + sounds streamed too; boot loads 5 tracks, not 15).
- Props: verified Sketchfab GLBs (all CC Attribution / Free Standard, see CREDITS.md), merged once at load into per-material meshes.
- Audio: 22 real OGG loops (2.6 MB), no WAVs shipped.

## Open in Godot
Requires **Godot 4.7.2** (stable). Open `project.godot` in the editor; first import
rebuilds the class cache and imports the GLBs (a few minutes on a slow machine).

## Build the APK
Every push to `main` builds a signed release APK automatically via
`.github/workflows/build-apk.yml` (Godot 4.7.2 + Android export templates,
JDK 17, release keystore from repository secrets). The APK is uploaded as a
workflow artifact and attached to the `v1.0.0` GitHub Release.

Local export (needs Godot 4.7.2 + export templates + Android SDK):
```sh
godot --headless --import --path .
godot --headless --export-release "Android" exports/android/rakib-open-world.apk
```
Package: `com.rakibfriendgroup.openworld` • arm64-v8a • signed release.

## Status (v1.0.0 round, in progress)
- v0.9.0 final: cars integrated, 109/0 car tests, final E2E 95+101 PASS, look ~17% (honest vs photo references — low-poly stylised, not photoreal).
- v1.0.0 Update 1 (compression): zip 655 → ~642 MB; Update 2: fresh reimport + fullscreen home + 4 activities, distribution zip **357 MB** (−48%).
- See `TEST_REPORT.md` for the full verified report.
- NOT yet tested on a real phone (phone FPS / touch / sound / load time unmeasured — test on the Infinix HOT 40 with FPS Booster ON + Low first).
