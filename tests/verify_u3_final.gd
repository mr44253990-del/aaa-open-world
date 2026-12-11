# v0.9.0 Update 3 — FINAL VERIFIER probe (independent re-verification).
# One uninterrupted run, Medium geometry, texture quality Med (default).
# Checks: beacon on terrain (peak / lighthouse / jungle-night), night gate
# (daylight block + night complete), time-of-day save round-trip
# (22:00 and 03:30 through the real save/resume path), clean chime
# (real OGG, no synth, no -80 dB mute), flashlight button in-world,
# bound terrain albedo width at Med. Plus the verifier's own shots:
# home, loading, town/meadow/peak/jungle beauty, beach day, water foam,
# night with flashlight on, cinematic mission sweep.
# Log: tests/verify_u3_final.log
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" /tmp/godot_bin --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/verify_u3_final.tscn
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
var day_night: Node
var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null, i = null, j = null, k = null, l = null, m = null, n = null, o = null, p = null) -> void:
	var txt := ""
	for q in [a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p]:
		if q != null:
			txt += str(q) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("VRFY: PASS ", tag, info)
	else:
		_fail += 1
		_log("VRFY: FAIL ", tag, info)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float = 0.0) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(1.5)

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_log("VRFY: SHOT FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("VRFY: shot ", name, " err=", err)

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

func _night_idx(zone: String) -> int:
	for i in range(100, missions.ALL_DEFS.size()):
		var d: Dictionary = missions.ALL_DEFS[i]
		if String(d["type"]) == "night" and String(d.get("zone", "")) == zone:
			return i
	return -1

func _check_beacon(idx: int, label: String) -> void:
	var d: Dictionary = missions.ALL_DEFS[idx]
	var tp := Vector3(d["pos"])
	var ground := world.ground_height(tp.x, tp.z)
	missions._activate(idx)
	await _tp(Vector3(-3500, 0, -3500))
	await _frames(3)
	var b := missions.get("_beacon") as Node3D
	var by := -9999.0
	var vis := false
	if b != null:
		by = b.position.y
		vis = b.visible
	_log("VRFY: [", label, "] idx=", idx, " ground=", ground, " beacon_y=", by, " visible=", vis)
	_check(label + " beacon on terrain (|dy| < 1.0)", absf(by - ground) < 1.0, "beacon_y=" + str(by) + " ground=" + str(ground))
	_check(label + " beacon visible (player far)", vis)

func _saved_hour() -> float:
	var cfg := ConfigFile.new()
	if cfg.load("user://save.cfg") != OK:
		return -99.0
	return float(cfg.get_value("time", "hour", -99.0))

func _round_trip(hour: float, label: String) -> void:
	day_night.set_time(hour)
	await _frames(2)
	var want: float = day_night.hour()
	main._save_now()
	var on_disk := _saved_hour()
	_check(label + " saved hour on disk == live at save", absf(on_disk - want) < 0.01, "disk=" + str(on_disk) + " want=" + str(want))
	day_night.set_time(10.0)
	await _frames(2)
	main._on_play_requested(true)
	await _frames(3)
	var restored: float = day_night.hour()
	_check(label + " resumed hour == saved hour", absf(restored - want) < 0.05, "restored=" + str(restored) + " want=" + str(want))

func _ready() -> void:
	_logf = FileAccess.open("res://tests/verify_u3_final.log", FileAccess.WRITE)
	_log("VRFY: verifier started (Update 3 final, Medium)")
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
	# --- pre-play shots: home menu, then loading screen ---
	await _frames(5)
	await _shot("v090_u3_home_vfy")
	home.show_loading()
	home.set_progress(0.62, "Growing vegetation...")
	await _frames(5)
	await _shot("v090_u3_loading_vfy")
	home.hide_all()
	# --- build at Medium, texture quality Med (default) ---
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("VRFY: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("VRFY: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	missions = world.missions
	# --- bound texture widths at Med (want 256 px albedo) ---
	var assets = world.terrain_assets
	if assets != null:
		var w0 := 0
		var ta = assets.get_texture(0)
		if ta != null and ta.get_albedo_texture() != null:
			w0 = ta.get_albedo_texture().get_width()
		_check("Med bound terrain albedo width == 256", w0 == 256, "w=" + str(w0))
	else:
		_check("terrain_assets present", false)
	# --- beacon ---
	await _check_beacon(3, "peak (500,-3400)")
	await _check_beacon(4, "lighthouse (-1750,2950)")
	var jnight := _night_idx("Jungle")
	_check("jungle night mission found", jnight >= 100, "idx=" + str(jnight))
	if jnight >= 0:
		await _check_beacon(jnight, "night/Jungle")
	# --- night gate (jungle night) ---
	if jnight >= 0:
		missions._activate(jnight)
		var nd: Dictionary = missions.ALL_DEFS[jnight]
		var ntp := Vector3(nd["pos"])
		day_night.set_time(12.0)
		await _frames(2)
		await _tp(ntp)
		await _frames(3)
		_check("night mission NOT completed in daylight", not bool(missions.completed[jnight]) and missions.active_idx == jnight,
			"active_idx=" + str(missions.active_idx))
		day_night.set_time(22.0)
		await _frames(3)
		_check("night mission completes at night (on landmark)", bool(missions.completed[jnight]) and missions.active_idx == jnight + 1,
			"active_idx=" + str(missions.active_idx))
	# --- time save round-trips ---
	await _round_trip(22.0, "22:00")
	await _round_trip(3.5, "03:30")
	day_night.set_time(10.0)
	await _frames(2)
	# --- clean chime (runtime) ---
	var fx: MissionEffects = missions.effects
	_check("effects node exists", fx != null)
	_check("no second chime player", missions.get_node_or_null("MissionRealChime") == null)
	var chime := fx.get_node_or_null("MissionChime") as AudioStreamPlayer if fx != null else null
	_check("MissionChime exists", chime != null)
	if chime != null:
		_check("MissionChime NOT muted", chime.volume_db > -79.0, "vol=" + str(chime.volume_db))
	if fx != null:
		var snds: Dictionary = fx.get("_sounds")
		_check("accept chime is real OGG", snds.get("accept") is AudioStreamOggVorbis)
		_check("progress chime is real OGG", snds.get("progress") is AudioStreamOggVorbis)
		_check("complete chime is real OGG", snds.get("complete") is AudioStreamOggVorbis)
		_check("all three chimes share one recording", snds.get("accept") == snds.get("progress") and snds.get("progress") == snds.get("complete"))
	# --- flashlight button in-world ---
	hud.set_touch_ui(true)
	await _frames(3)
	var touch = hud.touch
	var fbtn: Button = touch.flashlight_button() if touch != null else null
	_check("flashlight button exists in-world", fbtn != null)
	if fbtn != null:
		var gr := fbtn.get_global_rect()
		var vr := get_viewport().get_visible_rect()
		_check("flashlight button on-screen in-world", vr.grow(-1).intersects(gr), "rect=" + str(gr))
		_check("flashlight starts OFF", not player.flashlight_on)
		touch.press_flashlight_button()
		await _frames(2)
		_check("button press turns flashlight ON", player.flashlight_on, "label=" + str(fbtn.text))
		_check("button label reads ON", fbtn.text == "🔦 ON", fbtn.text)
	# --- beauty shots (HUD hidden), day 10:00 ---
	day_night.set_time(10.0)
	await _frames(3)
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("v090_u3_town_vfy")
	_unfog()
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v090_u3_meadow_vfy")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("v090_u3_peak_vfy")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("v090_u3_jungle_vfy")
	Beauty.disable(hidden)
	# normal shots (HUD visible, fog on) — same cameras
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, false)
	await _shot("v090_u3_town_normal_vfy")
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v090_u3_meadow_normal_vfy")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("v090_u3_peak_normal_vfy")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("v090_u3_jungle_normal_vfy")
	hidden = Beauty.enable(main)
	# beach day + foam close-up
	await _aim(Vector3(-1700, 0, 3050), 3.14, -0.15, 1.7, false)
	await _shot("v090_u3_water_foam_vfy")
	await _aim(Vector3(-1750, 0, 2950), 2.6, -0.10, 1.7, false)
	await _shot("v090_u3_beach_vfy")
	# --- night with flashlight ON ---
	day_night.set_time(22.0)
	await _frames(3)
	if not player.flashlight_on:
		touch.press_flashlight_button()
		await _frames(2)
	_check("flashlight still ON at night", player.flashlight_on)
	await _aim(Vector3(300, 0, 1400), 0.6, -0.08, 1.7, false)
	await _shot("v090_u3_night_flashlight_vfy")
	# --- cinematic mission sweep: activate welcome, shoot mid-sweep ---
	day_night.set_time(10.0)
	await _frames(3)
	missions._activate(0)
	await _wait_s(1.5)
	await _shot("v090_u3_cinematic_mission_vfy")
	await _wait_s(2.5)
	Beauty.disable(hidden)
	_log("VRFY: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_log("VRFY: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _unfog() -> void:
	world.world_env.environment.fog_enabled = true
