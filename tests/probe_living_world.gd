# v0.9.0 Update 2 (Worker 4) — LIVING WORLD probe.
# Verifies, headless, with logs (sound cannot be HEARD on this VM):
#  1) 6 beach GLBs on disk, load, and spawn (5 people + 2 volleyball
#     players) on sand above sea level; ball + net exist
#  2) clouds (18 billboards) + moon exist; clouds drift
#  3) day/night: sun energy / sky colour change noon vs midnight;
#     night flag flips; NPCs go home at night and return at dawn;
#     Karim's shop sign flips OPEN/CLOSED; quest NPCs stay at post
#  4) night danger: stalkers spawn, approach with flashlight off,
#     flee with flashlight on; drone fades in; cleared at dawn
#  5) flashlight: toggle API + SpotLight3D energy
#  6) waves: proximity attenuation near the beach vs in the city
# Log: tests/probe_living_world.log (also printed to stdout).
extends Node

var main: Node
var world: World
var player: Player
var sound: SoundSystem
var day_night: DayNight
var npcs: NPCBuilder
var _log: FileAccess
var _pass := 0
var _fail := 0

func _log_line(s: String) -> void:
	print(s)
	if _log != null:
		_log.store_line(s)
		_log.flush()

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_pass += 1
		_log_line("LIVING-PROBE: PASS " + name + (" | " + detail if detail != "" else ""))
	else:
		_fail += 1
		_log_line("LIVING-PROBE: FAIL " + name + (" | " + detail if detail != "" else ""))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_log = FileAccess.open("res://tests/probe_living_world.log", FileAccess.WRITE)
	_log_line("LIVING-PROBE: v0.9.0 Update 2 living world — started")
	# --- 1) beach GLB files on disk ---
	var beach_files := ["woman_walking.glb", "male_character_ps1.glb",
		"low_poly_african_girl.glb", "child_base_model.glb",
		"man_sitting.glb", "volleyball_player.glb"]
	for f in beach_files:
		var p: String = "res://assets/npcs/" + f
		var exists := FileAccess.file_exists(p)
		_check("file " + f + " exists", exists, p)
		if exists:
			var packed: PackedScene = load(p)
			_check("file " + f + " loads as PackedScene", packed != null)
	# --- boot the game ---
	var packed_main: PackedScene = load("res://scenes/main.tscn")
	main = packed_main.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	sound = main.get_node("Sound")
	day_night = main.get_node("DayNight")
	_check("DayNight node created by Main", day_night != null and day_night is DayNight)
	_check("Sound node still created by Main", sound != null and sound is SoundSystem)
	main.get_node("Home").quality = 0
	main.get_node("Home").fps_booster = true
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 900000:
			_log_line("LIVING-PROBE: BUILD TIMEOUT after 900s")
			_finish()
			return
	_log_line("LIVING-PROBE: world built in %ds" % ((Time.get_ticks_msec() - t0) / 1000))
	npcs = world.npcs
	day_night.cycle_enabled = false # probe drives time by hand
	# --- 1b) beach people spawned on sand ---
	_check("beach people spawned (5 + 2 volleyball)", npcs.beach_count() == 7,
		"got %d" % npcs.beach_count())
	var all_on_land := true
	var worst_y := 1e9
	for b in npcs.beach_debug():
		var pos: Vector3 = b["pos"]
		worst_y = minf(worst_y, pos.y)
		if pos.y < 0.5:
			all_on_land = false
			_log_line("LIVING-PROBE: beach person in water: " + str(b))
	_check("all beach people on land (y >= 0.5)", all_on_land, "min y=%.2f" % worst_y)
	var behaviours := {}
	for b in npcs.beach_debug():
		behaviours[String(b["behaviour"])] = int(behaviours.get(String(b["behaviour"]), 0)) + 1
	_check("beach behaviours: walk/run/sit/volley present",
		behaviours.get("walk", 0) == 3 and behaviours.get("run", 0) == 1
		and behaviours.get("sit", 0) == 1 and behaviours.get("volley", 0) == 2,
		str(behaviours))
	# volleyball ball exists and moves between the players
	var ball: MeshInstance3D = npcs.get("_volley_ball")
	_check("volleyball ball exists", ball != null)
	var ball0 := Vector3.ZERO
	if ball != null:
		ball0 = ball.position
	await _wait_s(3.0)
	_check("volleyball ball moves", ball != null and ball.position.distance_to(ball0) > 0.5,
		"moved %.2f m" % (ball.position.distance_to(ball0) if ball != null else 0.0))
	# quest NPCs untouched
	for q in ["Karim", "Arif", "Rahim"]:
		_check("quest NPC " + q + " still present", not npcs.npc_by_name(q).is_empty())
	# --- 2) clouds + moon ---
	var clouds := world.get_node_or_null("Clouds") as Node3D
	_check("Clouds node exists with 18 billboards",
		clouds != null and clouds.get_child_count() == 18,
		"got %d" % (clouds.get_child_count() if clouds != null else -1))
	var moon := world.get_node_or_null("Moon") as MeshInstance3D
	_check("Moon billboard exists", moon != null)
	_check("Moon hidden at day (10:00 start)", moon != null and not moon.visible)
	var cloud_x0 := 0.0
	if clouds != null and clouds.get_child_count() > 0:
		cloud_x0 = (clouds.get_child(0) as Node3D).position.x
	await _wait_s(3.0)
	var cloud_x1 := cloud_x0
	if clouds != null and clouds.get_child_count() > 0:
		cloud_x1 = (clouds.get_child(0) as Node3D).position.x
	_check("clouds drift with the wind", cloud_x1 > cloud_x0,
		"x %.1f -> %.1f" % [cloud_x0, cloud_x1])
	# --- 3) day/night lighting ---
	var water := world.get_node("Water") as MeshInstance3D
	var wmat := water.material_override as ShaderMaterial
	_check("water has shader material", wmat != null)
	day_night.set_time(12.0)
	await _wait_s(1.0)
	var sun_noon := world.sun.light_energy
	var sky_noon := (world.world_env.environment.sky.sky_material as ProceduralSkyMaterial).sky_top_color
	var glint_noon: Vector4 = wmat.get_shader_parameter("sun_glint_color")
	_check("noon sun bright (energy ~1.45)", sun_noon > 1.3, "energy=%.2f" % sun_noon)
	_check("noon sky top is blue", sky_noon.b > 0.7 and sky_noon.r < 0.4,
		str(sky_noon))
	day_night.set_time(0.0)
	await _wait_s(1.0)
	var sun_mid := world.sun.light_energy
	var sky_mid := (world.world_env.environment.sky.sky_material as ProceduralSkyMaterial).sky_top_color
	var glint_mid: Vector4 = wmat.get_shader_parameter("sun_glint_color")
	_check("midnight light dim like moon (energy ~0.18)", sun_mid < 0.4, "energy=%.2f" % sun_mid)
	_check("midnight sky top is dark", sky_mid.b < 0.25, str(sky_mid))
	_check("water glint follows sun/moon colour (changes day->night)",
		glint_noon != glint_mid, "noon=%s night=%s" % [str(glint_noon), str(glint_mid)])
	_check("moon visible at night", moon != null and moon.visible)
	# --- 3b) daily life: nightfall moves NPCs home ---
	day_night.set_time(20.0)
	await _wait_s(2.0)
	_check("20:00 is night", day_night.is_night())
	_check("beach empties at night", npcs.get("_beach_root") == null or not (npcs.get("_beach_root") as Node3D).visible)
	var vis_peds := 0
	for ped in npcs.pedestrians:
		if (ped["node"] as Node3D).visible:
			vis_peds += 1
	_check("only 3 night walkers out after dark", vis_peds == 3, "visible=%d" % vis_peds)
	var karim := npcs.npc_by_name("Karim")
	var sign := (karim["node"] as Node3D).get_node_or_null("ShopSign") as Label3D
	_check("Karim shop sign CLOSED at night", sign != null and sign.text == "CLOSED",
		"got '" + (sign.text if sign != null else "?") + "'")
	_check("Karim stays at post at night (quest-safe)",
		String(npcs.npc_by_name("Karim").get("mode", "?")) == "post")
	# let the home-walkers walk: Amina should be moving / home after a while
	await _wait_s(5.0)
	var amina_mode := String(npcs.npc_by_name("Amina").get("mode", "?"))
	_check("Amina leaves her post at night (to_home/home)", amina_mode in ["to_home", "home"],
		"mode=" + amina_mode)
	# --- 4) night danger ---
	# trigger directly (the timer is 30-120 s real time; the probe
	# checks the trigger path, not the wait)
	day_night._trigger_danger()
	await _wait_s(1.0)
	_check("danger active after trigger", day_night.danger_active())
	_check("3 stalkers spawned", npcs.stalker_count() == 3, "got %d" % npcs.stalker_count())
	_check("sound danger flag set", sound.danger_active())
	_check("drone player running (real recording)", sound.drone_playing())
	var d0 := npcs.nearest_stalker_dist()
	_log_line("LIVING-PROBE: nearest stalker %.1f m (flashlight off)" % d0)
	player.set_flashlight(false)
	await _wait_s(5.0)
	var d1 := npcs.nearest_stalker_dist()
	_check("stalkers approach with flashlight off", d1 < d0,
		"%.1f -> %.1f m" % [d0, d1])
	player.set_flashlight(true)
	await _wait_s(5.0)
	var d2 := npcs.nearest_stalker_dist()
	_check("stalkers flee from the flashlight", d2 > d1,
		"%.1f -> %.1f m" % [d1, d2])
	var drone_vol := sound.drone_volume_db()
	_check("night drone audible during danger", drone_vol > -30.0, "drone=%.1f dB" % drone_vol)
	# --- 5) flashlight ---
	player.set_flashlight(false)
	var fl: SpotLight3D = player.get_node("Head/Flashlight") as SpotLight3D
	_check("flashlight node is a SpotLight3D", fl != null)
	_check("flashlight off = 0 energy", fl != null and fl.light_energy == 0.0 and not player.flashlight_on)
	player.toggle_flashlight()
	_check("flashlight toggle on", player.flashlight_on and fl != null and fl.light_energy > 0.0,
		"energy=%.1f" % (fl.light_energy if fl != null else -1.0))
	player.toggle_flashlight()
	_check("flashlight toggle off again", not player.flashlight_on)
	# --- 6) waves: proximity attenuation ---
	_tp(Vector3(-1800, 0, 2800)) # beach
	await _wait_s(3.0)
	var beach_dist := sound.water_distance()
	var beach_att := sound.waves_attenuation_db()
	_log_line("LIVING-PROBE: at beach water_dist=%.0f m att=%.1f dB primary='%s'" % [beach_dist, beach_att, sound.current_primary()])
	_check("waves near at the beach (dist < 100 m)", beach_dist < 100.0, "dist=%.0f" % beach_dist)
	_check("waves unattenuated at the beach", beach_att > -20.0, "att=%.1f dB" % beach_att)
	_check("beach zone plays calm waves", sound.current_primary() == "waves_calm",
		"got '" + sound.current_primary() + "'")
	_tp(Vector3(0, 0, 1050)) # city centre
	await _wait_s(3.0)
	var city_dist := sound.water_distance()
	var city_att := sound.waves_attenuation_db()
	_log_line("LIVING-PROBE: in city water_dist=%.0f m att=%.1f dB" % [city_dist, city_att])
	_check("waves fully faded in the city (dist 400 m)", city_dist >= 350.0, "dist=%.0f" % city_dist)
	_check("waves attenuation -45 dB in the city", city_att <= -44.0, "att=%.1f dB" % city_att)
	# --- dawn: everything returns ---
	day_night.set_time(7.0)
	await _wait_s(2.0)
	_check("07:00 is day again", not day_night.is_night())
	_check("stalkers cleared at dawn", npcs.stalker_count() == 0)
	_check("danger cleared at dawn", not day_night.danger_active())
	_check("beach people back at dawn", (npcs.get("_beach_root") as Node3D).visible)
	_check("shop sign OPEN again at dawn", sign != null and sign.text == "OPEN",
		"got '" + (sign.text if sign != null else "?") + "'")
	_check("moon hidden again at dawn", moon != null and not moon.visible)
	_finish()

func _tp(xz: Vector3) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, 0.0)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _finish() -> void:
	_log_line("LIVING-PROBE: DONE pass=%d fail=%d" % [_pass, _fail])
	if _log != null:
		_log.close()
	get_tree().quit()
