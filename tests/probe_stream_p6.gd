# v0.6.0 Phase 6 — STREAMING verification probe.
# Proves chunk load AND unload for props + vegetation, measures
# tris / draw calls / instances per quality at spawn / city /
# jungle / peak, reproduces the density check, and checks the FPS
# Booster dynamic resolution. Log: tests/e2e_v060_phase6_stream.log
extends Node

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD
var _bw_active := false # booster watch: count _process frames
var _bw_frames := 0
var _bw_t := 0.0
var _bw_last_ms := 0

func _process(delta: float) -> void:
	if _bw_active:
		_bw_frames += 1
		_bw_t += delta
		var now := Time.get_ticks_msec()
		if _bw_last_ms == 0:
			_bw_last_ms = now
		# Wall-clock window: if _delta under-reports the true frame
		# time, the delta window never fires — the wall window will.
		if now - _bw_last_ms >= 2000:
			print("P6BW: frames=", _bw_frames, " wall_s=", int((now - _bw_last_ms) / 100) / 10.0,
				" -> wall_fps=", int(_bw_frames * 1000.0 / maxf(1.0, float(now - _bw_last_ms))),
				" delta_t=", int(_bw_t * 10) / 10.0,
				" engine_fps=", Engine.get_frames_per_second(),
				" world_smooth=", int(world.booster_fps) if world != null else -1,
				" booster_scale=", world.booster_scale if world != null else -1.0)
			_bw_frames = 0
			_bw_t = 0.0
			_bw_last_ms = now

# print-style multi-arg call: parts joined with a space like print().
func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v060_phase6_stream.log", FileAccess.WRITE)
	_log("P6: stream probe started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	# Build at High, Booster OFF — clean numbers, comparable to v0.5.
	world.quality = 2
	world.fps_booster = false
	main.get_node("Home").quality = 2
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("P6: BUILD TIMEOUT after 300s")
			break
	_log("P6: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# Main._on_play_requested forces Booster ON from the Home default
	# — turn it OFF here so the quality sweep measures static settings.
	world.set_fps_booster(false)
	var tot: Dictionary = world.props.total_prop_stats()
	_log("P6: TOTAL placed on High (all buckets): instances=", tot["instances"], " tris=", tot["tris"], " nodes_if_all_loaded=", tot["nodes"])
	_log("P6: streamer chunks=", world.streamer.loaded_count(), " props templates=", world.props.templates.size())
	# Density check (same as the runner): chunk(4,5) verts High vs Low.
	var v_high := VegetationBuilder.build_chunk(4, 5, world.terrain_data, 1.0)
	var v_low := VegetationBuilder.build_chunk(4, 5, world.terrain_data, 0.35)
	_log("P6: density check chunk(4,5) High verts=", v_high.mesh.get_faces().size() if v_high != null else 0,
		" Low verts=", v_low.mesh.get_faces().size() if v_low != null else 0)
	# --- Quality sweep at the city spawn (0,1040) ---
	for q in [2, 1, 0]:
		world.apply_quality(q)
		hud._highlight_quality(q)
		await _tp(Vector3(0, 0, 1040), 0.0)
		await _measure("city_q%d" % q)
	# --- Jungle + peak at Low and High ---
	world.apply_quality(0)
	await _tp(Vector3(-2420, 0, -1340), -2.44)
	await _measure("jungle_q0")
	world.apply_quality(2)
	await _tp(Vector3(-2420, 0, -1340), -2.44)
	await _measure("jungle_q2")
	world.apply_quality(0)
	await _tp(Vector3(500, 0, -3400), 3.14)
	await _measure("peak_q0")
	world.apply_quality(2)
	await _tp(Vector3(500, 0, -3400), 3.14)
	await _measure("peak_q2")
	# --- Unload test: city -> mountain -> city (High, radius 2) ---
	world.apply_quality(2)
	await _tp(Vector3(0, 0, 1200), 0.0)
	var city_chunks: Array = world.streamer.loaded_chunks()
	_log("P6: at city chunks=", str(city_chunks))
	await _tp(Vector3(500, 0, -3400), 3.14)
	var mtn_chunks: Array = world.streamer.loaded_chunks()
	_log("P6: at mountain chunks=", str(mtn_chunks))
	var leaked: Array = []
	for c in city_chunks:
		if mtn_chunks.has(c):
			leaked.append(c)
	var mtn_present := mtn_chunks.has(Vector2i(4, 0))
	_log("P6: UNLOAD city->mountain leaked_city_chunks=", str(leaked), " mountain_chunk(4,0)_loaded=", mtn_present,
		" ", "PASS" if leaked.is_empty() and mtn_present else "FAIL")
	await _tp(Vector3(0, 0, 1200), 0.0)
	var back_chunks: Array = world.streamer.loaded_chunks()
	var city_back := back_chunks.has(Vector2i(4, 5))
	_log("P6: RELOAD back to city chunks=", str(back_chunks), " city_chunk(4,5)_loaded=", city_back,
		" ", "PASS" if city_back else "FAIL")
	await _measure("city_back_q2")
	# --- FPS Booster: ON, watch the dynamic scale fall (VM fps ~1),
	# then OFF and verify the static High scale comes back. ---
	# v0.6.0 Phase 6b: the first run showed fps_smooth stuck at 45
	# after 5 s — this watch counts _process frames + engine fps
	# every 2 s so the next run shows WHY (frame rate vs smoothing).
	_bw_active = true
	_bw_frames = 0
	_bw_t = 0.0
	_bw_last_ms = 0
	world.set_fps_booster(true)
	_log("P6: booster ON, scale=", get_viewport().scaling_3d_scale, " shadows=", world.sun.shadow_enabled)
	await _wait_s(5.0)
	_log("P6: booster after 5s scale=", get_viewport().scaling_3d_scale, " booster_scale=", world.booster_scale, " fps_smooth=", int(world.booster_fps))
	await _wait_s(6.0)
	_log("P6: booster after 11s scale=", get_viewport().scaling_3d_scale, " booster_scale=", world.booster_scale,
		" ", "PASS" if world.booster_scale <= 0.7 else "FAIL (scale did not fall)")
	_bw_active = false
	world.set_fps_booster(false)
	await _wait_s(1.0)
	_log("P6: booster OFF scale=", get_viewport().scaling_3d_scale, " shadows=", world.sun.shadow_enabled,
		" ", "PASS" if get_viewport().scaling_3d_scale == 1.0 and world.sun.shadow_enabled else "FAIL")
	_log("P6: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()
	await _wait_s(1.5)

# One measurement: loaded chunks + summed bucket stats for them +
# live frame counters + how many PropsChunk nodes are actually in
# the tree (proves materialisation, not just bucket math).
func _measure(tag: String) -> void:
	world.streamer.update_streaming()
	await _wait_s(2.0)
	var chunks: Array = world.streamer.loaded_chunks()
	var tot := {"instances": 0, "tris": 0, "nodes": 0}
	for c in chunks:
		var s: Dictionary = world.props.chunk_prop_stats(c.x, c.y)
		tot["instances"] += int(s["instances"])
		tot["tris"] += int(s["tris"])
		tot["nodes"] += int(s["nodes"])
	var prop_nodes := 0
	var mm_nodes := 0
	for ch in world.streamer.get_children():
		for sub in ch.get_children():
			if String(sub.name).begins_with("PropsChunk"):
				prop_nodes += 1
				for n in sub.get_children():
					if n is MultiMeshInstance3D:
						mm_nodes += 1
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	# One string: _log takes at most 8 args (the Phase 4/5 trap).
	var msg := "P6: [%s] q=%d booster=%s scale=%.2f chunks=%d %s props inst=%d tris=%d bucket_nodes=%d tree PropsChunks=%d MultiMeshes=%d | frame prims=%d draws=%d objs=%d" % [
		tag, world.quality, str(world.fps_booster), get_viewport().scaling_3d_scale,
		chunks.size(), str(chunks), tot["instances"], tot["tris"], tot["nodes"],
		prop_nodes, mm_nodes, int(prims), int(draws), int(objs)]
	_log(msg)
