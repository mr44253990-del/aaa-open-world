# v0.9.0 Update 3 Worker 2 — minimal terrain-render diagnostic.
# Builds the world at LOW geometry quality (smallest memory) and
# takes ONE meadow shot at whatever texture quality the save gives
# (no texture swaps, to avoid the swap memory spike). Purpose: did
# the headless editor reimport fix the terrain checkerboard?
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u3_w2_min.tscn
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
			print("U3W2MIN: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U3W2MIN: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s texq=", world.texture_quality)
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
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("U3W2MIN: FAILED")
	else:
		var err := img.save_png("res://screenshots/u3w2_min_meadow.png")
		print("U3W2MIN: u3w2_min_meadow err=", err)
	Beauty.disable(hidden)
	print("U3W2MIN: DONE")
	get_tree().quit()
