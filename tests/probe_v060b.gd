# v0.6.0 Phase 1b: re-probe grass_pack_15 with the Sketchfab display
# platform ("Ground" checkerboard) and the "Man ref" scale figure
# excluded, so the template is ONLY the 15 grass tufts.
extends Node

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots/probe_v060")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.75, 0.90)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.95, 0.95, 0.95)
	e.ambient_light_energy = 1.15
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	cam.current = true
	var pb := PropsBuilder.new()
	add_child(pb)
	var arr: Array = pb._merge_glb("res://assets/sketchfab/grass_pack_15.glb", "height", 0.8, 0.0, ["Ground", "Man ref"])
	var tris := 0
	for t in arr:
		tris += int(t["tris"])
		print("V060B: template h=%.2f r=%.2f tris=%d" % [float(t["height"]), float(t["radius"]), int(t["tris"])])
	print("V060B: grass_pack_15 templates=", arr.size(), " total_tris=", tris)
	if not arr.is_empty():
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(40, 40)
		ground.mesh = pm
		ground.position = Vector3(0, -0.05, 0)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.45, 0.55, 0.30)
		ground.material_override = gm
		add_child(ground)
		var t: Dictionary = arr[0]
		var mi := MeshInstance3D.new()
		mi.mesh = t["mesh"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
		var r := float(t["radius"])
		cam.look_at_from_position(Vector3(r * 1.2 + 2.0, 2.5, r * 2.0 + 3.0), Vector3(0, 0.4, 0))
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://screenshots/probe_v060/grass_pack_15_fixed.png")
		print("V060B: shot saved")
	print("V060B: DONE")
	get_tree().quit()
