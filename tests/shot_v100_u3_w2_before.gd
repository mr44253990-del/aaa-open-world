# v1.0.0 Update 3 Worker 2 (Part B) — BEFORE shots for the vegetation fixes.
# Taken with the CURRENT (unfixed) code, so each fixed spot has a
# before/after pair at the same camera. Medium, 1920x1080.
# Shots:
#  1. v100_u3_veg_pine_before   — floating pine_tree (mountain, (544,-3251))
#  2. v100_u3_veg_willow_before — floating willow_tree (river bank, (-1779,1670))
#  3. v100_u3_veg_meadow_old_before — old meadow compare camera (-1800,1800)
#  4. v100_u3_veg_jungle_before — jungle compare camera (-2400,-1300), eye 12
#  5. v100_u3_veg_jungle_topdown_before — straight down over the jungle
#     camera ground, to map the pale seam patch's shape/extent
# Log: tests/shot_v100_u3_w2_before.log
# Run (xvfb): xvfb-run -a -s "-screen 0 1920x1080x24" godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/shot_v100_u3_w2_before.tscn
extends Node

var main: Node
var world: World
var player: Player
var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null) -> void:
	var txt := ""
	for p in [a, b, c, d]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_log("U3W2SHOT: SHOT FAILED ", name)
		_fail += 1
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U3W2SHOT: shot " + name + " err=" + str(err) + " size=" + str(img.get_size()))
	if err == OK:
		_pass += 1
	else:
		_fail += 1

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float, fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = false
	else:
		world.world_env.environment.fog_enabled = true
	var p := pos
	if eye > 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/shot_v100_u3_w2_before.log", FileAccess.WRITE)
	_log("U3W2SHOT: BEFORE run started (v1.0.0 Update 3 W2, Medium)")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("U3W2SHOT: BUILD TIMEOUT")
			get_tree().quit()
			return
	_log("U3W2SHOT: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# 1. floating pine (mountain) — pine at (544,257,-3251), camera SW of it
	await _aim(Vector3(530, 0, -3235), -0.72, -0.05, 2.0, false)
	await _shot("v100_u3_veg_pine_before")
	# 2. floating willow (river bank) — willow at (-1779,10.9,1670)
	await _aim(Vector3(-1795, 0, 1655), -2.32, -0.05, 1.7, false)
	await _shot("v100_u3_veg_willow_before")
	# 3. old meadow compare camera (playground posts in frame)
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v100_u3_veg_meadow_old_before")
	# 4. jungle compare camera (canopy shreds in the sky)
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("v100_u3_veg_jungle_before")
	# 5. jungle top-down over the camera ground (seam patch map)
	await _aim(Vector3(-2400, 0, -1300), 0.0, -1.5, 150.0, false)
	await _shot("v100_u3_veg_jungle_topdown_before")
	_log("U3W2SHOT: BEFORE done pass=", _pass, " fail=", _fail)
	get_tree().quit()
