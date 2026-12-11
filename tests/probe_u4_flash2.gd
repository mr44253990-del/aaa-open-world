# v0.9.0 Update 4 Part A — flashlight mini-probe.
# The U4 diag probe showed a paradox: at 22:00 the road-centre
# sample was BRIGHT BLUE with the flashlight OFF (0.110, 0.314,
# 0.469) and nearly BLACK with it ON (0.012, 0.011, 0.043) — the
# light seemingly darkened the scene, and no warm pool was visible
# on the road in either shot. This probe isolates the cause:
# the day/night cycle is FROZEN (cycle_enabled=false) so time
# cannot drift, and it prints time_hour + sun light_energy +
# ambient energy + sky-top colour at each step, and samples three
# screen bands (sky / centre road / near road) OFF and ON.
# If the environment values are identical OFF vs ON, the darkening
# is a renderer/light interaction, not the day/night system.
# Run (xvfb): Godot --path . --resolution 1280x720
#   --rendering-driver opengl3 res://tests/probe_u4_flash2.tscn
extends Node

var main: Node
var world: World
var player: Player
var dn: Node

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _sample_band(y0f: float, y1f: float) -> String:
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var rs := 0.0
	var gs := 0.0
	var bs := 0.0
	var n := 0
	for y in range(int(h * y0f), int(h * y1f)):
		for x in range(int(w * 0.42), int(w * 0.58), 4):
			var c := img.get_pixel(x, y)
			rs += c.r
			gs += c.g
			bs += c.b
			n += 1
	if n == 0:
		return "no pixels"
	return "(%.3f, %.3f, %.3f)" % [rs / n, gs / n, bs / n]

func _env_state(tag: String) -> void:
	var env: Environment = world.world_env.environment
	var psm := env.sky.sky_material as ProceduralSkyMaterial
	print("U4FL2: ", tag, " time=", dn.get("time_hour"), " cycle=", dn.get("cycle_enabled"),
		" sun_energy=", world.sun.light_energy, " ambient=", env.ambient_light_energy,
		" sky_top=", psm.sky_top_color if psm != null else "null",
		" flash_energy=", (player.get("_flashlight") as SpotLight3D).light_energy)

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/%s.png" % name)
	print("U4FL2: shot saved ", name)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	dn = main.get_node("DayNight")
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U4FL2: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U4FL2: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# Freeze the clock at 22:00 so nothing can drift between samples.
	dn.set("cycle_enabled", false)
	dn.set_time(22.0)
	player.spawn_at(Vector3(0, world.ground_height(0, 1100) + 2.0, 1100), 0.0)
	player.pitch = -0.05
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(3.0)
	player.set_flashlight(false)
	await _frames(3)
	_env_state("OFF")
	print("U4FL2: OFF sky(5-25%)=", _sample_band(0.05, 0.25),
		" centre(55-75%)=", _sample_band(0.55, 0.75),
		" near-road(80-95%)=", _sample_band(0.80, 0.95))
	await _shot("v090_u4_flash2_off")
	player.set_flashlight(true)
	await _frames(3)
	_env_state("ON")
	print("U4FL2: ON sky(5-25%)=", _sample_band(0.05, 0.25),
		" centre(55-75%)=", _sample_band(0.55, 0.75),
		" near-road(80-95%)=", _sample_band(0.80, 0.95))
	await _shot("v090_u4_flash2_on")
	print("U4FL2: DONE")
	get_tree().quit()
