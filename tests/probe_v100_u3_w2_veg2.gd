# v1.0.0 Update 3 Worker 2 (Part B) — CORRECTED vegetation audit + BEFORE shots.
# Replaces probe_v100_u3_w2_veg.gd: the old probe's numbers were
# self-inconsistent (pine AABB miny=2.0 maxy=12.0 size.y=9.38 cannot
# come from one AABB; instance "scale" printed 2.0 for 0.8-1.5
# placements and 0.0 for _inst scale 0.7/0.85 records), so every
# figure here is re-derived with full precision + consistency checks:
#  1) per-template AABB (pos/end/size, with end-pos-size check) AND
#     true min VERTEX y (iterated over surfaces) — the merged mesh's
#     real base. Flags min_vertex_y > 0.05 (floats by construction).
#  2) MAP-WIDE floater census over every MultiMesh veg instance:
#     clearance = (origin.y + min_vertex_y * scale_y) - ground;
#     counts + worst 15 per label, floating >0.5 m / buried <-1.0 m.
#  3) per-zone-centre census (same 5 centres as the old probe).
#  4) instance counts per veg label within 60 m of the meadow camera
#     (names the dark rosette species seen in the meadow shots).
#  5) canopy near the jungle camera (brief).
#  6) jungle seam grid re-check on the NEW (regen) terrain + ground
#     heights at the meadow camera candidates + pine/willow cameras
#     (confirms the regen did not move meadow/jungle heights).
# Then BEFORE shots (UNFIXED code): improved pine cameras (the old
# pine_before.png showed only a grass slope — no pine in frame),
# and two NEW meadow camera candidates to test.
# Log: tests/probe_v100_u3_w2_veg2.log
# Run (xvfb, WITH the godot.lock held): xvfb-run -a -s "-screen 0 1920x1080x24"
#   godot --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_v100_u3_w2_veg2.tscn
extends Node

const VEG_WORDS := ["tree", "palm", "pine", "banana", "willow", "bamboo",
	"fern", "bush", "grass", "flower", "cherry", "sakura", "oak", "birch",
	"apple", "orange", "lemon", "papaya", "herb", "dandelion", "daisies",
	"canopy", "hedge", "shrub", "plant", "cactus", "aloe"]

var main: Node
var world: World
var player: Player
var _logf: FileAccess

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
		_log("U3W2VEG2: SHOT FAILED ", name)
		return
	var err := img.save_png("res://screenshots/%s.png" % name)
	_log("U3W2VEG2: shot ", name, " err=", err, " size=", img.get_size())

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
	_logf = FileAccess.open("res://tests/probe_v100_u3_w2_veg2.log", FileAccess.WRITE)
	_log("U3W2VEG2: audit+before run started (v1.0.0 Update 3 W2, Medium)")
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
			_log("U3W2VEG2: BUILD TIMEOUT")
			get_tree().quit()
			return
	_log("U3W2VEG2: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var props = world.props

	# --- 1) template AABBs + true min vertex y ---
	_log("U3W2VEG2: --- template AABBs (vegetation, exact) ---")
	var tpl_miny := {}
	for file in props.templates.keys():
		if not _is_veg(String(file)):
			continue
		var arr: Array = props.templates[file]
		if arr.is_empty():
			continue
		var mesh: Mesh = arr[0]["mesh"]
		var ab := mesh.get_aabb()
		var mv := _min_vertex_y(mesh)
		tpl_miny[String(file)] = mv
		var check := (ab.end.y - ab.position.y) - ab.size.y
		var flag := ""
		if mv > 0.05:
			flag = " <-- FLOATS BY CONSTRUCTION min_vertex_y=%.2f" % mv
		_log("U3W2VEG2: TPL ", file, " groups=", arr.size(),
			" aabb_pos_y=%.3f" % ab.position.y, " end_y=%.3f" % ab.end.y,
			" size_y=%.3f" % ab.size.y, " consistency=%.3f" % check,
			" min_vertex_y=%.3f" % mv, flag)

	# --- 2) MAP-WIDE floater census (MultiMesh buckets) ---
	_log("U3W2VEG2: --- map-wide floater census (all MM veg instances) ---")
	var per_label := {}
	var worst_all: Array = []
	var total := 0
	var total_float := 0
	var total_buried := 0
	for key in props._mm_buckets.keys():
		var label := String(key).split("|")[0]
		if label == "canopy" or not _is_veg(label):
			continue
		var b: Dictionary = props._mm_buckets[key]
		var mesh: Mesh = b["mesh"]
		var mv: float = tpl_miny.get(label, _min_vertex_y(mesh))
		var st: Dictionary = per_label.get(label, {"n": 0, "float": 0, "buried": 0, "worst": 0.0})
		for xf in (b["xfs"] as Array):
			var tr: Transform3D = xf
			total += 1
			st["n"] = int(st["n"]) + 1
			var sc: Vector3 = tr.basis.get_scale()
			var base_y: float = tr.origin.y + mv * sc.y
			var gh: float = world.ground_height(tr.origin.x, tr.origin.z)
			var clr: float = base_y - gh
			if clr > 0.5:
				total_float += 1
				st["float"] = int(st["float"]) + 1
			if clr < -1.0:
				total_buried += 1
				st["buried"] = int(st["buried"]) + 1
			st["worst"] = maxf(float(st["worst"]), absf(clr))
			if absf(clr) > 0.5:
				worst_all.append([absf(clr), label, tr.origin, clr, sc])
		per_label[label] = st
	_log("U3W2VEG2: total MM veg instances=", total, " floating>0.5m=", total_float, " buried<-1m=", total_buried)
	for label in per_label.keys():
		var st: Dictionary = per_label[label]
		if int(st["float"]) > 0 or int(st["buried"]) > 0:
			_log("U3W2VEG2:   FLOATERS ", label, " n=", st["n"], " float=", st["float"], " buried=", st["buried"], " worst_abs=", snappedf(float(st["worst"]), 2))
	worst_all.sort_custom(func(a, b): return a[0] > b[0])
	for i in mini(15, worst_all.size()):
		var w: Array = worst_all[i]
		_log("U3W2VEG2:   worst ", w[1], " at ", w[2], " clr=%.2f" % w[3], " scale=", w[4])

	# --- 3) per-zone-centre census ---
	var centres := {
		"meadow": Vector2(-1800, 1800), "jungle": Vector2(-2400, -1300),
		"village": Vector2(2920, 1150), "mountain": Vector2(500, -3400),
		"coast": Vector2(0, 3000)}
	_log("U3W2VEG2: --- zone-centre census (350 m) ---")
	for cname in centres.keys():
		var cen: Vector2 = centres[cname]
		var n := 0
		var nf := 0
		var nb := 0
		var worst: Array = []
		for key in props._mm_buckets.keys():
			var label := String(key).split("|")[0]
			if label == "canopy" or not _is_veg(label):
				continue
			var b: Dictionary = props._mm_buckets[key]
			var mesh: Mesh = b["mesh"]
			var mv: float = tpl_miny.get(label, _min_vertex_y(mesh))
			for xf in (b["xfs"] as Array):
				var tr: Transform3D = xf
				if Vector2(tr.origin.x - cen.x, tr.origin.z - cen.y).length() > 350.0:
					continue
				n += 1
				var sc: Vector3 = tr.basis.get_scale()
				var clr: float = (tr.origin.y + mv * sc.y) - world.ground_height(tr.origin.x, tr.origin.z)
				if clr > 0.5:
					nf += 1
				if clr < -1.0:
					nb += 1
				worst.append([absf(clr), label, tr.origin, clr, sc])
		worst.sort_custom(func(a, b): return a[0] > b[0])
		_log("U3W2VEG2: ", cname, " n=", n, " float=", nf, " buried=", nb)
		for i in mini(5, worst.size()):
			var w: Array = worst[i]
			if float(w[0]) > 0.5:
				_log("U3W2VEG2:   worst ", w[1], " at ", w[2], " clr=%.2f" % w[3], " scale=", w[4])

	# --- 4) what grows within 60 m of the meadow camera (rosette ID) ---
	_log("U3W2VEG2: --- MM veg labels within 60 m of meadow camera (-1800,1800) ---")
	var near_meadow := {}
	for key in props._mm_buckets.keys():
		var label := String(key).split("|")[0]
		if not _is_veg(label):
			continue
		var b: Dictionary = props._mm_buckets[key]
		for xf in (b["xfs"] as Array):
			var tr: Transform3D = xf
			if Vector2(tr.origin.x + 1800.0, tr.origin.z - 1800.0).length() <= 60.0:
				near_meadow[label] = int(near_meadow.get(label, 0)) + 1
	for label in near_meadow.keys():
		_log("U3W2VEG2:   ", label, " count=", near_meadow[label])

	# --- 5) canopy near jungle camera (brief) ---
	var cam := Vector3(-2400, 0, -1300)
	var cam_eye: float = world.ground_height(cam.x, cam.z) + 12.0
	var cn := 0
	var cnear := 0
	for key in props._mm_buckets.keys():
		if not String(key).begins_with("canopy|"):
			continue
		var b: Dictionary = props._mm_buckets[key]
		for xf in (b["xfs"] as Array):
			var tr: Transform3D = xf
			var d := Vector2(tr.origin.x - cam.x, tr.origin.z - cam.z).length()
			if d > 120.0:
				continue
			cn += 1
			if d < 40.0 and tr.origin.y > cam_eye - 2.0:
				cnear += 1
	_log("U3W2VEG2: canopy within 120 m of jungle camera: ", cn, " within 40 m above eye-2m: ", cnear, " eye=", snappedf(cam_eye, 1))

	# --- 6) seam grid re-check (new terrain) + camera-spot heights ---
	_log("U3W2VEG2: --- jungle seam grid (new terrain) x -2450..-2050 z -1500..-1100 ---")
	var data: Terrain3DData = world.terrain_data
	for z in range(-1500, -1090, 20):
		var line := ""
		for x in range(-2450, -2040, 10):
			var tid: Vector3 = data.get_texture_id(Vector3(x, 0, z))
			line += "%d" % clampi(int(tid.x), 0, 9)
		_log("U3W2VEG2: z=%d %s" % [z, line])
	_log("U3W2VEG2: --- ground heights (new terrain) ---")
	for spot in [Vector2(-1800, 1800), Vector2(-1850, 1650), Vector2(-1880, 1700),
			Vector2(-1950, 1800), Vector2(-1800, 1600), Vector2(-1700, 1950),
			Vector2(544, -3251), Vector2(500, -3200), Vector2(480, -3180),
			Vector2(-1779, 1670), Vector2(-1795, 1655), Vector2(-2400, -1300)]:
		_log("U3W2VEG2:   ground ", spot, " = %.1f" % world.ground_height(spot.x, spot.y))
	_log("U3W2VEG2: AUDIT DONE")

	# --- BEFORE shots (unfixed code) ---
	# pine: two improved cameras (old pine_before.png = grass slope only)
	await _aim(Vector3(500, 0, -3200), -0.71, -0.12, 8.0, false)
	await _shot("v100_u3_veg_pine_before")
	await _aim(Vector3(480, 0, -3180), -0.71, -0.20, 15.0, false)
	await _shot("v100_u3_veg_pine_before_b")
	# new meadow camera candidates (test shots, unfixed code)
	await _aim(Vector3(-1850, 0, 1650), -1.57, -0.12, 1.7, false)
	await _shot("v100_u3_veg_meadow_new_test")
	await _aim(Vector3(-1880, 0, 1700), -1.57, -0.12, 1.7, false)
	await _shot("v100_u3_veg_meadow_new_test2")
	_log("U3W2VEG2: BEFORE shots done")
	get_tree().quit()
