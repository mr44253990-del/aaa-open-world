# v0.9.0 Update 4 Part A — fix verification runner (one run, Medium).
# Checks + before/after shots for the 7 Update 3 open items:
#  1. board panel vs minimap (1920x1080 AND 1280x720): no overlap,
#     panel exactly 720x640, minimap rect 180x180 and on-screen.
#  2. big_old_tree gone from the meadow + meadow beauty re-shoot.
#  3. roof gables sized to building footprints + roof close-up.
#  4. flashlight OFF vs ON pixel samples on the road at night.
#  5. water foam close-up (banded surf + less pale near water).
#  6. jungle dirt feather (beauty + top-down) + beach close-up +
#     3-lobe clouds (visible in the sky of the day shots).
#  7. Med bound terrain albedo width == 256 (texture_quality
#     load()+get_image() change still binds correctly).
# Log: tests/e2e_v090_u4_fixes.log. Shots: screenshots/v090_u4_*.
# Run (xvfb, needs a real viewport):
#   xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path . \
#     --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/shot_u4_fixes.tscn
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

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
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
		_log("U4FIX: PASS ", tag, info)
	else:
		_fail += 1
		_log("U4FIX: FAIL ", tag, info)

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
		_log("U4FIX: SHOT FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U4FIX: shot ", name, " err=", err)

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

func _sample_centre() -> Array:
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var rs := 0.0
	var gs := 0.0
	var bs := 0.0
	var n := 0
	for y in range(int(h * 0.55), int(h * 0.75)):
		for x in range(int(w * 0.42), int(w * 0.58), 4):
			var c := img.get_pixel(x, y)
			rs += c.r
			gs += c.g
			bs += c.b
			n += 1
	if n == 0:
		return [0.0, 0.0, 0.0]
	return [rs / n, gs / n, bs / n]

func _check_board(label: String) -> void:
	missions.board.open_board()
	await _frames(6)
	missions.board.refresh()
	await _frames(3)
	var pr: Rect2 = missions.board._panel.get_global_rect()
	var mr: Rect2 = hud._minimap_rect.get_global_rect()
	var vr: Rect2 = get_viewport().get_visible_rect()
	_log("U4FIX: ", label, " board=", pr, " minimap=", mr)
	_check(label + " board panel is exactly 720x640", pr.size == Vector2(720, 640), str(pr.size))
	_check(label + " board does NOT overlap minimap", not pr.intersects(mr), "")
	_check(label + " minimap rect is the 180x180 dial", mr.size == Vector2(180, 180), str(mr.size))
	_check(label + " minimap fully on-screen", vr.encloses(mr), "")
	missions.board.close_board()
	await _frames(2)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v090_u4_fixes.log", FileAccess.WRITE)
	_log("U4FIX: verifier started (Update 4 Part A, Medium)")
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
			_log("U4FIX: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("U4FIX: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	missions = world.missions
	hud.set_touch_ui(true)
	# --- 7. texture quality still binds (Med == 256 px) ---
	var assets = world.terrain_assets
	if assets != null:
		var w0 := 0
		var ta = assets.get_texture(0)
		if ta != null and ta.get_albedo_texture() != null:
			w0 = ta.get_albedo_texture().get_width()
		_check("Med bound terrain albedo width == 256", w0 == 256, "w=" + str(w0))
	else:
		_check("terrain_assets present", false)
	# --- 2. big_old_tree gone from the meadow ---
	var props = world.props
	var meadow_bowls := 0
	for key in props._mm_buckets.keys():
		if (key as String).begins_with("big_old_tree"):
			var b: Dictionary = props._mm_buckets[key]
			for xf in (b["xfs"] as Array):
				var tr: Transform3D = xf
				if tr.origin.x > -2100.0 and tr.origin.x < -1100.0 and tr.origin.z > 1300.0 and tr.origin.z < 2100.0:
					meadow_bowls += 1
					_log("U4FIX: meadow big_old_tree STILL at ", tr.origin)
	_check("no big_old_tree in the meadow box", meadow_bowls == 0, "found=" + str(meadow_bowls))
	# --- 3. roof gables sized to footprints ---
	var max_roof_w := 0.0
	var apt_roof := ""
	for r in (props._roofs as Array):
		var fw := float(r.get("foot_w", 0.0))
		var fd := float(r.get("foot_d", 0.0))
		max_roof_w = maxf(max_roof_w, maxf(fw, fd))
		if absf(float((r["pos"] as Vector3).x) - 400.0) < 5.0 and absf(float((r["pos"] as Vector3).z) - 300.0) < 5.0:
			apt_roof = "foot %.1fx%.1f h=%.1f" % [fw, fd, float(r["h"])]
	_log("U4FIX: roofs=", (props._roofs as Array).size(), " max footprint=", max_roof_w, " apartment(400,300) ", apt_roof)
	# Widest legit GLB footprint is the mosque (31.4 x 41.6 m, from
	# the U4 diag probe) — a roof may be as wide as its own building
	# but never wider. The old bug was a 52 m cone over a 10.7 m
	# apartment; the apartment roof must now be ~10.7 x 26.0 m.
	_check("widest GLB roof footprint <= 42 m (mosque span)", max_roof_w <= 42.0, "max=" + str(max_roof_w))
	var apt_fw := 0.0
	var apt_fd := 0.0
	for r in (props._roofs as Array):
		if absf(float((r["pos"] as Vector3).x) - 400.0) < 5.0 and absf(float((r["pos"] as Vector3).z) - 300.0) < 5.0:
			apt_fw = float(r.get("foot_w", 0.0))
			apt_fd = float(r.get("foot_d", 0.0))
	_check("apartment (400,300) roof fits its 10.7x26.0 m footprint", apt_fw > 9.0 and apt_fw < 13.0 and apt_fd > 24.0 and apt_fd < 28.0,
		"foot %.1fx%.1f" % [apt_fw, apt_fd])
	# --- 1. board vs minimap at 1920x1080, then 1280x720 ---
	day_night.set_time(10.0)
	await _frames(3)
	await _check_board("1920")
	get_window().size = Vector2i(1280, 720)
	await _frames(5)
	await _check_board("1280")
	get_window().size = Vector2i(1920, 1080)
	await _frames(5)
	# v0.9.0 Update 4 Part A: _check_board closes the panel after
	# reading its rect, so the shot below used to catch it CLOSED.
	# Re-open it here so v090_u4_board.png actually shows the open
	# panel clear of the minimap dial.
	missions.board.open_board()
	missions.board.refresh()
	await _frames(3)
	await _shot("v090_u4_board")
	missions.board.close_board()
	# --- 6. beach people positions ---
	var bd: Array = world.npcs.beach_debug()
	_log("U4FIX: beach people=", bd.size(), " ", bd)
	_check("beach people spawned (7 = 5 + 2 volley)", bd.size() == 7, "n=" + str(bd.size()))
	# --- day beauty shots (HUD hidden) ---
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, true)
	await _shot("v090_u4_meadow")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("v090_u4_jungle")
	# jungle dirt from above (feather check)
	await _aim(Vector3(-2250, 0, -1050), 0.0, -1.53, 25.0, true)
	await _shot("v090_u4_jungle_topdown")
	# town aerial (roof districts + sea checker check)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("v090_u4_town")
	# apartment roof close-up: the (400,300) apartment from 120 m
	# south and 25 m up, looking down at the gable — the old aim
	# (80 m, eye 8, pitch -0.10) put the roof behind the building's
	# top edge, so the gable never read in the frame.
	await _aim(Vector3(400, 0, 420), 0.0, -0.30, 25.0, false)
	await _shot("v090_u4_roof")
	# beach close-up: from the sea side (25 m south of the court),
	# looking north at the volleyball court — the old aim (-1770,
	# 2840, yaw -2.5) left the players as ~40 px dots at 45 m;
	# at 25 m they read as people, with the net + ball in frame.
	await _aim(Vector3(-1750, 0, 2905), 0.0, -0.03, 1.7, false)
	await _shot("v090_u4_beach_close")
	# foam close-up (same aim as the Update 3 verifier)
	await _aim(Vector3(-1700, 0, 3050), 3.14, -0.15, 1.7, false)
	await _shot("v090_u4_water_foam")
	# --- 4. night flashlight on the road ---
	day_night.set_time(22.0)
	await _frames(3)
	player.set_flashlight(false)
	await _aim(Vector3(300, 0, 1400), 0.6, -0.08, 1.7, false)
	var off: Array = _sample_centre()
	_log("U4FIX: flash OFF road-centre RGB=", off)
	await _shot("v090_u4_flash_off")
	player.set_flashlight(true)
	await _frames(3)
	var on: Array = _sample_centre()
	_log("U4FIX: flash ON road-centre RGB=", on)
	_check("flashlight ON brightens the road ahead", float(on[0]) > float(off[0]) * 1.3 and float(on[1]) > float(off[1]) * 1.3,
		"off=" + str(off) + " on=" + str(on))
	_check("flashlight pool is warm (R > B)", float(on[0]) > float(on[2]) * 1.15, "on=" + str(on))
	await _shot("v090_u4_night_flashlight")
	Beauty.disable(hidden)
	# --- minimap dial still reads (HUD on, city spawn) ---
	day_night.set_time(10.0)
	player.set_flashlight(false)
	await _frames(3)
	player.spawn_at(Vector3(0, world.ground_height(0, 1040) + 2.0, 1040), 0.0)
	player.pitch = -0.03
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(2.0)
	await _shot("v090_u4_minimap")
	_log("U4FIX: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_log("U4FIX: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()
