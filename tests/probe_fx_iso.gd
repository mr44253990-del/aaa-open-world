extends Node3D

# v0.6.0 Phase 4 isolation probe: NO world build — just a camera, a
# light, a sky, and the MissionEffects node. Fires each effect type
# 6 m in front of the camera and screenshots it, so particle colour,
# confetti tint and floating-text glyphs can be judged without the
# 70 s world build or the 1 fps mission flow in the way.
# Run: xvfb-run ... Godot --path . --resolution 1920x1080
#   --rendering-driver opengl3 res://tests/probe_fx_iso.tscn
# Saves screenshots/v060_phase4_iso_<name>.png.

func _shot(name: String) -> void:
	# 2 frames: the captured viewport texture lags one frame behind
	# the particle simulation, so a 1-frame wait can catch the burst
	# before its first simulated step is presented.
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/v060_phase4_iso_%s.png" % name
	img.save_png(path)
	print("ISOPROBE: shot saved ", path)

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
	# Green ground plane so particles/text read against something.
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.45, 0.2)
	ground.material_override = gm
	ground.position = Vector3(0, 0, 0)
	add_child(ground)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.5, 10)
	add_child(cam)
	cam.look_at(Vector3(0, 1.5, 0), Vector3.UP)
	cam.current = true
	var fx := MissionEffects.new()
	add_child(fx)
	fx.setup(2)
	print("ISOPROBE: effects ready, sounds=", fx._sounds.keys())
	# Progress puff (green) + "+1" text FIRST, alone, so the green
	# dots can be judged without the gold accept burst in the frame.
	fx.progress_puff(Vector3(0, 0, 0), "Herb +1  1/5")
	await _shot("progress")
	# Accept burst (gold) + ring + floating text, 6 m ahead.
	fx.accept_burst(Vector3(-3, 0, 0), "Test")
	await _shot("accept")
	# Complete burst (gold) + confetti + rings + big text, 6 m ahead.
	fx.complete_burst(Vector3(3, 0, 0), "Test")
	await _shot("complete")
	# Same complete burst half a second later (mid-flight spread).
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 500:
		await get_tree().process_frame
	await _shot("complete_late")
	print("ISOPROBE: DONE")
	get_tree().quit()
