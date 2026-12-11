# v1.0.0 Final (cinematic, W3) — re-verify probe A2: DoF attributes
# (CameraAttributesPhysical fix) + golden-hour shot retake.
# Medium, 1920x1080, booster OFF.
# Run (xvfb, WITH the godot.lock held): xvfb-run -a -s "-screen 0 1920x1080x24"
#   godot --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_v100_final_cine_a2.tscn
# Log: tests/probe_v100_final_cine_a2.log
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
		_log("CINE-A2: PASS ", tag, " ", info)
	else:
		_fail += 1
		_log("CINE-A2: FAIL ", tag, " ", info)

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
		_log("CINE-A2: SHOT FAILED ", name)
		_fail += 1
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("CINE-A2: shot ", name, " err=", err, " size=", img.get_size())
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

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_v100_final_cine_a2.log", FileAccess.WRITE)
	_log("CINE-A2: started (DoF re-verify + golden retake)")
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
			_log("CINE-A2: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit(1)
			return
	_log("CINE-A2: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# --- DoF attribute checks (the run-1 failure) ---
	var cine = main.get_node("Cinematic")
	var cam := cine.get("_cam") as Camera3D
	var cattrs = cam.attributes
	_check("cinematic camera attributes present", cattrs != null)
	_check("attributes are CameraAttributesPractical", cattrs is CameraAttributesPractical)
	if cattrs is CameraAttributesPractical:
		var prac := cattrs as CameraAttributesPractical
		_check("DoF far enabled", prac.dof_blur_far_enabled)
		_check("DoF far distance 60 (default)", is_equal_approx(prac.dof_blur_far_distance, 60.0))
		_check("DoF far transition 40 (default)", is_equal_approx(prac.dof_blur_far_transition, 40.0))
		_check("DoF near disabled", not prac.dof_blur_near_enabled)
		_check("DoF amount 0.12", is_equal_approx(prac.dof_blur_amount, 0.12))
	_check("player camera has NO DoF attributes", player.camera.attributes == null)
	# Golden orbit sets far blur from the orbit radius (520 at start):
	# blur starts at 520*1.3 = 676 m, ramping over 260 m.
	day_night.set_time(17.8)
	await _frames(3)
	hud.set_letterbox(true)
	cine.start_golden_orbit(Vector3(0, 0, 1200))
	if cattrs is CameraAttributesPractical:
		_check("golden orbit far blur starts past subject (676 m)",
			is_equal_approx((cattrs as CameraAttributesPractical).dof_blur_far_distance, 676.0),
			"far=" + str((cattrs as CameraAttributesPractical).dof_blur_far_distance))
	await _wait_s(4.0)
	await _shot("compare_v100_final_golden")
	cine.stop()
	hud.set_letterbox(false)
	await _frames(2)
	# Peak compare retake (player camera — must be unchanged by the
	# cinematic-camera fix).
	day_night.set_time(10.0)
	await _frames(3)
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("compare_v100_final_peak")
	_log("CINE-A2: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
