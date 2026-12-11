# v1.0.0 Update 2 Part B — SUMMIT DIAGNOSTIC.
# The viewpoint photo is STILL a blue blur after the south-facing
# fix AND hiding the cloud billboards (stddev 0.14). The clear
# shot (v100_u2b_viewpoint.png) was taken from (500,-3420),
# north of the summit. Hypothesis: the player teleported to the
# summit (500,-3400, ground 569.5, ~70 deg slope) slides/falls
# and ends up INSIDE or UNDER the terrain (backfaces culled ->
# the camera sees only sky). This probe prints the player's
# real position vs the analytic ground height at the summit and
# at -3420, plus whether the player is on the floor, and takes
# a shot at each spot.
# Log: tests/probe_u2_summit.log
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD
var _logf: FileAccess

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

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _report(tag: String) -> void:
	var pp := player.global_position
	var gh: float = world.ground_height(pp.x, pp.z)
	var cam := player.get_node_or_null("Head/Camera3D")
	var cp := Vector3.ZERO
	if cam != null:
		cp = (cam as Node3D).global_position
	_log("U2SUM: " + tag + " player=" + str(pp) + " ground_at_player=" + str(gh)
		+ " above_ground=" + str(pp.y - gh) + " on_floor=" + str(player.is_on_floor())
		+ " cam=" + str(cp) + " yaw=" + str(player.yaw))

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U2SUM: shot ", name, " err=", err)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u2_summit.log", FileAccess.WRITE)
	_log("U2SUM: DIAG started")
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
			_log("U2SUM: BUILD TIMEOUT")
			_finish()
			return
	_log("U2SUM: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)

	# --- Spot A: the summit viewpoint (500,-3400), facing south ---
	var pos := Vector3(500, world.ground_height(500, -3400) + 2.0, -3400)
	player.spawn_at(pos, PI)
	_report("A summit right after spawn")
	# No streamer update here on purpose: the terrain renders
	# regardless of streaming, and update_streaming() after a
	# summit teleport can take minutes on this loaded VM
	# (it killed the visual3 probe at the 480 s cap).
	await _wait_s(3.0)
	_report("A summit after 3 s")
	await _shot("v100_u2d_diag_summit")

	# --- Spot B: north of the summit (500,-3420), facing south ---
	pos = Vector3(500, world.ground_height(500, -3420) + 2.0, -3420)
	player.spawn_at(pos, PI)
	_report("B north-ridge right after spawn")
	await _wait_s(3.0)
	_report("B north-ridge after 3 s")
	await _shot("v100_u2d_diag_north")
	_finish()

func _finish() -> void:
	_log("U2SUM: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()
