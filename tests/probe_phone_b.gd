# v1.0.0 Final (Worker 4) — PHONE EVIDENCE probe B: full build +
# pause/settings/resolution behaviour at phone resolution.
# Slow: builds the real world (Low + Booster ON + Tex Low, the
# phone path). Run in background; progress goes to the log.
#   1) Loading screen shot mid-build (phone_b_loading.png)
#   2) In-game HUD shot at Low+Booster (phone_b_hud_low.png)
#   3) UI-vs-3D-scale: HUD text pixels at scale 1.0 vs 0.75
#      (screenshots phone_b_res100.png / phone_b_res75.png —
#      compared in Python; identical text = UI exempt from 3D scale)
#   4) Booster floor: force low-fps windows, scale must stop at 0.75
#   5) PAUSE TRAP: pause, then resume with a REAL pushed mouse
#      click on Resume + a REAL Esc action event (not direct calls)
#   6) Settings apply while paused: shadows / resolution slider /
#      textures / quality / extras, each checked on the live world
#      + in save.cfg; Home mirror checked too
#   7) Extras live effects: clouds hide/show, NPC counts 6/28,
#      streamer radius 1/3
# Log: tests/probe_phone_b.log. Shots: screenshots/phone_b_*.png
# Run: xvfb-run ~/.local/bin/godot471 --path . --resolution 2408x1080
#   --rendering-driver opengl3 res://tests/probe_phone_b.tscn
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
	_log("PHONE-B: [" + ("PASS" if ok else "FAIL") + "] " + tag + " " + detail)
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
	_log("PHONE-B: shot " + path + " err=" + str(err) + " size=" + str(img.get_size()))

func _find_button(root: Node, text: String) -> Button:
	for n in root.get_children():
		if n is Button and (n as Button).text == text:
			return n
		var b := _find_button(n, text)
		if b != null:
			return b
	return null

func _click_center(b: Button) -> void:
	# Viewport push_input wants VIEWPORT (physical) coordinates, but
	# Control.get_global_rect() is in CANVAS coordinates — with
	# stretch canvas_items at 2408x1080 the canvas is 1605x720
	# logical, so raw canvas coords click 2/3 of the way across the
	# screen and MISS the button. Map with the stretch factor
	# (viewport.size / visible_rect.size = 1.5x). No transform API
	# exposes it: get_canvas_transform() and
	# get_global_transform_with_canvas() both return IDENTITY here
	# (probe C proved it); probe C2 proved the mapping empirically
	# (hover at canvas*1.5 hits the button, raw canvas coords miss).
	var stretch := Vector2(get_viewport().size) / get_viewport().get_visible_rect().size
	var pos: Vector2 = b.get_global_rect().get_center() * stretch
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = true
	get_viewport().push_input(ev)
	ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = false
	get_viewport().push_input(ev)

func _press_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	ev = InputEventAction.new()
	ev.action = action
	ev.pressed = false
	Input.parse_input_event(ev)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/probe_phone_b.log", FileAccess.WRITE)
	_log("PHONE-B: probe started (window=" + str(get_viewport().get_visible_rect().size) + ")")
	var orig := SaveSystem.load_settings()
	var orig_ex := SaveSystem.load_extra_settings()
	# Phone path: Low + Booster ON + dynamic ON + Tex Low + Auto extras.
	SaveSystem.save_settings(0, true, 1.0, true, 2)
	SaveSystem.save_extra_settings({"shadow": -1, "clouds": -1, "npc": -1, "draw": -1})

	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var home = main.get_node("Home")
	var hud = main.get_node("HUD")
	var world = main.get_node("World")
	_check("home quality Low", int(home.get("quality")) == 0, "q=" + str(home.get("quality")))
	_check("home booster ON", bool(home.get("fps_booster")), "")
	_check("home tex Low", int(home.get("texture_quality")) == 2, "")

	# PLAY (not awaited): screenshot the loading screen mid-build.
	main._on_play_requested(false)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check("loading visible mid-build", home._loading_card.visible, "")
	await _shot("phone_b_loading")
	# Poll for build completion (VM frames are ~1 s; be patient).
	var built := false
	for i in 600:
		await get_tree().process_frame
		if bool(main.get("_built")):
			built = true
			_log("PHONE-B: built after poll frame " + str(i))
			break
		if i % 50 == 0:
			_log("PHONE-B: still building, frame " + str(i))
	_check("world built", built, "")
	if not built:
		_log("PHONE-B: ABORT — build did not finish in 600 frames")
		_logf.close()
		get_tree().quit()
		return
	await get_tree().process_frame
	await get_tree().process_frame
	_log("PHONE-B: scale after build=" + str(get_viewport().scaling_3d_scale)
		+ " booster_scale=" + str(world.get("booster_scale"))
		+ " menu_mode=" + str(world.get("menu_mode")))
	_check("menu_mode off in play", not bool(world.get("menu_mode")), "")
	await _shot("phone_b_hud_low")

	# 3) UI vs 3D scale — HUD text must be identical at 1.0 and 0.75.
	hud.set_graphics(0, 1.0, false, false, 2)
	await _shot("phone_b_res100")
	hud.set_graphics(0, 0.75, false, false, 2)
	_log("PHONE-B: scale now=" + str(get_viewport().scaling_3d_scale))
	await _shot("phone_b_res75")
	_check("res75 applied", is_equal_approx(get_viewport().scaling_3d_scale, 0.75),
		"scale=" + str(get_viewport().scaling_3d_scale))

	# 4) Booster floor: force low-fps 2 s windows, watch the steps.
	hud.set_graphics(0, 1.0, true, true, 2)
	await get_tree().process_frame
	var min_seen := 99.0
	for k in 6:
		world.set("_booster_frames", 2)
		world.set("_booster_last_ms", Time.get_ticks_msec() - 5000)
		await get_tree().process_frame
		await get_tree().process_frame
		var sc := float(world.get("booster_scale"))
		min_seen = minf(min_seen, sc)
		_log("PHONE-B: booster step " + str(k) + " scale=" + str(sc))
	_check("booster never below 0.75", min_seen >= 0.75 - 0.001, "min=" + str(min_seen))
	_check("booster parks at 0.75", is_equal_approx(float(world.get("booster_scale")), 0.75),
		"scale=" + str(world.get("booster_scale")))

	# 5) PAUSE TRAP with REAL input.
	_check("not paused before", not get_tree().paused, "")
	main.pause_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("paused after pause_game", get_tree().paused, "")
	_check("pause panel visible", hud._pause_wrap.visible, "")
	await _shot("phone_b_pause")
	# 5a: real mouse click on the X button while paused.
	var px := _find_button(hud._pause_wrap, "X")
	_check("pause X found", px != null, "")
	if px != null:
		# Wait for layout (a newly-shown panel reports (0,0) until
		# its container sorts — clicking the stale rect misses).
		for i in 10:
			await get_tree().process_frame
			if px.get_global_rect().position != Vector2.ZERO:
				break
		_log("PHONE-B: X rect=" + str(px.get_global_rect())
			+ " click pos=" + str(px.get_global_rect().get_center() * (Vector2(get_viewport().size) / get_viewport().get_visible_rect().size)))
		_click_center(px)
		await get_tree().process_frame
		await get_tree().process_frame
		_check("X click RESUMES while paused", not get_tree().paused,
			"paused=" + str(get_tree().paused))
	# 5b: real Esc action event toggles pause both ways. (State-aware:
	# the check is "paused flips", not an assumed direction — the
	# first probe-B run assumed the X click had failed and mis-read
	# both Esc checks.)
	var was_paused := get_tree().paused
	_press_action("pause")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("Esc toggles pause", get_tree().paused != was_paused,
		"was=" + str(was_paused) + " now=" + str(get_tree().paused))
	was_paused = get_tree().paused
	_press_action("pause")
	await get_tree().process_frame
	await get_tree().process_frame
	_check("Esc toggles back", get_tree().paused != was_paused,
		"was=" + str(was_paused) + " now=" + str(get_tree().paused))
	# 5c: real mouse click on Resume while paused.
	main.pause_game()
	await get_tree().process_frame
	var rb := _find_button(hud._pause_wrap, "Resume")
	_check("Resume found", rb != null, "")
	if rb != null:
		for i in 10:
			await get_tree().process_frame
			if rb.get_global_rect().position != Vector2.ZERO:
				break
		_log("PHONE-B: Resume rect=" + str(rb.get_global_rect())
			+ " click pos=" + str(rb.get_global_rect().get_center() * (Vector2(get_viewport().size) / get_viewport().get_visible_rect().size)))
		_click_center(rb)
		await get_tree().process_frame
		await get_tree().process_frame
		_check("Resume click RESUMES while paused", not get_tree().paused, "")

	# 6) Settings apply while PAUSED (the user's complaint).
	main.pause_game()
	await get_tree().process_frame
	_check("paused for settings test", get_tree().paused, "")
	hud._on_extra_pressed("shadow", 2) # Low shadows
	_check("shadows Low ON while paused", bool(world.get("sun").shadow_enabled)
		and is_equal_approx(world.get("sun").directional_shadow_max_distance, 300.0),
		"enabled=" + str(world.get("sun").shadow_enabled))
	hud._on_extra_pressed("shadow", 1) # Off
	_check("shadows Off while paused", not bool(world.get("sun").shadow_enabled), "")
	# Resolution slider needs Booster OFF to own the scale.
	hud._on_booster_toggled(false)
	_check("booster off while paused", not bool(world.get("fps_booster")), "")
	hud._on_res_slider_changed(0.8)
	_check("slider 0.8 applies while paused",
		is_equal_approx(get_viewport().scaling_3d_scale, 0.8),
		"scale=" + str(get_viewport().scaling_3d_scale))
	hud._on_res_slider_changed(0.7)
	_check("slider floor 0.7 applies",
		is_equal_approx(get_viewport().scaling_3d_scale, 0.7),
		"scale=" + str(get_viewport().scaling_3d_scale))
	hud._on_tex_pressed(2)
	_check("textures Low while paused", hud.get("_gfx_texture_quality") == 2, "")
	hud._on_quality_pressed(0)
	_check("quality Low while paused", hud.get("_gfx_quality") == 0
		and is_equal_approx(hud.get("_gfx_res_scale"), 0.75),
		"res=" + str(hud.get("_gfx_res_scale")))
	_check("home mirrors quality", int(home.get("quality")) == 0, "q=" + str(home.get("quality")))
	var ex_now := SaveSystem.load_extra_settings()
	_check("extras saved", int(ex_now["shadow"]) == 0, "shadow=" + str(ex_now["shadow"]))
	# 7) Extras live effects.
	hud._on_extra_pressed("clouds", 1) # Off
	_check("clouds Off hides", not bool(world.get("clouds_root").visible), "")
	hud._on_extra_pressed("clouds", 3) # Full
	_check("clouds Full shows all", bool(world.get("clouds_root").visible), "")
	hud._on_extra_pressed("npc", 1) # Few = 6
	_check("NPC Few = 6", int(world.get("npcs").pedestrian_count()) == 6,
		"n=" + str(world.get("npcs").pedestrian_count()))
	hud._on_extra_pressed("npc", 3) # Many = 28
	_check("NPC Many = 28", int(world.get("npcs").pedestrian_count()) == 28,
		"n=" + str(world.get("npcs").pedestrian_count()))
	hud._on_extra_pressed("draw", 3) # Far = radius 3
	_check("draw Far radius 3", int(world.get("streamer").radius) == 3,
		"r=" + str(world.get("streamer").radius))
	hud._on_extra_pressed("draw", 1) # Near = radius 1
	_check("draw Near radius 1", int(world.get("streamer").radius) == 1,
		"r=" + str(world.get("streamer").radius))
	# Resume at the end (leave the game unpaused).
	main.resume_game()
	await get_tree().process_frame
	_check("resumed at end", not get_tree().paused, "")

	# Restore the user's prior settings.
	SaveSystem.save_settings(int(orig["quality"]), bool(orig["fps_booster"]),
		float(orig["res_scale"]), bool(orig["dynamic_res"]),
		int(orig.get("texture_quality", 1)))
	SaveSystem.save_extra_settings(orig_ex)
	_log("PHONE-B: DONE passes=" + str(_passes) + " fails=" + str(_fails))
	_logf.close()
	get_tree().quit()
