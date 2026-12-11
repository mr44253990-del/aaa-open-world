# v0.9.0 Update 2 — Worker 2 phase notes: 200 new missions + mission sound wiring

## Scope
- 200 NEW missions (total 300 = 6 original + 94 generated + 200 new)
- Wire `duck_brief()` (existed, never called)
- Replace synthesised mission accept/progress chimes with the REAL
  `mission_complete.ogg` recording
- Mission board correct at 300 missions; save/load restores progress
  incl. mid-mission state

## New templates (scripts/missions_data.gd, `build_new()`, idx 100–299)
| template | mechanic (reuses existing runtime) | count | reward | zones |
|---|---|---|---|---|
| night | reach a landmark (night flavour text, no time gate — see open issues) | 1 | 20 gold | all 5 (8 each) |
| beach | collect 4 shells (orb set, Coast landmarks) | 4 | 35 gold | Coast only (40) |
| chain | deliver chain, 3 NPC stops across 3 zones | 3 | 60 gold | start zone cycles all 5 |
| help2 | talk to NPC, then 2 landmarks | 3 | 45 gold | all 5 (8 each) |
| collect2 | collect 5 zone items (5 orbs) | 5 | 40 gold | all 5 (8 each) |

- Deterministic: index math only, no `randf`. Rebuild-and-compare check
  in the probe.
- `COLLECT_OFFSETS` extended 3 → 5 (old collect missions still use the
  first 3; beach uses 4, collect2 uses 5).
- `TYPE_COLORS` / `TYPE_LABELS` extended for all 5 new types.
- Per-zone totals for the 200 new: City 32, Village 32, Jungle 32,
  Mountain 32, Coast 72 (32 + 40 beach).

## Runtime (scripts/missions.gd — engine NOT rewritten)
- `GEN_DEFS` (94) + `NEW_DEFS` (200) appended after the 6 originals;
  `ALL_DEFS` = 300. Original DEFS untouched.
- New state: `gen_c_done` (help2 step 3), `chain_step` (0–2).
- `current_target_pos()` / `current_target_npc()`: night = reach,
  beach/collect2 = collect orb set, chain = current stop NPC,
  help2 = NPC → landmark 1 → landmark 2.
- `_process()`: collect branch covers beach/collect2; reach branch
  covers night; new `help2` branch (steps 2–3).
- `try_interact()`: chain 3-step flow; help/help2 share step 1.
- Hardcoded `100/100` and `(x/100)` strings replaced with dynamic
  `ALL_DEFS.size()` totals.
- Bonus fix in the same file: the generated-deliver toast said
  "Take it to Jamal in the Village" for EVERY deliver; it now uses
  the mission's actual `npc2`.

## Sound wiring (scripts/missions.gd only — sound.gd / mission_effects.gd NOT touched)
- `mission_complete.ogg` verified on disk: Ogg Vorbis, stereo,
  44100 Hz, 2.64 s, 41 KB — real Mixkit winning-chimes recording.
- `_wire_real_chime()`: builds a `MissionRealChime` AudioStreamPlayer
  with that OGG; plays it on accept (brief), every progress step,
  and complete. The synthesised accept/progress tones live in
  `mission_effects.gd` (`_tone()` sine waves) — that file is owned by
  another worker, so instead of editing it, missions.gd turns its
  `MissionChime` player down to −80 dB and plays the real recording
  itself. Visuals (bursts/rings/text) still fire from mission_effects;
  only the audio source changed. Clean follow-up for the effects
  owner: `_sounds["accept"]` / `["progress"]` in
  `mission_effects.gd:_build_sounds()` could load the same OGG, and
  then the −80 dB mute in `_wire_real_chime()` can be removed.
- `duck_brief()` is now called: in `_activate()` (new-mission brief),
  in `try_interact()` (dialogue opens), at every progress step, and
  in `_complete_active()`. The Sound node is found lazily via
  `get_tree().current_scene.get_node_or_null("Sound")` so `setup()`
  keeps its signature (world.gd calls it).
- NOTE: sound.gd has NO public method to play the mission_complete
  one-shot (only `play_click()`); that is why missions.gd carries its
  own player. If the sound owner adds e.g. `play_mission_chime()`,
  missions.gd could use it instead.

## Save/load (scripts/save_system.gd — new keys were needed)
- BUG FOUND: `missions.save_state()` returned gold, gen_a_done,
  gen_b_done, gen_collected, gen_taken — but `SaveSystem.save_game()`
  never wrote them to `user://save.cfg`, and `load_game()` never
  returned them. Gold and all mid-mission progress were lost on
  every save/load. Fixed: save_game + load_game now persist
  `gold, gen_a_done, gen_b_done, gen_c_done, chain_step,
  gen_collected, gen_taken`.
- `missions.gd load_state()`: progress restored for the new types
  (chain → chain_step, help2 → 3 flags, beach/collect2 → gen_collected);
  collectibles rebuilt for beach/collect2 with saved taken flags.

## Mission board (scripts/mission_board.gd)
- No structural change was needed: header count, current card, next 3
  and the DONE list are all driven by `mission_count()` /
  `mission_state()` (dynamic). New types render via the extended
  `TYPE_COLORS` / `TYPE_LABELS`.
- Verified at 300 scale by the probe: panel stays exactly 720×640
  with 299 missions done (scrollable DONE list, no growth/clipping),
  header shows `/300`, panel does not cover the minimap or the
  INTERACT/JUMP/SPRINT buttons.

## Validation
- Probe: `tests/mission_sample_v090.gd` + `tests/mission_sample_v090.tscn`
  (modelled on the v0.7.0 runner), Medium quality, one uninterrupted run.
- Log: `tests/e2e_v090_missions.log` — quote ONLY that run.
- Run 1 (2026-12-10 ~15:58 Dhaka): **73 PASS / 1 FAIL**, GODOT_EXIT=0.
  All 300-def validation (bad=0, all 5 zones, all 11 templates, 40 per
  new template, deterministic rebuild), real-chime wiring (OGG stream,
  synth silenced −80 dB, chime plays), original 6 E2E, generated
  sequence 6–15, one jump-play per new template (night Mountain,
  beach Coast, chain City, help2 Village, collect2 Jungle), SaveSystem
  round-trip incl. mid-chain + mid-collect2 saves, board 720×640 +
  299-done stress — ALL PASS. The 1 FAIL: `duck_brief()` never
  reached the Sound node — `_sound()` used
  `current_scene.get_node_or_null("Sound")`, which is null when Main
  is a child of a probe scene. Fixed: tree-wide
  `get_tree().root.find_child("Sound", true, false)`.
- Run 2 (2026-12-10 ~16:21 Dhaka, FINAL — quote this one):
  **74 PASS / 0 FAIL**, GODOT_EXIT=0, 0 script errors.
  `M090: SUMMARY pass= 74 fail= 0 gold= 570 active_idx= 106`.
  Duck check now PASS (duck=1.0, "SOUND: ducking −10.0 dB" printed
  112 times across the run). Everything else re-verified PASS.
  Note: screenshots were skipped in headless (no rendered image —
  `_shot()` logs "shot skipped (headless, no image)" instead of
  erroring); the checks are log-based, not screenshot-based.

## Open issues
- Night missions have no time-of-day gate: they complete by walking
  to the landmark in daylight too. The day/night state lives with
  another Update 2 worker; gating night missions to actual night
  would need that worker's API.
- The −80 dB mute of `MissionChime` in mission_effects.gd is a
  workaround inside missions.gd (see Sound wiring above); the clean
  fix belongs to the mission_effects owner.
- Phone FPS / touch / sound still unmeasured (VM fps ~1 is not phone
  fps); the real chime was verified by log + stream type, NOT by
  listening (no audio output on this VM).
- During this run, concurrent workers were mid-edit on world.gd /
  home.gd (transient parse errors: duplicate `_mk_button`,
  missing `_place_v090_trees()` / `_place_v090_roads()`); the probe
  had to wait for those files to settle before it could run.
