# Colour-code the guard's meshes to identify which mesh the spikes belong to.
extends Node

const COLORS := [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 0),
	Color(1, 0, 1), Color(0, 1, 1), Color(1, 0.5, 0), Color(0.5, 0, 1),
	Color(0, 0.5, 0.5), Color(1, 0.5, 0.5), Color(0.5, 0.5, 0), Color(0.5, 1, 0.5)]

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
	cam.look_at_from_position(Vector3(3.2, 2.2, 4.2), Vector3(0, 0.9, 0))
	cam.fov = 50.0
	cam.current = true
	await get_tree().process_frame
	var packed: PackedScene = load("res://assets/npcs/low_poly_queenskings_guard.glb")
	var inst: Node = packed.instantiate()
	var holder := Node3D.new()
	holder.add_child(inst)
	add_child(holder)
	await get_tree().process_frame
	# colour-code each mesh + print the mapping
	var idx := 0
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = COLORS[idx % COLORS.size()]
		mi.material_override = mat
		print("COLOR: ", mi.name, " -> ", COLORS[idx % COLORS.size()])
		idx += 1
	# scale like the viewer (raw_h 19.54 -> 1.8 m)
	var sk := holder.find_child("Skeleton3D", true, false) as Skeleton3D
	# centre via the same fit: reuse simple AABB (good enough for colour ID)
	holder.scale = Vector3.ONE * (1.8 / 19.54)
	inst.position = Vector3(-0.214, 15.025, 0.051)
	# apply the split rotation in-tree
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		var rest: Transform3D = sk.get_bone_rest(bi)
		if bn.contains("Shoulder.l"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), -0.7), rest.origin))
		elif bn.contains("Shoulder.r"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), 0.7), rest.origin))
		elif bn.contains("Arm.l"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), -0.7), rest.origin))
		elif bn.contains("Arm.r"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), 0.7), rest.origin))
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/npc_models/guard_colors.png")
	print("COLOR: DONE")
	get_tree().quit()
