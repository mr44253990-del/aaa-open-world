# v0.7.0 W3 — SCREENSHOTS probe.
# 1) home screen with Ultra selected + resolution slider at 85%,
# 2) pedestrians walking on a city street (camera aimed at the
#    nearest walker), 3) pause panel with the full graphics block,
# 4) a walk-forward moment (mid-walk east, road ahead, chunk state
#    logged). Shots: screenshots/v070_home_settings.png,
#    v070_pedestrians.png, v070_pause_settings.png, v070_walk_ahead.png
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	# --- 1) Home settings shot: Ultra + 85% resolution ---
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
	# v0.7.0 W3b: AWAIT the shot — calling _shot() without await let
	# _ready race ahead into play, so the first run captured the
	# loading screen instead of the menu (and the pause shot caught
	# the game AFTER resume). Every shot below is awaited.
	await _shot("v070_home_settings")
	print("W3-SHOT: home settings shot taken (Ultra + 85%)")
	# --- Play: build the world ---
	home.fps_booster = false # static scale for the gameplay shots
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		# v0.7.0 W3: 600 s, not 300 — under CPU contention the build
		# takes 300+ s; on a real timeout quit, never proceed.
		if Time.get_ticks_msec() - t0 > 600000:
			print("W3-SHOT: BUILD TIMEOUT after 600s")
			get_tree().quit()
			return
	print("W3-SHOT: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# High (not Ultra) for the shots — 25 chunks, faster + lighter.
	hud.set_graphics(2, 0.85, false, false)
	print("W3-SHOT: High applied, peds=", world.npcs.pedestrian_count(),
		" eff_r=", world.streamer.eff_radius(), " chunks=", world.streamer.loaded_count())
	# --- 2) Pedestrian street shot: stand next to the nearest walker
	# with a CLEAN body (villager / farmer / boy). The adventurer +
	# craftsman GLBs are dioramas — their fit can sit a walker oddly
	# (the first run's shot caught one crouching figure) — so they
	# are skipped for the proof shot, not hidden: the log names the
	# file of every walker in frame.
	await _tp(Vector3(0, 0, 1040), 0.0)
	await _wait_s(2.0)
	var dbg: Array = world.npcs.pedestrian_debug()
	var best_i := -1
	var best_d := 1e9
	for i in dbg.size():
		var f: String = (dbg[i] as Dictionary)["file"]
		if f == "the_adventurer.glb" or f == "the_noble_craftsman.glb":
			continue
		var p: Vector3 = (dbg[i] as Dictionary)["pos"]
		var d := Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length()
		if d < best_d:
			best_d = d
			best_i = i
	print("W3-SHOT: nearest clean walker dist=", snappedf(best_d, 0.1), " m file=",
		(dbg[best_i] as Dictionary)["file"] if best_i >= 0 else "?")
	if best_i >= 0 and best_d > 40.0:
		# Walkers are scattered over the whole city; stand 12 m from
		# one of them so the shot actually shows people (framing only).
		var wp: Vector3 = (dbg[best_i] as Dictionary)["pos"]
		var stand := Vector3(wp.x + 10.0, 0, wp.z + 8.0)
		stand.y = world.ground_height(stand.x, stand.z) + 2.0
		var d := Vector2(wp.x - stand.x, wp.z - stand.z)
		var yaw := atan2(-d.x, -d.y)
		player.spawn_at(stand, yaw)
		player.pitch = -0.05
		player.head.rotation.x = player.pitch
		print("W3-SHOT: moved to walker at ", wp, " file=", (dbg[best_i] as Dictionary)["file"])
	else:
		var wp2: Vector3 = (dbg[best_i] as Dictionary)["pos"]
		var d2 := Vector2(wp2.x - player.global_position.x, wp2.z - player.global_position.z)
		player.rotation.y = atan2(-d2.x, -d2.y)
		player.yaw = player.rotation.y
		player.pitch = -0.05
		player.head.rotation.x = player.pitch
	await _wait_s(3.0)
	await _shot("v070_pedestrians")
	print("W3-SHOT: pedestrian shot taken")
	# --- 3) Pause panel with the graphics block ---
	main.pause_game()
	await _wait_s(2.0)
	await _shot("v070_pause_settings")
	print("W3-SHOT: pause settings shot taken")
	main.resume_game()
	await _wait_s(1.0)
	# --- 4) Walk-forward moment: walk east INSIDE the city (road
	# ahead, not the pale field at the city edge the first run
	# caught), shoot at x=600 facing east.
	var pos := Vector3(0, 0, 1200)
	pos.y = world.ground_height(pos.x, pos.z) + 2.0
	player.spawn_at(pos, -1.5708) # face east (+X)
	player.pitch = -0.03
	player.head.rotation.x = player.pitch
	for i in 6:
		var p2 := player.global_position
		p2.x += 100.0
		p2.y = world.ground_height(p2.x, p2.z) + 2.0
		player.global_position = p2
		world.streamer.update_streaming(Vector3(6, 0, 0))
		await get_tree().process_frame
	print("W3-SHOT: mid-walk pc=", world.streamer.chunk_of(player.global_position),
		" ahead=", world.streamer.ahead_offset(),
		" chunks=", str(world.streamer.loaded_chunks()),
		" leaks=", str(world.streamer.verify_want()))
	await _wait_s(2.0)
	await _shot("v070_walk_ahead")
	print("W3-SHOT: walk-ahead shot taken")
	print("W3-SHOT: DONE")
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
	world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(1.5)

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	print("W3-SHOT: saved ", path, " err=", err, " size=", img.get_size())
