# v0.3: verify the re-weighted guard GLB + arms-down pose in isolation.
# Loads low_poly_queenskings_guard_fixed.glb, scales to 1.8 m, applies the
# guard shoulder pose (rest * RotZ ∓77 deg), screenshots front + side.
# Run: xvfb-run godot --path . --rendering-driver opengl3 res://tests/probe_guard_fixed.tscn
extends Node

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots/npc_models")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.75, 0.8, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.9, 0.9)
	e.ambient_light_energy = 1.2
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 3.0
	cm.bottom_radius = 3.0
	cm.height = 0.1
	ground.mesh = cm
	ground.position = Vector3(0, -0.05, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.55, 0.55)
	ground.material_override = gm
	add_child(ground)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	# load + fit (same AABB logic as NPCBuilder)
	var packed: PackedScene = load("res://assets/npcs/low_poly_queenskings_guard_fixed.glb")
	if packed == null:
		print("GUARDFIX: FAIL load fixed GLB")
		get_tree().quit()
		return
	var inst: Node = packed.instantiate()
	var holder := Node3D.new()
	holder.add_child(inst)
	add_child(holder)
	await get_tree().process_frame
	await get_tree().process_frame
	var fit := _fit(inst, holder)
	print("GUARDFIX: raw_h=", snappedf(fit.size.y, 0.01), " centre=", fit.position)
	var sc: float = 1.8 / fit.size.y
	inst.position = Vector3(-fit.position.x, -fit.position.y, -fit.position.z)
	holder.scale = Vector3.ONE * sc
	# apply the guard shoulder pose in-tree
	var sk := holder.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		print("GUARDFIX: no skeleton!")
	else:
		for bi in sk.get_bone_count():
			var bn := sk.get_bone_name(bi)
			var rest: Transform3D = sk.get_bone_rest(bi)
			if bn.contains("Shoulder.l"):
				sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), -1.35), rest.origin))
				print("GUARDFIX: lowered ", bn)
			elif bn.contains("Shoulder.r"):
				sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), 1.35), rest.origin))
				print("GUARDFIX: lowered ", bn)
	# front shot
	cam.look_at_from_position(Vector3(0.4, 1.6, 4.5), Vector3(0, 0.9, 0))
	cam.fov = 50.0
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_s(1.0)
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/npc_models/guard_fixed_front.png")
	print("GUARDFIX: front shot saved")
	# side shot
	cam.look_at_from_position(Vector3(4.5, 1.6, 0.4), Vector3(0, 0.9, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_s(1.0)
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("res://screenshots/npc_models/guard_fixed_side.png")
	print("GUARDFIX: side shot saved")
	print("GUARDFIX: DONE")
	get_tree().quit()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _fit(inst: Node, holder: Node3D) -> AABB:
	var mn := Vector3(1e9, 1e9, 1e9)
	var mx := Vector3(-1e9, -1e9, -1e9)
	var cx := 0.0
	var cz := 0.0
	var n := 0
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf: Transform3D = holder.get_global_transform().affine_inverse() * mi.get_global_transform()
		var ab := mi.mesh.get_aabb()
		var lmn := Vector3(1e9, 1e9, 1e9)
		var lmx := Vector3(-1e9, -1e9, -1e9)
		for corner in [ab.position, ab.position + Vector3(ab.size.x, 0, 0),
				ab.position + Vector3(0, ab.size.y, 0), ab.position + Vector3(0, 0, ab.size.z),
				ab.position + Vector3(ab.size.x, ab.size.y, 0), ab.position + Vector3(ab.size.x, 0, ab.size.z),
				ab.position + Vector3(0, ab.size.y, ab.size.z), ab.position + ab.size]:
			var p: Vector3 = xf * corner
			lmn = Vector3(minf(lmn.x, p.x), minf(lmn.y, p.y), minf(lmn.z, p.z))
			lmx = Vector3(maxf(lmx.x, p.x), maxf(lmx.y, p.y), maxf(lmx.z, p.z))
		mn = Vector3(minf(mn.x, lmn.x), minf(mn.y, lmn.y), minf(mn.z, lmn.z))
		mx = Vector3(maxf(mx.x, lmx.x), maxf(mx.y, lmx.y), maxf(mx.z, lmx.z))
		cx += (lmn.x + lmx.x) * 0.5
		cz += (lmn.z + lmx.z) * 0.5
		n += 1
	if n == 0:
		return AABB(Vector3.ZERO, Vector3.ZERO)
	return AABB(Vector3(cx / n, mn.y, cz / n), Vector3(0, mx.y - mn.y, 0))
