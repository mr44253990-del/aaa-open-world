# v0.9.0 Update 3 (Worker 3) — WORLD probe: flashlight touch button
# + mission cinematic + 3D home orbit, on the REAL main scene.
#  1) Build the world at Low (fast) via Main._on_play_requested.
#  2) FLASHLIGHT: hud.set_touch_ui(true) -> the 🔦 button is visible;
#     press_flashlight_button() toggles player.flashlight_on and the
#     real SpotLight3D energy 0.0 <-> 3.0, label OFF <-> ON; press
#     again to prove it toggles back. Shot: v090_u3_flashlight_button.
#  3) MISSION CINEMATIC (real hook): missions._activate(active_idx)
#     with controls enabled must start the cinematic sweep (camera
#     takeover); shot v090_u3_cinematic_mission mid-sweep; then
#     finish_now() restores the player camera. Then
#     missions._complete_active() must start the complete sweep too.
#  4) HOME ORBIT: main.quit_to_home() starts the slow 3D orbit
#     behind the menu (home.set_cinematic_3d(true)); bonus shot
#     v090_u3_cinematic_home_3d.png.
# Log: tests/probe_u3_world.log. Wall-clock build cap 360 s (VM
# frames are slow; the build is polled, never awaited blindly).
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" /tmp/godot_bin
#   --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u3_world.tscn
extends Node

var _logf: FileAccess
var _pass := 0
var _fail := 0
var main: Node
var world: World
var player: Player
var hud: HUD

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

func _check(tag: String, ok: bool, detail: String = "") -> void:
	_log("U3WORLD: [", "PASS" if ok else "FAIL", "] ", tag, " ", detail)
	if ok:
		_pass += 1
	else:
		_fail += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _wait_wall(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	var sz := img.get_size()
	_log("U3WORLD: shot ", path, " err=", err, " size=", sz)
	_check("screenshot " + name, err == OK and sz.x == 1920 and sz.y == 1080, str(sz))

func _flash_energy() -> float:
	var fl = player.get("_flashlight")
	if fl == null:
		return -1.0
	return float(fl.get("light_energy"))

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_world.log", FileAccess.WRITE)
	_log("U3WORLD: probe started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await _frames(3)
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	_check("cinematic node exists", main.get("cinematic") != null)
	home.quality = 0
	home.fps_booster = false
	home.res_scale = 0.8
	# Build at Low. _on_play_requested awaits world.build internally;
	# poll world.built on a wall clock so a slow VM cannot hang us.
	main._on_play_requested(false)
	var built := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 360000:
		await get_tree().process_frame
		if world.built:
			built = true
			break
	_log("U3WORLD: build waited ", (Time.get_ticks_msec() - t0) / 1000, " s, built=", built)
	_check("world built (Low)", built)
	if not built:
		_log("U3WORLD: SUMMARY pass=", _pass, " fail=", _fail, " (build timeout — world steps skipped)")
		_logf.close()
		get_tree().quit(1)
		return
	await _frames(3)
	_check("missions got the cinematic", world.missions != null and world.missions.cinematic == main.cinematic)
	_check("player controls on after play", player.controls_enabled)

	# --- 2) FLASHLIGHT touch button ---
	hud.set_touch_ui(true)
	await _frames(3)
	var touch = hud.touch
	_check("touch controls exist", touch != null)
	var fbtn: Button = touch.flashlight_button() if touch != null else null
	_check("flashlight button exists", fbtn != null)
	_check("flashlight button visible with touch UI", fbtn != null and fbtn.visible)
	# v0.9.0 U3: absolute canvas position (top-left anchor + viewport
	# math — TouchControls has size (0,0), so bottom-right anchoring
	# lands off-screen). 1280x720 design space: (780, 276).
	_check("flashlight button placed in clear view", fbtn != null and fbtn.position == Vector2(780, 276),
		"pos=" + str(fbtn.position) if fbtn != null else "")
	_check("flashlight starts OFF", not player.flashlight_on and is_equal_approx(_flash_energy(), 0.0),
		"on=" + str(player.flashlight_on) + " energy=" + str(_flash_energy()))
	touch.press_flashlight_button()
	await _frames(2)
	_check("button press turns flashlight ON", player.flashlight_on and is_equal_approx(_flash_energy(), 3.0),
		"on=" + str(player.flashlight_on) + " energy=" + str(_flash_energy()))
	_check("button label reads ON", fbtn.text == "🔦 ON", fbtn.text)
	await _shot("v090_u3_flashlight_button")
	touch.press_flashlight_button()
	await _frames(2)
	_check("button press turns flashlight OFF again", not player.flashlight_on and is_equal_approx(_flash_energy(), 0.0),
		"on=" + str(player.flashlight_on) + " energy=" + str(_flash_energy()))
	_check("button label reads OFF", fbtn.text == "🔦 OFF", fbtn.text)
	# F key and button share the light: F toggles it back on, and the
	# button label must follow (proves the per-frame sync).
	player.toggle_flashlight()
	await _frames(2)
	_check("F-key toggle syncs button label", player.flashlight_on and fbtn.text == "🔦 ON", fbtn.text)
	player.toggle_flashlight()
	await _frames(2)

	# --- 3) MISSION CINEMATIC via the real hook ---
	var cine = main.cinematic
	var missions = world.missions
	missions._activate(missions.active_idx)
	await _frames(3)
	_check("accept starts cinematic sweep", cine.is_playing() and cine.current_mode() == "sweep",
		"playing=" + str(cine.is_playing()) + " mode=" + cine.current_mode())
	_check("cinematic camera is current", cine._cam.current)
	await _frames(3)
	await _shot("v090_u3_cinematic_mission")
	cine.finish_now()
	await _frames(2)
	_check("sweep restores player camera", player.get_node("Head/Camera3D").current and not cine.is_playing())
	_check("player controls restored after sweep", player.controls_enabled)
	missions._complete_active()
	await _frames(3)
	_check("complete starts cinematic sweep", cine.is_playing() and cine.current_mode() == "sweep",
		"playing=" + str(cine.is_playing()))
	cine.finish_now()
	await _frames(2)
	_check("complete sweep restores player camera", player.get_node("Head/Camera3D").current)

	# --- 4) HOME ORBIT behind the menu ---
	main.quit_to_home()
	await _frames(3)
	_check("quit_to_home starts home orbit", cine.is_playing() and cine.current_mode() == "orbit",
		"mode=" + cine.current_mode())
	_check("home is in 3D cinematic mode", bool(home.get("_cine_3d")))
	await _frames(3)
	await _shot("v090_u3_cinematic_home_3d")
	cine.stop()

	_log("U3WORLD: SUMMARY pass=", _pass, " fail=", _fail)
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
