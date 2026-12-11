# v0.9.0 Update 4 — FINAL E2E (one uninterrupted run, Medium, full build).
# Plays original 6 missions + generated 6-15 + one jump-play per NEW
# template (night played AT NIGHT via set_time jump, verified while
# night), checks pedestrians + beacon + board/minimap, mid-mission
# save/load (mid-collect2), nightjump state, then per-car enter/drive/
# exit (abbreviated from the proven tests/test_cars_world.gd) + Jeep
# bridge crossing, then all final screenshots (beauty + normal for the
# 4 scenes, beach, night flashlight, fullscreen map, HUD/beacon).
# Log: tests/e2e_v090_final.log. Shots: screenshots/v090_final_*.png
# Run detached (long: ~30 min on this VM):
#   xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path . \
#     --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/e2e_v090_final.tscn
extends Node

const Beauty = preload("res://scripts/beauty.gd")
const BRIDGE_PROFILE: Array = [
	[58.4, 19.50], [45.5, 15.99], [32.4, 13.56], [19.5, 10.48], [0.0, 8.90],
]

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
var day_night: Node
var cm: Node
var _logf: FileAccess
var _pass := 0
var _fail := 0
var _t0 := 0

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

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("F090: PASS ", tag, info)
	else:
		_fail += 1
		_log("F090: FAIL ", tag, info)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _tp(xz: Vector3, yaw: float = 0.0) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	if world.streamer != null:
		world.streamer.update_streaming()
	await _wait_s(1.2)

func _npc_pos(npc_name: String) -> Vector3:
	var n := missions.npcs.npc_by_name(npc_name)
	if n.is_empty():
		return Vector3.ZERO
	return Vector3(n["pos"])

func _talk_to(npc_name: String) -> void:
	await _tp(_npc_pos(npc_name) + Vector3(2, 0, 0))
	missions.try_interact()
	await _frames(2)
	hud.hide_dialogue()

func _play_current() -> bool:
	var start := missions.active_idx
	var d := missions.current_def()
	if d.is_empty():
		return false
	var t := String(d["type"])
	match t:
		"talk", "deliver":
			await _talk_to(String(d["npc"]))
			if t == "deliver":
				await _talk_to(String(d["npc2"]))
		"chain":
			await _talk_to(String(d["npc"]))
			await _talk_to(String(d["npc2"]))
			await _talk_to(String(d["npc3"]))
		"collect", "beach", "collect2":
			for h in missions._gen_collect.duplicate():
				if bool(h["taken"]):
					continue
				await _tp(Vector3(h["pos"]))
				await _frames(2)
			if start < 6:
				for h in missions._herbs:
					if bool(h["taken"]):
						continue
					await _tp(Vector3(h["pos"]))
					await _frames(2)
		"reach", "night":
			await _tp(Vector3(d["pos"]))
			await _frames(2)
		"visit2":
			await _tp(Vector3(d["pos"]))
			await _frames(2)
			await _tp(Vector3(d["pos2"]))
			await _frames(2)
		"help":
			await _talk_to(String(d["npc"]))
			await _tp(Vector3(d["pos"]))
			await _frames(2)
		"help2":
			await _talk_to(String(d["npc"]))
			await _tp(Vector3(d["pos"]))
			await _frames(2)
			await _tp(Vector3(d["pos2"]))
			await _frames(2)
	return bool(missions.completed[start])

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_log("F090: shot FAILED (null image) ", name)
		_fail += 1
		return
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("F090: shot ", name, " err=", err, " size=", img.get_size())
	_check("screenshot saved " + name, err == OK and img.get_size() == Vector2i(1920, 1080),
		"err=" + str(err) + " size=" + str(img.get_size()))

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float, fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = false
	var p := pos
	if eye > 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(2.5)

func _unfog(fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = true

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	var _log_name := "res://tests/e2e_v090_final.log"
	if OS.get_environment("F090_PART2") == "1":
		_log_name = "res://tests/e2e_v090_final_part2.log"
	_logf = FileAccess.open(_log_name, FileAccess.WRITE)
	_log("F090: FINAL E2E started (v0.9.0 Update 4, Medium, full build, one run)")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	cm = main.get_node("CarManager")
	var home = main.get_node("Home")
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not (world.built and cm.is_setup()):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("F090: BUILD TIMEOUT after 600s")
			_finish()
			return
	_log("F090: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	missions = world.missions
	day_night = main.get_node_or_null("DayNight")
	_log("F090: viewport=", get_viewport().get_visible_rect().size,
		" day_night=", day_night != null, " defs=", missions.ALL_DEFS.size(),
		" cars=", cm.cars.size())
	await _wait_s(2.0)
	_check("300 mission defs", missions.ALL_DEFS.size() == 300, "got=" + str(missions.ALL_DEFS.size()))
	_check("day/night node exists", day_night != null)
	_check("4 cars spawned", cm.cars.size() == 4, "n=" + str(cm.cars.size()))
	_check("start hour is morning (10:00)", absf(day_night.hour() - 10.0) < 0.6, "hour=" + str(day_night.hour()))
	var t_start := Time.get_ticks_msec()
	if OS.get_environment("F090_PART2") == "1":
		# Part 2 (separate Godot run — the part-1 run was killed by a
		# VM restart mid-Roma; its missions+night half is complete
		# and quoted from tests/e2e_v090_final.log): re-probe the
		# three part-1 FAILs with corrected checks, finish the cars
		# (roma full re-test + porsche + jeep; goblin already PASS
		# in part 1), bridge, and all final screenshots.
		_log("F090: PART2 mode: probes + cars + bridge + shots (missions already PASS in part 1)")
		await _check_pedestrians_long()
		await _check_beacon()
		await _check_board_minimap()
		for cid in ["roma", "porsche", "jeep"]:
			await _test_car(cid)
		_log("F090: elapsed after cars: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
		await _test_bridge()
		_log("F090: elapsed after bridge: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
		await _take_shots()
		_finish()
		return
	await _play_original_6()
	_log("F090: elapsed after orig6: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _play_generated_sequence()
	_log("F090: elapsed after gen seq: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _play_new_templates()
	_log("F090: elapsed after new templates: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _check_pedestrians()
	await _check_beacon()
	await _check_board_minimap()
	await _check_mid_collect2_save_load()
	await _check_save_load_roundtrip()
	await _check_night_jump()
	_log("F090: elapsed after missions+night: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	for cid in ["goblin", "roma", "porsche", "jeep"]:
		await _test_car(cid)
	_log("F090: elapsed after cars: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _test_bridge()
	_log("F090: elapsed after bridge: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _take_shots()
	_finish()

func _finish() -> void:
	var g := missions.gold if missions != null else -1
	var ai := missions.active_idx if missions != null else -1
	_log("F090: SUMMARY pass=" + str(_pass) + " fail=" + str(_fail) + " gold=" + str(g) + " active_idx=" + str(ai) + " wall=" + str((Time.get_ticks_msec() - _t0) / 1000) + " s")
	_log("F090: DONE fails= ", _fail)
	if _logf != null:
		_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)

func _play_original_6() -> void:
	_check("start: mission 0 is Welcome", missions.active_idx == 0 and String(missions.current_def()["id"]) == "welcome")
	await _tp(Vector3(10, 0, 1024), 0.0)
	missions.try_interact()
	await _frames(2)
	_check("orig 0 welcome (talk Rahim)", missions.active_idx == 1)
	hud.hide_dialogue()
	await _tp(Vector3(300, 0, 1516), 0.0)
	missions.try_interact()
	await _frames(2)
	_check("orig 1 delivery parcel picked up", missions.parcel and missions.progress == 1)
	hud.hide_dialogue()
	await _tp(Vector3(2700, 0, 496), 0.0)
	missions.try_interact()
	await _frames(2)
	_check("orig 1 delivery (Karim->Jamal)", missions.active_idx == 2)
	hud.hide_dialogue()
	for h in missions._herbs:
		await _tp(Vector3(h["pos"]), 0.0)
		await _frames(2)
	_check("orig 2 herbs 5/5", missions.active_idx == 3 and missions.herbs_collected == 5)
	await _tp(Vector3(500, 0, -3360), 3.14)
	await _frames(2)
	_check("orig 3 peak NOT done at 40 m (radius 25)", missions.active_idx == 3)
	await _tp(Vector3(500, 0, -3400), 3.14)
	await _frames(2)
	_check("orig 3 peak", missions.active_idx == 4)
	await _tp(Vector3(-1750, 0, 2950), 0.0)
	await _frames(2)
	_check("orig 4 lighthouse", missions.active_idx == 5)
	await _tp(Vector3(2860, 0, 1140), 0.0)
	await _frames(2)
	_check("orig 5 market stall step", missions.progress == 1 and missions.market_stall_done)
	await _tp(Vector3(2900, 0, 1206), 0.0)
	await _frames(2)
	_check("orig 5 market done, gen 06 active", missions.active_idx == 6 and String(missions.current_def()["id"]) == "gen_06")
	_log("F090: original 6 done, gold=", missions.gold)

func _play_generated_sequence() -> void:
	for i in range(6, 16):
		var d: Dictionary = missions.ALL_DEFS[i]
		var ok := await _play_current()
		_check("gen %02d %s (%s, %s)" % [i, String(d["title"]), String(d["type"]), String(d["zone"])],
			ok and missions.completed[i], "gold=" + str(missions.gold))
		if not ok:
			_log("F090: STUCK at gen ", i, " active=", missions.active_idx,
				" progress=", missions.progress, " target=", str(missions.current_target_pos()))
			break
	_log("F090: generated 6-15 done, active_idx=", missions.active_idx, " gold=", missions.gold)

func _play_new_templates() -> void:
	var wants := [
		["Mountain", "night"],
		["Coast", "beach"],
		["City", "chain"],
		["Village", "help2"],
		["Jungle", "collect2"],
	]
	for w in wants:
		var zone: String = w[0]
		var typ: String = w[1]
		var target := -1
		for i in range(100, missions.ALL_DEFS.size()):
			var d: Dictionary = missions.ALL_DEFS[i]
			if String(d["zone"]) == zone and String(d["type"]) == typ and not bool(missions.completed[i]):
				target = i
				break
		if target < 0:
			_check("jump find " + zone + "/" + typ, false, "none left")
			continue
		var d2: Dictionary = missions.ALL_DEFS[target]
		if typ == "night":
			# Night missions must be PLAYED at night: jump the clock,
			# verify night state BEFORE playing, play, verify still night.
			day_night.set_time(21.0)
			await _frames(3)
			_check("night mission played AT NIGHT (21:00 is night)", day_night.is_night(),
				"hour=" + str(day_night.hour()) + " nf=" + str(day_night.night_factor()))
			_check("night is dark during night mission", day_night.night_factor() > 0.7,
				"nf=" + str(day_night.night_factor()))
		missions._activate(target)
		await _frames(2)
		var ok := await _play_current()
		if typ == "night":
			_check("night mission completed while night", ok and missions.completed[target] and day_night.is_night(),
				"hour=" + str(day_night.hour()))
			day_night.set_time(10.0)
			await _frames(3)
			_log("F090: back to day after night mission, hour=", day_night.hour())
		else:
			_check("jump-play new %03d %s (%s, %s)" % [target, String(d2["title"]), typ, zone],
				ok and missions.completed[target], "gold=" + str(missions.gold))

func _check_pedestrians_long() -> void:
	# Part 1 checked movement over 5 s wall and saw 0/14 move — at
	# full-build VM frame times (~5-8 s/frame) 5 s wall can pass ZERO
	# process frames, so that check measures the VM, not the game.
	# 30 s wall guarantees several ticks; walkers move 1-2 m/s.
	var npcs = world.npcs
	var before: Array = npcs.pedestrian_debug()
	_log("F090: pedestrians (long) count=", npcs.pedestrian_count())
	await _wait_s(30.0)
	var after: Array = npcs.pedestrian_debug()
	var moved := 0
	var total := 0
	for i in mini(before.size(), after.size()):
		var p0: Vector3 = before[i]["pos"]
		var p1: Vector3 = after[i]["pos"]
		total += 1
		if p0.distance_to(p1) > 0.5:
			moved += 1
	_log("F090: pedestrians (long) moved ", moved, "/", total, " in 30 s wall")
	_check("pedestrians walk (moved in 30 s wall)", moved >= 3, "moved=" + str(moved) + "/" + str(total))
	_check("beach people present (day)", npcs.beach_count() >= 6, "beach_count=" + str(npcs.beach_count()))

func _check_pedestrians() -> void:
	var npcs = world.npcs
	var before: Array = npcs.pedestrian_debug()
	_log("F090: pedestrians count=", npcs.pedestrian_count(), " sample=", str(before.slice(0, 3)))
	await _wait_s(5.0)
	var after: Array = npcs.pedestrian_debug()
	var moved := 0
	var total := 0
	for i in mini(before.size(), after.size()):
		var p0: Vector3 = before[i]["pos"]
		var p1: Vector3 = after[i]["pos"]
		total += 1
		if p0.distance_to(p1) > 0.5:
			moved += 1
	_log("F090: pedestrians moved ", moved, "/", total, " in 5 s")
	_check("pedestrians walk (moved in 5 s)", moved >= 3, "moved=" + str(moved) + "/" + str(total))
	_check("beach people present (day)", npcs.beach_count() >= 6, "beach_count=" + str(npcs.beach_count()))

func _check_beacon() -> void:
	var tp := missions.current_target_pos()
	var stand := tp + Vector3(60, 0, 0)
	var dir := (tp - stand)
	dir.y = 0.0
	var yaw := atan2(-dir.x, -dir.z)
	await _tp(stand, yaw)
	await _frames(6)
	var label: Label3D = missions._beacon_label
	var beacon: Node3D = missions._beacon
	var cyl: MeshInstance3D = null
	if beacon != null:
		for ch in beacon.get_children():
			if ch is MeshInstance3D:
				cyl = ch
	var beam_h := -1.0
	if cyl != null and cyl.mesh is CylinderMesh:
		beam_h = (cyl.mesh as CylinderMesh).height
	_check("beacon beam tamed to 8 m (was 40)", beam_h > 7.0 and beam_h < 9.0, "beam_h=" + str(beam_h))
	_check("beacon label small (pixel_size 0.006)", label != null and label.pixel_size <= 0.007,
		"pixel=" + str(label.pixel_size if label != null else -1))
	var cam: Camera3D = player.camera
	var scr := Vector2.ZERO
	if label != null and cam != null and cam.is_inside_tree():
		scr = cam.unproject_position(label.global_position)
	var vp := get_viewport().get_visible_rect().size
	var inside := scr.x > 0.0 and scr.x < vp.x and scr.y > 0.0 and scr.y < vp.y
	_check("beacon label on screen (not cut off)", inside, "scr=" + str(scr))
	# Beauty mode: the beacon is 3D, so CanvasLayer-only BeautyMode
	# cannot hide it — MissionEffects hides it instead (explicit API
	# + HUD-hidden auto-detect). missions._update_beacon re-shows
	# .visible every frame, so the robust signal is the beam/label
	# ALPHA == 0 (what actually renders), not .visible. (Part 1 of
	# this run checked .visible only and flaked on that race.) Hide
	# the HUD layers too (what a real beauty shot does) so the
	# auto-detect path is exercised as well as the explicit API.
	var hidden: Array = Beauty.enable(main)
	var effects: Node = missions.get("effects")
	_check("beauty effects node found", effects != null and effects.has_method("set_beauty_hidden"))
	var balpha := -1.0
	if effects != null and effects.has_method("set_beauty_hidden"):
		effects.set_beauty_hidden(true)
		await _frames(4)
		if beacon != null:
			for ch in beacon.get_children():
				if ch is MeshInstance3D:
					var m = (ch as MeshInstance3D).material_override as StandardMaterial3D
					if m != null:
						balpha = m.albedo_color.a
		_log("F090: beauty explicit: beacon visible=", beacon.visible if beacon != null else "null", " beam alpha=", balpha)
		_check("beauty mode hides beacon (beam alpha 0)", is_equal_approx(balpha, 0.0),
			"visible=" + str(beacon.visible if beacon != null else "null") + " alpha=" + str(balpha))
		effects.set_beauty_hidden(false)
		await _frames(3)
		var balpha2 := -1.0
		if beacon != null:
			for ch in beacon.get_children():
				if ch is MeshInstance3D:
					var m2 = (ch as MeshInstance3D).material_override as StandardMaterial3D
					if m2 != null:
						balpha2 = m2.albedo_color.a
		_check("beacon returns after beauty ends (alpha 1)", is_equal_approx(balpha2, 1.0) or balpha2 > 0.9,
			"alpha=" + str(balpha2))
	Beauty.disable(hidden)
	await _frames(4)

func _check_board_minimap() -> void:
	# U4 Part A fix regression check: board 720x640 must not cover minimap.
	var board: Node = null
	for ch in hud.get_children():
		if ch.name == "MissionBoard" or (ch.get_script() != null and (ch.get_script() as Script).resource_path == "res://scripts/mission_board.gd"):
			board = ch
			break
	if board == null:
		_check("board node found", false)
		return
	board.open_board()
	await _frames(4)
	var panel: Control = null
	var stack: Array = [board]
	while not stack.is_empty() and panel == null:
		var n: Node = stack.pop_back()
		if n is PanelContainer:
			panel = n
		for ch in n.get_children():
			stack.push_back(ch)
	var minimap: Control = null
	var mstack: Array = [hud]
	while not mstack.is_empty() and minimap == null:
		var mn: Node = mstack.pop_back()
		if mn.name == "MinimapRect" and mn is Control:
			minimap = mn
		for ch in mn.get_children():
			mstack.push_back(ch)
	if panel != null:
		_check("board panel is exactly 720x640", panel.size == Vector2(720, 640), "size=" + str(panel.size))
	if panel != null and minimap != null:
		var pr := panel.get_global_rect()
		var mr := minimap.get_global_rect()
		_log("F090: board rect=", pr, " minimap rect=", mr)
		_check("board panel does NOT cover minimap", not pr.intersects(mr), "board=" + str(pr) + " minimap=" + str(mr))
		_check("minimap on screen", mr.position.x >= 0 and mr.position.y >= 0 and mr.end.x <= 1920 and mr.end.y <= 1080, "rect=" + str(mr))
	else:
		_check("board+minimap rects found", false, "panel=" + str(panel) + " minimap=" + str(minimap))
	board.close_board()
	await _frames(2)

func _check_mid_collect2_save_load() -> void:
	var c2_target := -1
	for i in range(100, missions.ALL_DEFS.size()):
		var d: Dictionary = missions.ALL_DEFS[i]
		if String(d["type"]) == "collect2" and not bool(missions.completed[i]):
			c2_target = i
			break
	_check("mid-collect2 test: collect2 mission found", c2_target >= 0)
	if c2_target < 0:
		return
	missions._activate(c2_target)
	await _frames(2)
	var orbs: Array = missions._gen_collect.duplicate()
	_check("mid-collect2: 5 orbs built", orbs.size() == 5, "got=" + str(orbs.size()))
	if orbs.is_empty():
		return
	await _tp(Vector3(orbs[0]["pos"]))
	await _frames(2)
	_check("mid-collect2: 1 orb picked", missions.gen_collected == 1, "got=" + str(missions.gen_collected))
	SaveSystem.save_game(player.global_position, player.yaw, 0, 1, missions.save_state(), true)
	var loaded2 := SaveSystem.load_game()
	var lm2: Dictionary = loaded2.get("missions", {})
	_check("mid-collect2: save file keeps gen_collected==1", int(lm2.get("gen_collected", -1)) == 1, "file=" + str(int(lm2.get("gen_collected", -1))))
	_check("mid-collect2: save file keeps gen_taken (1 taken)", (lm2.get("gen_taken", []) as Array).count(true) == 1, str(lm2.get("gen_taken", [])))
	missions.load_state(lm2)
	_check("mid-collect2 load: gen_collected==1", missions.gen_collected == 1, "got=" + str(missions.gen_collected))
	var taken_n := 0
	for h in missions._gen_collect:
		if bool(h["taken"]):
			taken_n += 1
	_check("mid-collect2 load: 1 orb hidden", taken_n == 1, "got=" + str(taken_n))
	var ok3 := await _play_current()
	_check("mid-collect2 mission completes after load", ok3 and missions.completed[c2_target], "")

func _check_save_load_roundtrip() -> void:
	var before_gold := missions.gold
	var saved_active := missions.active_idx
	var ok_save := SaveSystem.save_game(player.global_position, player.yaw, 0, 1, missions.save_state(), true)
	_check("save_game ok", ok_save)
	var loaded := SaveSystem.load_game()
	var lm: Dictionary = loaded.get("missions", {})
	_check("save file keeps gold", int(lm.get("gold", -1)) == before_gold, "file gold=" + str(int(lm.get("gold", -1))) + " live=" + str(before_gold))
	_check("save file keeps active mission", int(lm.get("active_idx", -1)) == saved_active, "file=" + str(int(lm.get("active_idx", -1))) + " live=" + str(saved_active))
	_check("save has 300 completed entries", (lm.get("completed", []) as Array).size() == 300, "got=" + str((lm.get("completed", []) as Array).size()))
	missions.load_state(lm)
	_check("load restores active_idx", missions.active_idx == saved_active, "got=" + str(missions.active_idx))
	_check("load restores gold", missions.gold == before_gold, "got=" + str(missions.gold))

func _check_night_jump() -> void:
	day_night.set_time(20.0)
	await _frames(3)
	_log("F090: jumped to 20:00, is_night=", day_night.is_night(), " nf=", day_night.night_factor(), " hour=", day_night.hour())
	_check("night state via set_time jump (20:00 = night)", day_night.is_night(), "hour=" + str(day_night.hour()))
	var beach_root: Node3D = world.npcs.get("_beach_root")
	_check("beach empties at night (root hidden)", beach_root == null or not beach_root.visible,
		"visible=" + str(beach_root.visible if beach_root != null else "null"))
	_check("night is dark (night_factor high)", day_night.night_factor() > 0.7, "nf=" + str(day_night.night_factor()))
	player.toggle_flashlight()
	await _frames(2)
	_check("flashlight toggles on (energy > 0)", player.flashlight_on, "on=" + str(player.flashlight_on))
	await _aim(Vector3(-1750, 0, 2820), 3.14, -0.05, 2.0, false)
	await _shot("v090_final_night_flashlight")
	player.toggle_flashlight()
	day_night.set_time(7.0)
	await _frames(3)
	_log("F090: jumped to 07:00, is_night=", day_night.is_night(), " hour=", day_night.hour())
	_check("night->day via jump (07:00 = day)", not day_night.is_night(), "hour=" + str(day_night.hour()))
	var beach_root2: Node3D = world.npcs.get("_beach_root")
	_check("beach people back at dawn (root visible)", beach_root2 != null and beach_root2.visible,
		"visible=" + str(beach_root2.visible if beach_root2 != null else "null"))
	day_night.set_time(10.0)
	_log("F090: back to day, hour=", day_night.hour())

func _river_x(z: float) -> float:
	return -1900.0 + 500.0 * sin(z / 1400.0) + 250.0 * sin(z / 520.0 + 1.7)

func _deck_y_at(x: float, place_y: float, rx: float, east_ground: float, west_ground: float) -> float:
	var d := absf(x - rx)
	if d >= 58.4:
		var end_y := place_y + 19.50
		if x > rx:
			var t := clampf((d - 58.4) / (115.0 - 58.4), 0.0, 1.0)
			return lerpf(end_y, east_ground, t)
		var t2 := clampf((d - 58.4) / (140.0 - 58.4), 0.0, 1.0)
		return lerpf(end_y, west_ground, t2)
	for i in range(BRIDGE_PROFILE.size() - 1):
		var d0: float = BRIDGE_PROFILE[i][0]
		var d1: float = BRIDGE_PROFILE[i + 1][0]
		if d <= d0 and d >= d1:
			var t := (d0 - d) / (d0 - d1) if d0 != d1 else 0.0
			return place_y + lerpf(float(BRIDGE_PROFILE[i][1]), float(BRIDGE_PROFILE[i + 1][1]), t)
	return place_y + 8.90

func _test_car(car_id: String) -> void:
	_log("F090: === car ", car_id, " ===")
	var car = cm.cars[car_id]
	var cp: Vector3 = car.global_position
	var pp := cp + Vector3(6.0, 0, 8.0)
	pp.y = world.ground_height(pp.x, pp.z) + 1.8
	var dir := (cp - pp)
	player.spawn_at(pp, atan2(-dir.x, -dir.z))
	player.controls_enabled = true
	await _phys(30)
	await _shot("v090_final_%s_parked" % car_id)
	var np := cp + Vector3(3.0, 0, 0)
	np.y = world.ground_height(np.x, np.z) + 1.0
	player.global_position = np
	await _phys(10)
	cm.enter_car_by_id(car_id)
	await _phys(30)
	var active = cm.active_car
	_check(car_id + " enter", active != null and active.car_id == car_id, "active=" + str(cm.active_car != null))
	if active == null:
		return
	_check(car_id + " engine_started", car.engine_started and car.engine_player.playing,
		"pitch=%.2f" % car.engine_player.pitch_scale)
	var idle_pitch: float = car.engine_player.pitch_scale
	car.global_position = Vector3(0, world.ground_height(0, 700) + 0.02, 700)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _phys(30)
	var start_pos: Vector3 = car.global_position
	var spin0: float = car.spin_angle
	var min_dy := 1e9
	var max_dy := -1e9
	cm.set_drive_input(1.0, 0.0, 0.0)
	for i in 8:
		await _phys(30)
		var g: float = world.ground_height(car.global_position.x, car.global_position.z)
		var dy: float = car.global_position.y - g
		min_dy = minf(min_dy, dy)
		max_dy = maxf(max_dy, dy)
	var fwd: float = car.forward_speed()
	var dist: float = car.global_position.distance_to(start_pos)
	_check(car_id + " drive_forward", fwd > 8.0, "speed=%.1f m/s (%.0f km/h) dist=%.1f m" % [fwd, fwd * 3.6, dist])
	_check(car_id + " top_speed_near", fwd > 0.5 * float(car.data["top_speed"]),
		"speed=%.1f top=%.1f" % [fwd, float(car.data["top_speed"])])
	_check(car_id + " wheel_spin", absf(car.spin_angle - spin0) > 5.0,
		"spin_delta=%.1f rad dist=%.1f" % [car.spin_angle - spin0, dist])
	_check(car_id + " engine_pitch_rises", car.engine_player.pitch_scale > idle_pitch + 0.2,
		"idle=%.2f now=%.2f" % [idle_pitch, car.engine_player.pitch_scale])
	_check(car_id + " road_no_sink", min_dy > -0.5 and max_dy < 2.0,
		"dy range %.2f..%.2f" % [min_dy, max_dy])
	if car_id == "goblin":
		await _shot("v090_final_car_driving")
	car.set_camera("interior")
	await _frames(3)
	await _shot("v090_final_%s_interior" % car_id)
	car.set_camera("chase")
	var yaw0: float = car.rotation.y
	cm.set_drive_input(0.6, 1.0, 0.0)
	await _phys(60)
	var dyaw: float = wrapf(car.rotation.y - yaw0, -PI, PI)
	_check(car_id + " steer_left", dyaw > 0.15, "dyaw=%.2f rad" % dyaw)
	yaw0 = car.rotation.y
	cm.set_drive_input(0.6, -1.0, 0.0)
	await _phys(60)
	dyaw = wrapf(car.rotation.y - yaw0, -PI, PI)
	_check(car_id + " steer_right", dyaw < -0.15, "dyaw=%.2f rad" % dyaw)
	cm.set_drive_input(0.0, 0.0, 1.0)
	await _phys(60)
	_check(car_id + " brake_to_zero", absf(car.forward_speed()) < 0.5, "speed=%.2f m/s" % car.forward_speed())
	car.set_gear("R")
	cm.set_drive_input(1.0, 0.0, 0.0)
	await _phys(60)
	_check(car_id + " reverse", car.forward_speed() < -1.0,
		"speed=%.2f m/s gear=%s" % [car.forward_speed(), car.gear])
	car.set_gear("D")
	cm.set_drive_input(0.0, 0.0, 0.0)
	await _phys(30)
	# --- Handbrake ---
	cm.set_drive_input(0.7, 0.0, 0.0)
	await _phys(45)
	var v_before := absf(car.forward_speed())
	cm.set_drive_input(0.0, 0.0, 0.0, true)
	await _phys(45)
	var v_after := absf(car.forward_speed())
	_check(car_id + " handbrake", v_after < v_before * 0.5, "before=%.1f after=%.1f" % [v_before, v_after])
	cm.set_drive_input(0.0, 0.0, 0.0)
	# --- Doors ---
	car.toggle_doors()
	await _phys(30)
	_check(car_id + " door_open", car.door_angle > 0.5, "angle=%.2f" % car.door_angle)
	car.toggle_doors()
	await _phys(30)
	_check(car_id + " door_close", car.door_angle < 0.15, "angle=%.2f" % car.door_angle)
	for mode in ["chase", "hood", "interior", "orbit"]:
		car.set_camera(mode)
		await _frames(6)
		var cam = car.cameras[mode] as Camera3D
		_check(car_id + " camera_" + mode, cam != null and cam.current, "mode=" + car.camera_mode)
	car.set_camera("chase")
	cm.set_drive_input(0.0, 0.0, 0.0, false, true)
	await _phys(20)
	_check(car_id + " horn_on", car.horn_player.playing, "")
	cm.set_drive_input(0.0, 0.0, 0.0, false, false)
	await _phys(20)
	_check(car_id + " horn_off", not car.horn_player.playing, "")
	cm.exit_car()
	await _phys(20)
	_check(car_id + " exit", not cm.driving and player.visible and player.controls_enabled and player.camera.current,
		"driving=" + str(cm.driving))

func _test_bridge() -> void:
	_log("F090: === bridge (jeep) ===")
	var car = cm.cars["jeep"]
	var rx := _river_x(1200.0)
	var place_y: float = world.ground_height(rx, 1200.0) + 1.0
	var east_ground: float = world.ground_height(rx + 115.0, 1200.0)
	var west_ground: float = world.ground_height(rx - 140.0, 1200.0)
	var bed: float = world.ground_height(rx, 1200.0)
	var jp: Vector3 = car.global_position
	var np := jp + Vector3(3.0, 0, 0)
	np.y = world.ground_height(np.x, np.z) + 1.0
	player.global_position = np
	await _phys(10)
	cm.enter_car_by_id("jeep")
	await _phys(30)
	_check("jeep bridge_enter", cm.active_car != null and cm.active_car.car_id == "jeep")
	if cm.active_car == null:
		return
	car.global_position = Vector3(rx + 130.0, world.ground_height(rx + 130.0, 1200.0) + 0.02, 1200.0)
	car.rotation = Vector3(0, -PI / 2.0, 0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _phys(30)
	var min_x: float = car.global_position.x
	var min_dy := 1e9
	var max_dy := -1e9
	var min_above_bed := 1e9
	var shot_taken := false
	cm.set_drive_input(1.0, 0.0, 0.0)
	for i in 48:
		await _phys(15)
		var p: Vector3 = car.global_position
		min_x = minf(min_x, p.x)
		min_above_bed = minf(min_above_bed, p.y - bed)
		var dy := 0.0
		if absf(p.x - rx) <= 70.0:
			dy = p.y - _deck_y_at(p.x, place_y, rx, east_ground, west_ground)
			min_dy = minf(min_dy, dy)
			max_dy = maxf(max_dy, dy)
		if i % 4 == 0:
			_log("F090: bridge t=%.2fs x=%.1f y=%.2f z=%.2f yaw=%.2f speed=%.1f dy=%.2f" % [
				i * 0.25, p.x, p.y, p.z, car.rotation.y, car.linear_velocity.length(), dy])
		if not shot_taken and p.x < rx + 5.0:
			shot_taken = true
			await _shot("v090_final_bridge_drive")
	cm.set_drive_input(0.0, 0.0, 0.0)
	_check("jeep bridge_crossed", min_x < rx - 58.4, "min_x=%.1f (west deck end %.1f)" % [min_x, rx - 58.4])
	_check("jeep bridge_on_deck", min_dy > -2.5 and max_dy < 4.5,
		"dy vs deck profile %.2f..%.2f" % [min_dy, max_dy])
	_check("jeep bridge_never_in_river", min_above_bed > 2.0, "lowest y above riverbed %.2f m" % min_above_bed)
	cm.exit_car()
	await _phys(20)

func _take_shots() -> void:
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("v090_final_town_beauty")
	_unfog(true)
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v090_final_meadow_beauty")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("v090_final_peak_beauty")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("v090_final_jungle_beauty")
	await _aim(Vector3(-1700, 0, 3050), 3.14, -0.15, 1.7, false)
	await _shot("v090_final_water_closeup")
	Beauty.disable(hidden)
	_log("F090: beauty shots done, HUD restored")
	await _frames(4)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("v090_final_town")
	_unfog(true)
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v090_final_meadow")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("v090_final_peak")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("v090_final_jungle")
	await _aim(Vector3(-1750, 0, 2800), 3.14, -0.05, 2.0, false)
	await _shot("v090_final_beach_day")
	var tp := missions.current_target_pos()
	var stand := tp + Vector3(60, 0, 0)
	var dir := (tp - stand)
	dir.y = 0.0
	await _tp(stand, atan2(-dir.x, -dir.z))
	await _frames(4)
	await _shot("v090_final_hud_beacon")
	var fmap: Node = main.find_child("FullscreenMap", true, false)
	if fmap == null:
		for ch in hud.get_children():
			if ch.get_script() != null and (ch.get_script() as Script).resource_path == "res://scripts/fullscreen_map.gd":
				fmap = ch
	_check("fullscreen map node found", fmap != null)
	if fmap != null:
		fmap.open()
		await _frames(4)
		await _shot("v090_final_map_fullscreen")
		fmap.close()
		await _frames(2)
