# v0.4 diagnostic 2: WHY do MeshBuilder quads not render?
# Prints vertex/index counts + AABB for: add_quad, add_box, add_tri.
# Renders all three side by side with a PlaneMesh control.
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
	var gnd := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 40)
	gnd.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.2, 0.4, 0.15)
	gnd.material_override = gm
	add_child(gnd)
	var vmat := StandardMaterial3D.new()
	vmat.vertex_color_use_as_albedo = true
	# A: add_quad (red), x -14..-8
	var mb_a := VegetationBuilder.MeshBuilder.new()
	mb_a.add_quad(Vector3(-14, 0.2, -5), Vector3(-8, 0.2, -5), Vector3(-8, 0.2, 5), Vector3(-14, 0.2, 5), Color(0.9, 0.1, 0.1))
	print("PROBE_Q: A verts=", mb_a.verts.size(), " idx=", mb_a.indices.size())
	var mi_a := MeshInstance3D.new()
	var mesh_a := mb_a.build()
	mi_a.mesh = mesh_a
	mi_a.material_override = vmat
	add_child(mi_a)
	if mesh_a != null:
		print("PROBE_Q: A mesh surfaces=", mesh_a.get_surface_count(), " aabb=", mesh_a.get_aabb())
		var arrs: Array = mesh_a.surface_get_arrays(0)
		print("PROBE_Q: A array verts=", (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), " normals=", (arrs[Mesh.ARRAY_NORMAL] as PackedVector3Array), " colors=", (arrs[Mesh.ARRAY_COLOR] as PackedColorArray).size(), " idx=", (arrs[Mesh.ARRAY_INDEX] as PackedInt32Array))
	# B: add_box (blue), centre x -2
	var mb_b := VegetationBuilder.MeshBuilder.new()
	mb_b.add_box(Vector3(-2, 1.0, 0), Vector3(4, 1.6, 4), Color(0.1, 0.1, 0.9))
	print("PROBE_Q: B verts=", mb_b.verts.size(), " idx=", mb_b.indices.size())
	var mi_b := MeshInstance3D.new()
	mi_b.mesh = mb_b.build()
	mi_b.material_override = vmat
	add_child(mi_b)
	# C: add_tri (yellow), x 4..10
	var mb_c := VegetationBuilder.MeshBuilder.new()
	mb_c.add_tri(Vector3(4, 0.2, -5), Vector3(10, 0.2, -5), Vector3(7, 0.2, 5), Color(0.95, 0.85, 0.1))
	mb_c.add_tri(Vector3(4, 0.2, 5), Vector3(10, 0.2, 5), Vector3(7, 0.2, -5), Color(0.95, 0.85, 0.1))
	print("PROBE_Q: C verts=", mb_c.verts.size(), " idx=", mb_c.indices.size())
	var mi_c := MeshInstance3D.new()
	mi_c.mesh = mb_c.build()
	mi_c.material_override = vmat
	add_child(mi_c)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 18, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	cam.fov = 70.0
	add_child(cam)
	cam.current = true
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/probe_quads.png")
	print("PROBE_Q: saved (left=A red quad, mid=B blue box, right=C yellow tris)")
	get_tree().quit()
