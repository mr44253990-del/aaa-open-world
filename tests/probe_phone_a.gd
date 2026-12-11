# v1.0.0 Final (Worker 4) — PHONE EVIDENCE probe A: load timing +
# UI structure. Fast: NO world build (that is probe B).
# Measures, with Time.get_ticks_msec():
#   1) load("res://terrain/assets.tres") alone (the 102 MB lead)
#   2) load("res://terrain/material.tres") (60 bytes, control)
#   3) load of one terrain region .res (2.4 MB binary, control)
#   4) load + instantiate scenes/main.tscn (home visible)
# Verifies in code (no guessing):
#   5) HUD process_mode == ALWAYS (pause-trap fix)
#   6) Settings card + pause panel each have a real "X" button
#   7) Resolution slider floors are 0.7 (home + pause)
#   8) Booster floor const == 0.75, Low preset scale == 0.75
# Shots: screenshots/phone_a_home.png, phone_a_settings.png
# Log: tests/probe_phone_a.log
# Run: xvfb-run ~/.local/bin/godot471 --path . --resolution 2408x1080
#   --rendering-driver opengl3 res://tests/probe_phone_a.tscn
extends Node

var _logf: FileAccess
var _fails := 0
var _passes := 0

func _log(s: String) -> void:
	print(s)
	if _logf != null:
		_logf.store_line(s)
		_logf.flush()

func _check(tag: String, ok: bool, detail: String = "") -> void:
	_log("PHONE-A: [" + ("PASS" if ok else "FAIL") + "] " + tag + " " + detail)
	if ok:
		_passes += 1
	else:
		_fails += 1

func _find_button_x(root: Node) -> Button:
	for n in root.get_children():
		if n is Button and (n as Button).text == "X":
			return n
		var b := _find_button_x(n)
		if b != null:
			return b
	return null

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("PHONE-A: shot " + path + " err=" + str(err) + " size=" + str(img.get_size()))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/probe_phone_a.log", FileAccess.WRITE)
	_log("PHONE-A: probe started (window=" + str(get_viewport().get_visible_rect().size) + ")")

	# 1-3: resource load timings (cold: nothing loaded yet).
	var t := Time.get_ticks_msec()
	var mat = load("res://terrain/material.tres")
	var ms_mat := Time.get_ticks_msec() - t
	_log("PHONE-A: LOADTIME load material.tres ms=" + str(ms_mat) + " (60 bytes)")
	t = Time.get_ticks_msec()
	var region = load("res://terrain/terrain3d_00_00.res")
	var ms_region := Time.get_ticks_msec() - t
	_log("PHONE-A: LOADTIME load terrain3d_00_00.res ms=" + str(ms_region) + " (1.8 MB binary)")
	t = Time.get_ticks_msec()
	var assets = load("res://terrain/assets.tres")
	var ms_assets := Time.get_ticks_msec() - t
	var _af := FileAccess.open("res://terrain/assets.tres", FileAccess.READ)
	_log("PHONE-A: LOADTIME load assets.tres ms=" + str(ms_assets) + " (bytes=" + str(_af.get_length() if _af != null else -1) + ")")
	_check("assets.tres loads", assets != null, "ms=" + str(ms_assets))
	_check("material.tres loads", mat != null, "ms=" + str(ms_mat))
	_check("region .res loads", region != null, "ms=" + str(ms_region))
	_log("PHONE-A: RATIO assets/material=" + str(float(maxi(ms_assets, 1)) / float(maxi(ms_mat, 1))))

	# 4: main scene load + instantiate.
	t = Time.get_ticks_msec()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var ms_scene := Time.get_ticks_msec() - t
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	_log("PHONE-A: LOADTIME load main.tscn ms=" + str(ms_scene)
		+ " instantiate+2frames ms=" + str(Time.get_ticks_msec() - t))
	var home = main.get_node("Home")
	var hud = main.get_node("HUD")
	var world = main.get_node("World")
	_check("home visible", home.visible, "")
	_check("world not built yet", not bool(world.get("built")), "")

	# 5: pause-trap fix — HUD must be ALWAYS.
	_check("HUD process_mode ALWAYS", hud.process_mode == Node.PROCESS_MODE_ALWAYS,
		"mode=" + str(hud.process_mode) + " (3=ALWAYS, 0=INHERIT)")
	_check("Main process_mode INHERIT (world stays pausable)",
		main.process_mode == Node.PROCESS_MODE_INHERIT, "mode=" + str(main.process_mode))
	_check("World process_mode INHERIT", world.process_mode == Node.PROCESS_MODE_INHERIT,
		"mode=" + str(world.process_mode))

	# 6: X buttons exist.
	home._show_panel("settings")
	await get_tree().process_frame
	var sx := _find_button_x(home._settings_card)
	_check("settings card has X button", sx != null, "")
	_check("settings card visible", home._settings_card.visible, "")
	if sx != null:
		sx.pressed.emit()
		await get_tree().process_frame
		_check("settings X closes to menu", home._menu_card.visible
			and not home._settings_card.visible, "")
		home._show_panel("settings")
		await get_tree().process_frame
	# Pause panel X (panel built in HUD._build, hidden until pause).
	var px := _find_button_x(hud._pause_wrap)
	_check("pause panel has X button", px != null, "")

	# 7: resolution floors.
	_check("home slider min 0.7", is_equal_approx(home._res_slider.min_value, 0.7),
		"min=" + str(home._res_slider.min_value))
	_check("pause slider min 0.7", is_equal_approx(hud._res_slider.min_value, 0.7),
		"min=" + str(hud._res_slider.min_value))
	_check("save clamp floor 0.7", is_equal_approx(SaveSystem.RES_FLOOR, 0.7),
		"RES_FLOOR=" + str(SaveSystem.RES_FLOOR))

	# 8: booster / Low floors.
	_check("booster floor 0.75", is_equal_approx(World.BOOSTER_MIN_SCALE, 0.75),
		"BOOSTER_MIN_SCALE=" + str(World.BOOSTER_MIN_SCALE))
	_check("Low preset scale 0.75", is_equal_approx(World.LOW_PRESET_SCALE, 0.75),
		"LOW_PRESET_SCALE=" + str(World.LOW_PRESET_SCALE))
	_check("home res_scale default clamp",
		float(home.get("res_scale")) >= 0.7, "res_scale=" + str(home.get("res_scale")))

	# Shots at phone resolution.
	home._show_panel("menu")
	await _shot("phone_a_home")
	home._show_panel("settings")
	await _shot("phone_a_settings")

	_log("PHONE-A: DONE passes=" + str(_passes) + " fails=" + str(_fails))
	_logf.close()
	get_tree().quit()
