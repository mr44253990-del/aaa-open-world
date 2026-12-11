# RAKIB OPEN WORLD — first-person controller (CharacterBody3D, Jolt physics)
# Walk 6 m/s, sprint 10 m/s, jump, gravity, head-bob, stamina.
# Movement input comes from keyboard (Input actions) OR the touch joystick
# (TouchControls.move_vector). Look comes from mouse (PC) or touch drag.
class_name Player
extends CharacterBody3D

signal footsteps(step_count: int)

const WALK_SPEED := 6.0
const SPRINT_SPEED := 10.0
const ACCEL := 14.0
const JUMP_VELOCITY := 7.5
const GRAVITY := 24.0
const MOUSE_SENS := 0.0024
const TOUCH_SENS := 0.0042
const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 22.0
const STAMINA_REGEN := 14.0

var yaw: float = 0.0
var pitch: float = 0.0
var stamina: float = STAMINA_MAX
var health: float = 100.0
var speed_now: float = 0.0
var sprinting: bool = false
var controls_enabled: bool = false

var touch_move := Vector2.ZERO # set by TouchControls (x = strafe, y = forward)
var touch_sprint: bool = false

# v0.9.0 Update 2 — FLASHLIGHT: a real SpotLight3D cone from the
# player's head, for the dark night. Toggle with F (keyboard) or
# toggle_flashlight() (a touch button can call it — touch_controls.gd
# is owned by another worker, so the API is ready and unwired here).
# Stalkers flee from it (see npcs.gd _update_stalkers).
var flashlight_on: bool = false
var _flashlight: SpotLight3D = null
# v1.0.0 Final (cinematic, W3): VISIBLE BEAM — the SpotLight pool
# on the ground was proven, but no shaft was ever visible in the
# night shots (pool-not-beam). Two nested additive cones, children
# of the lamp so they inherit its aim: a wide faint outer cone +
# a narrower brighter core. Unshaded, double-sided, no depth write.
# Gated by quality (world._apply_cinematic_fx): Med+ only; Low
# keeps the pool and hides the beam.
var flashlight_beam_enabled: bool = true
var _flash_beam: Node3D = null

var _bob_phase: float = 0.0
var _bob_amp: float = 0.0
var _step_count: int = 0
var _step_accum: float = 0.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D

func _ready() -> void:
	# Capsule is defined in the scene; make sure the body collides with terrain.
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)
	# Flashlight: warm cone, 45 m range, no shadows (cheap on Low).
	# v0.9.0 Update 4 Part A: the old cone (energy 3.0, 35 deg,
	# aimed level) toggled fine (energy 0->3 proven) but NO pool
	# or beam was visible in the Update 3 night shot — and energy
	# 10 still showed nothing (U4 flash2 probe, cycle frozen:
	# road-centre OFF (0.145,0.328,0.454) vs ON (0.142,0.320,0.437),
	# i.e. zero change). ROOT CAUSE (proven by the U4 diag probe):
	# the lamp was a child of Head at (0,-0.1,-0.2) — but Head sits
	# at the player's FEET (main.tscn: Head has no offset; the
	# Camera3D is at +1.62 inside Head), so the lamp was at ANKLE
	# height, 0.1 m UNDER the ground (diag probe: lamp global y
	# 11.92 = ground 12.02 - 0.1), firing its cone into the dirt;
	# only the cone's faint top edge grazed the road. FIX: parent
	# the lamp to the CAMERA (eye height 1.62 m) so the cone's
	# centre lands on the road ~9 m ahead, and raise the energy
	# to 35 so the warm pool reads clearly against the 0.18
	# moonlight.
	_flashlight = SpotLight3D.new()
	_flashlight.name = "Flashlight"
	_flashlight.light_color = Color(1.0, 0.80, 0.55)
	_flashlight.light_energy = 0.0 # off until toggled
	_flashlight.spot_range = 45.0
	_flashlight.spot_angle = 24.0
	_flashlight.shadow_enabled = false
	_flashlight.position = Vector3(0, -0.1, -0.2)
	_flashlight.rotation.x = -0.12 # aim ~7 deg down at the road ahead
	camera.add_child(_flashlight)
	_flash_beam = Node3D.new()
	_flash_beam.name = "FlashBeam"
	_flash_beam.visible = false
	_flashlight.add_child(_flash_beam)
	_flash_beam.add_child(_make_beam_cone(2.4, 26.0, 0.10))
	_flash_beam.add_child(_make_beam_cone(1.3, 16.0, 0.16))

# One beam cone: narrow at the lamp, widening forward. CylinderMesh
# +Y is the small top; rotated -90 deg about X it points down the
# lamp's -Z (forward), centred half its length ahead.
func _make_beam_cone(end_r: float, length: float, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = end_r
	cm.height = length
	cm.radial_segments = 20
	mi.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.82, 0.55, alpha)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.rotation.x = -PI / 2.0
	mi.position = Vector3(0, 0, -length * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func set_flashlight_beam_enabled(v: bool) -> void:
	flashlight_beam_enabled = v
	if _flash_beam != null:
		_flash_beam.visible = flashlight_on and flashlight_beam_enabled

func toggle_flashlight() -> void:
	set_flashlight(not flashlight_on)

func set_flashlight(on: bool) -> void:
	flashlight_on = on
	if _flashlight != null:
		_flashlight.light_energy = 35.0 if on else 0.0
	if _flash_beam != null:
		_flash_beam.visible = on and flashlight_beam_enabled
	print("PLAYER: flashlight ", "ON" if on else "OFF")

func spawn_at(pos: Vector3, p_yaw: float) -> void:
	global_position = pos
	yaw = p_yaw
	pitch = 0.0
	rotation.y = yaw
	head.rotation.x = pitch
	velocity = Vector3.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * MOUSE_SENS
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, deg_to_rad(-88.0), deg_to_rad(88.0))
		_apply_look()
	# v0.9.0 Update 2: F toggles the flashlight (no project.godot
	# input action needed — raw keycode, so no other file is touched).
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_F:
		toggle_flashlight()

func apply_touch_look(delta: Vector2) -> void:
	if not controls_enabled:
		return
	yaw -= delta.x * TOUCH_SENS
	pitch = clampf(pitch - delta.y * TOUCH_SENS, deg_to_rad(-88.0), deg_to_rad(88.0))
	_apply_look()

func _apply_look() -> void:
	rotation.y = yaw
	head.rotation.x = pitch

func _physics_process(delta: float) -> void:
	if not controls_enabled:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)
		_apply_gravity(delta)
		move_and_slide()
		return
	# --- input direction ---
	var input_dir := Vector2.ZERO
	input_dir.y = Input.get_axis("move_back", "move_forward")
	input_dir.x = Input.get_axis("move_left", "move_right")
	if touch_move.length() > 0.05:
		input_dir = touch_move
	input_dir = input_dir.limit_length(1.0)
	var want_sprint := Input.is_action_pressed("sprint") or touch_sprint
	sprinting = want_sprint and input_dir.y > 0.1 and stamina > 1.0 and is_on_floor()
	var target_speed := SPRINT_SPEED if sprinting else WALK_SPEED
	if sprinting:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
	else:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)
	# --- move ---
	var dir: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, -input_dir.y))
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.ZERO
	var target_vel := dir * target_speed * (0.55 if not is_on_floor() else 1.0)
	velocity.x = move_toward(velocity.x, target_vel.x, ACCEL * target_speed * delta * 0.2 + ACCEL * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, ACCEL * target_speed * delta * 0.2 + ACCEL * delta)
	speed_now = Vector2(velocity.x, velocity.z).length()
	# --- jump ---
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY
	_apply_gravity(delta)
	move_and_slide()
	# --- head bob + footsteps ---
	var planar := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and planar > 0.5:
		_bob_phase += delta * planar * 1.6
		_bob_amp = lerpf(_bob_amp, 0.05, delta * 6.0)
		_step_accum += delta * planar
		if _step_accum > 2.2:
			_step_accum = 0.0
			_step_count += 1
			footsteps.emit(_step_count)
	else:
		_bob_amp = lerpf(_bob_amp, 0.0, delta * 6.0)
	camera.position.y = 1.62 + sin(_bob_phase * 2.0) * _bob_amp
	camera.position.x = cos(_bob_phase) * _bob_amp * 0.5

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5

func jump_pressed() -> void:
	if controls_enabled and is_on_floor():
		velocity.y = JUMP_VELOCITY

func current_speed_kmh() -> float:
	return speed_now * 3.6
