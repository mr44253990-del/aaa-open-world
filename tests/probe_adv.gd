# Adventurer per-mesh AABBs: which meshes are the man vs the diorama?
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://assets/npcs/the_adventurer.glb")
	var inst: Node = packed.instantiate()
	add_child(inst)
	await get_tree().process_frame
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var ab := mi.mesh.get_aabb()
		var xf: Transform3D = mi.get_global_transform()
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for corner in [ab.position, ab.position + Vector3(ab.size.x, 0, 0),
				ab.position + Vector3(0, ab.size.y, 0), ab.position + Vector3(0, 0, ab.size.z),
				ab.position + Vector3(ab.size.x, ab.size.y, 0), ab.position + Vector3(ab.size.x, 0, ab.size.z),
				ab.position + Vector3(0, ab.size.y, ab.size.z), ab.position + ab.size]:
			var p: Vector3 = xf * corner
			mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
			mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
		print("ADV: ", mi.name, " y ", snappedf(mn.y, 1.0), "..", snappedf(mx.y, 1.0), " x ", snappedf(mn.x, 1.0), "..", snappedf(mx.x, 1.0), " z ", snappedf(mn.z, 1.0), "..", snappedf(mx.z, 1.0))
	print("ADV: DONE")
	get_tree().quit()
