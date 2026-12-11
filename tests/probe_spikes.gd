# Compute the guard's SKINNED vertex positions (skeleton space) with the
# arm rotation applied, and find which vertices end up above the
# shoulder line, far out to the sides (the spike locations).
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://assets/npcs/low_poly_queenskings_guard.glb")
	var inst: Node = packed.instantiate()
	add_child(inst)
	await get_tree().process_frame
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	# apply the same arm rotation as _fix_tpose
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		var rest: Transform3D = sk.get_bone_rest(bi)
		if bn.contains("Arm.l"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), -1.35), rest.origin))
		elif bn.contains("Arm.r"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), 1.35), rest.origin))
	await get_tree().process_frame
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null or mi.skin == null:
			continue
		var mesh := mi.mesh as ArrayMesh
		if mesh == null:
			continue
		var skin: Skin = mi.skin
		# precompute per-bind global * inverse-bind transforms
		var xf: Array[Transform3D] = []
		for bi in skin.get_bind_count():
			var bname := skin.get_bind_name(bi)
			var sidx := sk.find_bone(bname)
			if sidx < 0:
				xf.append(Transform3D.IDENTITY)
			else:
				xf.append(sk.get_bone_global_pose(sidx) * skin.get_bind_pose(bi))
		for si in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(si)
			if arrays[Mesh.ARRAY_BONES] == null:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for vi in verts.size():
				var acc := Vector3.ZERO
				var wsum := 0.0
				var dom := ""
				var domw := 0.0
				for k in 4:
					var w: float = weights[vi * 4 + k]
					if w <= 0.001:
						continue
					var bi2: int = bones[vi * 4 + k]
					if bi2 < 0 or bi2 >= xf.size():
						continue
					acc += (xf[bi2] * verts[vi]) * w
					wsum += w
					if w > domw:
						domw = w
						dom = skin.get_bind_name(bi2)
				if wsum <= 0.001:
					continue
				acc /= wsum
				# spike zone: above the shoulder line (y > -2) and out (|x| > 3)
				if acc.y > -2.0 and absf(acc.x) > 3.0:
					print("SPIKE: mesh=", mi.name, " v=", verts[vi], " skinned=", acc, " dom_bone=", dom, " w=", snappedf(domw, 2.0))
	print("SPIKE: DONE")
	get_tree().quit()
