# v0.3b reshoot: re-take ONLY mission_peak + mission_market with fixed
# framing (peak faces south, market stands 6 m south of the well).
# Missions are already verified PASS by the full runner; this just fixes
# the two bad screenshots (peak was a blurry snow wall, market was
# inside the well GLB). Run after the full runner.
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			break
	world.apply_quality(2)
	hud.set_touch_ui(true)
	await _wait_s(2.0)
	# Peak: face south for the vista
	_tp(Vector3(500, 0, -3400), 3.14, -0.18)
	await _shot("mission_peak")
	# Market well: 6 m south, face north at the well
	_tp(Vector3(2900, 0, 1206), 0.0, -0.02)
	await _shot("mission_market")
	print("RESHOOT: DONE")
	get_tree().quit()

func _tp(xz: Vector3, yaw: float, pitch: float) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.5)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/%s.png" % name)
	print("RESHOOT: shot saved ", name)
