# Guard mesh weights: which bones influence the arm vertices, and where
# are the vertices weighted to IK / blade / shoulder bones?
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://assets/npcs/low_poly_queenskings_guard.glb")
	var inst: Node = packed.instantiate()
	add_child(inst)
	await get_tree().process_frame
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mesh := mi.mesh as ArrayMesh
		if mesh == null:
			continue
		var skin: Skin = mi.skin
		if skin == null:
			continue
		# per-bone weight totals + vertex position range per bone.
		# NOTE: ARRAY_BONES stores SKIN BIND indices, not skeleton bone
		# indices — map them via skin.get_bind_name() -> find_bone().
		var totals := {}
		var ranges := {}
		for si in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(si)
			if arrays[Mesh.ARRAY_BONES] == null:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for vi in verts.size():
				for k in 4:
					var w: float = weights[vi * 4 + k]
					if w <= 0.001:
						continue
					var bind_idx: int = bones[vi * 4 + k]
					var bname: String = String(skin.get_bind_name(bind_idx)) if (bind_idx >= 0 and bind_idx < skin.get_bind_count()) else ("?%d" % bind_idx)
					totals[bname] = float(totals.get(bname, 0.0)) + w
					var p: Vector3 = verts[vi]
					if not ranges.has(bname):
						ranges[bname] = [p, p]
					var r: Array = ranges[bname]
					r[0] = Vector3(minf(r[0].x, p.x), minf(r[0].y, p.y), minf(r[0].z, p.z))
					r[1] = Vector3(maxf(r[1].x, p.x), maxf(r[1].y, p.y), maxf(r[1].z, p.z))
		print("W: mesh ", mi.name)
		var keys: Array = totals.keys()
		keys.sort()
		for bname in keys:
			var r: Array = ranges[bname]
			print("W:   ", bname, " total_w=", snappedf(float(totals[bname]), 1.0), " verts y ", snappedf(r[0].y, 1.0), "..", snappedf(r[1].y, 1.0), " x ", snappedf(r[0].x, 1.0), "..", snappedf(r[1].x, 1.0))
	print("W: DONE")
	get_tree().quit()
