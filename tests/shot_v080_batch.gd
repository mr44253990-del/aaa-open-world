# v0.9.0 Update 1 — BATCHED runner (runs 1+2 were both SIGKILLed
# under sibling-worker VM contention, each right after a HUD
# hide/restore cycle at meadow_a). This run does ONE hide for ALL
# beauty shots, ONE restore, then the normal shots — a single
# hide/restore cycle total, and quits immediately after.
# World: Medium, booster OFF. Includes the v0.9.0 house grounding,
# v0.8.0 boulder grounding, Meadow zone.
#
# Beauty shots (HUD hidden the whole time): meadow_a, meadow_b,
# peak, jungle_a, jungle_b, town_b, house_city_street,
# house_village_street, house_village_aerial.
# Normal shots (HUD live, after the single restore): meadow_a,
# meadow_b, peak, jungle_a, jungle_b.
# Log: tests/e2e_v080_batch.log. Shots: screenshots/v080_*.png
extends Node

const Beauty = preload("res://scripts/beauty.gd")

# [name, pos, yaw, pitch, eye, fog_off]
const BEAUTY_SHOTS := [
	["meadow_a", Vector3(-1800, 0, 1800), -1.57, -0.10, 1.7, false],
	["meadow_b", Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false],
	["peak", Vector3(500, 0, -3400), 3.14, -0.08, 2.0, false],
	["jungle_a", Vector3(-2420, 0, -1340), -2.44, -0.05, 2.0, false],
	["jungle_b", Vector3(-2310, 0, -1215), -2.45, -0.04, 2.0, false],
	["town_b", Vector3(-500, 420, 500), -2.46, -0.38, 0.0, true],
	["house_city_street", Vector3(0, 0, 1040), 0.0, -0.03, 2.0, false],
	["house_village_street", Vector3(2858, 0, 1115), 3.14, -0.03, 2.0, false],
	["house_village_aerial", Vector3(2400, 400, 700), -2.28, -0.51, 0.0, true],
]
const NORMAL_SHOTS := [
	["meadow_a", Vector3(-1800, 0, 1800), -1.57, -0.10, 1.7, false],
	["meadow_b", Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false],
	["peak", Vector3(500, 0, -3400), 3.14, -0.08, 2.0, false],
	["jungle_a", Vector3(-2420, 0, -1340), -2.44, -0.05, 2.0, false],
	["jungle_b", Vector3(-2310, 0, -1215), -2.45, -0.04, 2.0, false],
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
	_logf = FileAccess.open("res://tests/e2e_v080_batch.log", FileAccess.WRITE)
	_log("W3-V080B: batched runner started (single hide/restore cycle)")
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
			_log("W3-V080B: BUILD TIMEOUT after 600s")
			_logf.close()
			get_tree().quit()
			return
	_log("W3-V080B: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	_log("W3-V080B: Medium applied, chunks=", world.streamer.loaded_count())
	await _wait_s(2.0)
	# --- ALL beauty shots under ONE hide ---
	var hidden: Array = Beauty.enable(main)
	for s in BEAUTY_SHOTS:
		var nm: String = s[0]
		var pos: Vector3 = s[1]
		var yaw: float = s[2]
		var pitch: float = s[3]
		var eye: float = s[4]
		var fog_off: bool = s[5]
		if fog_off:
			world.world_env.environment.fog_enabled = false
		if eye > 0.0:
			pos.y = world.ground_height(pos.x, pos.z) + eye
		player.spawn_at(pos, yaw)
		player.pitch = pitch
		player.head.rotation.x = player.pitch
		world.streamer.update_streaming(Vector3.ZERO)
		await _wait_s(3.0)
		_log("W3-V080B: [beauty ", nm, "] pos=", player.global_position,
			" zone=", ZoneLogic.zone_name(world.zone_at(player.global_position)))
		await _shot("v080_%s_beauty" % nm)
		_log("W3-V080B: [beauty ", nm, "] shot taken")
		if fog_off:
			world.world_env.environment.fog_enabled = true
	Beauty.disable(hidden)
	_log("W3-V080B: HUD restored (single cycle done)")
	# --- normal shots, HUD live, no more toggling ---
	for s in NORMAL_SHOTS:
		var nm: String = s[0]
		var pos: Vector3 = s[1]
		var yaw: float = s[2]
		var pitch: float = s[3]
		var eye: float = s[4]
		if eye > 0.0:
			pos.y = world.ground_height(pos.x, pos.z) + eye
		player.spawn_at(pos, yaw)
		player.pitch = pitch
		player.head.rotation.x = player.pitch
		world.streamer.update_streaming(Vector3.ZERO)
		await _wait_s(3.0)
		_log("W3-V080B: [normal ", nm, "] zone=",
			ZoneLogic.zone_name(world.zone_at(player.global_position)))
		await _shot("v080_%s" % nm)
		_log("W3-V080B: [normal ", nm, "] shot taken")
	_log("W3-V080B: DONE")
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
	print("W3-V080B: saved ", path, " err=", err, " size=", img.get_size())
