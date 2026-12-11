# v0.9.0 Update 3 Worker 2 — shoreline foam verification.
# The eye-level water closeup cannot prove the foam (at a grazing
# angle the whole near water is white from fresnel). This takes a
# steep shot over the shoreline near the water camera so the foam
# band (white) on blue water at the sand edge is visible or not.
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u3_w2_foam.tscn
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
	home.quality = 0
	world.quality = 0
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U3W2FOAM: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U3W2FOAM: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var day_night = main.get_node_or_null("DayNight")
	if day_night != null:
		day_night.set_time(10.0)
		await _frames(3)
	var hidden: Array = Beauty.enable(main)
	# CLOSE eye-level shot over the waterline: 8 m up, just inland of
	# the shore, looking south and slightly down, so the surf/foam
	# band (if it renders) fills the frame instead of being a few
	# pixels at 150 m up.
	var p := Vector3(-1700, world.ground_height(-1700, 2980) + 8.0, 2980)
	player.spawn_at(p, 3.14)
	player.pitch = -0.25
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("U3W2FOAM: FAILED")
	else:
		var err := img.save_png("res://screenshots/u3w2_foam_close.png")
		print("U3W2FOAM: u3w2_foam_close err=", err)
	Beauty.disable(hidden)
	print("U3W2FOAM: DONE")
	get_tree().quit()
