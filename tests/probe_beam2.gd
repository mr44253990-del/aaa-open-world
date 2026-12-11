# v0.5 beam probe 2: bisect the pale sky beam by hiding, in turn,
# (b) distant-mountain GLB meshes (recursive, by mesh resource path),
# (c) ALL props, (d) the water plane. Control shot (a) first.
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
		print("BEAM2: ", name, " image NULL")
		return
	img.save_png("res://screenshots/" + name + ".png")
	print("BEAM2: saved ", name)

func _hide_by_mesh_path(root: Node, needle: String) -> int:
	var n := 0
	for c in root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null and needle in str(mi.mesh.resource_path):
				mi.visible = false
				n += 1
		elif c is MultiMeshInstance3D:
			var mmi := c as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.mesh != null and needle in str(mmi.multimesh.mesh.resource_path):
				mmi.visible = false
				n += 1
		n += _hide_by_mesh_path(c, needle)
	return n

func _ready() -> void:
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
	await _shot("beam2_a_control")
	var props_root := world.get_node("Props")
	var n_mtn := _hide_by_mesh_path(props_root, "mountain")
	print("BEAM2: hid distant-mountain meshes=", n_mtn)
	await _shot("beam2_b_nomtn")
	props_root.visible = false
	await _shot("beam2_c_noprops")
	props_root.visible = true
	var water := world.get_node("Water")
	water.visible = false
	await _shot("beam2_d_nowater")
	print("BEAM2: DONE")
	get_tree().quit()
