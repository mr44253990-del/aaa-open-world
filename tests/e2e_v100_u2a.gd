# v1.0.0 Update 2 Part A — VERIFICATION (W3). Prove nothing broke after compression.
# Missions sample in ONE uninterrupted run: original 6 + 2 per NEW template
# (night, beach, chain, help2, collect2; night played AT NIGHT via
# set_time jump), then car drive check (goblin + jeep: enter/drive/
# steer/brake/reverse/exit + sound wired), then fresh screenshots
# (home + town/meadow/peak/jungle at Medium), then OGG sound load check.
# Log: tests/e2e_v100_u2a.log. Shots: screenshots/compare_v100_u2a_*.png
#   + screenshots/v100_u2a_home.png
# Run detached (long on this VM):
#   xvfb-run -a -s "-screen 0 1920x1080x24" /tmp/godot471 --path . \
#     --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/e2e_v100_u2a.tscn
extends Node

const Beauty = preload("res://scripts/beauty.gd")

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
		_log("U2A: PASS ", tag, info)
	else:
		_fail += 1
		_log("U2A: FAIL ", tag, info)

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
		_log("U2A: shot FAILED (null image) ", name)
		_fail += 1
		return
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("U2A: shot ", name, " err=", err, " size=", img.get_size())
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
	_logf = FileAccess.open("res://tests/e2e_v100_u2a.log", FileAccess.WRITE)
	_log("U2A: VERIFY started (v1.0.0 Update 2 Part A, Medium, one uninterrupted run)")
	# --- compression done-file: log what W2 says it did ---
	if FileAccess.file_exists("res://tests/u2a_compression_done.txt"):
		var f := FileAccess.open("res://tests/u2a_compression_done.txt", FileAccess.READ)
		_log("U2A: compression done-file present:")
		while not f.eof_reached():
			_log("U2A:   W2> ", f.get_line())
		f.close()
	else:
		_log("U2A: WARNING compression done-file MISSING at run start")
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
	# --- home screen shot BEFORE play ---
	await _frames(5)
	await _shot("v100_u2a_home")
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not (world.built and cm.is_setup()):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("U2A: BUILD TIMEOUT after 600s")
			_finish()
			return
	_log("U2A: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	missions = world.missions
	day_night = main.get_node_or_null("DayNight")
	_log("U2A: viewport=", get_viewport().get_visible_rect().size,
		" day_night=", day_night != null, " defs=", missions.ALL_DEFS.size(),
		" cars=", cm.cars.size())
	await _wait_s(2.0)
	_check("300 mission defs", missions.ALL_DEFS.size() == 300, "got=" + str(missions.ALL_DEFS.size()))
	_check("day/night node exists", day_night != null)
	_check("4 cars spawned", cm.cars.size() == 4, "n=" + str(cm.cars.size()))
	_check("start hour is morning (10:00)", absf(day_night.hour() - 10.0) < 0.6, "hour=" + str(day_night.hour()))
	# --- texture quality at Med (compression must not have broken the swap) ---
	var assets = world.terrain_assets
	var w0 := 0
	if assets != null:
		var ta = assets.get_texture(0)
		if ta != null and ta.get_albedo_texture() != null:
			w0 = ta.get_albedo_texture().get_width()
	_check("Med bound terrain albedo width == 256", w0 == 256, "w=" + str(w0))
	var t_start := Time.get_ticks_msec()
	await _play_original_6()
	_log("U2A: elapsed after orig6: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _play_new_templates()
	_log("U2A: elapsed after new templates: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _check_night_jump()
	_log("U2A: elapsed after missions+night: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	for cid in ["goblin", "jeep"]:
		await _test_car(cid)
	_log("U2A: elapsed after cars: ", (Time.get_ticks_msec() - t_start) / 1000, "s")
	await _check_sounds()
	await _take_shots()
	_finish()

func _finish() -> void:
	var g := missions.gold if missions != null else -1
	var ai := missions.active_idx if missions != null else -1
	_log("U2A: SUMMARY pass=" + str(_pass) + " fail=" + str(_fail) + " gold=" + str(g) + " active_idx=" + str(ai) + " wall=" + str((Time.get_ticks_msec() - _t0) / 1000) + " s")
	_log("U2A: DONE fails= ", _fail)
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
	_log("U2A: original 6 done, gold=", missions.gold)

func _play_new_templates() -> void:
	# 2 missions per NEW template (night, beach, chain, help2, collect2).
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
		var found := 0
		for i in range(100, missions.ALL_DEFS.size()):
			if found >= 2:
				break
			var d: Dictionary = missions.ALL_DEFS[i]
			if String(d["zone"]) != zone or String(d["type"]) != typ:
				continue
			if bool(missions.completed[i]):
				continue
			var target := i
			var d2: Dictionary = missions.ALL_DEFS[target]
			if typ == "night":
				day_night.set_time(21.0)
				await _frames(3)
				_check("night mission played AT NIGHT (21:00 is night)", day_night.is_night(),
					"hour=" + str(day_night.hour()) + " nf=" + str(day_night.night_factor()))
			missions._activate(target)
			await _frames(2)
			var ok := await _play_current()
			if typ == "night":
				_check("night mission %03d completed while night" % target, ok and missions.completed[target] and day_night.is_night(),
					"hour=" + str(day_night.hour()))
				day_night.set_time(10.0)
				await _frames(3)
				_log("U2A: back to day after night mission, hour=", day_night.hour())
			else:
				_check("jump-play new %03d %s (%s, %s)" % [target, String(d2["title"]), typ, zone],
					ok and missions.completed[target], "gold=" + str(missions.gold))
			found += 1
		_check("found 2 uncompleted " + zone + "/" + typ, found == 2, "found=" + str(found))

func _check_night_jump() -> void:
	day_night.set_time(20.0)
	await _frames(3)
	_log("U2A: jumped to 20:00, is_night=", day_night.is_night(), " nf=", day_night.night_factor(), " hour=", day_night.hour())
	_check("night state via set_time jump (20:00 = night)", day_night.is_night(), "hour=" + str(day_night.hour()))
	var beach_root: Node3D = world.npcs.get("_beach_root")
	_check("beach empties at night (root hidden)", beach_root == null or not beach_root.visible,
		"visible=" + str(beach_root.visible if beach_root != null else "null"))
	_check("night is dark (night_factor high)", day_night.night_factor() > 0.7, "nf=" + str(day_night.night_factor()))
	player.toggle_flashlight()
	await _frames(2)
	_check("flashlight toggles on (energy > 0)", player.flashlight_on, "on=" + str(player.flashlight_on))
	player.toggle_flashlight()
	day_night.set_time(7.0)
	await _frames(3)
	_log("U2A: jumped to 07:00, is_night=", day_night.is_night(), " hour=", day_night.hour())
	_check("night->day via jump (07:00 = day)", not day_night.is_night(), "hour=" + str(day_night.hour()))
	var beach_root2: Node3D = world.npcs.get("_beach_root")
	_check("beach people back at dawn (root visible)", beach_root2 != null and beach_root2.visible,
		"visible=" + str(beach_root2.visible if beach_root2 != null else "null"))
	day_night.set_time(10.0)
	_log("U2A: back to day, hour=", day_night.hour())

func _test_car(car_id: String) -> void:
	_log("U2A: === car ", car_id, " ===")
	var car = cm.cars[car_id]
	var cp: Vector3 = car.global_position
	var pp := cp + Vector3(6.0, 0, 8.0)
	pp.y = world.ground_height(pp.x, pp.z) + 1.8
	var dir := (cp - pp)
	player.spawn_at(pp, atan2(-dir.x, -dir.z))
	player.controls_enabled = true
	await _phys(30)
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
	_check(car_id + " engine_started (sound wired)", car.engine_started and car.engine_player.playing,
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
	car.set_camera("interior")
	await _frames(3)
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

func _check_sounds() -> void:
	# Every OGG in assets/sounds must still load after compression.
	var dir := DirAccess.open("res://assets/sounds")
	var ok_n := 0
	var bad: Array = []
	if dir != null:
		dir.list_dir_begin()
		var fn := dir.get_next()
		while fn != "":
			if fn.ends_with(".ogg"):
				var res = ResourceLoader.load("res://assets/sounds/" + fn)
				if res != null and res is AudioStream:
					ok_n += 1
				else:
					bad.append(fn)
			fn = dir.get_next()
		dir.list_dir_end()
	_check("all OGG sounds load", bad.is_empty(), "loaded=" + str(ok_n) + " bad=" + str(bad))
	_log("U2A: sounds loaded OK=", ok_n, " bad=", bad)

func _take_shots() -> void:
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("compare_v100_u2a_town")
	_unfog(true)
	# v1.0.0 Update 3 W2: meadow camera MOVED (-1800,1800) -> (-1850,1650).
	# The old camera stood INSIDE the Update 2 playground swing frame
	# (SWING_POS = (-1800,1800)): red posts filled the foreground
	# (v100_u3_veg_meadow_old_before.png). New spot is 158 m NW of the
	# swing, looking due east (yaw -1.57): swing ~71 deg off-axis, out
	# of frame; hero flowers/grass in the foreground, willow + sakura
	# + river valley in the vista (v100_u3_veg_meadow_new_test.png).
	# Playground NOT moved (parent decision).
	await _aim(Vector3(-1850, 0, 1650), -1.57, -0.12, 1.7, false)
	await _shot("compare_v100_u2a_meadow")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("compare_v100_u2a_peak")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("compare_v100_u2a_jungle")
	Beauty.disable(hidden)
	_log("U2A: compare shots done, HUD restored")
	await _frames(4)
