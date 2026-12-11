# v0.6.0 Phase 5c: re-shoot the dialogue screenshot cleanly.
# The first probe's dialogue shot captured the minimap close-up layer
# instead: _minimap_closeups() was called WITHOUT await, so the two
# coroutines raced and the dialogue capture landed while the map layer
# was still up. This probe does one thing only — build, talk to Rahim,
# shoot the dialogue panel — with everything awaited in order.
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_dialogue_p5.tscn
extends Node

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var world: World = main.get_node("World")
	var player: Player = main.get_node("Player")
	var hud: HUD = main.get_node("HUD")
	world.quality = 2
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
	print("P5D: world built")
	world.apply_quality(2)
	hud._highlight_quality(2)
	hud.set_touch_ui(true)
	await _wait_s(2.0)
	# Stand 4 m south of Rahim (10,1020), face north, talk.
	var pos := Vector3(10, world.ground_height(10, 1024) + 2.0, 1024)
	player.spawn_at(pos, 0.0)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.5)
	world.missions.try_interact()
	await _wait_s(1.0)
	print("P5D: dialogue open=", hud.is_dialogue_open(), " active_idx=", world.missions.active_idx)
	if world.missions != null:
		world.missions.refresh_hud_distance()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/v060_phase5_dialogue.png")
	print("P5D: shot saved res://screenshots/v060_phase5_dialogue.png")
	print("P5D: E2E welcome ", "PASS" if world.missions.active_idx == 1 else "FAIL")
	print("P5D: DONE")
	get_tree().quit()
