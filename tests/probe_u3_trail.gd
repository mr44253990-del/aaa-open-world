# v1.0.0 Update 3 Worker 1 — summit trail WALK probe (terrain-only).
# Loads ONLY the baked Terrain3D + the real Player (scripts/player.gd)
# — no props/NPCs/missions/streamer, so the probe is fast and the
# result is purely about the terrain the player walks on.
# Proves the trail is genuinely walkable end-to-end:
#  A. GRADE: max grade between consecutive 10 m centreline samples
#     (from tests/trail_waypoints.txt) <= 20%, from Terrain3DData.
#  B. TELEPORT: every 20 m sample — teleport the player to the
#     ground, settle 1 physics frame, require is_on_floor() and
#     |player.y - ground| < 1.0 m (feet on the terrain, no floating
#     / falling through / invisible wall at the sample).
#  C. REAL WALK: 3 x 50 m segments (bottom / middle / summit
#     approach) — drive the player with touch_move forward + yaw
#     steering, require >= 45 m of progress without stalling
#     (no movement for 10 s wall = FAIL: the trail is blocked).
# Log: tests/probe_u3_trail.log (appended; progress every 50 samples
# so a killed run can resume with --from=N).
# Run: xvfb-run -a -s "-screen 0 960x540x24" /tmp/godot_bin --path .
#   --resolution 960x540 --rendering-driver opengl3
#   res://tests/probe_u3_trail.tscn [--from=N --to=M]
extends Node

const PlayerScript = preload("res://scripts/player.gd")

var _logf: FileAccess
var _pass := 0
var _fail := 0
var _terrain: Terrain3D
var _data: Terrain3DData
var _player: Player
var _samples: Array[Vector3] = []
var _prof: Array[float] = []
var _from := 0
var _to := 99999
var _frames := 0
var _t0 := 0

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
		_log("TRAIL: PASS ", tag, info)
	else:
		_fail += 1
		_log("TRAIL: FAIL ", tag, info)

func _frames_n(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		_frames += 1

func _ground(x: float, z: float) -> float:
	var h := _data.get_height(Vector3(x, 0, z))
	return 12.0 if is_nan(h) else h

func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			_from = int(a.substr(7))
		elif a.begins_with("--to="):
			_to = int(a.substr(5))

func _load_samples() -> bool:
	var f := FileAccess.open("res://tests/trail_waypoints.txt", FileAccess.READ)
	if f == null:
		_log("TRAIL: trail_waypoints.txt MISSING — run the terrain generator first")
		return false
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var parts := line.split(",")
		if parts.size() < 3:
			continue
		_samples.append(Vector3(float(parts[0]), 0.0, float(parts[1])))
		_prof.append(float(parts[2]))
	f.close()
	_log("TRAIL: loaded ", _samples.size(), " centreline samples")
	return _samples.size() > 10

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_read_args()
	_logf = FileAccess.open("res://tests/probe_u3_trail.log", FileAccess.WRITE)
	_log("TRAIL: probe started (from=", _from, " to=", _to, ")")
	if not _load_samples():
		_logf.close()
		get_tree().quit()
		return
	# --- terrain only ---
	_terrain = Terrain3D.new()
	_terrain.region_size = 1024
	_terrain.vertex_spacing = 2.0
	_terrain.data_directory = "res://terrain"
	_terrain.collision_mode = 1
	_terrain.collision_layer = 1
	_terrain.collision_mask = 1
	add_child(_terrain)
	await get_tree().process_frame
	_data = _terrain.data
	_log("TRAIL: terrain regions=", _data.get_regions_active().size(), " range=", _data.get_height_range())
	# --- player (real controller, built in code like main.tscn) ---
	# NOTE: build in an UNTYPED local first — assigning a bare
	# CharacterBody3D to the Player-typed member fails the static
	# check; set_script() first, then the runtime type IS Player.
	var pb = CharacterBody3D.new()
	pb.name = "Player"
	pb.collision_layer = 1
	pb.collision_mask = 1
	pb.set_script(PlayerScript)
	_player = pb
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	_player.add_child(cs)
	var head := Node3D.new()
	head.name = "Head"
	_player.add_child(head)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 1.62, 0)
	cam.fov = 75.0
	cam.far = 9000.0
	cam.current = true
	head.add_child(cam)
	add_child(_player)
	await get_tree().process_frame
	_terrain.set_camera(cam)
	_player.controls_enabled = false
	# --- A. grade check (from baked heights, no physics needed) ---
	var worst := 0.0
	var worst_i := 0
	for i in range(_samples.size() - 1):
		var g := absf(_ground(_samples[i + 1].x, _samples[i + 1].z) - _ground(_samples[i].x, _samples[i].z)) / 10.0
		if g > worst:
			worst = g
			worst_i = i
	_log("TRAIL: worst 10 m grade = ", snappedf(worst * 100.0, 0.1), "% at sample ", worst_i, " ", _samples[worst_i])
	_check("max centreline grade <= 20%", worst <= 0.20, "worst=" + str(snappedf(worst * 100.0, 0.1)) + "%")
	# --- C. real walk segments FIRST (most important proof) ---
	await _walk_segment(10, "bottom")
	await _walk_segment(_samples.size() / 2, "middle")
	await _walk_segment(_samples.size() - 15, "summit approach")
	# --- B. teleport sweep ---
	_to = mini(_to, _samples.size() - 1)
	var tp_pass := 0
	var tp_fail := 0
	var tp_worst := 0.0
	for i in range(_from, _to + 1, 2): # every 20 m
		var s := _samples[i]
		var g := _ground(s.x, s.z)
		# Spawn just 0.2 m up (inside the 0.4 m floor-snap range)
		# and wait until the player is actually ON the floor (up
		# to 10 physics frames). The first version waited only 1
		# frame: the player was still falling (dy 0.4-0.6 m,
		# floor=false) at every sample, which is a settle artifact,
		# not a terrain defect — the walk segments prove the ground
		# is solid (end_y == ground at all three).
		_player.spawn_at(Vector3(s.x, g + 0.2, s.z), 0.0)
		var settled := false
		for w in 10:
			await get_tree().physics_frame
			_frames += 1
			if _player.is_on_floor():
				settled = true
				break
		var dy := absf(_player.global_position.y - g)
		var ok := settled and dy < 1.0
		if ok:
			tp_pass += 1
		else:
			tp_fail += 1
			_log("TRAIL: TP FAIL sample ", i, " ", s, " ground=", snappedf(g, 0.1), " player_y=", snappedf(_player.global_position.y, 0.1), " dy=", snappedf(dy, 0.2), " floor=", _player.is_on_floor())
		tp_worst = maxf(tp_worst, dy)
		if i % 100 == 0:
			_log("TRAIL: teleport progress sample ", i, "/", _to, " pass=", tp_pass, " fail=", tp_fail, " fps~", snappedf(float(_frames) / maxf(1.0, float(Time.get_ticks_msec() - _t0) / 1000.0), 0.1))
	_log("TRAIL: teleport sweep pass=", tp_pass, " fail=", tp_fail, " worst_dy=", snappedf(tp_worst, 0.2), " m")
	_check("teleport sweep: all sampled points grounded", tp_fail == 0, "pass=" + str(tp_pass) + " fail=" + str(tp_fail))
	_log("TRAIL: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL",
		" wall_s=", (Time.get_ticks_msec() - _t0) / 1000, " frames=", _frames)
	_log("TRAIL: DONE")
	_logf.close()
	get_tree().quit()

func _walk_segment(start_i: int, label: String) -> void:
	var target_i := mini(start_i + 5, _samples.size() - 1) # ~50 m ahead
	var start := _samples[start_i]
	var g := _ground(start.x, start.z)
	_player.spawn_at(Vector3(start.x, g + 0.5, start.z), 0.0)
	_player.controls_enabled = true
	_player.touch_move = Vector2.ZERO
	await _frames_n(2)
	var p0 := _player.global_position
	var best := 0.0
	var last_move_ms := Time.get_ticks_msec()
	var last_pos := _player.global_position
	var t_start := Time.get_ticks_msec()
	var done := false
	while Time.get_ticks_msec() - t_start < 90000 and not done:
		# steer toward the current target sample
		var tgt := _samples[target_i]
		var pp := _player.global_position
		var dx := tgt.x - pp.x
		var dz := tgt.z - pp.z
		var dist := Vector2(dx, dz).length()
		if dist < 4.0 and target_i < _samples.size() - 1:
			target_i += 1
			continue
		_player.yaw = atan2(-dx, -dz)
		_player._apply_look()
		_player.touch_move = Vector2(0, 1)
		await get_tree().physics_frame
		_frames += 1
		var moved := Vector2(_player.global_position.x - p0.x, _player.global_position.z - p0.z).length()
		best = maxf(best, moved)
		if Vector2(_player.global_position.x - last_pos.x, _player.global_position.z - last_pos.z).length() > 0.2:
			last_move_ms = Time.get_ticks_msec()
			last_pos = _player.global_position
		if best >= 45.0:
			done = true
		elif Time.get_ticks_msec() - last_move_ms > 10000:
			break # stalled 10 s wall — blocked
	_player.touch_move = Vector2.ZERO
	_player.controls_enabled = false
	var end_pos := _player.global_position
	var covered := Vector2(end_pos.x - p0.x, end_pos.z - p0.z).length()
	_log("TRAIL: walk [", label, "] start_sample=", start_i, " covered=", snappedf(covered, 0.1), " m in ", (Time.get_ticks_msec() - t_start) / 1000, " s wall, end_y=", snappedf(end_pos.y, 0.1), " ground=", snappedf(_ground(end_pos.x, end_pos.z), 0.1))
	_check("walk segment [" + label + "] >= 45 m without stalling", covered >= 45.0, "covered=" + str(snappedf(covered, 0.1)) + " m")
