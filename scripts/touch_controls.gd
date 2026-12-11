# RAKIB OPEN WORLD — Android touch controls (v0.9.0 Update 1 redesign)
# Left half: virtual joystick (move). Right half: drag to look.
# Buttons (JUMP / SPRINT / INTERACT / PAUSE) live in hud.gd.
# Mouse users can also drag the right half; keyboard+mouse works on PC.
#
# v0.9.0 REDESIGN — visual + feel only, same control scheme:
# - Glassy HUD style (matches hud.gd): semi-transparent dark circular
#   base, thin gold ring, gold thumb, soft outer glow, dead-zone ring.
# - Faint when idle (alpha ~0.08), full glass when touched.
# - Smooth follow: the knob lerps toward the finger each frame, while
#   move_vector is computed from the finger itself (input stays instant).
# - Clear dead-zone: 8 px — inside it the knob barely moves and the
#   player stands still; outside it the vector ramps 0..1.
# - Coordinate fix: _input events arrive in VIEWPORT pixels but _draw /
#   layout live in CANVAS pixels (stretch mode canvas_items, scale
#   1.5x at 1920x1080). The old code compared the two directly, so the
#   drawn joystick sat away from the finger. All event positions are
#   now converted with the visible-rect/viewport ratio (NOT
#   get_canvas_transform(), which is identity here — proven by diag).
# - Size fix: this Control is a direct CanvasLayer child and its
#   `size` stays (0,0), which made the old left/right split
#   `size.x * 0.45 = 0` and turned EVERY touch into a look-drag
#   (the joystick never moved the player, the camera spun instead).
#   All geometry now uses the viewport's visible rect.
# - Wiring fix: move_vector was computed but NEVER fed to the player
#   (player.touch_move had no writer anywhere). TouchControls now
#   copies it to the player every frame, so the joystick actually
#   walks the player. Drag-look already worked (look_delta signal).
class_name TouchControls
extends Control

var move_vector := Vector2.ZERO # x = strafe right, y = forward
var sprint_held: bool = false

var enabled_touch: bool = false

var _joy_touch_id: int = -1
var _look_touch_id: int = -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO # drawn knob (smoothed toward target)
var _joy_knob_target := Vector2.ZERO # finger position, clamped to radius
# v0.9.0 Update 2 (Worker 1): the base was ~350 px on a 1080p
# screen (~1/3 of the screen height). Radius 110 -> 66, knob 44 ->
# 26, dead zone 14 -> 8: the base is now ~200 px on screen
# (132 canvas px at the 1.5x stretch), still big enough for a thumb
# — the dead zone scales with it so the feel is unchanged.
var _joy_radius: float = 66.0
var _joy_dead: float = 8.0 # dead-zone radius (px, canvas coords)
var _look_last := Vector2.ZERO
var _player: Node = null # cached from HUD (hud.player); re-fetched if lost

# v0.9.0 Update 3 (Worker 3): FLASHLIGHT touch button. The F-key path
# already exists in player.gd (toggle_flashlight() on the real
# SpotLight3D); this button toggles the SAME light for touch players.
# It sits above INTERACT, bottom-right, and its label tracks the real
# light state every frame (so the F key and the button never disagree).
var _flash_btn: Button
var _flash_label_on: bool = false

# Glassy palette — same gold / dark glass as hud.gd.
const GOLD := Color(1.0, 0.84, 0.3)
const GLASS := Color(0.05, 0.06, 0.08)

signal look_delta(delta: Vector2)
signal sprint_changed(held: bool)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Joystick rest position sits bottom-left (canvas coords).
	# NOTE: never use `size` here — this Control is a direct child of
	# a CanvasLayer and its `size` stays (0,0) (proven by diag:
	# size=(0,0) after 2 frames), which made the old 45% split
	# `size.x * 0.45 = 0` and turned EVERY touch into a look-drag.
	# Layout always comes from the viewport's visible rect instead.
	_joy_center = Vector2(120, _view_size().y - 120) if _view_size().y > 0 else Vector2(120, 600)
	_joy_knob = _joy_center
	_joy_knob_target = _joy_center
	_fetch_player()
	_build_flashlight_button()
	resized.connect(_on_resized)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_resized)
	# v0.9.0: the fullscreen map owns itself — it is created here
	# because hud.gd / main.gd / scenes/main.tscn belong to other
	# workers. TouchControls is a child of HUD, so this is the one
	# place this worker can attach a sibling without touching those
	# files. FullscreenMap binds to the HUD, hooks the minimap at
	# runtime, and stays hidden until the minimap is tapped.
	var fmap_script: GDScript = load("res://scripts/fullscreen_map.gd") as GDScript
	if fmap_script != null:
		var fmap: CanvasLayer = fmap_script.new() as CanvasLayer
		# .new() on a loaded script does NOT name the node after the
		# class — set it explicitly so probes / find_child can see it.
		fmap.name = "FullscreenMap"
		var host: Node = get_parent().get_parent() if get_parent() != null else null
		if host == null:
			host = get_parent()
		if host != null and fmap != null:
			host.add_child(fmap)
			if fmap.has_method("bind"):
				fmap.bind(get_parent())

# v0.9.0 U3: flashlight button — same glassy gold style as the HUD's
# JUMP / SPRINT / INTERACT pills. Position (1280x720 design space):
# the FIRST spot tried, directly above INTERACT (-152,-444), sat
# UNDER the HUD's top-right column (quality row, canvas y ~270-310)
# — the button worked but was invisible behind it. The SECOND spot
# (-500,-444, bottom-right anchored) was ALSO invisible — for a
# different reason: TouchControls itself has size (0,0) (direct
# CanvasLayer child, proven by diag), so a bottom-right anchor
# resolves against a 0x0 parent and the button lands at negative
# coordinates, off-screen (second v090_u3_flashlight_button.png).
# The button is therefore placed by ABSOLUTE canvas coordinates
# (top-left anchor + _view_size() math, re-laid out on resize):
# canvas x 780-912, y 276-332 — empty 3D view, clear of the minimap
# column (x >= 928), the compass, the banner (y 488+) and the touch
# cluster (INTERACT top y 416).
func _build_flashlight_button() -> void:
	_flash_btn = Button.new()
	_flash_btn.name = "FlashlightButton"
	_flash_btn.text = "🔦 OFF"
	_flash_btn.add_theme_font_size_override("font_size", 16)
	_flash_btn.add_theme_color_override("font_color", GOLD)
	_flash_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	_flash_btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.55)
	sb.border_color = Color(1, 0.84, 0.3, 0.65)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_flash_btn.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(0.16, 0.13, 0.05, 0.72)
	sb2.border_color = Color(1, 0.84, 0.3, 0.9)
	_flash_btn.add_theme_stylebox_override("hover", sb2)
	_flash_btn.add_theme_stylebox_override("pressed", sb2)
	_flash_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_flash_btn.custom_minimum_size = Vector2(132, 56)
	_flash_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_place_flashlight_button()
	_flash_btn.visible = false
	_flash_btn.pressed.connect(_on_flashlight_pressed)
	add_child(_flash_btn)

func _place_flashlight_button() -> void:
	if _flash_btn == null:
		return
	var vs := _view_size()
	if vs.x <= 0.0 or vs.y <= 0.0:
		_flash_btn.position = Vector2(780, 276)
	else:
		_flash_btn.position = Vector2(vs.x - 500.0, vs.y - 444.0)

func _on_flashlight_pressed() -> void:
	if _player == null or not is_instance_valid(_player):
		_fetch_player()
	if _player != null and _player.has_method("toggle_flashlight"):
		_player.toggle_flashlight()
		_sync_flashlight_label()
		print("TOUCH: flashlight button pressed -> ", "ON" if bool(_player.get("flashlight_on")) else "OFF")

# Probe helper: press the button exactly as a finger tap would
# (emits pressed -> the real handler -> the real SpotLight3D).
func press_flashlight_button() -> void:
	if _flash_btn != null:
		_flash_btn.pressed.emit()

func flashlight_button() -> Button:
	return _flash_btn

func _sync_flashlight_label() -> void:
	if _flash_btn == null:
		return
	var on := false
	if _player != null and is_instance_valid(_player):
		on = bool(_player.get("flashlight_on"))
	if on != _flash_label_on:
		_flash_label_on = on
		_flash_btn.text = "🔦 ON" if on else "🔦 OFF"
		_flash_btn.modulate = Color(1.0, 0.95, 0.7) if on else Color(1, 1, 1)

func _fetch_player() -> void:
	var hud: Node = get_parent()
	if hud != null and hud.get("player") != null:
		_player = hud.get("player") as Node

func _on_resized() -> void:
	_joy_center = Vector2(120, _view_size().y - 120)
	if _joy_touch_id == -1:
		_joy_knob = _joy_center
		_joy_knob_target = _joy_center
	_place_flashlight_button()

# Layout size in CANVAS coords. `size` is (0,0) for this node (direct
# CanvasLayer child), so every geometric test uses this instead.
func _view_size() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2.ZERO
	return vp.get_visible_rect().size

func set_enabled(v: bool) -> void:
	enabled_touch = v
	visible = v
	if _flash_btn != null:
		_flash_btn.visible = v
		_sync_flashlight_label()
	if not v:
		move_vector = Vector2.ZERO
		_joy_touch_id = -1
		_look_touch_id = -1
		_joy_knob = _joy_center
		_joy_knob_target = _joy_center
		if _player != null:
			_player.set("touch_move", Vector2.ZERO)
		queue_redraw()

func _process(delta: float) -> void:
	if not enabled_touch:
		return
	# Smooth follow: knob eases toward the finger (visual only —
	# move_vector already follows the finger instantly, see _input).
	if _joy_knob.distance_to(_joy_knob_target) > 0.5:
		_joy_knob = _joy_knob.lerp(_joy_knob_target, clampf(delta * 18.0, 0.0, 1.0))
		queue_redraw()
	# Feed the player (v0.9.0 wiring fix — nothing else did this).
	if _player == null or not is_instance_valid(_player):
		_fetch_player()
	if _player != null:
		_player.set("touch_move", move_vector)
	# v0.9.0 U3: keep the flashlight button label in step with the
	# real light (F key and button share the same SpotLight3D).
	_sync_flashlight_label()

# Event positions are VIEWPORT pixels; this Control draws in CANVAS
# pixels (stretch mode canvas_items: the canvas is the visible rect,
# 1280x720, rendered 1.5x into the 1920x1080 viewport). The old code
# compared the two directly, so the drawn joystick sat away from the
# finger. NOTE: get_canvas_transform() is identity in this project
# (proven by diag) — the real scale is visible_rect.size / viewport
# size, so convert with that ratio first, then into local coords.
func _to_local(p: Vector2) -> Vector2:
	var vp: Viewport = get_viewport()
	if vp == null:
		return p
	var vs: Vector2i = vp.size
	var vr: Vector2 = vp.get_visible_rect().size
	var ratio := Vector2.ONE
	if vs.x > 0 and vs.y > 0 and vr.x > 0.0 and vr.y > 0.0:
		ratio = vr / Vector2(vs)
	return get_global_transform_with_canvas().affine_inverse() * (p * ratio)

func _input(event: InputEvent) -> void:
	if not enabled_touch:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var p := _to_local(t.position)
		if t.pressed:
			if p.x < _view_size().x * 0.45 and _joy_touch_id == -1:
				_joy_touch_id = t.index
				_joy_center = p
				_joy_knob = p
				_joy_knob_target = p
				move_vector = Vector2.ZERO
				queue_redraw()
			elif _look_touch_id == -1:
				_look_touch_id = t.index
				_look_last = p
		else:
			if t.index == _joy_touch_id:
				_joy_touch_id = -1
				move_vector = Vector2.ZERO
				_joy_knob_target = _joy_center
				queue_redraw()
			elif t.index == _look_touch_id:
				_look_touch_id = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		var p := _to_local(d.position)
		if d.index == _joy_touch_id:
			var off: Vector2 = p - _joy_center
			if off.length() > _joy_radius:
				off = off.normalized() * _joy_radius
			_joy_knob_target = _joy_center + off
			# Dead-zone: inside it the player stands still; outside
			# it the vector ramps smoothly 0..1 to the rim.
			var mag := off.length()
			if mag <= _joy_dead:
				move_vector = Vector2.ZERO
			else:
				var k := (mag - _joy_dead) / (_joy_radius - _joy_dead)
				move_vector = Vector2(off.x / mag, -off.y / mag) * clampf(k, 0.0, 1.0)
			queue_redraw()
		elif d.index == _look_touch_id:
			look_delta.emit(d.relative)
			_look_last = p
	# PC fallback: mouse drag on right half looks around
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var p := _to_local(mb.position)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and p.x > _view_size().x * 0.45 and _look_touch_id == -1 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				_look_touch_id = -2
				_look_last = p
			elif not mb.pressed and _look_touch_id == -2:
				_look_touch_id = -1
	elif event is InputEventMouseMotion and _look_touch_id == -2:
		look_delta.emit((event as InputEventMouseMotion).relative)

func _draw() -> void:
	if not enabled_touch:
		return
	var active := _joy_touch_id != -1
	# Idle = faint ghost of the rest position; active = full glass.
	var base_a := 0.42 if active else 0.07
	var ring_a := 0.9 if active else 0.20
	var knob_a := 0.55 if active else 0.10
	var knob_ring_a := 0.95 if active else 0.25
	# Soft outer glow (two faint rings outside the base).
	draw_arc(_joy_center, _joy_radius + 6.0, 0, TAU, 48, Color(GOLD.r, GOLD.g, GOLD.b, ring_a * 0.18), 6.0)
	draw_arc(_joy_center, _joy_radius + 3.0, 0, TAU, 48, Color(GOLD.r, GOLD.g, GOLD.b, ring_a * 0.30), 3.0)
	# Glassy dark base.
	draw_circle(_joy_center, _joy_radius, Color(GLASS.r, GLASS.g, GLASS.b, base_a))
	# Thin gold ring around the base.
	draw_arc(_joy_center, _joy_radius, 0, TAU, 64, Color(GOLD.r, GOLD.g, GOLD.b, ring_a), 2.0)
	# Dead-zone ring — visible while touching, so the player can see
	# where "standing still" ends.
	if active:
		draw_arc(_joy_center, _joy_dead, 0, TAU, 32, Color(1, 1, 1, 0.35), 1.5)
		# Direction spoke from centre to knob.
		if _joy_knob.distance_to(_joy_center) > _joy_dead:
			draw_line(_joy_center, _joy_knob, Color(GOLD.r, GOLD.g, GOLD.b, 0.35), 3.0)
	# Gold thumb: filled disc + bright ring + glossy centre dot.
	draw_circle(_joy_knob, 26, Color(GOLD.r, GOLD.g, GOLD.b, knob_a))
	draw_arc(_joy_knob, 26, 0, TAU, 48, Color(GOLD.r, GOLD.g, GOLD.b, knob_ring_a), 2.0)
	draw_circle(_joy_knob, 10, Color(1, 1, 1, knob_a * 0.45))
