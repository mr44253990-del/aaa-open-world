# v0.7.0 W1 probe runner — hero-asset / shadow / ground verification shots.
# Trimmed screenshot_runner: loads main.tscn, plays at High with the FPS
# Booster OFF (booster kills shadows on this 1 fps VM), takes 11 look
# shots, logs prop stats + sun/shadow state to tests/e2e_v070_hero.log.
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path . --resolution
#   1920x1080 --rendering-driver opengl3 res://tests/probe_v070.tscn
extends Node

const SHOTS := [
	["ground_closeup", Vector3(-1790, 0, 1790), -1.57, -0.55, 1.2],
	["field_meadow", Vector3(-1800, 0, 1800), -1.57, -0.04, 2.0],
	["city_spawn", Vector3(0, 0, 1040), 0.0, -0.03, 2.0],
	["city_core", Vector3(300, 0, 900), -1.57, -0.28, 60.0],
	["topdown_city", Vector3(0, 0, 1200), 0.0, -1.53, 1200.0],
	["jungle", Vector3(-2420, 0, -1340), -2.44, -0.08, 6.0],
	["jungle_path", Vector3(-2350, 0, -1250), -2.44, -0.05, 2.0],
	["village", Vector3(2750, 0, 950), -2.44, -0.04, 2.0],
	["village_market", Vector3(2858, 0, 1115), 3.14, -0.03, 2.0],
	["shadow_city", Vector3(150, 0, 900), -1.57, -0.12, 3.0],
	["coast", Vector3(-1800, 0, 2800), 3.14, -0.02, 2.0],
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

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v070_hero.log", FileAccess.WRITE)
	_log("RUN070: v0.7.0 W1 hero probe started")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	await _shot("home")
	# v0.7.0 W1: MEDIUM, not High — the VM has ~1.7 GB free and a
	# High run (25 chunks) needs ~4 GB; the last High attempt was
	# OOM-killed, and a hung sibling run just died with the service
	# restart. Medium (9 chunks, density 0.6) still shows the hero
	# houses (60% of hero picks), PBR ground, shadows and jungle
	# density. The final verifier re-runs the full High runner.
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("RUN070: BUILD TIMEOUT after 300s")
			break
	_log("RUN070: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	_log("RUN070: chunks loaded=", world.streamer.loaded_count(),
		" props templates=", world.props.templates.size())
	var tot: Dictionary = world.props.total_prop_stats()
	_log("RUN070: TOTAL props instances=", tot["instances"], " tris=", tot["tris"], " nodes=", tot["nodes"])
	for cc in [Vector2i(4, 4), Vector2i(1, 2), Vector2i(2, 5), Vector2i(6, 5)]:
		var cs: Dictionary = world.props.chunk_prop_stats(cc.x, cc.y)
		_log("RUN070: chunk ", cc, " instances=", cs["instances"], " tris=", cs["tris"], " nodes=", cs["nodes"])
	var sun := world.sun
	_log("RUN070: sun rot=", sun.rotation_degrees, " energy=", sun.light_energy)
	_log("RUN070: shadow=", sun.shadow_enabled, " mode=", sun.directional_shadow_mode,
		" maxdist=", sun.directional_shadow_max_distance)
	_log("RUN070: blur=", sun.shadow_blur, " opacity=", sun.shadow_opacity)
	_log("RUN070: ssao=", world.world_env.environment.ssao_enabled,
		" intensity=", world.world_env.environment.ssao_intensity,
		" radius=", world.world_env.environment.ssao_radius)
	world.apply_quality(1)
	hud._highlight_quality(1)
	hud.set_touch_ui(true)
	await _wait_s(2.0)
	for s in SHOTS:
		var pos: Vector3 = s[1]
		if s[0] == "topdown_city":
			pos.y = 1200.0
			world.world_env.environment.fog_enabled = false
			var water := world.get_node_or_null("Water")
			if water != null:
				water.visible = false
		else:
			pos.y = world.ground_height(pos.x, pos.z) + float(s[4])
		player.spawn_at(pos, float(s[2]))
		player.pitch = float(s[3])
		player.head.rotation.x = player.pitch
		world.streamer.update_streaming()
		await _wait_s(1.5)
		await _shot(s[0])
		_log("RUN070: [", s[0], "] pos=", player.global_position,
			" zone=", ZoneLogic.zone_name(world.zone_at_player()),
			" fps=", Engine.get_frames_per_second())
		_log("RUN070: [", s[0], "] chunks=", world.streamer.loaded_count(),
			" draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			" prims=", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if s[0] == "topdown_city":
			world.world_env.environment.fog_enabled = true
			var water2 := world.get_node_or_null("Water")
			if water2 != null:
				water2.visible = true
	for n in ["ground_closeup", "field_meadow", "city_spawn", "city_core", "topdown_city", "jungle", "jungle_path", "village", "village_market", "shadow_city", "coast"]:
		var src := FileAccess.open("res://screenshots/%s.png" % n, FileAccess.READ)
		if src == null:
			continue
		var data := src.get_buffer(src.get_length())
		src.close()
		var dst := FileAccess.open("res://screenshots/v070_%s.png" % n, FileAccess.WRITE)
		if dst != null:
			dst.store_buffer(data)
			dst.close()
	_log("RUN070: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _shot(name: String) -> void:
	if world != null and world.missions != null:
		world.missions.refresh_hud_distance()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/%s.png" % name)
	_log("RUN070: shot saved screenshots/", name, ".png ", img.get_size())
