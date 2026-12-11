# v0.6.0 Phase 1b verification: build the world once at High and shoot
# ONLY the viewpoints that judge the new assets (coast coconuts, meadow
# heroes, jungle cabins, temple, village, city yard houses). Much faster
# than the full screenshot_runner (no E2E, no walk frames).
extends Node

const SHOTS := [
	["v060_coast", Vector3(-1800, 0, 2800), 3.14, -0.02, 2.0],
	# v060c: face NORTH back at the beach — the palms are on the land side
	# (north), so the south-facing coast shot can never show them.
	["v060_coast2", Vector3(-1800, 0, 3150), 0.0, -0.02, 8.0],
	["v060_meadow", Vector3(-1790, 0, 1790), -1.57, -0.35, 1.2],
	["v060_jungle", Vector3(-2420, 0, -1340), -2.44, -0.08, 6.0],
	# v060c: ELEVATED temple shot (+80 m, pitch -0.45) — the ground-level
	# shot from (2500,1380) was blocked by a farmhouse vegetable garden
	# standing between the camera and the temple.
	["v060_temple", Vector3(2500, 0, 1400), 3.14, -0.45, 80.0],
	["v060_village", Vector3(2750, 0, 950), -2.44, -0.04, 2.0],
	# v060c: ELEVATED (+40 m, pitch -0.35) — the street-level shot only
	# shows the procedural block fronts; the yard houses sit BEHIND the
	# blocks and are invisible from the street.
	["v060_cityyards", Vector3(300, 0, 900), -1.57, -0.35, 40.0],
]

var main: Node
var world: World
var player: Player
var hud: HUD
var _logf: FileAccess

func _log(a, b = null, c = null, d = null) -> void:
	var txt := ""
	for p in [a, b, c, d]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v060_phase1b.log", FileAccess.WRITE)
	_log("V060B: runner started")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	world.quality = 2
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("V060B: BUILD TIMEOUT after 300s")
			break
	_log("V060B: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	world.apply_quality(2)
	hud._highlight_quality(2)
	hud.set_touch_ui(true)
	await _wait_s(2.0)
	for s in SHOTS:
		var pos: Vector3 = s[1]
		pos.y = world.ground_height(pos.x, pos.z) + float(s[4])
		player.spawn_at(pos, float(s[2]))
		player.pitch = float(s[3])
		player.head.rotation.x = player.pitch
		world.streamer.update_streaming()
		await _wait_s(1.5)
		if world.missions != null:
			world.missions.refresh_hud_distance()
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://screenshots/%s.png" % String(s[0]))
		_log("V060B: shot saved ", s[0], " pos=", str(player.global_position))
	_log("V060B: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame
