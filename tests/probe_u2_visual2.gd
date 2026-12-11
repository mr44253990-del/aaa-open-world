# v1.0.0 Update 2 Part B — VISUAL FIXES, round 2 (re-shoots).
# After the round-1 review (v100_u2b_*.png):
#   * market signs were one ~28 m line — now two lines, ~0.5 m
#     letters (activities.gd _sign 48 px / 0.01)
#   * bazaar shot was blocked by a lantern — re-shoot from the
#     south, straight at the fruit stall
#   * playground ball/goal were too far/small — re-shoot close
#   * viewpoint photo faced NORTH into the snow slope (pale blur
#     both takes) — _take_photo now turns the player SOUTH first;
#     this probe re-takes the photo and checks its pixels are a
#     real vista (luminance stddev), not a uniform blur
#   * viewpoint Beauty shot re-taken from south of the circle,
#     looking north at the stone circle + sign + summit
# Shots: screenshots/v100_u2c_bazaar.png,
#   v100_u2c_playground.png, v100_u2c_viewpoint.png
#   (+ v100_u2_photo_1.png re-taken, south-facing)
# Log: tests/probe_u2_visual2.log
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
		_log("U2BV2: PASS ", tag, info)
	else:
		_fail += 1
		_log("U2BV2: FAIL ", tag, info)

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
		world.streamer.update_streaming()
	await _wait_s(1.2)

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U2BV2: shot ", name, " err=", err, " size=", img.get_size())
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
	if world.streamer != null:
		world.streamer.update_streaming()
	await _wait_s(1.5)

# Luminance stddev of a saved PNG (sampled). A uniform blur photo
# scores < 8; a real vista with sky/ground/snow scores > 20.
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
	_logf = FileAccess.open("res://tests/probe_u2_visual2.log", FileAccess.WRITE)
	_log("U2BV2: VERIFY started (visual fixes round 2)")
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
			_log("U2BV2: BUILD TIMEOUT")
			_finish()
			return
	_log("U2BV2: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	missions = world.missions
	acts = world.activities
	missions.gold = 50

	# --- 1. BAZAAR re-shoot: from the south, straight at the fruit stall ---
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(2860, 0, 1162), Vector3(2860, 0, 1142), 1.7, -0.05)
	await _shot("v100_u2c_bazaar")
	Beauty.disable(hidden)

	# --- 2. PLAYGROUND re-shoot: close, ball + goal + swing in frame ---
	hidden = Beauty.enable(main)
	await _aim(Vector3(-1800, 0, 1782), Vector3(-1780, 0, 1795), 2.5, -0.10)
	await _shot("v100_u2c_playground")
	Beauty.disable(hidden)

	# --- 3. VIEWPOINT photo: now faces south at the vista ---
	await _tp(Vector3(500, 0, -3400), 0.0)
	hud._on_interact_pressed()
	await _frames(5)
	_check("viewpoint photo retaken (south-facing)", acts.photos_taken == 1, "photos=" + str(acts.photos_taken))
	var sd := _img_stddev("res://screenshots/v100_u2_photo_1.png")
	_log("U2BV2: photo luminance stddev=", sd)
	_check("viewpoint photo is a real vista, not a blur (stddev > 20)", sd > 20.0, "stddev=" + str(sd))

	# --- 4. VIEWPOINT Beauty shot: south of the circle, looking north ---
	hidden = Beauty.enable(main)
	await _aim(Vector3(500, 0, -3360), Vector3(500, 0, -3420), 3.0, 0.10)
	await _shot("v100_u2c_viewpoint")
	Beauty.disable(hidden)
	_finish()

func _finish() -> void:
	_log("U2BV2: SUMMARY pass=" + str(_pass) + " fail=" + str(_fail))
	_log("U2BV2: DONE fails= ", _fail)
	if _logf != null:
		_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
