# v0.4 diagnostic: are the streaming road meshes (strips, yellow dashes,
# white edge lines, walkways) actually IN the scene with sane geometry —
# and do they RENDER? The v0.4 city_spawn shows a black road with no
# dashes and no sidewalks, so either the meshes are missing/culled or
# their material renders black. This probe prints mesh stats + takes a
# 15 m top-down shot and an eye-level shot of the main street.
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var world = main.get_node("World")
	var player = main.get_node("Player")
	main._on_play_requested(false)
	var t0 := Time.get_ticks_msec()
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			print("PROBE_ROADS: BUILD TIMEOUT")
			break
	print("PROBE_ROADS: world built")
	# --- inspect the spawn chunk (4,5): x 0..1000, z 1000..2000 ---
	var root = world.streamer._loaded.get(Vector2i(4, 5))
	if root == null:
		print("PROBE_ROADS: chunk (4,5) NOT LOADED, loaded=", world.streamer._loaded.keys())
	else:
		print("PROBE_ROADS: chunk (4,5) children=", root.get_child_count())
		for ch in root.get_children():
			if ch is MeshInstance3D:
				var m: ArrayMesh = ch.mesh
				var nv := 0
				var aabb := AABB()
				if m != null and m.get_surface_count() > 0:
					var arrs: Array = m.surface_get_arrays(0)
					nv = (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
					aabb = m.get_aabb()
				var matinfo := "?"
				var mo = ch.material_override
				if mo is StandardMaterial3D:
					var sm := mo as StandardMaterial3D
					matinfo = "albedo=%s emis=%s e=%s vc=%s" % [str(sm.albedo_color), str(sm.emission), str(sm.emission_energy_multiplier), str(sm.vertex_color_use_as_albedo)]
				print("PROBE_ROADS: mesh ", ch.name, " verts=", nv, " aabb=", aabb, " vis=", ch.visible, " ", matinfo)
	print("PROBE_ROADS: ground at (0,1040)=", world.ground_height(0, 1040))
	# --- top-down shot 15 m above the road ---
	player.spawn_at(Vector3(0, 0, 1040), 0.0)
	player.global_position = Vector3(0, world.ground_height(0, 1040) + 15.0, 1040)
	player.pitch = -1.53
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/probe_road_top.png")
	print("PROBE_ROADS: saved probe_road_top.png")
	# --- eye-level shot looking down at the road 5 m ahead ---
	player.spawn_at(Vector3(0, 0, 1040), 0.0)
	player.pitch = -0.35
	player.head.rotation.x = player.pitch
	await get_tree().process_frame
	await get_tree().process_frame
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("res://screenshots/probe_road_eye.png")
	print("PROBE_ROADS: saved probe_road_eye.png")
	get_tree().quit()
