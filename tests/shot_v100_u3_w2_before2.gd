# v1.0.0 Update 3 Worker 2 (Part B) — BEFORE pine shots, take 2.
# The first pine cameras (500,-3200 eye 8 / 480,-3180 eye 15) both
# showed only a grass slope: the pine sits 90 m above them on a steep
# face, 48-58 deg above horizontal — above the frame. The grid
# (tests/probe_u3_grid.csv) shows the pine at (544,-3251) sits on a
# flat E-W bench (~250 m from x=450 to x=575 at z=-3250), so the
# working camera is ON the bench looking EAST along it:
#  (a) (480,-3251) yaw -1.57 (due east) pitch +0.10 eye 2.0 — pine
#      64 m ahead, base 6.7 deg up, top 18.6 deg up, flat bench
#      behind the trunk so the 2.5 m float gap reads clearly.
#  (b) (500,-3230) yaw -0.71 pitch +0.70 eye 2.0 — steep up-shot
#      backup (pine base 45 deg up, top 52 deg up).
# UNFIXED code only — run BEFORE the props.gd merge fix.
# Log: tests/shot_v100_u3_w2_before2.log
# Run (xvfb, WITH the godot.lock held): xvfb-run -a -s "-screen 0 1920x1080x24"
#   godot --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/shot_v100_u3_w2_before2.tscn
extends Node

var main: Node
var world: World
var player: Player
var _logf: FileAccess

func _log(s: String) -> void:
	print(s)
	if _logf != null:
		_logf.store_line(s)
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
		_log("U3W2B2: SHOT FAILED " + name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U3W2B2: shot " + name + " err=" + str(err) + " size=" + str(img.get_size()))

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float) -> void:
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
	_logf = FileAccess.open("res://tests/shot_v100_u3_w2_before2.log", FileAccess.WRITE)
	_log("U3W2B2: BEFORE2 run started (v1.0.0 Update 3 W2, Medium)")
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
			_log("U3W2B2: BUILD TIMEOUT")
			get_tree().quit()
			return
	_log("U3W2B2: world built in " + str((Time.get_ticks_msec() - t0) / 1000) + "s")
	_log("U3W2B2: pine ground (544,-3251)=" + str(world.ground_height(544, -3251)) +
		" camA ground (480,-3251)=" + str(world.ground_height(480, -3251)) +
		" camB ground (500,-3230)=" + str(world.ground_height(500, -3230)))
	# (a) bench shot along the flat E-W bench, looking east at the pine
	await _aim(Vector3(480, 0, -3251), -1.57, 0.10, 2.0)
	await _shot("v100_u3_veg_pine_before")
	# (b) steep up-shot backup
	await _aim(Vector3(500, 0, -3230), -0.71, 0.70, 2.0)
	await _shot("v100_u3_veg_pine_before_b")
	_log("U3W2B2: BEFORE2 done")
	get_tree().quit()
