# v0.6.0 Phase 5 probe: verify the map + UI update.
# - Home menu (new sky look) + loading screen mid-build (zero HUD bleed)
# - HUD in city / jungle / peak / coast / village: new panel tracker,
#   compass strip, zone name + welcome line, FPS + quality, minimap with
#   player arrow + diamond objective marker, objective distance correct
# - Zone labels: teleport to each zone, log the HUD zone name + welcome
# - Minimap close-up: full map + zoomed city crop with markers overlaid
# - Dialogue shot (Rahim) + mission 1 completes (mission logic intact)
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_ui_p5.tscn
# Saves screenshots/v060_phase5_*.png, logs tests/e2e_v060_phase5.log.
extends Node

var _logf: FileAccess
var main: Node
var world: World
var player: Player
var hud: HUD
var home: Node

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

func _shot(name: String) -> void:
	if world != null and world.missions != null:
		world.missions.refresh_hud_distance()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/v060_phase5_%s.png" % name
	img.save_png(path)
	_log("P5: shot saved ", path, " ", img.get_size())

func _spawn(x: float, z: float, yaw: float, pitch: float = -0.02) -> void:
	var pos := Vector3(x, world.ground_height(x, z) + 2.0, z)
	player.spawn_at(pos, yaw)
	player.pitch = pitch
	player.head.rotation.x = player.pitch
	world.streamer.update_streaming()

func _log_hud_state(tag: String) -> void:
	# Force the zone + distance to refresh NOW, then read the HUD's
	# own labels — the log proves what the player actually sees.
	if world.missions != null:
		world.missions.refresh_hud_distance()
	var z: int = world.zone_at_player()
	_log("P5: [%s] zone_at=%s hud_zone_label='%s' hud_zone_sub='%s' mission='%s' prog='%s' dist='%s' fps='%s' obj_visible=%s obj_pos=%s marker_pos=%s arrow_rot_deg=%d" % [
		tag, ZoneLogic.zone_name(z), hud._zone_label.text, hud._zone_sub.text,
		hud._mission_title.text, hud._mission_prog.text, hud._mission_dist.text,
		hud._fps_label.text, hud._objective_marker.visible,
		hud._objective_marker.position, hud._minimap_marker.position,
		int(rad_to_deg(hud._minimap_arrow.rotation))])

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v060_phase5.log", FileAccess.WRITE)
	_log("P5: v0.6.0 Phase 5 probe started")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	home = main.get_node("Home")
	# 1. Home menu (new sky look, v0.6.0 line)
	await _shot("home")
	_log("P5: home menu captured, version line should read v0.6.0")
	# 2. Loading screen mid-build: start play WITHOUT awaiting the
	# build, then shoot once the progress bar has moved — at VM fps
	# each frame is ~1 s, so the loading view stays up for a while.
	world.quality = 2
	main._on_play_requested(false)
	var caught := false
	for i in 40:
		await get_tree().process_frame
		if home._bar.value > 0.05 and home._bar.value < 0.95:
			_log("P5: loading mid-build bar=%.2f status='%s' percent='%s' tip='%s' hud_visible=%s" % [home._bar.value, home._status.text, home._percent.text, home._tip_label.text, hud.visible])
			await _shot("loading")
			caught = true
			break
	if not caught:
		_log("P5: WARNING loading shot missed its window (bar=", home._bar.value, ")")
	while not world.built:
		await get_tree().process_frame
	_log("P5: world built, npcs=", world.npcs.npcs.size(), " missions active=", world.missions.current_def().get("title", "?"))
	world.apply_quality(2)
	hud._highlight_quality(2)
	hud.set_touch_ui(true)
	await _wait_s(2.0)
	_log_hud_state("spawn")
	# 3. Zone tour — one shot per zone, HUD state logged each time.
	var tour: Array = [
		["city", 0.0, 1040.0, 0.0, -0.03, "City"],
		["jungle", -2420.0, -1340.0, -2.44, -0.08, "Jungle"],
		["peak", 500.0, -3400.0, 3.14, -0.06, "Mountain"],
		["coast", -1800.0, 2800.0, 3.14, -0.02, "Coast"],
		["village", 2750.0, 950.0, -2.44, -0.04, "Village"],
	]
	for s in tour:
		_spawn(float(s[1]), float(s[2]), float(s[3]), float(s[4]))
		await _wait_s(1.5)
		# Zone fade is 3 s of game time (~3 s wall at 1 fps per frame
		# is NOT true — fade uses delta, so wait until the label is set,
		# then shoot before it fades: it is set immediately on change).
		_log_hud_state(String(s[0]))
		var expect: String = s[5]
		_log("P5: zone check ", s[0], " ", "PASS" if hud._zone_label.text == expect else "FAIL expected=" + expect)
		await _shot("hud_" + String(s[0]))
	# 4. Minimap close-ups (probe-only CanvasLayer, NOT the game HUD):
	# full map at 1024 px + a zoomed city crop, each with the player
	# arrow and the gold objective diamond overlaid at the true uv.
	# AWAITED — calling this without await raced the dialogue section
	# and the dialogue screenshot captured the map layer instead.
	await _minimap_closeups()
	# 5. Dialogue: stand 4 m south of Rahim, face north, talk.
	# Mission 1 must complete (active_idx 1) — mission logic intact.
	_spawn(10.0, 1024.0, 0.0, -0.02)
	await _wait_s(1.5)
	world.missions.try_interact()
	await _wait_s(1.0)
	_log("P5: dialogue open=", hud.is_dialogue_open(), " mission after talk: active=", world.missions.active_idx)
	await _shot("dialogue")
	_log("P5: E2E welcome ", "PASS" if world.missions.active_idx == 1 else "FAIL", " (active_idx=", world.missions.active_idx, ")")
	hud.hide_dialogue()
	_log("P5: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

func _minimap_closeups() -> void:
	var tex: Texture2D = load("res://terrain/map_topdown.png")
	if tex == null:
		_log("P5: minimap close-up FAILED — map_topdown.png missing")
		return
	var img: Image = tex.get_image()
	# Player + objective uv right now (player is in the village).
	var puv := (Vector2(player.global_position.x, player.global_position.z) + Vector2(4096, 4096)) / 8192.0
	var tp := world.missions.current_target_pos()
	var ouv := (Vector2(tp.x, tp.z) + Vector2(4096, 4096)) / 8192.0
	_log("P5: minimap close-up player_uv=", puv, " objective_uv=", ouv, " target=", tp)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	# --- full map, 1024 px, centred on a dark backdrop ---
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var full := TextureRect.new()
	full.texture = tex
	full.custom_minimum_size = Vector2(1024, 1024)
	full.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	full.stretch_mode = TextureRect.STRETCH_SCALE
	full.position = Vector2((1920 - 1024) / 2.0, (1080 - 1024) / 2.0)
	layer.add_child(full)
	_add_map_marker(full, puv, Color(1, 0.2, 0.25), 14)
	_add_map_marker(full, ouv, Color(1.0, 0.8, 0.15), 18)
	var cap := Label.new()
	cap.text = "MINIMAP — FULL 8 KM MAP (player red, objective gold)"
	cap.add_theme_font_size_override("font_size", 20)
	cap.add_theme_color_override("font_color", Color.WHITE)
	cap.position = Vector2(500, 8)
	layer.add_child(cap)
	await get_tree().process_frame
	await get_tree().process_frame
	var shot1 := get_viewport().get_texture().get_image()
	shot1.save_png("res://screenshots/v060_phase5_minimap_full.png")
	_log("P5: shot saved res://screenshots/v060_phase5_minimap_full.png")
	# --- zoomed city crop: 256x256 px of the texture = 2048 m ---
	# city centre (0,1200) -> px (512, 662); crop Rect2(384, 534, 256, 256)
	var crop: Image = img.get_region(Rect2(384, 534, 256, 256))
	var crop_tex := ImageTexture.create_from_image(crop)
	for ch in layer.get_children():
		ch.queue_free()
	await get_tree().process_frame
	var bg2 := ColorRect.new()
	bg2.color = Color(0.05, 0.05, 0.07)
	bg2.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg2)
	var zoom := TextureRect.new()
	zoom.texture = crop_tex
	zoom.custom_minimum_size = Vector2(1024, 1024)
	zoom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	zoom.stretch_mode = TextureRect.STRETCH_SCALE
	zoom.position = Vector2((1920 - 1024) / 2.0, (1080 - 1024) / 2.0)
	layer.add_child(zoom)
	# player/objective uv inside the crop: crop origin (384,534) px
	var cpuv := Vector2((puv.x * 1024.0 - 384.0) / 256.0, (puv.y * 1024.0 - 534.0) / 256.0)
	var couv := Vector2((ouv.x * 1024.0 - 384.0) / 256.0, (ouv.y * 1024.0 - 534.0) / 256.0)
	_add_map_marker(zoom, cpuv, Color(1, 0.2, 0.25), 16)
	_add_map_marker(zoom, couv, Color(1.0, 0.8, 0.15), 20)
	var cap2 := Label.new()
	cap2.text = "MINIMAP — CITY CLOSE-UP, 2048 m ACROSS (roofs / streets / trees)"
	cap2.add_theme_font_size_override("font_size", 20)
	cap2.add_theme_color_override("font_color", Color.WHITE)
	cap2.position = Vector2(480, 8)
	layer.add_child(cap2)
	await get_tree().process_frame
	await get_tree().process_frame
	var shot2 := get_viewport().get_texture().get_image()
	shot2.save_png("res://screenshots/v060_phase5_minimap_city.png")
	_log("P5: shot saved res://screenshots/v060_phase5_minimap_city.png")
	layer.queue_free()
	await get_tree().process_frame

func _add_map_marker(parent: Control, uv: Vector2, col: Color, size: int) -> void:
	# Only draw markers that fall inside this view (uv 0..1).
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return
	var m := ColorRect.new()
	m.color = col
	m.custom_minimum_size = Vector2(size, size)
	m.position = Vector2(uv.x * 1024.0 - size / 2.0, uv.y * 1024.0 - size / 2.0)
	parent.add_child(m)
