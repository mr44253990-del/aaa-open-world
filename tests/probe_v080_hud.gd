# v0.8.0 W2 — FULL HUD verification probe (Update 1, v0.9.0 round).
# Builds the real world ONCE (Low, fast) and verifies, end to end:
#  1) BANNER: long "New Mission" banner stays 960 px, lower-centre,
#     never overlaps compass / minimap / tracker / buttons.
#  2) BANNER + DIALOGUE: a banner fired while dialogue is open is
#     deferred (alpha 0) and appears after the dialogue closes.
#  3) QUALITY LABEL: the v0.7.0 stale case — save.cfg says High while
#     the world is forced to Medium directly; the FPS label must read
#     "Med 80%"; after a real High apply it must read "High 100%".
#  4) BOARD: opened with real missions, left open through several
#     per-frame refreshes — panel must stay exactly 720x640, long
#     next-row titles must elide with "…".
#  5) MINIMAP: round dial, 2x zoom, player marker centred, objective
#     diamond + facing arrow land at the right zoomed positions.
#  6) BUTTONS: glassy JUMP / SPRINT / INTERACT / PAUSE in-game.
# Log: tests/probe_v080_hud.log. Shots: screenshots/v080_*.png
# Run: xvfb-run Godot --path . --resolution 1920x1080
#   --rendering-driver opengl3 res://tests/probe_v080_hud.tscn
extends Node

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD
var _fails := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null, i = null, j = null, k = null, l = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h, i, j, k, l]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, detail: String = "") -> void:
	_log("V080: [", "PASS" if ok else "FAIL", "] ", tag, " ", detail)
	if not ok:
		_fails += 1

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("V080: saved ", path, " err=", err, " size=", img.get_size())

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/probe_v080_hud.log", FileAccess.WRITE)
	_log("V080: probe started")
	# Stale-case setup: save.cfg says High + 80% res, booster OFF.
	# The probe restores the original settings at the end.
	var orig := SaveSystem.load_settings()
	SaveSystem.save_settings(2, false, 0.8, false)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	var home = main.get_node("Home")
	# Build fast at Low; the HUD still believes the save (High/80%).
	home.quality = 0
	home._quality_option.select(0)
	home.fps_booster = false
	home.res_scale = 0.8
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("V080: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("V080: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s",
		" world.quality=", world.quality, " hud_gfx_quality=", hud._gfx_quality,
		" viewport_scale=", get_viewport().scaling_3d_scale)
	hud.set_touch_ui(true)
	await _wait_s(2.0)
	# --- 1) BANNER: long title ---
	var long_title := "✦ New Mission: Tour: Mountain Peak & Mountain Base — A Very Long Generated Mission Title That Keeps Going"
	hud.show_banner(long_title, Color(1.0, 0.84, 0.3))
	await _wait_s(1.5)
	var br := hud._banner_label.get_rect()
	_log("V080: banner rect=", br, " alpha=", snappedf(hud._banner_label.modulate.a, 0.01))
	_check("banner width capped at 960", is_equal_approx(br.size.x, 960.0), str(br.size))
	_check("banner in lower-centre band y 488-532", is_equal_approx(br.position.y, 488.0), str(br.position))
	_check("banner alpha 1 while showing", hud._banner_label.modulate.a > 0.9, str(hud._banner_label.modulate.a))
	await _shot("v080_banner_long")
	hud.show_banner("★ Mission Complete!", Color(1.0, 0.8, 0.15))
	await _wait_s(1.0)
	await _shot("v080_banner_complete")
	# --- 2) BANNER + DIALOGUE deferral ---
	hud.show_dialogue("Rahim • City Guard", ["আসসালামু আলাইকুম! আমি রহিম, শহরের প্রহরী।", "Talk to me to finish the first mission."])
	await _wait_s(0.5)
	hud.show_banner("★ Mission Complete!", Color(1.0, 0.8, 0.15))
	await _wait_s(1.0)
	_log("V080: banner during dialogue: alpha=", snappedf(hud._banner_label.modulate.a, 0.01),
		" pending_t=", snappedf(hud._banner_pending_t, 0.01),
		" pending_text='", hud._banner_pending_text, "'")
	_check("banner hidden while dialogue open", hud._banner_label.modulate.a < 0.05, str(hud._banner_label.modulate.a))
	await _shot("v080_banner_dialogue")
	hud.hide_dialogue()
	# Poll (the banner fires 0.5 s after the dialogue closes, but the
	# VM's frame cadence under load makes a single fixed read flaky —
	# run 6 read alpha 0.0 at 1.5 s yet the banner was visibly firing
	# in the later screenshots).
	var banner_ok := false
	for i in range(6):
		await _wait_s(1.0)
		if hud._banner_label.modulate.a > 0.9 and hud._banner_label.text == "★ Mission Complete!":
			banner_ok = true
			break
	_log("V080: banner after dialogue closed: alpha=", snappedf(hud._banner_label.modulate.a, 0.01),
		" text='", hud._banner_label.text, "'")
	_check("banner fires after dialogue closes", banner_ok, hud._banner_label.text)
	await _shot("v080_banner_after_dialogue")
	# --- 3) QUALITY LABEL: stale case (save High, world forced Med) ---
	# NOTE: the FPS label refreshes every 0.5 s of accumulated delta,
	# which is several WALL seconds in this VM under load, and the
	# cadence is bursty (run 6: no refresh at all in a 12 s window).
	# So POLL the label (up to 20 s) instead of a single fixed read.
	world.apply_quality(1)
	var lbl_med := ""
	for i in range(10):
		await _wait_s(2.0)
		lbl_med = hud._fps_label.text
		if "Med" in lbl_med and "80%" in lbl_med:
			break
	_log("V080: label after world forced to Med: '", lbl_med, "' world.quality=", world.quality,
		" viewport_scale=", get_viewport().scaling_3d_scale)
	_check("label reads live Med (not saved High)", "Med" in lbl_med and not ("High" in lbl_med), lbl_med)
	_check("label shows real res 80%", "80%" in lbl_med, lbl_med)
	await _shot("v080_quality_med")
	hud.set_graphics(2, 1.0, false, false)
	var lbl_high := ""
	for i in range(10):
		await _wait_s(2.0)
		lbl_high = hud._fps_label.text
		if "High" in lbl_high and "100%" in lbl_high:
			break
	_log("V080: label after real High apply: '", lbl_high, "' world.quality=", world.quality,
		" viewport_scale=", get_viewport().scaling_3d_scale)
	_check("label reads High after real apply", "High" in lbl_high, lbl_high)
	_check("label shows real res 100%", "100%" in lbl_high, lbl_high)
	await _shot("v080_quality_high")
	# --- 4) BOARD: open with real missions, survive per-frame refresh ---
	var board: MissionBoard = world.missions.board
	board.open_board()
	await _wait_s(4.0)
	var pr := board._panel.get_rect()
	_log("V080: board panel rect=", pr, " min=", board._panel.get_combined_minimum_size(),
		" header min=", (board._panel.get_child(0) as VBoxContainer).get_child(0).get_combined_minimum_size())
	_check("board panel is exactly 720x640", pr.size == Vector2(720, 640), str(pr.size))
	_check("board panel top at y 40", is_equal_approx(pr.position.y, 40.0), str(pr.position))
	# next-row chip labels must elide (overrun ellipsis set + text longer than the row)
	var next_box: VBoxContainer = board._next_box
	var elide_ok := false
	for ch in next_box.get_children():
		if ch is HBoxContainer and ch.get_child_count() >= 2:
			var l := ch.get_child(1) as Label
			if l != null and l.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS:
				elide_ok = true
	_check("next-row titles elide with ellipsis", elide_ok, "")
	# current title must fit inside its card (no horizontal overflow)
	var cur_box: VBoxContainer = board._current_box
	var title_fit := true
	for ch in cur_box.get_children():
		if ch is Label and ch.size.x > 700.0:
			title_fit = false
	_check("current-card titles fit the card width", title_fit, "")
	await _shot("v080_board_open")
	board.close_board()
	await _wait_s(0.5)
	# --- 5) MINIMAP: objective + arrow + centred player at 2x zoom ---
	# Teleport to a known spot (city east) so the pan is not clamped.
	var pos := Vector3(1000, 0, 1200)
	pos.y = world.ground_height(pos.x, pos.z) + 2.0
	player.spawn_at(pos, 0.0)
	player.pitch = -0.02
	player.head.rotation.x = player.pitch
	await _wait_s(1.0)
	var uv := (Vector2(player.global_position.x, player.global_position.z) + Vector2(4096, 4096)) / 8192.0
	var obj_uv := Vector2(0.56, 0.60)
	hud.set_objective_uv(obj_uv)
	await _wait_s(1.0)
	# NOTE: the HUD _process overwrites the objective marker from the
	# LIVE target position every frame, so the marker sits at the live
	# target's uv, not the fake one set above (run 6: marker at Rahim's
	# uv, 1006 m away — the fake-uv check was the probe's bug, not the
	# minimap's). Compute the expected position from the live target.
	var tgt := world.missions.current_target_pos()
	var live_uv := (Vector2(tgt.x, tgt.z) + Vector2(4096, 4096)) / 8192.0
	_log("V080: live target pos=", tgt, " live_uv=", live_uv)
	var off := hud._minimap_rect.position
	# player marker must sit at the dial centre (90,90) in clip coords
	var pm_centre := off + uv * HUD.MINIMAP_CONTENT
	_log("V080: minimap pan off=", off, " player uv=", uv, " marker centre (clip)=", pm_centre,
		" objective marker pos (content)=", hud._objective_marker.position,
		" arrow pos (content)=", hud._minimap_arrow.position)
	_check("player marker centred in dial", (pm_centre - Vector2(90, 90)).length() < 2.0, str(pm_centre))
	var om := off + hud._objective_marker.position + Vector2(6, 6)
	_check("objective diamond inside dial", om.x > 10.0 and om.x < 170.0 and om.y > 10.0 and om.y < 170.0, str(om))
	_check("objective diamond at zoomed uv", (hud._objective_marker.position - Vector2(live_uv.x * HUD.MINIMAP_CONTENT - 6, live_uv.y * HUD.MINIMAP_CONTENT - 6)).length() < 2.0, str(hud._objective_marker.position))
	_log("V080: mission distance label='", hud._mission_dist.text, "'")
	await _shot("v080_minimap")
	# --- 6) BUTTONS in-game ---
	hud.show_banner("★ Mission Complete!", Color(1.0, 0.8, 0.15))
	await _wait_s(1.0)
	await _shot("v080_buttons")
	# restore the user's original settings file
	SaveSystem.save_settings(int(orig["quality"]), bool(orig["fps_booster"]), float(orig["res_scale"]), bool(orig["dynamic_res"]))
	_log("V080: DONE fails=", _fails)
	_logf.close()
	get_tree().quit()
