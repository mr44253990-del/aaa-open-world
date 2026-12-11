extends Node

# v0.9.0 Update 4 — CAR TESTS IN THE REAL OPEN WORLD (not the sim).
# Builds the real world at Low via Main._on_play_requested, then per
# car: parked shot, enter, engine start, drive forward (top speed,
# wheel spin, engine pitch, road no-sink), chase + interior shots,
# steer L/R, brake to zero, reverse (R gear), handbrake, doors,
# all 4 cameras, horn on/off, exit. Then the bridge crossing with
# the Jeep (east bank -> deck -> west bank). Garage pick is set to
# Porsche 911 before play to prove the garage wiring (it must park
# at the prime spot beside spawn).
# Log: tests/car_test_world_log.txt. Shots: screenshots/u4_*.png.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/godot_bin
#   --path . --resolution 1280x720 --rendering-driver opengl3
#   res://tests/test_cars_world.tscn
# (Acquire ~/workspace/aaa-open-world/.godot_run_lock first.)

const BRIDGE_PROFILE: Array = [
	[58.4, 19.50], [45.5, 15.99], [32.4, 13.56], [19.5, 10.48], [0.0, 8.90],
]

var _logf: FileAccess
var _pass := 0
var _fail := 0
var main: Node
var world: World
var player: Player
var hud: HUD
var cm: Node # CarManager
var _t0 := 0
var _touch_baseline := false

func _touch_all_visible() -> bool:
	var btns = hud.get("_touch_buttons")
	if btns == null or (btns as Array).is_empty():
		return false
	for b in (btns as Array):
		if not (b as Button).visible:
			return false
	return true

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

func _check(car_id: String, name: String, ok: bool, detail: String = "") -> void:
	_log("WORLDTEST: [", car_id, "] ", name, " ", "PASS" if ok else "FAIL", " ", detail)
	if ok:
		_pass += 1
	else:
		_fail += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(name: String) -> void:
	await _frames(3)
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("WORLDTEST: shot ", path, " err=", err, " size=", img.get_size())

func _river_x(z: float) -> float:
	return -1900.0 + 500.0 * sin(z / 1400.0) + 250.0 * sin(z / 520.0 + 1.7)

func _deck_y_at(x: float, place_y: float, rx: float, east_ground: float, west_ground: float) -> float:
	var d := absf(x - rx)
	if d >= 58.4:
		var end_y := place_y + 19.50
		if x > rx:
			var t := clampf((d - 58.4) / (115.0 - 58.4), 0.0, 1.0)
			return lerpf(end_y, east_ground, t)
		var t2 := clampf((d - 58.4) / (140.0 - 58.4), 0.0, 1.0)
		return lerpf(end_y, west_ground, t2)
	for i in range(BRIDGE_PROFILE.size() - 1):
		var d0: float = BRIDGE_PROFILE[i][0]
		var d1: float = BRIDGE_PROFILE[i + 1][0]
		if d <= d0 and d >= d1:
			var t := (d0 - d) / (d0 - d1) if d0 != d1 else 0.0
			return place_y + lerpf(float(BRIDGE_PROFILE[i][1]), float(BRIDGE_PROFILE[i + 1][1]), t)
	return place_y + 8.90

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_logf = FileAccess.open("res://tests/car_test_world_log.txt", FileAccess.WRITE)
	_log("WORLDTEST: start ", Time.get_datetime_string_from_system())
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await _frames(3)
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	cm = main.get_node("CarManager")
	var home = main.get_node("Home")
	home.quality = 0
	home.fps_booster = false
	home.res_scale = 0.8
	# Garage pick under test: Porsche 911 must park at the prime spot.
	home.selected_car = "Porsche 911"
	_check("world", "setup", cm != null, "car_manager exists")
	main._on_play_requested(false)
	var built := false
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 420000:
		await get_tree().process_frame
		if world.built and cm.is_setup():
			built = true
			break
	_log("WORLDTEST: build waited ", (Time.get_ticks_msec() - t1) / 1000, " s, built=", built)
	_check("world", "built", built)
	if not built:
		_finish()
		return
	await _frames(3)
	_touch_baseline = _touch_all_visible()
	_log("WORLDTEST: touch buttons visible at start=", _touch_baseline)
	_check("world", "player_controls_on", player.controls_enabled)
	_check("world", "cars_spawned_4", cm.cars.size() == 4, "n=" + str(cm.cars.size()))
	# Garage wiring: Porsche at the prime spot (3.6, 1048).
	var pc: Node3D = cm.cars.get("porsche")
	if pc != null:
		_check("world", "garage_pick_parks_prime",
			absf(pc.global_position.x - 3.6) < 0.5 and absf(pc.global_position.z - 1048.0) < 0.5,
			"porsche at " + str(pc.global_position))
	# Parked grounding: every car sits on the terrain.
	for cid in ["goblin", "roma", "porsche", "jeep"]:
		var car: Node3D = cm.cars[cid]
		var g: float = world.ground_height(car.global_position.x, car.global_position.z)
		_check(cid, "parked_grounded", absf(car.global_position.y - g) < 0.5,
			"y=%.2f ground=%.2f" % [car.global_position.y, g])
	# Bridge numbers for the log (deck math lives in CarManager).
	var rx := _river_x(1200.0)
	var place_y: float = world.ground_height(rx, 1200.0) + 1.0
	_log("WORLDTEST: bridge river_x=%.1f place_y=%.2f deck_ends=%.2f deck_centre=%.2f bankE=%.2f bankW=%.2f bed=%.2f" % [
		rx, place_y, place_y + 19.50, place_y + 8.90,
		world.ground_height(rx + 70.0, 1200.0), world.ground_height(rx - 70.0, 1200.0),
		world.ground_height(rx, 1200.0)])
	for cid in ["goblin", "roma", "porsche", "jeep"]:
		await _test_car(cid)
	await _test_bridge()
	_finish()

func _test_car(car_id: String) -> void:
	_log("WORLDTEST: === ", car_id, " ===")
	var car = cm.cars[car_id]
	# --- Parked shot: stand 9 m front-right of the car, look at it.
	var cp: Vector3 = car.global_position
	var pp := cp + Vector3(6.0, 0, 8.0)
	pp.y = world.ground_height(pp.x, pp.z) + 1.8
	var dir := (cp - pp)
	player.spawn_at(pp, atan2(-dir.x, -dir.z))
	player.controls_enabled = true
	await _phys(30)
	await _shot("u4_%s_parked" % car_id)
	# --- Enter (player is ~10 m away: walk the player next to the car first).
	var np := cp + Vector3(3.0, 0, 0)
	np.y = world.ground_height(np.x, np.z) + 1.0
	player.global_position = np
	await _phys(10)
	cm.enter_car_by_id(car_id)
	await _phys(30)
	var active = cm.active_car
	_check(car_id, "enter", active != null and active.car_id == car_id, "active=" + str(cm.active_car != null))
	if active == null:
		return
	_check(car_id, "engine_started", car.engine_started and car.engine_player.playing,
		"pitch=%.2f" % car.engine_player.pitch_scale)
	# Drive UI replaces the walk touch buttons while driving.
	_check(car_id, "touch_ui_hidden", not _touch_all_visible(), "walk buttons hidden while driving")
	var idle_pitch: float = car.engine_player.pitch_scale
	# --- Teleport onto the NS city road (x=0, z=700), facing +Z (south).
	car.global_position = Vector3(0, world.ground_height(0, 700) + 0.02, 700)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _phys(30)
	var start_pos: Vector3 = car.global_position
	var spin0: float = car.spin_angle
	var min_dy := 1e9
	var max_dy := -1e9
	# --- Drive forward 4 s ---
	cm.set_drive_input(1.0, 0.0, 0.0)
	for i in 8:
		await _phys(30)
		var g: float = world.ground_height(car.global_position.x, car.global_position.z)
		var dy: float = car.global_position.y - g
		min_dy = minf(min_dy, dy)
		max_dy = maxf(max_dy, dy)
	var fwd: float = car.forward_speed()
	var dist: float = car.global_position.distance_to(start_pos)
	_check(car_id, "drive_forward", fwd > 8.0, "speed=%.1f m/s (%.0f km/h) dist=%.1f m" % [fwd, fwd * 3.6, dist])
	_check(car_id, "top_speed_near", fwd > 0.5 * float(car.data["top_speed"]),
		"speed=%.1f top=%.1f" % [fwd, float(car.data["top_speed"])])
	_check(car_id, "wheel_spin", absf(car.spin_angle - spin0) > 5.0,
		"spin_delta=%.1f rad dist=%.1f" % [car.spin_angle - spin0, dist])
	_check(car_id, "engine_pitch_rises", car.engine_player.pitch_scale > idle_pitch + 0.2,
		"idle=%.2f now=%.2f" % [idle_pitch, car.engine_player.pitch_scale])
	_check(car_id, "road_no_sink", min_dy > -0.5 and max_dy < 2.0,
		"dy range %.2f..%.2f (car y minus terrain)" % [min_dy, max_dy])
	await _shot("u4_%s_driving" % car_id)
	# --- Interior camera shot ---
	car.set_camera("interior")
	await _frames(3)
	await _shot("u4_%s_interior" % car_id)
	car.set_camera("chase")
	# --- Steer left 2 s, then right 2 s (keep throttle) ---
	var yaw0: float = car.rotation.y
	cm.set_drive_input(0.6, 1.0, 0.0)
	await _phys(120)
	var dyaw: float = wrapf(car.rotation.y - yaw0, -PI, PI)
	_check(car_id, "steer_left", dyaw > 0.15, "dyaw=%.2f rad" % dyaw)
	_check(car_id, "steer_visual", absf(car.steer_angle) > 0.1, "steer_angle=%.2f" % car.steer_angle)
	yaw0 = car.rotation.y
	cm.set_drive_input(0.6, -1.0, 0.0)
	await _phys(120)
	dyaw = wrapf(car.rotation.y - yaw0, -PI, PI)
	_check(car_id, "steer_right", dyaw < -0.15, "dyaw=%.2f rad" % dyaw)
	# --- Brake to zero ---
	cm.set_drive_input(0.0, 0.0, 1.0)
	await _phys(120)
	_check(car_id, "brake_to_zero", absf(car.forward_speed()) < 0.5, "speed=%.2f m/s" % car.forward_speed())
	# --- Reverse 2 s (gear R + throttle) ---
	car.set_gear("R")
	cm.set_drive_input(1.0, 0.0, 0.0)
	await _phys(120)
	_check(car_id, "reverse", car.forward_speed() < -1.0,
		"speed=%.2f m/s gear=%s" % [car.forward_speed(), car.gear])
	car.set_gear("D")
	cm.set_drive_input(0.0, 0.0, 0.0)
	await _phys(30)
	# --- Handbrake ---
	cm.set_drive_input(0.7, 0.0, 0.0)
	await _phys(90)
	var v_before := absf(car.forward_speed())
	cm.set_drive_input(0.0, 0.0, 0.0, true)
	await _phys(90)
	var v_after := absf(car.forward_speed())
	_check(car_id, "handbrake", v_after < v_before * 0.5, "before=%.1f after=%.1f" % [v_before, v_after])
	cm.set_drive_input(0.0, 0.0, 0.0)
	# --- Doors ---
	car.toggle_doors()
	await _phys(60)
	_check(car_id, "door_open", car.door_angle > 0.5, "angle=%.2f" % car.door_angle)
	if car_id == "goblin":
		await _shot("u4_goblin_door_open")
	car.toggle_doors()
	await _phys(60)
	_check(car_id, "door_close", car.door_angle < 0.15, "angle=%.2f" % car.door_angle)
	# --- All 4 cameras ---
	for mode in ["chase", "hood", "interior", "orbit"]:
		car.set_camera(mode)
		await _frames(10)
		var cam = car.cameras[mode] as Camera3D
		_check(car_id, "camera_" + mode, cam != null and cam.current, "mode=" + car.camera_mode)
	car.set_camera("chase")
	# --- Horn ---
	cm.set_drive_input(0.0, 0.0, 0.0, false, true)
	await _phys(20)
	_check(car_id, "horn_on", car.horn_player.playing, "")
	cm.set_drive_input(0.0, 0.0, 0.0, false, false)
	await _phys(20)
	_check(car_id, "horn_off", not car.horn_player.playing, "")
	# --- Exit ---
	cm.exit_car()
	await _phys(20)
	_check(car_id, "exit", not cm.driving and player.visible and player.controls_enabled and player.camera.current,
		"driving=" + str(cm.driving))
	_check(car_id, "touch_ui_restored", _touch_all_visible() == _touch_baseline,
		"baseline=" + str(_touch_baseline))

func _test_bridge() -> void:
	_log("WORLDTEST: === bridge (jeep) ===")
	var car = cm.cars["jeep"]
	var rx := _river_x(1200.0)
	var place_y: float = world.ground_height(rx, 1200.0) + 1.0
	var east_ground: float = world.ground_height(rx + 115.0, 1200.0)
	var west_ground: float = world.ground_height(rx - 140.0, 1200.0)
	var bed: float = world.ground_height(rx, 1200.0)
	# Stand next to the jeep, enter, then teleport to the east ramp.
	var jp: Vector3 = car.global_position
	var np := jp + Vector3(3.0, 0, 0)
	np.y = world.ground_height(np.x, np.z) + 1.0
	player.global_position = np
	await _phys(10)
	cm.enter_car_by_id("jeep")
	await _phys(30)
	_check("jeep", "bridge_enter", cm.active_car != null and cm.active_car.car_id == "jeep")
	if cm.active_car == null:
		return
	# Start EAST of the ramp on the ground (rx+130): the car must
	# climb the east approach ramp onto the deck itself. (Round 2
	# teleported the car to rx+75 at TERRAIN height — 3.8 m BELOW
	# the ramp surface there — so it drove under the whole deck,
	# through the river, and up the far bank. The deck was never
	# tested. This start proves the ramp + deck route end to end.)
	car.global_position = Vector3(rx + 130.0, world.ground_height(rx + 130.0, 1200.0) + 0.02, 1200.0)
	car.rotation = Vector3(0, -PI / 2.0, 0) # face -X (west, across the bridge)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _phys(30)
	# Round 4 trace: the full-test bridge leg FAILED (car fell in
	# the river, ended facing south) while the standalone probe
	# with the same deck crossed straight — so log the car's state
	# after the teleport and every 0.25 s of the drive to see when
	# and why it turns. (Probe: tests/probe_bridge_drive.gd.)
	_log("WORLDTEST: bridge start pos=%s yaw=%.2f vel=%s angvel=%s gear=%s steer=%.2f driving=%s" % [
		str(car.global_position), car.rotation.y, str(car.linear_velocity),
		str(car.angular_velocity), car.gear, car.steer_angle, str(car.driving)])
	var min_x: float = car.global_position.x
	var min_dy := 1e9
	var max_dy := -1e9
	var min_above_bed := 1e9
	var shot_taken := false
	cm.set_drive_input(1.0, 0.0, 0.0)
	for i in 48: # 12 s: 270 m from rx+130 to past the west ramp end
		await _phys(15)
		var p: Vector3 = car.global_position
		min_x = minf(min_x, p.x)
		min_above_bed = minf(min_above_bed, p.y - bed)
		var dy := 0.0
		if absf(p.x - rx) <= 70.0:
			dy = p.y - _deck_y_at(p.x, place_y, rx, east_ground, west_ground)
			min_dy = minf(min_dy, dy)
			max_dy = maxf(max_dy, dy)
		_log("WORLDTEST: bridge t=%.2fs x=%.1f y=%.2f z=%.2f yaw=%.2f speed=%.1f dy=%.2f steer=%.2f gear=%s" % [
			i * 0.25, p.x, p.y, p.z, car.rotation.y, car.linear_velocity.length(), dy, car.steer_angle, car.gear])
		if not shot_taken and p.x < rx + 5.0:
			shot_taken = true
			await _shot("u4_bridge_drive")
	cm.set_drive_input(0.0, 0.0, 0.0)
	_check("jeep", "bridge_crossed", min_x < rx - 58.4, "min_x=%.1f (west deck end %.1f)" % [min_x, rx - 58.4])
	# dy is measured against the LINEAR 5-point profile, while the
	# collision surface is the cosine-smoothed curve through the
	# same points: the curve sits up to ~1 m off the chord on the
	# ramps (hence min_dy about -0.6, not sinking), and the car
	# catches brief air over the two convex crests at ~90 km/h
	# (max_dy about +3.7 in the probe) — a real car flies over a
	# 10 m hump bridge at that speed too; it re-lands on the deck
	# both times and keeps driving straight. What must NOT happen
	# is sinking (min_dy << 0) or falling into the river.
	_check("jeep", "bridge_on_deck", min_dy > -2.5 and max_dy < 4.5,
		"dy vs deck profile %.2f..%.2f (cosine surface; brief crest air <= ~3.7)" % [min_dy, max_dy])
	_check("jeep", "bridge_never_in_river", min_above_bed > 2.0,
		"lowest y above riverbed %.2f m" % min_above_bed)
	cm.exit_car()
	await _phys(20)

func _finish() -> void:
	_log("WORLDTEST: SUMMARY pass=", _pass, " fail=", _fail,
		" wall=", (Time.get_ticks_msec() - _t0) / 1000, " s")
	_log("WORLDTEST: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
