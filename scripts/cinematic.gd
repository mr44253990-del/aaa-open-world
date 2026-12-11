# RAKIB OPEN WORLD — cinematic camera (v0.9.0 Update 3, Worker 3)
# Slow sweeping shots, two modes:
#  - MISSION SWEEP: a short (~3 s) orbit around the mission objective
#    (or the player) on mission accept / complete. Takes over the
#    player camera, then hands control back. Driven by _process delta
#    timers (never tweens — tween time runs ~30x slow in the VM).
#  - HOME ORBIT: a slow endless orbit over the city, used as the live
#    3D backdrop behind the home menu once the world is built
#    (Main starts it on quit_to_home; the first-launch menu, before
#    any world build, uses the Ken Burns picture drift in home.gd).
# Target heights come from world.ground_height(), never from the raw
# mission def y=0 (the buried-beacon bug: def positions sit at y=0
# while the terrain is 12-569 m — a sweep aimed at y=0 would film dirt).
class_name CinematicCamera
extends Node3D

var _cam: Camera3D
var _player: Node = null
var _world: Node = null
var _mode: String = "" # "" | "sweep" | "orbit"
var _t: float = 0.0
var _dur: float = 3.0
var _target := Vector3.ZERO
var _radius: float = 42.0
var _height: float = 18.0
var _a0: float = 0.0
var _a1: float = 1.1
var _orbit_a: float = 0.0
var _orbit_center := Vector3.ZERO
var _orbit_r0: float = 600.0 # golden-orbit dolly: start radius
var _orbit_r1: float = 600.0 # golden-orbit dolly: end radius
var _orbit_t: float = 0.0 # golden-orbit dolly: elapsed seconds
var _controls_were_on: bool = false
var _player_cam: Camera3D = null

func _ready() -> void:
	_cam = Camera3D.new()
	_cam.name = "CinematicCam"
	_cam.fov = 60.0
	_cam.near = 0.1
	_cam.far = 9000.0
	_cam.current = false
	# v1.0.0 Final (cinematic, W3): depth of field on the CINEMATIC
	# camera only (technique 8) — subject sharp, background softly
	# blurred for trailer/beauty shots. The gameplay camera has no
	# CameraAttributes, so it stays sharp at every preset (DoF is
	# OFF on Low by construction: it never touches the player cam).
	# CORRECTION (probe A run 1 + runtime property dump): the
	# research note named the right properties on the WRONG class.
	# In Godot 4, dof_blur_far_* live on CameraAttributesPRACTICAL
	# (not the base CameraAttributes, not Physical — both error at
	# runtime). Practical also keeps the camera's FOV control;
	# Physical would lock FOV to its focal length. DoF is a
	# Forward+/Mobile effect — a no-op in the VM's Compatibility
	# renderer, so it is verified here by attributes + a clean
	# render, and the blur itself only shows on the phone.
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 60.0
	attrs.dof_blur_far_transition = 40.0
	attrs.dof_blur_near_enabled = false
	attrs.dof_blur_amount = 0.12
	_cam.attributes = attrs
	add_child(_cam)

# Focus the cinematic DoF on the shot's subject distance: blur
# starts ~30% past the subject and ramps over half the subject
# distance, so the subject stays sharp and the background blurs.
func _set_focus(d: float) -> void:
	var attrs := _cam.attributes as CameraAttributesPractical
	if attrs != null:
		attrs.dof_blur_far_distance = d * 1.3
		attrs.dof_blur_far_transition = d * 0.5

func setup(p_player: Node, p_world: Node) -> void:
	_player = p_player
	_world = p_world
	if _player != null:
		_player_cam = _player.get_node_or_null("Head/Camera3D") as Camera3D

func is_playing() -> bool:
	return _mode != ""

func current_mode() -> String:
	return _mode

# Ground-corrected target: mission defs carry y=0, so lift the aim
# point onto the real terrain (+4 m so the beacon/objective is framed).
func _grounded(p: Vector3) -> Vector3:
	if _world != null and _world.has_method("ground_height"):
		return Vector3(p.x, float(_world.ground_height(p.x, p.z)) + 4.0, p.z)
	return p + Vector3(0, 4, 0)

func play_mission_sweep(target_pos: Vector3, seconds: float = 3.0) -> void:
	if _cam == null:
		return
	_target = _grounded(target_pos)
	_dur = maxf(seconds, 0.5)
	_t = 0.0
	# Start the orbit behind the player (or facing north if no player).
	var start_a := 0.0
	if _player != null:
		start_a = float(_player.get("yaw")) + PI
	_a0 = start_a
	_a1 = start_a + 1.15 # ~66 degrees of arc over the sweep
	_radius = 42.0
	_height = 18.0
	_set_focus(_radius)
	_mode = "sweep"
	_controls_were_on = false
	if _player != null and bool(_player.get("controls_enabled")):
		_controls_were_on = true
		_player.set("controls_enabled", false)
	_cam.current = true
	_snap_sweep(0.0)
	print("CINE: mission sweep start target=", _target, " dur=", _dur)

func start_home_orbit(center: Vector3, radius: float = 600.0) -> void:
	if _cam == null:
		return
	_orbit_center = _grounded(center)
	_radius = radius
	_orbit_r0 = radius
	_orbit_r1 = radius
	_orbit_t = 0.0
	_height = 160.0
	_orbit_a = 0.6
	_set_focus(_radius)
	_mode = "orbit"
	_cam.current = true
	_snap_orbit()
	print("CINE: home orbit start center=", _orbit_center)

# v1.0.0 Final (cinematic, W3): GOLDEN-HOUR ORBIT (technique 10) —
# a slow endless orbit that DOLLIES IN (radius 520 -> 340 over ~45 s)
# from a lower angle (height 110) for trailer/beauty shots. The
# caller sets the time of day (DayNight.set_time(17.8)) — this camera
# only frames the shot. Letterbox is HUD.set_letterbox(true).
func start_golden_orbit(center: Vector3) -> void:
	if _cam == null:
		return
	_orbit_center = _grounded(center)
	_orbit_r0 = 520.0
	_orbit_r1 = 340.0
	_orbit_t = 0.0
	_radius = _orbit_r0
	_height = 110.0
	_orbit_a = 0.6
	_set_focus(_radius)
	_mode = "orbit"
	_cam.current = true
	_snap_orbit()
	print("CINE: golden orbit start center=", _orbit_center, " dolly 520->340")

# v1.0.0 Final (cinematic, W3): GOLDEN-HOUR SWEEP — a slow 6 s
# low-angle hero sweep (radius 60, height 9 m, looking slightly UP
# at the target) instead of the standard 42 m / 18 m mission sweep.
func play_golden_sweep(target_pos: Vector3, seconds: float = 6.0) -> void:
	if _cam == null:
		return
	_target = _grounded(target_pos)
	_dur = maxf(seconds, 0.5)
	_t = 0.0
	var start_a := 0.0
	if _player != null:
		start_a = float(_player.get("yaw")) + PI
	_a0 = start_a
	_a1 = start_a + 1.15
	_radius = 60.0
	_height = 9.0
	_set_focus(_radius)
	_mode = "sweep"
	_controls_were_on = false
	if _player != null and bool(_player.get("controls_enabled")):
		_controls_were_on = true
		_player.set("controls_enabled", false)
	_cam.current = true
	_snap_sweep(0.0)
	print("CINE: golden sweep start target=", _target, " dur=", _dur)

func stop() -> void:
	if _mode == "":
		return
	_mode = ""
	if _player_cam != null:
		_player_cam.current = true
	if _controls_were_on and _player != null:
		_player.set("controls_enabled", true)
	_controls_were_on = false
	print("CINE: stopped, player camera restored")

# Probe / fast-forward helper: end the sweep at once.
func finish_now() -> void:
	if _mode == "sweep":
		_snap_sweep(1.0)
	stop()

func _snap_sweep(k: float) -> void:
	var a := lerpf(_a0, _a1, k)
	global_position = _target + Vector3(cos(a) * _radius, _height + sin(k * PI) * 6.0, sin(a) * _radius)
	look_at(_target, Vector3.UP)

func _snap_orbit() -> void:
	global_position = _orbit_center + Vector3(cos(_orbit_a) * _radius, _height, sin(_orbit_a) * _radius)
	look_at(_orbit_center + Vector3(0, 20, 0), Vector3.UP)

func _process(delta: float) -> void:
	if _mode == "sweep":
		_t += delta / _dur
		if _t >= 1.0:
			_snap_sweep(1.0)
			stop()
		else:
			_snap_sweep(_t)
	elif _mode == "orbit":
		_orbit_a += delta * 0.045 # ~38 s per full slow lap
		# Golden-orbit dolly: ease the radius from _orbit_r0 toward
		# _orbit_r1 over the first ~45 s (home orbit has r0 == r1,
		# so this is a no-op there).
		if _orbit_r0 != _orbit_r1:
			_orbit_t += delta
			var k := clampf(_orbit_t / 45.0, 0.0, 1.0)
			_radius = lerpf(_orbit_r0, _orbit_r1, k * k * (3.0 - 2.0 * k))
		_snap_orbit()
