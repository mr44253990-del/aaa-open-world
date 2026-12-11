# v0.9.0 Update 3 Worker 1 — streaming edge-stub removal + edge walk probe.
# Full world build at Low, one uninterrupted run.
# 1) GEOMETRY: the trimmed city roads must leave no asphalt where the
#    stubs were — chunk (5,5) and (2,5) hold NO road mesh at all, and
#    chunk (4,6) holds no road vertex past z=2410 off the x=0 highway
#    connector (which must still reach z=2600).
# 2) WALK: walk to all 4 map edges + 4 corners in 200 m steps and back;
#    at every step the wanted chunk set must be leak-free and the chunk
#    ahead loaded, and after walking back the edge chunk unloads again.
# Log: tests/probe_u3_stream.log
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD
var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null, i = null, j = null, k = null, l = null, m = null, n = null, o = null, p = null) -> void:
	var txt := ""
	for q in [a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p]:
		if q != null:
			txt += str(q) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("U3W1-STREAM: PASS ", tag, info)
	else:
		_fail += 1
		_log("U3W1-STREAM: FAIL ", tag, info)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float = 0.0) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(1.5)

# The road (asphalt) mesh of a chunk, or null when the chunk has no
# asphalt at all. Teleports the player to the chunk centre first so
# the streamer loads it.
func _road_mesh_of(chunk: Vector2i) -> Mesh:
	var cx := float(chunk.x * 1000 - 4000 + 500)
	var cz := float(chunk.y * 1000 - 4000 + 500)
	await _tp(Vector3(cx, 0, cz))
	var loaded: Dictionary = world.streamer.get("_loaded")
	if not loaded.has(chunk):
		_log("U3W1-STREAM: chunk ", chunk, " not loaded after teleport!")
		return null
	var root: Node3D = loaded[chunk]
	var road_mat: Material = world.streamer.get("_road_mat")
	for ch in root.get_children():
		if ch is MeshInstance3D and ch.material_override == road_mat:
			return (ch as MeshInstance3D).mesh
	return null

func _mesh_max_z(mesh: Mesh, x_min_abs: float, x_max_abs: float) -> float:
	var worst := -99999.0
	for s in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts:
			if absf(v.x) >= x_min_abs and absf(v.x) < x_max_abs:
				worst = maxf(worst, v.z)
	return worst

# Walk `steps` x 200 m along `dir` (unit, planar) at 6 m/s, checking
# at every step: no want-set leaks, the chunk ahead is loaded (when
# it exists), the player chunk is loaded. Returns failed steps.
func _walk(dir: Vector3, steps: int, tag: String) -> int:
	var fails := 0
	var vel := dir * 6.0
	var r: int = world.streamer.eff_radius()
	var dchunk := Vector2i(int(sign(dir.x)), int(sign(dir.z)))
	for i in steps:
		var pos := player.global_position
		pos += dir * 200.0
		pos.y = world.ground_height(pos.x, pos.z) + 2.0
		player.global_position = pos
		world.streamer.update_streaming(vel)
		await get_tree().process_frame
		var pc: Vector2i = world.streamer.chunk_of(player.global_position)
		var chunks: Array = world.streamer.loaded_chunks()
		var leaked: Array = world.streamer.verify_want()
		var ahead_ok := true
		var want_ahead: Vector2i = pc + dchunk * (r + 1)
		if want_ahead.x >= 0 and want_ahead.y >= 0 and want_ahead.x < 8 and want_ahead.y < 8:
			ahead_ok = chunks.has(want_ahead)
		var ok := ahead_ok and leaked.is_empty() and chunks.has(pc)
		if not ok:
			fails += 1
			_log("U3W1-STREAM: [", tag, " step ", i, "] pos=(", int(pos.x), ",", int(pos.z), ") pc=", pc,
				" ahead_chunk=", want_ahead, " loaded=", ahead_ok, " leaks=", str(leaked) + " FAIL")
	return fails

# Walk out to an edge/corner and back. Out: `out_steps` of 200 m from
# `stage` along `dir`; back: the same steps reversed. Checks the walk
# in both directions, then that the edge chunk unloaded after return.
func _edge_trip(stage: Vector3, dir: Vector3, out_steps: int, tag: String) -> void:
	await _tp(stage)
	var fails := 0
	fails += await _walk(dir, out_steps, tag + " out")
	var edge_chunk: Vector2i = world.streamer.chunk_of(player.global_position)
	fails += await _walk(-dir, out_steps, tag + " back")
	await _frames(2)
	var chunks: Array = world.streamer.loaded_chunks()
	var leaked: Array = world.streamer.verify_want()
	var stage_chunk: Vector2i = world.streamer.chunk_of(player.global_position)
	var back_ok := chunks.has(stage_chunk) and not chunks.has(edge_chunk) and leaked.is_empty()
	if not back_ok:
		fails += 1
		_log("U3W1-STREAM: [", tag, "] walk-back FAIL stage_chunk=", stage_chunk, " loaded=", chunks.has(stage_chunk),
			" edge_chunk=", edge_chunk, " still_loaded=", chunks.has(edge_chunk), " leaks=", str(leaked))
	_check(tag + " walk out + back, no leaks, edge chunk unloads on return", fails == 0,
		"failed_steps=" + str(fails) + " edge_chunk=" + str(edge_chunk))

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_stream.log", FileAccess.WRITE)
	_log("U3W1-STREAM: probe started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	home.quality = 0
	home.fps_booster = false
	world.quality = 0
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("U3W1-STREAM: BUILD TIMEOUT after 300s FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("U3W1-STREAM: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	world.set_fps_booster(false)
	# Probe drives streaming EXPLICITLY (update_streaming(vel) per
	# step, 200 m steps): World._process auto-updates streaming every
	# frame while controls are enabled, and a 200 m step trips its
	# >150 m teleport guard (velocity zeroed, ahead shift lost), so
	# the auto path would unload the ahead chunk between my explicit
	# update and my check. Controls off silences the auto path; the
	# player is moved by direct position sets here anyway.
	player.controls_enabled = false
	# --- geometry: stubs gone ---
	var m55 := await _road_mesh_of(Vector2i(5, 5))
	_check("chunk (5,5) east of grid: NO asphalt (EW stub x 1000..1500 gone)", m55 == null)
	var m25 := await _road_mesh_of(Vector2i(2, 5))
	_check("chunk (2,5) west of grid: NO asphalt (EW stub x -1500..-1000 gone)", m25 == null)
	var m46 := await _road_mesh_of(Vector2i(4, 6))
	_check("chunk (4,6) north edge: road mesh exists (grid + highway connector)", m46 != null)
	if m46 != null:
		var off_axis := _mesh_max_z(m46, 100.0, 99999.0)
		_check("chunk (4,6): no road vertex past z=2410 off the x=0 connector (NS stub z 2400..2600 gone)", off_axis <= 2410.0, "max_z_off_axis=" + str(off_axis))
		var on_axis := _mesh_max_z(m46, 0.0, 10.0)
		_check("chunk (4,6): x=0 road still reaches the highway (z>=2590)", on_axis >= 2590.0, "max_z_on_axis=" + str(on_axis))
	# --- walk: 4 edges (2 chunks out + back) + 4 corners (1 chunk out + back) ---
	await _edge_trip(Vector3(0, 0, -1900), Vector3(0, 0, -1), 10, "north edge")
	await _edge_trip(Vector3(0, 0, 1900), Vector3(0, 0, 1), 10, "south edge")
	await _edge_trip(Vector3(1900, 0, 1200), Vector3(1, 0, 0), 10, "east edge")
	await _edge_trip(Vector3(-1900, 0, 1200), Vector3(-1, 0, 0), 10, "west edge")
	var diag := Vector3(1, 0, 1).normalized()
	await _edge_trip(Vector3(2900, 0, 2900), diag, 5, "SE corner")
	await _edge_trip(Vector3(-2900, 0, 2900), Vector3(-1, 0, 1).normalized(), 5, "SW corner")
	await _edge_trip(Vector3(2900, 0, -2900), Vector3(1, 0, -1).normalized(), 5, "NE corner")
	await _edge_trip(Vector3(-2900, 0, -2900), Vector3(-1, 0, -1).normalized(), 5, "NW corner")
	var ws: Dictionary = world.streamer.walk_stats()
	_log("U3W1-STREAM: totals pred_loads=", ws["pred_loads"], " behind_unloads=", ws["behind_unloads"])
	_log("U3W1-STREAM: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_log("U3W1-STREAM: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()
