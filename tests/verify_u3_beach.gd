# v0.9.0 Update 3 — FINAL VERIFIER beach re-shoot.
# The verifier's first beach shot put the camera at (-1750,2950) — the
# lighthouse's own coordinates — so the frame was the inside of the
# lighthouse (black). This probe shoots the beach from clear water-side
# spots instead: the shoreline + lighthouse from the south-east, and
# the beach people from the south-west.
# Shots: screenshots/v090_u3_beach_vfy.png (overwritten, good),
#   screenshots/v090_u3_beach_people_vfy.png
# Log: tests/verify_u3_beach.log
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

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float) -> void:
	var p := pos
	if eye > 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("BEACH: SHOT FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	print("BEACH: shot ", name, " err=", err)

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
			print("BEACH: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("BEACH: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var day_night = main.get_node("DayNight")
	if day_night != null:
		day_night.set_time(10.0)
		await _frames(3)
	var hidden: Array = Beauty.enable(main)
	# South-east of the lighthouse, looking north-west at the beach + lighthouse.
	await _aim(Vector3(-1500, 0, 3150), 2.4, -0.08, 1.7)
	await _shot("v090_u3_beach_vfy")
	# South-west, looking north-east along the beach (beach people area).
	await _aim(Vector3(-1950, 0, 3100), -2.2, -0.08, 1.7)
	await _shot("v090_u3_beach_people_vfy")
	Beauty.disable(hidden)
	print("BEACH: DONE")
	get_tree().quit()
