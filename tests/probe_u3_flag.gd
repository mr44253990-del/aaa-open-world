# v1.0.0 Update 3 Worker 1 — summit FLAG verification shot.
# The summit flag + cairn sit 4.5 m NORTH of the summit viewpoint,
# so the south-facing summit shot never shows them. This probe faces
# NORTH from the summit to prove the flag exists and is visible.
# Log: tests/probe_u3_flag.log ; shot: screenshots/v100_u3_summit_flag.png
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var day_night: Node
var _logf: FileAccess

func _log(s: String) -> void:
	print(s)
	_logf.store_line(s)
	_logf.flush()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_flag.log", FileAccess.WRITE)
	_log("FLAG: probe started (Medium)")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	day_night = main.get_node("DayNight")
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
			_log("FLAG: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("FLAG: world built in %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	day_night.set_time(10.0)
	await _frames(3)
	var hidden: Array = Beauty.enable(main)
	# Summit markers: the TrailMarkers root (children are unnamed
	# primitives: pole, red flag box, 3 cairn stones, sign post,
	# board, label). Log the root + children to prove they exist.
	var markers := world.get_node_or_null("TrailMarkers") as Node3D
	_log("FLAG: TrailMarkers node: %s" % str(markers))
	if markers != null:
		_log("FLAG: TrailMarkers children: %d" % markers.get_child_count())
		for ch in markers.get_children():
			_log("FLAG: child %s at %s" % [ch.get_class(), str((ch as Node3D).position)])
	# Face NORTH from the summit: the flag is 4.5 m ahead.
	var p := Vector3(500, 0, -3400)
	p.y = world.ground_height(p.x, p.z) + 1.7
	player.spawn_at(p, 0.0)
	player.pitch = -0.05
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/v100_u3_summit_flag.png")
	_log("FLAG: shot v100_u3_summit_flag err=%d" % err)
	Beauty.disable(hidden)
	_log("FLAG: DONE")
	_logf.close()
	get_tree().quit()
