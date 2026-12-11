# RAKIB OPEN WORLD — boot / flow: home -> loading -> play -> pause -> home.
# Owns the Player spawn, save/load, pause, and touch-UI detection.
class_name Main
extends Node

@onready var world: World = $World
@onready var player: Player = $Player
@onready var hud: HUD = $HUD
@onready var home: Home = $Home

var _playing: bool = false
var _paused: bool = false
var _built: bool = false
# v0.9.0 Update 1 (Worker 5): real-recording sound base. The Sound node
# is created here and fed the player's zone once per frame; nothing
# else in Main knows about sound.
var sound: SoundSystem = null
# v0.9.0 Update 2 (Worker 4): living world. DayNight is created here
# and wired to the built world after _on_play_requested; it drives
# the sun/moon, sky, water light, NPC daily life and night danger.
var day_night: DayNight = null
var _water_timer := 0.0
# v0.9.0 Update 3 (Worker 3): cinematic camera — mission sweeps +
# the live 3D home orbit. Created here (a 3D node needs a 3D parent),
# handed to Missions once the world exists.
var cinematic: CinematicCamera = null
# v0.9.0 Update 4: cars — CarManager spawns the 4 drivable cars,
# owns enter/exit + the drive UI + the bridge deck. Created here,
# set up once the world is built (it needs real ground heights).
var car_manager: CarManager = null

# v1.0.0 Final (Worker 5): recursive node-type count for the BOOT
# proof line above (proves no Terrain3D / heavy node exists at boot).
func _count_nodes_of_type(root: Node, type_name: String) -> int:
	var n := 0
	for c in root.get_children():
		if c.get_class() == type_name:
			n += 1
		n += _count_nodes_of_type(c, type_name)
	return n

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	sound = SoundSystem.new()
	sound.name = "Sound"
	add_child(sound)
	day_night = DayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	cinematic = CinematicCamera.new()
	cinematic.name = "Cinematic"
	add_child(cinematic)
	cinematic.setup(player, world)
	car_manager = CarManager.new()
	car_manager.name = "CarManager"
	add_child(car_manager)
	print("LOADTIME: Main._ready systems built ms=", Time.get_ticks_msec() - t0)
	# v1.0.0 Final (Worker 5): REAL LOADING — boot proof. The boot
	# scene (scenes/main.tscn) is LIGHT by design: it instantiates
	# the empty World node, the Player, the HUD and the Home UI and
	# NOTHING else. No Terrain3D node, no terrain data, no GLBs,
	# no NPCs, no cars, no sounds are loaded at boot — the world
	# is built on demand in _on_play_requested, in stages, with
	# the loading screen alive throughout. This line is the probe's
	# boot check (tests/probe_loading.gd asserts the same counts).
	print("BOOT: light boot — world children=", world.get_child_count(),
		" built=", world.built, " terrain_data=", world.terrain_data,
		" terrain_nodes=", _count_nodes_of_type(world, "Terrain3D"),
		" ms=", Time.get_ticks_msec() - t0)
	hud.bind(player, world, self)
	hud.visible = false
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	home.play_requested.connect(_on_play_requested)
	home.quality_changed.connect(_on_quality_changed)
	home.texture_quality_changed.connect(_on_texture_quality_changed) # v0.9.0 U3 W4
	home.booster_changed.connect(_on_booster_changed) # v0.6.0 Phase 6
	# v1.0.0 Final (Worker 4): extra phone settings from Home.
	home.extra_changed.connect(_on_extra_changed)
	# v1.0.0 Final (Worker 5): sound settings from Home (music /
	# ambient volume + music mute — SoundSystem had the setters
	# and persistence for months with no UI at all).
	home.sound_changed.connect(_on_sound_changed)
	if sound != null:
		home.set_sound(sound.music_volume, sound.ambient_volume, sound.music_muted)
	home.show_menu(SaveSystem.has_save())
	# Home/loading always render at full resolution: the Booster's
	# dynamic scale is parked while the menu is up (World.menu_mode)
	# and the scale is forced back to 1.0 (see quit_to_home).
	world.menu_mode = true
	get_viewport().scaling_3d_scale = 1.0
	print("LOADTIME: Main._ready done ms=", Time.get_ticks_msec() - t0)
	# Touch UI: on Android always; on PC only if the user ticks it.
	var want_touch := OS.has_feature("android") or DisplayServer.is_touchscreen_available()
	if want_touch:
		hud.set_touch_ui(true)

func _process(_delta: float) -> void:
	# v1.0.0 Final (Worker 4): do not run while paused — Main is
	# INHERIT (it must stay pausable: its children World/Player/
	# DayNight/CarManager freeze with it) so this guard is the
	# pause behaviour for Main itself. (HUD owns the pause toggle
	# now: it is PROCESS_MODE_ALWAYS, Main is not.)
	if _paused:
		return
	# v0.9.0 Update 1 (Worker 5): zone-based ambience + footsteps.
	# SoundSystem only acts when the zone changes, so the zone call
	# is cheap; footsteps follow the player's planar speed every frame.
	if _playing and world.built and sound != null:
		var z := world.zone_at_player()
		sound.update_zone(z)
		sound.update_movement(player.speed_now, SoundSystem.is_road_zone(z))
		# v0.9.0 Update 2: wave proximity, ~once per second (terrain
		# sampling 8 directions x 20 steps is too much per frame).
		_water_timer += _delta
		if _water_timer >= 1.0:
			_water_timer = 0.0
			var pp := player.global_position
			var in_water := world.ground_height(pp.x, pp.z) < 0.5
			sound.update_water_proximity(_distance_to_water(pp), in_water)

# Distance (m) to the nearest point where the terrain dips below sea
# level: sample 8 directions in 20 m steps out to 400 m. Returns 400
# when no water is found in range (waves fully faded by then).
func _distance_to_water(pp: Vector3) -> float:
	if world.ground_height(pp.x, pp.z) < 0.5:
		return 0.0
	for step in range(1, 21):
		var r := float(step) * 20.0
		for k in 8:
			var a := float(k) * TAU / 8.0
			var x := pp.x + cos(a) * r
			var z := pp.z + sin(a) * r
			if world.ground_height(x, z) < 0.5:
				return r
	return 400.0

func _on_quality_changed(q: int) -> void:
	if world.built:
		world.apply_quality(q)
	else:
		world.quality = q

# v0.9.0 Update 3 (W4): texture quality from the home screen.
func _on_texture_quality_changed(q: int) -> void:
	if world.built:
		world.apply_texture_quality(q)
	else:
		world.texture_quality = q

# v0.6.0 Phase 6: FPS Booster toggle from the home screen.
func _on_booster_changed(b: bool) -> void:
	if world.built:
		world.set_fps_booster(b)
	else:
		world.fps_booster = b

# v1.0.0 Final (Worker 4): extra phone settings from Home/HUD.
# Stored on World (applied now if built, else at build end).
func _on_extra_changed(key: String, value: int) -> void:
	match key:
		"shadow":
			world.shadow_quality = value
			if world.built:
				world.set_shadow_quality(value)
		"clouds":
			world.cloud_density = value
			if world.built:
				world.set_cloud_density(value)
		"npc":
			world.npc_density = value
			if world.built:
				world.set_npc_density(value)
		"draw":
			world.draw_distance = value
			if world.built:
				world.set_draw_distance(value)
	SaveSystem.save_extra_settings({
		"shadow": world.shadow_quality, "clouds": world.cloud_density,
		"npc": world.npc_density, "draw": world.draw_distance})

# v1.0.0 Final (Worker 5): sound settings from Home/HUD.
# SoundSystem persists them itself (sound/settings.cfg).
func _on_sound_changed(key: String, value: Variant) -> void:
	if sound == null:
		return
	match key:
		"music_volume":
			sound.set_music_volume(float(value))
		"ambient_volume":
			sound.set_ambient_volume(float(value))
		"music_muted":
			sound.set_music_muted(bool(value))

func _on_play_requested(continue_save: bool) -> void:
	# v1.0.0 Final (Worker 4): leaving the menu un-parks the
	# Booster and the render scale — play uses the real settings.
	world.menu_mode = false
	var t_play := Time.get_ticks_msec()
	# v0.9.0 U3: leaving the menu ends any home orbit + picture mode.
	if cinematic != null:
		cinematic.stop()
	home.set_cinematic_3d(false)
	home.show_loading()
	if not _built:
		world.build_progress.connect(_on_build_progress)
		await world.build(player, hud)
		print("LOADTIME: first build awaited ms=", Time.get_ticks_msec() - t_play)
		# v1.0.0 Final (Worker 5): the LAST two load stages run
		# here, with their own progress text — the old code did
		# them silently after build() returned "Ready", so the
		# bar sat at 100% while cars + day/night still loaded.
		# Each stage gets an awaited frame so the loading screen
		# paints its new text before the (synchronous) setup runs.
		# v0.9.0 Update 4: cars park on the city street once the
		# terrain exists (ground heights must be real). The garage
		# pick parks closest to spawn.
		# v1.0.0 Final (Worker 5): cars/sounds/Ready go through
		# World.emit_load_progress so they travel the same
		# build_progress signal as the World stages (see world.gd).
		world.emit_load_progress(0.93, "Loading cars...")
		await get_tree().process_frame
		car_manager.setup(world, player, hud, self, home.selected_car_id())
		# v0.9.0 Update 2: day/night cycle starts once the world (sun,
		# sky, water, clouds, NPCs) exists.
		world.emit_load_progress(0.97, "Loading sounds...")
		await get_tree().process_frame
		day_night.setup(world, player, world.npcs, sound, hud)
		world.emit_load_progress(1.0, "Ready")
		# v1.0.0 Final (Worker 5): _built flips ONLY here — after
		# the cars + sounds stages, not after build() returns.
		# The old order set it before those stages, so anything
		# polling _built (probes, HUD) saw "done" while the bar
		# still sat at 0.93 on "Loading cars..." (probe run 1).
		_built = true
		# v0.9.0 U3: the cinematic camera now has a real world to
		# sweep — hand it to Missions for accept/complete sweeps.
		if world.missions != null:
			world.missions.cinematic = cinematic
	else:
		# Re-entering after a quit-to-home: honour a changed garage
		# pick by re-parking (no duplicate cars).
		car_manager.repark(home.selected_car_id())
	var spawn := ZoneLogic.city_spawn()
	var yaw := 0.0
	var q := home.quality
	var booster := home.fps_booster # v0.6.0 Phase 6
	var tex_q: int = home.texture_quality # v0.9.0 U3 W4
	if continue_save and SaveSystem.has_save():
		var s := SaveSystem.load_game()
		spawn = s.get("position", spawn)
		yaw = float(s.get("yaw", 0.0))
		q = int(s.get("quality", q))
		booster = bool(s.get("fps_booster", booster))
		tex_q = int(s.get("texture_quality", tex_q))
		if world.missions != null:
			world.missions.load_state(s.get("missions", {}))
		# v0.9.0 Update 3: restore the saved time of day (resume used
		# to restart at 10:00 every time). day_night.setup() ran above
		# on first build; on later resumes it is already set up.
		day_night.set_time(float(s.get("time_hour", 10.0)))
	spawn.y = world.ground_height(spawn.x, spawn.z) + 2.0
	player.spawn_at(spawn, yaw)
	world.apply_quality(q)
	world.apply_texture_quality(tex_q)
	world.set_fps_booster(booster)
	# v1.0.0 Final (Worker 4): extras after quality/booster, so an
	# explicit override (e.g. shadows Off) is not clobbered by them.
	world._apply_extra_settings()
	home.set_booster(booster)
	hud._highlight_quality(q)
	home.hide_all()
	hud.visible = true
	player.controls_enabled = true
	_playing = true
	if OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.set_touch_ui(OS.has_feature("android") or DisplayServer.is_touchscreen_available() or home.touch_wanted())
	hud.show_zone(world.zone_at_player())
	# v0.9.0 U4: the garage-picked car is parked beside spawn.
	var welcome := "Welcome to Rakib Open World — " + ZoneLogic.zone_name(world.zone_at_player())
	if car_manager != null and home.selected_car_id() != "":
		welcome += " • Your " + home.selected_car + " is parked beside you — press E / GET IN"
	hud.show_toast(welcome)

func _on_build_progress(step: String, frac: float) -> void:
	home.set_progress(frac, step)

func _unhandled_input(event: InputEvent) -> void:
	# v1.0.0 Final (Worker 4): the pause toggle moved to HUD
	# (HUD is PROCESS_MODE_ALWAYS, so it still receives input while
	# the tree is paused; Main is INHERIT and would be deaf when
	# paused — the old code could pause but never resume, and the
	# pause-panel buttons were dead for the same reason). Main keeps
	# only the inputs that are valid while unpaused.
	if event.is_action_pressed("interact") and _playing and not _paused:
		hud._on_interact_pressed()
	if event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _playing and not _paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func pause_game() -> void:
	if not _playing or _paused:
		return
	_paused = true
	get_tree().paused = true
	player.controls_enabled = false
	hud.set_pause_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func resume_game() -> void:
	if not _paused:
		return
	_paused = false
	get_tree().paused = false
	# v0.9.0 U4: if the player was driving, the PLAYER stays
	# disabled — the car owns input until they exit it.
	player.controls_enabled = not (car_manager != null and car_manager.driving)
	hud.set_pause_visible(false)
	if not OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func save_and_home() -> void:
	# v0.9.0 U4: step out of the car first so the save stores the
	# player's real on-foot position (not the hidden in-car one).
	if car_manager != null and car_manager.driving:
		car_manager.exit_car()
	_save_now()
	quit_to_home()

func quit_to_home() -> void:
	if car_manager != null and car_manager.driving:
		car_manager.exit_car()
	_paused = false
	_playing = false
	get_tree().paused = false
	player.controls_enabled = false
	hud.visible = false
	hud.set_pause_visible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	home.show_menu(SaveSystem.has_save())
	# v1.0.0 Final (Worker 4): back on the menu — park the Booster
	# and restore full render scale so home/loading are always sharp.
	world.menu_mode = true
	get_viewport().scaling_3d_scale = 1.0
	# v0.9.0 U3: the world is built now, so the menu backdrop becomes
	# the live 3D orbit instead of the Ken Burns pictures.
	if _built and cinematic != null:
		home.set_cinematic_3d(true)
		cinematic.start_home_orbit(player.global_position, 600.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _playing and player != null:
			if car_manager != null and car_manager.driving:
				car_manager.exit_car()
			_save_now()

# v0.9.0 Update 3: the ONE save path — passes the current time of
# day so it is restored on load. The -1.0 / -1 settings args keep
# the existing authoritative-settings behaviour (save_game only
# fills missing settings keys); the time arg is always explicit.
func _save_now() -> void:
	var t := -1.0
	if day_night != null:
		t = day_night.hour()
	SaveSystem.save_game(player.global_position, player.yaw, world.zone_at_player(), world.quality, world.missions.save_state() if world.missions != null else {}, world.fps_booster, -1.0, -1, -1, t)
