# v0.9.0 Update 1 — FINAL short runner (after fix run died during
# house_village_street, 2026-12-10 ~08:48, service restart / OOM).
#
# Remaining shots only (8): peak_e is a NEW far-south vista
# candidate — peak_c was against the ridge face, peak_d inside a
# rock (cluster spread 250 m covers the whole ridge, so any camera
# near (500,-3400) risks a rock/cliff in the face; 600 m south the
# ridge + cluster should silhouette against the snowy peaks).
# Plus the two missing house shots, the house-fixed town_b retake,
# and the 4 missing normal-mode shots.
#
# Beauty shots (HUD hidden once): peak_e, house_village_street,
# house_village_aerial, town_b.
# Normal shots (HUD live, after the single restore): meadow_b,
# jungle_d, peak_e, town_b.
# World: Medium, booster OFF. Log: tests/e2e_v080_final.log
extends Node

const Beauty = preload("res://scripts/beauty.gd")

# [name, pos, yaw, pitch, eye, fog_off]
const BEAUTY_SHOTS := [
	["peak_e", Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false],
	["house_village_street", Vector3(2858, 0, 1115), 3.14, -0.03, 2.0, false],
	["house_village_aerial", Vector3(2400, 400, 700), -2.28, -0.51, 0.0, true],
	["town_b", Vector3(-500, 420, 500), -2.46, -0.38, 0.0, true],
]
const NORMAL_SHOTS := [
	["meadow_b", Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false],
	["jungle_d", Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false],
	["peak_e", Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false],
	["town_b", Vector3(-500, 420, 500), -2.46, -0.38, 0.0, true],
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
	_logf = FileAccess.open("res://tests/e2e_v080_final.log", FileAccess.WRITE)
	_log("W3-V080N: final runner started (peak_e + house village + town_b retake + normals)")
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
			_log("W3-V080N: BUILD TIMEOUT after 600s")
			_logf.close()
			get_tree().quit()
			return
	_log("W3-V080N: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	_log("W3-V080N: Medium applied, chunks=", world.streamer.loaded_count())
	await _wait_s(2.0)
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
		_log("W3-V080N: [beauty ", nm, "] pos=", player.global_position,
			" zone=", ZoneLogic.zone_name(world.zone_at(player.global_position)))
		await _shot("v080_%s_beauty" % nm)
		_log("W3-V080N: [beauty ", nm, "] shot taken")
		if fog_off:
			world.world_env.environment.fog_enabled = true
	Beauty.disable(hidden)
	_log("W3-V080N: HUD restored (single cycle done)")
	for s in NORMAL_SHOTS:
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
		_log("W3-V080N: [normal ", nm, "] zone=",
			ZoneLogic.zone_name(world.zone_at(player.global_position)))
		await _shot("v080_%s" % nm)
		_log("W3-V080N: [normal ", nm, "] shot taken")
		if fog_off:
			world.world_env.environment.fog_enabled = true
	_log("W3-V080N: DONE")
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
	print("W3-V080N: saved ", path, " err=", err, " size=", img.get_size())
