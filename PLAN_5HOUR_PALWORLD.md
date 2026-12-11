# 5-Hour Palworld Round — Plan (v0.6.0)

User instruction (2026-12-09 21:00 Dhaka): after v0.5.0 finishes, take a **5-hour continuous job**. Do NOT finish before 5 hours of real work. Give updates as needed. Target: **Palworld-like graphics**.

## Scope
1. **Palworld-like graphics** — soft stylised-realistic look: lush saturated greens, big leafy trees, dense grass + clustered wildflowers, varied houses, warm sun, soft shadows, distance fog. Judge against the 4 photorealistic references in `references/` AND Palworld's look (dense, alive, colourful — not flat, not cartoon-cones).
2. **Assets (cloud browser downloads, Sketchfab, free CC-BY / Free Standard, GLB, <50k tris)** — grass, flowers, many tree types, many house types. Download batch started 2026-12-09 21:00 (before the round, so files are ready). Verify every file on disk (valid glTF, size, tris); record author + licence in CREDITS.md. No duplicates.
3. **World density** — grass + flowers everywhere except roads/buildings/water; many more trees (jungle canopy, mountain forest, city street trees, village groves); many house types across city + village; props (fences, lamps, benches, carts, stalls, bridges, rocks).
4. **Mission effects** — particle/sound/visual feedback on mission accept, progress, complete (sparkle burst, floating text, beacon pulse, HUD animation, reward toast). All 6 missions.
5. **Map update + UI** — minimap shows real roofs/roads/trees (not blocks); updated HUD (modern, clean); loading screen refresh; zone labels; objective marker + distance always correct.
6. **Game engine / streaming for low-end phones** — chunk streaming that actually loads/unloads by distance, quality scaling (Low/Med/High) that changes prop counts + shadows + resolution, FPS Booster, dynamic resolution; target: playable on Infinix HOT 40 (Low + Booster ON). Measure tris/draw calls per quality; report them.
7. **More modern / more future** — day/night cycle polish, weather hints (clouds, wind on grass/trees), water reflections, birds/ambient life where cheap.

## Rules
- Work in `~/workspace/aaa-open-world/` ONLY. Never touch `~/workspace/go-dot-game/`.
- Iterate: build → screenshot → compare vs references → fix → rebuild. Do NOT declare done early; keep improving for the full 5 hours.
- Verify with your own eyes: every key screenshot viewed + honestly scored vs references (user's standard: overall LOOK, not feature checklist).
- Missions 2-6 E2E in ONE uninterrupted run, log inside project (`tests/e2e_v060.log`), quote only that run.
- 0 script errors. Append to TEST_REPORT.md (never overwrite). Rebuild zip at `~/workspace/aaa-open-world-project.zip`, report MEASURED size + file count.
- Honest limits: VM fps ~1 (not phone fps), no APK (no export templates on VM), phone FPS/touch/sound unmeasured — user tests on Infinix HOT 40.
- Send progress updates to the main agent as milestones complete (downloads integrated, density pass, effects, UI, streaming, final verification) — do not go silent for hours.
