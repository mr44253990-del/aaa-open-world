class_name CarData
extends RefCounted

# Per-car measured data (Godot space, front = -Z after visual yaw).
# Wheel positions measured from the imported GLBs (see tests/inspect_log.txt).
# Front direction verified from headlight/rear-light meshes (Roma, Porsche);
# Goblin front from FL/FR bone names; Jeep front assumed +Z pre-rotation,
# MUST be confirmed visually (grille/headlights) — see TEST_REPORT_CARS.md.

const CARS := [
	{
		"id": "goblin",
		"name": "V12 Goblin",
		"sub": "Fictional supercar",
		"author": "ollitei",
		"licence": "CC Attribution",
		"glb": "res://assets/cars/goblin_fixed.glb",
		"glb_note": "Root matrix scale fixed 0.0247 -> 1.0 (original imported 25 cm long). Original kept as goblin.glb.",
		"visual_yaw": PI,
		"wheels": {
			"FL": Vector3(-0.83, 0.37, 1.31),
			"FR": Vector3(0.83, 0.37, 1.31),
			"BL": Vector3(-0.94, 0.39, -1.43),
			"BR": Vector3(0.94, 0.39, -1.43),
		},
		"wheel_radius": 0.37,
		"wheels_separate": true,
		"wheel_pivot_names": {"FL": "bone_rotation_FL", "FR": "bone_rotation_FR", "BL": "bone_rotation_BL", "BR": "bone_rotation_BR"},
		"steer_pivot_names": {"FL": "bone_suspension_FL", "FR": "bone_suspension_FR"},
		"steer_axis": "z",
		"spin_sign": -1.0,
		"doors_separate": false,
		"steering_separate": false,
		"hide_nodes": ["car_shadow"],
		"mass": 1400.0,
		"top_speed": 62.0,
		"engine_force": 16000.0,
		"reverse_force": 9000.0,
		"brake_force": 6000.0,
		"max_steer": 0.50,
		"collision_center": Vector3(0, 0.60, 0),
		"collision_size": Vector3(1.9, 1.0, 4.4),
		"door_x": 1.10, "door_y": 0.72, "door_z": 0.15,
		"door_color": Color(0.05, 0.08, 0.16),
		"wheel_pos": Vector3(-0.42, 1.00, 0.35),
		"cam_hood": Vector3(0, 1.18, 1.30),
		"cam_interior": Vector3(-0.42, 1.10, -0.10),
		"cam_chase": Vector3(0, 3.0, -8.5),
		"engine_sound": "res://assets/sounds/engine_goblin.ogg",
		"horn_sound": "res://assets/sounds/horn_classic.ogg",
		"horn_pitch": 1.0,
	},
	{
		"id": "roma",
		"name": "Ferrari Roma",
		"sub": "Low-poly supercar",
		"author": "kulonee",
		"licence": "CC Attribution",
		"glb": "res://assets/cars/roma.glb",
		"glb_note": "Clean import. Wheels are FR/FL/BR/BL pivot groups at the wheel centres.",
		"visual_yaw": 0.0,
		"wheels": {
			"FL": Vector3(-0.98, 0.33, 1.31),
			"FR": Vector3(0.98, 0.33, 1.31),
			"BL": Vector3(-0.98, 0.35, -1.38),
			"BR": Vector3(0.98, 0.35, -1.38),
		},
		"wheel_radius": 0.35,
		"wheels_separate": true,
		"wheel_pivot_names": {"FL": "FL", "FR": "FR", "BL": "BL", "BR": "BR"},
		"steer_pivot_names": {"FL": "FL", "FR": "FR"},
		"steer_axis": "y",
		"spin_sign": 1.0,
		"doors_separate": false,
		"steering_separate": false,
		"hide_nodes": [],
		"mass": 1500.0,
		"top_speed": 55.0,
		"engine_force": 15000.0,
		"reverse_force": 9000.0,
		"brake_force": 6000.0,
		"max_steer": 0.50,
		"collision_center": Vector3(0, 0.60, 0),
		"collision_size": Vector3(1.9, 1.0, 4.3),
		"door_x": 1.00, "door_y": 0.68, "door_z": 0.10,
		"door_color": Color(0.12, 0.62, 0.92),
		"wheel_pos": Vector3(-0.42, 0.95, 0.30),
		"cam_hood": Vector3(0, 1.10, 1.40),
		# v0.9.0 U4 round 4: y 1.05 -> 1.10 (see the wheel through
		# more windscreen, less roof in the top of the frame).
		"cam_interior": Vector3(-0.42, 1.10, -0.15),
		"cam_chase": Vector3(0, 3.0, -8.5),
		"engine_sound": "res://assets/sounds/engine_roma.ogg",
		"horn_sound": "res://assets/sounds/horn_double.ogg",
		"horn_pitch": 1.0,
	},
	{
		"id": "porsche",
		"name": "Porsche 911",
		"sub": "Low-poly sports car",
		"author": "kulonee",
		"licence": "Free Standard + NoAI tag (no AI-training use; in-game use fine)",
		"glb": "res://assets/cars/porsche.glb",
		"glb_note": "Wheels MERGED into one Tire mesh + one Rims mesh — cannot spin separately. Procedural wheels fitted; original Tire/Rims meshes hidden.",
		"visual_yaw": 0.0,
		"wheels": {
			"FL": Vector3(-0.92, 0.43, 1.41),
			"FR": Vector3(0.92, 0.43, 1.41),
			"BL": Vector3(-0.92, 0.43, -1.55),
			"BR": Vector3(0.92, 0.43, -1.55),
		},
		"wheel_radius": 0.44,
		"wheels_separate": false,
		"wheel_pivot_names": {},
		"steer_pivot_names": {},
		"steer_axis": "y",
		"spin_sign": 1.0,
		"doors_separate": false,
		"steering_separate": false,
		"hide_nodes": ["Tire", "Rims"],
		"mass": 1550.0,
		"top_speed": 52.0,
		"engine_force": 14500.0,
		"reverse_force": 9000.0,
		"brake_force": 6000.0,
		"max_steer": 0.50,
		"collision_center": Vector3(0, 0.65, 0),
		"collision_size": Vector3(2.0, 1.1, 5.1),
		"door_x": 1.07, "door_y": 0.75, "door_z": 0.15,
		"door_color": Color(0.08, 0.68, 0.72),
		"wheel_pos": Vector3(-0.42, 1.05, 0.35),
		"cam_hood": Vector3(0, 1.20, 1.50),
		# v0.9.0 U4 round 4: y 1.12 -> 1.18, z -0.10 -> -0.18.
		# The Porsche's interior shot had the wheel + dash filling
		# the frame and the road a slit; further back + higher
		# shrinks the wheel and shows more road.
		# v1.0.0 Final (cinematic, W3): y 1.18 -> 1.24, z -0.18 ->
		# -0.30. The v0.9.0 final interior shot STILL had the roof
		# filling the top ~40% and no road at all (black frame above
		# the dash) — further back + higher, with the pitch-down +
		# narrower FOV in drive_car.gd _build_cameras.
		# v1.0.0 FINAL (Worker 6): that move made it WORSE —
		# u4_porsche_interior.png: roof ~55%, windshield BLACK,
		# giant black wheel. y 1.24 is ABOVE the roofline (collision
		# top ~1.2), so the camera sat in/behind the roof mesh, and
		# the "windshield" it saw was the GLB's opaque-black Windows
		# material (baseColor [0,0,0,1], no alpha) — a black wall,
		# not glass. Reverted to LOWER + slightly forward
		# (y 1.10, z -0.20: inside the cabin, below the roof, eye
		# level with the wheel centre) and drive_car.gd now HIDES
		# the glass meshes while the interior camera is active, so
		# the road/sky show through the windshield opening.
		"cam_interior": Vector3(-0.42, 1.10, -0.20),
		"cam_chase": Vector3(0, 3.0, -8.5),
		"engine_sound": "res://assets/sounds/engine_porsche.ogg",
		"horn_sound": "res://assets/sounds/horn_single.ogg",
		"horn_pitch": 1.0,
	},
	{
		"id": "jeep",
		"name": "Off-Road Jeep",
		"sub": "Low-poly 4x4",
		"author": "AqibGulzar_41",
		"licence": "CC Attribution",
		"glb": "res://assets/cars/jeep.glb",
		"glb_note": "Clean import (cm model, 0.01 root scale). Wheels are 'wheel Low' groups at the wheel centres. VERIFIED from screenshots: spare tyre is on the +Z end, so the FRONT is at -Z — visual_yaw PI flips it to face +Z. Pivot mapping re-derived from that.",
		"visual_yaw": PI,
		"wheels": {
			"FL": Vector3(1.00, 0.50, 1.91),
			"FR": Vector3(-1.00, 0.50, 1.91),
			"BL": Vector3(1.00, 0.50, -0.26),
			"BR": Vector3(-1.00, 0.50, -0.26),
		},
		"wheel_radius": 0.50,
		"wheels_separate": true,
		"wheel_pivot_names": {"FL": "wheel Low.002", "FR": "wheel Low.003", "BL": "wheel Low", "BR": "wheel Low.001"},
		"steer_pivot_names": {"FL": "wheel Low.002", "FR": "wheel Low.003"},
		"steer_axis": "y",
		"spin_sign": -1.0,
		"doors_separate": false,
		"steering_separate": false,
		"hide_nodes": [],
		"mass": 2000.0,
		"top_speed": 36.0,
		"engine_force": 13000.0,
		"reverse_force": 8000.0,
		"brake_force": 6000.0,
		"max_steer": 0.60,
		"collision_center": Vector3(0, 0.90, 0),
		"collision_size": Vector3(2.1, 1.4, 3.4),
		"door_x": 1.15, "door_y": 0.95, "door_z": 0.20,
		"door_color": Color(0.72, 0.10, 0.10),
		"wheel_pos": Vector3(-0.45, 1.30, 0.20),
		"cam_hood": Vector3(0, 1.55, 1.20),
		# v0.9.0 U4 round 4: y 1.38 -> 1.44, z -0.25 -> -0.30.
		# The Jeep's interior shot had a giant wheel + the tan
		# seat filling the frame and the road a slit at the top;
		# further back + higher shrinks the wheel and clears the seat.
		"cam_interior": Vector3(-0.45, 1.44, -0.30),
		"cam_chase": Vector3(0, 3.5, -9.5),
		"engine_sound": "res://assets/sounds/engine_jeep.ogg",
		"horn_sound": "res://assets/sounds/horn_double.ogg",
		"horn_pitch": 0.7,
	},
]

static func get_car(car_id: String) -> Dictionary:
	for c in CARS:
		if c["id"] == car_id:
			return c
	return {}
