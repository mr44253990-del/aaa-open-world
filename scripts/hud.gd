# RAKIB OPEN WORLD — HUD: health/stamina, compass, minimap, zone label,
# FPS + quality toggle, touch buttons (JUMP/SPRINT/INTERACT), pause, toast.
# All UI is built in code so the scene file stays small.
class_name HUD
extends CanvasLayer

var player: Player
var world: Node # World (has apply_quality, get_zone_at, map texture path)
var main: Node # Main (has pause_game/resume_game/quit_to_home)

var touch: TouchControls
var _health_bar: ProgressBar
var _stamina_bar: ProgressBar
var _compass_label: RichTextLabel # v0.6.0 Phase 5: direction strip (BBCode, current dir gold)
var _zone_label: Label
var _zone_sub: Label # v0.6.0 Phase 5: one-line welcome under the zone name
var _fps_label: Label
var _toast_label: Label
var _minimap_rect: TextureRect
var _minimap_marker: ColorRect
var _minimap_marker_back: ColorRect # white ring behind the red player dot
var _minimap_arrow: Label # v0.6.0 Phase 5: ▲ facing indicator on the player dot
var _minimap_dir: ColorRect
var _pause_panel: PanelContainer
var _pause_wrap: CenterContainer # v0.7.0 W3: full-rect wrapper that TRULY centres the pause panel
var _booster_check: CheckButton # v0.6.0 Phase 6: FPS Booster toggle
var _quality_buttons: Array[Button] = []
# v0.7.0 W3 — graphics settings state (single source of truth for
# the HUD + pause panel; Home mirrors it via signals + save.cfg).
# quality 0 Low / 1 Med / 2 High / 3 Ultra; res_scale 0.7-1.0 is the
# REAL viewport rendering scale (Worker 4 floor: was 0.5-1.0);
# dynamic_res lets the Booster move it live (when OFF the slider
# value is the fixed scale).
var _gfx_quality: int = 1
var _gfx_res_scale: float = 1.0
var _gfx_booster: bool = true
var _gfx_dynamic_res: bool = true
var _gfx_texture_quality: int = 1 # v0.9.0 U3 W4: 0 High / 1 Med / 2 Low (128 px, no normals)
# v1.0.0 Final (Worker 4): extra phone settings (-1 Auto, see
# SaveSystem.EXTRA_DEFAULTS). Applied in apply_graphics_settings.
var _gfx_shadow: int = -1
var _gfx_clouds: int = -1
var _gfx_npc: int = -1
var _gfx_draw: int = -1
var _extra_buttons: Dictionary = {} # key -> Array[Button]
var _tex_buttons: Array[Button] = [] # pause-panel texture-quality buttons
var _res_slider: HSlider # pause-panel resolution slider
var _res_label: Label
var _dynamic_check: CheckButton # pause-panel dynamic resolution toggle
var _pause_quality_buttons: Array[Button] = []
# v1.0.0 Final (Worker 5): sound settings in the pause panel —
# same three settings as Home (music / ambient volume, music mute).
var _gfx_music_volume: float = 0.8
var _gfx_ambient_volume: float = 1.0
var _gfx_music_muted: bool = false
var _music_slider: HSlider
var _music_label: Label
var _ambient_slider: HSlider
var _ambient_label: Label
var _music_mute_check: CheckButton
var _syncing_sound: bool = false
var _syncing_home: bool = false # guard: programmatic Home sync must not re-emit
var _home_node: Node = null
var _zone_fade: float = 0.0
var _current_zone: int = -1
var _fps_accum: float = 0.0
var _fps_frames: int = 0
var _mission_title: Label
var _mission_prog: Label
var _mission_dist: Label
var _banner_label: Label # v0.6.0 Phase 4: big centre banner for accept/complete
var _banner_color: Color = GOLD # v0.8.0 W2: colour of the banner now showing (for dialogue deferral)
# v0.6.0 Phase 4b: the banner is driven by HUD._process (delta timers),
# NOT by tweens and NOT by a queue. Why: in the VM the game runs at
# ~1 fps and SceneTreeTween time runs ~30x slower than wall time
# (proven: the first tween banner took ~80 s to finish, the queue
# backed up to 11 stale banners). A tween queue is correct on a
# 60 fps phone but unverifiable and wrong-looking here. _process
# timers use the same delta as the rest of the HUD (zone fade), so
# the banner behaves the same in the VM and on the phone.
var _banner_hold: float = 0.0 # seconds left at full alpha
var _banner_pending_text: String = ""
var _banner_pending_color: Color = GOLD
var _banner_pending_t: float = 0.0 # seconds until the pending banner shows
var _tracker_pulse_t: float = 0.0 # mission-tracker pop timer (same reason)
var _objective_marker: ColorRect
var _objective_back: ColorRect # white diamond outline behind the gold objective dot
var _talk_label: Label
var _dialogue_panel: PanelContainer
var _dialogue_name: Label
var _dialogue_lines: VBoxContainer
var _dialogue_open: bool = false

const GOLD := Color(1.0, 0.84, 0.3)
const PANEL_BG := Color(0.05, 0.06, 0.08, 0.72)
# v0.8.0 W2: minimap geometry (1280x720 design space). The map content
# is MINIMAP_SIZE * MAP_ZOOM px and pans inside the 180x180 clip, so
# the player stays centred and streets read at 2x zoom.
const MINIMAP_SIZE := 180.0
const MAP_ZOOM := 2.0
const MINIMAP_CONTENT := MINIMAP_SIZE * MAP_ZOOM
# v0.9.0 Update 4 Part A: the pan is an AtlasTexture REGION, not a
# moved 360 px TextureRect. The old design moved a 360x360 content
# rect inside the 180 clip, so _minimap_rect.get_global_rect() was
# 360x360 and bled up to 180 px past the clip on every side — it
# overlapped the mission board at 1280x720 and sat partly off-screen
# (y -70.8), failing the E2E "board does NOT cover minimap" check in
# both Update 3 runs. Now the rect IS the 180x180 visible dial (its
# global rect is always on-screen and can never touch the board,
# which stops 8 px short of the top-right column), and the 2x zoom
# pan is the atlas region: a 512 px window of the 1024 px map,
# centred on the player and clamped to the map edges — the visible
# window is pixel-identical to the old pan (180/360 of the map).
var _minimap_atlas: AtlasTexture = null
var _minimap_region_origin := Vector2(256, 256) # px, top-left of the 512 region

func bind(p_player: Player, p_world: Node, p_main: Node) -> void:
	# v1.0.0 Final (Worker 4): THE PAUSE-TRAP FIX. Main.pause_game
	# sets get_tree().paused = true. This HUD used to be
	# PROCESS_MODE_INHERIT, so while paused it stopped receiving
	# input entirely — every pause-panel button (Resume, Save &
	# Home, Quit, FPS Booster, quality, resolution, textures) was
	# DEAD, and Main._unhandled_input (also INHERIT) could not hear
	# Esc to resume either. The game could pause but never resume:
	# exactly the user's "settings do NOT work from inside". HUD
	# is now ALWAYS, so the pause UI works while paused — and the
	# pause toggle lives here too (see _unhandled_input). World /
	# Player / DayNight / CarManager stay INHERIT under Main, so
	# the game itself still freezes while paused; only the UI runs.
	# (SoundSystem was already ALWAYS; this follows that pattern.)
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = p_player
	world = p_world
	main = p_main
	touch = TouchControls.new()
	add_child(touch)
	touch.look_delta.connect(_on_look_delta)
	# v0.7.0 W3: graphics settings start from the Home screen (which
	# already loaded save.cfg) so both screens agree; fall back to
	# the save file when there is no Home node (probes).
	_home_node = get_parent().get_node_or_null("Home") if get_parent() != null else null
	if _home_node != null:
		_gfx_quality = clampi(int(_home_node.get("quality")), 0, 3)
		_gfx_booster = bool(_home_node.get("fps_booster"))
		_gfx_res_scale = clampf(float(_home_node.get("res_scale")), 0.7, 1.0)
		_gfx_dynamic_res = bool(_home_node.get("dynamic_res"))
		_gfx_texture_quality = clampi(int(_home_node.get("texture_quality")), 0, 2)
		# v1.0.0 Final (Worker 4): extra settings ride along too.
		var ex: Dictionary = SaveSystem.load_extra_settings()
		_gfx_shadow = int(_home_node.get("extra_shadow")) if _home_node.get("extra_shadow") != null else int(ex["shadow"])
		_gfx_clouds = int(_home_node.get("extra_clouds")) if _home_node.get("extra_clouds") != null else int(ex["clouds"])
		_gfx_npc = int(_home_node.get("extra_npc")) if _home_node.get("extra_npc") != null else int(ex["npc"])
		_gfx_draw = int(_home_node.get("extra_draw")) if _home_node.get("extra_draw") != null else int(ex["draw"])
		if _home_node.has_signal("quality_changed"):
			_home_node.quality_changed.connect(_on_home_quality_changed)
		if _home_node.has_signal("booster_changed"):
			_home_node.booster_changed.connect(_on_home_booster_changed)
		if _home_node.has_signal("res_scale_changed"):
			_home_node.res_scale_changed.connect(_on_home_res_changed)
		if _home_node.has_signal("dynamic_res_changed"):
			_home_node.dynamic_res_changed.connect(_on_home_dynamic_changed)
		if _home_node.has_signal("texture_quality_changed"):
			_home_node.texture_quality_changed.connect(_on_home_texture_changed)
		if _home_node.has_signal("extra_changed"):
			_home_node.extra_changed.connect(_on_home_extra_changed)
		# v1.0.0 Final (Worker 5): sound settings ride along too.
		if _home_node.get("music_volume") != null:
			_gfx_music_volume = clampf(float(_home_node.get("music_volume")), 0.0, 1.0)
		if _home_node.get("ambient_volume") != null:
			_gfx_ambient_volume = clampf(float(_home_node.get("ambient_volume")), 0.0, 1.0)
		if _home_node.get("music_muted") != null:
			_gfx_music_muted = bool(_home_node.get("music_muted"))
		if _home_node.has_signal("sound_changed"):
			_home_node.sound_changed.connect(_on_home_sound_changed)
	else:
		var s := SaveSystem.load_settings()
		_gfx_quality = int(s["quality"])
		_gfx_booster = bool(s["fps_booster"])
		_gfx_res_scale = float(s["res_scale"])
		_gfx_dynamic_res = bool(s["dynamic_res"])
		_gfx_texture_quality = int(s["texture_quality"])
		var ex2: Dictionary = SaveSystem.load_extra_settings()
		_gfx_shadow = int(ex2["shadow"])
		_gfx_clouds = int(ex2["clouds"])
		_gfx_npc = int(ex2["npc"])
		_gfx_draw = int(ex2["draw"])
	_build()

func _on_look_delta(d: Vector2) -> void:
	if player:
		player.apply_touch_look(d)

# v1.0.0 Final (Worker 4): the pause toggle lives HERE, not in
# Main. This HUD is PROCESS_MODE_ALWAYS, so this fires while the
# tree is paused (Main._unhandled_input is INHERIT and goes deaf
# the moment pause_game() runs — the old code could pause but
# never resume via Esc). While unpaused it behaves exactly as
# Main's old handler did.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and main != null and bool(main.get("_playing")):
		if bool(main.get("_paused")):
			main.resume_game()
		else:
			main.pause_game()

# v0.9.0 Update 2 (Worker 1): the REAL UI click (sound.gd API —
# Main.sound.play_click(), never synthesised, silent if the file is
# missing). Every button handler in this file calls it; the
# FullscreenMap routes its clicks through here too.
func play_click() -> void:
	if main == null:
		return
	var s = main.get("sound")
	if s != null and s.has_method("play_click"):
		s.play_click()

# ---------------- UI construction ----------------
func _mk_label(text: String, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

func _mk_button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", GOLD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.12, 0.78)
	sb.border_color = Color(1, 0.84, 0.3, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(0.25, 0.2, 0.05, 0.85)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	return b

# v0.8.0 W2: glassy touch buttons (JUMP / SPRINT / INTERACT / PAUSE) —
# one shared style so the four controls read as a set: semi-transparent
# dark pill, thin gold border, gold text, generous padding, soft drop
# shadow. radius is per-button (JUMP is a full circle, the rest pills).
func _mk_touch_button(text: String, size: int, radius: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", GOLD)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	b.add_theme_constant_override("shadow_offset_x", 1)
	b.add_theme_constant_override("shadow_offset_y", 1)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.55)
	sb.border_color = Color(1, 0.84, 0.3, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(0.16, 0.13, 0.05, 0.72)
	sb2.border_color = Color(1, 0.84, 0.3, 0.9)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

# v1.0.0 Final (Worker 5): thick phone-friendly slider (same as
# Home._mk_slider — big gold grabber icon, thick track). The old
# default sliders were a thin track with a tiny knob, hard to see
# or drag on a phone (Worker 4 open item).
# v1.0.0 Final (Worker 5): picture tile for a settings row (same
# as Home._mk_pic_tile — every setting gets a picture, not a plain
# text row).
func _mk_pic_tile(tex_path: String, size: int = 40) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceLoader.exists(tex_path):
		t.texture = load(tex_path) as Texture2D
	else:
		t.modulate = GOLD
	return t

func _mk_slider(min_v: float, max_v: float, step: float, value: float, width: float = 150.0) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(width, 30)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.65)
	bg.set_corner_radius_all(5)
	bg.content_margin_top = 4
	bg.content_margin_bottom = 4
	s.add_theme_stylebox_override("slider", bg)
	var fg := StyleBoxFlat.new()
	fg.bg_color = GOLD
	fg.set_corner_radius_all(5)
	fg.content_margin_top = 4
	fg.content_margin_bottom = 4
	s.add_theme_stylebox_override("grabber_area", fg)
	var grab_icon := _make_grabber_icon()
	s.add_theme_icon_override("grabber", grab_icon)
	s.add_theme_icon_override("grabber_highlight", grab_icon)
	s.add_theme_icon_override("grabber_disabled", grab_icon)
	return s

func _make_grabber_icon() -> Texture2D:
	var d := 28
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(d / 2.0, d / 2.0)
	for y in d:
		for x in d:
			var dist := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c)
			if dist <= d / 2.0 - 1.0:
				img.set_pixel(x, y, Color(1.0, 0.92, 0.6, 1.0) if dist < d / 2.0 - 3.0 else Color(0.5, 0.38, 0.05, 1.0))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

func _mk_bar(fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(220, 16)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background", bg)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("fill", fg)
	return bar

func _build() -> void:
	# v1.0.0 Final (cinematic, W3): subtle vignette (technique 9) —
	# darkened corners (~0.22 max) focus the eye to frame centre
	# like a camera lens. Generated radial texture, first child so
	# every UI element draws above it. Grain is NOT added: Godot
	# has no built-in grain and a fullscreen grain shader costs a
	# pass on Low for a whisper of an effect.
	var vig := TextureRect.new()
	vig.texture = _make_vignette_texture()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	# Letterbox bars for cinematic shots (cinematic.gd golden orbit
	# / sweeps): 8% top + bottom, hidden in normal play.
	_letter_top = ColorRect.new()
	_letter_top.color = Color(0, 0, 0, 1)
	_letter_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_letter_top.custom_minimum_size = Vector2(0, 86)
	_letter_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_top.visible = false
	add_child(_letter_top)
	_letter_bottom = ColorRect.new()
	_letter_bottom.color = Color(0, 0, 0, 1)
	_letter_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_letter_bottom.custom_minimum_size = Vector2(0, 86)
	_letter_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letter_bottom.visible = false
	add_child(_letter_bottom)
	# Crosshair
	var cross := Label.new()
	cross.text = "+"
	cross.add_theme_font_size_override("font_size", 26)
	cross.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-8, -14)
	add_child(cross)

	# Top-left: health + stamina + mission tracker, inside one clean
	# dark panel (v0.6.0 Phase 5 — the old bare labels floated over
	# the 3D view and the WASD hint line cluttered the tracker; the
	# hint now lives on the home screen only).
	var tl_panel := PanelContainer.new()
	var tlsb := StyleBoxFlat.new()
	tlsb.bg_color = Color(0.05, 0.06, 0.08, 0.68)
	tlsb.border_color = Color(1, 0.84, 0.3, 0.35)
	tlsb.set_border_width_all(2)
	tlsb.set_corner_radius_all(14)
	tlsb.content_margin_left = 14
	tlsb.content_margin_right = 14
	tlsb.content_margin_top = 10
	tlsb.content_margin_bottom = 10
	tl_panel.add_theme_stylebox_override("panel", tlsb)
	tl_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl_panel.position = Vector2(16, 14)
	add_child(tl_panel)
	var tl := VBoxContainer.new()
	tl.add_theme_constant_override("separation", 6)
	tl_panel.add_child(tl)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	var hl := _mk_label("HP", 18, GOLD)
	hrow.add_child(hl)
	_health_bar = _mk_bar(Color(0.85, 0.2, 0.25))
	hrow.add_child(_health_bar)
	tl.add_child(hrow)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	srow.add_child(_mk_label("ST", 18, GOLD))
	_stamina_bar = _mk_bar(Color(0.2, 0.75, 0.35))
	srow.add_child(_stamina_bar)
	tl.add_child(srow)
	# Mission tracker (v0.2): header + title + one-line progress/distance
	var mt := _mk_label("— MISSION —", 13, GOLD)
	tl.add_child(mt)
	_mission_title = _mk_label("Welcome to the City", 16, Color.WHITE)
	tl.add_child(_mission_title)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	_mission_prog = _mk_label("0/1", 14, GOLD)
	mrow.add_child(_mission_prog)
	mrow.add_child(_mk_label("•", 14, Color(1, 1, 1, 0.5)))
	_mission_dist = _mk_label("", 14, Color(1, 1, 1, 0.75))
	mrow.add_child(_mission_dist)
	tl.add_child(mrow)

	# Top-center: compass strip + zone name + zone welcome line
	var tc := VBoxContainer.new()
	tc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc.position = Vector2(-160, 12)
	tc.custom_minimum_size = Vector2(320, 0)
	tc.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(tc)
	_compass_label = RichTextLabel.new()
	_compass_label.bbcode_enabled = true
	_compass_label.fit_content = true
	_compass_label.scroll_active = false
	_compass_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_compass_label.add_theme_font_size_override("normal_font_size", 18)
	_compass_label.add_theme_font_size_override("bold_font_size", 20)
	_compass_label.add_theme_color_override("default_color", Color(1, 1, 1, 0.85))
	_compass_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_compass_label.add_theme_constant_override("shadow_offset_x", 1)
	_compass_label.add_theme_constant_override("shadow_offset_y", 1)
	tc.add_child(_compass_label)
	_zone_label = _mk_label("", 30, GOLD)
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tc.add_child(_zone_label)
	_zone_sub = _mk_label("", 15, Color(1, 1, 1, 0.75))
	_zone_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tc.add_child(_zone_sub)

	# Top-right: pause, minimap, fps, quality
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.position = Vector2(-352, 12)
	tr.add_theme_constant_override("separation", 6)
	tr.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(tr)
	var pause_btn := _mk_touch_button("II  Pause", 16)
	pause_btn.pressed.connect(_on_pause_pressed)
	tr.add_child(pause_btn)
	# v0.8.0 W2: ROUND minimap, zoomed in (MAP_ZOOM 2.0x).
	# v0.9.0 Update 4 Part A: the zoom/pan is an AtlasTexture region
	# on this 180x180 rect (see the MINIMAP note above) — the rect
	# never moves, so its global rect is exactly the visible dial.
	var map_clip := Control.new()
	map_clip.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	# v0.8.0 W2: SHRINK_CENTER — without this the VBox stretches the
	# clip to the column width (~340 px) and the "round" dial renders
	# as a wide ellipse (seen in the first mech shot).
	map_clip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	map_clip.clip_contents = true
	tr.add_child(map_clip)
	_minimap_rect = TextureRect.new()
	_minimap_rect.name = "MinimapRect"
	_minimap_rect.custom_minimum_size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_minimap_rect.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_minimap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_minimap_rect.texture = _load_map_texture()
	if _minimap_rect.texture != null:
		_minimap_atlas = AtlasTexture.new()
		_minimap_atlas.atlas = _minimap_rect.texture
		_minimap_atlas.region = Rect2(_minimap_region_origin, Vector2(512, 512))
		# Keep the atlas identifiable as the map texture so
		# FullscreenMap._find_minimap (texture-path match) still
		# hooks it; it also matches by node name now (see there).
		_minimap_atlas.resource_path = "res://terrain/map_topdown.png"
		_minimap_rect.texture = _minimap_atlas
	map_clip.add_child(_minimap_rect)
	# gold objective marker on the minimap (v0.2, hidden until a mission sets it)
	# v0.6.0 Phase 5: a diamond (rotated square) with a white outline, so it
	# reads as a waypoint instead of a plain gold square.
	_objective_back = ColorRect.new()
	_objective_back.color = Color(1, 1, 1, 0.95)
	_objective_back.custom_minimum_size = Vector2(16, 16)
	_objective_back.position = Vector2(-20, -20)
	_objective_back.visible = false
	_objective_back.pivot_offset = Vector2(8, 8)
	_objective_back.rotation = PI / 4.0
	_minimap_rect.add_child(_objective_back)
	_objective_marker = ColorRect.new()
	_objective_marker.color = Color(1.0, 0.8, 0.15)
	_objective_marker.custom_minimum_size = Vector2(12, 12)
	_objective_marker.position = Vector2(-20, -20)
	_objective_marker.visible = false
	_objective_marker.pivot_offset = Vector2(6, 6)
	_objective_marker.rotation = PI / 4.0
	_minimap_rect.add_child(_objective_marker)
	# player marker on the minimap (child of the TextureRect):
	# white ring + red dot + a ▲ that rotates with the player's facing,
	# so the map always shows WHERE the player is AND which way they face.
	_minimap_marker_back = ColorRect.new()
	_minimap_marker_back.color = Color(1, 1, 1, 0.95)
	_minimap_marker_back.custom_minimum_size = Vector2(14, 14)
	_minimap_marker_back.position = Vector2(MINIMAP_SIZE * 0.5 - 7, MINIMAP_SIZE * 0.5 - 7)
	_minimap_rect.add_child(_minimap_marker_back)
	_minimap_marker = ColorRect.new()
	_minimap_marker.color = Color(1, 0.2, 0.25)
	_minimap_marker.custom_minimum_size = Vector2(10, 10)
	_minimap_marker.position = Vector2(MINIMAP_SIZE * 0.5 - 5, MINIMAP_SIZE * 0.5 - 5)
	_minimap_rect.add_child(_minimap_marker)
	_minimap_arrow = Label.new()
	_minimap_arrow.text = "▲"
	_minimap_arrow.add_theme_font_size_override("font_size", 15)
	_minimap_arrow.add_theme_color_override("font_color", Color(1, 0.2, 0.25))
	_minimap_arrow.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.9))
	_minimap_arrow.add_theme_constant_override("shadow_offset_x", 1)
	_minimap_arrow.add_theme_constant_override("shadow_offset_y", 1)
	_minimap_arrow.custom_minimum_size = Vector2(20, 20)
	_minimap_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_minimap_arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_minimap_arrow.pivot_offset = Vector2(10, 10)
	_minimap_arrow.position = Vector2(MINIMAP_SIZE * 0.5 - 10, MINIMAP_SIZE * 0.5 - 10)
	_minimap_rect.add_child(_minimap_arrow)
	# v0.8.0 W2: circular mask on top of the map content (drawn after
	# it, so it also covers markers that drift outside the dial).
	var map_mask := TextureRect.new()
	map_mask.texture = _make_minimap_mask()
	map_mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_clip.add_child(map_mask)
	_fps_label = _mk_label("FPS --", 16, Color(1, 1, 1, 0.85))
	tr.add_child(_fps_label)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 6)
	qrow.add_child(_mk_label("Quality:", 15))
	for qname in ["Low", "Med", "High", "Ultra"]: # v0.7.0 W3: Ultra added
		var qb := _mk_button(qname, 13)
		var qi := ["Low", "Med", "High", "Ultra"].find(qname)
		qb.pressed.connect(_on_quality_pressed.bind(qi))
		_quality_buttons.append(qb)
		qrow.add_child(qb)
	tr.add_child(qrow)

	# Bottom-right touch buttons (v0.8.0 W2 glassy redesign, one set:
	# JUMP is a full circle, SPRINT / INTERACT matching pills).
	# Layout (1280x720 design space) keeps them clear of the banner
	# (ends y 532, x 1120): INTERACT bottom 480, JUMP left 1152,
	# SPRINT top 540.
	var jump_btn := _mk_touch_button("JUMP", 20, 52)
	jump_btn.custom_minimum_size = Vector2(104, 104)
	jump_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_btn.position = Vector2(-124, -224)
	jump_btn.pressed.connect(_on_jump_pressed)
	add_child(jump_btn)
	var sprint_btn := _mk_touch_button("SPRINT", 15)
	sprint_btn.custom_minimum_size = Vector2(120, 64)
	sprint_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sprint_btn.position = Vector2(-248, -180)
	sprint_btn.button_down.connect(func() -> void: _set_sprint(true))
	sprint_btn.button_up.connect(func() -> void: _set_sprint(false))
	add_child(sprint_btn)
	var interact_btn := _mk_touch_button("INTERACT", 15)
	interact_btn.custom_minimum_size = Vector2(132, 64)
	interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	interact_btn.position = Vector2(-152, -304)
	interact_btn.pressed.connect(_on_interact_pressed)
	add_child(interact_btn)
	_touch_buttons.append(jump_btn)
	_touch_buttons.append(sprint_btn)
	_touch_buttons.append(interact_btn)

	# Toast (centre-bottom)
	_toast_label = _mk_label("", 18, GOLD)
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_label.position = Vector2(-300, -90)
	_toast_label.custom_minimum_size = Vector2(600, 30)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_toast_label)

	# Talk prompt (above the toast, v0.2; v0.3: shorter text + wider label
	# so it can never be cut off — was "Press E / INTERAC…" in v0.2)
	_talk_label = _mk_label("", 16, Color(1.0, 0.9, 0.5))
	_talk_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_talk_label.position = Vector2(-360, -130)
	_talk_label.custom_minimum_size = Vector2(720, 28)
	_talk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_talk_label)

	# Mission banner (v0.6.0 Phase 4, v0.8.0 W2 redesign): a slim bar in
	# the LOWER-CENTRE free band (y 488-532 in the 1280x720 design
	# space), above the talk/toast lines and clear of the touch
	# buttons (SPRINT top y 540, INTERACT bottom y 480, JUMP left
	# x 1152). Why it moved: the old top-centre banner (y 130, 800 px,
	# font 34) GREW with its text — a long "New Mission: ..." title
	# measured 1832 px wide in the mech probe and drew across the
	# minimap + tracker and off the right screen edge. This bar is
	# capped at 960 px with clip + ellipsis, so it can never reach the
	# minimap (top-right column x >= 928), the tracker (x <= ~330),
	# or the buttons — and while dialogue is open it is deferred
	# (see show_banner / _update_banner / show_dialogue) so it can
	# never draw over the dialogue panel either.
	# v1.0.0 FINAL (Worker 6): that "slim bar" still read in every
	# compare shot as a LARGE GOLD LINE across mid-frame — 30 pt
	# gold text with no background, 960 px wide, floating over the
	# 3D view at y 488. Now a genuinely small bottom bar: font 20,
	# 720 px wide, on a dark pill background so it reads as a bar,
	# not bare gold text. Position stays y 488 (the old slot): the
	# band below is NOT free — the car GET IN label sits at y 525
	# and its button at y 570, the talk line at y 590, the toast at
	# y 630 — a 34 px bar at y 488-522 fits the only clear slot.
	# modulate still fades the whole control (label + pill) in
	# _update_banner.
	_banner_label = _mk_label("", 20, GOLD)
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.position = Vector2(-360, 488)
	_banner_label.custom_minimum_size = Vector2(720, 34)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.clip_text = true
	_banner_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_banner_label.pivot_offset = Vector2(360, 17)
	_banner_label.modulate = Color(1, 1, 1, 0)
	var _banner_bg := StyleBoxFlat.new()
	_banner_bg.bg_color = Color(0.04, 0.05, 0.08, 0.85)
	_banner_bg.border_color = Color(1.0, 0.84, 0.3, 0.6)
	_banner_bg.set_border_width_all(1)
	_banner_bg.set_corner_radius_all(17)
	_banner_bg.content_margin_left = 16
	_banner_bg.content_margin_right = 16
	_banner_label.add_theme_stylebox_override("normal", _banner_bg)
	add_child(_banner_label)

	# Dialogue panel (v0.2, hidden until talking to an NPC)
	_dialogue_panel = PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.04, 0.05, 0.08, 0.95)
	dsb.border_color = GOLD
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(14)
	dsb.content_margin_left = 24
	dsb.content_margin_right = 24
	dsb.content_margin_top = 18
	dsb.content_margin_bottom = 18
	_dialogue_panel.add_theme_stylebox_override("panel", dsb)
	# v0.4: panel moved to the LEFT side (PRESET_CENTER_LEFT, x=24) —
	# centred it covered the minimap + Quality buttons top-right in
	# npc_dialogue.png, and the name label sat half behind the panel.
	# Left-centre keeps it clear of the minimap, the mission tracker
	# (top-left, ends ~y 200) and the touch buttons (bottom-right, and
	# hidden while dialogue is open anyway).
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_dialogue_panel.position = Vector2(24, -100)
	_dialogue_panel.custom_minimum_size = Vector2(520, 0)
	_dialogue_panel.visible = false
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	_dialogue_name = _mk_label("", 22, GOLD)
	_dialogue_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dv.add_child(_dialogue_name)
	_dialogue_lines = VBoxContainer.new()
	_dialogue_lines.add_theme_constant_override("separation", 8)
	dv.add_child(_dialogue_lines)
	var close_btn := _mk_button("Close  •  বন্ধ করুন", 16)
	close_btn.pressed.connect(func() -> void: play_click(); hide_dialogue())
	dv.add_child(close_btn)
	_dialogue_panel.add_child(dv)
	add_child(_dialogue_panel)

	# Pause panel (hidden)
	# v0.7.0 W3: the panel lives in a full-rect CenterContainer so it
	# is REALLY centred no matter how tall its content grows. The old
	# PRESET_CENTER + content-sized panel anchored its top-left near
	# the screen centre and grew DOWNWARD — with the 3 new graphics
	# rows the resolution slider + dynamic toggle fell off the bottom
	# of a 1080p screen (seen in v070_pause_settings.png, first take).
	_pause_wrap = CenterContainer.new()
	_pause_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_wrap.visible = false
	add_child(_pause_wrap)
	_pause_panel = PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.05, 0.07, 0.95)
	psb.border_color = GOLD
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(14)
	psb.content_margin_left = 24
	psb.content_margin_right = 24
	psb.content_margin_top = 16
	psb.content_margin_bottom = 16
	_pause_panel.add_theme_stylebox_override("panel", psb)
	_pause_panel.custom_minimum_size = Vector2(340, 0)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	# v1.0.0 Final (Worker 4): header row — PAUSED + a plain "X"
	# close button (resumes). The user reported no X to close
	# settings from inside the game; the pause panel had no close
	# control at all, only Resume/Save/Quit at the bottom.
	var phead := HBoxContainer.new()
	phead.alignment = BoxContainer.ALIGNMENT_CENTER
	phead.add_theme_constant_override("separation", 10)
	var ptitle := _mk_label("PAUSED", 30, GOLD)
	ptitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ptitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	phead.add_child(ptitle)
	var px := _mk_button("X", 20)
	px.custom_minimum_size = Vector2(52, 44)
	px.pressed.connect(_on_resume_pressed)
	phead.add_child(px)
	# v1.0.0 Final (Worker 4): the header stays FIXED at the top;
	# everything below it scrolls. The 4 new PHONE rows made the
	# panel taller than the 720 px logical viewport (probe B shot:
	# the Draw-distance row ran off the bottom of the phone
	# screen), so the body lives in a ScrollContainer capped at
	# 560 px — header + body ≈ 620 px, fits with room to spare.
	# (pv is the scrollable body; phead joins the outer VBox below.)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var resume_btn := _mk_button("Resume", 18)
	resume_btn.pressed.connect(_on_resume_pressed)
	pv.add_child(resume_btn)
	var save_btn := _mk_button("Save & Home", 18)
	save_btn.pressed.connect(_on_save_home_pressed)
	pv.add_child(save_btn)
	var quit_btn := _mk_button("Quit to Home", 18)
	quit_btn.pressed.connect(_on_quit_home_pressed)
	pv.add_child(quit_btn)
	# v0.6.0 Phase 6: FPS Booster toggle in-game (same setting as the
	# home screen checkbox — dynamic resolution 0.75-1.0, no shadows (Worker 4 floor)).
	_booster_check = CheckButton.new()
	_booster_check.text = "FPS Booster"
	_booster_check.button_pressed = true
	_booster_check.toggled.connect(_on_booster_toggled)
	pv.add_child(_booster_check)
	# v0.7.0 W3: full graphics settings in the pause panel — quality
	# row (Low/Med/High/Ultra), resolution slider, dynamic toggle.
	pv.add_child(_mk_label("— GRAPHICS —", 14, GOLD))
	var pqrow := HBoxContainer.new()
	pqrow.add_theme_constant_override("separation", 6)
	for qname in ["Low", "Med", "High", "Ultra"]:
		var qb := _mk_button(qname, 13)
		var qi := ["Low", "Med", "High", "Ultra"].find(qname)
		qb.pressed.connect(_on_quality_pressed.bind(qi))
		_pause_quality_buttons.append(qb)
		pqrow.add_child(qb)
	pv.add_child(pqrow)
	var prrow := HBoxContainer.new()
	prrow.add_theme_constant_override("separation", 8)
	prrow.add_child(_mk_label("Resolution:", 15))
	# v1.0.0 Final (Worker 5): thick phone-friendly slider; floor
	# 0.7 (Worker 4 — below 0.7 the whole frame goes soft).
	_res_slider = _mk_slider(0.7, 1.0, 0.05, _gfx_res_scale, 150.0)
	_res_slider.value_changed.connect(_on_res_slider_changed)
	prrow.add_child(_res_slider)
	_res_label = _mk_label("%d%%" % int(_gfx_res_scale * 100.0), 15, GOLD)
	prrow.add_child(_res_label)
	pv.add_child(prrow)
	# v1.0.0 Final (Worker 4): say WHEN the slider does nothing —
	# with FPS Booster ON + Dynamic ON the Booster owns the scale,
	# so dragging the slider then looked like "settings do not work".
	pv.add_child(_mk_label("Slider applies when Booster OFF or Dynamic OFF", 12, Color(1, 1, 1, 0.55)))
	_dynamic_check = CheckButton.new()
	_dynamic_check.text = "Dynamic resolution"
	_dynamic_check.button_pressed = _gfx_dynamic_res
	_dynamic_check.toggled.connect(_on_dynamic_toggled)
	pv.add_child(_dynamic_check)
	# v0.9.0 Update 3 (W4): texture quality in the pause panel —
	# same setting as the home screen picker. Low = 128 px textures,
	# no normal maps; the weak-phone lifeline.
	pv.add_child(_mk_label("— TEXTURES —", 14, GOLD))
	var ptrow := HBoxContainer.new()
	ptrow.add_theme_constant_override("separation", 6)
	for tname in ["High", "Med", "Low"]:
		var tb := _mk_button(tname, 13)
		var ti := ["High", "Med", "Low"].find(tname)
		tb.pressed.connect(_on_tex_pressed.bind(ti))
		_tex_buttons.append(tb)
		ptrow.add_child(tb)
	pv.add_child(ptrow)
	# v0.9.0 Update 4 Part A: say what the setting does NOT do yet —
	# terrain textures only change on the next build/load (a runtime
	# change swaps the road materials immediately), and GLB prop/NPC
	# textures are embedded and never change. The Home screen picker
	# carries the same note (see home.gd).
	pv.add_child(_mk_label("Terrain textures apply on next load • GLB textures unaffected", 12, Color(1, 1, 1, 0.55)))
	# v1.0.0 Final (Worker 4): extra phone settings in the pause
	# panel too — same four overrides as Home, same live effect.
	pv.add_child(_mk_label("— PHONE —", 14, GOLD))
	_add_extra_row(pv, "Shadows:", "shadow", ["Auto", "Off", "Low", "High"])
	_add_extra_row(pv, "Clouds:", "clouds", ["Auto", "Off", "Few", "Full"])
	_add_extra_row(pv, "People:", "npc", ["Auto", "Few", "Normal", "Many"])
	_add_extra_row(pv, "Draw dist:", "draw", ["Auto", "Near", "Normal", "Far"])
	# v1.0.0 Final (Worker 5): SOUND in the pause panel too — the
	# same three settings as Home (music / ambient volume, music
	# mute), with picture tiles like Home's settings rows. The
	# pause panel is narrow, so each row is label + thick slider.
	pv.add_child(_mk_label("— SOUND —", 14, GOLD))
	var smrow := HBoxContainer.new()
	smrow.add_theme_constant_override("separation", 8)
	smrow.add_child(_mk_pic_tile("res://assets/ui/icons/icon_192.png", 40))
	smrow.add_child(_mk_label("Music:", 14))
	_music_slider = _mk_slider(0.0, 1.0, 0.05, _gfx_music_volume, 130.0)
	_music_slider.value_changed.connect(_on_music_slider_changed)
	smrow.add_child(_music_slider)
	_music_label = _mk_label("%d%%" % int(_gfx_music_volume * 100.0), 14, GOLD)
	smrow.add_child(_music_label)
	pv.add_child(smrow)
	var sarow := HBoxContainer.new()
	sarow.add_theme_constant_override("separation", 8)
	sarow.add_child(_mk_pic_tile("res://assets/ui/backdrop_beach.png", 40))
	sarow.add_child(_mk_label("Ambient:", 14))
	_ambient_slider = _mk_slider(0.0, 1.0, 0.05, _gfx_ambient_volume, 130.0)
	_ambient_slider.value_changed.connect(_on_ambient_slider_changed)
	sarow.add_child(_ambient_slider)
	_ambient_label = _mk_label("%d%%" % int(_gfx_ambient_volume * 100.0), 14, GOLD)
	sarow.add_child(_ambient_label)
	pv.add_child(sarow)
	_music_mute_check = CheckButton.new()
	_music_mute_check.text = "Mute music"
	_music_mute_check.button_pressed = _gfx_music_muted
	_music_mute_check.toggled.connect(_on_music_mute_toggled)
	pv.add_child(_music_mute_check)
	# v1.0.0 Final (Worker 4): assemble — fixed header on top,
	# scrollable body below. (See the header comment above.)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	outer.add_child(phead)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(340, 560)
	scroll.add_child(pv)
	outer.add_child(scroll)
	_pause_panel.add_child(outer)
	_pause_wrap.add_child(_pause_panel)
	_set_touch_buttons_visible(false)

var _touch_buttons: Array[Button] = []
var _touch_before_dialogue: bool = false # touch UI state saved when dialogue opens
var _letter_top: ColorRect = null
var _letter_bottom: ColorRect = null

# v1.0.0 Final (cinematic, W3): radial vignette texture, 480x270,
# transparent in the centre, up to 0.22 black at the corners.
func _make_vignette_texture() -> Texture2D:
	var w := 480
	var h := 270
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var c := Vector2(w / 2.0, h / 2.0)
	var maxd := Vector2(w / 2.0, h / 2.0).length()
	for y in h:
		for x in w:
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c) / maxd
			var a := clampf((d - 0.55) / 0.45, 0.0, 1.0)
			a = a * a * 0.22
			img.set_pixel(x, y, Color(0, 0, 0, a))
	return ImageTexture.create_from_image(img)

# v1.0.0 Final (cinematic, W3): letterbox bars for trailer shots.
func set_letterbox(v: bool) -> void:
	if _letter_top != null:
		_letter_top.visible = v
	if _letter_bottom != null:
		_letter_bottom.visible = v

func _load_map_texture() -> Texture2D:
	var path := "res://terrain/map_topdown.png"
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

# v0.8.0 W2: circular dial mask for the round minimap, generated in
# code (no asset): transparent inside the dial, a gold ring at the
# edge, dark opaque corners so the square viewport reads as a circle.
func _make_minimap_mask() -> Texture2D:
	var s := int(MINIMAP_SIZE)
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c := Vector2(s / 2.0, s / 2.0)
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= 84.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif d <= 88.0:
				img.set_pixel(x, y, Color(1.0, 0.84, 0.3, 0.95))
			else:
				img.set_pixel(x, y, Color(0.05, 0.06, 0.08, 0.96))
	return ImageTexture.create_from_image(img)

var _touch_ui_enabled: bool = false

func set_touch_ui(v: bool) -> void:
	_touch_ui_enabled = v
	if touch:
		touch.set_enabled(v)
	_set_touch_buttons_visible(v)

func _set_touch_buttons_visible(v: bool) -> void:
	for b in _touch_buttons:
		b.visible = v

func _set_sprint(v: bool) -> void:
	if v:
		play_click()
	if player:
		player.touch_sprint = v

func _on_jump_pressed() -> void:
	play_click()
	if player:
		player.jump_pressed()

func _on_interact_pressed() -> void:
	play_click()
	if _dialogue_open:
		hide_dialogue()
		return
	var m = world.get("missions") if world else null
	if m != null:
		m.try_interact()
	else:
		show_toast("Interact — talk to NPCs with the gold ! mark")

func _on_pause_pressed() -> void:
	play_click()
	if main and main.has_method("pause_game"):
		main.pause_game()

func _on_resume_pressed() -> void:
	play_click()
	if main and main.has_method("resume_game"):
		main.resume_game()

func _on_save_home_pressed() -> void:
	play_click()
	if main and main.has_method("save_and_home"):
		main.save_and_home()

func _on_quit_home_pressed() -> void:
	play_click()
	if main and main.has_method("quit_to_home"):
		main.quit_to_home()

# v0.6.0 Phase 6: FPS Booster toggle from the pause menu.
func _on_booster_toggled(pressed: bool) -> void:
	if _syncing_home:
		return
	play_click()
	_gfx_booster = pressed
	apply_graphics_settings()
	show_toast("FPS Booster: " + ("ON" if pressed else "OFF"))

# v0.7.0 W3: resolution slider (pause panel) — the REAL rendering
# resolution. Ignored while the Booster's dynamic resolution is on
# (the Booster owns the scale then); otherwise it is applied at once.
func _on_res_slider_changed(v: float) -> void:
	if _syncing_home:
		return
	_gfx_res_scale = clampf(v, 0.7, 1.0) # Worker 4 floor: was 0.5
	if _res_label != null:
		_res_label.text = "%d%%" % int(_gfx_res_scale * 100.0)
	apply_graphics_settings()

# v0.7.0 W3: dynamic-resolution toggle (pause panel).
func _on_dynamic_toggled(pressed: bool) -> void:
	if _syncing_home:
		return
	play_click()
	_gfx_dynamic_res = pressed
	apply_graphics_settings()
	show_toast("Dynamic resolution: " + ("ON" if pressed else "OFF"))

# v0.7.0 W3: Home-screen settings changes arrive here (HUD mirrors
# the Home screen; Main also handles quality/booster for the world).
func _on_home_quality_changed(q: int) -> void:
	if _syncing_home:
		return
	_gfx_quality = clampi(q, 0, 3)
	_highlight_quality(_gfx_quality)
	if world != null and bool(world.get("built")):
		apply_graphics_settings()

func _on_home_booster_changed(b: bool) -> void:
	if _syncing_home:
		return
	_gfx_booster = b
	if _booster_check != null:
		_booster_check.button_pressed = b
	if world != null and bool(world.get("built")):
		apply_graphics_settings()

func _on_home_res_changed(f: float) -> void:
	if _syncing_home:
		return
	_gfx_res_scale = clampf(f, 0.7, 1.0) # Worker 4 floor: was 0.5
	if world != null and bool(world.get("built")):
		apply_graphics_settings()

func _on_home_dynamic_changed(b: bool) -> void:
	if _syncing_home:
		return
	_gfx_dynamic_res = b
	if _dynamic_check != null:
		_dynamic_check.button_pressed = b
	if world != null and bool(world.get("built")):
		apply_graphics_settings()

# v0.9.0 Update 3 (W4): Home-screen texture-quality changes arrive here.
func _on_home_texture_changed(q: int) -> void:
	if _syncing_home:
		return
	_gfx_texture_quality = clampi(q, 0, 2)
	_highlight_texture(_gfx_texture_quality)
	if world != null and bool(world.get("built")):
		apply_graphics_settings()

# v0.9.0 Update 3 (W4): pause-panel texture-quality buttons.
func _on_tex_pressed(q: int) -> void:
	play_click()
	_gfx_texture_quality = clampi(q, 0, 2)
	apply_graphics_settings()
	show_toast("Textures: " + ["High", "Med", "Low"][_gfx_texture_quality])

func _highlight_texture(q: int) -> void:
	for i in _tex_buttons.size():
		_tex_buttons[i].modulate = Color(1, 1, 1) if i == q else Color(0.65, 0.65, 0.65)

# v1.0.0 Final (Worker 4): one extra-setting row in the pause
# panel. Button index = value + 1 (0 Auto / 1 / 2 / 3).
func _add_extra_row(parent: VBoxContainer, label_text: String, key: String, names: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_mk_label(label_text, 14))
	var arr: Array[Button] = []
	for i in names.size():
		var b := _mk_button(String(names[i]), 13)
		b.pressed.connect(_on_extra_pressed.bind(key, i))
		arr.append(b)
		row.add_child(b)
	_extra_buttons[key] = arr
	_highlight_extra(key)
	parent.add_child(row)

func _extra_value(key: String) -> int:
	match key:
		"shadow":
			return _gfx_shadow
		"clouds":
			return _gfx_clouds
		"npc":
			return _gfx_npc
		"draw":
			return _gfx_draw
	return -1

func _highlight_extra(key: String) -> void:
	var arr: Array = _extra_buttons.get(key, [])
	var sel := _extra_value(key) + 1
	for i in arr.size():
		(arr[i] as Button).modulate = Color(1, 1, 1) if i == sel else Color(0.65, 0.65, 0.65)

func _on_extra_pressed(key: String, idx: int) -> void:
	play_click()
	var v := clampi(idx - 1, -1, 2)
	match key:
		"shadow":
			_gfx_shadow = v
		"clouds":
			_gfx_clouds = v
		"npc":
			_gfx_npc = v
		"draw":
			_gfx_draw = v
	_highlight_extra(key)
	apply_graphics_settings()
	var arr: Array = _extra_buttons.get(key, [])
	var nm := (arr[idx] as Button).text if idx < arr.size() else "?"
	show_toast(key.capitalize() + ": " + nm)

# v1.0.0 Final (Worker 4): Home-screen extra changes arrive here.
func _on_home_extra_changed(key: String, value: int) -> void:
	if _syncing_home:
		return
	match key:
		"shadow":
			_gfx_shadow = clampi(value, -1, 2)
		"clouds":
			_gfx_clouds = clampi(value, -1, 2)
		"npc":
			_gfx_npc = clampi(value, -1, 2)
		"draw":
			_gfx_draw = clampi(value, -1, 2)
	_highlight_extra(key)
	if world != null and bool(world.get("built")):
		apply_graphics_settings()

# v1.0.0 Final (Worker 5): sound settings — pause-panel controls
# and Home-screen changes stay in sync both ways, and both drive
# the same SoundSystem (Main owns it; HUD reaches it via main).
func _sound() -> Node:
	if main == null:
		return null
	return main.get("sound")

func _on_music_slider_changed(v: float) -> void:
	if _syncing_sound:
		return
	_gfx_music_volume = clampf(v, 0.0, 1.0)
	if _music_label != null:
		_music_label.text = "%d%%" % int(_gfx_music_volume * 100.0)
	var s := _sound()
	if s != null and s.has_method("set_music_volume"):
		s.set_music_volume(_gfx_music_volume)
	if _home_node != null and _home_node.has_method("set_sound"):
		_home_node.set_sound(_gfx_music_volume, _gfx_ambient_volume, _gfx_music_muted)

func _on_ambient_slider_changed(v: float) -> void:
	if _syncing_sound:
		return
	_gfx_ambient_volume = clampf(v, 0.0, 1.0)
	if _ambient_label != null:
		_ambient_label.text = "%d%%" % int(_gfx_ambient_volume * 100.0)
	var s := _sound()
	if s != null and s.has_method("set_ambient_volume"):
		s.set_ambient_volume(_gfx_ambient_volume)
	if _home_node != null and _home_node.has_method("set_sound"):
		_home_node.set_sound(_gfx_music_volume, _gfx_ambient_volume, _gfx_music_muted)

func _on_music_mute_toggled(pressed: bool) -> void:
	_gfx_music_muted = pressed
	var s := _sound()
	if s != null and s.has_method("set_music_muted"):
		s.set_music_muted(pressed)
	if _home_node != null and _home_node.has_method("set_sound"):
		_home_node.set_sound(_gfx_music_volume, _gfx_ambient_volume, _gfx_music_muted)

func _on_home_sound_changed(key: String, value: Variant) -> void:
	_syncing_sound = true
	match key:
		"music_volume":
			_gfx_music_volume = clampf(float(value), 0.0, 1.0)
			if _music_slider != null:
				_music_slider.value = _gfx_music_volume
			if _music_label != null:
				_music_label.text = "%d%%" % int(_gfx_music_volume * 100.0)
		"ambient_volume":
			_gfx_ambient_volume = clampf(float(value), 0.0, 1.0)
			if _ambient_slider != null:
				_ambient_slider.value = _gfx_ambient_volume
			if _ambient_label != null:
				_ambient_label.text = "%d%%" % int(_gfx_ambient_volume * 100.0)
		"music_muted":
			_gfx_music_muted = bool(value)
			if _music_mute_check != null:
				_music_mute_check.button_pressed = _gfx_music_muted
	_syncing_sound = false

# v0.7.0 W3: probe / external entry point — set all four graphics
# settings at once and apply them.
# v0.9.0 U3 W4: now five settings (texture quality added, -1 = keep).
# v1.0.0 Final (Worker 4): + extras dict (shadow/clouds/npc/draw).
func set_graphics(q: int, res: float, booster: bool, dyn: bool, tex_q: int = -1, extra: Dictionary = {}) -> void:
	_gfx_quality = clampi(q, 0, 3)
	_gfx_res_scale = clampf(res, 0.7, 1.0)
	_gfx_booster = booster
	_gfx_dynamic_res = dyn
	if tex_q >= 0:
		_gfx_texture_quality = clampi(tex_q, 0, 2)
	if not extra.is_empty():
		if extra.has("shadow"):
			_gfx_shadow = clampi(int(extra["shadow"]), -1, 2)
		if extra.has("clouds"):
			_gfx_clouds = clampi(int(extra["clouds"]), -1, 2)
		if extra.has("npc"):
			_gfx_npc = clampi(int(extra["npc"]), -1, 2)
		if extra.has("draw"):
			_gfx_draw = clampi(int(extra["draw"]), -1, 2)
	_sync_pause_controls()
	apply_graphics_settings()

# v0.7.0 W3: apply the four graphics settings to the live world.
# World.apply_quality only knows Low/Med/High (0-2, read-only file),
# so Ultra maps to High there + streamer ultra radius 3 (7x7 chunks)
# + the most pedestrians. Resolution: the viewport scale is the
# slider value whenever dynamic resolution is NOT driving it
# (Booster OFF, or Booster ON with dynamic OFF); when the Booster
# drives it, World owns the scale and this leaves it alone.
func apply_graphics_settings() -> void:
	if world == null or not bool(world.get("built")):
		return
	var q := clampi(_gfx_quality, 0, 3)
	if world.has_method("apply_quality"):
		world.apply_quality(mini(q, 2))
	if world.has_method("apply_texture_quality"):
		world.apply_texture_quality(_gfx_texture_quality)
	if world.get("streamer") != null:
		world.streamer.set_ultra(q == 3)
	if world.get("npcs") != null:
		world.npcs.set_pedestrian_count(NPCBuilder.PEDESTRIAN_COUNTS[q])
	if world.get("streamer") != null:
		# v0.9.0 U3 W4: the pedestrian count just changed — refresh
		# NPC visibility now, or the visible/hidden stats lag one
		# preset behind (the chunk set itself did not change).
		world.streamer.refresh_npc_visibility()
	if world.has_method("set_fps_booster"):
		world.set_fps_booster(_gfx_booster)
	# v1.0.0 Final (Worker 4): extras LAST — after quality, the
	# preset pedestrian count, Ultra, AND set_fps_booster. Each of
	# those resets something an extra overrides: set_fps_booster
	# (true) forces sun.shadow_enabled=false, the preset ped count
	# overwrites an explicit NPC count, and set_ultra(false) resets
	# the streamer radius. (Probe B caught all three: shadows Low
	# read OFF, NPC stayed 8, draw stayed radius 1 — the extras ran
	# before the preset lines and were clobbered.) Each extra is a
	# no-op at -1 (Auto), so the preset stands unless overridden.
	if world.has_method("set_shadow_quality"):
		world.set_shadow_quality(_gfx_shadow)
	if world.has_method("set_cloud_density"):
		world.set_cloud_density(_gfx_clouds)
	if world.has_method("set_npc_density"):
		world.set_npc_density(_gfx_npc)
	if world.has_method("set_draw_distance"):
		world.set_draw_distance(_gfx_draw)
	if not _gfx_booster or not _gfx_dynamic_res:
		get_viewport().scaling_3d_scale = _gfx_res_scale
	_highlight_quality(q)
	_highlight_texture(_gfx_texture_quality)
	_sync_pause_controls()
	SaveSystem.save_settings(q, _gfx_booster, _gfx_res_scale, _gfx_dynamic_res, _gfx_texture_quality)
	SaveSystem.save_extra_settings({
		"shadow": _gfx_shadow, "clouds": _gfx_clouds,
		"npc": _gfx_npc, "draw": _gfx_draw})
	_sync_home_controls()
	print("HUD: graphics quality=", ["Low", "Med", "High", "Ultra"][q],
		" res_scale=", _gfx_res_scale, " booster=", _gfx_booster,
		" dynamic=", _gfx_dynamic_res, " textures=", ["High", "Med", "Low"][_gfx_texture_quality],
		" viewport_scale=", get_viewport().scaling_3d_scale)

func _sync_pause_controls() -> void:
	_highlight_quality(_gfx_quality)
	_highlight_texture(_gfx_texture_quality)
	for k in _extra_buttons.keys():
		_highlight_extra(String(k))
	# Programmatic sets fire toggled/value_changed — guard the whole
	# sync so the handlers do not re-enter apply_graphics_settings
	# (that doubled every apply, and a double Ultra rebuild is an
	# OOM risk, not just wasted work).
	_syncing_home = true
	if _booster_check != null:
		_booster_check.button_pressed = _gfx_booster
	if _dynamic_check != null:
		_dynamic_check.button_pressed = _gfx_dynamic_res
	if _res_slider != null:
		_res_slider.value = _gfx_res_scale
	# v1.0.0 Final (Worker 5): sound sliders sync too (guarded by
	# _syncing_sound so the programmatic sets do not re-emit).
	_syncing_sound = true
	if _music_slider != null:
		_music_slider.value = _gfx_music_volume
	if _ambient_slider != null:
		_ambient_slider.value = _gfx_ambient_volume
	if _music_mute_check != null:
		_music_mute_check.button_pressed = _gfx_music_muted
	_syncing_sound = false
	_syncing_home = false
	if _res_label != null:
		_res_label.text = "%d%%" % int(_gfx_res_scale * 100.0)
	if _music_label != null:
		_music_label.text = "%d%%" % int(_gfx_music_volume * 100.0)
	if _ambient_label != null:
		_ambient_label.text = "%d%%" % int(_gfx_ambient_volume * 100.0)

# Keep the Home screen's controls showing the same settings (it is
# shown again on quit-to-home). The _syncing_home guard stops the
# programmatic slider set from re-emitting into the HUD handlers.
func _sync_home_controls() -> void:
	if _home_node == null or not _home_node.has_method("set_graphics"):
		return
	_syncing_home = true
	_home_node.set_graphics(_gfx_quality, _gfx_res_scale, _gfx_booster, _gfx_dynamic_res, _gfx_texture_quality,
		{"shadow": _gfx_shadow, "clouds": _gfx_clouds, "npc": _gfx_npc, "draw": _gfx_draw})
	_syncing_home = false

func _on_quality_pressed(q: int) -> void:
	play_click()
	_gfx_quality = clampi(q, 0, 3)
	# A preset resets the resolution to its own default (Low 0.75 /
	# Med 0.8 / High 1.0 / Ultra 1.0); the slider is the fine control
	# after that, and it persists until the next preset change.
	# (Worker 4: Low was 0.6 — below the 0.7 readability floor.)
	_gfx_res_scale = [0.75, 0.8, 1.0, 1.0][_gfx_quality]
	apply_graphics_settings()
	show_toast("Quality: " + ["Low", "Medium", "High", "Ultra"][_gfx_quality])

func _highlight_quality(q: int) -> void:
	for i in _quality_buttons.size():
		_quality_buttons[i].modulate = Color(1, 1, 1) if i == q else Color(0.65, 0.65, 0.65)
	for i in _pause_quality_buttons.size():
		_pause_quality_buttons[i].modulate = Color(1, 1, 1) if i == q else Color(0.65, 0.65, 0.65)

func show_toast(msg: String, seconds: float = 2.5) -> void:
	_toast_label.text = msg
	_toast_label.modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.tween_interval(seconds)
	tw.tween_property(_toast_label, "modulate:a", 0.0, 0.6)

func show_zone(zone: int) -> void:
	_current_zone = zone
	_zone_label.text = ZoneLogic.zone_name(zone)
	# v0.6.0 Phase 5: the welcome line comes from the SAME zone id as
	# the name above it — the old "— City" toast bug (stale zone text)
	# cannot recur, because both lines are set together, here.
	_zone_sub.text = ZoneLogic.zone_welcome(zone)
	_zone_fade = 3.0
	_zone_label.modulate = Color(1, 1, 1, 1)
	_zone_sub.modulate = Color(1, 1, 1, 1)
	# v0.2 fix: the welcome toast used to say "— City" forever (it was only
	# set once at play). It now always names the CURRENT zone.
	show_toast("Welcome to Rakib Open World — " + ZoneLogic.zone_name(zone))

# ---- v0.2 mission / dialogue API (called by Missions) ----
# ---- v0.6.0 Phase 4 mission-effect HUD API ----
# Big centre banner: shows at full alpha, holds ~2.5 s, fades out.
# delay > 0 queues it as PENDING (shown after that many seconds) —
# used by _activate so "Mission Complete!" gets its 2.5 s on screen
# before the next mission's banner replaces it. A new immediate
# banner replaces whatever is showing (no backlog).
func show_banner(text: String, color: Color = GOLD, delay: float = 0.0) -> void:
	if _banner_label == null:
		return
	# v0.8.0 W2: never draw a banner over the dialogue panel — while
	# dialogue is open, park it as pending; it fires once the player
	# closes the dialogue (see _update_banner).
	if _dialogue_open:
		_banner_pending_text = text
		_banner_pending_color = color
		_banner_pending_t = 0.5
		return
	if delay > 0.0:
		_banner_pending_text = text
		_banner_pending_color = color
		_banner_pending_t = delay
		return
	_banner_pending_t = 0.0
	_banner_pending_text = ""
	_banner_label.text = text
	_banner_color = color
	_banner_label.add_theme_color_override("font_color", color)
	_banner_label.modulate = Color(1, 1, 1, 1)
	_banner_label.scale = Vector2.ONE
	_banner_hold = 2.5

func _update_banner(delta: float) -> void:
	if _banner_label == null:
		return
	if _banner_pending_t > 0.0:
		_banner_pending_t -= delta
		if _banner_pending_t <= 0.0:
			# v0.8.0 W2: dialogue opened while a banner was queued —
			# keep waiting instead of drawing over the panel.
			if _dialogue_open:
				_banner_pending_t = 0.5
				return
			var t := _banner_pending_text
			var c := _banner_pending_color
			_banner_pending_text = ""
			show_banner(t, c)
			return
	if _banner_hold > 0.0:
		_banner_hold -= delta
	elif _banner_label.modulate.a > 0.0:
		# hold expired: fade out over 0.8 s of game time
		var a := _banner_label.modulate.a - delta / 0.8
		_banner_label.modulate = Color(1, 1, 1, maxf(a, 0.0))

# Tracker tick: mission title + progress + minimap objective marker
# pop (scale pulse driven by _process, same slow-tween reason as
# the banner — a 0.4 s tween would sit enlarged for ~12 s in the VM).
func pulse_mission_tracker() -> void:
	_tracker_pulse_t = 0.5
	if _mission_title != null:
		_mission_title.pivot_offset = Vector2(60, 10)
	if _mission_prog != null:
		_mission_prog.pivot_offset = Vector2(20, 8)
	if _objective_marker != null:
		_objective_marker.pivot_offset = Vector2(6, 6)
	if _objective_back != null:
		_objective_back.pivot_offset = Vector2(8, 8)

func _update_tracker_pulse(delta: float) -> void:
	if _tracker_pulse_t <= 0.0:
		return
	_tracker_pulse_t -= delta
	var k := clampf(1.0 - _tracker_pulse_t / 0.5, 0.0, 1.0)
	var s := sin(k * PI) # 0 -> 1 -> 0 over the pulse
	if _mission_title != null:
		_mission_title.scale = Vector2.ONE * (1.0 + 0.12 * s)
	if _mission_prog != null:
		_mission_prog.scale = Vector2.ONE * (1.0 + 0.25 * s)
	if _objective_marker != null and _objective_marker.visible:
		_objective_marker.scale = Vector2.ONE * (1.0 + 0.6 * s)
	if _objective_back != null and _objective_back.visible:
		_objective_back.scale = Vector2.ONE * (1.0 + 0.6 * s)
	if _tracker_pulse_t <= 0.0:
		if _mission_title != null:
			_mission_title.scale = Vector2.ONE
		if _mission_prog != null:
			_mission_prog.scale = Vector2.ONE
		if _objective_marker != null:
			_objective_marker.scale = Vector2.ONE
		if _objective_back != null:
			_objective_back.scale = Vector2.ONE

func set_mission(title: String, prog: String, dist: String) -> void:
	if _mission_title:
		_mission_title.text = title
	if _mission_prog:
		_mission_prog.text = prog
	if _mission_dist:
		_mission_dist.text = dist

func set_mission_distance(dist: String) -> void:
	if _mission_dist:
		_mission_dist.text = dist

func set_objective_uv(uv: Vector2) -> void:
	if _objective_marker == null:
		return
	if uv.x < 0.0:
		_objective_marker.visible = false
		_objective_back.visible = false
		return
	_objective_marker.visible = true
	_objective_back.visible = true
	# v0.9.0 Update 4 Part A: markers live in the 180 px dial's local
	# coords — world uv -> atlas-region px -> dial px (see
	# _minimap_uv_to_local). The objective may sit outside the
	# visible window (far mission) — that is the same as before
	# (it panned out of the clip); it is clipped by the dial.
	var lp := _minimap_uv_to_local(uv)
	_objective_marker.position = lp - Vector2(6, 6)
	_objective_back.position = lp - Vector2(8, 8)

# v0.9.0 Update 4 Part A: world uv (0..1 over the 8 km map) -> local
# px inside the 180 px minimap dial, through the current atlas
# region (512 px window of the 1024 px map texture).
func _minimap_uv_to_local(wuv: Vector2) -> Vector2:
	return (wuv * 1024.0 - _minimap_region_origin) / 512.0 * MINIMAP_SIZE

# Inverse of _minimap_uv_to_local: a point in the dial's local coords
# back to a world uv (used by FullscreenMap's objective fallback).
func minimap_uv_from_rect_pos(p: Vector2) -> Vector2:
	return (_minimap_region_origin + p / MINIMAP_SIZE * 512.0) / 1024.0

func set_talk_prompt(npc_name: String) -> void:
	if _talk_label == null:
		return
	# v0.3: short prompt — "Press E / INTERACT to talk to …" was cut off
	_talk_label.text = "Press E to talk to " + npc_name if npc_name != "" else ""

func show_dialogue(npc_name: String, lines: Array) -> void:
	_dialogue_open = true
	# v0.8.0 W2: a banner showing right now would draw over the
	# dialogue panel (the npc_dialogue.png case) — park it as pending
	# so it fires after the dialogue closes instead of overlapping.
	if _banner_label != null and _banner_label.modulate.a > 0.0 and _banner_label.text != "":
		_banner_pending_text = _banner_label.text
		_banner_pending_color = _banner_color
		_banner_pending_t = 0.5
		_banner_hold = 0.0
		_banner_label.modulate = Color(1, 1, 1, 0)
	# v0.3: hide touch buttons + joystick while dialogue is open, restore after
	_touch_before_dialogue = _touch_ui_enabled
	set_touch_ui(false)
	_dialogue_name.text = npc_name
	for ch in _dialogue_lines.get_children():
		ch.queue_free()
	for ln in lines:
		var l := _mk_label(String(ln), 16, Color.WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_dialogue_lines.add_child(l)
	_dialogue_panel.visible = true

func hide_dialogue() -> void:
	_dialogue_open = false
	_dialogue_panel.visible = false
	set_touch_ui(_touch_before_dialogue)

func is_dialogue_open() -> bool:
	return _dialogue_open

func set_pause_visible(v: bool) -> void:
	_pause_wrap.visible = v
	# v1.0.0 Final (Worker 4): the touch controls (joystick, JUMP /
	# SPRINT / INTERACT / pause buttons) used to stay live behind
	# the pause panel. That was harmless while the tree was paused
	# (everything was dead), but now that the HUD is
	# PROCESS_MODE_ALWAYS the buttons would actually fire while
	# paused — so hide them with the panel and restore them after.
	# (The pause panel itself is NOT in _touch_buttons, so it
	# stays usable.)
	if v:
		_set_touch_buttons_visible(false)
		if touch != null:
			touch.set_enabled(false)
	else:
		_set_touch_buttons_visible(_touch_ui_enabled)
		if touch != null:
			touch.set_enabled(_touch_ui_enabled)
	# v0.6.0 Phase 6: sync the Booster checkbox with the world setting.
	# v0.7.0 W3: sync the whole graphics block (quality, slider, dynamic).
	if v:
		_sync_pause_controls()

# v0.8.0 W2: the LIVE running quality — read from the world node, never
# from save.cfg / the Home node. World only knows Low/Med/High (0-2);
# Ultra is the world's High plus the streamer's 7x7 ultra radius, so
# Ultra reads as 3 only when the streamer is really in ultra_mode.
# (v0.7.0 run 3: save.cfg said High while the runner had forced the
# world to Medium — the old label read the saved value and lied.)
func _live_quality() -> int:
	if world != null and bool(world.get("built")):
		var q := clampi(int(world.get("quality")), 0, 2)
		if q == 2:
			var st = world.get("streamer")
			if st != null and bool(st.get("ultra_mode")):
				return 3
		return q
	return clampi(_gfx_quality, 0, 3)

func _process(delta: float) -> void:
	if player == null:
		return
	_update_banner(delta)
	_update_tracker_pulse(delta)
	# v0.7.0 W3 — graphics enforcer: Main applies quality/booster on
	# PLAY through World (which only knows Low/Med/High), so the HUD
	# re-asserts the parts Main cannot express — Ultra's 7x7 stream
	# radius and the manual resolution scale — every frame, but only
	# acts when something actually differs (no rebuild spam).
	if world != null and bool(world.get("built")):
		var st = world.get("streamer")
		if st != null:
			if _gfx_quality == 3 and not bool(st.get("ultra_mode")):
				st.set_ultra(true)
			elif _gfx_quality < 3 and bool(st.get("ultra_mode")):
				st.set_ultra(false)
		if not _gfx_booster or not _gfx_dynamic_res:
			var vp := get_viewport()
			if not is_equal_approx(vp.scaling_3d_scale, _gfx_res_scale):
				vp.scaling_3d_scale = _gfx_res_scale
	_health_bar.value = player.health
	_stamina_bar.value = player.stamina
	# compass strip (v0.6.0 Phase 5): 5 directions centred on the
	# current heading, current one gold + bold, plus the degree.
	# v1.0.0 Final (cinematic, W3): while DRIVING, the compass yaw
	# and the speed come from the LIVE CAR, not the player. The
	# player is hidden and glued to the car while driving, so
	# player.yaw never changes and player.current_speed_kmh() is 0
	# — the HUD showed a stale heading + 0 km/h next to the drive
	# panel's correct speed (Porsche interior shot, v0.9.0 final).
	var deg := int(wrapf(-rad_to_deg(player.yaw), 0.0, 360.0))
	var speed_kmh := player.current_speed_kmh()
	var cm = null
	if main != null:
		cm = main.get("car_manager")
	if cm != null and bool(cm.get("driving")) and cm.get("active_car") != null:
		var car = cm.get("active_car") as Node3D
		speed_kmh = float(car.call("speed_kmh")) if car.has_method("speed_kmh") else 0.0
		var fwd: Vector3 = car.global_transform.basis.z
		deg = int(wrapf(-rad_to_deg(atan2(-fwd.x, -fwd.z)), 0.0, 360.0))
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var di := int(round(deg / 45.0)) % 8
	var strip := "[center]"
	for k in range(-2, 3):
		var dname: String = dirs[(di + k + 8) % 8]
		if k == 0:
			strip += "[color=#ffd24d][b]%s[/b][/color]" % dname
		else:
			strip += dname
		if k < 2:
			strip += "   "
	strip += "  •  %d°[/center]" % deg
	_compass_label.text = strip
	# zone fade (name + welcome line fade together)
	if _zone_fade > 0.0:
		_zone_fade -= delta
		if _zone_fade <= 0.0:
			_zone_label.modulate = Color(1, 1, 1, 0.0)
			_zone_sub.modulate = Color(1, 1, 1, 0.0)
	# fps (average over 0.5s) + speed + LIVE quality + REAL res scale.
	# v0.8.0 W2: the quality name comes from the live world
	# (_live_quality) and the res % from the real viewport 3D scale
	# (the Booster's dynamic scale when it drives it) — never from the
	# saved settings, so Medium really reads "Med 80%".
	_fps_accum += delta
	_fps_frames += 1
	if _fps_accum >= 0.5:
		var fps := int(_fps_frames / _fps_accum)
		var live_q := _live_quality()
		var qname: String = ["Low", "Med", "High", "Ultra"][live_q]
		var res_pct := int(round(get_viewport().scaling_3d_scale * 100.0))
		_fps_label.text = "FPS %d  •  %.0f km/h  •  %s %d%%" % [fps, speed_kmh, qname, res_pct]
		_highlight_quality(live_q)
		_fps_accum = 0.0
		_fps_frames = 0
	# minimap marker + facing arrow (north-up map: screen rotation
	# clockwise from north = compass heading, Godot 2D rotation is
	# clockwise-positive, so rotation = heading in radians).
	# v0.9.0 Update 4 Part A: the pan is the atlas region, not a
	# moved rect — the 512 px window is centred on the player and
	# clamped to the map edges (same clamp behaviour as the old pan:
	# near the map edge the player drifts off-centre instead of
	# showing empty space). Markers are children of the dial rect,
	# positioned through _minimap_uv_to_local.
	if _minimap_rect.texture != null:
		var uv := (Vector2(player.global_position.x, player.global_position.z) + Vector2(4096, 4096)) / 8192.0
		if _minimap_atlas != null:
			_minimap_region_origin = Vector2(
				clampf(uv.x * 1024.0 - 256.0, 0.0, 512.0),
				clampf(uv.y * 1024.0 - 256.0, 0.0, 512.0))
			_minimap_atlas.region = Rect2(_minimap_region_origin, Vector2(512, 512))
		var pc := _minimap_uv_to_local(uv)
		_minimap_marker_back.position = pc - Vector2(7, 7)
		_minimap_marker.position = pc - Vector2(5, 5)
		_minimap_arrow.position = pc - Vector2(10, 10)
		_minimap_arrow.rotation = deg_to_rad(float(deg))
	# zone change detection
	if world and world.has_method("zone_at_player"):
		var z: int = world.zone_at_player()
		if z != _current_zone:
			show_zone(z)

# v0.7.0 W3: on window close Main saves the game (quality clamped to
# High by World) — re-write the real settings right after, best
# effort, so Ultra / resolution survive a close.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveSystem.save_settings(_gfx_quality, _gfx_booster, _gfx_res_scale, _gfx_dynamic_res, _gfx_texture_quality)
