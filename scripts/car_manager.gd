# RAKIB OPEN WORLD — v0.9.0 Update 4: CAR MANAGER.
# Spawns the 4 drivable cars (proven in ~/workspace/aaa-car-sim/,
# 76 PASS / 0 FAIL) on the city main street near spawn, owns the
# walk <-> drive flow (GET IN button / E key, drive touch UI with
# GAS / BRAKE / STEER / GEAR / DOOR / HORN / CAMERA / EXIT), the
# garage pick (the chosen car parks closest to spawn), and the
# bridge deck collision (the bridge GLB is visual-only — props are
# MeshInstance3D with no collision — so cars would fall through it
# into the river without this deck).
# Owns ONLY car files: never touches mission_board / mission_effects /
# hud minimap+board layout / vegetation / water / texture_quality /
# day_night. The drive UI lives on its own CanvasLayer so the HUD
# file stays untouched (parallel worker owns it).
class_name CarManager
extends Node3D

const CarDataScript := preload("res://scripts/car_data.gd")
const DriveCarScript := preload("res://scripts/drive_car.gd")

# Parking: on the NS city road (x=0) by the spawn (0,1050).
# Spots are on the road (half-width 6 m), clear of the shop fronts
# at z=900 and the plaza fountain at (80,1330). The garage-picked
# car takes SPOT_PRIME, closest to the spawn point.
const SPOT_PRIME := Vector3(3.6, 0.0, 1048.0)
const SPOTS: Array[Vector3] = [
	Vector3(3.6, 0.0, 1024.0),
	Vector3(-3.6, 0.0, 1036.0),
	Vector3(-3.6, 0.0, 1060.0),
]
const CAR_ORDER: Array[String] = ["goblin", "roma", "porsche", "jeep"]
const NEAR_DIST := 6.0

# Bridge deck (z=1200, river centre from the same curve as
# ZoneLogic.river_mask / props._place_fixed). Profile measured from
# the bridge GLB mesh itself (tests/probe_bridge_deck.gd): the
# suspension deck sags from ~+0.14 local at the ends to ~-4.4 local
# at the centre. The props merge scales the model by
# 130 / 55.39 = 2.3469 and sets its lowest point (local -8.167) at
# the placement height (riverbed + 1.0), so deck-top world height =
# place_y + (local_y + 8.167) * 2.3469. PROFILE is (half-distance
# from river centre in m, deck-top height above place_y).
const BRIDGE_Z := 1200.0
const BRIDGE_SCALE := 2.3469
const BRIDGE_BASE_OFF := 8.167
const BRIDGE_PROFILE: Array = [
	[58.4, 19.50], [45.5, 15.99], [32.4, 13.56], [19.5, 10.48], [0.0, 8.90],
]
# v0.9.0 U4 round 4: 9.0 m, not 7.0. The visual planks are
# ~7 m wide, but the Jeep has a small systematic drift on the
# ramp (it pulled ~0.7-1.8 m sideways in every bridge run) and
# the deck is only 7 m wide, so a drift that grows tips the car
# off the edge — 2 of 3 full-test runs fell in the river. A 1 m
# invisible margin each side is standard practice and never
# shows in normal driving; the CoM fix (drive_car.gd) is the
# root-cause fix, this is the safety net.
const BRIDGE_DECK_WIDTH := 9.0
const BRIDGE_DECK_THICK := 1.0

var world: Node = null # World (ground_height, streamer)
var player: Player = null
var hud: HUD = null
var main: Node = null
var cars: Dictionary = {}
var active_car: DriveCar = null
var driving := false
var nearest_car: DriveCar = null
var garage_car_id := ""
var _ready_done := false

var _ui: CanvasLayer = null
var _getin_button: Button = null
var _getin_label: Label = null
var _drive_panel: Control = null
var _speed_label: Label = null
var _gear_button: Button = null
var _steer_left_held := false
var _steer_right_held := false
var _gas_held := false
var _brake_held := false
var _horn_held := false
var _player_layer := 1
var _player_mask := 1
var _touch_was_enabled := false

func setup(p_world: Node, p_player: Player, p_hud: HUD, p_main: Node, p_garage_car_id: String) -> void:
	world = p_world
	player = p_player
	hud = p_hud
	main = p_main
	garage_car_id = p_garage_car_id
	_spawn_cars()
	_build_bridge_deck()
	_build_ui()
	_ready_done = true
	print("CARS: manager ready, garage pick=", garage_car_id)

func is_setup() -> bool:
	return _ready_done

# Re-park the existing cars (no duplicates) with a new garage pick
# first — called when the player re-enters after quit-to-home.
func repark(p_garage_car_id: String) -> void:
	if not _ready_done:
		return
	if driving:
		exit_car()
	garage_car_id = p_garage_car_id
	var spots: Array[Vector3] = [SPOT_PRIME, SPOTS[0], SPOTS[1], SPOTS[2]]
	var order: Array[String] = []
	if garage_car_id != "" and CAR_ORDER.has(garage_car_id):
		order.append(garage_car_id)
	for cid in CAR_ORDER:
		if not order.has(cid):
			order.append(cid)
	for i in order.size():
		var car: DriveCar = cars[order[i]]
		var sp: Vector3 = spots[i]
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.global_position = Vector3(sp.x, world.ground_height(sp.x, sp.z) + 0.02, sp.z)
		car.rotation = Vector3.ZERO
	print("CARS: reparked, garage pick=", garage_car_id)

# The garage-picked car parks closest to spawn; the rest fill the
# other spots in car order. Every car is grounded on the terrain
# (origin y = ground height, exactly like the sim's y=0 ground).
func _spawn_cars() -> void:
	var spots: Array[Vector3] = [SPOT_PRIME, SPOTS[0], SPOTS[1], SPOTS[2]]
	var order: Array[String] = []
	if garage_car_id != "" and CAR_ORDER.has(garage_car_id):
		order.append(garage_car_id)
	for cid in CAR_ORDER:
		if not order.has(cid):
			order.append(cid)
	for i in order.size():
		var cid: String = order[i]
		var data: Dictionary = CarDataScript.get_car(cid)
		var car: DriveCar = DriveCarScript.build_car(data)
		if car == null:
			# v1.0.0 Update 2 Part B: one bad GLB must not abort
			# the whole spawn (see build_car) — skip it, spawn
			# the rest.
			push_warning("CARS: skipping " + cid + " (visual GLB failed to load)")
			continue
		var sp: Vector3 = spots[i]
		var gy: float = world.ground_height(sp.x, sp.z)
		car.position = Vector3(sp.x, gy + 0.02, sp.z)
		car.rotation.y = 0.0 # all cars face +Z (drive toward +Z)
		add_child(car)
		cars[cid] = car
		print("CARS: parked ", data["name"], " at ", car.position, " ground=", gy)

func river_x_at(z: float) -> float:
	return -1900.0 + 500.0 * sin(z / 1400.0) + 250.0 * sin(z / 520.0 + 1.7)

func bridge_deck_end_y() -> float:
	var rx := river_x_at(BRIDGE_Z)
	var place_y: float = world.ground_height(rx, BRIDGE_Z) + 1.0
	return place_y + float(BRIDGE_PROFILE[0][1])

# Collision deck following the measured sag profile: one sloped box
# per profile segment, mirrored east/west. Layer 1 = same as the
# terrain, so cars AND the walking player can cross the river on it.
# PLUS approach ramps: the visual bridge's deck ends sit 5.5 m
# (east bank, ground 11.4) / 9.2 m (west bank, ground 7.7) ABOVE the
# banks — the bridge GLB floats over the river valley (see
# screenshots/bridge.png: the west end hangs in the air on its
# supports). Without ramps a car meets a wall at the deck end. The
# ramps are invisible collision only, so the climb reads as driving
# up onto the bridge; lowering the bridge / raising the banks to
# meet the deck is a props-side fix for the other worker.
# SMOOTHING (round 3): the deck + ramps are built from a smooth
# curve through the measured points, sampled every ~5 m — NOT from
# the raw 5-point polyline. The polyline has 20-degree kinks at
# the deck ends (ramp up 5.6 deg, deck down 15.2 deg): a real hump
# bridge, and at 90+ km/h the jeep caught air off both crests
# (probe trace dy +5.05 east, +4.48 west). The visual deck is a
# smooth sag; the smoothed collision follows it within ~0.5 m and
# the slope change per 5 m box is only a couple of degrees, so the
# car stays grounded. COSINE interpolation (not Catmull-Rom):
# the first smoothing used Catmull-Rom and it OVERSHOOTS at the
# crest — a 31-degree bump east, a 51-degree wall west that
# stopped the Goblin dead. Cosine interpolation can never leave
# the span between two control points, so it cannot overshoot;
# the slope is zero exactly at each control point, which rounds
# the crests the way the real deck does.
func _build_bridge_deck() -> void:
	var rx := river_x_at(BRIDGE_Z)
	var place_y: float = world.ground_height(rx, BRIDGE_Z) + 1.0
	var body := StaticBody3D.new()
	body.name = "BridgeDeck"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var east_ground: float = world.ground_height(rx + 115.0, BRIDGE_Z)
	var west_ground: float = world.ground_height(rx - 140.0, BRIDGE_Z)
	# Control points (half-distance from river centre, height above
	# place_y): the measured deck profile ASCENDING from the centre
	# + one ramp point per side. _smooth_curve needs ascending d.
	var deck_pts: Array = []
	for i in range(BRIDGE_PROFILE.size() - 1, -1, -1):
		var p: Array = BRIDGE_PROFILE[i]
		deck_pts.append([float(p[0]), float(p[1])])
	var east_pts: Array = deck_pts.duplicate()
	east_pts.append([115.0, east_ground - place_y])
	var west_pts: Array = deck_pts.duplicate()
	west_pts.append([140.0, west_ground - place_y])
	var east_dense := _smooth_curve(east_pts, 5.0)
	var west_dense := _smooth_curve(west_pts, 5.0)
	for i in range(east_dense.size() - 1):
		var a: Array = east_dense[i]
		var b: Array = east_dense[i + 1]
		_add_deck_box(body, rx + float(a[0]), place_y + float(a[1]), rx + float(b[0]), place_y + float(b[1]), BRIDGE_DECK_WIDTH)
	for i in range(west_dense.size() - 1):
		var a2: Array = west_dense[i]
		var b2: Array = west_dense[i + 1]
		_add_deck_box(body, rx - float(a2[0]), place_y + float(a2[1]), rx - float(b2[0]), place_y + float(b2[1]), BRIDGE_DECK_WIDTH)
	var bank_e: float = world.ground_height(rx + 70.0, BRIDGE_Z)
	var bank_w: float = world.ground_height(rx - 70.0, BRIDGE_Z)
	var bed: float = world.ground_height(rx, BRIDGE_Z)
	print("CARS: bridge deck built river_x=%.1f place_y=%.2f deck_ends=%.2f deck_centre=%.2f banks E=%.2f W=%.2f riverbed=%.2f boxes E=%d W=%d (smoothed)" % [
		rx, place_y, place_y + float(BRIDGE_PROFILE[0][1]), place_y + float(BRIDGE_PROFILE[BRIDGE_PROFILE.size() - 1][1]),
		bank_e, bank_w, bed, east_dense.size() - 1, west_dense.size() - 1])

# Cosine interpolation through control points [[d, h], ...]
# (ascending d), sampled every ~step m, endpoints included.
# h(t) = h1 + (h2-h1)*(0.5-0.5*cos(pi*t)) per span: C1-smooth,
# zero slope at every control point, and h NEVER leaves the span
# between two control points (no overshoot — Catmull-Rom made a
# 31-degree bump east and a 51-degree wall west at the crests).
# Returns a dense [[d, h], ...] array for the deck builder.
func _smooth_curve(pts: Array, step: float) -> Array:
	var out: Array = []
	var n := pts.size()
	for i in range(n - 1):
		var d1: float = pts[i][0]
		var h1: float = pts[i][1]
		var d2: float = pts[i + 1][0]
		var h2: float = pts[i + 1][1]
		var span: float = d2 - d1
		var count := maxi(1, int(span / step))
		for k in range(count):
			var t := float(k) / float(count)
			var s := 0.5 - 0.5 * cos(PI * t)
			out.append([d1 + (d2 - d1) * t, h1 + (h2 - h1) * s])
	out.append([float(pts[n - 1][0]), float(pts[n - 1][1])])
	return out

# One sloped collision box whose TOP surface runs from (x0,y0) to
# (x1,y1) at z=BRIDGE_Z. The box is 1 m thick, centred 0.5 m below
# the top line so the car rests exactly on the line.
# NO length extension: the first build added +1.5 m so neighbours
# would overlap, but at a slope change the extension sticks out
# past the joint along the OLD slope — a 0.34 m lip at the east
# deck joint and a bigger one at the west crest — and the probe
# trace proves the car launched off both (dy +5.05 east, +4.48
# west). Exact-length boxes meet at the joint point: no lip, no
# gap, the wheel just rolls over the slope change.
func _add_deck_box(body: StaticBody3D, x0: float, y0: float, x1: float, y1: float, width: float) -> void:
	var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - BRIDGE_DECK_THICK * 0.5, BRIDGE_Z)
	var length := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, BRIDGE_DECK_THICK, width)
	col.shape = box
	col.position = mid
	col.rotation.z = atan2(y1 - y0, x1 - x0)
	body.add_child(col)

# ---------------- enter / exit ----------------

func enter_car_by_id(car_id: String) -> bool:
	if cars.has(car_id):
		enter_car(cars[car_id])
		return true
	return false

func enter_car(car: DriveCar) -> void:
	if driving and active_car == car:
		return
	if active_car != null:
		exit_car()
	active_car = car
	driving = true
	# ROOT-CAUSE FIX (world test round 1: 70/101): the hidden player
	# MUST NOT collide with the car. Round 1 parked the player
	# capsule (r=0.4, h=1.8, layer 1) at the car origin, inside the
	# car's own collision box, and CarManager._process re-synced it
	# there every frame — the physics solver wedged the two bodies
	# together, so the engine fought the capsule (goblin/roma/
	# porsche crept at ~1 m/s) and finally catapulted the jeep
	# 242 m through the air. While driving the player is a ghost:
	# layer + mask 0, velocity zeroed. Its position is still synced
	# to the car every frame (streaming / minimap / missions follow
	# the car), it just cannot touch anything.
	_player_layer = player.collision_layer
	_player_mask = player.collision_mask
	player.collision_layer = 0
	player.collision_mask = 0
	player.velocity = Vector3.ZERO
	# Park the (hidden) player at the car so streaming, the minimap
	# and missions keep following the car while driving.
	player.global_position = car.global_position
	# The walk touch buttons (JUMP/SPRINT/INTERACT + joystick) sit
	# in the same bottom-right corner as the drive panel's GAS
	# button — round 1 screenshots show GAS drawn on top of JUMP.
	# Hide them via the HUD's own API while driving (no hud.gd
	# edit), and restore them on exit.
	if hud != null:
		_touch_was_enabled = bool(hud.get("_touch_ui_enabled"))
		hud.set_touch_ui(false)
	player.visible = false
	player.controls_enabled = false
	if player.camera != null:
		player.camera.current = false
	car.input_throttle = 0.0
	car.input_brake = 0.0
	car.input_steer = 0.0
	car.set_gear("D")
	set_drive_input(0.0, 0.0, 0.0)
	car.set_driving(true)
	car.start_engine()
	car.set_camera("chase")
	_update_gear_button()
	_getin_button.visible = false
	_getin_label.visible = false
	_drive_panel.visible = true
	if hud != null:
		hud.show_toast("Driving " + String(car.data["name"]) + " — GAS to go, C camera, E to get out")
	print("CARS: entered ", car.car_id)

func exit_car() -> void:
	if active_car == null:
		return
	var car := active_car
	car.set_driving(false)
	set_drive_input(0.0, 0.0, 0.0)
	car.stop_engine()
	if player.camera != null:
		player.camera.current = true
	active_car = null
	driving = false
	# Restore the player's solidity BEFORE repositioning it, and
	# zero the fall velocity it built up while ghosted.
	player.velocity = Vector3.ZERO
	player.collision_layer = _player_layer
	player.collision_mask = _player_mask
	player.visible = true
	player.controls_enabled = true
	if hud != null:
		hud.set_touch_ui(_touch_was_enabled)
	# Step out on the car's right side, on the ground.
	var side: Vector3 = car.global_transform.basis.x * 2.8
	var p := car.global_position + side
	p.y = world.ground_height(p.x, p.z) + 1.0
	player.global_position = p
	player.yaw = car.rotation.y + PI # face the car's forward direction
	player.rotation.y = player.yaw
	_drive_panel.visible = false
	print("CARS: exited at ", p)

# ---------------- UI (own CanvasLayer) ----------------

func _mk_button(text: String, size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(1.0, 0.84, 0.3))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.12, 0.85)
	sb.border_color = Color(1, 0.84, 0.3, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(0.28, 0.22, 0.06, 0.9)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	return b

func _hold_button(text: String, size: Vector2, font_size: int) -> Button:
	return _mk_button(text, size, font_size)

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.name = "CarUI"
	_ui.layer = 6
	add_child(_ui)
	# GET IN (walk mode, near a car).
	_getin_button = _mk_button("🚗 GET IN", Vector2(200, 64), 22)
	_getin_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_getin_button.position = Vector2(-100, -150)
	_getin_button.visible = false
	_getin_button.pressed.connect(_on_getin_pressed)
	_ui.add_child(_getin_button)
	_getin_label = Label.new()
	_getin_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_getin_label.position = Vector2(-260, -195)
	_getin_label.custom_minimum_size = Vector2(520, 30)
	_getin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_getin_label.add_theme_font_size_override("font_size", 17)
	_getin_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	_getin_label.visible = false
	_ui.add_child(_getin_label)
	# Drive panel (hidden until driving).
	_drive_panel = Control.new()
	_drive_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drive_panel.visible = false
	_ui.add_child(_drive_panel)
	_speed_label = Label.new()
	_speed_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_speed_label.position = Vector2(-200, 64)
	_speed_label.custom_minimum_size = Vector2(400, 34)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.add_theme_font_size_override("font_size", 24)
	_speed_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.3))
	_speed_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_speed_label.add_theme_constant_override("shadow_offset_x", 1)
	_speed_label.add_theme_constant_override("shadow_offset_y", 1)
	_drive_panel.add_child(_speed_label)
	# Left: steering.
	var steer_l := _hold_button("◀ STEER", Vector2(120, 76), 17)
	steer_l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steer_l.position = Vector2(24, -110)
	steer_l.button_down.connect(func() -> void: _steer_left_held = true)
	steer_l.button_up.connect(func() -> void: _steer_left_held = false)
	_drive_panel.add_child(steer_l)
	var steer_r := _hold_button("STEER ▶", Vector2(120, 76), 17)
	steer_r.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steer_r.position = Vector2(156, -110)
	steer_r.button_down.connect(func() -> void: _steer_right_held = true)
	steer_r.button_up.connect(func() -> void: _steer_right_held = false)
	_drive_panel.add_child(steer_r)
	# Right: GAS / BRAKE / HORN.
	var gas := _hold_button("GAS", Vector2(120, 96), 20)
	gas.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gas.position = Vector2(-144, -220)
	gas.button_down.connect(func() -> void: _gas_held = true)
	gas.button_up.connect(func() -> void: _gas_held = false)
	_drive_panel.add_child(gas)
	var brake_b := _hold_button("BRAKE", Vector2(120, 76), 17)
	brake_b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	brake_b.position = Vector2(-276, -110)
	brake_b.button_down.connect(func() -> void: _brake_held = true)
	brake_b.button_up.connect(func() -> void: _brake_held = false)
	_drive_panel.add_child(brake_b)
	var horn_b := _hold_button("📯 HORN", Vector2(120, 56), 16)
	horn_b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	horn_b.position = Vector2(-276, -180)
	horn_b.button_down.connect(func() -> void: _horn_held = true)
	horn_b.button_up.connect(func() -> void: _horn_held = false)
	_drive_panel.add_child(horn_b)
	# Centre-right: GEAR / DOOR / CAMERA / EXIT.
	_gear_button = _mk_button("⚙ GEAR: D", Vector2(140, 52), 16)
	_gear_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_gear_button.position = Vector2(-470, -180)
	_gear_button.pressed.connect(_on_gear_pressed)
	_drive_panel.add_child(_gear_button)
	var door_b := _mk_button("🚪 DOOR", Vector2(120, 52), 16)
	door_b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	door_b.position = Vector2(-470, -110)
	door_b.pressed.connect(_on_door_pressed)
	_drive_panel.add_child(door_b)
	var cam_b := _mk_button("🎥 CAMERA", Vector2(130, 52), 16)
	cam_b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cam_b.position = Vector2(-620, -180)
	cam_b.pressed.connect(_on_camera_pressed)
	_drive_panel.add_child(cam_b)
	var exit_b := _mk_button("🚶 EXIT", Vector2(120, 52), 16)
	exit_b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	exit_b.position = Vector2(-620, -110)
	exit_b.pressed.connect(exit_car)
	_drive_panel.add_child(exit_b)

func _on_getin_pressed() -> void:
	if nearest_car != null:
		enter_car(nearest_car)

func _on_gear_pressed() -> void:
	if active_car != null:
		active_car.cycle_gear()
		_update_gear_button()

func _on_door_pressed() -> void:
	if active_car != null:
		active_car.toggle_doors()

func _on_camera_pressed() -> void:
	if active_car != null:
		active_car.cycle_camera()

func _update_gear_button() -> void:
	if _gear_button != null and active_car != null:
		_gear_button.text = "⚙ GEAR: %s" % active_car.gear

# Single writer for scripted/touch drive input (same pattern as the
# sim's main.set_drive_input): the test runner and the touch
# buttons both go through here so _process never clobbers them.
# _drive_input holds the TEST runner's values; _process merges the
# touch holds on top (max wins) and writes the result to the car.
var _drive_input := {"throttle": 0.0, "steer": 0.0, "brake": 0.0, "handbrake": false, "horn": false}

func set_drive_input(throttle: float, steer: float, brake: float, handbrake: bool = false, horn: bool = false) -> void:
	_drive_input["throttle"] = throttle
	_drive_input["steer"] = steer
	_drive_input["brake"] = brake
	_drive_input["handbrake"] = handbrake
	_drive_input["horn"] = horn
	if active_car != null:
		active_car.input_handbrake = handbrake
		active_car.input_horn = horn

func _process(_delta: float) -> void:
	if not _ready_done:
		return
	if driving and active_car != null:
		# Touch buttons merged with the test runner's scripted input
		# (max wins) and written to the car once per frame.
		var steer := 0.0
		if _steer_left_held:
			steer += 1.0
		if _steer_right_held:
			steer -= 1.0
		active_car.input_throttle = maxf(float(_drive_input["throttle"]), 1.0 if _gas_held else 0.0)
		active_car.input_brake = maxf(float(_drive_input["brake"]), 1.0 if _brake_held else 0.0)
		active_car.input_steer = clampf(steer + float(_drive_input["steer"]), -1.0, 1.0)
		active_car.input_handbrake = bool(_drive_input["handbrake"])
		active_car.input_horn = bool(_drive_input["horn"]) or _horn_held
		# Keep the hidden player (and the chunk streamer, which
		# follows the player and is gated on controls_enabled in
		# World._process) glued to the car while driving.
		player.global_position = active_car.global_position
		if world != null and world.streamer != null:
			world.streamer.update_streaming(active_car.linear_velocity)
		_speed_label.text = "%s  •  %.0f km/h  •  %s  •  %s" % [
			String(active_car.data["name"]), active_car.speed_kmh(),
			active_car.gear, active_car.camera_mode]
		return
	# Walk mode: nearest car for the GET IN button.
	nearest_car = null
	if player != null:
		var best := NEAR_DIST
		for cid in cars:
			var car: DriveCar = cars[cid]
			var d := player.global_position.distance_to(car.global_position)
			if d < best:
				best = d
				nearest_car = car
	var show := nearest_car != null
	_getin_button.visible = show
	_getin_label.visible = show
	if show:
		_getin_label.text = "%s — %.0f km/h top speed — press E or GET IN" % [
			String(nearest_car.data["name"]), float(nearest_car.data["top_speed"]) * 3.6]

func _unhandled_input(event: InputEvent) -> void:
	if not _ready_done or main == null:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.keycode:
			KEY_E:
				if driving:
					exit_car()
				elif nearest_car != null:
					enter_car(nearest_car)
			KEY_C:
				if driving and active_car != null:
					active_car.cycle_camera()
			KEY_F:
				# While driving the player's own F (flashlight) is
				# disabled with its controls, so F is the door key.
				if driving and active_car != null:
					active_car.toggle_doors()
			KEY_G:
				if driving and active_car != null:
					active_car.cycle_gear()
					_update_gear_button()
			KEY_ESCAPE:
				if driving:
					exit_car()
