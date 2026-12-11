# v1.0.0 Update 2 Part B — VISUAL FIX verification (fast probe).
# Re-checks ONLY what the screenshot review found wrong, after
# the fixes (no full mechanics re-run — the E2E already went
# 54/0 on mechanics):
#   1. Pier now reaches the sea (spot z=3064, bobber z=3080,
#      waterline z~2990, sandbar z~3050) + entry ramp is walkable
#      (walk-on check: mount the ramp, end up on the deck).
#   2. Signs are single labels (~1 m text) — no more overlapping
#      jumble (fishing / playground / viewpoint).
#   3. Cloud band lowered to 300-420 m, so the 569 m summit photo
#      is a vista, not a white blur.
#   4. Fishing still works at the NEW spot (cast -> bite -> catch).
# Shots: screenshots/v100_u2b_fishing.png, v100_u2b_bazaar.png,
#   v100_u2b_playground.png, v100_u2b_viewpoint.png (+ the
#   viewpoint's own v100_u2_photo_1.png, re-taken here).
# Log: tests/probe_u2_visual.log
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
		_log("U2BV: PASS ", tag, info)
	else:
		_fail += 1
		_log("U2BV: FAIL ", tag, info)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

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
	_log("U2BV: shot ", name, " err=", err, " size=", img.get_size())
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

func _interact_now() -> void:
	hud._on_interact_pressed()

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u2_visual.log", FileAccess.WRITE)
	_log("U2BV: VERIFY started (visual fixes)")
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
			_log("U2BV: BUILD TIMEOUT")
			_finish()
			return
	_log("U2BV: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	missions = world.missions
	acts = world.activities
	_check("activities node built", acts != null)
	missions.gold = 50

	# --- 1. PIER: new spot is over the sea, bobber in the water ---
	var spot_h: float = world.ground_height(-1760, 3064)
	var bob_h: float = world.ground_height(-1760, 3080)
	_log("U2BV: pier spot ground h=", spot_h, " bobber ground h=", bob_h)
	_check("pier spot is over water (ground < 0.5)", spot_h < 0.5, "h=" + str(spot_h))
	_check("bobber is over water (ground < 0)", bob_h < 0.0, "h=" + str(bob_h))
	# Walk-on: spawn at the ramp base, walk forward onto the deck.
	await _tp(Vector3(-1760, 0, 2888), 3.14)
	player.controls_enabled = true
	Input.action_press("move_forward")
	await _phys(120)
	Input.action_release("move_forward")
	var pp := player.global_position
	_log("U2BV: after ramp walk pos=", pp)
	_check("player mounts the pier (on ramp/deck, y > 1.8)", pp.y > 1.8, "y=" + str(pp.y))
	_check("player advanced onto the pier (z > 2895)", pp.z > 2895.0, "z=" + str(pp.z))
	# Fishing still works at the new spot.
	await _tp(Vector3(-1760, 0, 3064), 3.14)
	_interact_now()
	_check("fishing cast at new spot -> waiting", acts.get("_fish_state") == "waiting")
	acts.debug_force_bite()
	_check("fishing bite at new spot", acts.get("_fish_state") == "bite")
	_interact_now()
	_check("fishing catch at new spot", acts.fish_caught == 1, "caught=" + str(acts.fish_caught))
	# Beauty shot: cast again so the bobber shows, camera on the
	# pier looking south along it toward the sea.
	_interact_now()
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(-1760, 0, 2990), Vector3(-1760, 0, 3080), 2.0, -0.10)
	await _shot("v100_u2b_fishing")
	Beauty.disable(hidden)

	# --- 2. BAZAAR close-up (fruit stall + goods + sign) ---
	hidden = Beauty.enable(main)
	await _aim(Vector3(2872, 0, 1152), Vector3(2860, 0, 1142), 1.7, -0.05)
	await _shot("v100_u2b_bazaar")
	Beauty.disable(hidden)

	# --- 3. PLAYGROUND close-up (swing + ball + goal) ---
	hidden = Beauty.enable(main)
	await _aim(Vector3(-1812, 0, 1778), Vector3(-1780, 0, 1795), 3.0, -0.12)
	await _shot("v100_u2b_playground")
	Beauty.disable(hidden)

	# --- 4. VIEWPOINT: photo from the summit (clouds now below) ---
	await _tp(Vector3(500, 0, -3400), 0.0)
	_interact_now()
	await _frames(5)
	_check("viewpoint photo retaken", acts.photos_taken == 1, "photos=" + str(acts.photos_taken))
	_check("viewpoint photo file saved", FileAccess.file_exists("res://screenshots/v100_u2_photo_1.png"))
	hidden = Beauty.enable(main)
	await _aim(Vector3(500, 0, -3420), Vector3(500, 0, -3300), 3.0, -0.20)
	await _shot("v100_u2b_viewpoint")
	Beauty.disable(hidden)
	_finish()

func _finish() -> void:
	_log("U2BV: SUMMARY pass=" + str(_pass) + " fail=" + str(_fail))
	_log("U2BV: DONE fails= ", _fail)
	if _logf != null:
		_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
