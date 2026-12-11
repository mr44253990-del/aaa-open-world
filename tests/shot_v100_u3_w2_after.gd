# v1.0.0 Update 3 Worker 2 (Part B) — AFTER shots + fix verification.
# Run AFTER the props.gd _merge_glb grounding fix. Medium, 1920x1080.
#  1) compact re-census: map-wide floater count (must be 0) + per-label
#  2) AFTER shots at the SAME cameras as the BEFORE shots:
#     - pine (x2 cameras) -> v100_u3_veg_pine_after(_b)
#     - willow -> v100_u3_veg_willow_after
#     - meadow OLD camera (posts still there = playground untouched)
#       -> v100_u3_veg_meadow_old_after
#     - meadow NEW camera -> compare_v100_u3_meadow.png
#       + v100_u3_veg_meadow_after.png (same aim, two saves)
#     - jungle -> compare_v100_u3_jungle.png + v100_u3_veg_jungle_after.png
#     - jungle topdown -> v100_u3_veg_jungle_topdown_after.png
# NEW MEADOW CAMERA (from the run-A test shots): (-1850,1650), yaw
# -1.57 (due east), pitch -0.12, eye 1.7 — 158 m NW of the swing, swing
# ~71 deg off-axis (out of frame), hero flowers/grass in the foreground,
# sakura + oak cluster + river valley in the vista.
# Log: tests/shot_v100_u3_w2_after.log
# Run (xvfb, WITH the godot.lock held): xvfb-run -a -s "-screen 0 1920x1080x24"
#   godot --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/shot_v100_u3_w2_after.tscn
extends Node

const VEG_WORDS := ["tree", "palm", "pine", "banana", "willow", "bamboo",
	"fern", "bush", "grass", "flower", "cherry", "sakura", "oak", "birch",
	"apple", "orange", "lemon", "papaya", "herb", "dandelion", "daisies",
	"canopy", "hedge", "shrub", "plant", "cactus", "aloe"]

var main: Node
var world: World
var player: Player
var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null, i = null, j = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h, i, j]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _is_veg(file: String) -> bool:
	var f := file.to_lower()
	for w in VEG_WORDS:
		if f.contains(w):
			return true
	return false

func _min_vertex_y(mesh: Mesh) -> float:
	var m := 1e9
	for s in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		if arr[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in verts:
			m = minf(m, v.y)
	return m

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_log("U3W2AFTER: SHOT FAILED ", name)
		_fail += 1
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U3W2AFTER: shot ", name, " err=", err, " size=", img.get_size())
	if err == OK:
		_pass += 1
	else:
		_fail += 1

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float, fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = false
	else:
		world.world_env.environment.fog_enabled = true
	var p := pos
	if eye > 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(3.0)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/shot_v100_u3_w2_after.log", FileAccess.WRITE)
	_log("U3W2AFTER: AFTER run started (v1.0.0 Update 3 W2, Medium)")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("U3W2AFTER: BUILD TIMEOUT")
			get_tree().quit()
			return
	_log("U3W2AFTER: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var props = world.props

	# --- compact re-census: template min vertex y + map-wide floaters ---
	var tpl_miny := {}
	for file in props.templates.keys():
		if not _is_veg(String(file)):
			continue
		var arr: Array = props.templates[file]
		if arr.is_empty():
			continue
		var mv := _min_vertex_y(arr[0]["mesh"])
		tpl_miny[String(file)] = mv
		if mv > 0.05:
			_log("U3W2AFTER: STILL FLOATING TEMPLATE ", file, " min_vertex_y=%.3f" % mv)
	_log("U3W2AFTER: template min-vertex-y check done")
	var total := 0
	var total_float := 0
	var total_buried := 0
	var worst_all: Array = []
	for key in props._mm_buckets.keys():
		var label := String(key).split("|")[0]
		if label == "canopy" or not _is_veg(label):
			continue
		var b: Dictionary = props._mm_buckets[key]
		var mv: float = tpl_miny.get(label, 0.0)
		for xf in (b["xfs"] as Array):
			var tr: Transform3D = xf
			total += 1
			var sc: Vector3 = tr.basis.get_scale()
			var clr: float = (tr.origin.y + mv * sc.y) - world.ground_height(tr.origin.x, tr.origin.z)
			if clr > 0.5:
				total_float += 1
				worst_all.append([clr, label, tr.origin, clr, sc])
			if clr < -1.0:
				total_buried += 1
	_log("U3W2AFTER: RECENSUS total=", total, " floating>0.5m=", total_float, " buried<-1m=", total_buried)
	worst_all.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(10, worst_all.size()):
		var w: Array = worst_all[i]
		_log("U3W2AFTER:   still floating ", w[1], " at ", w[2], " clr=%.2f" % w[3])

	# --- AFTER shots (same cameras as BEFORE) ---
	# 1. pine (bench shot + up-shot backup — the cameras from
	#    shot_v100_u3_w2_before2.gd, which replaced the first
	#    pine cameras that showed only a grass slope)
	await _aim(Vector3(480, 0, -3251), -1.57, 0.10, 2.0, false)
	await _shot("v100_u3_veg_pine_after")
	await _aim(Vector3(500, 0, -3230), -0.71, 0.70, 2.0, false)
	await _shot("v100_u3_veg_pine_after_b")
	# 2. willow (same camera as willow_before)
	await _aim(Vector3(-1795, 0, 1655), -2.32, -0.05, 1.7, false)
	await _shot("v100_u3_veg_willow_after")
	# 3. meadow OLD camera (playground must still be there, posts in frame)
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("v100_u3_veg_meadow_old_after")
	# 4. meadow NEW camera (compare deliverable)
	await _aim(Vector3(-1850, 0, 1650), -1.57, -0.12, 1.7, false)
	await _shot("compare_v100_u3_meadow")
	await _shot("v100_u3_veg_meadow_after")
	# 5. jungle (compare deliverable)
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("compare_v100_u3_jungle")
	await _shot("v100_u3_veg_jungle_after")
	# 6. jungle topdown (seam map, after)
	await _aim(Vector3(-2400, 0, -1300), 0.0, -1.5, 150.0, false)
	await _shot("v100_u3_veg_jungle_topdown_after")
	_log("U3W2AFTER: AFTER done pass=", _pass, " fail=", _fail)
	get_tree().quit()
