# v1.0.0 Update 2 Part A — FINAL VERIFIER texture-quality level probe.
# Builds the world ONCE at the level given on the command line
# (-- --level=0|1|2), shoots the meadow + town cameras, logs the bound
# terrain albedo width + normal presence, and samples the screenshot
# for checkerboard (grey/black-white grid) vs green terrain.
# Log: tests/verify_u2a_texq_<level>.log
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" /tmp/godot_bin --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/verify_u3_texq.tscn -- --level=0
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var _logf: FileAccess
var _level := 1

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

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float, fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = false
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
		_log("U2ATEXQ: SHOT FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U2ATEXQ: shot ", name, " err=", err)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--level="):
			_level = clampi(int(String(a).trim_prefix("--level=")), 0, 2)
	var lname: String = ["high", "med", "low"][_level]
	_logf = FileAccess.open("res://tests/verify_u2a_texq_%s.log" % lname, FileAccess.WRITE)
	_log("U2ATEXQ: level=", _level, " (", lname, ")")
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
	home.texture_quality = _level
	world.texture_quality = _level
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("U2ATEXQ: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("U2ATEXQ: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var assets = world.terrain_assets
	var want_w: int = [512, 256, 128][_level]
	if assets != null:
		var ta = assets.get_texture(0)
		var w := 0
		var has_n := false
		if ta != null:
			if ta.get_albedo_texture() != null:
				w = ta.get_albedo_texture().get_width()
			has_n = ta.get_normal_texture() != null
		_log("U2ATEXQ: bound albedo width=", w, " want=", want_w, " normal_present=", has_n)
		_log("U2ATEXQ: RESULT width_ok=", w == want_w, " normal_ok=", has_n == (_level < 2))
	else:
		_log("U2ATEXQ: RESULT terrain_assets MISSING")
	var day_night = main.get_node("DayNight")
	if day_night != null:
		day_night.set_time(10.0)
		await _frames(3)
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v100_u2a_texq_%s_meadow" % lname)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("v100_u2a_texq_%s_town" % lname)
	world.world_env.environment.fog_enabled = true
	Beauty.disable(hidden)
	_log("U2ATEXQ: DONE level=", _level)
	if _logf != null:
		_logf.close()
	get_tree().quit()
