class_name DriveCar
extends VehicleBody3D

# Drivable car: VehicleBody3D + imported GLB visual + procedural doors,
# steering wheel, 4 cameras, per-car engine/horn sounds.
# Scripted input (for tests) via input_* vars + use_scripted_input.

const START_SOUND := "res://assets/sounds/start.ogg"

var data: Dictionary = {}
var car_id := ""
var visual: Node3D = null
var wheels_phys: Dictionary = {}
var spin_pivots: Dictionary = {}
var steer_pivots: Dictionary = {}
var spin_angle := 0.0
var steer_angle := 0.0
var doors_open := false
var door_angle := 0.0
var door_hinges: Array[Node3D] = []
var steer_wheel_spin: Node3D = null
var cameras: Dictionary = {}
var camera_mode := "chase"
# v1.0.0 FINAL (Worker 6): GLB glass meshes, hidden while the
# interior camera is active — see _collect_glass_nodes / set_camera.
var window_nodes: Array[Node] = []
var engine_player: AudioStreamPlayer3D = null
var horn_player: AudioStreamPlayer3D = null
var start_player: AudioStreamPlayer3D = null
var horn_was_held := false
var engine_started := false

# Scripted / touch input (0..1, steer -1..1)
var use_scripted_input := false
var input_throttle := 0.0
var input_reverse := 0.0
var input_steer := 0.0
var input_brake := 0.0
var input_handbrake := false
var input_horn := false
var gear := "D"

# v0.9.0 Update 4 (open world): `driving` is set ONLY by
# CarManager while the player is inside this car. Parked cars must
# ignore ALL input — the sim's drive_car read WASD unconditionally,
# so walking with W would have driven every parked car away. While
# parked the car holds its brakes and takes no engine force.
var driving := false

func set_driving(v: bool) -> void:
	driving = v
	if not driving:
		input_throttle = 0.0
		input_reverse = 0.0
		input_steer = 0.0
		input_brake = 0.0
		input_handbrake = false
		input_horn = false

func set_gear(g: String) -> void:
	if g in ["D", "R", "N"]:
		gear = g

func cycle_gear() -> void:
	gear = {"D": "R", "R": "N", "N": "D"}[gear]

static func build_car(car_data: Dictionary) -> DriveCar:
	var car := DriveCar.new()
	car.data = car_data
	car.car_id = car_data["id"]
	car.mass = car_data["mass"]
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	# v0.9.0 U4 (open world): the CoM sits at the AXLE MIDPOINT,
	# not at the body centre. The sim used (0, 0.25, 0) for every
	# car, which is fine when the axles are symmetric around the
	# origin (goblin/roma/porsche: front load 51-52%) — but the
	# Jeep's flipped wheels put its axles at +1.91 / -0.26, so
	# z=0 left 12% of the weight on the front wheels and 88% on
	# the rear: no front grip, so on the bridge ramp (upslope +
	# full throttle unloads the front further) the Jeep drifted
	# and yawed off the deck in 2 of 3 full-test runs (trace:
	# yaw -1.57 -> -2.72, steer 0.00, fell in the river at
	# x=-1705). Axle midpoint: goblin -0.06, roma -0.04,
	# porsche -0.07 (unchanged in practice), jeep +0.83 (50/50).
	var _fz: float = car_data["wheels"]["FL"].z
	var _rz: float = car_data["wheels"]["BL"].z
	car.center_of_mass = Vector3(0, 0.25, (_fz + _rz) * 0.5)
	car.linear_damp = 0.05
	car.angular_damp = 0.4
	# Collision box
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = car_data["collision_size"]
	col.shape = box
	col.position = car_data["collision_center"]
	car.add_child(col)
	# Physics wheels: node position is the TOP of the suspension — the
	# wheel hangs wheel_rest_length (0.30) below it at rest, exactly
	# like the proven Go Dot Game Tasman setup. So the node sits
	# 0.30 above the measured wheel-centre height.
	for key in ["FL", "FR", "BL", "BR"]:
		var w := VehicleWheel3D.new()
		w.position = car_data["wheels"][key] + Vector3(0, 0.30, 0)
		w.wheel_radius = car_data["wheel_radius"]
		w.wheel_rest_length = 0.30
		w.suspension_travel = 0.35
		# Proven Go Dot values (Jolt vehicle): soft stiffness, strong max force.
		w.suspension_stiffness = 200.0
		w.suspension_max_force = 22000.0
		w.damping_compression = 2.5
		w.damping_relaxation = 3.5
		w.wheel_friction_slip = 3.0 if car_data["id"] == "jeep" else 2.2
		w.wheel_roll_influence = 0.08
		w.use_as_steering = key == "FL" or key == "FR"
		w.use_as_traction = true if car_data["id"] == "jeep" else (key == "BL" or key == "BR")
		car.add_child(w)
		car.wheels_phys[key] = w
	# Visual GLB
	var ps: PackedScene = load(car_data["glb"])
	if ps == null:
		# v1.0.0 Update 2 Part B: a missing/broken GLB must not kill
		# the whole car spawn (the E2E run showed one failed load
		# aborting _spawn_cars, so ALL FOUR cars vanished). The
		# caller skips this car and the others still spawn.
		push_error("DRIVECAR: GLB failed to load: " + String(car_data["glb"]))
		return null
	car.visual = ps.instantiate() as Node3D
	car.visual.rotation.y = car_data["visual_yaw"]
	car.add_child(car.visual)
	for hide_name in car_data["hide_nodes"]:
		var n := car.visual.find_child(hide_name, true, false)
		if n != null:
			n.visible = false
	# v1.0.0 FINAL (Worker 6): collect the GLB's glass meshes.
	# Porsche "Body_Windows_0" and Roma "Roma_Window_0" use an
	# OPAQUE BLACK material (baseColor [0,0,0,1], no alphaMode) —
	# from the interior camera they are a black wall, which is why
	# the windshield read as black. Goblin "car_glass" is BLEND
	# (real see-through glass); hiding it in interior view is
	# harmless. set_camera() hides these while the interior camera
	# is active and restores them for chase/hood/orbit.
	_collect_glass_nodes(car.visual, car.window_nodes)
	# Visual wheel pivots
	if car_data["wheels_separate"]:
		for key in ["FL", "FR", "BL", "BR"]:
			var pivot := car._find_wheel_node(car_data["wheel_pivot_names"][key], car_data["wheels"][key])
			if pivot != null:
				car.spin_pivots[key] = pivot
		for key in ["FL", "FR"]:
			var spivot := car._find_wheel_node(car_data["steer_pivot_names"][key], car_data["wheels"][key])
			if spivot != null:
				car.steer_pivots[key] = spivot
	else:
		car._build_procedural_wheels()
	# Doors (hinged panels), steering wheel, cameras, sounds
	car._build_doors()
	car._build_steering_wheel()
	car._build_cameras()
	car._build_sounds()
	return car

func _find_wheel_node(node_name: String, expected_pos: Vector3) -> Node3D:
	var found: Array[Node] = []
	_collect_named(visual, node_name, found)
	if found.is_empty():
		return null
	# Pick the match closest to the expected wheel position in VISUAL
	# space (position relative to the visual root, accumulated through
	# the whole parent chain — local .position alone is wrong for
	# deeply nested bones). For yaw PI, expected pos must be flipped.
	var want := expected_pos
	if absf(data["visual_yaw"] - PI) < 0.01:
		want = Vector3(-expected_pos.x, expected_pos.y, -expected_pos.z)
	var best: Node3D = null
	var best_d := 1e9
	for n in found:
		if n is Node3D:
			var rel := _relative_pos(n as Node3D, visual)
			var d := rel.distance_to(want)
			if d < best_d:
				best_d = d
				best = n
	return best

func _relative_pos(node: Node3D, root_node: Node3D) -> Vector3:
	var t := node.transform
	var p := node.get_parent() as Node3D
	while p != null and p != root_node:
		t = p.transform * t
		p = p.get_parent() as Node3D
	return t.origin

func _collect_named(n: Node, node_name: String, out: Array[Node]) -> void:
	if n.name == node_name:
		out.append(n)
	for c in n.get_children():
		_collect_named(c, node_name, out)

# v1.0.0 FINAL (Worker 6): glass meshes by name substring — the
# GLBs name them differently per car (Porsche "Body_Windows_0",
# Roma "Roma_Window_0", Goblin "car_glass"), so exact matching
# cannot work. Only MeshInstance3D nodes are collected (hiding a
# parent group would hide body parts with it). Static: called from
# static build_car().
static func _collect_glass_nodes(n: Node, out: Array[Node]) -> void:
	var lname := String(n.name).to_lower()
	if n is MeshInstance3D and ("indow" in lname or "glass" in lname):
		out.append(n)
	for c in n.get_children():
		_collect_glass_nodes(c, out)

func _build_procedural_wheels() -> void:
	var r: float = data["wheel_radius"]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.08, 0.08, 0.09)
	tire_mat.roughness = 0.95
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.75, 0.75, 0.78)
	rim_mat.metallic = 0.8
	rim_mat.roughness = 0.35
	var spoke_mat := StandardMaterial3D.new()
	spoke_mat.albedo_color = Color(0.9, 0.2, 0.15)
	for key in ["FL", "FR", "BL", "BR"]:
		var pos: Vector3 = data["wheels"][key]
		var steer_pivot := Node3D.new()
		steer_pivot.name = "proc_steer_" + key
		steer_pivot.position = pos
		add_child(steer_pivot)
		var spin := Node3D.new()
		spin.name = "proc_spin_" + key
		steer_pivot.add_child(spin)
		var tire := MeshInstance3D.new()
		var tc := CylinderMesh.new()
		tc.top_radius = r
		tc.bottom_radius = r
		tc.height = 0.30
		tc.radial_segments = 24
		tire.mesh = tc
		tire.material_override = tire_mat
		tire.rotation.z = PI / 2.0
		spin.add_child(tire)
		var rim := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = r * 0.6
		rc.bottom_radius = r * 0.6
		rc.height = 0.32
		rc.radial_segments = 18
		rim.mesh = rc
		rim.material_override = rim_mat
		rim.rotation.z = PI / 2.0
		spin.add_child(rim)
		# Red "+" mark on the outer face so rotation is visible.
		var outer_x := 0.17 if pos.x > 0 else -0.17
		for rot_z in [0.0, PI / 2.0]:
			var spoke := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.02, r * 0.9, 0.10)
			spoke.mesh = bm
			spoke.material_override = spoke_mat
			spoke.position = Vector3(outer_x, 0, 0)
			spoke.rotation.x = rot_z
			spin.add_child(spoke)
		spin_pivots[key] = spin
		if key == "FL" or key == "FR":
			steer_pivots[key] = steer_pivot

func _build_doors() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = data.get("door_color", Color(0.12, 0.12, 0.14))
	mat.metallic = 0.5
	mat.roughness = 0.35
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.5, 0.65, 0.75, 0.6)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "door_hinge_L" if side < 0 else "door_hinge_R"
		hinge.position = Vector3(data["door_x"] * side, data["door_y"], data["door_z"] + 0.475)
		add_child(hinge)
		var panel := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.78, 0.95)
		panel.mesh = bm
		panel.material_override = mat
		panel.position = Vector3(0, 0, -0.475)
		hinge.add_child(panel)
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.05, 0.35, 0.7)
		win.mesh = wm
		win.material_override = glass_mat
		win.position = Vector3(0, 0.30, -0.45)
		hinge.add_child(win)
		door_hinges.append(hinge)

func _build_steering_wheel() -> void:
	var pivot := Node3D.new()
	pivot.name = "steer_wheel_pivot"
	pivot.position = data["wheel_pos"]
	pivot.rotation.x = -0.45
	add_child(pivot)
	var spin := Node3D.new()
	spin.name = "steer_wheel_spin"
	pivot.add_child(spin)
	steer_wheel_spin = spin
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.1, 0.1, 0.11)
	dark.roughness = 0.8
	# v0.9.0 U4 (open world): torus shrunk 0.40 -> 0.34 m across and
	# the wheel moved +0.20 m forward in car_data — at the sim's
	# 0.25 m the wheel filled ~77 deg of the interior camera and
	# the road was a slit; now ~41 deg, road visible through it.
	# v1.0.0 FINAL (Worker 6): shrunk again 0.34 -> 0.24 m across.
	# The fixed interior shot (v100_final_porsche_interior_fixed)
	# proved the windshield/roof fix, but the wheel STILL filled
	# the centre ~35% of the frame — at 0.55 m from the camera a
	# 0.34 m wheel is ~34 deg wide. 0.24 m is ~25 deg: a real
	# cockpit wheel, not a wall. Spokes shortened to match.
	var torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.07
	tm.outer_radius = 0.12
	tm.rings = 24
	tm.ring_segments = 10
	torus.mesh = tm
	torus.material_override = dark
	torus.rotation.x = PI / 2.0
	spin.add_child(torus)
	for ang in [0.0, PI / 2.0]:
		var spoke := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.03, 0.04)
		spoke.mesh = bm
		spoke.material_override = dark
		spoke.rotation.z = ang
		spin.add_child(spoke)
	var column := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = 0.35
	column.mesh = cm
	column.material_override = dark
	column.rotation.x = PI / 2.0 - 0.45
	column.position = Vector3(0, -0.05, 0.18)
	pivot.add_child(column)
	# Dashboard panel so the interior view reads as a cockpit.
	var dash := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(data["door_x"] * 2.0 - 0.15, 0.14, 0.5)
	dash.mesh = dm
	dash.material_override = dark
	dash.position = Vector3(0, data["wheel_pos"].y - 0.02, data["wheel_pos"].z + 0.45)
	add_child(dash)

func _build_cameras() -> void:
	var chase := Camera3D.new()
	chase.name = "cam_chase"
	chase.position = data["cam_chase"]
	add_child(chase)
	chase.look_at_from_position(chase.position, Vector3(0, 1.0, 0), Vector3.UP)
	var hood := Camera3D.new()
	hood.name = "cam_hood"
	hood.position = data["cam_hood"]
	hood.rotation = Vector3(-0.06, PI, 0)
	add_child(hood)
	var interior := Camera3D.new()
	interior.name = "cam_interior"
	interior.position = data["cam_interior"]
	# v1.0.0 Final (cinematic, W3): the Porsche interior shot had
	# the roof/headliner filling the top ~40% of the frame and NO
	# road visible, with a giant black steering wheel in the middle.
	# Pitch DOWN (rotation.x +0.05: with yaw PI this looks ~3 deg
	# down — the old -0.03 tilted the view UP) so the road sits in
	# the frame above the dash, and a narrower FOV (62 vs the 75
	# default) crops the roof edge. The camera itself also moved
	# back + up in car_data.gd (Porsche: z -0.18 -> -0.30, y 1.18
	# -> 1.24) so the wheel shrinks in the frame.
	# v1.0.0 FINAL (Worker 6): W3's move made it WORSE (roof ~55%,
	# windshield black — the camera at y 1.24 sat above the
	# roofline, and the GLB glass is opaque black). Camera moved
	# back down + forward in car_data.gd (Porsche y 1.10,
	# z -0.20), pitch down doubled to 0.10, and set_camera() hides
	# the glass meshes in interior view so the world shows through
	# the windshield opening.
	interior.rotation = Vector3(0.10, PI, 0)
	interior.fov = 62.0
	add_child(interior)
	# Interior fill light (v1.0.0 Final, W3): the GLB roof + dash +
	# wheel render near-black from the inside (no sun reaches the
	# cabin), so the interior read as a black cave. One small warm
	# omni (range 3 m, no shadows) lifts the cabin to readable dark
	# grey. Cheap: 1 light per car, 4 cars.
	var cabin_light := OmniLight3D.new()
	cabin_light.name = "InteriorLight"
	cabin_light.position = Vector3(0, 1.35, 0.1)
	cabin_light.light_color = Color(1.0, 0.9, 0.75)
	cabin_light.light_energy = 0.7
	cabin_light.omni_range = 3.0
	cabin_light.shadow_enabled = false
	add_child(cabin_light)
	var orbit_pivot := Node3D.new()
	orbit_pivot.name = "orbit_pivot"
	orbit_pivot.position = Vector3(0, 1.2, 0)
	add_child(orbit_pivot)
	var orbit := Camera3D.new()
	orbit.name = "cam_orbit"
	orbit.position = Vector3(0, 1.8, 7.5)
	orbit_pivot.add_child(orbit)
	orbit.look_at_from_position(orbit.position, Vector3(0, 1.0, 0), Vector3.UP)
	cameras = {"chase": chase, "hood": hood, "interior": interior, "orbit": orbit}
	cameras["orbit_pivot"] = orbit_pivot

func _build_sounds() -> void:
	engine_player = AudioStreamPlayer3D.new()
	engine_player.name = "engine"
	var es: AudioStreamOggVorbis = load(data["engine_sound"])
	es = es.duplicate() as AudioStreamOggVorbis
	es.loop = true
	engine_player.stream = es
	engine_player.volume_db = -20.0
	engine_player.unit_size = 12.0
	add_child(engine_player)
	horn_player = AudioStreamPlayer3D.new()
	horn_player.name = "horn"
	var hs: AudioStreamOggVorbis = load(data["horn_sound"])
	hs = hs.duplicate() as AudioStreamOggVorbis
	hs.loop = true
	horn_player.stream = hs
	horn_player.volume_db = -6.0
	horn_player.pitch_scale = data["horn_pitch"]
	horn_player.unit_size = 15.0
	add_child(horn_player)
	start_player = AudioStreamPlayer3D.new()
	start_player.name = "start"
	start_player.stream = load(START_SOUND)
	start_player.volume_db = -8.0
	start_player.unit_size = 12.0
	add_child(start_player)

func start_engine() -> void:
	if engine_started:
		return
	engine_started = true
	if not engine_player.playing:
		engine_player.play()
	start_player.play()

func stop_engine() -> void:
	engine_started = false
	engine_player.stop()
	horn_player.stop()

func set_camera(mode: String) -> void:
	if not cameras.has(mode):
		return
	camera_mode = mode
	for key in ["chase", "hood", "interior", "orbit"]:
		(cameras[key] as Camera3D).current = (key == mode)
	# v1.0.0 FINAL (Worker 6): in interior view the GLB glass is a
	# black wall (opaque-black Windows material) — hide it so the
	# world shows through the windshield/side openings. Restore it
	# for every other camera so the car still reads as glazed from
	# outside (chase/hood/orbit shots).
	for wn in window_nodes:
		if wn is Node3D:
			(wn as Node3D).visible = mode != "interior"

func cycle_camera() -> void:
	var order := ["chase", "hood", "interior", "orbit"]
	var i := order.find(camera_mode)
	set_camera(order[(i + 1) % order.size()])

func toggle_doors() -> void:
	doors_open = not doors_open

func get_door_angle() -> float:
	return door_angle

func speed_ms() -> float:
	return linear_velocity.length()

func speed_kmh() -> float:
	return speed_ms() * 3.6

func forward_speed() -> float:
	# Signed speed along the car's forward (+Z: positive engine_force
	# drives the vehicle toward +Z — verified empirically 2026-12-10).
	return global_transform.basis.z.dot(linear_velocity)

func _physics_process(delta: float) -> void:
	# v0.9.0 U4: parked cars take no input at all (see `driving`
	# above) — hold the brakes so a car parked on a slope stays put.
	if not driving:
		engine_force = 0.0
		brake = 8000.0
		steering = 0.0
		if horn_player != null and horn_player.playing:
			horn_player.stop()
		horn_was_held = false
		return
	# Keyboard input combined with scripted/touch input (max wins).
	var throttle := 0.0
	var rev := 0.0
	var steer := 0.0
	var brake_input := 0.0
	var handbrake := false
	var horn := false
	throttle = 1.0 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) else 0.0
	brake_input = 1.0 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) else 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		steer += 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		steer -= 1.0
	handbrake = Input.is_physical_key_pressed(KEY_SPACE)
	horn = Input.is_physical_key_pressed(KEY_H)
	throttle = maxf(throttle, input_throttle)
	rev = maxf(rev, input_reverse)
	brake_input = maxf(brake_input, input_brake)
	if input_steer != 0.0:
		steer = input_steer
	handbrake = handbrake or input_handbrake
	horn = horn or input_horn
	# Brake ONLY brakes — reverse happens only in R gear (no creep bug).
	var fwd := forward_speed()
	# Steering: smooth, less at high speed.
	var target_steer: float = steer * float(data["max_steer"]) / (1.0 + absf(fwd) * 0.022)
	steer_angle = move_toward(steer_angle, target_steer, delta * 2.5)
	# Engine / brake / steering via the VehicleBody3D-level API
	# (proven by the Go Dot Game Tasman): engine_force tapers with
	# speed, brake is per-wheel, steering goes to the front wheels.
	# Gear D = forward, R = reverse (throttle drives backward),
	# N = no engine. Brake never reverses.
	var top: float = data["top_speed"]
	var maxf: float = data["engine_force"]
	if gear == "N":
		engine_force = 0.0
	elif gear == "R":
		if throttle > 0.0 and fwd > -8.0:
			engine_force = -throttle * data["reverse_force"] * (1.0 - 0.55 * (absf(fwd) / 8.0))
		else:
			engine_force = 0.0
	elif throttle > 0.0 and fwd < top:
		engine_force = throttle * maxf * (1.0 - 0.55 * (absf(fwd) / top))
	else:
		engine_force = 0.0
	if handbrake:
		# Handbrake: light all-wheel brake + engine cut (rear locks, slide).
		brake = 3500.0
		engine_force = 0.0
	elif brake_input > 0.0:
		brake = brake_input * data["brake_force"]
	else:
		brake = 0.0
	steering = steer_angle
	# Visual wheels: spin + steer.
	var dist := fwd * delta
	spin_angle += data["spin_sign"] * dist / data["wheel_radius"]
	for key in spin_pivots:
		var p: Node3D = spin_pivots[key]
		if data["steer_axis"] == "z":
			p.rotation = Vector3(spin_angle, 0, 0)
		else:
			p.rotation.x = spin_angle
	for key in steer_pivots:
		var sp: Node3D = steer_pivots[key]
		if data["steer_axis"] == "z":
			sp.rotation.z = steer_angle
		else:
			sp.rotation.y = steer_angle
	if steer_wheel_spin != null:
		steer_wheel_spin.rotation.z = steer_angle * 1.6
	# Doors animate.
	var target_door := 1.15 if doors_open else 0.0
	door_angle = move_toward(door_angle, target_door, delta * 2.0)
	for i in door_hinges.size():
		var h: Node3D = door_hinges[i]
		h.rotation.y = door_angle if i == 0 else -door_angle
	# Orbit camera slowly rotates.
	if camera_mode == "orbit":
		(cameras["orbit_pivot"] as Node3D).rotation.y += delta * 0.25
	# Engine sound: pitch + volume rise with speed.
	if engine_started and engine_player.playing:
		var ratio := clampf(absf(fwd) / top, 0.0, 1.0)
		engine_player.pitch_scale = 0.75 + ratio * 1.1 + throttle * 0.15
		engine_player.volume_db = -20.0 + ratio * 12.0 + throttle * 4.0
	# Horn: loops while held.
	if horn and not horn_was_held:
		if not horn_player.playing:
			horn_player.play()
	elif not horn and horn_was_held:
		horn_player.stop()
	horn_was_held = horn
