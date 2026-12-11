# v0.9.0 Update 3 (Worker 4) — settings + performance probe.
# Builds ONCE at Low (quality 0, textures Low), samples draw calls /
# tris / texture memory / RSS at city spawn and in the jungle, then
# switches to Med in-memory (hud.set_graphics + texture Med) and
# re-samples both spots for the Low-vs-Med comparison. Finally walks
# east 2000 m + south 1000 m in 100 m steps, logging chunk
# load/unload totals, predictive loads, behind-unloads, leaked chunks
# (must be 0), NPC visible/hidden counts and peak RSS.
# Log: tests/probe_u3_perf.log
# NOTE: VM fps ~1 is NOT phone fps — this probe never reports fps
# as a phone number; it reports draws/tris/memory, which are the
# same on any GPU.
extends Node

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD
var _peak_rss_kb := 0
var _fails := 0

func _log(...args) -> void:
	var txt := ""
	for p in args:
		txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, extra: String = "") -> void:
	_log("U3-PERF: ", "PASS" if ok else "FAIL", " ", tag, " ", extra)
	if not ok:
		_fails += 1

func _rss_kb() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	while not f.eof_reached():
		var line := f.get_line()
		if line.begins_with("VmRSS:"):
			var parts := line.split(" ", false)
			return int(parts[1])
	return -1

func _sample(tag: String) -> Dictionary:
	# Let 3 frames render so the RenderingServer counters + texture
	# uploads settle, then read everything at once.
	for i in 3:
		await get_tree().process_frame
	var rs := RenderingServer
	var draws := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objs := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	var texmem := rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	var rss := _rss_kb()
	_peak_rss_kb = maxi(_peak_rss_kb, rss)
	var st := world.streamer.stream_stats()
	var snd: Dictionary = main.sound.stream_stats() if main.sound != null else {}
	var s := {"tag": tag, "draws": draws, "tris": tris, "objects": objs,
		"texmem_rs": texmem, "rss_kb": rss,
		"chunks": world.streamer.loaded_count(),
		"npc_visible": st.get("npc_visible", -1), "npc_hidden": st.get("npc_hidden", -1),
		"sound_tracks": int(snd.get("loaded_count", -1)),
		"sound_bytes": int(snd.get("loaded_bytes", -1))}
	_log("U3-PERF: SAMPLE ", tag, " draws=", draws, " tris=", tris,
		" objects=", objs, " texmem_rs=", texmem, " rss_kb=", rss,
		" chunks=", s["chunks"], " npc_vis=", s["npc_visible"],
		" npc_hid=", s["npc_hidden"], " snd_tracks=", s["sound_tracks"],
		" snd_bytes=", s["sound_bytes"])
	return s

func _tp(pos: Vector3) -> void:
	pos.y = world.ground_height(pos.x, pos.z) + 2.0
	player.global_position = pos
	world.streamer.update_streaming(Vector3.ZERO)
	for i in 2:
		await get_tree().process_frame

func _tex_edge() -> int:
	# Bound albedo width of the first terrain texture slot (grass).
	if world.terrain_assets == null:
		return -1
	var ta: Terrain3DTextureAsset = world.terrain_assets.get_texture(0)
	if ta == null or ta.get_albedo_texture() == null:
		return -1
	return ta.get_albedo_texture().get_width()

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_perf.log", FileAccess.WRITE)
	_log("U3-PERF: probe started (Low build, then Med compare, then walk)")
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
	home.texture_quality = 2
	home.fps_booster = false
	world.quality = 0
	world.texture_quality = 2
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 420000:
			_log("U3-PERF: BUILD TIMEOUT after 420s FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("U3-PERF: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	world.set_fps_booster(false)
	hud.set_graphics(0, 0.6, false, false, 2)
	# --- texture-quality proof: bound sizes + computed bytes ---
	var edge_low := _tex_edge()
	var bytes_low: Dictionary = TextureQuality.texture_bytes(2)
	var bytes_med: Dictionary = TextureQuality.texture_bytes(1)
	var bytes_high: Dictionary = TextureQuality.texture_bytes(0)
	_log("U3-PERF: TEX Low bound_albedo_edge=", edge_low,
		" bytes High=", bytes_high["total"], " Med=", bytes_med["total"],
		" Low=", bytes_low["total"])
	_check("Low binds 128px terrain albedo", edge_low == 128, "edge=" + str(edge_low))
	_check("Low tex bytes < Med tex bytes", int(bytes_low["total"]) < int(bytes_med["total"]))
	_check("Med tex bytes < High tex bytes", int(bytes_med["total"]) < int(bytes_high["total"]))
	_log("U3-PERF: TEX reduction High->Low = x", snappedf(float(bytes_high["total"]) / float(bytes_low["total"]), 1.0))
	# --- sound streaming proof at boot (city zone) ---
	var snd0: Dictionary = main.sound.stream_stats()
	_log("U3-PERF: SOUND boot loaded=", snd0.get("loaded_count"), " bytes=", snd0.get("loaded_bytes"),
		" tracks=", snd0.get("loaded_tracks"), " (eager load was 15 tracks / 2563210 bytes)")
	_check("sound streams lazily (< 15 tracks at boot)", int(snd0.get("loaded_count", 99)) < 15)
	# --- LOW samples: city spawn + jungle ---
	await _tp(ZoneLogic.city_spawn())
	var low_city: Dictionary = await _sample("LOW city-spawn")
	_check("Low city zone is City", world.zone_at_player() == ZoneLogic.Zone.CITY,
		"zone=" + ZoneLogic.zone_name(world.zone_at_player()))
	await _tp(Vector3(-2500, 0, -1000))
	var low_jungle: Dictionary = await _sample("LOW jungle")
	_check("Low jungle zone is Jungle", world.zone_at_player() == ZoneLogic.Zone.JUNGLE,
		"zone=" + ZoneLogic.zone_name(world.zone_at_player()))
	# --- switch to Med in-memory, re-sample both spots ---
	hud.set_graphics(1, 0.8, false, false, 1)
	var edge_med := _tex_edge()
	_check("Med binds 256px terrain albedo", edge_med == 256, "edge=" + str(edge_med))
	await _tp(ZoneLogic.city_spawn())
	var med_city: Dictionary = await _sample("MED city-spawn")
	await _tp(Vector3(-2500, 0, -1000))
	var med_jungle: Dictionary = await _sample("MED jungle")
	# --- back to Low for the walk (the phone target preset) ---
	hud.set_graphics(0, 0.6, false, false, 2)
	await _tp(ZoneLogic.city_spawn())
	# --- WALK: east 2000 m + south 1000 m, 100 m steps at 6 m/s ---
	var st0: Dictionary = world.streamer.stream_stats()
	var walk_fails := 0
	walk_fails += await _walk(Vector3(1, 0, 0), 20, "east")
	walk_fails += await _walk(Vector3(0, 0, 1), 10, "south")
	var st1: Dictionary = world.streamer.stream_stats()
	var leaks: Array = world.streamer.verify_want()
	_log("U3-PERF: WALK totals chunks_loaded=", st1["chunks_loaded_total"],
		" (+", int(st1["chunks_loaded_total"]) - int(st0["chunks_loaded_total"]), " during walk)",
		" chunks_unloaded=", st1["chunks_unloaded_total"],
		" (+", int(st1["chunks_unloaded_total"]) - int(st0["chunks_unloaded_total"]), " during walk)",
		" pred_loads=", st1["pred_loads"], " behind_unloads=", st1["behind_unloads"],
		" npc_vis=", st1["npc_visible"], " npc_hid=", st1["npc_hidden"],
		" leaks=", leaks, " peak_rss_kb=", _peak_rss_kb)
	_check("walk leaks == 0", leaks.is_empty(), str(leaks))
	_check("walk unloaded chunks (no growth)", int(st1["chunks_unloaded_total"]) > int(st0["chunks_unloaded_total"]))
	_check("walk loaded chunks ahead", int(st1["chunks_loaded_total"]) > int(st0["chunks_loaded_total"]))
	_check("walk hid some NPCs far away", int(st1["npc_hidden"]) > 0,
		"vis=" + str(st1["npc_visible"]) + " hid=" + str(st1["npc_hidden"]))
	_check("walk step checks pass", walk_fails == 0, "fails=" + str(walk_fails))
	# --- summary table ---
	_log("U3-PERF: SUMMARY Low city draws=", low_city["draws"], " tris=", low_city["tris"],
		" rss_kb=", low_city["rss_kb"], " | Med city draws=", med_city["draws"],
		" tris=", med_city["tris"], " rss_kb=", med_city["rss_kb"])
	_log("U3-PERF: SUMMARY Low jungle draws=", low_jungle["draws"], " tris=", low_jungle["tris"],
		" rss_kb=", low_jungle["rss_kb"], " | Med jungle draws=", med_jungle["draws"],
		" tris=", med_jungle["tris"], " rss_kb=", med_jungle["rss_kb"])
	_log("U3-PERF: SUMMARY peak_rss_kb=", _peak_rss_kb,
		" (", snappedf(_peak_rss_kb / 1024.0, 1.0), " MiB)")
	_log("U3-PERF: DONE fails=", _fails, " ", "PASS" if _fails == 0 else "FAIL")
	_logf.close()
	get_tree().quit()

func _walk(dir: Vector3, steps: int, tag: String) -> int:
	var fails := 0
	var vel := dir * 6.0
	for i in steps:
		var pos := player.global_position
		pos += dir * 100.0
		pos.y = world.ground_height(pos.x, pos.z) + 2.0
		player.global_position = pos
		world.streamer.update_streaming(vel)
		await get_tree().process_frame
		var leaked: Array = world.streamer.verify_want()
		var rss := _rss_kb()
		_peak_rss_kb = maxi(_peak_rss_kb, rss)
		if not leaked.is_empty():
			_log("U3-PERF: WALK [", tag, " step ", i, "] LEAK ", leaked)
			fails += 1
	return fails
