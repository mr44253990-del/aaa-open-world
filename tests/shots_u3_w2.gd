# v0.9.0 Update 3 Worker 2 — AFTER-shot runner.
# Same beauty cameras as tests/verify_v090.gd _take_shots (town uses
# the NEW reframed camera), plus top-downs over the meadow boulder
# spot and the jungle slab, plus a big-mesh dump near both spots so
# the slab/boulder identity is on record.
# Shots: screenshots/v090_u3_meadow_fixed.png,
#   v090_u3_jungle_fixed.png, v090_u3_peak_fixed.png,
#   v090_u3_town_aerial_fixed.png, v090_u3_water_foam.png,
#   v090_u3_meadow_topdown.png, v090_u3_jungle_topdown.png
# Run (NOT --headless):
#   xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path . \
#     --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/shots_u3_w2.tscn
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var hud: HUD

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float, fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = false
	var p := pos
	if eye > 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)

func _unfog() -> void:
	world.world_env.environment.fog_enabled = true

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("U3W2SHOT: FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	print("U3W2SHOT: ", name, " err=", err, " size=", img.get_size())

func _dump_near(centre: Vector3, radius: float, tag: String) -> void:
	var c2 := Vector2(centre.x, centre.z)
	print("U3W2SHOT: dump ", tag, " near ", centre, " radius ", radius)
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
				print("U3W2SHOT: MESH ", tag, " ", n.get_path(), " pos=", gp.snapped(Vector3.ONE * 0.1),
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
					print("U3W2SHOT: MM ", tag, " ", n.get_path(), " inst=", i, " pos=", op.snapped(Vector3.ONE * 0.1),
						" scale=", sc.snapped(Vector3.ONE * 0.01),
						" mesh_aabb=", mab.size.snapped(Vector3.ONE * 0.1), " maxdim=", snappedf(mx2, 0.1))

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	# LOW geometry for this run: the host is shared with other
	# Update 3 workers and Medium world builds keep getting
	# OOM-killed when their runs overlap (see phase notes). All 7
	# W2 fixes are quality-independent (terrain textures, path,
	# roofs, foam, clouds, framing, prop placement), so Low still
	# proves them; the terrain texture quality stays Med (default).
	home.quality = 0
	world.quality = 0
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U3W2SHOT: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U3W2SHOT: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var day_night = main.get_node_or_null("DayNight")
	if day_night != null:
		day_night.set_time(10.0)
		await _frames(3)
	# Dumps first (world is built; teleport to each spot to stream it).
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	_dump_near(Vector3(-1800, 0, 1800), 300.0, "meadow")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	_dump_near(Vector3(-2400, 0, -1150), 300.0, "jungle")
	# Beauty shots (HUD hidden).
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("v090_u3_town_aerial_fixed")
	_unfog()
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v090_u3_meadow_fixed")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("v090_u3_peak_fixed")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("v090_u3_jungle_fixed")
	await _aim(Vector3(-1700, 0, 3050), 3.14, -0.15, 1.7, false)
	await _shot("v090_u3_water_foam")
	# Top-downs.
	var mtp := Vector3(-1800, world.ground_height(-1800, 1800) + 200.0, 1800)
	player.spawn_at(mtp, 0.0)
	player.pitch = -1.53
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(2.0)
	await _shot("v090_u3_meadow_topdown")
	var jtp := Vector3(-2400, world.ground_height(-2400, -1150) + 200.0, -1150)
	player.spawn_at(jtp, 0.0)
	player.pitch = -1.53
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(2.0)
	await _shot("v090_u3_jungle_topdown")
	Beauty.disable(hidden)
	print("U3W2SHOT: DONE")
	get_tree().quit()
