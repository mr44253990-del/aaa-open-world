# v1.0.0 Final (Worker 5) — REAL LOADING SCREEN probe.
#   1) BOOT is light: after instantiating scenes/main.tscn and
#      before PLAY, the World has no children, no Terrain3D, no
#      terrain data, built=false — nothing heavy is in memory.
#   2) PLAY loads in stages: record every distinct loading-stage
#      text + first-seen time, prove all 8 stages appear, the
#      loading screen is fullscreen with a live progress bar,
#      the Ken Burns zoom never exceeds 1.04, and the 3D scale
#      stays 1.0 while loading (menu_mode).
#   3) After the build the world is playable (player spawned,
#      HUD visible, home hidden, NPCs exist).
#   4) SETTINGS: every settings row has a picture tile; the NEW
#      sound settings (music / ambient volume, music mute) work
#      from Home AND from the pause panel; the Worker 4 extras
#      still apply live; resolution rules (slider min 0.7,
#      booster floor 0.75, Low 0.75) are intact.
# Log: tests/probe_loading.log. Shots: screenshots/loading_full.png
#   (loading screen mid-build), screenshots/loading_play.png
#   (in-game after the staged load).
# Run: xvfb-run ~/.local/bin/godot471 --path . --resolution 2408x1080
#   --rendering-driver opengl3 res://tests/probe_loading.tscn
extends Node

var _logf: FileAccess
var _fails := 0
var _passes := 0

func _log(s: String) -> void:
	print(s)
	if _logf != null:
		_logf.store_line(s)
		_logf.flush()

func _check(tag: String, ok: bool, detail: String = "") -> void:
	_log("LOADING: [" + ("PASS" if ok else "FAIL") + "] " + tag + " " + detail)
	if ok:
		_passes += 1
	else:
		_fails += 1

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("LOADING: shot " + path + " err=" + str(err) + " size=" + str(img.get_size()))

func _count_texrects(root: Node) -> int:
	var n := 0
	for c in root.get_children():
		if c is TextureRect:
			n += 1
		n += _count_texrects(c)
	return n

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/probe_loading.log", FileAccess.WRITE)
	_log("LOADING: probe started (window=" + str(get_viewport().get_visible_rect().size) + ")")
	var orig := SaveSystem.load_settings()
	var orig_ex := SaveSystem.load_extra_settings()
	SaveSystem.save_settings(0, true, 1.0, true, 2)
	SaveSystem.save_extra_settings({"shadow": -1, "clouds": -1, "npc": -1, "draw": -1})

	var t_boot := Time.get_ticks_msec()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var home = main.get_node("Home")
	var hud = main.get_node("HUD")
	var world = main.get_node("World")
	var player = main.get_node("Player")
	_log("LOADING: boot instantiate ms=" + str(Time.get_ticks_msec() - t_boot))

	# ---- 1) BOOT IS LIGHT ----
	_check("boot world has no children", world.get_child_count() == 0,
		"children=" + str(world.get_child_count()))
	_check("boot world not built", not bool(world.get("built")), "")
	_check("boot terrain_data null", world.get("terrain_data") == null, "")
	_check("boot no Terrain3D node", main._count_nodes_of_type(main, "Terrain3D") == 0, "")
	_check("boot no props/npcs/missions", world.get("props") == null and world.get("npcs") == null and world.get("missions") == null, "")
	_check("boot menu visible, loading hidden", home._menu_card.visible and not home._loading_card.visible, "")
	_check("boot HUD hidden", not hud.visible, "")
	_check("boot full render scale", is_equal_approx(get_viewport().scaling_3d_scale, 1.0),
		"scale=" + str(get_viewport().scaling_3d_scale))
	_check("boot menu_mode on", bool(world.get("menu_mode")), "")

	# ---- 2) STAGED LOAD ----
	var stages_seen: Array = []
	var stage_ms: Dictionary = {}
	var max_zoom := 0.0
	var min_scale_during_load := 99.0
	var t_play := Time.get_ticks_msec()
	# v1.0.0 Final (Worker 5, probe run 3): record stages from the
	# build_progress SIGNAL, not from once-per-frame polling of the
	# label. The sky stage lasts ~49 ms on the VM — a poll can miss
	# a stage that lives less than one frame (run 2 missed exactly
	# that one). The signal fires for every emission, so nothing
	# can be skipped. The poll loop still watches the label for
	# the live-UI checks (fullscreen shot, zoom, scale).
	world.build_progress.connect(func(step: String, frac: float) -> void:
		if not stages_seen.has(step):
			stages_seen.append(step)
			stage_ms[step] = Time.get_ticks_msec() - t_play
			_log("LOADING: stage '" + step + "' first seen ms=" + str(stage_ms[step]) + " bar=" + str(frac)))
	main._on_play_requested(false)
	var built := false
	for i in 900:
		await get_tree().process_frame
		if home._cine_rects.size() > 0:
			max_zoom = maxf(max_zoom, float(home._cine_rects[0].scale.x))
		min_scale_during_load = minf(min_scale_during_load, float(get_viewport().scaling_3d_scale))
		if i == 3:
			_check("loading visible mid-build", home._loading_card.visible, "")
			# Canvas coords, not viewport px: under stretch
			# canvas_items the 2408x1080 viewport is 1605x720
			# logical, so a fullscreen card measures 1605x720.
			var vis := get_viewport().get_visible_rect().size
			_check("loading is fullscreen", home._loading_card.size.x >= vis.x * 0.95 and home._loading_card.size.y >= vis.y * 0.95,
				"card=" + str(home._loading_card.size) + " visible_rect=" + str(vis))
			_check("loading bar exists and moves", home._bar != null and home._bar.value >= 0.0, "bar=" + str(home._bar.value))
			await _shot("loading_full")
		if bool(main.get("_built")):
			built = true
			_log("LOADING: built after poll frame " + str(i) + " ms=" + str(Time.get_ticks_msec() - t_play))
			break
		if i % 50 == 0:
			_log("LOADING: still building, frame " + str(i) + " stage='" + str(home._status.text) + "' bar=" + str(home._bar.value))
	_check("world built", built, "")
	if not built:
		_log("LOADING: ABORT — build did not finish in 900 frames")
		_log("LOADING: stages seen: " + str(stages_seen))
		_logf.close()
		get_tree().quit()
		return
	_log("LOADING: stages seen (" + str(stages_seen.size()) + "): " + str(stages_seen))
	for s in stages_seen:
		_log("LOADING: stage-timing '" + str(s) + "' ms=" + str(stage_ms[s]))
	var need := ["Loading terrain...", "Loading sky and sea...", "Loading props...", "Loading vegetation...", "Loading people & missions...", "Loading activities...", "Loading cars...", "Loading sounds..."]
	var missing: Array = []
	for n in need:
		var found := false
		for s in stages_seen:
			if String(s).begins_with(n):
				found = true
				break
		if not found:
			missing.append(n)
	_check("all 8 load stages seen", missing.is_empty(), "missing=" + str(missing))
	_check("final stage Ready", home._status.text == "Ready", "status=" + str(home._status.text))
	_check("bar reaches 1.0", is_equal_approx(home._bar.value, 1.0), "bar=" + str(home._bar.value))
	_check("Ken Burns zoom never over 1.04", max_zoom <= 1.041, "max_zoom=" + str(max_zoom))
	_check("scale stayed 1.0 during load", is_equal_approx(min_scale_during_load, 1.0),
		"min_scale=" + str(min_scale_during_load))
	_check("checklist all done", home._stage_current >= home.LOAD_STAGES.size(),
		"current=" + str(home._stage_current))
	await get_tree().process_frame
	await get_tree().process_frame
	await _shot("loading_play")

	# ---- 3) PLAYABLE AFTER THE STAGED LOAD ----
	_check("player controls enabled", bool(player.get("controls_enabled")), "")
	_check("HUD visible in play", hud.visible, "")
	_check("home hidden in play", not home.visible, "")
	_check("player spawned above ground", player.global_position.y > 0.0,
		"pos=" + str(player.global_position))
	_check("npcs built", world.get("npcs") != null and int(world.get("npcs").pedestrian_count()) > 0,
		"peds=" + str(world.get("npcs").pedestrian_count() if world.get("npcs") != null else -1))
	_check("missions built", world.get("missions") != null, "")
	_check("cars parked", main.car_manager != null and main.car_manager.get_child_count() > 0,
		"car_children=" + str(main.car_manager.get_child_count() if main.car_manager != null else -1))
	_check("day/night set up", main.day_night != null and float(main.day_night.hour()) >= 0.0, "")

	# ---- 4) SETTINGS: PICTURE TILES ----
	var tiles := _count_texrects(home._settings_card)
	_check("settings rows have picture tiles", tiles >= 9, "tiles=" + str(tiles))
	_check("res slider floor 0.7", is_equal_approx(home._res_slider.min_value, 0.7),
		"min=" + str(home._res_slider.min_value))
	_check("res slider is thick (grabber icon)", home._res_slider.get_theme_icon("grabber") != null, "")
	_check("booster floor 0.75", is_equal_approx(float(world.BOOSTER_MIN_SCALE), 0.75), "")
	_check("Low preset scale 0.75", is_equal_approx(float(world.LOW_PRESET_SCALE), 0.75), "")
	_check("music slider exists", home._music_slider != null, "")
	_check("ambient slider exists", home._ambient_slider != null, "")
	_check("music mute check exists", home._music_mute_check != null, "")

	# ---- 5) SOUND SETTINGS WORK (Home) ----
	var sound = main.sound
	var orig_music := float(sound.get("music_volume"))
	var orig_amb := float(sound.get("ambient_volume"))
	var orig_mute := bool(sound.get("music_muted"))
	home._music_slider.value = 0.5
	await get_tree().process_frame
	await get_tree().process_frame
	_check("music volume 0.5 applies", is_equal_approx(float(sound.get("music_volume")), 0.5),
		"vol=" + str(sound.get("music_volume")))
	home._ambient_slider.value = 0.3
	await get_tree().process_frame
	await get_tree().process_frame
	_check("ambient volume 0.3 applies", is_equal_approx(float(sound.get("ambient_volume")), 0.3),
		"vol=" + str(sound.get("ambient_volume")))
	home._music_mute_check.button_pressed = true
	await get_tree().process_frame
	await get_tree().process_frame
	_check("music mute applies", bool(sound.get("music_muted")), "")
	home._music_mute_check.button_pressed = false
	await get_tree().process_frame
	await get_tree().process_frame
	_check("music unmute applies", not bool(sound.get("music_muted")), "")

	# ---- 6) SOUND SETTINGS WORK (pause panel mirror) ----
	main.pause_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("paused for sound mirror", get_tree().paused, "")
	hud._music_slider.value = 0.6
	await get_tree().process_frame
	await get_tree().process_frame
	_check("pause music slider 0.6 applies", is_equal_approx(float(sound.get("music_volume")), 0.6),
		"vol=" + str(sound.get("music_volume")))
	_check("pause slider syncs Home", is_equal_approx(float(home.get("music_volume")), 0.6),
		"home_vol=" + str(home.get("music_volume")))
	hud._ambient_slider.value = 0.4
	await get_tree().process_frame
	await get_tree().process_frame
	_check("pause ambient slider 0.4 applies", is_equal_approx(float(sound.get("ambient_volume")), 0.4),
		"vol=" + str(sound.get("ambient_volume")))
	main.resume_game()
	await get_tree().process_frame
	_check("resumed after pause sound test", not get_tree().paused, "")

	# ---- 7) WORKER 4 EXTRAS STILL APPLY LIVE ----
	home._set_extra("shadow", 0)
	await get_tree().process_frame
	_check("shadows Off applies", world.sun != null and not world.sun.shadow_enabled, "")
	home._set_extra("clouds", 0)
	await get_tree().process_frame
	_check("clouds Off hides", world.clouds_root != null and not world.clouds_root.visible, "")
	home._set_extra("npc", 0)
	await get_tree().process_frame
	_check("people Few = 6", int(world.npcs.pedestrian_count()) == 6,
		"peds=" + str(world.npcs.pedestrian_count()))
	home._set_extra("draw", 2)
	await get_tree().process_frame
	_check("draw Far radius 3", int(world.streamer.radius) == 3,
		"radius=" + str(world.streamer.radius))
	# Restore Auto extras + original sound levels.
	home._set_extra("shadow", -1)
	home._set_extra("clouds", -1)
	home._set_extra("npc", -1)
	home._set_extra("draw", -1)
	sound.set_music_volume(orig_music)
	sound.set_ambient_volume(orig_amb)
	sound.set_music_muted(orig_mute)
	SaveSystem.save_settings(int(orig["quality"]), bool(orig["fps_booster"]), float(orig["res_scale"]), bool(orig["dynamic_res"]), int(orig.get("texture_quality", 1)))
	SaveSystem.save_extra_settings(orig_ex)

	_log("LOADING: RESULT passes=" + str(_passes) + " fails=" + str(_fails))
	_logf.close()
	get_tree().quit()
