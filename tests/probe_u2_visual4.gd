# v1.0.0 Update 2 Part B — VISUAL FIXES, round 4 (final).
# Proves the _take_photo yaw fix: _apply_look() now turns the
# camera south (setting player.yaw alone did nothing — the
# compass said S 180° while the camera still faced north).
#   * viewpoint photo via the real interact path -> stddev must
#     be > 0.17 (a vista, not the old 0.14-0.16 blur) and clouds
#     must be visible again afterwards
#   * viewpoint Beauty shot from (500,-3450) pitch -0.35
#     (stone circle + vista; clouds hidden for this one shot,
#     as for the photo)
#   * playground re-shoot with a wider camera so the swing is
#     fully in frame with the ball + goal
# NOTE: no update_streaming() calls — the summit teleport +
# streamer rebuild killed the visual3 probe at the 480 s cap.
# Terrain + activity meshes are global and render regardless.
# Shots: screenshots/v100_u2d_viewpoint.png,
#   v100_u2d_playground.png (+ v100_u2_photo_1.png re-taken)
# Log: tests/probe_u2_visual4.log
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
var acts: Node
var _logf: FileAccess
var _pass := 0
var _fail := 0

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

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("U2BV4: PASS ", tag, info)
	else:
		_fail += 1
		_log("U2BV4: FAIL ", tag, info)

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
	await _wait_s(1.2)

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U2BV4: shot ", name, " err=", err, " size=", img.get_size())
	_check("screenshot saved " + name, err == OK and img.get_size() == Vector2i(1920, 1080))

func _aim(from: Vector3, to: Vector3, eye: float = 1.7, pitch: float = -0.08) -> void:
	var p := from
	if eye >= 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	var d := (to - p)
	d.y = 0.0
	var yaw := atan2(-d.x, -d.z)
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = pitch
	await _wait_s(1.5)

func _img_stddev(path: String) -> float:
	var img := Image.load_from_file(path)
	if img == null:
		return -1.0
	var n := 0
	var sum := 0.0
	var sumsq := 0.0
	var w := img.get_width()
	var h := img.get_height()
	for y in range(0, h, 37):
		for x in range(0, w, 37):
			var c := img.get_pixel(x, y)
			var lum := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			sum += lum
			sumsq += lum * lum
			n += 1
	var mean := sum / n
	var varr := sumsq / n - mean * mean
	return sqrt(maxf(varr, 0.0))

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u2_visual4.log", FileAccess.WRITE)
	_log("U2BV4: VERIFY started (visual fixes round 4)")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await _frames(3)
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var cm = main.get_node("CarManager")
	var home = main.get_node("Home")
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not (world.built and cm.is_setup()):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("U2BV4: BUILD TIMEOUT")
			_finish()
			return
	_log("U2BV4: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	missions = world.missions
	acts = world.activities
	missions.gold = 50

	# --- 1. VIEWPOINT photo via the real interact path ---
	var clouds := world.get_node_or_null("Clouds") as Node3D
	await _tp(Vector3(500, 0, -3400), 0.0)
	hud._on_interact_pressed()
	await _frames(5)
	_check("viewpoint photo retaken", acts.photos_taken == 1, "photos=" + str(acts.photos_taken))
	var sd := _img_stddev("res://screenshots/v100_u2_photo_1.png")
	_log("U2BV4: photo luminance stddev=", sd, " (blur photos scored 0.14-0.16)")
	_check("viewpoint photo is a real vista, not a blur (stddev > 0.17)", sd > 0.17, "stddev=" + str(sd))
	_check("clouds restored after photo", clouds.visible, "visible=" + str(clouds.visible))

	# --- 2. VIEWPOINT Beauty shot: high north camera, circle + vista ---
	clouds.visible = false
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(500, 0, -3450), Vector3(500, 0, -3300), 3.0, -0.35)
	await _shot("v100_u2d_viewpoint")
	Beauty.disable(hidden)
	clouds.visible = true

	# --- 3. PLAYGROUND re-shoot: swing + ball + goal all in frame ---
	hidden = Beauty.enable(main)
	await _aim(Vector3(-1812, 0, 1772), Vector3(-1785, 0, 1795), 2.5, -0.10)
	await _shot("v100_u2d_playground")
	Beauty.disable(hidden)
	_finish()

func _finish() -> void:
	_log("U2BV4: SUMMARY pass=" + str(_pass) + " fail=" + str(_fail))
	_log("U2BV4: DONE fails= ", _fail)
	if _logf != null:
		_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
