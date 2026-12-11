# v0.9.0 Update 2 (Worker 3): replicate _merge_glb's AABB walk for
# banyan_tree.glb to find why the merged radius is 2272 m.
extends Node

func _ready() -> void:
	var glb: PackedScene = load("res://assets/sketchfab/banyan_tree.glb")
	var inst: Node = glb.instantiate()
	add_child(inst)
	var stack: Array[Node] = [inst]
	var mn := Vector3(1e9, 1e9, 1e9)
	var mx := Vector3(-1e9, -1e9, -1e9)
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
		print("BANYAN2: mesh=%s xf_origin=%s xf_scale=%s aabb_pos=%s aabb_size=%s" % [String(mi.name), str(xf.origin), str(xf.basis.get_scale()), str(ab.position), str(ab.size)])
		for corner in [ab.position, ab.position + Vector3(ab.size.x, 0, 0),
				ab.position + Vector3(0, ab.size.y, 0), ab.position + Vector3(0, 0, ab.size.z),
				ab.position + Vector3(ab.size.x, ab.size.y, 0), ab.position + Vector3(ab.size.x, 0, ab.size.z),
				ab.position + Vector3(0, ab.size.y, ab.size.z), ab.position + ab.size]:
			var p: Vector3 = xf * corner
			mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
			mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
		n += 1
	print("BANYAN2: meshes=", n, " mn=", mn, " mx=", mx, " span=", mx - mn)
	get_tree().quit()
