extends Node3D

# One-off colour diagnostic: fire the SAME _fire_burst at the same
# spot with GREEN, then WHITE, then GOLD, and screenshot each.
# The green progress puff was invisible in two iso runs while the
# gold accept burst was visible — this isolates whether the colour
# value itself is the cause.
# Run: xvfb-run ... Godot --path . --resolution 1920x1080
#   --rendering-driver opengl3 res://tests/probe_fx_color.tscn

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/v060_phase4_color_%s.png" % name)
	print("COLORPROBE: shot saved ", name)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.22, 0.48, 0.88)
	psm.sky_horizon_color = Color(0.74, 0.83, 0.93)
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_node.environment = env
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -135, 0)
	sun.light_energy = 1.45
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.45, 0.2)
	ground.material_override = gm
	add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.5, 10)
	add_child(cam)
	cam.look_at(Vector3(0, 1.5, 0), Vector3.UP)
	cam.current = true
	var fx := MissionEffects.new()
	add_child(fx)
	fx.setup(2)
	# Wait for rendered frames first: a restart issued before the
	# first rendered frame never presents (see _warm_up note).
	await get_tree().process_frame
	await get_tree().process_frame
	for c in [["green", Color(0.3, 1.0, 0.45)], ["white", Color(1, 1, 1)], ["gold", Color(1.0, 0.8, 0.15)]]:
		fx._fire_burst(Vector3(0, 1.5, 0), c[1], 24, 7.0, 2.0)
		print("COLORPROBE: fired ", c[0], " emitting=", fx._burst.emitting,
			" amount=", fx._burst.amount, " lifetime=", fx._burst.lifetime,
			" mat_color=", fx._burst_mat.color, " draw_emission=", fx._burst_draw_mat.emission)
		await _shot(c[0])
	print("COLORPROBE: DONE")
	get_tree().quit()
