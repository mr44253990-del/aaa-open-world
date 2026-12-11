# v0.2 model viewer: render each NPC GLB alone, AABB-scaled to 1.8 m
# (child 1.25 m), on a grey ground disc, camera at a fixed 3/4 angle.
# Lets me judge each model (diorama? T-pose? clothing?) before placing it.
extends Node

const FILES := [
	["Rahim", "low_poly_queenskings_guard.glb", 1.8],
	["Karim", "the_noble_craftsman.glb", 1.8],
	["Amina", "simple_low-poly_woman_villager.glb", 1.7],
	["Sakib", "desi_villager.glb", 1.8],
	["Jamal", "low_poly_farmer_man.glb", 1.8],
	["Rafiq", "fisherman_low_poly.glb", 1.8],
	["Tenzing", "hiker.glb", 1.8],
	["Arif", "the_adventurer.glb", 1.8],
	["Rafi", "low-poly_cartoon_boy_character.glb", 1.25],
	["Dadi", "old_village_granny.glb", 1.6],
]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots/npc_models")
	# light + sky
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
	# ground disc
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
	await get_tree().process_frame
	for f in FILES:
		var holder := await _load_model(String(f[1]), float(f[2]))
		if holder == null:
			print("MODELVIEW: FAIL ", f[0])
			continue
		add_child(holder)
		# Pose MUST be set while the skeleton is inside the tree: the
		# rendering server's bone copy is only updated for in-tree poses.
		_fix_tpose(holder)
		# play any animation (granny) for 1.5 s so the pose is live
		var ap := holder.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and not ap.get_animation_list().is_empty():
			ap.play(ap.get_animation_list()[0])
			print("MODELVIEW: ", f[0], " playing anim ", ap.get_animation_list()[0])
		await _wait_s(1.5)
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://screenshots/npc_models/%s.png" % String(f[0]).to_lower())
		print("MODELVIEW: shot ", f[0])
		holder.queue_free()
		await get_tree().process_frame
	print("MODELVIEW: DONE")
	get_tree().quit()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

# Same AABB scaling as NPCBuilder, + the boy fallback: if the rendered
# height is degenerate (<0.2 m), reset a 0.01-scale FBX ancestor and retry.
# Centring uses the AVERAGE of per-mesh AABB centres (robust: the min/max
# box is inflated by rotated long parts and far-flung diorama props).
# Diorama files exclude their environment meshes ("Plane*" ground/debris,
# the adventurer's ground disc) so the PERSON is centred, not the set.
func _load_model(file: String, target_h: float) -> Node3D:
	var packed: PackedScene = load("res://assets/npcs/" + file)
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	var holder := Node3D.new()
	holder.add_child(inst)
	add_child(holder)
	await get_tree().process_frame
	var excl: Array[String] = []
	if file == "the_noble_craftsman.glb" or file == "the_adventurer.glb":
		excl = ["Plane"]
	if file == "the_adventurer.glb":
		excl.append("Cylinder009")
	var fit := _fit(inst, holder, excl)
	if fit.size.y < 0.2:
		print("MODELVIEW: ", file, " degenerate h=", fit.size.y, " — resetting 0.01 ancestor scale")
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for ch in cur.get_children():
				stack.append(ch)
			var n3 := cur as Node3D
			if n3 != null and n3.scale.is_equal_approx(Vector3(0.01, 0.01, 0.01)):
				n3.scale = Vector3.ONE
				print("MODELVIEW: reset scale on ", cur.name)
		await get_tree().process_frame
		fit = _fit(inst, holder, excl)
	if fit.size.y < 0.05:
		holder.queue_free()
		return null
	var sc: float = target_h / fit.size.y
	inst.position = Vector3(-fit.position.x, -fit.position.y, -fit.position.z)
	holder.scale = Vector3.ONE * sc
	remove_child(holder)
	print("MODELVIEW: ", file, " raw_h=", snappedf(fit.size.y, 0.01), " scale=", snappedf(sc, 0.01), " centre=", fit.position)
	return holder

# Returns AABB whose position = (avg mesh-centre x, min-y feet, avg mesh-centre z)
# and size.y = full vertical extent. Excludes environment meshes by prefix.
func _fit(inst: Node, holder: Node3D, excl: Array[String]) -> AABB:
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
		var skip := false
		for p in excl:
			if String(mi.name).begins_with(p):
				skip = true
				break
		if skip:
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

# T-pose fix: lower the arms of the Mixamo hiker (Tenzing) so he stands
# with arms at his sides instead of stuck out sideways.
# KEY: set_bone_pose_rotation REPLACES the pose (rest orientation is
# lost), so the pose must be COMPOSED: pose = rest * R (rotation in the
# bone's local frame), and it must be set while the skeleton is inside
# the scene tree (the rendering server only picks up in-tree poses).
# Mixamo (hiker): rotate the SHOULDER bones, rest * RotX(+77 deg).
# The GUARD is deliberately NOT fixed: his model has TWO arm layers —
# the coat (weighted to Arm/Shoulder bones) and an underlying body mesh
# (Object_16, arm vertices weighted to the SPINE bones Bone.009/010,
# confirmed by probe_weights + the colour-coded render). Rotating the
# coat's arms drops them, but the body's arms stay out sideways and
# poke through the coat as long yellow spikes. Rotating the shoulders
# instead swings the chest vertices up into spikes (Shoulder.l carries
# 266 weight over the chest). A clean fix needs re-weighting in
# Blender, out of scope here — so the guard stays in his stiff
# toy-soldier T-pose, which reads fine for a royal guard.
func _fix_tpose(holder: Node3D) -> void:
	var sk := holder.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		var rest: Transform3D = sk.get_bone_rest(bi)
		if bn.contains("mixamorig_LeftShoulder") or bn.contains("mixamorig_RightShoulder"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(1, 0, 0), 1.35), rest.origin))
			print("MODELVIEW: lowered shoulder ", bn)
