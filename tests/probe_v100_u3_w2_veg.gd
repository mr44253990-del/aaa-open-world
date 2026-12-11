# v1.0.0 Update 3 Worker 2 (Part B) — vegetation grounding audit.
# Builds the world (Medium) then audits, WITHOUT screenshots:
#  1) merged-template AABB min.y for every vegetation GLB (bad origin
#     -> floats / buried by construction, whatever the placement code does)
#  2) per-instance ground clearance for every MultiMesh vegetation
#     instance near the 5 zone centres (meadow / jungle / village /
#     mountain / coast): clearance = base_y - terrain height; flags
#     floating (>0.5 m) and buried (<-1.0 m), worst offenders listed
#  3) canopy clumps near the jungle compare camera (-2400,-1300):
#     height above ground + distance to the camera eye
#  4) _inst records near the meadow camera (identifies the white tree,
#     the cherries, the hero flowers) with template names
#  5) fine texture-id grid (10 m) over the jungle near-right ground
#     (the pale seam patch, bottom-right of the jungle frame) +
#     ground heights at candidate NEW meadow camera positions
# Log: tests/probe_v100_u3_w2_veg.log
# Run (xvfb): xvfb-run -a -s "-screen 0 1920x1080x24" godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_v100_u3_w2_veg.tscn
extends Node

const VEG_WORDS := ["tree", "palm", "pine", "banana", "willow", "bamboo",
	"fern", "bush", "grass", "flower", "cherry", "sakura", "oak", "birch",
	"apple", "orange", "lemon", "papaya", "herb", "dandelion", "daisies",
	"canopy", "hedge", "shrub", "plant", "cactus", "aloe"]

func _is_veg(file: String) -> bool:
	var f := file.to_lower()
	for w in VEG_WORDS:
		if f.contains(w):
			return true
	return false

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var world: World = main.get_node("World")
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U3W2VEG: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U3W2VEG: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var props = world.props

	# --- 1) template AABBs ---
	print("U3W2VEG: --- template AABBs (vegetation) ---")
	for file in props.templates.keys():
		if not _is_veg(String(file)):
			continue
		var arr: Array = props.templates[file]
		if arr.is_empty():
			continue
		var mesh: Mesh = arr[0]["mesh"]
		var ab := mesh.get_aabb()
		var flag := ""
		if ab.position.y > 0.3:
			flag = " <-- FLOATS: origin above base"
		elif ab.position.y < -1.0:
			flag = " <-- base buried deep"
		print("U3W2VEG: TPL ", file, " miny=", snappedf(ab.position.y, 2),
			" maxy=", snappedf(ab.end.y, 2), " size=", ab.size, flag)

	# --- 2) instance clearance near zone centres ---
	var centres := {
		"meadow": Vector2(-1800, 1800), "jungle": Vector2(-2400, -1300),
		"village": Vector2(2920, 1150), "mountain": Vector2(500, -3400),
		"coast": Vector2(0, 3000)}
	print("U3W2VEG: --- instance clearance (base_y - ground) ---")
	for cname in centres.keys():
		var cen: Vector2 = centres[cname]
		var n := 0
		var nfloat := 0
		var nburied := 0
		var worst: Array = [] # [abs clearance, label, pos, clearance, scale]
		for key in props._mm_buckets.keys():
			var label := String(key).split("|")[0]
			if label == "canopy":
				continue
			if not _is_veg(label):
				continue
			var b: Dictionary = props._mm_buckets[key]
			var mesh: Mesh = b["mesh"]
			var miny: float = mesh.get_aabb().position.y
			for xf in (b["xfs"] as Array):
				var tr: Transform3D = xf
				var p := Vector2(tr.origin.x, tr.origin.z)
				if p.distance_to(cen) > 350.0:
					continue
				n += 1
				var sc: float = tr.basis.get_scale().y
				var base_y: float = tr.origin.y + miny * sc
				var gh: float = world.ground_height(tr.origin.x, tr.origin.z)
				var clr: float = base_y - gh
				if clr > 0.5:
					nfloat += 1
				if clr < -1.0:
					nburied += 1
				worst.append([absf(clr), label, tr.origin, clr, sc])
		worst.sort_custom(func(a, b): return a[0] > b[0])
		print("U3W2VEG: ", cname, " veg instances within 350 m: ", n,
			" floating>0.5m: ", nfloat, " buried<-1m: ", nburied)
		for i in mini(8, worst.size()):
			var w: Array = worst[i]
			print("U3W2VEG:   worst ", w[1], " at ", w[2], " clr=",
				snappedf(w[3], 2), " scale=", snappedf(w[4], 2))

	# --- 3) canopy near the jungle camera ---
	var cam := Vector3(-2400, 0, -1300)
	var cam_eye: float = world.ground_height(cam.x, cam.z) + 12.0
	print("U3W2VEG: --- canopy near jungle camera (eye=", snappedf(cam_eye, 1), ") ---")
	var cn := 0
	var cnear := 0
	var cmax_above := -999.0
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
			var gh: float = world.ground_height(tr.origin.x, tr.origin.z)
			var above: float = tr.origin.y - gh
			cmax_above = maxf(cmax_above, above)
			if d < 40.0 and tr.origin.y > cam_eye - 2.0:
				cnear += 1
				if cnear <= 12:
					print("U3W2VEG:   canopy ABOVE/NEAR eye: at ", tr.origin,
						" dist=", snappedf(d, 1), " above_ground=", snappedf(above, 1))
	print("U3W2VEG: canopy within 120 m of jungle camera: ", cn,
		" within 40 m and above eye-2m: ", cnear, " max above ground: ", snappedf(cmax_above, 1))

	# --- 4) _inst records near the meadow camera ---
	print("U3W2VEG: --- _inst records within 200 m of meadow camera (-1800,1800) ---")
	var mesh_to_file := {}
	for f in props.templates.keys():
		var a: Array = props.templates[f]
		if not a.is_empty():
			mesh_to_file[a[0]["mesh"]] = String(f)
	var mcen := Vector2(-1800, 1800)
	for key in props._inst_buckets.keys():
		for rec in (props._inst_buckets[key] as Array):
			var pos: Vector3 = rec["pos"]
			if Vector2(pos.x - mcen.x, pos.z - mcen.y).length() > 200.0:
				continue
			var tpl: Dictionary = rec["template"]
			var fname: String = String(mesh_to_file.get(tpl["mesh"], "?"))
			print("U3W2VEG:   inst ", fname, " at ", pos,
				" scale=", snappedf(float(rec["scale"]), 2))

	# --- 5) fine texture grid: jungle near-right ground (seam patch) ---
	print("U3W2VEG: --- jungle seam grid x -2450..-2050, z -1500..-1100, 10 m (base/overlay/blend) ---")
	var data: Terrain3DData = world.terrain_data
	for z in range(-1500, -1090, 10):
		var line := ""
		for x in range(-2450, -2040, 10):
			var tid: Vector3 = data.get_texture_id(Vector3(x, 0, z))
			line += "%d" % clampi(int(tid.x), 0, 9)
		print("U3W2VEG: z=%d %s" % [z, line])
	print("U3W2VEG: --- seam grid heights (same area, 50 m steps) ---")
	for z in range(-1500, -1090, 50):
		var line := ""
		for x in range(-2450, -2040, 50):
			line += "%5.0f" % data.get_height(Vector3(x, 0, z))
		print("U3W2VEG: z=%d%s" % [z, line])

	# --- 6) candidate new meadow cameras: ground height + dist to swing ---
	print("U3W2VEG: --- meadow camera candidates ---")
	for cand in [Vector2(-1800, 1600), Vector2(-1950, 1800), Vector2(-1600, 1850),
			Vector2(-1700, 1950), Vector2(-2000, 1800), Vector2(-1850, 1650)]:
		var gh: float = world.ground_height(cand.x, cand.y)
		var dsw := Vector2(cand.x + 1800.0, cand.y - 1800.0).length()
		print("U3W2VEG:   cand ", cand, " ground=", snappedf(gh, 1),
			" dist_to_swing=", snappedf(dsw, 1))
	print("U3W2VEG: DONE")
	get_tree().quit()
