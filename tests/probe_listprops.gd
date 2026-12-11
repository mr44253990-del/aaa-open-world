# v0.5 prop list probe: list every MeshInstance3D under the Props root
# whose mesh AABB is large (size.length > 150) with its world position,
# to identify the 7 meshes beam3_b hid (sz.z > 1000). Headless.
extends Node

func _ready() -> void:
	get_tree().create_timer(300.0).timeout.connect(get_tree().quit)
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var world: World = main.get_node("World")
	world.quality = 2
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
	var props_root := world.get_node("Props")
	var count := 0
	var stack: Array = [props_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi != null and mi.mesh != null:
			var sz := mi.mesh.get_aabb().size
			if sz.length() > 150.0:
				count += 1
				print("BIGPROP: pos=", mi.global_position, " meshsize=", sz, " tris=", mi.mesh.get_surface_count())
	print("BIGPROP: total large meshes=", count, " DONE")
	get_tree().quit()
