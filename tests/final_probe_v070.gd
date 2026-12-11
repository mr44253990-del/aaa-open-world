# v0.7.0 W3 — FINAL combined verification probe (one world build).
# 1) home settings shot (Ultra + 85% resolution),
# 2) pedestrian street shot (camera aimed at the nearest walker),
# 3) pause-panel graphics shot,
# 4) booster dynamic-resolution fall + restore,
# 5) pedestrian movement (sample / wait 25 s / resample),
# 6) walk-forward streaming east 3000 m + south 2000 m (fixed
#    map-edge assertion: chunks beyond 0..7 do not exist),
# 7) walk-ahead shot mid-walk.
# Log: tests/e2e_v070_final.log. Shots: screenshots/v070_*.png
extends Node

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD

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
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/e2e_v070_final.log", FileAccess.WRITE)
	_log("W3-FINAL: final probe started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	# --- 1) Home settings shot: Ultra + 85% ---
	home.quality = 3
	home._quality_option.select(3)
	home.res_scale = 0.85
	home._res_slider.value = 0.85
	home._res_label.text = "85%"
	home.dynamic_res = true
	home._dynamic_check.button_pressed = true
	home.fps_booster = true
	home._booster_check.button_pressed = true
	await _wait_s(2.0)
	await _shot("v070_home_settings")
	_log("W3-FINAL: home settings shot taken (Ultra + 85%)")
	# --- Play: build the world (static booster OFF for the shots) ---
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("W3-FINAL: BUILD TIMEOUT after 600s FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("W3-FINAL: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s",
		" named NPCs=", world.npcs.npcs.size(), " peds=", world.npcs.pedestrian_count())
	# High (not Ultra) for the gameplay shots — 25 chunks, faster.
	hud.set_graphics(2, 0.85, false, false)
	_log("W3-FINAL: High applied, peds=", world.npcs.pedestrian_count(),
		" eff_r=", world.streamer.eff_radius(), " chunks=", world.streamer.loaded_count())
	# --- 2) Pedestrian street shot ---
	await _tp(Vector3(0, 0, 1040), 0.0)
	await _wait_s(2.0)
	var dbg: Array = world.npcs.pedestrian_debug()
	var best_i := -1
	var best_d := 1e9
	for i in dbg.size():
		var p: Vector3 = (dbg[i] as Dictionary)["pos"]
		var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length()
		if d < best_d:
			best_d = d
			best_i = i
	_log("W3-FINAL: nearest walker dist=", snappedf(best_d, 0.1), " m")
	if best_i >= 0 and best_d > 40.0:
		var wp: Vector3 = (dbg[best_i] as Dictionary)["pos"]
		var stand := Vector3(wp.x + 10.0, 0, wp.z + 8.0)
		stand.y = world.ground_height(stand.x, stand.z) + 2.0
		var d := Vector2(wp.x - stand.x, wp.z - stand.z)
		player.spawn_at(stand, atan2(-d.x, -d.y))
		player.pitch = -0.05
		player.head.rotation.x = player.pitch
		_log("W3-FINAL: moved to walker at ", wp)
	else:
		var wp2: Vector3 = (dbg[best_i] as Dictionary)["pos"]
		var d2 := Vector2(wp2.x - player.global_position.x, wp2.z - player.global_position.z)
		player.rotation.y = atan2(-d2.x, -d2.y)
		player.yaw = player.rotation.y
		player.pitch = -0.05
		player.head.rotation.x = player.pitch
	await _wait_s(3.0)
	await _shot("v070_pedestrians")
	_log("W3-FINAL: pedestrian shot taken")
	# --- 3) Pause panel graphics shot ---
	main.pause_game()
	await _wait_s(2.0)
	await _shot("v070_pause_settings")
	_log("W3-FINAL: pause settings shot taken")
	main.resume_game()
	await _wait_s(1.0)
	# --- 4) Booster dynamic fall + restore ---
	hud.set_graphics(2, 1.0, true, true)
	_log("W3-FINAL: booster ON dynamic ON start scale=", get_viewport().scaling_3d_scale)
	await _wait_s(11.0)
	_log("W3-FINAL: booster ON dynamic ON after 11s booster_scale=", world.booster_scale,
		" viewport_scale=", get_viewport().scaling_3d_scale, " fps_smooth=", int(world.booster_fps),
		" ", "PASS" if world.booster_scale <= 0.7 else "FAIL (scale did not fall)")
	hud.set_graphics(2, 1.0, false, false)
	await _wait_s(2.0)
	var sc := get_viewport().scaling_3d_scale
	_log("W3-FINAL: booster OFF scale=", sc, " shadows=", world.sun.shadow_enabled,
		" ", "PASS" if is_equal_approx(sc, 1.0) and world.sun.shadow_enabled else "FAIL")
	# --- 5) Pedestrian movement: sample 5, wait 25 s wall, resample ---
	dbg = world.npcs.pedestrian_debug()
	var sample: Array = []
	for i in mini(5, dbg.size()):
		sample.append((dbg[i] as Dictionary)["pos"])
	await _wait_s(25.0)
	dbg = world.npcs.pedestrian_debug()
	var moved := 0
	for i in sample.size():
		var p0: Vector3 = sample[i]
		var p1: Vector3 = (dbg[i] as Dictionary)["pos"]
		var d := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		_log("W3-FINAL: walker ", i, " moved ", snappedf(d, 0.1), " m speed=", (dbg[i] as Dictionary)["speed"])
		if d > 1.0:
			moved += 1
	_log("W3-FINAL: pedestrians moved>1m: ", moved, "/", sample.size(), " respawns=", world.npcs.pedestrian_respawns(),
		" ", "PASS" if moved >= 3 else "FAIL")
	# --- 6) Walk-forward streaming (High radius 2) + mid-walk shot ---
	var fails := 0
	fails += await _walk(Vector3(1, 0, 0), 30, "east", true)
	fails += await _walk(Vector3(0, 0, 1), 20, "south", false)
	var ws: Dictionary = world.streamer.walk_stats()
	_log("W3-FINAL: walk totals pred_loads=", ws["pred_loads"], " behind_unloads=", ws["behind_unloads"])
	_log("W3-FINAL: walk fails=", fails, " ", "PASS" if fails == 0 else "FAIL")
	_log("W3-FINAL: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _walk(dir: Vector3, steps: int, tag: String, take_shot: bool) -> int:
	var fails := 0
	var vel := dir * 6.0
	var r: int = world.streamer.eff_radius()
	# Start the walk at the city centre for the east leg.
	if tag == "east":
		var start := Vector3(0, 0, 1200)
		start.y = world.ground_height(start.x, start.z) + 2.0
		player.spawn_at(start, -1.5708)
		player.pitch = -0.03
		player.head.rotation.x = player.pitch
	for i in steps:
		var pos := player.global_position
		pos += dir * 100.0
		pos.y = world.ground_height(pos.x, pos.z) + 2.0
		player.global_position = pos
		world.streamer.update_streaming(vel)
		await get_tree().process_frame
		if take_shot and i == 12:
			await _shot("v070_walk_ahead")
			_log("W3-FINAL: walk-ahead shot taken at pc=", world.streamer.chunk_of(player.global_position),
				" ahead=", world.streamer.ahead_offset(), " chunks=", str(world.streamer.loaded_chunks()))
		var pc: Vector2i = world.streamer.chunk_of(player.global_position)
		var ahead: Vector2i = world.streamer.ahead_offset()
		var chunks: Array = world.streamer.loaded_chunks()
		var leaked: Array = world.streamer.verify_want()
		var want_ahead: Vector2i = pc + Vector2i(int(dir.x), int(dir.z)) * (r + 1)
		var want_behind: Vector2i = pc - Vector2i(int(dir.x), int(dir.z)) * (r + 1)
		var ahead_ok := true
		if want_ahead.x >= 0 and want_ahead.y >= 0 and want_ahead.x < 8 and want_ahead.y < 8:
			ahead_ok = chunks.has(want_ahead)
		var behind_ok := true
		if want_behind.x >= 0 and want_behind.y >= 0 and want_behind.x < 8 and want_behind.y < 8:
			behind_ok = not chunks.has(want_behind)
		var ok := ahead_ok and behind_ok and leaked.is_empty()
		if not ok:
			fails += 1
		var msg := "W3-FINAL: [%s step %d] pos=(%d,%d) pc=%s ahead=%s nchunks=%d ahead_chunk=%s loaded=%s behind_chunk=%s unloaded=%s leaks=%s %s" % [
			tag, i, int(pos.x), int(pos.z), str(pc), str(ahead), chunks.size(),
			str(want_ahead), str(ahead_ok), str(want_behind), str(behind_ok),
			str(leaked), "PASS" if ok else "FAIL"]
		_log(msg)
	return fails

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(1.5)

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	print("W3-FINAL: saved ", path, " err=", err, " size=", img.get_size())
