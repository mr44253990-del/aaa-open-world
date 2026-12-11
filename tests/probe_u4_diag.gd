# v0.9.0 Update 4 Part A — diagnostic probe (no game code changed by this file).
# Full world build at Medium, then dumps:
#  A. template height/radius/AABB for the roofed GLBs + big_old_tree/sakura
#  B. every _roofs entry (pos/w/h) + big_old_tree MultiMesh instances near the meadow
#  C. jungle dirt texture map (20 m glyphs, x -2600..-1400, z -1400..-400)
#  D. board panel rect vs minimap rect at 1920x1080 AND at 1280x720
#  E. flashlight OFF vs ON pixel samples on the road at night (22:00)
#  F. beach people debug positions
# Run (xvfb, needs a real viewport for shots/pixels):
#   xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path . \
#     --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/probe_u4_diag.tscn
extends Node

const GLYPH := ["g", "d", "s", "R", "W", "A", "J", "D"]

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

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/%s.png" % name)
	print("U4DIAG: shot saved ", name)

func _sample_centre() -> String:
	var img := get_viewport().get_texture().get_image()
	var w := img.get_width()
	var h := img.get_height()
	var rs := 0.0
	var gs := 0.0
	var bs := 0.0
	var n := 0
	for y in range(int(h * 0.55), int(h * 0.75)):
		for x in range(int(w * 0.42), int(w * 0.58), 4):
			var c := img.get_pixel(x, y)
			rs += c.r
			gs += c.g
			bs += c.b
			n += 1
	if n == 0:
		return "no pixels"
	return "mean RGB=(%.3f, %.3f, %.3f) n=%d" % [rs / n, gs / n, bs / n, n]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	print("U4DIAG: viewport=", get_viewport().get_visible_rect().size)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U4DIAG: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U4DIAG: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var props = world.props
	# --- A. templates ---
	for f in ["low_poly_-_soviet__apartment_building_8k.glb", "low_poly__school_building.glb",
			"mosque_low_poly.glb", "simple_low_poly_village_buildings.glb",
			"big_old_tree.glb", "sakura_tree.glb", "cherry_blossom_tree.glb",
			"autumn_house.glb", "hero_house_1.glb"]:
		if not props.templates.has(f):
			print("U4DIAG: template MISSING ", f)
			continue
		var arr: Array = props.templates[f]
		for ti in arr.size():
			var t: Dictionary = arr[ti]
			var m: Mesh = t["mesh"]
			print("U4DIAG: template ", f, "[", ti, "] height=", t["height"], " radius=", t["radius"],
				" tris=", t["tris"], " aabb_size=", m.get_aabb().size, " aabb_pos=", m.get_aabb().position)
	# --- B. roofs + big_old_tree instances ---
	var roofs: Array = props._roofs
	print("U4DIAG: roofs count=", roofs.size())
	for r in roofs:
		print("U4DIAG: roof pos=", r["pos"], " w=", r["w"], " h=", r["h"], " col=", r["col"])
	for key in props._mm_buckets.keys():
		if (key as String).begins_with("big_old_tree"):
			var b: Dictionary = props._mm_buckets[key]
			for xf in (b["xfs"] as Array):
				var tr: Transform3D = xf
				print("U4DIAG: big_old_tree at ", tr.origin, " scale=", tr.basis.get_scale())
	for key in props._mm_buckets.keys():
		if (key as String).begins_with("cherry_blossom_tree") or (key as String).begins_with("sakura_tree"):
			var b2: Dictionary = props._mm_buckets[key]
			for xf in (b2["xfs"] as Array):
				var tr2: Transform3D = xf
				if tr2.origin.x > -2100.0 and tr2.origin.x < -1200.0 and tr2.origin.z > 1400.0 and tr2.origin.z < 2100.0:
					print("U4DIAG: meadow cherry/sakura ", key, " at ", tr2.origin)
	# --- C. jungle dirt map ---
	var data: Terrain3DData = world.terrain_data
	print("U4DIAG: jungle tex map x -2600..-1400 (20 m/char), z -1400 top .. -400 bottom; g=grass d=dirt s=sand R=rock W=snow A=asphalt J=jungle D=drygrass")
	var dirt_cells := 0
	var dirt_min := Vector2(1e9, 1e9)
	var dirt_max := Vector2(-1e9, -1e9)
	for z in range(-1400, -399, 20):
		var line := ""
		for x in range(-2600, -1399, 20):
			var tid: Vector3 = data.get_texture_id(Vector3(x, 0, z))
			var ti := clampi(int(tid.x), 0, 7)
			line += GLYPH[ti]
			if ti == 1:
				dirt_cells += 1
				dirt_min.x = minf(dirt_min.x, x)
				dirt_min.y = minf(dirt_min.y, z)
				dirt_max.x = maxf(dirt_max.x, x)
				dirt_max.y = maxf(dirt_max.y, z)
		print("U4DIAG: jungle z=%d %s" % [z, line])
	print("U4DIAG: jungle dirt cells=", dirt_cells, " bbox x ", dirt_min.x, "..", dirt_max.x, " z ", dirt_min.y, "..", dirt_max.y)
	# --- D. board vs minimap at 1920x1080 ---
	hud.set_touch_ui(true)
	await _wait_s(1.0)
	var missions = world.missions
	missions.board.open_board()
	await _frames(6)
	missions.board.refresh()
	await _frames(3)
	var pr: Rect2 = missions.board._panel.get_global_rect()
	var mr: Rect2 = hud._minimap_rect.get_global_rect()
	var cr: Rect2 = hud._minimap_rect.get_parent().get_global_rect()
	print("U4DIAG: 1920 board panel rect=", pr, " minimap_rect=", mr, " minimap_clip=", cr,
		" overlap=", pr.intersects(mr), " minimap_on_screen=", get_viewport().get_visible_rect().encloses(mr))
	await _shot("v090_u4_board_1920")
	missions.board.close_board()
	await _frames(2)
	# --- D2. same at 1280x720 ---
	get_window().size = Vector2i(1280, 720)
	await _frames(5)
	missions.board.open_board()
	await _frames(6)
	missions.board.refresh()
	await _frames(3)
	var pr2: Rect2 = missions.board._panel.get_global_rect()
	var mr2: Rect2 = hud._minimap_rect.get_global_rect()
	print("U4DIAG: 1280 board panel rect=", pr2, " minimap_rect=", mr2,
		" overlap=", pr2.intersects(mr2), " minimap_on_screen=", get_viewport().get_visible_rect().encloses(mr2))
	await _shot("v090_u4_board_1280")
	missions.board.close_board()
	await _frames(2)
	get_window().size = Vector2i(1920, 1080)
	await _frames(5)
	# --- E. flashlight night test on the road ---
	var dn = main.get_node("DayNight")
	dn.set_time(22.0)
	player.spawn_at(Vector3(0, world.ground_height(0, 1100) + 2.0, 1100), 0.0)
	player.pitch = -0.05
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(2.0)
	player.set_flashlight(false)
	await _frames(3)
	print("U4DIAG: flash OFF sample ", _sample_centre())
	await _shot("v090_u4_flash_off")
	player.set_flashlight(true)
	await _frames(3)
	var fl = player.get("_flashlight")
	print("U4DIAG: flashlight energy=", fl.light_energy, " range=", fl.spot_range, " angle=", fl.spot_angle,
		" atten=", fl.spot_attenuation, " global_basis_z=", fl.global_transform.basis.z,
		" global_pos=", fl.global_position, " player_yaw=", player.yaw, " pitch=", player.pitch)
	print("U4DIAG: flash ON sample ", _sample_centre())
	await _shot("v090_u4_flash_on")
	# --- F. beach people ---
	print("U4DIAG: beach_debug=", world.npcs.beach_debug())
	print("U4DIAG: DONE")
	get_tree().quit()
