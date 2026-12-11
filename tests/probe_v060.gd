# v0.6.0 Phase 1 diagnostic: merge + render every new GLB from the
# Palworld download batch (sess-630061060) so each file is judged
# (valid import? sane size? renders? alpha OK?) BEFORE it is wired
# into props.gd placement. Follows the tests/probe_templates.gd pattern.
extends Node

# file, scale mode, target size (m), group radius
const CANDS := [
	["tuft_of_grass.glb", "height", 0.8, 0.0],
	["stylized_grass_tuft.glb", "height", 0.7, 0.0],
	["spring_lungwort.glb", "height", 0.9, 1.0],
	["stylized_flowers_dandelions.glb", "height", 0.7, 1.0],
	["coconut_tree.glb", "height", 9.0, 0.0],
	["mango_tree.glb", "height", 10.0, 0.0],
	["medieval_house.glb", "height", 8.0, 0.0],
	["farmhouse.glb", "height", 8.0, 0.0],
	["log_cabin.glb", "height", 7.0, 0.0],
	["barn.glb", "height", 7.0, 0.0],
	["windmill.glb", "height", 15.0, 0.0],
	["stone_lantern.glb", "height", 2.5, 0.0],
	["park_bench.glb", "height", 1.0, 0.0],
	["grass_pack_15.glb", "height", 0.8, 1.0],
	["big_old_tree.glb", "height", 18.0, 0.0],
	["aztec_temple.glb", "height", 25.0, 0.0],
	["stone_pack.glb", "height", 2.0, 2.0],
]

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
	for c in CANDS:
		var t0 := Time.get_ticks_msec()
		var arr: Array = pb._merge_glb("res://assets/sketchfab/" + c[0], c[1], float(c[2]), float(c[3]), [])
		var tris := 0
		var hs := ""
		for t in arr:
			tris += int(t["tris"])
			hs += "h=%.1f r=%.1f tris=%d | " % [float(t["height"]), float(t["radius"]), int(t["tris"])]
		print("V060: ", c[0], " templates=", arr.size(), " total_tris=", tris, " merge_ms=", Time.get_ticks_msec() - t0, " ", hs)
		if arr.is_empty():
			print("V060: FAIL ", c[0])
			continue
		# Render: all templates in a row on a ground strip, camera far
		# enough to see the whole row; one shot per file.
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(120, 40)
		ground.mesh = pm
		ground.position = Vector3(0, -0.05, 0)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.45, 0.55, 0.30)
		ground.material_override = gm
		add_child(ground)
		var holders: Array[MeshInstance3D] = []
		var x := 0.0
		var max_h := 0.0
		var show := mini(arr.size(), 8)
		for i in show:
			var t: Dictionary = arr[i]
			var mi := MeshInstance3D.new()
			mi.mesh = t["mesh"]
			mi.position = Vector3(x, 0, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(mi)
			holders.append(mi)
			max_h = maxf(max_h, float(t["height"]))
			x += float(t["radius"]) * 2.0 + 2.0
		var row_w := maxf(x, 4.0)
		var dist := maxf(max_h * 1.6, row_w * 0.75) + 6.0
		cam.look_at_from_position(Vector3(row_w * 0.5 + dist * 0.45, max_h * 0.75 + 2.0, dist), Vector3(row_w * 0.5, max_h * 0.45, 0))
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var shot := "res://screenshots/probe_v060/%s.png" % String(c[0]).replace(".glb", "")
		img.save_png(shot)
		print("V060: shot ", shot, " templates_shown=", show)
		for h in holders:
			h.queue_free()
		ground.queue_free()
		await get_tree().process_frame
	print("V060: DONE")
	get_tree().quit()
