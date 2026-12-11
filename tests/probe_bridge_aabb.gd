extends Node

# One-shot probe: print the bridge GLB AABB (local space) so the
# car bridge-deck collision can be sized from real numbers.
# Run: godot --headless --path . res://tests/probe_bridge_aabb.tscn

func _ready() -> void:
	var ps: PackedScene = load("res://assets/sketchfab/bridge.glb")
	if ps == null:
		print("BRIDGE_AABB: load FAILED")
		get_tree().quit()
		return
	var inst := ps.instantiate() as Node3D
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	var aabb := AABB()
	var first := true
	var meshes := 0
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				meshes += 1
				var la: AABB = mi.mesh.get_aabb()
				var ga: AABB = mi.global_transform * la
				if first:
					aabb = ga
					first = false
				else:
					aabb = aabb.merge(ga)
	print("BRIDGE_AABB: meshes=", meshes, " pos=", aabb.position, " size=", aabb.size, " end=", aabb.end)
	print("BRIDGE_AABB: inst_scale=", inst.scale, " inst_rot=", inst.rotation)
	get_tree().quit()
