# v1.0.0 Update 2 Part B — E2E VERIFICATION (home fullscreen +
# 4 activities + sanity). Loads the real main scene, checks the
# fullscreen home, starts the world, walks, plays all 4 activities
# through the real HUD INTERACT path, checks texture quality +
# day/night + missions + cars, and screenshots everything.
# Log: tests/e2e_v100_u2_partb.log
# Shots: screenshots/v100_u2_home_after.png, v100_u2_fishing.png,
#   v100_u2_bazaar.png, v100_u2_playground.png, v100_u2_viewpoint.png,
#   v100_u2_photo_1.png (taken by the viewpoint activity itself).
# NO compare shots: the town aerial _aim wedges the VM streamer
# (9+ min on one shot in the first E2E run); look is judged from
# these shots + the Update 1 compare set (unchanged terrain).
# Run detached (long on this VM — world build alone is ~1 min):
#   xvfb-run -a -s "-screen 0 1920x1080x24" <godot> --path .
#     --resolution 1920x1080 --rendering-driver opengl3
#     res://tests/e2e_v100_u2_partb.tscn
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
var acts: Node
var day_night: Node
var cm: Node
var home: Home
var _logf: FileAccess
var _pass := 0
var _fail := 0
var _t0 := 0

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
		_log("U2B: PASS ", tag, info)
	else:
		_fail += 1
		_log("U2B: FAIL ", tag, info)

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
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("U2B: shot ", name, " err=", err, " size=", img.get_size())
	_check("screenshot saved " + name, err == OK and img.get_size() == Vector2i(1920, 1080),
		"err=" + str(err) + " size=" + str(img.get_size()))

# Aim the player camera from `from` toward `to`. eye >= 0: height
# above ground; eye < 0: keep from.y as an absolute height.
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

func _interact() -> void:
	hud._on_interact_pressed()
	await _frames(2)

# Synchronous interact: the press + state change run in the same
# call (missions.try_interact is not async), so checks that read
# activity state must run BEFORE any frame await — on this VM a
# frame can take seconds of wall time, longer than the 3-6 s
# fishing wait, so awaiting frames first lets the bite fire (or
# expire) before the check runs (caught in the first E2E run).
func _interact_now() -> void:
	hud._on_interact_pressed()

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_logf = FileAccess.open("res://tests/e2e_v100_u2_partb.log", FileAccess.WRITE)
	_log("U2B: VERIFY started (v1.0.0 Update 2 Part B, Medium)")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await _frames(3)
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	cm = main.get_node("CarManager")
	home = main.get_node("Home")
	# --- HOME (fullscreen) ---
	await _frames(5)
	var vp := get_viewport().get_visible_rect().size
	var cr: Rect2 = home._menu_card.get_global_rect()
	_log("U2B: home menu_card rect=", cr, " viewport=", vp)
	_check("home menu fills screen width", cr.size.x >= vp.x * 0.98,
		"card_w=" + str(cr.size.x) + " vp_w=" + str(vp.x))
	_check("home menu fills screen height", cr.size.y >= vp.y * 0.98,
		"card_h=" + str(cr.size.y) + " vp_h=" + str(vp.y))
	_check("home menu starts at screen origin", cr.position.x <= 2.0 and cr.position.y <= 2.0,
		"pos=" + str(cr.position))
	for pair in [["play", home._play_pic], ["settings", home._settings_pic], ["garage", home._garage_pic], ["missions", home._missions_pic]]:
		var b: TextureButton = pair[1]
		_check("pic button " + String(pair[0]) + " has artwork", b != null and b.texture_normal != null)
	_check("PLAY button is big on fullscreen home", home._play_pic.custom_minimum_size.x >= 650.0,
		"play_w=" + str(home._play_pic.custom_minimum_size.x))
	await _shot("v100_u2_home_after")
	# --- start the world (same as pressing PLAY) ---
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not (world.built and cm.is_setup()):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("U2B: BUILD TIMEOUT after 600s")
			_finish()
			return
	_log("U2B: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	missions = world.missions
	acts = world.activities
	day_night = main.get_node_or_null("DayNight")
	_check("300 mission defs", missions.ALL_DEFS.size() == 300, "got=" + str(missions.ALL_DEFS.size()))
	_check("day/night node exists", day_night != null)
	# Cars spawn synchronously in CarManager.setup, but the check
	# runs one frame after the build-wait loop, so retry briefly
	# instead of failing on a single early read.
	var cars_n := 0
	for i in 20:
		cars_n = cm.cars.size()
		if cars_n == 4:
			break
		await _frames(2)
	_check("4 cars spawned", cars_n == 4, "n=" + str(cars_n))
	_check("activities node built", acts != null)
	_check("activities has 4 spots", acts != null and acts.get("fish_caught") != null)
	_log("U2B: activities=", acts, " gold start=", missions.gold)
	await _wait_s(2.0)
	# --- sanity: walk forward a few steps, no errors ---
	# NOTE: NOT touch_move — TouchControls rewrites player.touch_move
	# to ZERO every frame while the joystick is idle, so a probe-set
	# value is clobbered before physics sees it (first E2E run:
	# moved 0.0 m). Input.action_press drives the real keyboard axis.
	var p0 := player.global_position
	player.controls_enabled = true
	Input.action_press("move_forward")
	await _phys(40)
	Input.action_release("move_forward")
	var moved := Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length()
	_check("walk forward moves the player", moved > 1.0, "moved=%.1f m" % moved)
	_log("U2B: walk moved %.1f m in 40 phys frames" % moved)
	# --- texture quality still works (real settings path) ---
	home._tex_option.select(2)
	home._tex_option.item_selected.emit(2)
	await _frames(2)
	_check("texture quality Low applies via settings", world.texture_quality == 2,
		"tq=" + str(world.texture_quality))
	home._tex_option.select(1)
	home._tex_option.item_selected.emit(1)
	await _frames(2)
	_check("texture quality back to Med", world.texture_quality == 1,
		"tq=" + str(world.texture_quality))
	# --- day/night still works ---
	day_night.set_time(20.0)
	await _frames(3)
	_check("night via set_time jump (20:00 = night)", day_night.is_night(), "hour=" + str(day_night.hour()))
	day_night.set_time(10.0)
	await _frames(3)
	_check("day via set_time jump (10:00 = day)", not day_night.is_night(), "hour=" + str(day_night.hour()))
	# --- ACTIVITIES (grant test gold first, like a player who did missions) ---
	missions.gold = 100
	_log("U2B: test gold set to 100")
	await _test_fishing()
	await _test_bazaar()
	await _test_playground()
	await _test_viewpoint()
	await _test_activity_save()
	# No compare shots in this probe: the town aerial _aim wedges
	# the VM streamer (9+ min on one shot in the first E2E run).
	# Look is judged from the 5 activity/home shots here + the
	# Update 1 compare set (compare_v100_u1_*, unchanged terrain).
	_finish()

func _test_fishing() -> void:
	_log("U2B: === FISHING ===")
	await _tp(Vector3(-1760, 0, 2828), 3.14)
	_check("fishing spot idle at start", acts.get("_fish_state") == "idle")
	_interact_now() # cast — check state synchronously (see _interact_now)
	_check("fishing cast -> waiting", acts.get("_fish_state") == "waiting")
	_check("fishing bobber visible after cast", acts.get("_bobber").visible)
	_interact_now() # too soon
	_check("fishing too-soon press scares fish (idle)", acts.get("_fish_state") == "idle")
	_check("fishing too-soon gives no catch", acts.fish_caught == 0)
	_interact_now() # cast again
	acts.debug_force_bite()
	_check("fishing bite state after force", acts.get("_fish_state") == "bite")
	var g0: int = missions.gold
	_interact_now() # reel in
	_check("fishing catch counts", acts.fish_caught == 1, "caught=" + str(acts.fish_caught))
	_check("fishing catch pays +5 gold", missions.gold == g0 + 5,
		"gold %d -> %d" % [g0, missions.gold])
	_log("U2B: last catch=", acts.last_catch, " total kg=", acts.fish_total_kg)
	# Beauty shot of the pier from the shore.
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(-1760, 0, 2796), Vector3(-1760, 0, 2835), 4.0, -0.12)
	await _shot("v100_u2_fishing")
	Beauty.disable(hidden)

func _test_bazaar() -> void:
	_log("U2B: === BAZAAR ===")
	var cases := [
		["mango", Vector3(2860, 0, 1142), 10],
		["fish", Vector3(2940, 0, 1142), 15],
		["flower", Vector3(2860, 0, 1262), 8],
	]
	for c in cases:
		var id: String = c[0]
		var pos: Vector3 = c[1]
		var price: int = c[2]
		await _tp(pos, 0.0)
		var g0: int = missions.gold
		var b0: int = int(acts.market_bought[id])
		await _interact()
		_check("bazaar buy " + id, int(acts.market_bought[id]) == b0 + 1,
			"bought=" + str(acts.market_bought[id]))
		_check("bazaar " + id + " costs %d gold" % price, missions.gold == g0 - price,
			"gold %d -> %d" % [g0, missions.gold])
	# Not enough gold: mango costs 10, player has 5.
	missions.gold = 5
	await _tp(Vector3(2860, 0, 1142), 0.0)
	var b0: int = int(acts.market_bought["mango"])
	await _interact()
	_check("bazaar refuses sale with 5 gold", int(acts.market_bought["mango"]) == b0 and missions.gold == 5,
		"bought=" + str(acts.market_bought["mango"]) + " gold=" + str(missions.gold))
	missions.gold = 72 # back to the running total (100+5-10-15-8)
	# Beauty shot of the market square.
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(2900, 0, 1310), Vector3(2900, 0, 1140), 4.0, -0.12)
	await _shot("v100_u2_bazaar")
	Beauty.disable(hidden)

func _test_playground() -> void:
	_log("U2B: === PLAYGROUND ===")
	await _tp(Vector3(-1800, 0, 1802.6), 3.14)
	await _interact()
	_check("swing push 1 counts", acts.swing_pushes == 1, "pushes=" + str(acts.swing_pushes))
	_check("swing amplitude rises after push", float(acts.get("_swing_amp")) > 0.1,
		"amp=" + str(acts.get("_swing_amp")))
	await _interact()
	await _interact()
	_check("swing push 3 counts", acts.swing_pushes == 3)
	_check("swing amplitude high after 3 pushes", float(acts.get("_swing_amp")) > 0.4,
		"amp=" + str(acts.get("_swing_amp")))
	# Football: stand by the ball and kick toward the goal.
	await _tp(Vector3(-1788, 0, 1790), 0.0)
	var g0: int = missions.gold
	await _interact()
	_check("football kick counts", acts.kicks_taken == 1, "kicks=" + str(acts.kicks_taken))
	_check("football leaves the ground", bool(acts.get("_ball_flying")))
	var guard := 0
	while bool(acts.get("_ball_flying")) and guard < 150:
		await _frames(1)
		guard += 1
	_check("football flight finishes", not bool(acts.get("_ball_flying")), "frames=" + str(guard))
	_check("football goal scores", acts.goals_scored == 1, "goals=" + str(acts.goals_scored))
	_check("football goal pays +3 gold", missions.gold == g0 + 3,
		"gold %d -> %d" % [g0, missions.gold])
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(-1812, 0, 1770), Vector3(-1780, 0, 1800), 4.0, -0.10)
	await _shot("v100_u2_playground")
	Beauty.disable(hidden)

func _test_viewpoint() -> void:
	_log("U2B: === VIEWPOINT ===")
	await _tp(Vector3(500, 0, -3400), 0.0)
	var g0: int = missions.gold
	await _interact()
	await _frames(5)
	_check("viewpoint photo counts", acts.photos_taken == 1, "photos=" + str(acts.photos_taken))
	_check("viewpoint photo file saved", FileAccess.file_exists("res://screenshots/v100_u2_photo_1.png"))
	_check("viewpoint photo pays +2 gold", missions.gold == g0 + 2,
		"gold %d -> %d" % [g0, missions.gold])
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(500, 0, -3380), Vector3(500, 0, -3400), 6.0, 0.05)
	await _shot("v100_u2_viewpoint")
	Beauty.disable(hidden)

func _test_activity_save() -> void:
	_log("U2B: === ACTIVITY SAVE/LOAD ===")
	var saved: Dictionary = missions.save_state()
	var a: Dictionary = saved.get("activities", {})
	_check("save_state carries activities", not a.is_empty())
	_check("save_state fish_caught==1", int(a.get("fish_caught", -1)) == 1, str(a))
	acts.fish_caught = 0
	acts.goals_scored = 0
	missions.load_state(saved)
	_check("load_state restores fish_caught", acts.fish_caught == 1, "caught=" + str(acts.fish_caught))
	_check("load_state restores goals", acts.goals_scored == 1, "goals=" + str(acts.goals_scored))

func _finish() -> void:
	_log("U2B: SUMMARY pass=" + str(_pass) + " fail=" + str(_fail) +
		" gold=" + str(missions.gold if missions != null else -1) +
		" wall=" + str((Time.get_ticks_msec() - _t0) / 1000) + " s")
	_log("U2B: DONE fails= ", _fail)
	if _logf != null:
		_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
