# RAKIB OPEN WORLD — screenshot + video runner (VM verification only)
# Loads main.tscn, screenshots the home screen, auto-plays, teleports the
# player through all 5 zones + aerial + top-down map, then records a short
# forward walk as frames for ffmpeg. Prints a RUN log for TEST_REPORT.md.
extends Node

const SHOTS := [
	["city_spawn", Vector3(0, 0, 1040), 0.0, -0.03],
	["field_meadow", Vector3(-1800, 0, 1800), -1.57, -0.04],
	["meadow_20m", Vector3(-1800, 0, 1800), -1.57, -0.35],
	["meadow_flowers", Vector3(-1790, 0, 1790), -1.57, -0.35],
	# v0.4c: (2660,560) looked across empty fields. From (2750,950)
	# yaw -2.44 faces SE toward the market/well village core (2920,1150).
	["village", Vector3(2750, 0, 950), -2.44, -0.04],
	# v0.5c: jungle shot is the jungle VILLAGE on its dirt path — stand
	# ON the path at (-2420,-1340) facing the huts at (-2200,-1080)
	# (yaw -2.44). The v0.5b (-2560,-1560) spot put the camera against
	# a steep jungle hillside that filled the frame.
	["jungle", Vector3(-2420, 0, -1340), -2.44, -0.08],
	["mountain", Vector3(500, 0, -3400), 3.14, -0.06],
	["mountain_alt", Vector3(1500, 0, -3000), 2.6, -0.08],
	# v0.5: mountain_vista moved to (1200,-3150) +25 m, facing SOUTH down
	# the valley — the old (800,-2900) spot was wedged against a near
	# dark slope. The vista must OPEN: valley forest + ridges + sky.
	# v0.5c: vista shot is taken FROM the peak itself (500,-3380) +30 m,
	# looking south down the carved wedge — the (1200,-3150) spot in
	# v0.5b still saw un-carved ridge to its south and was wedged
	# against a steep slope. mission_peak uses the same viewpoint.
	["mountain_vista", Vector3(500, 0, -3380), 3.14, -0.15],
	["coast", Vector3(-1800, 0, 2800), 3.14, -0.02],
	["bridge", Vector3(-1650, 0, 1240), 1.57, -0.02],
	["village_market", Vector3(2858, 0, 1115), 3.14, -0.03],
	["aerial_city", Vector3(0, 400, 1200), 0.0, -0.7],
	["topdown_map", Vector3(0, 3800, 0), 0.0, -1.53],
	# v0.4: closer top-down over the city (1200 m up, ~1800 m across) —
	# at 3800 m a 20 m building is ~5 px and no roof can ever read.
	# This is the shot where roofs + roads must be identifiable.
	["topdown_city", Vector3(0, 1200, 1200), 0.0, -1.53],
	# v0.6.0 Phase 2: oblique 60 m over the town core (300,900) facing
	# east — the shot that judges the 30 m street-aligned rows + real
	# GLB houses + street trees (topdown is too far to judge rows).
	["city_core", Vector3(300, 0, 900), -1.57, -0.28],
	# v0.6.0 Phase 2b: diagnostic top-down at (-2450,-1300) — the
	# jungle shot shows a pale slab at bottom-right; this shot (25 m
	# up, straight down) identifies it: chunk boulder, autumn diorama
	# remnant, or something else.
	["jungle_slab", Vector3(-2450, 0, -1300), 0.0, -1.53],
	["herbs", Vector3(-2394, 0, -1394), 0.79, -0.05],
]

var main: Node
var world: World
var player: Player
var hud: HUD
var _logf: FileAccess # v0.4: E2E evidence lives IN the project (tests/e2e_v040.log), never only /tmp

# v0.4: every RUN line goes to stdout AND to tests/e2e_v040.log, so the
# E2E PASS/FAIL evidence survives a runtime restart (v0.3c lost its log).
# print-style multi-arg call: parts are joined with a space like print().
# v0.6.0 Phase 2: this round's log is e2e_v060_phase2.log (Phase 1's
# e2e_v060_phase1_full.log is kept as its own evidence).
func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v070.log", FileAccess.WRITE)
	_log("RUN: v0.7.0 FINAL runner started")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	DirAccess.make_dir_recursive_absolute("res://video/frames")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	# 1. Home screen (await the shot so it captures the MENU, not the load)
	await _shot("home")
	_log("RUN: home captured")
	# 2. Play (world build happens here; props merge takes a while)
	# v0.7.0 FINAL (run 2): build at MEDIUM quality, NOT High — run 1
	# at High OOM-killed (exit 137) at the herbs teleport: the v0.7.0
	# prop load does not fit the 8 GB VM at High density. Medium is
	# the proven survivable setting (mission_sample_runner, W2 runs
	# 1-2). Same runner, same missions, same shots. The High tour
	# shots from run 1 are preserved as screenshots/v070_high_*.png.
	# Booster OFF for the tour shots (Booster kills shadows + drops
	# the resolution scale on this 1 fps VM); the Low section below
	# turns it ON to prove Low + Booster. Home quality is set too so
	# Main does not detour after the build.
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("RUN: BUILD TIMEOUT after 300s")
			break
	_log("RUN: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	_log("RUN: terrain regions=", world.terrain_data.get_regions_active().size(),
		" range=", world.terrain_data.get_height_range())
	_log("RUN: chunks loaded=", world.streamer.loaded_count(),
		" props templates=", world.props.templates.size())
	_log("RUN: npcs=", world.npcs.npcs.size(), " missions active=", world.missions.current_def().get("title", "?"),
		" herbs=", world.missions._herbs.size())
	# Screenshots at Medium quality (see above — High OOM-kills this VM).
	world.apply_quality(1)
	hud._highlight_quality(1)
	# Force Android touch UI on for the screenshots
	hud.set_touch_ui(true)
	# Let the player settle on the ground
	await _wait_s(2.0)
	_log_player("spawn")
	# 3. Zone tour
	for s in SHOTS:
		var pos: Vector3 = s[1]
		pos.y = world.ground_height(pos.x, pos.z) + 2.0
		if s[0] == "meadow_20m":
			# v0.7.0: meadow from 20 m up — the wide meadow judge shot.
			pos.y = world.ground_height(pos.x, pos.z) + 20.0
		if s[0] == "meadow_flowers":
			# v0.3b: low close-up camera (1.2 m up, looking down) so the
			# new 0.55-0.8 m flowers can actually be seen and judged.
			pos.y = world.ground_height(pos.x, pos.z) + 1.2
		if s[0] == "mountain_alt":
			# vista shot: rise 40 m above the snow so peaks + valley read
			pos.y += 40.0
		if s[0] == "mountain_vista":
			# v0.5c: rise 30 m above the peak so the wedge valley reads
			pos.y += 30.0
		if s[0] == "jungle":
			# v0.5c: rise 4 m so the near jungle hillside drops out of
			# the frame and the village + path read
			pos.y += 4.0
		if s[0] == "mountain_vista":
			# v0.5: rise 25 m so the near slope drops out of the frame
			pos.y += 25.0
		if s[0] == "aerial_city":
			pos.y = world.ground_height(pos.x, pos.z) + 400.0
		elif s[0] == "city_core":
			# v0.6.0 Phase 2: 60 m above the town core, looking east
			# down the street rows (not a ground-level shot)
			pos.y = world.ground_height(pos.x, pos.z) + 60.0
		elif s[0] == "jungle_slab":
			# v0.6.0 Phase 2b: 25 m above the slab spot, straight down
			pos.y = world.ground_height(pos.x, pos.z) + 25.0
			world.world_env.environment.fog_enabled = false
		elif s[0] == "topdown_map":
			pos.y = 3800.0
			# fog tints the whole map brown at 3800 m — kill it for this shot
			world.world_env.environment.fog_enabled = false
			# diagnostic: hide the water plane to test whether the teal
			# patches on the top-down view are water showing through
			# terrain LOD gaps at 3800 m camera height
			var water := world.get_node_or_null("Water")
			if water != null:
				water.visible = false
		elif s[0] == "topdown_city":
			# v0.4: 1200 m over the city centre — roofs + roads readable
			pos.y = 1200.0
			world.world_env.environment.fog_enabled = false
			var water := world.get_node_or_null("Water")
			if water != null:
				water.visible = false
		player.spawn_at(pos, float(s[2]))
		player.pitch = float(s[3])
		player.head.rotation.x = player.pitch
		world.streamer.update_streaming()
		await _wait_s(1.5)
		await _shot(s[0])
		_log_player(s[0])
		if s[0] == "topdown_map" or s[0] == "topdown_city" or s[0] == "jungle_slab":
			world.world_env.environment.fog_enabled = true
			var water2 := world.get_node_or_null("Water")
			if water2 != null:
				water2.visible = true
	# 3b. NPC + dialogue shots (v0.2; v0.3: Rahim moved to (10,1020), 30 m
	# north of spawn — stand 4 m south of him, face north, talk).
	player.spawn_at(Vector3(10, world.ground_height(10, 1024) + 2.0, 1024), 0.0)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.5)
	world.missions.try_interact()
	await _wait_s(1.0)
	await _shot("npc_dialogue")
	_log_player("npc_dialogue")
	_log("RUN: dialogue open=", hud.is_dialogue_open(), " mission after talk: active=", world.missions.active_idx, " title=", world.missions.current_def().get("title", "?"))
	_log("RUN: E2E welcome ", "PASS" if world.missions.active_idx == 1 else "FAIL", " (active_idx=", world.missions.active_idx, ")")
	hud.hide_dialogue()
	# Villager Amina at the well: shows name label + quest mark state.
	player.spawn_at(Vector3(2876, world.ground_height(2876, 1176) + 2.0, 1176), -2.36)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.5)
	await _shot("npc_village")
	_log_player("npc_village")
	# 3c. Mission E2E (v0.3): play missions 2-6 end to end by teleporting
	# to each objective. Missions are sequential, so each step waits for
	# the previous one to complete (active_idx advances). Prints PASS/FAIL.
	# Delivery: Karim (300,1520) gives the parcel, Jamal (2700,500) takes it.
	_tp(Vector3(300, 0, 1516), 0.0)
	world.missions.try_interact()
	await _wait_s(1.0)
	_log("RUN: E2E delivery parcel=", world.missions.parcel, " progress=", world.missions.progress)
	hud.hide_dialogue()
	_tp(Vector3(2700, 0, 496), 0.0)
	world.missions.try_interact()
	await _wait_s(1.0)
	await _shot("mission_delivery")
	_log("RUN: E2E delivery ", "PASS" if world.missions.active_idx == 2 else "FAIL", " (active_idx=", world.missions.active_idx, ")")
	hud.hide_dialogue()
	# Herbs: teleport onto each placed herb (XZ < 3 m collects it).
	for h in world.missions._herbs:
		var hp: Vector3 = h["pos"]
		_tp(Vector3(hp.x, 0, hp.z), 0.0)
		await _wait_s(1.2)
	_log("RUN: E2E herbs collected=", world.missions.herbs_collected, "/5")
	await _shot("mission_herbs")
	_log("RUN: E2E herbs ", "PASS" if world.missions.active_idx == 3 else "FAIL", " (active_idx=", world.missions.active_idx, ")")
	# Peak: (500,-3400) — XZ check (3D to y=0 was impossible at 600 m up).
	# v0.4: TWO steps. First the VISTA shot from 40 m south of the peak
	# (500,-3360) — outside the 25 m radius, so the mission is still
	# "Mountain Peak" with Objective ~40 m. v0.3 shot AFTER completion,
	# so its label said "Lighthouse" with a 6736 m objective.
	# (500,-3360) is on the steep south shoulder (drop 241 m / 100 m).
	# v0.4g: facing NORTH (yaw 0) put the camera against the mountain's
	# shadowed north face — a nearly BLACK frame (the sun is SW).
	# Face SOUTH (yaw 3.14, pitch -0.18) down the lit valley: foreground
	# boulders, the pine-forested slopes below, distant peaks + sky.
	# v0.5: rise 25 m above the shoulder so the near slope drops out of
	# the frame and the vista OPENS south down the valley (the v0.4 shot
	# was wedged between two brown slopes). Pitch -0.20 looks down the
	# valley over the foreground boulders.
	_tp(Vector3(500, 0, -3360), 3.14)
	player.global_position = player.global_position + Vector3(0, 25, 0)
	player.pitch = -0.20
	player.head.rotation.x = player.pitch
	# v0.4 REALISM: 0.8 s was too short at 1 fps — the HUD distance
	# (updated 2x/sec) was still stale from the herbs area and read
	# 3061 m in v0.4b. 2.0 s lets the HUD refresh to the true ~40 m.
	await _wait_s(2.0)
	await _shot("mission_peak")
	_log("RUN: E2E peak vista shot, mission=", world.missions.current_def().get("title", "?"), " active_idx=", world.missions.active_idx, " objective=", world.missions.current_target_pos(), " player=", str(player.global_position) + " dist_xz=" + str(int(Vector2(player.global_position.x - 500.0, player.global_position.z + 3400.0).length())))
	# Now step onto the peak itself to complete the mission.
	_tp(Vector3(500, 0, -3400), 3.14)
	await _wait_s(1.2)
	_log("RUN: E2E peak ", "PASS" if world.missions.active_idx == 4 else "FAIL", " (active_idx=", world.missions.active_idx, ")")
	# Lighthouse: (-1750,2950) on the beach.
	_tp(Vector3(-1750, 0, 2950), 0.0)
	await _wait_s(1.2)
	await _shot("mission_lighthouse")
	_log("RUN: E2E lighthouse ", "PASS" if world.missions.active_idx == 5 else "FAIL", " (active_idx=", world.missions.active_idx, ")")
	# Market: stall (2860,1140) then well (2900,1200).
	_tp(Vector3(2860, 0, 1140), 0.0)
	await _wait_s(1.2)
	# v0.3b: stand 6 m SOUTH of the well and face it — teleporting onto
	# (2900,1200) put the camera INSIDE the well GLB (black beams).
	_tp(Vector3(2900, 0, 1206), 0.0)
	await _wait_s(1.2)
	await _shot("mission_market")
	# v0.7.0: is_all_done() now means 100/100 — after the original 6 the
	# game must be on gen_06 (active_idx 6), NOT all done.
	_log("RUN: E2E market ", "PASS" if world.missions.active_idx == 6 else "FAIL", " (active_idx=", world.missions.active_idx, " all_done=", world.missions.is_all_done(), ")")
	_log("RUN: E2E original 6 done, now on gen_06: active_idx=", world.missions.active_idx, " id=", world.missions.current_def().get("id", "?"))
	# 3d. v0.7.0: play generated missions gen_06..gen_15 in sequence
	# (same template play as tests/mission_sample_runner.gd).
	await _play_generated_sequence()
	# 3d2. v0.7.0: mission board open over the live world + pedestrians
	# on a city street + pause panel over the live city (High, Booster OFF).
	world.missions.board.open_board()
	await _frames(3)
	await _shot("mission_board_open")
	_log("RUN: board open shot, active=", world.missions.active_idx, " gold=", world.missions.gold)
	world.missions.board.close_board()
	await _frames(2)
	await _shot_pedestrians()
	hud.set_pause_visible(true)
	await _frames(3)
	await _shot("pause_city")
	_log("RUN: pause panel shot over live city (High, Booster OFF)")
	hud.set_pause_visible(false)
	await _frames(2)
	# 3d. Vegetation density scaling check (v0.2): same chunk, Low vs High.
	var v_high := VegetationBuilder.build_chunk(4, 5, world.terrain_data, 1.0)
	var v_low := VegetationBuilder.build_chunk(4, 5, world.terrain_data, 0.35)
	_log("RUN: density check chunk(4,5) High verts=", v_high.mesh.get_faces().size() if v_high != null else 0,
		" Low verts=", v_low.mesh.get_faces().size() if v_low != null else 0)
	world.apply_quality(0)
	_log("RUN: after Low: density=", world.streamer.density_scale, " chunks=", world.streamer.loaded_count())
	world.apply_quality(1)
	_log("RUN: restored Medium: density=", world.streamer.density_scale, " chunks=", world.streamer.loaded_count())
	# 3e. v0.6.0 Phase 6: Low quality + FPS Booster ON proof shots.
	# The world must still look right on Low (the Infinix HOT 40
	# target): 3x3 chunks, 0.35 prop density, no shadows, 0.6 scale.
	world.apply_quality(0)
	world.set_fps_booster(true)
	hud._highlight_quality(0)
	_log("RUN: Low+Booster: density=", world.streamer.density_scale, " chunks=", world.streamer.loaded_count(), " booster_scale=", world.booster_scale)
	for s in [["low_city_spawn", Vector3(0, 0, 1040), 0.0, -0.03], ["low_field_meadow", Vector3(-1800, 0, 1800), -1.57, -0.04], ["low_jungle", Vector3(-2420, 0, -1340), -2.44, -0.08]]:
		var pos: Vector3 = s[1]
		pos.y = world.ground_height(pos.x, pos.z) + 2.0
		if s[0] == "low_jungle":
			pos.y += 4.0
		player.spawn_at(pos, float(s[2]))
		player.pitch = float(s[3])
		player.head.rotation.x = player.pitch
		world.streamer.update_streaming()
		await _wait_s(2.0)
		await _shot(s[0])
		_log_player(s[0])
		_log("RUN: Low shot ", s[0], " chunks=", world.streamer.loaded_count(),
			" draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	world.set_fps_booster(false)
	world.apply_quality(1)
	hud._highlight_quality(1)
	_log("RUN: restored Medium after Low shots: density=", world.streamer.density_scale, " chunks=", world.streamer.loaded_count())
	# 4. Short forward walk from a clear spot (NOT the plaza fountain)
	player.spawn_at(Vector3(0, world.ground_height(0, 1100) + 2.0, 1100), 0.0)
	player.pitch = -0.03
	player.head.rotation.x = player.pitch
	player.controls_enabled = true
	player.touch_move = Vector2(0, 1)
	world.streamer.update_streaming()
	await _wait_s(1.0)
	var frames := 0
	var walk_t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - walk_t0 < 40000:
		await _shot("frames/f%03d" % frames, "res://video")
		frames += 1
		await _wait_s(0.6)
	player.touch_move = Vector2.ZERO
	_log("RUN: walk frames=", frames, " distance walked, player at ", player.global_position)
	# v0.7.0 FINAL: keep v070_final_ copies of every shot (the base
	# names are overwritten by later runs; the final copies are the
	# evidence for the TEST_REPORT v0.7.0 final section).
	var phase6 := ["home", "city_spawn", "field_meadow", "meadow_20m", "meadow_flowers", "village", "jungle", "mountain", "mountain_alt", "mountain_vista", "coast", "bridge", "village_market", "aerial_city", "topdown_city", "city_core", "jungle_slab", "herbs", "topdown_map", "npc_dialogue", "npc_village", "mission_delivery", "mission_herbs", "mission_peak", "mission_lighthouse", "mission_market", "mission_board_open", "pedestrians", "pause_city", "low_city_spawn", "low_field_meadow", "low_jungle"]
	for n in phase6:
		var src := FileAccess.open("res://screenshots/%s.png" % n, FileAccess.READ)
		if src == null:
			_log("RUN: v070_final copy MISSING src ", n)
			continue
		var data := src.get_buffer(src.get_length())
		src.close()
		var dst := FileAccess.open("res://screenshots/v070_final_%s.png" % n, FileAccess.WRITE)
		if dst == null:
			_log("RUN: v070_final copy FAILED dst ", n)
			continue
		dst.store_buffer(data)
		dst.close()
	_log("RUN: v070_final copies done")
	_log("RUN: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

# v0.7.0: play whatever generated mission is currently active, by its
# template (same logic as tests/mission_sample_runner.gd). Returns true
# if that mission completed.
func _npc_pos(npc_name: String) -> Vector3:
	var n := world.missions.npcs.npc_by_name(npc_name)
	if n.is_empty():
		return Vector3.ZERO
	return Vector3(n["pos"])

func _play_current() -> bool:
	var m := world.missions
	var start := m.active_idx
	var d := m.current_def()
	if d.is_empty():
		return false
	var t := String(d["type"])
	match t:
		"talk":
			await _tp(_npc_pos(String(d["npc"])) + Vector3(2, 0, 0), 0.0)
			m.try_interact()
			await _frames(2)
			hud.hide_dialogue()
		"deliver":
			await _tp(_npc_pos(String(d["npc"])) + Vector3(2, 0, 0), 0.0)
			m.try_interact()
			await _frames(2)
			hud.hide_dialogue()
			await _tp(_npc_pos(String(d["npc2"])) + Vector3(2, 0, 0), 0.0)
			m.try_interact()
			await _frames(2)
			hud.hide_dialogue()
		"collect":
			for h in m._gen_collect.duplicate():
				if bool(h["taken"]):
					continue
				await _tp(Vector3(h["pos"]), 0.0)
				await _frames(2)
		"reach":
			await _tp(Vector3(d["pos"]), 0.0)
			await _frames(2)
		"visit2":
			await _tp(Vector3(d["pos"]), 0.0)
			await _frames(2)
			await _tp(Vector3(d["pos2"]), 0.0)
			await _frames(2)
		"help":
			await _tp(_npc_pos(String(d["npc"])) + Vector3(2, 0, 0), 0.0)
			m.try_interact()
			await _frames(2)
			hud.hide_dialogue()
			await _tp(Vector3(d["pos"]), 0.0)
			await _frames(2)
	return bool(m.completed[start])

func _play_generated_sequence() -> void:
	var m := world.missions
	var passed := 0
	for i in range(6, 16):
		var d: Dictionary = m.ALL_DEFS[i]
		var ok := await _play_current()
		_log("RUN: E2E gen_%02d %s (%s, %s) " % [i, String(d["title"]), String(d["type"]), String(d["zone"])], "PASS" if ok and bool(m.completed[i]) else "FAIL", " gold=", m.gold)
		if ok and bool(m.completed[i]):
			passed += 1
		else:
			_log("RUN: E2E generated sequence STUCK at gen ", i, " active=", m.active_idx, " progress=", m.progress)
			break
	_log("RUN: E2E generated 10 in sequence: ", passed, "/10 PASS, active_idx=", m.active_idx, " gold=", m.gold)

# v0.7.0: frame a pedestrian on a city street. Teleport to the city,
# let far walkers respawn near the player, pick the nearest clean-body
# walker (not the adventurer/craftsman diorama fits), stand 6 m south
# of them facing north, and shoot.
func _shot_pedestrians() -> void:
	await _tp(Vector3(0, 0, 1040), 0.0)
	await _wait_s(2.0)
	var peds: Array = world.npcs.pedestrian_debug()
	var best := {}
	var best_d := 1e9
	for p in peds:
		var f := String(p["file"])
		if f == "the_adventurer.glb" or f == "the_noble_craftsman.glb":
			continue
		var dd := Vector2(float(p["pos"].x) - player.global_position.x, float(p["pos"].z) - player.global_position.z).length()
		if dd < best_d:
			best_d = dd
			best = p
	if best.is_empty():
		_log("RUN: pedestrians shot SKIPPED, no clean walker found (", peds.size(), " walkers)")
		return
	var pp: Vector3 = best["pos"]
	_log("RUN: pedestrians shot: walker ", String(best["file"]), " at ", str(pp), " dist=", int(best_d))
	var stand := Vector3(pp.x, 0, pp.z + 6.0)
	stand.y = world.ground_height(stand.x, stand.z) + 2.0
	player.spawn_at(stand, 0.0)
	player.pitch = -0.03
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.5)
	await _shot("pedestrians")
	_log_player("pedestrians")

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float) -> void:
	# Teleport helper for the E2E section: put the player on the ground at
	# (x,z), face yaw, refresh streaming, let physics settle.
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.0)

func _log_player(tag: String) -> void:
	var p := player.global_position
	var g := world.ground_height(p.x, p.z)
	_log("RUN: [%s] pos=%s ground=%.1f feet_above_ground=%.1f zone=%s fps=%d chunks=%d" % [
		tag, str(p), g, p.y - g, ZoneLogic.zone_name(world.zone_at_player()),
		Engine.get_frames_per_second(), world.streamer.loaded_count()])

func _shot(name: String, base_dir: String = "res://screenshots", log_it: bool = true) -> void:
	# v0.4c: force the HUD distance to refresh NOW (the 0.5 s timer
	# raced the 1 fps capture and showed the previous position's
	# distance) and wait 3 frames so the redraw lands in the capture.
	if world != null and world.missions != null:
		world.missions.refresh_hud_distance()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [base_dir, name]
	img.save_png(path)
	if log_it:
		_log("RUN: shot saved ", path, " ", img.get_size())
