# v0.4 diagnostic (isolated): does a MeshBuilder road quad with a plain
# albedo StandardMaterial3D render, or only with vertex_color_use_as_albedo?
# The streaming road meshes exist in the scene (probe_roads: 6 meshes, sane
# AABBs) but render black/invisible, while vegetation meshes (same builder,
# vertex-colour material) render fine.
extends Node

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.25, 0.45, 0.75)
	psm.sky_horizon_color = Color(0.95, 0.65, 0.35)
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -140, 0)
	sun.light_color = Color(1.0, 0.85, 0.65)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	# ground plane (green, like terrain)
	var ground_mb := VegetationBuilder.MeshBuilder.new()
	ground_mb.add_quad(Vector3(-20, 0, -20), Vector3(20, 0, -20), Vector3(20, 0, 20), Vector3(-20, 0, 20), Color(0.3, 0.5, 0.2))
	var ground_mesh := ground_mb.build()
	var ground_mi := MeshInstance3D.new()
	ground_mi.mesh = ground_mesh
	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	ground_mi.material_override = gmat
	add_child(ground_mi)
	# quad A: plain albedo material (like _road_mat), 0.32 grey, lift 0.18
	var mb_a := VegetationBuilder.MeshBuilder.new()
	mb_a.add_quad(Vector3(-6, 0.18, -10), Vector3(-1, 0.18, -10), Vector3(-1, 0.18, 10), Vector3(-6, 0.18, 10), Color.WHITE)
	var mi_a := MeshInstance3D.new()
	mi_a.mesh = mb_a.build()
	var mat_a := StandardMaterial3D.new()
	mat_a.albedo_color = Color(0.32, 0.32, 0.34)
	mat_a.roughness = 0.95
	mi_a.material_override = mat_a
	add_child(mi_a)
	# quad B: same geometry, vertex-colour material (like vegetation)
	var mb_b := VegetationBuilder.MeshBuilder.new()
	mb_b.add_quad(Vector3(1, 0.18, -10), Vector3(6, 0.18, -10), Vector3(6, 0.18, 10), Vector3(1, 0.18, 10), Color(0.32, 0.32, 0.34))
	var mi_b := MeshInstance3D.new()
	mi_b.mesh = mb_b.build()
	var mat_b := StandardMaterial3D.new()
	mat_b.vertex_color_use_as_albedo = true
	mi_b.material_override = mat_b
	add_child(mi_b)
	# quad C: yellow dash with plain albedo material (like _road_line_mat)
	var mb_c := VegetationBuilder.MeshBuilder.new()
	mb_c.add_quad(Vector3(-0.45, 0.38, -3), Vector3(0.45, 0.38, -3), Vector3(0.45, 0.38, 3), Vector3(-0.45, 0.38, 3), Color.WHITE)
	var mi_c := MeshInstance3D.new()
	mi_c.mesh = mb_c.build()
	var mat_c := StandardMaterial3D.new()
	mat_c.albedo_color = Color(1.0, 0.78, 0.05)
	mi_c.material_override = mat_c
	add_child(mi_c)
	# camera above, looking straight down
	var cam := Camera3D.new()
	cam.position = Vector3(0, 15, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/probe_material.png")
	print("PROBE_MAT: saved probe_material.png (left=grey plain albedo, right=grey vertex-colour, centre=yellow dash)")
	get_tree().quit()
