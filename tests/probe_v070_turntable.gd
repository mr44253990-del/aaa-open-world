# v0.7.0 W1 turntable probe — renders each hero GLB alone on a small
# ground disc under the game's sun, 2 angles, to verify it actually
# renders (textures present, no black/missing geometry) with tiny
# memory (one model at a time). Full-game screenshots were OOM-blocked
# on this VM (see phase notes); this proves the assets themselves.
extends Node

const FILES := [
	"hero_house_2.glb", "hero_house_forest.glb", "hero_house_small.glb",
	"hero_house_sweet.glb", "apple_tree.glb", "lemon_tree.glb",
	"papaya_tree.glb", "orange_tree.glb", "hero_flowers_pack.glb",
	"hero_flowers_pack2.glb", "hero_traffic_light.glb",
	"hero_fire_hydrant.glb", "hero_street_lamp.glb",
]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	# sky + sun (same as world.gd v0.7.0: -50 deg, PSSM4, blur 2.0)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.22, 0.48, 0.88)
	psm.sky_horizon_color = Color(0.74, 0.83, 0.93)
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -135, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 600.0
	sun.shadow_blur = 2.0
	sun.shadow_opacity = 0.85
	add_child(sun)
	# ground disc with the real PBR grass texture
	var ground := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 30.0
	cm.bottom_radius = 30.0
	cm.height = 0.2
	ground.mesh = cm
	ground.position = Vector3(0, -0.1, 0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = load("res://terrain/textures/grass.png")
	gmat.albedo_color = Color(0.65, 0.65, 0.65)
	gmat.roughness = 0.95
	ground.material_override = gmat
	add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	for f in FILES:
		var path: String = "res://assets/sketchfab/" + f
		var packed: PackedScene = load(path)
		if packed == null:
			print("TURNTABLE: FAIL load ", f)
			continue
		var inst: Node = packed.instantiate()
		add_child(inst)
		# centre the model on the origin, base at y=0
		var aabb := _collect_aabb(inst)
		var centre := aabb.get_center()
		var top := aabb.end.y
		(inst as Node3D).position = Vector3(-centre.x, -aabb.position.y, -centre.z)
		var size := maxf(maxf(aabb.size.x, aabb.size.y), aabb.size.z)
		var dist := size * 1.6 + 4.0
		for ang in [0.6, 2.4]:
			var dir := Vector3(sin(ang), 0, cos(ang))
			cam.position = dir * dist + Vector3(0, size * 0.45 + 2.0, 0)
			cam.look_at(Vector3(0, aabb.size.y * 0.4, 0), Vector3.UP)
			cam.current = true
			await get_tree().process_frame
			await get_tree().process_frame
			await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			var tag: String = f.replace(".glb", "") + ("_a" if ang < 1.0 else "_b")
			img.save_png("res://screenshots/v070_turn_%s.png" % tag)
			print("TURNTABLE: shot ", tag, " aabb=", aabb.size)
		inst.queue_free()
		await get_tree().process_frame
	print("TURNTABLE: DONE")
	get_tree().quit()

func _collect_aabb(node: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b: AABB = mi.mesh.get_aabb()
		b = mi.global_transform * b
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	if first:
		return AABB(Vector3.ZERO, Vector3.ONE)
	return box
