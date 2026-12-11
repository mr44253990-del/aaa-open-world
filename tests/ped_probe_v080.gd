# v0.8.0 W1 — PEDESTRIAN PROOF probe (baseline + after-fix).
# Runs the real game end-to-end (headless, Medium quality), spawns the
# city, keeps the player still at the city spawn, and measures EVERY
# pedestrian for a fixed amount of SIMULATED time (not wall time):
#   - start / end pos, displacement, WALKED PATH LENGTH (per-frame
#     steps summed; a >5 m jump in one frame is a teleport/respawn,
#     counted separately and NOT added to the path)
#   - respawns + re-paths during the window (global counters, deltas)
#   - delta stats (avg/min/max, frames, sim-seconds vs wall-seconds)
#     — the v0.7.0 probe measured 25 s WALL and saw ~1 m; on this VM
#     the engine delta is decoupled from wall time, so wall time is
#     not a valid ruler. Sim time is.
#   - no diorama walkers (files must be the 3 single-person bodies)
#   - named NPCs Karim / Arif / Rahim still in place, lines present,
#     quest-mark toggle works.
# Log: tests/ped_probe_v080.log (written inside the project).
# Run: godot --headless --path . tests/ped_probe_v080.tscn
extends Node

const TARGET_SIM := 30.0 # sim-seconds of walking to measure
const WALL_CAP := 900.0 # wall-seconds cap for the measurement window
const BUILD_TIMEOUT_MS := 900000
const TELEPORT_JUMP := 5.0 # m in one frame = a respawn teleport, not walking

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD

var _frames := 0
var _sim_total := 0.0
var _delta_min := 1e9
var _delta_max := 0.0
var _measuring := false
var _sampling := false
var _sim_window := 0.0
var _wall_window_start := 0

# per-pedestrian measurement state, indexed like world.npcs.pedestrians
var _start_pos: Array = []
var _last_pos: Array = []
var _path_len: Array = []
var _teleports: Array = []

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

func _process(delta: float) -> void:
	_frames += 1
	_sim_total += delta
	_delta_min = minf(_delta_min, delta)
	_delta_max = maxf(_delta_max, delta)
	if _measuring:
		_sim_window += delta
	if not _sampling:
		return
	if world == null or world.npcs == null:
		return
	var peds: Array = world.npcs.pedestrians
	for i in mini(peds.size(), _last_pos.size()):
		var node: Node3D = (peds[i] as Dictionary)["node"]
		if node == null or not is_instance_valid(node):
			continue
		var p: Vector3 = node.global_position
		var prev: Vector3 = _last_pos[i]
		var step := Vector2(p.x - prev.x, p.z - prev.z).length()
		if step > TELEPORT_JUMP:
			_teleports[i] = int(_teleports[i]) + 1
		else:
			_path_len[i] = float(_path_len[i]) + step
		_last_pos[i] = p

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/ped_probe_v080.log", FileAccess.WRITE)
	_log("PED-PROBE-V080: started (target ", TARGET_SIM, " sim-s, Medium)")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	home.quality = 1 # Medium
	home.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > BUILD_TIMEOUT_MS:
			_log("PED-PROBE-V080: BUILD TIMEOUT after 900s FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("PED-PROBE-V080: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s",
		" named NPCs=", world.npcs.npcs.size(), " peds=", world.npcs.pedestrian_count())
	# Medium = 14 walkers, booster OFF (resolution fixed, no dynamic scale).
	hud.set_graphics(1, 1.0, false, false)
	await _wait_wall_s(2.0)
	_log("PED-PROBE-V080: Medium applied, peds=", world.npcs.pedestrian_count(),
		" player=", player.global_position)
	# --- snapshot A ---
	var resp0 := world.npcs.pedestrian_respawns()
	var rep0 := _repaths_now()
	_log("PED-PROBE-V080: total respawns since build (spawn storm check) = ", resp0)
	var dbg: Array = world.npcs.pedestrian_debug()
	_start_pos.clear()
	_last_pos.clear()
	_path_len.clear()
	_teleports.clear()
	for i in dbg.size():
		var d: Dictionary = dbg[i]
		var p: Vector3 = d["pos"]
		_start_pos.append(p)
		_last_pos.append(p)
		_path_len.append(0.0)
		_teleports.append(0)
		_log("PED-PROBE-V080: ped ", i, " file=", d["file"], " speed=", snappedf(float(d["speed"]), 0.01),
			" start=", _v3(p), " wp=", d["wp"], " wait=", snappedf(float(d["wait"]), 0.1))
	# --- measurement window: fixed SIM time ---
	_sim_window = 0.0
	_wall_window_start = Time.get_ticks_msec()
	_measuring = true
	_sampling = true
	while _sim_window < TARGET_SIM:
		await get_tree().process_frame
		if Time.get_ticks_msec() - _wall_window_start > int(WALL_CAP * 1000.0):
			_log("PED-PROBE-V080: WALL CAP hit at sim=", snappedf(_sim_window, 1), "s — FAIL (sim time starved)")
			break
	_measuring = false
	var wall_window := (Time.get_ticks_msec() - _wall_window_start) / 1000.0
	# --- snapshot B + verdict ---
	var resp1 := world.npcs.pedestrian_respawns()
	var rep1 := _repaths_now()
	dbg = world.npcs.pedestrian_debug()
	var moved := 0
	var diorama := 0
	for i in dbg.size():
		var d: Dictionary = dbg[i]
		var p1: Vector3 = d["pos"]
		var p0: Vector3 = _start_pos[i]
		var disp := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		var path := float(_path_len[i])
		var ok := disp > 1.0 and path > 1.0
		if ok:
			moved += 1
		var file_ok: bool = String(d["file"]) in NPCBuilder.PEDESTRIAN_FILES.map(func(f: Array) -> String: return String(f[0]))
		if not file_ok:
			diorama += 1
		_log("PED-PROBE-V080: ped ", i, " file=", d["file"], " disp=", snappedf(disp, 0.1), "m path=",
			snappedf(path, 0.1), "m teleports=", _teleports[i], " end=", _v3(p1), " ",
			"OK" if ok else "FAIL", " ", "DIORAMA" if not file_ok else "")
	var respawns := resp1 - resp0
	var repaths := rep1 - rep0
	var avg_delta := _sim_total / maxf(1.0, float(_frames))
	_log("PED-PROBE-V080: window sim=", snappedf(_sim_window, 1), "s wall=", snappedf(wall_window, 1),
		"s frames=", _frames, " avg_delta=", snappedf(avg_delta, 0.004),
		"s delta_min=", snappedf(_delta_min, 0.004), " delta_max=", snappedf(_delta_max, 0.004),
		" sim/wall=", snappedf(_sim_window / maxf(0.1, wall_window), 0.01))
	_log("PED-PROBE-V080: moved>1m: ", moved, "/", dbg.size(),
		" respawns_in_window=", respawns, " repaths_in_window=", repaths,
		" diorama_walkers=", diorama)
	# --- STRESS phase: teleport the player far, 3x. Each teleport
	# strands every walker >420 m away, so each SHOULD respawn exactly
	# once (the batch, landing on the very next frame). A storm is a
	# walker respawning AGAIN during the 5 sim-s settle (its new spot
	# was also >420 m). After settling, every walker must be near the
	# player and walking.
	var storm := false
	var stress_dests: Array = [Vector2(800, 2200), Vector2(-800, 200), Vector2(0, 1050)]
	for di in stress_dests.size():
		var dest: Vector2 = stress_dests[di]
		_reset_phase_stats()
		var r0 := world.npcs.pedestrian_respawns()
		_teleport_player(dest)
		await _wait_frames(2) # the legitimate batch lands on frame 1
		var r1 := world.npcs.pedestrian_respawns()
		await _wait_sim_s(5.0) # settle: zero further respawns allowed
		var r2 := world.npcs.pedestrian_respawns()
		var batch := r1 - r0
		var settle := r2 - r1
		var max_tp := 0
		for i in _teleports.size():
			max_tp = maxi(max_tp, int(_teleports[i]))
		_log("PED-PROBE-V080: STRESS teleport ", di, " -> ", _v2(dest),
			" batch_respawns=", batch, " settle_respawns=", settle,
			" max_teleports_per_ped=", max_tp)
		if settle > 0 or max_tp > 1:
			storm = true
		_dump_phase("STRESS-settle")
	# --- final walk check after stress: 10 sim-s, all must walk ---
	_reset_phase_stats()
	await _wait_sim_s(10.0)
	var final_moved := 0
	dbg = world.npcs.pedestrian_debug()
	for i in dbg.size():
		if float(_path_len[i]) > 1.0:
			final_moved += 1
		else:
			_log("PED-PROBE-V080: FINAL-WALK ped ", i, " path=", snappedf(float(_path_len[i]), 0.1), "m FAIL")
	var maxd := 0.0
	for i in dbg.size():
		var p: Vector3 = (dbg[i] as Dictionary)["pos"]
		maxd = maxf(maxd, Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length())
	_log("PED-PROBE-V080: FINAL-WALK moved>1m: ", final_moved, "/", dbg.size(),
		" max_walker_dist_from_player=", snappedf(maxd, 0.0), "m")
	# --- named NPCs: Karim / Arif / Rahim in place + talking wiring ---
	var npc_ok := _check_named_npcs()
	var verdict_pass := moved == dbg.size() and dbg.size() > 0 and respawns < 10 and diorama == 0 and npc_ok and not storm and final_moved == dbg.size()
	var verdict_txt := "PED-PROBE-V080: VERDICT %s (moved %d/%d, respawns %d, diorama %d, named_npcs %s, storm %s, final_walk %d/%d)" % [
		"PASS" if verdict_pass else "FAIL", moved, dbg.size(), respawns, diorama,
		"OK" if npc_ok else "FAIL", "YES" if storm else "NO", final_moved, dbg.size()]
	_log(verdict_txt)
	_log("PED-PROBE-V080: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _reset_phase_stats() -> void:
	for i in _path_len.size():
		_path_len[i] = 0.0
		_teleports[i] = 0

func _dump_phase(tag: String) -> void:
	var dbg: Array = world.npcs.pedestrian_debug()
	for i in dbg.size():
		_log("PED-PROBE-V080: [", tag, "] ped ", i, " path=", snappedf(float(_path_len[i]), 0.1),
			"m teleports=", _teleports[i])

func _wait_sim_s(sec: float) -> void:
	var t0 := _sim_total
	while _sim_total - t0 < sec:
		await get_tree().process_frame

func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _teleport_player(dest: Vector2) -> void:
	var pos := Vector3(dest.x, world.ground_height(dest.x, dest.y) + 2.0, dest.y)
	player.spawn_at(pos, 0.0)
	player.pitch = 0.0
	player.head.rotation.x = 0.0

func _v2(v: Vector2) -> String:
	return "(%.0f, %.0f)" % [v.x, v.y]

func _repaths_now() -> int:
	if world != null and world.npcs != null and world.npcs.has_method("pedestrian_repaths"):
		return world.npcs.pedestrian_repaths()
	return -1 # method does not exist yet (pre-fix baseline): N/A

func _check_named_npcs() -> bool:
	var ok := true
	var want := {"Karim": Vector3(300, 0, 1520), "Arif": Vector3(-2500, 0, -1000), "Rahim": Vector3(10, 0, 1020)}
	for npc in world.npcs.npcs:
		var nm := String(npc["name"])
		if not want.has(nm):
			continue
		var node: Node3D = npc["node"]
		var w: Vector3 = want[nm]
		var dxz := Vector2(node.global_position.x - w.x, node.global_position.z - w.z).length()
		var lines: Array = npc["lines"]
		var lines_ok := lines.size() >= 3 and String(lines[0]).length() > 5
		_log("PED-PROBE-V080: named ", nm, " pos=", _v3(node.global_position),
			" dxz_from_def=", snappedf(dxz, 0.01), " lines=", lines.size(), " ",
			"OK" if dxz < 0.5 and lines_ok else "FAIL")
		if dxz >= 0.5 or not lines_ok:
			ok = false
	# quest-mark toggle still wired: mark Karim, check visibility.
	world.npcs.set_quest_target("Karim")
	for npc in world.npcs.npcs:
		if String(npc["name"]) == "Karim":
			var qm: Label3D = (npc["node"] as Node3D).get_node("QuestMark")
			_log("PED-PROBE-V080: quest-mark Karim visible=", qm.visible, " ", "OK" if qm.visible else "FAIL")
			if not qm.visible:
				ok = false
	return ok

func _v3(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]

func _wait_wall_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame
