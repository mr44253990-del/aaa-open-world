# v0.7.0 W3 — GRAPHICS SETTINGS verification probe.
# Sweeps Low/Med/High/Ultra at the city spawn and measures chunks /
# radius / density / viewport scale / shadows / MSAA / pedestrians /
# frame prims / draws per preset; tests the resolution slider, the
# dynamic-resolution toggle, save/load round-trip, and pedestrian
# movement. Log: tests/e2e_v070_settings.log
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
		_logf.flush() # v0.7.0 W3: survive an OOM kill with a partial log

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v070_settings.log", FileAccess.WRITE)
	_log("W3-SET: settings probe started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	# Clean start: Med + Booster OFF (static numbers, no dynamic scale).
	home.quality = 1
	home.fps_booster = false
	world.quality = 1
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		# v0.7.0 W3: 600 s, not 300 — under CPU contention with other
		# workers the build takes 300+ s, and breaking out early then
		# touching world.npcs (still null) kills the probe with a
		# script error. On a real timeout, quit FAIL, never proceed.
		if Time.get_ticks_msec() - t0 > 600000:
			_log("W3-SET: BUILD TIMEOUT after 600s FAIL")
			if _logf != null:
				_logf.close()
			get_tree().quit()
			return
	_log("W3-SET: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	_log("W3-SET: named NPCs=", world.npcs.npcs.size(), " pedestrians=", world.npcs.pedestrian_count())
	# --- Preset sweep at the city spawn (0,1040), Booster OFF, dynamic OFF ---
	var preset_res := [0.6, 0.8, 1.0, 1.0]
	for q in [0, 1, 2, 3]:
		hud.set_graphics(q, preset_res[q], false, false)
		await _tp(Vector3(0, 0, 1040), 0.0)
		await _measure("preset_q%d" % q)
	# --- Resolution slider: 0.5 on High, Booster OFF ---
	hud.set_graphics(2, 0.5, false, false)
	await _wait_s(2.0)
	var sc := get_viewport().scaling_3d_scale
	_log("W3-SET: slider 0.50 booster OFF viewport_scale=", sc, " ", "PASS" if is_equal_approx(sc, 0.5) else "FAIL")
	# --- Booster ON + dynamic OFF + slider 0.7: scale must STAY 0.7 ---
	hud.set_graphics(2, 0.7, true, false)
	await _wait_s(5.0)
	sc = get_viewport().scaling_3d_scale
	_log("W3-SET: booster ON dynamic OFF slider 0.70 after 5s viewport_scale=", sc,
		" booster_scale=", world.booster_scale, " ", "PASS" if is_equal_approx(sc, 0.7) else "FAIL")
	# --- Booster ON + dynamic ON: scale must FALL on this ~1 fps VM ---
	hud.set_graphics(2, 1.0, true, true)
	_log("W3-SET: booster ON dynamic ON start scale=", get_viewport().scaling_3d_scale)
	await _wait_s(11.0)
	_log("W3-SET: booster ON dynamic ON after 11s booster_scale=", world.booster_scale,
		" viewport_scale=", get_viewport().scaling_3d_scale, " fps_smooth=", int(world.booster_fps),
		" ", "PASS" if world.booster_scale <= 0.7 else "FAIL (scale did not fall)")
	# --- Booster OFF again: static High scale 1.0 must come back ---
	hud.set_graphics(2, 1.0, false, false)
	await _wait_s(2.0)
	sc = get_viewport().scaling_3d_scale
	_log("W3-SET: booster OFF scale=", sc, " shadows=", world.sun.shadow_enabled,
		" ", "PASS" if is_equal_approx(sc, 1.0) and world.sun.shadow_enabled else "FAIL")
	# --- Save / load round-trip of all four settings ---
	SaveSystem.save_settings(3, true, 0.75, false)
	var s := SaveSystem.load_settings()
	var ok_rt := int(s["quality"]) == 3 and bool(s["fps_booster"]) and is_equal_approx(float(s["res_scale"]), 0.75) and not bool(s["dynamic_res"])
	_log("W3-SET: save/load roundtrip quality=%s booster=%s res=%s dyn=%s %s" % [str(s["quality"]), str(s["fps_booster"]), str(s["res_scale"]), str(s["dynamic_res"]), "PASS" if ok_rt else "FAIL"])
	# Restore defaults so the saved file is not left on Ultra for the user.
	SaveSystem.save_settings(1, true, 1.0, true)
	# --- Pedestrian movement: sample 5 walkers, wait 25 s wall
	# (~2.5 s game time at VM ~1 fps / delta ~0.1), resample. ---
	var dbg: Array = world.npcs.pedestrian_debug()
	var sample: Array = []
	for i in mini(5, dbg.size()):
		sample.append((dbg[i] as Dictionary)["pos"])
	_log("W3-SET: pedestrian sample t0=", str(sample))
	await _wait_s(25.0)
	dbg = world.npcs.pedestrian_debug()
	var moved := 0
	for i in sample.size():
		var p0: Vector3 = sample[i]
		var p1: Vector3 = (dbg[i] as Dictionary)["pos"]
		var d := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		_log("W3-SET: walker ", i, " moved ", snappedf(d, 0.1), " m speed=", (dbg[i] as Dictionary)["speed"])
		if d > 1.0:
			moved += 1
	_log("W3-SET: pedestrians moved>1m: ", moved, "/", sample.size(), " respawns=", world.npcs.pedestrian_respawns(),
		" ", "PASS" if moved >= 3 else "FAIL")
	_log("W3-SET: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.5)

func _measure(tag: String) -> void:
	world.streamer.update_streaming()
	await _wait_s(2.0)
	var chunks: Array = world.streamer.loaded_chunks()
	var tot := {"instances": 0, "tris": 0, "nodes": 0}
	for c in chunks:
		var s: Dictionary = world.props.chunk_prop_stats(c.x, c.y)
		tot["instances"] += int(s["instances"])
		tot["tris"] += int(s["tris"])
		tot["nodes"] += int(s["nodes"])
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var msg := "W3-SET: [%s] q=%d eff_r=%d density=%.2f scale=%.2f shadows=%s msaa=%d chunks=%d props inst=%d tris=%d bucket_nodes=%d peds=%d | frame prims=%d draws=%d objs=%d" % [
		tag, hud._gfx_quality, world.streamer.eff_radius(), world.streamer.density_scale,
		get_viewport().scaling_3d_scale, str(world.sun.shadow_enabled), int(get_viewport().msaa_3d),
		chunks.size(), tot["instances"], tot["tris"], tot["nodes"],
		world.npcs.pedestrian_count(), int(prims), int(draws), int(objs)]
	_log(msg)
