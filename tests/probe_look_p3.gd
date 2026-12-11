extends Node

# v0.6.0 Phase 3b mini-probe: rebuild the world once (High), then
# teleport the player to the look-check spots and screenshot each.
# No missions, no walk — a fast re-check after a texture/shader
# tweak (the full runner takes ~20 min and was SIGTERM-killed
# mid-run on the 3b attempt).
# Run: xvfb-run ... Godot --path . --resolution 1920x1080
#   --rendering-driver opengl3 res://tests/probe_look_p3.tscn
# Saves screenshots/v060_phase3b_<name>.png, logs tests/probe_p3.log.

const SHOTS := [
	# v0.6.0 Phase 3c re-run 2: only bridge + jungle are still
	# unverified (city_spawn, coast, field_meadow saved in 3b).
	["bridge", Vector3(-1650, 0, 1240), 1.57, -0.02, 0.0],
	["jungle", Vector3(-2420, 0, -1340), -2.44, -0.08, 4.0],
]

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD

func _log(a, b = null, c = null, d = null) -> void:
	var txt := ""
	for p in [a, b, c, d]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)

func _wait_s(sec: float) -> void:
	# v0.6.0 Phase 3c: copy the runner's wall-clock wait. The old
	# get_process_delta_time() accumulation hung after 1-2 shots
	# (delta reads 0 from the _ready coroutine in this VM).
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/v060_phase3b_%s.png" % name
	img.save_png(path)
	_log("PROBE: shot saved ", path)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_p3.log", FileAccess.WRITE)
	_log("PROBE: started")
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
			_log("PROBE: BUILD TIMEOUT after 300s")
			break
	_log("PROBE: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	_log("PROBE: chunks loaded=", world.streamer.loaded_count(), " props templates=", world.props.templates.size())
	world.apply_quality(2)
	hud._highlight_quality(2)
	hud.set_touch_ui(true)
	await _wait_s(2.0)
	for s in SHOTS:
		var pos: Vector3 = s[1]
		pos.y = world.ground_height(pos.x, pos.z) + 2.0 + float(s[4])
		if s[0] == "meadow_flowers":
			pos.y = world.ground_height(pos.x, pos.z) + 1.2
		player.spawn_at(pos, float(s[2]))
		player.pitch = float(s[3])
		player.head.rotation.x = player.pitch
		_log("PROBE: spawned ", s[0])
		world.streamer.update_streaming()
		_log("PROBE: streaming updated ", s[0])
		await _wait_s(1.5)
		_log("PROBE: waited ", s[0])
		await _shot(s[0])
		_log("PROBE:", s[0], str(player.global_position), str(world.ground_height(pos.x, pos.z)))
	_log("PROBE: DONE")
	_logf.close()
	get_tree().quit()
