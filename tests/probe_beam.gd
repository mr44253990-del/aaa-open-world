# v0.5 beam probe: the city/jungle/herb shots show a pale diagonal
# beam in the sky. Bisect it: (a) as-is, (b) glow off, (c) distant
# mountain GLBs hidden, (d) whole chunk streamer hidden (vegetation /
# props / roads / parks are chunk meshes).
extends Node

var main: Node
var world: World
var player: Player

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("BEAM: ", name, " image NULL")
		return
	img.save_png("res://screenshots/" + name + ".png")
	print("BEAM: saved ", name)

func _ready() -> void:
	# safety: never hang past the exec timeout
	get_tree().create_timer(420.0).timeout.connect(get_tree().quit)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	world.quality = 2
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
	world.apply_quality(2)
	await get_tree().create_timer(2.0).timeout
	player.spawn_at(Vector3(0, world.ground_height(0, 1040) + 2.0, 1040), 0.0)
	player.pitch = -0.03
	player.head.rotation.x = player.pitch
	await _shot("beam_a_glow_on")
	world.world_env.environment.glow_enabled = false
	await _shot("beam_b_glow_off")
	# hide distant mountain GLB instances (props root children whose
	# name contains "mountain")
	var hidden := 0
	for c in world.props.get_children():
		if "mountain" in c.name.to_lower():
			c.visible = false
			hidden += 1
	print("BEAM: hid distant-mountain nodes=", hidden)
	await _shot("beam_c_nomtn")
	world.streamer.visible = false
	await _shot("beam_d_nostreamer")
	print("BEAM: DONE")
	get_tree().quit()
