# v1.0.0 Final (cinematic, W3) — VISUAL probe A: compare shots +
# golden-hour cinematic + beach + bridge + night flashlight.
# Medium, 1920x1080, booster OFF (so the Med effects are on).
# Run (xvfb, WITH the godot.lock held): xvfb-run -a -s "-screen 0 1920x1080x24"
#   godot --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_v100_final_cine.tscn
# Log: tests/probe_v100_final_cine.log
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
		_log("CINE-A: PASS ", tag, " ", info)
	else:
		_fail += 1
		_log("CINE-A: FAIL ", tag, " ", info)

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
		_log("CINE-A: SHOT FAILED ", name)
		_fail += 1
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("CINE-A: shot ", name, " err=", err, " size=", img.get_size())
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

func _sample_rect(x0f: float, y0f: float, x1f: float, y1f: float) -> Array:
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var rs := 0.0
	var gs := 0.0
	var bs := 0.0
	var n := 0
	for y in range(int(h * y0f), int(h * y1f)):
		for x in range(int(w * x0f), int(w * x1f), 4):
			var c := img.get_pixel(x, y)
			rs += c.r
			gs += c.g
			bs += c.b
			n += 1
	if n == 0:
		return [0.0, 0.0, 0.0]
	return [rs / n, gs / n, bs / n]

func _env_log(label: String) -> void:
	var env: Environment = world.world_env.environment
	_log("CINE-A: env[%s] exposure=%.2f white=%.1f fog=%.5f aerial=%.2f volfog=%s ssao=%s glow=%s/%.2f ssr=%s sat=%.2f blur=%.1f beam=%s" % [
		label, env.tonemap_exposure, env.tonemap_white, env.fog_density,
		env.fog_aerial_perspective, str(env.volumetric_fog_enabled),
		str(env.ssao_enabled), str(env.glow_enabled), env.glow_intensity,
		str(env.ssr_enabled), env.adjustment_saturation,
		world.sun.shadow_blur, str(player.flashlight_beam_enabled)])

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_v100_final_cine.log", FileAccess.WRITE)
	_log("CINE-A: started (v1.0.0 Final cinematic, Medium, booster OFF)")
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
			_log("CINE-A: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit(1)
			return
	_log("CINE-A: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# --- cinematic env state at Med, 10:00 ---
	day_night.set_time(10.0)
	await _frames(3)
	_env_log("Med 10:00")
	var env: Environment = world.world_env.environment
	_check("Med: volumetric fog ON", env.volumetric_fog_enabled)
	_check("Med: SSAO ON", env.ssao_enabled)
	_check("Med: glow ON intensity 0.6", env.glow_enabled and is_equal_approx(env.glow_intensity, 0.6))
	_check("Med: SSR OFF", not env.ssr_enabled)
	_check("Med: tonemap white 6.0", is_equal_approx(env.tonemap_white, 6.0))
	_check("Med: aerial perspective 0.35", is_equal_approx(env.fog_aerial_perspective, 0.35))
	_check("Med: flashlight beam enabled", player.flashlight_beam_enabled)
	var cine = main.get_node("Cinematic")
	var cattrs = (cine.get("_cam") as Camera3D).attributes
	_check("cinematic camera has DoF far enabled (Practical attrs)",
		cattrs != null and cattrs is CameraAttributesPractical and cattrs.dof_blur_far_enabled,
		"attrs=" + str(cattrs != null))
	_check("cinematic camera far blur distance 60 (default)",
		cattrs != null and is_equal_approx((cattrs as CameraAttributesPractical).dof_blur_far_distance, 60.0))
	_check("player camera has NO DoF attributes",
		player.camera.attributes == null)
	# --- compare shots: SAME cameras + fog flags as v100_u3 ---
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("compare_v100_final_town")
	await _aim(Vector3(-1850, 0, 1650), -1.57, -0.12, 1.7, false)
	await _shot("compare_v100_final_meadow")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("compare_v100_final_peak")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("compare_v100_final_jungle")
	# --- golden-hour cinematic: orbit + letterbox, 17.8 ---
	day_night.set_time(17.8)
	await _frames(3)
	_env_log("Med 17.8 golden")
	# 17.8 interpolates between the 16.0 (1.05) and 18.0 (0.95)
	# keyframes, so the exact value is 0.96 — check the range, and
	# the blur (3.46 at golden 0.97) the same way.
	_check("golden: exposure in [0.94, 0.98]", env.tonemap_exposure > 0.94 and env.tonemap_exposure < 0.98,
		"exp=" + str(snappedf(env.tonemap_exposure, 0.01)))
	_check("golden: saturation > noon (1.18)", env.adjustment_saturation > 1.15)
	_check("golden: shadow blur softer than noon (> 3.3)", world.sun.shadow_blur > 3.3,
		"blur=" + str(snappedf(world.sun.shadow_blur, 0.01)))
	hud.set_letterbox(true)
	cine.start_golden_orbit(Vector3(0, 0, 1200))
	await _wait_s(4.0)
	await _shot("compare_v100_final_golden")
	cine.stop()
	hud.set_letterbox(false)
	await _frames(2)
	# --- beach people: two sides, sun decides which is lit ---
	day_night.set_time(10.0)
	await _frames(3)
	var bd: Array = world.npcs.beach_debug()
	_log("CINE-A: beach people=", bd.size(), " ", bd)
	_check("beach people spawned (7 = 5 + 2 volley)", bd.size() == 7, "n=" + str(bd.size()))
	# East of the court, looking west at the players + sea beyond.
	await _aim(Vector3(-1720, 0, 2900), 1.57, -0.03, 1.7, false)
	await _shot("v100_final_beach_west")
	# West of the court, looking east (players against the land).
	await _aim(Vector3(-1780, 0, 2900), -1.57, -0.03, 1.7, false)
	await _shot("v100_final_beach_east")
	# --- bridge: east bank looking west along the deck ---
	var rx := -1900.0 + 500.0 * sin(1200.0 / 1400.0) + 250.0 * sin(1200.0 / 520.0 + 1.7)
	var py: float = world.ground_height(rx, 1200.0) + 1.0
	var be: float = world.ground_height(rx + 70.0, 1200.0)
	var bw: float = world.ground_height(rx - 70.0, 1200.0)
	_log("CINE-A: bridge river_x=%.1f place_y=%.2f deck_ends=%.2f banks E=%.2f W=%.2f" % [
		rx, py, py + 19.5, be, bw])
	await _aim(Vector3(rx + 95.0, 0, 1200.0), 1.57, -0.06, 7.0, false)
	await _shot("v100_final_bridge")
	# --- night flashlight: OFF vs ON, pool + beam region ---
	day_night.set_time(23.0)
	player.set_flashlight(false)
	await _aim(Vector3(300, 0, 1400), 0.6, -0.08, 1.7, false)
	# Pool = the warm ellipse on the road ahead (lower-centre);
	# beam region = the air just above the pool, where the visible
	# shaft (cone tilted ~7 deg down, 26 m long) crosses the frame.
	var off_pool: Array = _sample_rect(0.42, 0.62, 0.58, 0.78)
	var off_beam: Array = _sample_rect(0.42, 0.38, 0.58, 0.58)
	await _shot("v100_final_flash_off")
	player.set_flashlight(true)
	await _frames(3)
	var on_pool: Array = _sample_rect(0.42, 0.62, 0.58, 0.78)
	var on_beam: Array = _sample_rect(0.42, 0.38, 0.58, 0.58)
	_log("CINE-A: flash OFF pool=", off_pool, " beam-region=", off_beam)
	_log("CINE-A: flash ON pool=", on_pool, " beam-region=", on_beam)
	_check("flashlight ON brightens the pool", float(on_pool[0]) > float(off_pool[0]) * 1.3,
		"off=" + str(off_pool) + " on=" + str(on_pool))
	_check("flashlight beam brightens the air above the pool", float(on_beam[0]) > float(off_beam[0]) * 1.15,
		"off=" + str(off_beam) + " on=" + str(on_beam))
	_check("flashlight pool is warm (R > B)", float(on_pool[0]) > float(on_pool[2]) * 1.15, "on=" + str(on_pool))
	await _shot("v100_final_night_flashlight")
	player.set_flashlight(false)
	day_night.set_time(10.0)
	_log("CINE-A: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
