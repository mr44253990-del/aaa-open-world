# RAKIB OPEN WORLD — day/night cycle + night danger (v0.9.0 Update 2, Worker 4)
# One full 24 h cycle = 20 real minutes by default (1 game-hour = 50 s).
# Drives the sun/moon light, sky + fog colours, water shader light,
# clouds and moon billboard through the World node it is given — it
# only touches World's PUBLIC vars (sun, world_env, get_node("Water"),
# get_node("Clouds"), get_node("Moon")), so it never edits world.gd.
# At night it gets dark and DANGEROUS: once per night, 30-120 s after
# nightfall, wild stalkers prowl (NPCBuilder.spawn_night_stalkers) and
# the real night-drone recording fades in (SoundSystem.set_danger);
# a red banner warns the player, and the stalkers flee from the
# flashlight (Player.flashlight_on). They vanish at dawn.
# The player is told at nightfall to press F for the flashlight.
class_name DayNight
extends Node

signal night_started
signal dawn_started
signal danger_started

const DAY_LENGTH_S := 1200.0 # one full 24 h cycle, real seconds
const NIGHT_START := 19.5 # dusk ends / full night begins
const NIGHT_END := 5.5 # full night ends / dawn begins
const DANGER_EARLIEST_S := 30.0 # danger no sooner than this after nightfall
const DANGER_LATEST_S := 120.0 # ... and no later than this

# Keyframes: [hour, sky_top, sky_horizon, fog, light_color, light_energy, ambient_energy, exposure]
# Night uses the same DirectionalLight as the moon (dim blue); day
# uses it as the sun (warm white). Dawn/dusk are golden-orange.
# v1.0.0 Final (cinematic, W3): exposure per time of day (technique
# 1: dawn/dusk 0.95, noon 1.05, night 0.85) and day ambient 0.95 ->
# 1.05 — a stronger sky fill so shadow sides (incl. the beach
# people, who read as backlit silhouettes) stay readable.
const KEYS := [
	[0.0, Color(0.015, 0.03, 0.08), Color(0.06, 0.08, 0.13), Color(0.05, 0.06, 0.10), Color(0.55, 0.65, 1.0), 0.18, 0.18, 0.85],
	[5.0, Color(0.015, 0.03, 0.08), Color(0.06, 0.08, 0.13), Color(0.05, 0.06, 0.10), Color(0.55, 0.65, 1.0), 0.18, 0.18, 0.85],
	[6.5, Color(0.30, 0.35, 0.60), Color(0.95, 0.55, 0.35), Color(0.75, 0.60, 0.50), Color(1.0, 0.60, 0.35), 0.70, 0.50, 0.95],
	[8.0, Color(0.22, 0.48, 0.88), Color(0.74, 0.83, 0.93), Color(0.78, 0.84, 0.92), Color(1.0, 0.96, 0.88), 1.45, 1.05, 1.05],
	[16.0, Color(0.22, 0.48, 0.88), Color(0.74, 0.83, 0.93), Color(0.78, 0.84, 0.92), Color(1.0, 0.96, 0.88), 1.45, 1.05, 1.05],
	[18.0, Color(0.35, 0.30, 0.55), Color(0.95, 0.50, 0.28), Color(0.85, 0.60, 0.45), Color(1.0, 0.55, 0.30), 0.90, 0.55, 0.95],
	[19.5, Color(0.015, 0.03, 0.08), Color(0.06, 0.08, 0.13), Color(0.05, 0.06, 0.10), Color(0.55, 0.65, 1.0), 0.18, 0.18, 0.85],
	[24.0, Color(0.015, 0.03, 0.08), Color(0.06, 0.08, 0.13), Color(0.05, 0.06, 0.10), Color(0.55, 0.65, 1.0), 0.18, 0.18, 0.85],
]

var time_hour := 10.0 # starts mid-morning
var cycle_speed := 1.0 # probe / debug multiplier (1 = real time)
var cycle_enabled := true

var world: World = null
var player: Player = null
var npcs: NPCBuilder = null
var sound: SoundSystem = null
var hud: HUD = null

var _is_night := false
var _danger_active := false
var _danger_timer := -1.0 # counts down once armed at nightfall
var _cloud_mat: StandardMaterial3D = null
var _cloud_root: Node3D = null
var _moon: MeshInstance3D = null
var _water_mat: ShaderMaterial = null
var _applied := false

func setup(p_world: World, p_player: Player, p_npcs: NPCBuilder,
		p_sound: SoundSystem, p_hud: HUD) -> void:
	world = p_world
	player = p_player
	npcs = p_npcs
	sound = p_sound
	hud = p_hud
	_cloud_root = world.get_node_or_null("Clouds") as Node3D
	if _cloud_root != null and _cloud_root.get_child_count() > 0:
		# v0.9.0 Update 3 Worker 2: clouds are Node3D groups now
		# (main quad + puff quad) — the material lives on the first
		# MeshInstance3D descendant, not on the group's first child.
		var first_mi := _cloud_root.find_child("Main", true, false) as MeshInstance3D
		if first_mi != null:
			_cloud_mat = first_mi.material_override as StandardMaterial3D
	_moon = world.get_node_or_null("Moon") as MeshInstance3D
	var water := world.get_node_or_null("Water") as MeshInstance3D
	if water != null:
		_water_mat = water.material_override as ShaderMaterial
	_is_night = is_night()
	_apply_all()
	_applied = true
	print("DAYNIGHT: setup time=", _clock(), " night=", _is_night,
		" clouds=", _cloud_root != null, " moon=", _moon != null,
		" water_mat=", _water_mat != null)

func is_night() -> bool:
	return time_hour >= NIGHT_START or time_hour < NIGHT_END

func night_factor() -> float:
	# 0 = full day, 1 = full night, smooth across dawn/dusk.
	if time_hour >= NIGHT_START or time_hour < NIGHT_END:
		return 1.0
	if time_hour < 6.5:
		return 1.0 - smoothstep(5.5, 6.5, time_hour)
	if time_hour > 18.0:
		return smoothstep(18.0, 19.5, time_hour)
	return 0.0

func hour() -> float:
	return time_hour

func set_time(h: float) -> void:
	time_hour = fposmod(h, 24.0)
	_apply_all()

func clock_string() -> String:
	return _clock()

func _clock() -> String:
	var h := int(time_hour)
	var m := int((time_hour - float(h)) * 60.0)
	return "%02d:%02d" % [h, m]

func danger_active() -> bool:
	return _danger_active

func _process(delta: float) -> void:
	if world == null or not _applied:
		return
	if get_tree().paused:
		return
	if cycle_enabled:
		time_hour = fposmod(time_hour + delta * 24.0 / DAY_LENGTH_S * cycle_speed, 24.0)
	_apply_all()
	# --- night transitions ---
	var night_now := is_night()
	if night_now != _is_night:
		_is_night = night_now
		_on_night_change(night_now)
	# --- danger countdown (armed at nightfall) ---
	if _is_night and not _danger_active and _danger_timer > 0.0:
		_danger_timer -= delta
		if _danger_timer <= 0.0:
			_trigger_danger()
	# --- drifting clouds ---
	# v0.9.0 Update 3 Worker 2: per-cloud drift speed (4-10 m/s by
	# child index) so the layer does not slide as one rigid sheet.
	if _cloud_root != null and delta > 0.0:
		for c in _cloud_root.get_children():
			var n := c as Node3D
			if n == null:
				continue
			var speed := 4.0 + float(n.get_index() % 5) * 1.5
			n.position.x += speed * delta
			if n.position.x > 4200.0:
				n.position.x = -4200.0

func _on_night_change(night_now: bool) -> void:
	if sound != null:
		sound.set_night(night_now)
	if npcs != null:
		npcs.set_time_of_day(time_hour, night_now)
	if night_now:
		_danger_timer = randf_range(DANGER_EARLIEST_S, DANGER_LATEST_S)
		if hud != null:
			hud.show_toast("Night falls — it is dark and dangerous. Press F for your flashlight.", 5.0)
		print("DAYNIGHT: night fell at ", _clock(), " danger in ", snappedf(_danger_timer, 1.0), "s")
		night_started.emit()
	else:
		_clear_danger()
		if hud != null:
			hud.show_toast("Dawn breaks — the night danger is gone.", 4.0)
		print("DAYNIGHT: dawn at ", _clock())
		dawn_started.emit()

func _trigger_danger() -> void:
	_danger_active = true
	if npcs != null:
		npcs.spawn_night_stalkers()
	if sound != null:
		sound.set_danger(true)
	if hud != null:
		hud.show_banner("DANGER — wild animals prowl the dark! Keep your flashlight (F) on!", Color(1.0, 0.25, 0.2))
	print("DAYNIGHT: NIGHT DANGER triggered at ", _clock())
	danger_started.emit()

func _clear_danger() -> void:
	if not _danger_active and _danger_timer < 0.0:
		return
	_danger_active = false
	_danger_timer = -1.0
	if npcs != null:
		npcs.clear_night_stalkers()
	if sound != null:
		sound.set_danger(false)
	print("DAYNIGHT: danger cleared")

# --- lighting ---

func _keyframe(hour: float) -> Array:
	# Returns the interpolated key row for `hour`.
	var prev: Array = KEYS[0]
	for k in KEYS:
		if float(k[0]) <= hour:
			prev = k
		else:
			var t := (hour - float(prev[0])) / maxf(0.001, float(k[0]) - float(prev[0]))
			var out: Array = [hour]
			for i in range(1, 8):
				var a = prev[i]
				var b = k[i]
				if a is Color:
					var ca: Color = a
					var cb: Color = b
					out.append(ca.lerp(cb, t))
				else:
					out.append(lerpf(float(a), float(b), t))
			return out
	return prev.duplicate()

func _apply_all() -> void:
	if world == null or world.sun == null or world.world_env == null:
		return
	var env: Environment = world.world_env.environment
	if env == null:
		return
	var k := _keyframe(time_hour)
	var top: Color = k[1]
	var horizon: Color = k[2]
	var fog_col: Color = k[3]
	var light_col: Color = k[4]
	var light_energy: float = k[5]
	var ambient_energy: float = k[6]
	var exposure: float = k[7]
	var sun := world.sun
	# v1.0.0 Final (cinematic, W3): golden-hour factor (1 at dawn
	# ~6.5 and dusk ~18.0, 0 at noon/midnight) drives the warm grade,
	# thicker coloured fog and softer shadows (techniques 2, 3, 6).
	var night_f := night_factor()
	var golden := 0.0
	golden = maxf(golden, smoothstep(16.0, 18.0, time_hour) * (1.0 - smoothstep(18.0, 19.5, time_hour)))
	golden = maxf(golden, smoothstep(5.5, 6.5, time_hour) * (1.0 - smoothstep(6.5, 8.0, time_hour)))
	# ACES exposure per time of day (technique 1).
	env.tonemap_exposure = exposure
	# Coloured fog (technique 3): thicker + warmer at golden hour,
	# thinner at night; aerial perspective follows the same rhythm
	# so distant ridges fade into the sky colour, not a white wall.
	env.fog_density = lerpf(0.00008 + 0.00004 * golden, 0.00005, night_f)
	env.fog_aerial_perspective = lerpf(0.35 + 0.15 * golden, 0.15, night_f)
	# Colour grading (technique 6): warm + saturated at golden hour,
	# neutral at noon, cool + desaturated + slightly darker at night.
	env.adjustment_enabled = true
	env.adjustment_saturation = lerpf(lerpf(1.12, 1.18, golden), 0.85, night_f)
	env.adjustment_contrast = lerpf(lerpf(1.04, 1.06, golden), 1.0, night_f)
	env.adjustment_brightness = lerpf(1.0, 0.92, night_f)
	# Long soft shadows (technique 2): blur grows at golden hour
	# (low sun, long shadows), tightens at noon, soft at night.
	sun.shadow_blur = lerpf(lerpf(2.0, 3.5, golden), 1.5, night_f)
	# Sun by day, moon by night (same DirectionalLight).
	if is_night():
		var mt := fposmod(time_hour - NIGHT_START, 24.0) / 10.0 # 0..1 across the night
		var elev := sin(mt * PI) * 45.0 + 12.0
		var yaw := -135.0 + (mt - 0.5) * 90.0
		sun.rotation_degrees = Vector3(-elev, yaw, 0)
	else:
		var dt := clampf((time_hour - 6.0) / 12.0, 0.0, 1.0)
		var elev := sin(dt * PI) * 62.0 + 4.0
		var yaw := -135.0 + (dt - 0.5) * 90.0
		sun.rotation_degrees = Vector3(-elev, yaw, 0)
	sun.light_color = light_col
	sun.light_energy = light_energy
	env.ambient_light_energy = ambient_energy
	env.fog_light_color = fog_col
	var psm := env.sky.sky_material as ProceduralSkyMaterial
	if psm != null:
		psm.sky_top_color = top
		psm.sky_horizon_color = horizon
		# ground colours follow the sky so the horizon never shows a
		# bright daytime ground band at night.
		psm.ground_bottom_color = top.darkened(0.55)
		psm.ground_horizon_color = horizon.darkened(0.25)
	# Water: sky reflection follows the horizon, glint follows the
	# sun/moon colour. Direction TO the light = sun basis +Z.
	var to_light: Vector3 = sun.global_transform.basis.z
	WaterFX.apply_light(_water_mat, horizon, light_col, to_light)
	# Clouds: same shared material, tinted by time of day — white at
	# noon, golden at dusk, dark slate at night.
	if _cloud_mat != null:
		var nf := night_factor()
		var day_tint := Color(1.0, 1.0, 1.0)
		var dusk_tint := Color(1.0, 0.62, 0.42)
		var night_tint := Color(0.10, 0.12, 0.20)
		var tint := day_tint
		if time_hour >= 17.0 and time_hour < 19.5:
			tint = day_tint.lerp(dusk_tint, smoothstep(17.0, 18.5, time_hour))
		tint = tint.lerp(night_tint, nf)
		_cloud_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.85)
	# Moon billboard: visible at night, placed high opposite the sun.
	if _moon != null:
		var nf := night_factor()
		_moon.visible = nf > 0.05
		if _moon.visible and player != null:
			var mt := fposmod(time_hour - NIGHT_START, 24.0) / 10.0
			var mdir := Vector3(cos(mt * PI) * 0.8, 0.55 + sin(mt * PI) * 0.3, -0.6).normalized()
			_moon.global_position = player.global_position + mdir * 2500.0
			_moon.global_position.y = player.global_position.y + 700.0 + sin(mt * PI) * 400.0
