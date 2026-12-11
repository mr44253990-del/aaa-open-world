# v1.0.0 FINAL (Worker 6) — REGRESSION-FIX PROBE: Porsche interior
# (camera lower/forward + glass hidden in interior view) and the
# "New Mission" banner (small bottom bar with dark pill).
# Builds the world at Med, enters the Porsche, drives with the
# interior camera, screenshots it; switches to chase (glass must be
# visible again from outside); then fires show_banner and
# screenshots the bar. Judgement is by EYE on the PNGs — the log
# only records the mechanics (glass node counts, camera, banner
# geometry) plus a centre-pixel brightness check on the interior
# shot (windshield must not be black: mean RGB of the upper-centre
# band must clear 0.08, vs ~0.02 black in u4_porsche_interior.png).
# Run (xvfb, WITH tests/godot.lock held):
#   xvfb-run -a -s "-screen 0 1920x1080x24" ~/.local/bin/godot471 \
#     --path . --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/probe_v100_final_fixes.tscn
# Log: tests/probe_v100_final_fixes.log
# Shots: screenshots/v100_final_porsche_interior_fixed.png,
#   screenshots/v100_final_porsche_chase_fixed.png,
#   screenshots/v100_final_banner_fixed.png
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD
var day_night: Node
var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null, i = null, j = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h, i, j]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("FIXES: PASS ", tag, " ", info)
	else:
		_fail += 1
		_log("FIXES: FAIL ", tag, " ", info)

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
	_log("FIXES: shot ", name, " err=", err, " size=", img.get_size())
	_check("shot saved " + name, err == OK)

func _band_mean(img: Image, x0f: float, x1f: float, y0f: float, y1f: float) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var rs := 0.0
	var n := 0
	for y in range(int(h * y0f), int(h * y1f), 8):
		for x in range(int(w * x0f), int(w * x1f), 8):
			var c := img.get_pixel(x, y)
			rs += c.r + c.g + c.b
			n += 1
	return rs / maxf(1.0, float(n))

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_v100_final_fixes.log", FileAccess.WRITE)
	_log("FIXES: started (Porsche interior + banner)")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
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
			_log("FIXES: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit(1)
			return
	_log("FIXES: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	day_night.set_time(10.0)
	await _frames(3)
	# --- Porsche interior ---
	var cm = main.get_node("CarManager")
	var entered: bool = cm.enter_car_by_id("porsche")
	_check("entered Porsche by id", entered)
	var car = cm.get("active_car")
	_check("car manager driving", bool(cm.get("driving")))
	_log("FIXES: porsche window_nodes=", (car.get("window_nodes") as Array).size(),
		" cam_interior=", str(car.data["cam_interior"]))
	_check("glass nodes collected (>=1)", (car.get("window_nodes") as Array).size() >= 1)
	car.set_camera("interior")
	_check("interior camera current", (car.cameras["interior"] as Camera3D).current)
	var glass_hidden := true
	for wn in (car.get("window_nodes") as Array):
		if (wn as Node3D).visible:
			glass_hidden = false
	_check("glass hidden in interior view", glass_hidden)
	cm.set_drive_input(1.0, 0.0, 0.0)
	var top_speed := 0.0
	for i in 90:
		await _frames(1)
		top_speed = maxf(top_speed, float(car.call("speed_kmh")))
		if top_speed > 40.0:
			break
	_log("FIXES: driving top_speed=", snappedf(top_speed, 0.1))
	_check("car reached > 40 km/h while driving", top_speed > 40.0, "top=" + str(snappedf(top_speed, 0.1)))
	await _shot("v100_final_porsche_interior_fixed")
	# Windshield band: upper-centre of the frame (x 35-65%, y 8-30%).
	# In u4_porsche_interior.png this band is the black roof/glass
	# (~0.02 mean). With the glass hidden + camera lower it must
	# show sky/road (mean > 0.08) — else the fix did not work.
	var img := get_viewport().get_texture().get_image()
	var band := _band_mean(img, 0.35, 0.65, 0.08, 0.30)
	_log("FIXES: interior windshield-band mean RGB sum=", snappedf(band, 0.01))
	_check("windshield band not black (mean > 0.08)", band > 0.08, "mean=" + str(snappedf(band, 0.01)))
	# --- Chase: glass must be back ---
	cm.set_drive_input(0.0, 0.0, 1.0)
	await _frames(10)
	car.set_camera("chase")
	var glass_back := true
	for wn in (car.get("window_nodes") as Array):
		if not (wn as Node3D).visible:
			glass_back = false
	_check("glass restored in chase view", glass_back)
	await _shot("v100_final_porsche_chase_fixed")
	cm.exit_car()
	await _frames(3)
	# --- Banner: small bottom bar ---
	_log("FIXES: banner pos=", str(hud._banner_label.position),
		" size=", str(hud._banner_label.custom_minimum_size),
		" font=", str(hud._banner_label.get_theme_font_size("font_size")))
	_check("banner font is 20", hud._banner_label.get_theme_font_size("font_size") == 20)
	_check("banner y is 488 (only clear slot: GET IN label at 525)", absf(hud._banner_label.position.y - 488.0) < 0.5)
	_check("banner width is 720", absf(hud._banner_label.custom_minimum_size.x - 720.0) < 0.5)
	hud.show_banner("✦ New Mission: Welcome to the City", Color(1.0, 0.84, 0.3))
	await _wait_s(1.0)
	await _shot("v100_final_banner_fixed")
	_log("FIXES: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
