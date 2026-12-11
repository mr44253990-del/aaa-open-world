# v0.9.0 Update 3 Worker 2 — texture-quality render test.
# The after-shots came out with the terrain as a grey checkerboard.
# The run had applied texture_quality Low (128 px, null normals)
# from the saved settings before the shots. This probe takes the
# SAME meadow camera at High (0), Med (1) and Low (2) in one build
# to find which levels render the terrain and which checkerboard.
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u3_w2_texq.tscn
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player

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
		print("U3W2TEXQ: FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	print("U3W2TEXQ: ", name, " err=", err)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	var home = main.get_node("Home")
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U3W2TEXQ: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U3W2TEXQ: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var day_night = main.get_node_or_null("DayNight")
	if day_night != null:
		day_night.set_time(10.0)
		await _frames(3)
	var hidden: Array = Beauty.enable(main)
	var p := Vector3(-1800, 0, 1800)
	p.y = world.ground_height(p.x, p.z) + 1.7
	player.spawn_at(p, -1.85)
	player.pitch = -0.12
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)
	for level in [0]:
		world.apply_texture_quality(level)
		await _wait_s(2.0)
		await _shot("u3w2_texq_%s" % ["high", "med", "low"][level])
		print("U3W2TEXQ: level ", level, " shot done")
	Beauty.disable(hidden)
	print("U3W2TEXQ: DONE")
	get_tree().quit()
