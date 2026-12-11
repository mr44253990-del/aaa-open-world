# v0.7.0 W3 — WALK-FORWARD STREAMING verification probe.
# Builds at Low, then walks the player east 3000 m and south 2000 m
# in 100 m steps with an explicit 6 m/s velocity (the VM runs at
# ~1 fps, so wall-clock velocity would be meaningless — the probe
# drives position + velocity, the streamer logic is the same code
# path the game uses). Each step checks: the chunk ahead of the
# player is loaded BEFORE arrival, the chunk behind is unloaded,
# and verify_want() reports 0 leaks. Also checks the still case
# (no shift) and the teleport guard (no bogus shift after a jump).
# Log: tests/e2e_v070_stream.log
extends Node

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush() # v0.7.0 W3: survive an OOM kill with a partial log

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v070_stream.log", FileAccess.WRITE)
	_log("W3-STREAM: walk probe started")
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
		# v0.7.0 W3: 600 s, not 300 — under CPU contention the build
		# takes 300+ s; on a real timeout quit FAIL, never proceed
		# with a half-built world.
		if Time.get_ticks_msec() - t0 > 600000:
			_log("W3-STREAM: BUILD TIMEOUT after 600s FAIL")
			if _logf != null:
				_logf.close()
			get_tree().quit()
			return
	_log("W3-STREAM: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	world.set_fps_booster(false)
	hud.set_graphics(0, 0.6, false, false)
	# --- Still case: no shift while standing ---
	await _tp(Vector3(0, 0, 1200), 0.0)
	world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(1.0)
	_log("W3-STREAM: still ahead=", world.streamer.ahead_offset(),
		" chunks=", str(world.streamer.loaded_chunks()),
		" ", "PASS" if world.streamer.ahead_offset() == Vector2i.ZERO else "FAIL")
	# --- Walk east 3000 m (x 0 -> 3000), 6 m/s ---
	var fails := 0
	fails += await _walk(Vector3(1, 0, 0), 30, "east")
	# --- Walk south 2000 m (z 1200 -> 3200), 6 m/s ---
	fails += await _walk(Vector3(0, 0, 1), 20, "south")
	# --- Teleport guard: jump 3000 m, auto velocity must NOT shift ---
	var before: Array = world.streamer.loaded_chunks()
	await _tp(Vector3(-2500, 0, -1000), 0.0)
	world.streamer.update_streaming() # auto velocity path
	await _wait_s(1.0)
	var leaked: Array = world.streamer.verify_want()
	_log("W3-STREAM: teleport ahead=", world.streamer.ahead_offset(),
		" leaks=", str(leaked), " chunks=", str(world.streamer.loaded_chunks()),
		" ", "PASS" if world.streamer.ahead_offset() == Vector2i.ZERO and leaked.is_empty() else "FAIL")
	if not (world.streamer.ahead_offset() == Vector2i.ZERO and leaked.is_empty()):
		fails += 1
	var ws: Dictionary = world.streamer.walk_stats()
	_log("W3-STREAM: totals pred_loads=", ws["pred_loads"], " behind_unloads=", ws["behind_unloads"])
	_log("W3-STREAM: DONE fails=", fails, " ", "PASS" if fails == 0 else "FAIL")
	if _logf != null:
		_logf.close()
	get_tree().quit()

# Walk `steps` x 100 m along `dir` (unit, planar) at 6 m/s.
# Returns the number of failed step checks.
func _walk(dir: Vector3, steps: int, tag: String) -> int:
	var fails := 0
	var vel := dir * 6.0
	var r: int = world.streamer.eff_radius()
	for i in steps:
		var pos := player.global_position
		pos += dir * 100.0
		pos.y = world.ground_height(pos.x, pos.z) + 2.0
		player.global_position = pos
		world.streamer.update_streaming(vel)
		await get_tree().process_frame
		var pc: Vector2i = world.streamer.chunk_of(player.global_position)
		var ahead: Vector2i = world.streamer.ahead_offset()
		var chunks: Array = world.streamer.loaded_chunks()
		var leaked: Array = world.streamer.verify_want()
		# Ahead chunk: one past the shifted square's front edge must
		# already be loaded; behind chunk (same distance back) must
		# NOT be loaded. At the MAP EDGE the ahead/behind chunk does
		# not exist (valid 0..7) — there the correct expectation is
		# that the loaded set simply stops at the boundary, which
		# verify_want() already proves (leaks empty).
		var want_ahead: Vector2i = pc + Vector2i(int(dir.x), int(dir.z)) * (r + 1)
		var want_behind: Vector2i = pc - Vector2i(int(dir.x), int(dir.z)) * (r + 1)
		var ahead_ok := true
		if want_ahead.x >= 0 and want_ahead.y >= 0 and want_ahead.x < 8 and want_ahead.y < 8:
			ahead_ok = chunks.has(want_ahead)
		var behind_ok := true
		if want_behind.x >= 0 and want_behind.y >= 0 and want_behind.x < 8 and want_behind.y < 8:
			behind_ok = not chunks.has(want_behind)
		var ok := ahead_ok and behind_ok and leaked.is_empty()
		if not ok:
			fails += 1
		var msg := "W3-STREAM: [%s step %d] pos=(%d,%d) pc=%s ahead=%s nchunks=%d ahead_chunk=%s loaded=%s behind_chunk=%s unloaded=%s leaks=%s %s" % [
			tag, i, int(pos.x), int(pos.z), str(pc), str(ahead), chunks.size(),
			str(want_ahead), str(ahead_ok), str(want_behind), str(behind_ok),
			str(leaked), "PASS" if ok else "FAIL"]
		_log(msg)
	return fails

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(1.5)
