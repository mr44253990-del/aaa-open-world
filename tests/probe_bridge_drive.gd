extends Node

# v0.9.0 U4 — BRIDGE-ONLY probe: build the real world at Low, enter
# the Jeep, drive it from east of the ramp (rx+130) across the bridge
# deck to the west bank, logging every sample (x, y, z, yaw, speed,
# deck-profile y, dy) so a deck departure can be pinpointed. Also
# dumps the BridgeDeck collision boxes CarManager built.
# Log: tests/probe_bridge_drive.log.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" <godot>
#   --path . --resolution 1280x720 --rendering-driver opengl3
#   res://tests/probe_bridge_drive.tscn (hold .godot_run_lock first)

const BRIDGE_PROFILE: Array = [
	[58.4, 19.50], [45.5, 15.99], [32.4, 13.56], [19.5, 10.48], [0.0, 8.90],
]

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var cm: Node

func _log(s: String) -> void:
	print(s)
	if _logf != null:
		_logf.store_line(s)
		_logf.flush()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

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
	_logf = FileAccess.open("res://tests/probe_bridge_drive.log", FileAccess.WRITE)
	_log("BRIDGEPROBE: start " + Time.get_datetime_string_from_system())
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await _frames(3)
	world = main.get_node("World")
	player = main.get_node("Player")
	cm = main.get_node("CarManager")
	var home = main.get_node("Home")
	home.quality = 0
	home.fps_booster = false
	home.res_scale = 0.8
	main._on_play_requested(false)
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 420000:
		await get_tree().process_frame
		if world.built and cm.is_setup():
			break
	_log("BRIDGEPROBE: built=" + str(world.built) + " waited=" + str((Time.get_ticks_msec() - t1) / 1000) + "s")
	if not world.built:
		_log("BRIDGEPROBE: BUILD TIMEOUT")
		_logf.close()
		get_tree().quit(1)
		return
	await _frames(3)
	# Dump the deck collision boxes as built.
	var deck := cm.get_node_or_null("BridgeDeck") as StaticBody3D
	if deck == null:
		_log("BRIDGEPROBE: BridgeDeck node MISSING")
	else:
		_log("BRIDGEPROBE: BridgeDeck children=" + str(deck.get_child_count()))
		for ch in deck.get_children():
			var col := ch as CollisionShape3D
			if col != null:
				var box := col.shape as BoxShape3D
				_log("BRIDGEPROBE: box pos=" + str(col.position) + " rot.z=" + str(col.rotation.z) + " size=" + str(box.size))
	var rx := _river_x(1200.0)
	var place_y: float = world.ground_height(rx, 1200.0) + 1.0
	var east_ground: float = world.ground_height(rx + 115.0, 1200.0)
	var west_ground: float = world.ground_height(rx - 140.0, 1200.0)
	_log("BRIDGEPROBE: rx=%.2f place_y=%.2f east_ground=%.2f west_ground=%.2f" % [rx, place_y, east_ground, west_ground])
	# Jeep again: cosine smoothing replaced Catmull-Rom (the
	# CR overshoot made a 31-degree bump east / 51-degree wall
	# west). If the jeep now tracks straight, the deck is fixed;
	# if it still veers, the veer is jeep physics, not the deck.
	var car = cm.cars["jeep"]
	var jp: Vector3 = car.global_position
	var np := jp + Vector3(3.0, 0, 0)
	np.y = world.ground_height(np.x, np.z) + 1.0
	player.global_position = np
	await _phys(10)
	cm.enter_car_by_id("jeep")
	await _phys(30)
	car.global_position = Vector3(rx + 130.0, world.ground_height(rx + 130.0, 1200.0) + 0.02, 1200.0)
	car.rotation = Vector3(0, -PI / 2.0, 0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _phys(30)
	cm.set_drive_input(1.0, 0.0, 0.0)
	var shot := false
	for i in 48:
		await _phys(15)
		var p: Vector3 = car.global_position
		var dy: float = p.y - _deck_y_at(p.x, place_y, rx, east_ground, west_ground)
		_log("BRIDGEPROBE: t=%.2fs x=%.1f y=%.2f z=%.2f yaw=%.2f speed=%.1f deck_y=%.2f dy=%.2f" % [
			float(i * 15) / 60.0, p.x, p.y, p.z, car.rotation.y, car.forward_speed(),
			_deck_y_at(p.x, place_y, rx, east_ground, west_ground), dy])
		if not shot and p.x < rx + 5.0:
			shot = true
			await _frames(3)
			var img := get_viewport().get_texture().get_image()
			img.save_png("res://screenshots/u4_bridge_drive2.png")
			_log("BRIDGEPROBE: mid-span shot saved")
	cm.set_drive_input(0.0, 0.0, 0.0)
	_log("BRIDGEPROBE: final pos=" + str(car.global_position))
	_log("BRIDGEPROBE: DONE")
	_logf.close()
	get_tree().quit(0)
