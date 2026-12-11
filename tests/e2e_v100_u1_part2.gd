# v1.0.0 Update 1 — VERIFICATION (W3), COMPLETION RUN.
# Run 1 (tests/e2e_v100_u1.log) completed the full missions sample in ONE
# uninterrupted run (orig 6 + 2 per new template + night jump, 0 FAIL) and
# the full goblin car test, then the VM/runtime restarted and killed the
# Godot process mid-jeep. This run finishes the remainder only: full jeep
# test + OGG sound load check + the 4 compare screenshots.
# Log: tests/u1_car_drive.log. Shots: screenshots/compare_v100_u1_*.png
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
var day_night: Node
var cm: Node
var _logf: FileAccess
var _pass := 0
var _fail := 0
var _t0 := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("U1V2: PASS ", tag, info)
	else:
		_fail += 1
		_log("U1V2: FAIL ", tag, info)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_log("U1V2: shot FAILED (null image) ", name)
		_fail += 1
		return
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("U1V2: shot ", name, " err=", err, " size=", img.get_size())
	_check("screenshot saved " + name, err == OK and img.get_size() == Vector2i(1920, 1080),
		"err=" + str(err) + " size=" + str(img.get_size()))

func _aim(pos: Vector3, yaw: float, pitch: float, eye: float, fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = false
	var p := pos
	if eye > 0.0:
		p.y = world.ground_height(p.x, p.z) + eye
	player.spawn_at(p, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(2.5)

func _unfog(fog_off: bool) -> void:
	if fog_off:
		world.world_env.environment.fog_enabled = true

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_logf = FileAccess.open("res://tests/u1_car_drive.log", FileAccess.WRITE)
	_log("U1V2: COMPLETION RUN started (v1.0.0 Update 1, Medium) — jeep + sounds + shots")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	cm = main.get_node("CarManager")
	var home = main.get_node("Home")
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not (world.built and cm.is_setup()):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("U1V2: BUILD TIMEOUT after 600s")
			_finish()
			return
	_log("U1V2: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	hud.set_graphics(1, 1.0, false, false)
	hud.set_touch_ui(true)
	missions = world.missions
	day_night = main.get_node_or_null("DayNight")
	_check("4 cars spawned", cm.cars.size() == 4, "n=" + str(cm.cars.size()))
	var assets = world.terrain_assets
	var w0 := 0
	if assets != null:
		var ta = assets.get_texture(0)
		if ta != null and ta.get_albedo_texture() != null:
			w0 = ta.get_albedo_texture().get_width()
	_check("Med bound terrain albedo width == 256", w0 == 256, "w=" + str(w0))
	await _test_car("jeep")
	await _check_sounds()
	await _take_shots()
	_finish()

func _finish() -> void:
	_log("U1V2: SUMMARY pass=" + str(_pass) + " fail=" + str(_fail) + " wall=" + str((Time.get_ticks_msec() - _t0) / 1000) + " s")
	_log("U1V2: DONE fails= ", _fail)
	if _logf != null:
		_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)

func _test_car(car_id: String) -> void:
	_log("U1V2: === car ", car_id, " ===")
	var car = cm.cars[car_id]
	var cp: Vector3 = car.global_position
	var pp := cp + Vector3(6.0, 0, 8.0)
	pp.y = world.ground_height(pp.x, pp.z) + 1.8
	var dir := (cp - pp)
	player.spawn_at(pp, atan2(-dir.x, -dir.z))
	player.controls_enabled = true
	await _phys(30)
	var np := cp + Vector3(3.0, 0, 0)
	np.y = world.ground_height(np.x, np.z) + 1.0
	player.global_position = np
	await _phys(10)
	cm.enter_car_by_id(car_id)
	await _phys(30)
	var active = cm.active_car
	_check(car_id + " enter", active != null and active.car_id == car_id, "active=" + str(cm.active_car != null))
	if active == null:
		return
	_check(car_id + " engine_started (sound wired)", car.engine_started and car.engine_player.playing,
		"pitch=%.2f" % car.engine_player.pitch_scale)
	var idle_pitch: float = car.engine_player.pitch_scale
	car.global_position = Vector3(0, world.ground_height(0, 700) + 0.02, 700)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _phys(30)
	var start_pos: Vector3 = car.global_position
	var spin0: float = car.spin_angle
	var min_dy := 1e9
	var max_dy := -1e9
	cm.set_drive_input(1.0, 0.0, 0.0)
	for i in 8:
		await _phys(30)
		var g: float = world.ground_height(car.global_position.x, car.global_position.z)
		var dy: float = car.global_position.y - g
		min_dy = minf(min_dy, dy)
		max_dy = maxf(max_dy, dy)
	var fwd: float = car.forward_speed()
	var dist: float = car.global_position.distance_to(start_pos)
	_check(car_id + " drive_forward", fwd > 8.0, "speed=%.1f m/s (%.0f km/h) dist=%.1f m" % [fwd, fwd * 3.6, dist])
	_check(car_id + " top_speed_near", fwd > 0.5 * float(car.data["top_speed"]),
		"speed=%.1f top=%.1f" % [fwd, float(car.data["top_speed"])])
	_check(car_id + " wheel_spin", absf(car.spin_angle - spin0) > 5.0,
		"spin_delta=%.1f rad dist=%.1f" % [car.spin_angle - spin0, dist])
	_check(car_id + " engine_pitch_rises", car.engine_player.pitch_scale > idle_pitch + 0.2,
		"idle=%.2f now=%.2f" % [idle_pitch, car.engine_player.pitch_scale])
	_check(car_id + " road_no_sink", min_dy > -0.5 and max_dy < 2.0,
		"dy range %.2f..%.2f" % [min_dy, max_dy])
	car.set_camera("interior")
	await _frames(3)
	car.set_camera("chase")
	var yaw0: float = car.rotation.y
	cm.set_drive_input(0.6, 1.0, 0.0)
	await _phys(60)
	var dyaw: float = wrapf(car.rotation.y - yaw0, -PI, PI)
	_check(car_id + " steer_left", dyaw > 0.15, "dyaw=%.2f rad" % dyaw)
	yaw0 = car.rotation.y
	cm.set_drive_input(0.6, -1.0, 0.0)
	await _phys(60)
	dyaw = wrapf(car.rotation.y - yaw0, -PI, PI)
	_check(car_id + " steer_right", dyaw < -0.15, "dyaw=%.2f rad" % dyaw)
	cm.set_drive_input(0.0, 0.0, 1.0)
	await _phys(60)
	_check(car_id + " brake_to_zero", absf(car.forward_speed()) < 0.5, "speed=%.2f m/s" % car.forward_speed())
	car.set_gear("R")
	cm.set_drive_input(1.0, 0.0, 0.0)
	await _phys(60)
	_check(car_id + " reverse", car.forward_speed() < -1.0,
		"speed=%.2f m/s gear=%s" % [car.forward_speed(), car.gear])
	car.set_gear("D")
	cm.set_drive_input(0.0, 0.0, 0.0)
	await _phys(30)
	cm.set_drive_input(0.0, 0.0, 0.0, false, true)
	await _phys(20)
	_check(car_id + " horn_on", car.horn_player.playing, "")
	cm.set_drive_input(0.0, 0.0, 0.0, false, false)
	await _phys(20)
	_check(car_id + " horn_off", not car.horn_player.playing, "")
	cm.exit_car()
	await _phys(20)
	_check(car_id + " exit", not cm.driving and player.visible and player.controls_enabled and player.camera.current,
		"driving=" + str(cm.driving))

func _check_sounds() -> void:
	var dir := DirAccess.open("res://assets/sounds")
	var ok_n := 0
	var bad: Array = []
	if dir != null:
		dir.list_dir_begin()
		var fn := dir.get_next()
		while fn != "":
			if fn.ends_with(".ogg"):
				var res = ResourceLoader.load("res://assets/sounds/" + fn)
				if res != null and res is AudioStream:
					ok_n += 1
				else:
					bad.append(fn)
			fn = dir.get_next()
		dir.list_dir_end()
	_check("all OGG sounds load", bad.is_empty(), "loaded=" + str(ok_n) + " bad=" + str(bad))
	_log("U1V2: sounds loaded OK=", ok_n, " bad=", bad)

func _take_shots() -> void:
	var hidden: Array = Beauty.enable(main)
	await _aim(Vector3(300, 450, 2600), 0.35, -0.35, 0.0, true)
	await _shot("compare_v100_u1_town")
	_unfog(true)
	await _aim(Vector3(-1800, 0, 1800), -1.85, -0.12, 1.7, false)
	await _shot("compare_v100_u1_meadow")
	await _aim(Vector3(500, 0, -2800), 0.0, 0.08, 25.0, false)
	await _shot("compare_v100_u1_peak")
	await _aim(Vector3(-2400, 0, -1300), -2.44, -0.20, 12.0, false)
	await _shot("compare_v100_u1_jungle")
	Beauty.disable(hidden)
	_log("U1V2: compare shots done, HUD restored")
	await _frames(4)
