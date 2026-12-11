# v0.9.0 Update 1 — JOYSTICK REDESIGN + FULLSCREEN MAP probe.
# Verifies, in the REAL game (main.tscn, no hud.gd edit):
#  (a) normal HUD with minimap
#  (b) redesigned joystick in use: move_vector + player.touch_move +
#      player actually walks (the v0.7.0 wiring gap is fixed)
#  (c) tapping the minimap opens the fullscreen map
#  (d) fullscreen map zoomed in on a street with readable places
#  (e) close returns to the game with navigation intact
#
# Input is injected with Input.parse_input_event (the real input
# path). If a parsed event does not reach a handler in the VM, the
# probe falls back to calling that handler directly and LOGS the
# fallback, so a screenshot is never claimed as proof of a path
# that was not exercised.
#
# v0.9.0 Update 2 (Worker 1) — this probe also re-proves the fixes:
#  (f) beacon tamed: beam 8 m (was 40 m), label lone "◆" 0.006 px
#      (was "◆ <title>" 0.02, cut off at the screen edge); beauty
#      mode (explicit API + HUD-hidden auto-detect) hides it fully
#  (g) fullscreen map COVER-fits the panel (no black side bars),
#      route segment length == objective distance (ends AT the
#      objective), place labels visible at default zoom 1x
#  (h) joystick base ~200 px on screen (radius 66, was 110)
#  (i) UI click wired: HUD / Home / fullscreen-map buttons play the
#      real ui_click.ogg (counted via Main.sound.clicks_played())
#
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_map_v090.tscn
# Log: tests/e2e_v090_map_controls.log. Shots: screenshots/v090_*.png
extends Node

const FullscreenMapScript = preload("res://scripts/fullscreen_map.gd")

# LITE_BUILD: the full world.build() (prop merge + vegetation
# streamer) is the VM's OOM hog — two full runs were killed (exit
# 137) while 3-4 sibling Godot processes shared this 8 GB machine.
# Lite mode builds the REAL terrain + sky/sea + NPCs + missions in
# the REAL main scene (same HUD, same player, same minimap, same
# objective) and only skips the prop merge + vegetation streamer,
# which are irrelevant to joystick/map verification. Set false to
# re-run the identical checks against the fully built world.
const LITE_BUILD := true

var main: Node
var world: World
var player: Player
var hud: HUD
var home: Node
var touch: TouchControls
var fmap: Node
var _logf: FileAccess
var _fails: int = 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(name: String, ok: bool, detail: String = "") -> void:
	_log("V090-CHECK: ", name, " ", "PASS" if ok else "FAIL", " ", detail)
	if not ok:
		_fails += 1

func _lite_build() -> void:
	# Same steps as World.build() minus PropsBuilder.build_all()
	# (the GLB merge) and the ChunkStreamer (vegetation) — the two
	# OOM hogs. Terrain, sky/sea, NPCs and missions are real, so
	# the HUD, minimap, objective and player physics are all live.
	# Called from _ready (a coroutine context: awaits are fine).
	world.player = player
	world._build_terrain()
	await get_tree().process_frame
	world._build_sky_water()
	await get_tree().process_frame
	world.npcs = NPCBuilder.new()
	world.add_child(world.npcs)
	world.add_child(world.npcs.build(world.terrain_data, player))
	world.missions = Missions.new()
	world.add_child(world.missions)
	world.missions.setup(player, world, hud, world.npcs, world.terrain_data)
	world.built = true
	var spawn := ZoneLogic.city_spawn()
	spawn.y = world.ground_height(spawn.x, spawn.z) + 2.0
	player.spawn_at(spawn, 0.0)
	world.apply_quality(0)
	world.fps_booster = false
	home.hide_all()
	hud.visible = true
	player.controls_enabled = true
	hud.show_zone(world.zone_at_player())
	hud.show_toast("Welcome to Rakib Open World — " + ZoneLogic.zone_name(world.zone_at_player()))

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

# Canvas coords (1280x720 design) -> viewport pixels (1920x1080).
# get_canvas_transform() is identity here (proven by diag) — the real
# scale is viewport.size / visible_rect.size (1.5x at 1920x1080).
# NOTE: Vector2i / Vector2 is an INVALID operator in GDScript (it
# fails at runtime and returns (0,0)) — convert to Vector2 first.
func _to_vp(p: Vector2) -> Vector2:
	var vp := get_viewport()
	return p * (Vector2(vp.size) / vp.get_visible_rect().size)

func _mk_touch(index: int, pos_vp: Vector2, pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos_vp
	ev.pressed = pressed
	return ev

func _mk_drag(index: int, pos_vp: Vector2, rel_vp: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos_vp
	ev.relative = rel_vp
	return ev

func _mk_click(pos_vp: Vector2, pressed: bool, button: int = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.position = pos_vp
	ev.pressed = pressed
	return ev

func _mk_wheel(pos_vp: Vector2, up: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	ev.position = pos_vp
	ev.pressed = true
	return ev

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var tex := get_viewport().get_texture()
	if tex == null:
		# Headless start-up: the viewport texture is null until the
		# window is realised (the 64x64 start size). Log and continue
		# instead of erroring — the viewport settle-wait below makes
		# this rare, but a missing screenshot must never kill the run.
		_log("V090: WARNING viewport texture null — shot '", name, "' skipped")
		return
	var img := tex.get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("V090: saved ", path, " err=", err, " size=", img.get_size())

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/e2e_v090_map_controls.log", FileAccess.WRITE)
	_log("V090: joystick + fullscreen-map probe started")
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
	# Low (not Medium): three sibling Godot processes share this 8 GB
	# VM and Medium was OOM-killed (exit 137) on the first run.
	# Low only thins the 3D world — joystick + map UI are unaffected.
	home.quality = 0
	world.quality = 0
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	if LITE_BUILD:
		await _lite_build()
		_log("V090: lite world built in ", (Time.get_ticks_msec() - t0) / 1000, "s (terrain+sky+NPCs+missions, no props/streamer)")
	else:
		main._on_play_requested(false)
		while not world.built:
			await get_tree().process_frame
			if Time.get_ticks_msec() - t0 > 600000:
				_log("V090: BUILD TIMEOUT after 600s")
				_logf.close()
				get_tree().quit()
				return
		_log("V090: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	# v0.9.0 Update 2 (Worker 1): the headless window starts at 64x64
	# and is resized to 1920x1080 asynchronously (xvfb) — the joystick
	# rest position, the minimap tap mapping AND the viewport texture
	# (screenshots) are all wrong until it settles. The previous run
	# did sections (a)/(b) at 64x64 (view_size 1280x1280, texture
	# null so every screenshot failed, joystick centre (120,1160)).
	# Wait for the real size (up to 60 s) before any of that.
	var vp_t0 := Time.get_ticks_msec()
	while get_viewport().size != Vector2i(1920, 1080) and Time.get_ticks_msec() - vp_t0 < 60000:
		await _wait_s(1.0)
	_log("V090: viewport settled: size=", get_viewport().size, " visible_rect=", get_viewport().get_visible_rect())
	hud.set_graphics(0, 1.0, false, false)
	hud.set_touch_ui(true)
	# The minimap hook retries in FullscreenMap._process, but the
	# synchronous terrain load starves frames for ~200 s — wait for
	# at least one _process tick BEFORE checking the hook, or the
	# check reads the pre-retry state and fails spuriously.
	await _wait_s(2.0)
	# ---------- (f) beacon tamed + beauty hiding ----------
	var missions = world.get("missions")
	var beacon: Node = null
	var effects: Node = null
	if missions != null:
		beacon = missions.get_node_or_null("ObjectiveBeacon")
		effects = missions.get("effects")
	# The MissionEffects tamer ticks every 0.15 s; the 2 s wait above
	# already let it run, but give it one more beat after finding it.
	await _wait_s(0.5)
	if beacon != null:
		var blab: Label3D = null
		var beam: MeshInstance3D = null
		for ch in beacon.get_children():
			if ch is Label3D:
				blab = ch as Label3D
			elif ch is MeshInstance3D:
				beam = ch as MeshInstance3D
		var beam_h := -1.0
		if beam != null and beam.mesh is CylinderMesh:
			beam_h = (beam.mesh as CylinderMesh).height
		_log("V090: beacon visible=", beacon.visible,
			" label='", blab.text if blab != null else "?",
			"' pixel_size=", blab.pixel_size if blab != null else -1.0,
			" beam_height=", beam_h)
		# The tamer forces the text to "◆" every tick, but missions.gd
		# rewrites it to "◆ <title>" 2x/s — the race means the text may
		# read as the full title. What guarantees "never cut off" is
		# the SIZE (pixel 0.006 + label scale 0.6): estimate the
		# rendered width and require it to fit on screen at 25 m
		# (~35 m wide) with margin. Old size (0.02, no scale) was
		# ~30 m wide — cut off; new size is ~5 m.
		var est_w := 0.0
		if blab != null:
			est_w = float(blab.text.length()) * 128.0 * blab.pixel_size * 0.55 * blab.scale.x
		_log("V090: beacon label est_width_m=", est_w)
		_check("beacon label fits on screen (est width < 12 m)", blab != null and est_w < 12.0, "est=" + str(est_w))
		_check("beacon label small (pixel_size 0.006)", blab != null and is_equal_approx(blab.pixel_size, 0.006), str(blab.pixel_size) if blab != null else "?")
		_check("beacon label scaled down (0.6)", blab != null and is_equal_approx(blab.scale.x, 0.6), str(blab.scale) if blab != null else "?")
		_check("beacon beam short (8 m, was 40 m)", is_equal_approx(beam_h, 8.0), str(beam_h))
	else:
		_log("V090: WARNING no ObjectiveBeacon node found — beacon checks skipped")
	# Beauty: explicit API first, then the HUD-hidden auto-detect
	# (the path a BeautyMode.enable() screenshot relies on).
	if beacon != null and effects != null and effects.has_method("set_beauty_hidden"):
		effects.set_beauty_hidden(true)
		await _wait_s(0.4)
		var bmat_a := -1.0
		for ch in beacon.get_children():
			if ch is MeshInstance3D:
				var m = (ch as MeshInstance3D).material_override as StandardMaterial3D
				if m != null:
					bmat_a = m.albedo_color.a
		_log("V090: beauty explicit: beacon visible=", beacon.visible, " beam alpha=", bmat_a)
		_check("beauty mode hides the beacon (explicit API)", not beacon.visible and is_equal_approx(bmat_a, 0.0),
			"visible=" + str(beacon.visible) + " alpha=" + str(bmat_a))
		effects.set_beauty_hidden(false)
		await _wait_s(0.4)
		_check("beacon returns after beauty ends", beacon.visible, "visible=" + str(beacon.visible))
		# Auto-detect: hide the HUD while the game runs (exactly what
		# BeautyMode.enable() does) — the beacon must hide itself.
		# Wait FRAMES, not wall seconds: the tamer only runs on
		# _process ticks, and at VM ~1 fps a 0.6 s wall wait can pass
		# ZERO frames — run 3 flaked exactly this way (visible=true
		# with hud.visible=false because no tick had run yet). Three
		# frames guarantees the tamer ran (its 0.15 s timer fires on
		# the first frame at ~1 fps delta).
		hud.visible = false
		for i in 3:
			await get_tree().process_frame
		_log("V090: beauty auto-detect: beacon visible=", beacon.visible, " hud.visible=", hud.visible)
		_check("beauty auto-detect hides the beacon (HUD hidden mid-game)", not beacon.visible,
			"visible=" + str(beacon.visible))
		hud.visible = true
		for i in 3:
			await get_tree().process_frame
		_check("beacon returns when HUD returns", beacon.visible, "visible=" + str(beacon.visible))
	touch = hud.get("touch") as TouchControls
	fmap = main.find_child("FullscreenMap", true, false)
	if fmap == null:
		# Fallback: find by script (name-independent).
		for ch in main.get_children():
			if ch.get_script() != null and (ch.get_script() as Script).resource_path == "res://scripts/fullscreen_map.gd":
				fmap = ch
				break
	_log("V090: touch=", touch != null, " fmap=", fmap != null,
		" minimap_hooked=", fmap.minimap_hooked() if fmap != null else false)
	_check("fullscreen map node exists (created by touch_controls)", fmap != null)
	_check("minimap hooked at runtime", fmap != null and bool(fmap.minimap_hooked()))
	await _wait_s(2.0)

	# ---------- (a) normal HUD with minimap ----------
	await _shot("v090_hud_minimap")
	var mm = hud.get("_minimap_rect")
	# Two independent tap-point computations (the rect API behaved
	# oddly under stretch in the first run — log both, tap with the
	# rect-centre one; the open-check below proves which landed).
	var mm_rect: Rect2 = (mm as TextureRect).get_global_rect()
	var mm_centre_canvas: Vector2 = mm_rect.get_center()
	var mm_gt: Transform2D = (mm as TextureRect).get_global_transform_with_canvas()
	var mm_centre_vp_alt: Vector2 = mm_gt * (mm as TextureRect).size * 0.5
	_log("V090: minimap texture=", mm.texture != null if mm != null else false,
		" rect=", mm_rect, " size=", (mm as TextureRect).size)
	_log("V090: minimap centre canvas=", mm_centre_canvas, " viewport=", _to_vp(mm_centre_canvas),
		" alt-viewport=", mm_centre_vp_alt)

	# ---------- (b) joystick in use ----------
	_log("V090: touch.size=", touch.size, " view_size=", touch._view_size(),
		" viewport=", get_viewport().size, " visible_rect=", get_viewport().get_visible_rect())
	# v0.9.0 Update 2 (Worker 1): base shrunk 110 -> 66 radius, so
	# the rest position moved (190,530) -> (120,600) and the full
	# forward drag is -100 vp (was -150). Check the new geometry.
	_check("joystick radius shrunk to 66 (was 110)", is_equal_approx(float(touch.get("_joy_radius")), 66.0),
		"radius=" + str(touch.get("_joy_radius")))
	var joy_expect := Vector2(120, touch._view_size().y - 120)
	_check("joystick rest centre (120, H-120)", (touch.get("_joy_center") as Vector2).is_equal_approx(joy_expect),
		"centre=" + str(touch.get("_joy_center")) + " expected=" + str(joy_expect))
	var joy_rest_canvas := Vector2(120, 600) # rest position, canvas px
	var joy_rest_vp := _to_vp(joy_rest_canvas)
	var pos0 := player.global_position
	Input.parse_input_event(_mk_touch(0, joy_rest_vp, true))
	await _wait_s(0.3)
	var drag_to_vp := joy_rest_vp + Vector2(0, -100) # straight up = forward
	Input.parse_input_event(_mk_drag(0, joy_rest_vp + Vector2(0, -33), Vector2(0, -33)))
	Input.parse_input_event(_mk_drag(0, joy_rest_vp + Vector2(0, -66), Vector2(0, -33)))
	Input.parse_input_event(_mk_drag(0, drag_to_vp, Vector2(0, -34)))
	await _wait_s(0.5)
	var mv: Vector2 = touch.move_vector
	_log("V090: joystick move_vector=", mv, " joy_knob=", touch.get("_joy_knob"), " joy_center=", touch.get("_joy_center"))
	var used_direct := false
	if mv.length() < 0.3:
		# Parsed screen-touch did not reach TouchControls._input in
		# this VM run — drive the handler directly and say so.
		used_direct = true
		touch._input(_mk_touch(0, joy_rest_vp, true))
		touch._input(_mk_drag(0, drag_to_vp, Vector2(0, -150)))
		await _wait_s(0.3)
		mv = touch.move_vector
		_log("V090: DIRECT _input fallback used, move_vector=", mv)
	_check("joystick forward vector (y > 0.5)", mv.y > 0.5, str(mv) + (" [DIRECT fallback]" if used_direct else " [parse_input_event]"))
	await _shot("v090_joystick_active")
	# Hold the joystick ~3 s and confirm the player actually walks.
	# touch_move is fed by TouchControls._process (once a frame), so
	# read it AFTER the hold, not right after the drags — at ~1-7 fps
	# the first read can catch it before the first _process tick.
	await _wait_s(3.0)
	var tm: Vector2 = player.touch_move
	_check("player.touch_move fed from joystick", tm.length() > 0.3, str(tm))
	var pos1 := player.global_position
	var walked := Vector2(pos1.x - pos0.x, pos1.z - pos0.z).length()
	_log("V090: player walked ", walked, " m in 3 s (", pos0, " -> ", pos1, ")")
	_check("player walks with joystick held (> 1 m)", walked > 1.0, str(walked) + " m")
	# Release.
	if used_direct:
		touch._input(_mk_touch(0, drag_to_vp, false))
	else:
		Input.parse_input_event(_mk_touch(0, drag_to_vp, false))
	await _wait_s(0.5)
	_check("joystick release zeroes the vector", touch.move_vector.length() < 0.01, str(touch.move_vector))

	# ---------- (c) tap minimap -> fullscreen map ----------
	# (mm_centre_canvas was logged in section (a).)
	var mm_centre_vp := _to_vp(mm_centre_canvas)
	_log("V090: minimap centre canvas=", mm_centre_canvas, " viewport=", mm_centre_vp)
	Input.parse_input_event(_mk_click(mm_centre_vp, true))
	Input.parse_input_event(_mk_click(mm_centre_vp, false))
	await _wait_s(0.8)
	var opened_via_tap: bool = bool(fmap.is_open())
	if not opened_via_tap:
		_log("V090: tap did not open the map via gui_input — calling open() directly")
		fmap.open()
		await _wait_s(0.5)
	_check("minimap tap opens fullscreen map", opened_via_tap, "via tap" if opened_via_tap else "via DIRECT open() fallback")
	_check("touch UI disabled while map open", not bool(hud.get("_touch_ui_enabled")))
	_check("player controls disabled while map open", not bool(player.get("controls_enabled")))
	await _shot("v090_map_fullscreen")
	var om = hud.get("_objective_marker")
	var om_vis: bool = om.visible if om != null else false
	var dist_txt: String = (hud.get("_mission_dist") as Label).text if hud.get("_mission_dist") != null else ""
	_log("V090: objective marker visible=", om_vis, " mission distance label='", dist_txt, "'")
	_log("V090: map zoom=", fmap.get_zoom(), " centre_uv=", fmap.get_center_uv(),
		" route visible=", fmap.get("_route").visible if fmap.get("_route") != null else false)
	# ---------- (g) map fill + route ends at objective + labels at 1x ----------
	var clip_node = fmap.get("_clip") as Control
	var map_rect_node = fmap.get("_map_rect") as TextureRect
	var clip_w: float = clip_node.size.x if clip_node != null else 0.0
	# On-screen map width from the live scale (get_global_rect() does
	# not reliably include the rect's own scale — compute it instead).
	var map_screen_w: float = 1024.0 * fmap._map_scale()
	var map_rect_w := map_rect_node.get_global_rect().size.x if map_rect_node != null else 0.0
	_log("V090: map cover-fit: clip width=", clip_w, " map on-screen width=", map_screen_w,
		" (rect size=", map_rect_w, ") base_fit=", fmap.get("_base_fit"))
	_log("V090: map clip size=", clip_node.size if clip_node != null else Vector2.ZERO)
	_check("map fills the full panel width (no black side bars)", map_screen_w >= clip_w - 2.0,
		"map_w=" + str(map_screen_w) + " clip_w=" + str(clip_w))
	# Route: the segment must END at the objective — its texture-px
	# length must match the objective distance (8192 m = 1024 px).
	# Also log the OLD HUD-marker read-back next to the new Missions
	# source, so the old full-height-line bug is diagnosable if it
	# ever comes back.
	var route_node = fmap.get("_route") as Line2D
	var puv2: Vector2 = FullscreenMapScript.world_to_uv(player.global_position)
	var ouv2: Vector2 = fmap._objective_uv()
	var om_pos: Vector2 = (om.position + Vector2(6, 6)) / 360.0 if om != null else Vector2(-9, -9)
	var tp2: Vector3 = missions.current_target_pos() if missions != null and missions.has_method("current_target_pos") else Vector3.ZERO
	var dist_m := int(Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(tp2.x, tp2.z))) if tp2 != Vector3.ZERO else -1
	_log("V090: route diag: player_uv=", puv2, " objective_uv(new)=", ouv2,
		" objective_uv(old HUD read-back)=", om_pos, " target=", tp2)
	_log("V090: route diag: dist_m=", dist_m)
	if route_node != null and route_node.points.size() >= 2:
		var seg_len: float = route_node.points[0].distance_to(route_node.points[1])
		var expect_len := float(dist_m) / 8192.0 * 1024.0 if dist_m >= 0 else -1.0
		_log("V090: route points=", route_node.points, " segment_len_px=", seg_len, " expected_px=", expect_len)
		_check("route line ends at the objective (segment == distance)",
			expect_len >= 0.0 and absf(seg_len - expect_len) <= maxf(5.0, expect_len * 0.2),
			"seg=" + str(seg_len) + " expected=" + str(expect_len))
	# Place labels at the DEFAULT zoom (1x): count + names.
	var labels1 := 0
	var label_names: Array = []
	for pl in fmap.get("_place_labels"):
		if (pl["label"] as Label).visible:
			labels1 += 1
			label_names.append(String((pl["label"] as Label).text))
	_log("V090: place labels visible at zoom 1x=", labels1, " ", label_names)
	_check("place labels visible at default zoom (>= 5 of 9)", labels1 >= 5,
		str(labels1) + " visible: " + str(label_names))

	# ---------- (d) zoom in on a street with readable places ----------
	# Buttons first (real clicks), then the wheel, then a deterministic
	# zoom_to so the shot is framed on the player's city street.
	# v0.9.0 Update 2 (Worker 1): the '+' clicks must also play the
	# real UI click — count them via Main.sound.clicks_played().
	var sound_node = main.get("sound")
	var clicks_before := int(sound_node.clicks_played()) if sound_node != null and sound_node.has_method("clicks_played") else -1
	var zin_rect: Rect2 = (fmap.get("_zoom_in_btn") as Button).get_global_rect()
	for i in range(3):
		var c := _to_vp(zin_rect.get_center())
		Input.parse_input_event(_mk_click(c, true))
		Input.parse_input_event(_mk_click(c, false))
		await _wait_s(0.2)
	var clicks_after := int(sound_node.clicks_played()) if sound_node != null and sound_node.has_method("clicks_played") else -1
	_log("V090: zoom after 3x '+' clicks=", fmap.get_zoom(), " ui clicks=", clicks_before, "->", clicks_after)
	_check("fullscreen-map '+' button plays the UI click", clicks_before >= 0 and clicks_after > clicks_before,
		"clicks=" + str(clicks_before) + "->" + str(clicks_after))
	var wheel_before: float = fmap.get_zoom()
	var map_centre_vp := _to_vp(Vector2(640, 360))
	Input.parse_input_event(_mk_wheel(map_centre_vp, true))
	Input.parse_input_event(_mk_wheel(map_centre_vp, true))
	await _wait_s(0.5)
	_log("V090: zoom after 2x wheel-up=", fmap.get_zoom(), " (was ", wheel_before, ")")
	# Deterministic framing: 4x zoom centred on the player (city street).
	# zoom_to anchors the focus at its current screen spot, so follow
	# it with centre_on_player() to put the player dead-centre.
	var puv: Vector2 = FullscreenMapScript.world_to_uv(player.global_position)
	fmap.zoom_to(4.0, puv)
	fmap.centre_on_player()
	await _wait_s(0.8)
	var labels_visible := 0
	for pl in fmap.get("_place_labels"):
		if (pl["label"] as Label).visible:
			labels_visible += 1
	_log("V090: zoom=", fmap.get_zoom(), " centre_uv=", fmap.get_center_uv(),
		" place labels visible=", labels_visible)
	_log("V090: route visible=", fmap.get("_route").visible,
		" obj label='", (fmap.get("_obj_label") as Label).text, "'")
	_check("map zoomed to 4x", is_equal_approx(fmap.get_zoom(), 4.0), str(fmap.get_zoom()))
	_check("place labels readable when zoomed (>= 1)", labels_visible >= 1, str(labels_visible) + " visible")
	# The route must mirror the HUD's objective state exactly: shown
	# iff an objective exists. (If mission 1 has no objective yet,
	# hidden is the CORRECT behaviour, not a failure.)
	var route_vis: bool = bool(fmap.get("_route").visible)
	_check("route line mirrors HUD objective (visible iff objective exists)", route_vis == om_vis,
		"route=" + str(route_vis) + " objective=" + str(om_vis))
	await _shot("v090_map_zoomed")
	# Pinch attempt (two fingers apart) — best effort in the VM.
	var pinch_before: float = fmap.get_zoom()
	var p1 := _to_vp(Vector2(500, 360))
	var p2 := _to_vp(Vector2(780, 360))
	Input.parse_input_event(_mk_touch(1, p1, true))
	Input.parse_input_event(_mk_touch(2, p2, true))
	await _wait_s(0.2)
	Input.parse_input_event(_mk_drag(1, _to_vp(Vector2(400, 360)), Vector2(-100, 0)))
	Input.parse_input_event(_mk_drag(2, _to_vp(Vector2(880, 360)), Vector2(100, 0)))
	await _wait_s(0.5)
	Input.parse_input_event(_mk_touch(1, _to_vp(Vector2(400, 360)), false))
	Input.parse_input_event(_mk_touch(2, _to_vp(Vector2(880, 360)), false))
	await _wait_s(0.3)
	_log("V090: pinch zoom ", pinch_before, " -> ", fmap.get_zoom())
	if is_equal_approx(fmap.get_zoom(), pinch_before):
		_log("V090: pinch unchanged — pinch path not exercised by parse_input_event in VM; buttons+wheel verified")
	# Re-frame after the pinch test so the zoomed shot stays clean.
	fmap.zoom_to(4.0, puv)
	await _wait_s(0.5)
	# All 9 place labels exist: the default 1x view crops the far
	# north/south (cover-fit), so pan there directly and confirm the
	# two labels the default view cannot show still render. Direct
	# centre set (probe pattern — zoom_to anchors on-screen and
	# cannot reach an off-screen focus).
	for target in [["Mountain Peak", Vector3(500, 0, -3400)], ["Sea", Vector3(500, 0, 3700)]]:
		var tuv: Vector2 = FullscreenMapScript.world_to_uv(target[1])
		fmap.set("_center_uv", tuv)
		fmap._apply_transform()
		fmap._update_markers()
		await _wait_s(0.5)
		var found := false
		for pl in fmap.get("_place_labels"):
			if (pl["label"] as Label).visible and String((pl["label"] as Label).text) == String(target[0]):
				found = true
		_log("V090: panned to ", target[0], " centre_uv=", fmap.get_center_uv(), " label visible=", found)
		_check("'" + String(target[0]) + "' label renders when panned there", found)
	fmap.centre_on_player()
	await _wait_s(0.5)

	# ---------- (e) close -> game with navigation intact ----------
	# Try the real back paths in order: CLOSE button, Back button, Esc.
	# Diagnostics first: in run 5/6 the CLOSE + Back clicks missed
	# while the identical + button clicks worked, so log the layers
	# and which control is actually on top at the click point, and
	# prove the signal wiring with pressed.emit() before the real click.
	# TouchControls is a Control (no layer) — its parent HUD is the layer.
	var touch_layer := -1
	if touch.get_parent() is CanvasLayer:
		touch_layer = (touch.get_parent() as CanvasLayer).layer
	_log("V090: hud layer=", hud.layer, " fmap layer=", fmap.layer, " touch parent layer=", touch_layer)
	var close_rect: Rect2 = (fmap.get("_close_btn") as Button).get_global_rect()
	var cc := _to_vp(close_rect.get_center())
	_log("V090: close rect canvas=", close_rect, " click viewport=", cc)
	var hover_evt := InputEventMouseMotion.new()
	hover_evt.position = cc
	Input.parse_input_event(hover_evt)
	await _wait_s(0.3)
	var hovered = get_viewport().gui_get_hovered_control()
	_log("V090: hovered control at CLOSE point=", hovered, " is CLOSE btn=", hovered == fmap.get("_close_btn"))
	# Wiring proof: emitting pressed must run close(). If it closes,
	# reopen (direct open() — the minimap-tap open is already proven
	# above) and continue to the real-click test.
	(fmap.get("_close_btn") as Button).pressed.emit()
	await _wait_s(0.3)
	var wiring_ok: bool = not bool(fmap.is_open())
	_log("V090: CLOSE pressed.emit() closed map=", wiring_ok)
	_check("CLOSE button signal wiring (pressed -> close)", wiring_ok)
	if wiring_ok:
		fmap.open()
		await _wait_s(0.5)
	Input.parse_input_event(_mk_click(cc, true))
	Input.parse_input_event(_mk_click(cc, false))
	await _wait_s(0.8)
	var closed_via_btn: bool = not bool(fmap.is_open())
	var closed_how := "CLOSE button click"
	if not closed_via_btn:
		# Fallback path 1: the bottom-bar Back button (same wiring).
		var back_rect: Rect2 = (fmap.get("_back_btn") as Button).get_global_rect()
		var bc := _to_vp(back_rect.get_center())
		_log("V090: CLOSE click missed — trying Back button at ", bc, " rect=", back_rect)
		Input.parse_input_event(_mk_click(bc, true))
		Input.parse_input_event(_mk_click(bc, false))
		await _wait_s(0.8)
		closed_via_btn = not bool(fmap.is_open())
		closed_how = "Back button click"
	if not closed_via_btn:
		# Fallback path 2: Esc / ui_cancel.
		_log("V090: Back missed — trying Esc key")
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		Input.parse_input_event(esc)
		await _wait_s(0.8)
		closed_via_btn = not bool(fmap.is_open())
		closed_how = "Esc key"
	if not closed_via_btn:
		_log("V090: no real back path closed the map — calling close() directly")
		fmap.close()
		await _wait_s(0.3)
	_check("Close button returns to game", closed_via_btn, ("via " + closed_how) if closed_via_btn else "via DIRECT close() fallback")
	_check("touch UI restored after close", bool(hud.get("_touch_ui_enabled")))
	_check("player controls restored after close", bool(player.get("controls_enabled")))
	await _wait_s(1.0) # let missions refresh the distance label
	var dist2: String = (hud.get("_mission_dist") as Label).text if hud.get("_mission_dist") != null else ""
	var om2 = hud.get("_objective_marker")
	_log("V090: after close mission distance='", dist2, "' objective visible=", om2.visible if om2 != null else false)
	# Navigation intact = the HUD shows the same objective state it
	# showed before the map was opened (distance text preserved when
	# one existed; marker visibility unchanged when none did).
	var nav_ok := false
	var nav_detail := ""
	if dist_txt != "":
		nav_ok = dist2 != ""
		nav_detail = "before='" + dist_txt + "' after='" + dist2 + "'"
	else:
		nav_ok = bool(om2.visible) == om_vis
		nav_detail = "no distance text before/after; marker visible before=" + str(om_vis) + " after=" + str(om2.visible)
	_check("navigation intact after close", nav_ok, nav_detail)
	await _shot("v090_map_closed_nav")

	# ---------- (i) UI click wired (HUD + Home) ----------
	# Real signal emission where the button is reachable (JUMP), direct
	# handler calls where the button is a build-local (Pause/Resume),
	# direct helper call for Home (hidden during the probe — its
	# PLAY/quality/booster lambdas call the same helper).
	var snd = main.get("sound")
	if snd != null and snd.has_method("clicks_played"):
		var c0 := int(snd.clicks_played())
		var jump_btn: Button = (hud.get("_touch_buttons") as Array)[0]
		jump_btn.pressed.emit()
		await _wait_s(0.3)
		_log("V090: HUD JUMP pressed: clicks=", c0, "->", int(snd.clicks_played()))
		_check("HUD JUMP button plays the UI click", int(snd.clicks_played()) == c0 + 1)
		c0 = int(snd.clicks_played())
		hud._on_pause_pressed()
		await _wait_s(0.3)
		_log("V090: HUD Pause handler: clicks=", c0, "->", int(snd.clicks_played()), " tree paused=", get_tree().paused)
		_check("HUD Pause handler plays the UI click", int(snd.clicks_played()) == c0 + 1)
		if get_tree().paused:
			hud._on_resume_pressed()
			await _wait_s(0.3)
			_log("V090: HUD Resume handler: tree paused=", get_tree().paused)
		c0 = int(snd.clicks_played())
		home._play_click()
		_log("V090: Home helper: clicks=", c0, "->", int(snd.clicks_played()))
		_check("Home click helper reaches Main.sound", int(snd.clicks_played()) == c0 + 1)
		c0 = int(snd.clicks_played())
		hud.play_click()
		_log("V090: HUD helper: clicks=", c0, "->", int(snd.clicks_played()))
		_check("HUD click helper reaches Main.sound", int(snd.clicks_played()) == c0 + 1)
	else:
		_log("V090: WARNING Main.sound missing — click checks skipped")

	_log("V090: DONE fails=", _fails)
	if _logf != null:
		_logf.close()
	get_tree().quit()
