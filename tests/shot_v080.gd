# v0.8.0 W3 — BEAUTY-SHOT + RE-FRAMED COMPARE runner.
# Re-takes the 4 side-by-side scenes (town aerial, meadow, mountain
# peak, jungle village) in BEAUTY mode (all HUD hidden via
# scripts/beauty.gd — no hud.gd edit) AND normal mode, at re-framed
# camera positions. Verifies the zone label at each position
# (meadow must read Meadow, not City — the v0.7.0 bug).
#
# Framing fixes vs v0.7.0 (all verified against the v0.7.0 shots):
# - town: v070 top-down (1200 m, straight down) read as a flat grid
#   of coloured dots. Now OBLIQUE aerials like the reference (river
#   + bridge + dense town): two candidates, a wide river-in-frame
#   shot (town_a) and a tighter core shot (town_b).
# - meadow: v070 field_meadow (eye +2 m, level pitch) let one orange
#   tree dominate and the flowers read small/sparse. Now lower eye
#   (+1.7 m) + pitched down (-0.10/-0.12) so the flower patch fills
#   the foreground like the reference; two yaw candidates (E vs ESE)
#   to push the orange tree off-centre.
# - peak: same summit viewpoint as mission_peak.png (500,-3400,
#   facing south) — the framing was fine, the FLOATING boulder
#   cluster was the bug (now grounded in props.gd). Pitch -0.08.
# - jungle: v070 jungle (+6 m) had a trunk spanning the whole top
#   of the frame and jungle_path (+2 m) was INSIDE a tree (black
#   frame). Now eye level (+2 m) on the village path, two candidates:
#   the v070 XZ at eye level (jungle_a) and a path spot looking SE
#   down the path toward the huts (jungle_b).
#
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/shot_v080.tscn
# Log: tests/e2e_v080_beauty.log. Shots: screenshots/v080_*.png
extends Node

# Preloaded (not just the global class_name): a fresh script must work
# even before the editor refreshes the global class cache.
const Beauty = preload("res://scripts/beauty.gd")

# [name, pos, yaw, pitch, eye] — pos.y is overridden for aerials.
const SHOTS := [
	["town_a", Vector3(-1500, 500, 300), -2.12, -0.23, 0.0],
	["town_b", Vector3(-500, 420, 500), -2.46, -0.38, 0.0],
	["meadow_a", Vector3(-1800, 0, 1800), -1.57, -0.10, 1.7],
	["meadow_b", Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7],
	["peak", Vector3(500, 0, -3400), 3.14, -0.08, 2.0],
	["jungle_a", Vector3(-2420, 0, -1340), -2.44, -0.05, 2.0],
	["jungle_b", Vector3(-2310, 0, -1215), -2.45, -0.04, 2.0],
]

var main: Node
var world: World
var player: Player
var hud: HUD
var _logf: FileAccess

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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/e2e_v080_beauty.log", FileAccess.WRITE)
	_log("W3-V080: beauty + re-frame runner started")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	# Medium (not High): the VM OOM-kills High runs, and the v0.7.0
	# compare sources were Medium too. Booster OFF for static shots.
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("W3-V080: BUILD TIMEOUT after 600s")
			_logf.close()
			get_tree().quit()
			return
	_log("W3-V080: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	_log("W3-V080: Medium applied, chunks=", world.streamer.loaded_count())
	await _wait_s(2.0)
	for s in SHOTS:
		var nm: String = s[0]
		var pos: Vector3 = s[1]
		var yaw: float = s[2]
		var pitch: float = s[3]
		var eye: float = s[4]
		# Town aerials: fog would haze the town at 1-2 km (the v0.7.0
		# top-down shot turned it off for the same reason). Water
		# stays visible — the river is part of the reference.
		var fog_off := nm.begins_with("town")
		if fog_off:
			world.world_env.environment.fog_enabled = false
		if eye > 0.0:
			pos.y = world.ground_height(pos.x, pos.z) + eye
		player.spawn_at(pos, yaw)
		player.pitch = pitch
		player.head.rotation.x = player.pitch
		world.streamer.update_streaming(Vector3.ZERO)
		await _wait_s(3.0)
		var zone := ZoneLogic.zone_name(world.zone_at(player.global_position))
		_log("W3-V080: [", nm, "] pos=", player.global_position, " zone=", zone,
			" ground=", snappedf(world.ground_height(pos.x, pos.z), 0.1))
		# --- beauty shot (HUD hidden) then normal shot (HUD live) ---
		var hidden: Array = Beauty.enable(main)
		await _shot("v080_%s_beauty" % nm)
		_log("W3-V080: [", nm, "] beauty shot taken (hid ", hidden.size(), " layers)")
		Beauty.disable(hidden)
		await _wait_s(1.0)
		await _shot("v080_%s" % nm)
		_log("W3-V080: [", nm, "] normal shot taken, zone label now=", zone)
		if fog_off:
			world.world_env.environment.fog_enabled = true
	_log("W3-V080: DONE — 7 positions x beauty+normal = 14 shots")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	print("W3-V080: saved ", path, " err=", err, " size=", img.get_size())
