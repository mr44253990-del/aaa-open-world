# v1.0.0 Final (cinematic, W3) — VISUAL probe B: Porsche interior
# while driving (HUD compass + speed must follow the LIVE car) +
# Low-preset guardrail probe (all expensive effects off, still renders).
# Medium first, then Low + FPS Booster ON. 1920x1080.
# Run (xvfb, WITH the godot.lock held): xvfb-run -a -s "-screen 0 1920x1080x24"
#   godot --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_v100_final_cine_b.tscn
# Log: tests/probe_v100_final_cine_b.log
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
		_log("CINE-B: PASS ", tag, " ", info)
	else:
		_fail += 1
		_log("CINE-B: FAIL ", tag, " ", info)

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
		_log("CINE-B: SHOT FAILED ", name)
		_fail += 1
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("CINE-B: shot ", name, " err=", err, " size=", img.get_size())
	if err == OK:
		_pass += 1
	else:
		_fail += 1

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float, fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = false
	else:
		world.world_env.environment.fog_enabled = true
	var p := pos
	if eye > 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)

func _env_log(label: String) -> void:
	var env: Environment = world.world_env.environment
	_log("CINE-B: env[%s] volfog=%s ssao=%s glow=%s ssr=%s beam=%s shadows=%s" % [
		label, str(env.volumetric_fog_enabled), str(env.ssao_enabled),
		str(env.glow_enabled), str(env.ssr_enabled),
		str(player.flashlight_beam_enabled), str(world.sun.shadow_enabled)])

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_v100_final_cine_b.log", FileAccess.WRITE)
	_log("CINE-B: started (Porsche drive + Low guardrail)")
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
			_log("CINE-B: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit(1)
			return
	_log("CINE-B: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	day_night.set_time(10.0)
	await _frames(3)
	# --- Porsche: enter, interior camera, drive ---
	var cm = main.get_node("CarManager")
	var entered: bool = cm.enter_car_by_id("porsche")
	_check("entered Porsche by id", entered)
	var car = cm.get("active_car")
	_check("car manager driving", bool(cm.get("driving")))
	car.set_camera("interior")
	_check("interior camera current", (car.cameras["interior"] as Camera3D).current)
	cm.set_drive_input(1.0, 0.0, 0.0)
	var top_speed := 0.0
	var seen_label := ""
	for i in 90:
		await _frames(1)
		top_speed = maxf(top_speed, float(car.call("speed_kmh")))
		if top_speed > 40.0:
			break
	seen_label = hud._fps_label.text
	var compass_txt: String = hud._compass_label.text
	_log("CINE-B: driving top_speed=", snappedf(top_speed, 0.1),
		" fps_label='", seen_label, "' compass='", compass_txt, "'")
	_check("car reached > 40 km/h while driving", top_speed > 40.0, "top=" + str(snappedf(top_speed, 0.1)))
	# The HUD fps line must show the LIVE car speed (not 0) and the
	# compass must show a live heading (not the stale walk heading).
	# NOTE (probe B run 1): the label only refreshes every 0.5 s
	# (hud.gd _fps_accum >= 0.5), so a label read the instant the
	# car crosses 40 km/h lags the car badly during hard
	# acceleration (run 1: label 16 vs car 46.5 — both live, just
	# different instants). Wait for two refreshes with the throttle
	# still on, then compare label and car speed at the SAME moment.
	await _wait_s(1.0)
	seen_label = hud._fps_label.text
	compass_txt = hud._compass_label.text
	_log("CINE-B: after 1 s settle: fps_label='", seen_label, "' compass='", compass_txt, "'")
	var hud_speed := 0.0
	if "km/h" in seen_label:
		var parts: PackedStringArray = seen_label.split("km/h")
		# "FPS 7  •  151 km/h  •  Med 100%" -> number before "km/h"
		var toks: PackedStringArray = parts[0].split(" ")
		for ti in range(toks.size() - 1, -1, -1):
			if toks[ti] != "":
				hud_speed = float(toks[ti])
				break
	var car_now := float(car.call("speed_kmh"))
	_log("CINE-B: HUD speed parsed=", hud_speed, " car speed now=", snappedf(car_now, 0.1))
	_check("HUD fps line shows live car speed (> 20 km/h)", hud_speed > 20.0,
		"hud=" + str(hud_speed))
	_check("HUD speed tracks live car speed (|hud - car| < 15)",
		absf(hud_speed - car_now) < 15.0,
		"hud=" + str(hud_speed) + " car=" + str(snappedf(car_now, 0.1)))
	await _shot("v100_final_porsche_interior")
	# Stop the car, exit, back to walking.
	cm.set_drive_input(0.0, 0.0, 1.0)
	await _frames(10)
	cm.exit_car()
	await _frames(3)
	# --- Low preset + FPS Booster ON: guardrails ---
	hud.set_graphics(0, 0.6, true, true, 1)
	await _frames(5)
	_env_log("Low + Booster")
	var env: Environment = world.world_env.environment
	_check("Low: volumetric fog OFF", not env.volumetric_fog_enabled)
	_check("Low: SSAO OFF", not env.ssao_enabled)
	_check("Low: glow OFF", not env.glow_enabled)
	_check("Low: SSR OFF", not env.ssr_enabled)
	_check("Low: flashlight beam OFF", not player.flashlight_beam_enabled)
	_check("Low: sun shadows OFF (booster)", not world.sun.shadow_enabled)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("v100_final_low_town")
	# Low still renders: the shot must not be black / checkerboard.
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var rs := 0.0
	var n := 0
	for y in range(int(h * 0.3), int(h * 0.7), 8):
		for x in range(int(w * 0.3), int(w * 0.7), 8):
			var c := img.get_pixel(x, y)
			rs += c.r + c.g + c.b
			n += 1
	var mean := rs / maxf(1.0, float(n))
	_log("CINE-B: Low town centre mean RGB sum=", snappedf(mean, 0.01))
	_check("Low town renders (not black, mean > 0.15)", mean > 0.15, "mean=" + str(snappedf(mean, 0.01)))
	_log("CINE-B: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
