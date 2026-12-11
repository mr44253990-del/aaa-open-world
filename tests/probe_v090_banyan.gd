# v0.9.0 Update 2 (Worker 3): banyan_tree.glb merged to radius 2272 m —
# inspect every mesh's name + AABB to find the stray far-apart part
# (same class of bug as the autumn_house diorama platform).
extends Node

func _ready() -> void:
	var glb: PackedScene = load("res://assets/sketchfab/banyan_tree.glb")
	var inst: Node = glb.instantiate()
	add_child(inst)
	var stack: Array[Node] = [inst]
	var n := 0
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var nd: Node = mi
		while nd != null and nd != inst:
			var n3 := nd as Node3D
			if n3 != null:
				xf = n3.transform * xf
			nd = nd.get_parent()
		var ab := mi.mesh.get_aabb()
		var c: Vector3 = xf * ab.get_center()
		var tris := 0
		for s in mi.mesh.get_surface_count():
			var arrs: Array = mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
			var vx: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
			tris += (idx.size() if not idx.is_empty() else vx.size()) / 3
		print("BANYAN: mesh=%s centre=(%.1f, %.1f, %.1f) size=(%.1f, %.1f, %.1f) tris=%d" % [String(mi.name), c.x, c.y, c.z, ab.size.x, ab.size.y, ab.size.z, tris])
		n += 1
	print("BANYAN: meshes=", n, " DONE")
	get_tree().quit()
