# v0.6.0 Phase 2 diagnostic: render autumn_house WITH the platform
# meshes excluded (same excludes as PROP_DEFS) from top + side, to see
# what remains of the diorama (road strip? car? tree?) — the jungle
# shot still shows a pale slab at bottom-right after the exclusion.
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
	var arr: Array = pb._merge_glb("res://assets/sketchfab/autumn_house.glb", "height", 9.0, 0.0, ["polySurface637", "polySurface638"])
	print("AUTUMN2: templates=", arr.size())
	for t in arr:
		print("AUTUMN2: h=%.2f r=%.2f tris=%d" % [float(t["height"]), float(t["radius"]), int(t["tris"])])
	if not arr.is_empty():
		var t: Dictionary = arr[0]
		var mi := MeshInstance3D.new()
		mi.mesh = t["mesh"]
		add_child(mi)
		var r := float(t["radius"])
		cam.look_at_from_position(Vector3(0, r * 2.5 + 12.0, 0.01), Vector3(0, 0, 0))
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("res://screenshots/probe_v060/top_autumn_house_noplat.png")
		print("AUTUMN2: top shot saved")
		cam.look_at_from_position(Vector3(r * 2.0 + 8.0, 6.0, r * 2.0 + 8.0), Vector3(0, 2.0, 0))
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var img2 := get_viewport().get_texture().get_image()
		img2.save_png("res://screenshots/probe_v060/side_autumn_house_noplat.png")
		print("AUTUMN2: side shot saved")
	print("AUTUMN2: DONE")
	get_tree().quit()
