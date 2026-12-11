extends Node

# v0.6.0 Phase 4 probe: build the world (High), play all 6 missions
# through the REAL hooks (try_interact / teleport-collect / reach), and
# screenshot each effect the moment it fires. Effect lifetimes are
# 1.2-2.2 s, so effect shots use _shot_fx (1 frame, no extra waits) —
# the runner's normal 2-frame _shot would let the burst die first.
# Run: xvfb-run ... Godot --path . --resolution 1920x1080
#   --rendering-driver opengl3 res://tests/probe_effects.tscn
# Saves screenshots/v060_phase4_fx_<name>.png, logs tests/probe_effects.log.

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _shot_fx(name: String) -> void:
	# ONE frame only, on purpose: at VM fps one frame is ~1 s of sim
	# time, so the effect is mid-flight (burst 2.0-2.2 s, banner holds
	# 1.4 s). A second frame would let the burst die first.
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/v060_phase4_fx_%s.png" % name
	img.save_png(path)
	_log("FXPROBE: shot saved ", path)

func _spawn(x: float, z: float, yaw: float, pitch: float = -0.02) -> void:
	var pos := Vector3(x, world.ground_height(x, z) + 2.0, z)
	player.spawn_at(pos, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_effects.log", FileAccess.WRITE)
	_log("FXPROBE: started")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	world.quality = 2
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("FXPROBE: BUILD TIMEOUT after 300s")
			break
	_log("FXPROBE: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	world.apply_quality(2)
	hud._highlight_quality(2)
	hud.set_touch_ui(true)
	var fx: MissionEffects = world.missions.effects
	_log("FXPROBE: effects node=" + str(fx != null) + " quality=" + str(fx.quality if fx != null else -1)
		+ " burst=" + str(fx._burst != null if fx != null else false)
		+ " confetti=" + str(fx._confetti != null if fx != null else false)
		+ " ring=" + str(fx._ring != null if fx != null else false)
		+ " sounds=" + str(fx._sounds.keys() if fx != null else []))
	await _wait_s(2.0)

	# 1. Welcome: talk to Rahim (10,1020). Completing it fires the
	# DELIVERY accept burst at Karim + banner (logged, 1.5 km away).
	_spawn(10, 1024, 0.0)
	await _wait_s(1.5)
	world.missions.try_interact()
	await _wait_s(1.0)
	_log("FXPROBE: welcome ", "PASS" if world.missions.active_idx == 1 else "FAIL", " active_idx=", world.missions.active_idx)
	hud.hide_dialogue()

	# 2. Accept effect, staged at Karim: stand 6 m SOUTH of him and
	# face north (yaw 0), so Karim + the burst + ring + "New Mission!"
	# text are all in frame. (First probe faced NW with yaw 0.78, so
	# the burst was off-frame left and only the ring edge showed.)
	_spawn(300, 1526, 0.0)
	await _wait_s(1.0)
	var karim_pos := Vector3(300, world.ground_height(300, 1520), 1520)
	fx.accept_burst(karim_pos, "Village Delivery")
	hud.show_banner("✦ New Mission: Village Delivery")
	hud.pulse_mission_tracker()
	await _shot_fx("accept")

	# 3. Progress effect (real hook): talk to Karim -> parcel puff,
	# 4 m ahead in frame. NOTE: try_interact only reaches 4.5 m (XZ),
	# so the player must stand 4 m from Karim, not 6 — the second
	# probe run stood 6 m away and the talk silently failed
	# (parcel=false, delivery FAIL, everything after it cascaded).
	# Karim is SOUTH of the player here, so face south (yaw 3.14).
	_spawn(300, 1524, 3.14)
	await _wait_s(1.0)
	world.missions.try_interact()
	await _shot_fx("progress_parcel")
	_log("FXPROBE: parcel=", world.missions.parcel, " progress=", world.missions.progress)
	hud.hide_dialogue()

	# 4. Complete effect (real hook): talk to Jamal -> big burst +
	# confetti 3 m ahead of the player + "Mission Complete!" banner.
	# Jamal is SOUTH of the player here: 4 m away (talk range), yaw 3.14.
	_spawn(2700, 504, 3.14)
	await _wait_s(1.0)
	world.missions.try_interact()
	await _shot_fx("complete_delivery")
	_log("FXPROBE: delivery ", "PASS" if world.missions.active_idx == 2 else "FAIL", " active_idx=", world.missions.active_idx)
	hud.hide_dialogue()

	# 5. Herb +1 (real hook): teleport onto herb 1, let it collect,
	# then re-fire the puff at the herb so the camera catches it.
	var herb0: Vector3 = world.missions._herbs[0]["pos"]
	_spawn(herb0.x, herb0.z, 0.0)
	await _wait_s(1.5)
	_log("FXPROBE: herbs_collected=", world.missions.herbs_collected, "/5")
	# Step back 5 m so the herb + puff are in frame, then re-fire.
	_spawn(herb0.x, herb0.z + 5.0, 0.0)
	await _wait_s(1.0)
	fx.progress_puff(herb0, "Herb +1  1/5")
	hud.pulse_mission_tracker()
	await _shot_fx("herb_plus1")
	# Collect the remaining 4 herbs (real hook, no shots).
	for i in range(1, world.missions._herbs.size()):
		var hp: Vector3 = world.missions._herbs[i]["pos"]
		_spawn(hp.x, hp.z, 0.0)
		await _wait_s(1.2)
	_log("FXPROBE: herbs ", "PASS" if world.missions.active_idx == 3 else "FAIL",
		" collected=", world.missions.herbs_collected, " active_idx=", world.missions.active_idx)

	# 6. Peak complete (real hook): burst fires 3 m ahead of the
	# player (south, down the valley). One frame, then the shot —
	# extra frames would let the 2.2 s burst die at VM fps.
	_spawn(500, -3400, 3.14, -0.20)
	await _shot_fx("peak_complete")
	_log("FXPROBE: peak ", "PASS" if world.missions.active_idx == 4 else "FAIL", " active_idx=", world.missions.active_idx)

	# 7. Lighthouse complete (real hook). Let the player settle 1.2 s
	# first (the first probe shot 2 frames after the teleport, with
	# the camera still buried in the beach sand).
	_spawn(-1750, 2950, 0.0)
	await _wait_s(1.2)
	await _shot_fx("lighthouse_complete")
	_log("FXPROBE: lighthouse ", "PASS" if world.missions.active_idx == 5 else "FAIL", " active_idx=", world.missions.active_idx)

	# 8. Market: stall progress puff (staged, the real one fired on the
	# _process tick before the camera could catch it), then well
	# complete (real hook). Stand 6 m south of each, face north.
	_spawn(2860, 1140, 0.0)
	await _wait_s(1.2)
	_log("FXPROBE: stall_done=", world.missions.market_stall_done)
	_spawn(2860, 1146, 0.0)
	await _wait_s(1.0)
	fx.progress_puff(Vector3(2860, world.ground_height(2860, 1140), 1140), "Stall +1  1/2")
	await _shot_fx("market_stall")
	_spawn(2900, 1206, 0.0)
	await _shot_fx("market_complete")
	_log("FXPROBE: market ", "PASS" if world.missions.is_all_done() else "FAIL",
		" active_idx=", world.missions.active_idx, " all_done=", world.missions.is_all_done())

	# 9. Low quality scaling: counts drop, confetti skipped. Burst
	# fired 6 m ahead of the player (facing north) so it is in frame.
	world.apply_quality(0)
	_log("FXPROBE: Low quality effects.quality=", fx.quality, " scale=", fx._scale)
	fx.complete_burst(player.global_position + Vector3(0, 0, -6), "Low test")
	_log("FXPROBE: Low burst amount=", fx._burst.amount, " (High was 60) confetti emitting=", fx._confetti.emitting)
	await _shot_fx("low_quality")
	world.apply_quality(2)
	_log("FXPROBE: restored High, effects.quality=", fx.quality)

	_log("FXPROBE: all missions done=", world.missions.is_all_done())
	_log("FXPROBE: DONE")
	_logf.close()
	get_tree().quit()
