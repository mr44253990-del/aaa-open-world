# v0.4 diagnostic: is MeshBuilder.add_quad's winding reversed?
# Quad A: add_quad corners CCW-from-above (same order streaming.gd uses).
# Quad B: same corners in REVERSED order.
# Quad C: a Godot PlaneMesh (known good) as control.
# Camera looks straight down from 15 m. If A is invisible and B/C show,
# add_quad faces down and every road quad in the game is culled from above.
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
	sun.light_energy = 1.25
	add_child(sun)
	# big ground (PlaneMesh control base, dark green)
	var gnd := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	gnd.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.4, 0.15)
	gnd.material_override = gm
	add_child(gnd)
	# Quad A (left): add_quad, CCW-from-above order, red
	var mb_a := VegetationBuilder.MeshBuilder.new()
	mb_a.add_quad(Vector3(-9, 0.2, -5), Vector3(-3, 0.2, -5), Vector3(-3, 0.2, 5), Vector3(-9, 0.2, 5), Color(0.9, 0.1, 0.1))
	var mi_a := MeshInstance3D.new()
	mi_a.mesh = mb_a.build()
	var mat_a := StandardMaterial3D.new()
	mat_a.vertex_color_use_as_albedo = true
	mi_a.material_override = mat_a
	add_child(mi_a)
	# Quad B (right): add_quad, REVERSED corner order, blue
	var mb_b := VegetationBuilder.MeshBuilder.new()
	mb_b.add_quad(Vector3(9, 0.2, 5), Vector3(3, 0.2, 5), Vector3(3, 0.2, -5), Vector3(9, 0.2, -5), Color(0.1, 0.1, 0.9))
	var mi_b := MeshInstance3D.new()
	mi_b.mesh = mb_b.build()
	var mat_b := StandardMaterial3D.new()
	mat_b.vertex_color_use_as_albedo = true
	mi_b.material_override = mat_b
	add_child(mi_b)
	# Quad C (centre): PlaneMesh control, yellow
	var mi_c := MeshInstance3D.new()
	var pc := PlaneMesh.new()
	pc.size = Vector2(4, 10)
	mi_c.mesh = pc
	mi_c.position = Vector3(0, 0.2, 0)
	var mat_c := StandardMaterial3D.new()
	mat_c.albedo_color = Color(0.95, 0.85, 0.1)
	mi_c.material_override = mat_c
	add_child(mi_c)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 15, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	print("PROBE_WIND: cam forward=", -cam.global_transform.basis.z, " viewport cam=", get_viewport().get_camera_3d())
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/probe_winding.png")
	print("PROBE_WIND: saved (left=A red add_quad, centre=C yellow PlaneMesh, right=B blue reversed)")
	get_tree().quit()
