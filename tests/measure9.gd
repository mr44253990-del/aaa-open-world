extends Node

func _ready() -> void:
	var dir := DirAccess.open("res://assets/sketchfab")
	var files: PackedStringArray = dir.get_files()
	files.sort()
	for f in files:
		if not f.ends_with(".glb") or f not in ["banana_tree_low_poly.glb","bamboo_bush.glb","jungle_tree.glb","stylized_bush.glb","fern_grass_02.glb","old_well_with_hanging_bucket.glb","low_poly_wooden_cart.glb","fence_pack_-_low_poly_game_ready.glb","low_poly_traditional_market_stall.glb"]:
			continue
		var path := "res://assets/sketchfab/" + f
		var scene: PackedScene = load(path)
		if scene == null:
			print("MEASURE: ", f, " LOAD FAILED")
			continue
		var inst: Node = scene.instantiate()
		add_child(inst)
		await get_tree().process_frame
		await get_tree().process_frame
		var aabb := _collect_aabb(inst)
		var count := _count_meshes(inst)
		print("MEASURE: %s | aabb_min=%s max=%s size=%s | meshes=%d" % [f, str(aabb.position), str(aabb.end), str(aabb.size), count])
		inst.queue_free()
		await get_tree().process_frame
	print("MEASURE: DONE")
	get_tree().quit()

func _collect_aabb(node: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in _find_meshes(node):
		var m: Mesh = mi.mesh
		if m == null:
			continue
		var b: AABB = m.get_aabb()
		b = mi.global_transform * b
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	if first:
		return AABB(Vector3.ZERO, Vector3.ZERO)
	return box

func _find_meshes(node: Node) -> Array:
	var out: Array = []
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			out.append(n)
		for ch in n.get_children():
			stack.append(ch)
	return out

func _count_meshes(node: Node) -> int:
	return _find_meshes(node).size()
