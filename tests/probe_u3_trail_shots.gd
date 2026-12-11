# v1.0.0 Update 3 Worker 1 — summit trail SCREENSHOTS (full game).
# Medium geometry, texture quality Med (default), day 10:00.
# Shots: summit view (south vista), 2 trail viewpoints, and a fog-off
# peak compare shot from the SAME camera as compare_v100_u1_peak.png
# (500,-2800, eye 25 m, yaw 0) so the striped-cliff-wall fix can be
# judged honestly against the old frame.
# Log: tests/probe_u3_trail_shots.log
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" /tmp/godot_bin --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u3_trail_shots.tscn
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var day_night: Node
var _logf: FileAccess

func _log(a, b = null, c = null, d = null, e = null) -> void:
	var txt := ""
	for q in [a, b, c, d, e]:
		if q != null:
			txt += str(q) + " "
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
		_log("SHOTS: SHOT FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("SHOTS: shot ", name, " err=", err)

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

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_trail_shots.log", FileAccess.WRITE)
	_log("SHOTS: trail shots probe started (Medium)")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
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
			_log("SHOTS: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("SHOTS: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	day_night.set_time(10.0)
	await _frames(3)
	var hidden: Array = Beauty.enable(main)
	# Summit view: from the top, looking SOUTH down the valley vista.
	await _aim(Vector3(500, 0, -3400), PI, -0.15, 1.7)
	await _shot("v100_u3_summit")
	# Trail viewpoint 1 (west turn, mid-climb): look south down the face.
	await _aim(Vector3(-600, 0, -2325), PI, -0.10, 1.7)
	await _shot("v100_u3_trail_view1")
	# Trail viewpoint 2 (high west turn): look south down the trail.
	await _aim(Vector3(-900, 0, -2950), PI, -0.10, 1.7)
	await _shot("v100_u3_trail_view2")
	# Fog-off peak compare shot: SAME camera as the v100_u1 peak
	# compare (500,-2800, eye 25 m, yaw 0, pitch 0.08) — fog off AND
	# clouds hidden, so the cliff face is judged on the terrain,
	# not on weather. (The v100_u1 frame was a white haze: fog +
	# a cloud billboard parked in front of the peak.)
	world.world_env.environment.fog_enabled = false
	var clouds := world.get_node_or_null("Clouds") as Node3D
	if clouds != null:
		clouds.visible = false
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0)
	await _shot("v100_u3_peak_fogoff")
	if clouds != null:
		clouds.visible = true
	world.world_env.environment.fog_enabled = true
	Beauty.disable(hidden)
	_log("SHOTS: DONE")
	_logf.close()
	get_tree().quit()
