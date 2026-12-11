# v1.0.0 Update 2 Part B — PHOTO LAG experiment.
# The summit renders fine (v100_u2d_diag_summit.png, clear vista
# from the same camera spot) yet every _take_photo capture is a
# blue blur. The one untested difference: the photo is captured
# 2 frames after a yaw/pitch change, while the clear shots were
# taken 3 s after spawn. This probe mimics the photo path exactly
# (teleport, set yaw=PI + pitch=-0.15, wait 2 frames, capture),
# then waits 3 s and captures again.
# Shots: screenshots/v100_u2d_photo_2f.png,
#   v100_u2d_photo_3s.png
# Log: tests/probe_u2_photo_lag.log
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD
var _logf: FileAccess

func _log(a, b = null, c = null, d = null, e = null, f = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f]:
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
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U2LAG: shot ", name, " err=", err)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u2_photo_lag.log", FileAccess.WRITE)
	_log("U2LAG: started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await _frames(3)
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var cm = main.get_node("CarManager")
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
			_log("U2LAG: BUILD TIMEOUT")
			_finish()
			return
	_log("U2LAG: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	# Teleport to the summit facing north, wait, then do EXACTLY
	# what _take_photo does: yaw=PI, pitch=-0.15.
	var pos := Vector3(500, world.ground_height(500, -3400) + 2.0, -3400)
	player.spawn_at(pos, 0.0)
	await _wait_s(3.0)
	player.yaw = PI
	player.pitch = -0.15
	player.head.rotation.x = -0.15
	_log("U2LAG: yaw/pitch set (as _take_photo does), capturing in 2 frames")
	await _shot("v100_u2d_photo_2f")
	await _wait_s(3.0)
	await _shot("v100_u2d_photo_3s")
	_finish()

func _finish() -> void:
	_log("U2LAG: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()
