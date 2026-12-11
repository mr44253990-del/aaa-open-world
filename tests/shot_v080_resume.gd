# v0.9.0 Update 1 — RESUME runner (run 1 was OOM-killed by the VM
# after meadow_a beauty, under sibling-worker contention).
# Re-takes the missing v080 compare shots + the house-grounding
# verification shots, in ONE world build (Medium, booster OFF).
# The world in this run INCLUDES the v0.9.0 house grounding
# (props.gd _ground_low) + the v0.8.0 boulder grounding + Meadow zone.
#
# Compare shots (beauty + normal, same as shot_v080.gd):
#   meadow_a, meadow_b, peak, jungle_a, jungle_b
# House verification (beauty only — cleanest for gap-spotting):
#   town_b  — city aerial retake (house-after from above)
#   house_city_street — (0,1040) facing north up the main street,
#     same framing as v070_city_spawn.png (the BEFORE shot)
#   house_village_street — (2858,1115) facing south, same framing
#     as v070_village_market.png (the BEFORE shot)
#   house_village_aerial — oblique over the village core (2920,1150)
#     from (2400,400,700), houses from above
# Log: tests/e2e_v080_resume.log. Shots: screenshots/v080_*.png
#   + screenshots/v080_house_*.png
extends Node

# Preloaded (not just the global class_name): a fresh script must work
# even before the editor refreshes the global class cache.
const Beauty = preload("res://scripts/beauty.gd")

const SHOTS := [
	# [name, pos, yaw, pitch, eye, fog_off, beauty_only]
	["meadow_a", Vector3(-1800, 0, 1800), -1.57, -0.10, 1.7, false, false],
	["meadow_b", Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false, false],
	["peak", Vector3(500, 0, -3400), 3.14, -0.08, 2.0, false, false],
	["jungle_a", Vector3(-2420, 0, -1340), -2.44, -0.05, 2.0, false, false],
	["jungle_b", Vector3(-2310, 0, -1215), -2.45, -0.04, 2.0, false, false],
	["town_b", Vector3(-500, 420, 500), -2.46, -0.38, 0.0, true, true],
	["house_city_street", Vector3(0, 0, 1040), 0.0, -0.03, 2.0, false, true],
	["house_village_street", Vector3(2858, 0, 1115), 3.14, -0.03, 2.0, false, true],
	["house_village_aerial", Vector3(2400, 400, 700), -2.28, -0.51, 0.0, true, true],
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
	_logf = FileAccess.open("res://tests/e2e_v080_resume.log", FileAccess.WRITE)
	_log("W3-V080R: resume runner started (run 1 OOM-killed after meadow_a beauty)")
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
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("W3-V080R: BUILD TIMEOUT after 600s")
			_logf.close()
			get_tree().quit()
			return
	_log("W3-V080R: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	_log("W3-V080R: Medium applied, chunks=", world.streamer.loaded_count())
	await _wait_s(2.0)
	for s in SHOTS:
		var nm: String = s[0]
		var pos: Vector3 = s[1]
		var yaw: float = s[2]
		var pitch: float = s[3]
		var eye: float = s[4]
		var fog_off: bool = s[5]
		var beauty_only: bool = s[6]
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
		_log("W3-V080R: [", nm, "] pos=", player.global_position, " zone=", zone,
			" ground=", snappedf(world.ground_height(pos.x, pos.z), 0.1))
		var hidden: Array = Beauty.enable(main)
		await _shot("v080_%s_beauty" % nm)
		_log("W3-V080R: [", nm, "] beauty shot taken (hid ", hidden.size(), " layers)")
		Beauty.disable(hidden)
		if not beauty_only:
			await _wait_s(1.0)
			await _shot("v080_%s" % nm)
			_log("W3-V080R: [", nm, "] normal shot taken, zone=", zone)
		if fog_off:
			world.world_env.environment.fog_enabled = true
	_log("W3-V080R: DONE")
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
	print("W3-V080R: saved ", path, " err=", err, " size=", img.get_size())
