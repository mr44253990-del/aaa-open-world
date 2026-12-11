# RAKIB OPEN WORLD — fullscreen map (v0.9.0 Update 1)
# Tapping the minimap opens the whole world map FULL SCREEN.
# Implemented WITHOUT touching hud.gd / main.gd / scenes/main.tscn:
# TouchControls creates this node as a sibling of the HUD (see
# touch_controls.gd _ready), it binds to the HUD, finds the minimap
# TextureRect at runtime and connects to its gui_input.
#
# Features:
# - Same source as the HUD minimap: res://terrain/map_topdown.png
#   (1024x1024 textured aerial render, world x/z in [-4096, 4096]) —
#   that shaded aerial IS the light-3D look; no heavy new renderer.
# - Zoom: +/- buttons, mouse wheel, two-finger pinch (1x..8x).
#   Pan: drag with mouse or one finger. Zoom anchors on the cursor /
#   pinch midpoint, like a real map app.
# - Places: zone / landmark labels that appear when zoomed in
#   (City, Village, Jungle, Mountain Peak, Coast, Meadow, Lake,
#   River, Sea) — positioned from ZoneLogic's real geography.
# - Navigation keeps working: gold route line player -> objective,
#   player arrow (rotates with heading), objective diamond, and the
#   live "Objective: N m" distance — all read from the same sources
#   the HUD uses (HUD objective marker, fallback Missions).
# - Back: Close button (header), Back button (bottom bar), Esc /
#   ui_cancel. Closing restores touch UI + player controls exactly.
class_name FullscreenMap
extends CanvasLayer

const MAP_PATH := "res://terrain/map_topdown.png"
const WORLD_HALF := 4096.0
const WORLD_SIZE := 8192.0
const TEX_SIZE := 1024.0
const GOLD := Color(1.0, 0.84, 0.3)
const PANEL_BG := Color(0.05, 0.06, 0.08, 0.72)

# [name, world x, world z]
const PLACES := [
	["City", 0.0, 1200.0],
	["Village", 2300.0, 700.0],
	["Jungle", -1800.0, -300.0],
	["Mountain Peak", 500.0, -3400.0],
	["Coast", -2800.0, 2800.0],
	["Meadow", -1900.0, 1500.0],
	["Jungle Lake", -2600.0, -600.0],
	["River", -1690.0, 1000.0],
	["Sea", 500.0, 3700.0],
]

var _hud: Node = null
var _player: Node = null
var _world: Node = null
var _minimap: TextureRect = null
var _hooked: bool = false
var _hook_timer: float = 0.0
var _open: bool = false
var _prev_touch_ui: bool = false
var _prev_controls: bool = false

var _root: Control
var _clip: Control
var _map_rect: TextureRect
var _route: Line2D
var _player_back: ColorRect
var _player_dot: ColorRect
var _player_arrow: Label
var _obj_back: ColorRect
var _obj_dot: ColorRect
var _zoom_label: Label
var _obj_label: Label
var _zone_label: Label
var _close_btn: Button
var _back_btn: Button
var _zoom_in_btn: Button
var _zoom_out_btn: Button
var _centre_btn: Button
var _north_label: Label
var _place_labels: Array = [] # [{label: Label, uv: Vector2}]

var _zoom: float = 1.0
var _center_uv := Vector2(0.5, 0.5)
var _base_fit: float = 1.0
var _panning: bool = false
var _pan_last := Vector2.ZERO
var _touches: Dictionary = {} # touch index -> clip-local pos
var _pinch_d0: float = 0.0
var _pinch_z0: float = 1.0
var _pinch_anchor_uv := Vector2.ZERO
var _pinch_anchor_screen := Vector2.ZERO

func _ready() -> void:
	layer = 20
	visible = false
	_build()

# ---------------- public API ----------------
func _play_click() -> void:
	# v0.9.0 Update 2 (Worker 1): real UI click (sound.gd API, wired
	# here — the click player lives on Main.sound, reached via HUD).
	if _hud != null and _hud.has_method("play_click"):
		_hud.play_click()

func bind(hud_node: Node) -> void:
	_hud = hud_node
	if _hud != null:
		_player = _hud.get("player")
		_world = _hud.get("world")
		_try_hook_minimap()
		if not _hooked:
			_hook_timer = 0.0

func is_open() -> bool:
	return _open

func minimap_hooked() -> bool:
	return _hooked

func get_zoom() -> float:
	return _zoom

func get_center_uv() -> Vector2:
	return _center_uv

func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	_prev_touch_ui = bool(_hud.get("_touch_ui_enabled")) if _hud != null else false
	if _hud != null and _hud.has_method("set_touch_ui"):
		_hud.set_touch_ui(false)
	if _player != null:
		_prev_controls = bool(_player.get("controls_enabled"))
		_player.set("controls_enabled", false)
	_zoom = 1.0
	_center_uv = _player_uv()
	_apply_transform()
	_update_markers()
	print("FULLSCREEN_MAP: opened, centred on player uv=", _center_uv)

func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	if _player != null:
		_player.set("controls_enabled", _prev_controls)
	if _hud != null and _hud.has_method("set_touch_ui"):
		_hud.set_touch_ui(_prev_touch_ui)
	print("FULLSCREEN_MAP: closed, touch UI restored=", _prev_touch_ui)

func zoom_to(z: float, focus_uv: Vector2) -> void:
	# Capture the focus point's screen position at the OLD zoom first
	# — _uv_to_clip reads _map_scale(), which follows _zoom, so
	# setting _zoom before this line used to re-centre the map on a
	# wrong place (the v090 probe landed in the mountains instead of
	# the player's city street).
	var focus_screen := _uv_to_clip(focus_uv)
	_zoom = clampf(z, 1.0, 8.0)
	_apply_transform()
	_map_rect.position = focus_screen - focus_uv * TEX_SIZE * _map_scale()
	_clamp_position()
	_center_uv = _clip_centre_uv()
	_update_markers()

func zoom_step(factor: float) -> void:
	zoom_to(_zoom * factor, _center_uv)

func centre_on_player() -> void:
	_center_uv = _player_uv()
	_apply_transform()
	_update_markers()

# ---------------- coordinate helpers ----------------
static func world_to_uv(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) + Vector2(WORLD_HALF, WORLD_HALF)) / WORLD_SIZE

static func uv_to_world(uv: Vector2) -> Vector3:
	return Vector3(uv.x * WORLD_SIZE - WORLD_HALF, 0.0, uv.y * WORLD_SIZE - WORLD_HALF)

func _player_uv() -> Vector2:
	if _player != null:
		return world_to_uv(_player.global_position)
	return Vector2(0.5, 0.5)

func _objective_uv() -> Vector2:
	# v0.9.0 Update 2 (Worker 1): PRIMARY source is now the Missions
	# node's live target — the same data the HUD distance label is
	# computed from. The old path read the HUD minimap marker's
	# position back out of the minimap rect: fragile (marker position
	# is only refreshed 2x/s by missions.gd, and any HUD layout change
	# silently moves the read-back). That read-back is what let the
	# route line run past the objective to the map's bottom edge
	# while the label said "Objective: 26 m". Fallback kept for
	# probes / HUD states where the Missions node is absent.
	if _world != null:
		var m = _world.get("missions")
		if m != null and m.has_method("current_target_pos"):
			var tp: Vector3 = m.current_target_pos()
			if tp != Vector3.ZERO:
				return world_to_uv(tp)
	# Fallback: the HUD's own objective marker.
	if _hud != null:
		var om = _hud.get("_objective_marker")
		if om != null and om.visible:
			# v0.9.0 Update 4 Part A: the HUD minimap is an
			# AtlasTexture region now (see hud.gd) — the marker's
			# dial-local position converts through the HUD helper,
			# not through the old 360 px content size.
			if _hud.has_method("minimap_uv_from_rect_pos"):
				return _hud.minimap_uv_from_rect_pos(om.position + Vector2(6, 6))
			var content := 360.0
			var mm = _hud.get("_minimap_rect")
			if mm != null:
				content = (mm as TextureRect).size.x
			if content > 0.0:
				return (om.position + Vector2(6, 6)) / content
			return Vector2(-1, -1)
	return Vector2(-1, -1)

func _map_scale() -> float:
	return _base_fit * _zoom

func _uv_to_clip(uv: Vector2) -> Vector2:
	return _map_rect.position + uv * TEX_SIZE * _map_scale()

func _clip_to_uv(p: Vector2) -> Vector2:
	return (p - _map_rect.position) / (TEX_SIZE * _map_scale())

func _clip_centre_uv() -> Vector2:
	return _clip_to_uv(_clip.size * 0.5)

func _clamp_position() -> void:
	var s := TEX_SIZE * _map_scale()
	var cs := _clip.size
	if s > cs.x:
		_map_rect.position.x = clampf(_map_rect.position.x, cs.x - s, 0.0)
	else:
		_map_rect.position.x = (cs.x - s) * 0.5
	if s > cs.y:
		_map_rect.position.y = clampf(_map_rect.position.y, cs.y - s, 0.0)
	else:
		_map_rect.position.y = (cs.y - s) * 0.5

func _apply_transform() -> void:
	if _clip == null or _clip.size.x <= 0.0 or _map_rect == null:
		return
	# v0.9.0 Update 2 (Worker 1): COVER fit, not contain. minf() fit
	# the square map to the clip's SHORTER side, so on a 16:9 screen
	# the map was a narrow strip with big black bars left/right
	# (2/3 of the screen wasted). maxf() fills the full width; the
	# square map overflows top/bottom instead and the clip crops it
	# — pan up/down to see the north/south edges, exactly like a
	# real map app. On a portrait phone the same rule fills the
	# height and crops the sides.
	_base_fit = maxf(_clip.size.x, _clip.size.y) / TEX_SIZE
	_map_rect.scale = Vector2.ONE * _map_scale()
	_map_rect.position = _clip.size * 0.5 - _center_uv * TEX_SIZE * _map_scale()
	_clamp_position()
	_center_uv = _clip_centre_uv()
	if _zoom_label != null:
		_zoom_label.text = "%d%%" % int(_zoom * 100.0)

# ---------------- minimap hook (no hud.gd edit) ----------------
func _try_hook_minimap() -> void:
	if _hooked or _hud == null:
		return
	var found := _find_minimap(_hud)
	if found == null:
		return
	_minimap = found
	# Marker children are STOP by default and would eat the tap —
	# let clicks fall through to the TextureRect itself.
	for ch in _minimap.get_children():
		if ch is Control:
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _minimap.gui_input.is_connected(_on_minimap_gui_input):
		_minimap.gui_input.connect(_on_minimap_gui_input)
	_hooked = true
	print("FULLSCREEN_MAP: minimap hooked (", _minimap.get_path(), ")")

func _find_minimap(root: Node) -> TextureRect:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is TextureRect:
			var tr := n as TextureRect
			# v0.9.0 Update 4 Part A: the HUD minimap rect is named
			# "MinimapRect" now (its texture is an AtlasTexture whose
			# resource_path is set to the map path, so the path
			# match below still works — the name match is the
			# robust one).
			if tr.name == "MinimapRect":
				return tr
			if tr.texture != null and tr.texture.resource_path == MAP_PATH:
				return tr
		for ch in n.get_children():
			stack.append(ch)
	return null

func _on_minimap_gui_input(event: InputEvent) -> void:
	if _open:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			open()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			open()

# ---------------- UI construction ----------------
func _mk_label(text: String, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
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
	sb.bg_color = Color(0.08, 0.09, 0.12, 0.85)
	sb.border_color = Color(1, 0.84, 0.3, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(0.25, 0.2, 0.05, 0.9)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	return b

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	# Opaque chrome strips behind the header / bottom bar: the dim is
	# only 0.88 alpha, so the HUD compass + Pause button showed through
	# the header in screenshots. These strips hide the HUD completely.
	var top_strip := ColorRect.new()
	top_strip.color = Color(0.05, 0.06, 0.08, 1.0)
	top_strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_strip.offset_bottom = 66.0
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top_strip)
	var bottom_strip := ColorRect.new()
	bottom_strip.color = Color(0.05, 0.06, 0.08, 1.0)
	bottom_strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_strip.offset_top = -56.0
	bottom_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bottom_strip)

	# Header: title + current zone + close.
	var header := HBoxContainer.new()
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.position = Vector2(16, 10)
	header.offset_right = -16 # without this the CLOSE button hangs 16 px off-screen
	header.custom_minimum_size = Vector2(0, 46)
	header.add_theme_constant_override("separation", 16)
	_root.add_child(header)
	header.add_child(_mk_label("MAP — RAKIB OPEN WORLD", 26, GOLD))
	_zone_label = _mk_label("", 18, Color(1, 1, 1, 0.85))
	header.add_child(_zone_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_close_btn = _mk_button("✕  CLOSE", 18)
	_close_btn.pressed.connect(func() -> void: _play_click(); close())
	header.add_child(_close_btn)

	# Map panel (gold border + soft shadow) with a clipped viewport.
	var panel := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.05, 0.07, 0.95)
	psb.border_color = GOLD
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(12)
	psb.shadow_color = Color(0, 0, 0, 0.55)
	psb.shadow_size = 14
	psb.content_margin_left = 0
	psb.content_margin_right = 0
	psb.content_margin_top = 0
	psb.content_margin_bottom = 0
	panel.add_theme_stylebox_override("panel", psb)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 16
	panel.offset_top = 66
	panel.offset_right = -16
	panel.offset_bottom = -64
	_root.add_child(panel)
	_clip = Control.new()
	_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	_clip.gui_input.connect(_on_clip_gui_input)
	_clip.resized.connect(_on_clip_resized)
	panel.add_child(_clip)
	_map_rect = TextureRect.new()
	_map_rect.texture = load(MAP_PATH) as Texture2D
	_map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_map_rect.size = Vector2(TEX_SIZE, TEX_SIZE)
	_map_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_map_rect)
	# Route line (child of the map so it pans / zooms with it).
	_route = Line2D.new()
	_route.default_color = GOLD
	_route.width = 5.0
	_route.joint_mode = Line2D.LINE_JOINT_ROUND
	_route.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_route.end_cap_mode = Line2D.LINE_CAP_ROUND
	_map_rect.add_child(_route)
	# Objective diamond (gold, white outline — same as the minimap).
	_obj_back = ColorRect.new()
	_obj_back.color = Color(1, 1, 1, 0.95)
	_obj_back.custom_minimum_size = Vector2(16, 16)
	_obj_back.pivot_offset = Vector2(8, 8)
	_obj_back.rotation = PI / 4.0
	_obj_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.add_child(_obj_back)
	_obj_dot = ColorRect.new()
	_obj_dot.color = Color(1.0, 0.8, 0.15)
	_obj_dot.custom_minimum_size = Vector2(12, 12)
	_obj_dot.pivot_offset = Vector2(6, 6)
	_obj_dot.rotation = PI / 4.0
	_obj_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.add_child(_obj_dot)
	# Player marker: white ring + red dot + facing arrow.
	_player_back = ColorRect.new()
	_player_back.color = Color(1, 1, 1, 0.95)
	_player_back.custom_minimum_size = Vector2(14, 14)
	_player_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.add_child(_player_back)
	_player_dot = ColorRect.new()
	_player_dot.color = Color(1, 0.2, 0.25)
	_player_dot.custom_minimum_size = Vector2(10, 10)
	_player_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.add_child(_player_dot)
	_player_arrow = Label.new()
	_player_arrow.text = "▲"
	_player_arrow.add_theme_font_size_override("font_size", 15)
	_player_arrow.add_theme_color_override("font_color", Color(1, 0.2, 0.25))
	_player_arrow.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0.9))
	_player_arrow.add_theme_constant_override("shadow_offset_x", 1)
	_player_arrow.add_theme_constant_override("shadow_offset_y", 1)
	_player_arrow.custom_minimum_size = Vector2(20, 20)
	_player_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_player_arrow.pivot_offset = Vector2(10, 10)
	_player_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_rect.add_child(_player_arrow)
	# North indicator, pinned to the clip's top-right corner.
	_north_label = _mk_label("N  ▲", 20, GOLD)
	_north_label.position = Vector2(0, 8)
	_clip.add_child(_north_label)

	# Place labels (screen-space children of the root so the text
	# stays readable at any zoom; positions updated in _process).
	for pl in PLACES:
		var lab := _mk_label(String(pl[0]), 18, GOLD)
		lab.visible = false
		_root.add_child(lab)
		_place_labels.append({"label": lab, "uv": world_to_uv(Vector3(float(pl[1]), 0.0, float(pl[2])))})

	# Bottom bar: zoom controls + centre + objective distance + back.
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.position = Vector2(16, -56)
	bar.offset_right = -16 # without this the Back button hangs 16 px off-screen
	bar.add_theme_constant_override("separation", 10)
	_root.add_child(bar)
	_zoom_out_btn = _mk_button("−", 20)
	_zoom_out_btn.custom_minimum_size = Vector2(52, 44)
	_zoom_out_btn.pressed.connect(func() -> void: _play_click(); zoom_step(1.0 / 1.25))
	bar.add_child(_zoom_out_btn)
	_zoom_label = _mk_label("100%", 18, GOLD)
	_zoom_label.custom_minimum_size = Vector2(64, 44)
	_zoom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(_zoom_label)
	_zoom_in_btn = _mk_button("+", 20)
	_zoom_in_btn.custom_minimum_size = Vector2(52, 44)
	_zoom_in_btn.pressed.connect(func() -> void: _play_click(); zoom_step(1.25))
	bar.add_child(_zoom_in_btn)
	_centre_btn = _mk_button("◎  Centre on me", 16)
	_centre_btn.pressed.connect(func() -> void: _play_click(); centre_on_player())
	bar.add_child(_centre_btn)
	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer2)
	_obj_label = _mk_label("", 18, GOLD)
	_obj_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_obj_label)
	_back_btn = _mk_button("←  Back", 18)
	_back_btn.pressed.connect(func() -> void: _play_click(); close())
	bar.add_child(_back_btn)

func _on_clip_resized() -> void:
	_apply_transform()
	_update_markers()
	if _north_label != null and _clip != null:
		_north_label.position = Vector2(_clip.size.x - 52.0, 8.0)

# ---------------- pan / zoom input (clip gui_input) ----------------
func _on_clip_gui_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_to(_zoom * 1.25, _clip_to_uv(mb.position))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_to(_zoom / 1.25, _clip_to_uv(mb.position))
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_panning = true
				_pan_last = mb.position
			else:
				_panning = false
	elif event is InputEventMouseMotion and _panning:
		var mm := event as InputEventMouseMotion
		_map_rect.position += mm.position - _pan_last
		_pan_last = mm.position
		_clamp_position()
		_center_uv = _clip_centre_uv()
		_update_markers()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 2:
				var pts: Array = _touches.values()
				_pinch_d0 = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				_pinch_z0 = _zoom
				_pinch_anchor_screen = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
				_pinch_anchor_uv = _clip_to_uv(_pinch_anchor_screen)
				_panning = false
		else:
			_touches.erase(st.index)
			if _touches.size() < 2:
				_pinch_d0 = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _touches.has(sd.index):
			_touches[sd.index] = sd.position
		if _touches.size() == 2 and _pinch_d0 > 0.0:
			var pts: Array = _touches.values()
			var d := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			var mid := ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
			_zoom = clampf(_pinch_z0 * d / _pinch_d0, 1.0, 8.0)
			_map_rect.scale = Vector2.ONE * _map_scale()
			_map_rect.position = mid - _pinch_anchor_uv * TEX_SIZE * _map_scale()
			_clamp_position()
			_center_uv = _clip_centre_uv()
			_zoom_label.text = "%d%%" % int(_zoom * 100.0)
			_update_markers()
		elif _touches.size() == 1:
			# One-finger pan (positions are clip-local canvas coords;
			# use deltas, not relative — relative is viewport px).
			var prev: Vector2 = _touches[sd.index]
			_map_rect.position += sd.position - prev
			_touches[sd.index] = sd.position
			_clamp_position()
			_center_uv = _clip_centre_uv()
			_update_markers()

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and k.keycode == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()

# ---------------- per-frame refresh ----------------
func _process(delta: float) -> void:
	if not _hooked and _hud != null:
		_hook_timer += delta
		if _hook_timer >= 0.5:
			_hook_timer = 0.0
			_try_hook_minimap()
	if not _open:
		return
	_update_markers()

func _update_markers() -> void:
	if not _open or _map_rect == null:
		return
	var s := 1.0 / _map_scale() # counter-scale: markers stay screen-sized
	var puv := _player_uv()
	var p := puv * TEX_SIZE
	_player_back.position = p - Vector2(7, 7) * s
	_player_back.scale = Vector2(s, s)
	_player_dot.position = p - Vector2(5, 5) * s
	_player_dot.scale = Vector2(s, s)
	_player_arrow.position = p - Vector2(10, 10) * s
	_player_arrow.scale = Vector2(s, s)
	if _player != null:
		var deg := int(wrapf(-rad_to_deg(float(_player.get("yaw"))), 0.0, 360.0))
		_player_arrow.rotation = deg_to_rad(float(deg))
	# Route + objective (same data the HUD shows).
	var ouv := _objective_uv()
	if ouv.x >= 0.0:
		var o := ouv * TEX_SIZE
		_route.visible = true
		_route.points = PackedVector2Array([p, o])
		_route.width = 5.0 * s
		_obj_back.visible = true
		_obj_dot.visible = true
		_obj_back.position = o - Vector2(8, 8) * s
		_obj_back.scale = Vector2(s, s)
		_obj_dot.position = o - Vector2(6, 6) * s
		_obj_dot.scale = Vector2(s, s)
		if _player != null:
			var dist := int(Vector2(_player.global_position.x, _player.global_position.z).distance_to(Vector2(uv_to_world(ouv).x, uv_to_world(ouv).z)))
			_obj_label.text = "Objective: %d m" % dist
		else:
			_obj_label.text = ""
	else:
		_route.visible = false
		_obj_back.visible = false
		_obj_dot.visible = false
		_obj_label.text = "No active objective"
	# Header zone (same zone the HUD shows).
	if _player != null and _zone_label != null:
		var z: int = ZoneLogic.zone_at(_player.global_position.x, _player.global_position.z, _player.global_position.y)
		_zone_label.text = "You are in: " + ZoneLogic.zone_name(z)
	# Place labels: readable at the DEFAULT zoom too, not only when
	# zoomed in (the old >= 1.5 threshold hid all 9 at 1x even though
	# 7 of them sit inside the default view). Labels outside the
	# current view are still hidden by the clip test below.
	var clip_rect := Rect2(_clip.get_global_rect().position, _clip.size)
	var show_labels := _zoom >= 1.0
	for pl in _place_labels:
		var lab: Label = pl["label"]
		var uv: Vector2 = pl["uv"]
		var sp: Vector2 = _map_rect.get_global_transform() * (uv * TEX_SIZE)
		var inside: bool = clip_rect.grow(-8.0).has_point(sp)
		lab.visible = show_labels and inside
		if lab.visible:
			lab.position = sp + Vector2(10, -10)
