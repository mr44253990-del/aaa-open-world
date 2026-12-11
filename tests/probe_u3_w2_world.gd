# v0.9.0 Update 3 Worker 2 — world probe: identify the giant brown
# boulder in the meadow beauty shot (camera (-1800,1800) yaw -1.85).
# Full world build, teleport to the meadow, then dump every
# MeshInstance3D / MultiMesh instance near the meadow with its size,
# plus a top-down screenshot to see the boulder's footprint.
# Run (NOT --headless — needs a real viewport for the shot):
#   xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path . \
#     --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/probe_u3_w2_world.tscn
extends Node

var main: Node
var world: World
var player: Player

func _logf(txt: String) -> void:
	print(txt)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	var home = main.get_node("Home")
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U3W2: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U3W2: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# Teleport to the meadow beauty camera spot.
	var p := Vector3(-1800, world.ground_height(-1800, 1800) + 1.7, 1800)
	player.spawn_at(p, -1.85)
	player.pitch = -0.12
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(8.0)
	print("U3W2: chunks loaded=", world.streamer.loaded_count() if world.streamer != null else -1)
	_dump_near(Vector3(-1800, 0, 1800), 300.0)
	# Top-down shot of the meadow from 250 m up.
	var tp := Vector3(-1800, world.ground_height(-1800, 1800) + 250.0, 1800)
	player.spawn_at(tp, 0.0)
	player.pitch = -1.53
	player.head.rotation.x = player.pitch
	await _wait_s(2.0)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png("res://screenshots/u3w2_meadow_topdown.png")
		print("U3W2: topdown shot err=", err, " size=", img.get_size())
	print("U3W2: DONE")
	get_tree().quit()

func _dump_near(centre: Vector3, radius: float) -> void:
	var c2 := Vector2(centre.x, centre.z)
	print("U3W2: dump near ", centre, " radius ", radius)
	var stack: Array[Node] = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.push_back(ch)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var gp := mi.global_position
			if Vector2(gp.x, gp.z).distance_to(c2) > radius:
				continue
			var ab: AABB = mi.mesh.get_aabb()
			var sz := ab.size * mi.global_transform.basis.get_scale()
			var mx := maxf(sz.x, maxf(sz.y, sz.z))
			if mx > 4.0:
				print("U3W2: MESH ", n.get_path(), " pos=", gp.snapped(Vector3.ONE * 0.1),
					" scale=", mi.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.01),
					" mesh_aabb=", ab.size.snapped(Vector3.ONE * 0.1), " maxdim=", snappedf(mx, 0.1))
		elif n is MultiMeshInstance3D:
			var mmi := n as MultiMeshInstance3D
			var mm: MultiMesh = mmi.multimesh
			if mm == null or mm.mesh == null:
				continue
			var mab: AABB = mm.mesh.get_aabb()
			for i in mm.instance_count:
				var xf := mm.get_instance_transform(i)
				var op := xf.origin
				if Vector2(op.x, op.z).distance_to(c2) > radius:
					continue
				var sc := xf.basis.get_scale()
				var sz2 := mab.size * sc
				var mx2 := maxf(sz2.x, maxf(sz2.y, sz2.z))
				if mx2 > 4.0 or sc.x > 2.5:
					print("U3W2: MM ", n.get_path(), " inst=", i, " pos=", op.snapped(Vector3.ONE * 0.1),
						" scale=", sc.snapped(Vector3.ONE * 0.01),
						" mesh_aabb=", mab.size.snapped(Vector3.ONE * 0.1), " maxdim=", snappedf(mx2, 0.1))
