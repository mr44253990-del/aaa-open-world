# RAKIB OPEN WORLD — home / loading screen (AAA style: dark + gold).
# v0.9.0 Update 3 (Worker 3): PICTURE-BUTTON home screen. The four
# menu actions are real artwork — AI-generated button pictures with
# the text baked in (assets/ui/btn_*_btn.png: PLAY 1120x560, row
# 352x176) — used as TextureButtons, so tapping the picture itself
# starts the action. (The 2240x1120 masters were deleted in v1.0.0
# Update 1 — unreferenced duplicates of the same art.)
# v1.0.0 Update 2 (Part B): FULLSCREEN home. The menu used to be
# a 640x644 card floating in the middle with the 3D world visible
# around the edges; now the menu panel fills the whole screen (the
# cinematic pictures still show through its dark wash), the PLAY
# picture button is 760 px wide, and a new strip advertises the
# four activities (fishing / bazaar / playground / viewpoint).
# Settings, garage, missions and loading stay centred cards on top
# of the fullscreen menu — they are sub-panels, not the home itself.
# The old plain code buttons survive only as a fallback if an artwork
# file is missing (never the case on a clean checkout).
# Behind the menu a CINEMATIC backdrop slowly drifts (Ken Burns) over
# real in-game beauty screenshots, crossfading every 8 s. The loading
# view keeps the same moving pictures behind it, with an animated
# spinner + pulsing gold progress bar.
# The settings row moved into its own panel (it used to crowd the
# menu); all settings signals / save behaviour are unchanged, and
# Main/HUD/probes still read home.quality / fps_booster / res_scale /
# dynamic_res and call show_menu / show_loading / set_progress /
# hide_all / set_booster / set_graphics exactly as before.
class_name Home
extends CanvasLayer

signal play_requested(continue_save: bool)
signal quality_changed(q: int)
signal booster_changed(b: bool) # v0.6.0 Phase 6: FPS Booster toggle
signal res_scale_changed(f: float) # v0.7.0 W3: resolution scale slider
signal dynamic_res_changed(b: bool) # v0.7.0 W3: dynamic resolution toggle
signal texture_quality_changed(q: int) # v0.9.0 U3 W4: texture quality (0 High / 1 Med / 2 Low)
signal garage_car_changed(car: String) # v0.9.0 U3: garage selection
signal extra_changed(key: String, value: int) # v1.0.0 Final (Worker 4): shadow/clouds/npc/draw
signal sound_changed(key: String, value: Variant) # v1.0.0 Final (Worker 5): music/ambient volume + music mute

var _root: Control
var _menu: VBoxContainer
var _menu_card: PanelContainer # the card that actually hides/shows the menu
var _loading: VBoxContainer
var _loading_card: PanelContainer # the card that actually hides/shows the loading view
var _bar: ProgressBar
var _status: Label
var _percent: Label # v0.6.0 Phase 5: big % next to the bar
var _tip_label: Label # v0.6.0 Phase 5: rotating gameplay tips while loading
var _tip_idx: int = 0
var _tip_timer: float = 0.0
# v1.0.0 Final (Worker 5): fullscreen loading checklist — one row
# per load stage, marked ✓ when done, "…" while it runs.
const LOAD_STAGES := [
	["Loading terrain...", "Terrain"],
	["Loading sky and sea...", "Sky & sea"],
	["Loading props...", "Props"],
	["Loading vegetation...", "Vegetation"],
	["Loading people & missions...", "People & missions"],
	["Loading activities...", "Activities"],
	["Loading cars...", "Cars"],
	["Loading sounds...", "Sounds"],
]
var _stage_labels: Dictionary = {}
var _stage_current: int = -1
var _continue_btn: Button
var _quality_option: OptionButton
var _touch_check: CheckButton
var _booster_check: CheckButton # v0.6.0 Phase 6: FPS Booster toggle
var _res_slider: HSlider # v0.7.0 W3: resolution scale 0.7-1.0 (Worker 4 floor)
var _res_label: Label
var _dynamic_check: CheckButton # v0.7.0 W3: dynamic resolution toggle
var _tex_option: OptionButton # v0.9.0 U3 W4: texture quality picker (settings card)
# v1.0.0 Final (Worker 4): extra phone settings, -1 = Auto.
# OptionButton index = value + 1 (0 Auto / 1 Off-Few-Near / 2 / 3).
var _extra_options: Dictionary = {}
var extra_shadow: int = -1
var extra_clouds: int = -1
var extra_npc: int = -1
var extra_draw: int = -1
var has_save: bool = false
var quality: int = 1
var fps_booster: bool = true # v0.6.0 Phase 6: default ON (Low + Booster = the phone target)
var res_scale: float = 1.0 # v0.7.0 W3: manual resolution scale (0.7-1.0, Worker 4 floor)
var dynamic_res: bool = true # v0.7.0 W3: booster may change the scale live
var texture_quality: int = 1 # v0.9.0 U3 W4: 0 High (512 px) / 1 Med (256 px) / 2 Low (128 px, no normals)
var _syncing: bool = false # v0.9.0 Update 2 (Worker 1): programmatic
	# control sets (set_booster / set_graphics) fire toggled too —
	# suppress the click sound for those, exactly like HUD's guard.
# v1.0.0 Final (Worker 5): sound settings (SoundSystem already had
# the setters + persistence; this is the first UI for them).
var music_volume: float = 0.8
var ambient_volume: float = 1.0
var music_muted: bool = false
var _music_slider: HSlider
var _music_label: Label
var _ambient_slider: HSlider
var _ambient_label: Label
var _music_mute_check: CheckButton

# v0.9.0 U3: picture buttons + sub-panels.
var _play_pic: TextureButton
var _settings_pic: TextureButton
var _garage_pic: TextureButton
var _missions_pic: TextureButton
var _settings_card: PanelContainer
var _garage_card: PanelContainer
var _missions_card: PanelContainer
var _bg_grad: TextureRect # gradient sky fallback under the pictures
var _wash: ColorRect
var _cine_rects: Array[TextureRect] = []
var _cine_front: int = 0
var _cine_time: float = 0.0
var _cine_fade: float = -1.0 # >=0 while crossfading to the next picture
var _cine_enabled: bool = true
var _cine_3d: bool = false # live 3D orbit behind the menu (world built)
var _spinner: Label
var _spin_frame: int = 0
var _spin_timer: float = 0.0
var _bar_pulse: float = 0.0
var selected_car: String = "On foot"
var _garage_label: Label
var _garage_buttons: Array[Button] = []

const GOLD := Color(1.0, 0.84, 0.3)
# v0.9.0 U3: the cinematic backdrop cycles these REAL in-game shots.
# v1.0.0 U1: moved from screenshots/ into assets/ui/ so the Android
# export (which excludes screenshots/) still ships them.
const CINE_SHOTS := [
	"res://assets/ui/backdrop_town.png",
	"res://assets/ui/backdrop_jungle.png",
	"res://assets/ui/backdrop_meadow.png",
	"res://assets/ui/backdrop_peak.png",
	"res://assets/ui/backdrop_beach.png",
]
const CINE_HOLD := 8.0 # seconds per picture before crossfading
# v1.0.0 Final (Worker 4): ASCII spinner. The old ◐◑◒◓ frames are
# geometric glyphs the phone font may not carry (tofu boxes on the
# loading screen); | / - \ render in every font, always.
const SPIN_FRAMES := ["|", "/", "-", "\\"]
# v0.9.0 U3: garage cars — the 4 cars proven in the aaa-car-sim
# (speeds measured there: Goblin 205 / Roma 180 / Porsche 169 /
# Jeep 129 km/h). v0.9.0 U4: the cars ARE in this project now and
# drivable — no "coming soon". Each row carries its car id (4th
# element) so Main can honour the pick via CarManager.
const GARAGE_CARS := [
	["V12 Goblin Supercar", "205 km/h", "Supercar • fastest", "goblin"],
	["Ferrari Roma", "180 km/h", "Grand tourer", "roma"],
	["Porsche 911", "169 km/h", "Sports coupe", "porsche"],
	["Off-Road Jeep", "129 km/h", "Climbs anything", "jeep"],
]
# v0.6.0 Phase 5: loading tips, rotated every 4 s by _process
# (delta timer — same pattern as the HUD banner, never a tween).
const TIPS := [
	"Tip: follow the gold ◆ beacon — it marks your objective",
	"Tip: talk to NPCs with the gold ! mark — press E nearby",
	"Tip: glowing green herbs hide in the jungle — collect 5",
	"Tip: Low quality runs best on older phones",
	"Tip: save from the pause menu to resume right where you left off",
	"Tip: the gold dot on the minimap is your objective — the red arrow is you",
	"Tip: sprint with Shift — but watch your stamina bar",
]

func _ready() -> void:
	layer = 10
	# v0.7.0 W3: start from the saved graphics settings so the home
	# screen, the pause panel and the HUD never disagree.
	var s := SaveSystem.load_settings()
	quality = int(s["quality"])
	fps_booster = bool(s["fps_booster"])
	res_scale = float(s["res_scale"])
	dynamic_res = bool(s["dynamic_res"])
	texture_quality = clampi(int(s.get("texture_quality", 1)), 0, 2)
	var ex := SaveSystem.load_extra_settings()
	extra_shadow = int(ex["shadow"])
	extra_clouds = int(ex["clouds"])
	extra_npc = int(ex["npc"])
	extra_draw = int(ex["draw"])
	_load_garage_pick()
	_build()

func _load_garage_pick() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://garage.cfg") == OK:
		var c := String(cfg.get_value("garage", "car", "On foot"))
		for row in GARAGE_CARS:
			if String(row[0]) == c:
				selected_car = c
				return

func _save_garage_pick() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("garage", "car", selected_car)
	cfg.save("user://garage.cfg")

# v0.9.0 U4: the car id ("goblin"/"roma"/"porsche"/"jeep") behind
# the selected garage row; "" when the pick is "On foot" (or an
# old save with an unknown name). Main passes this to CarManager.
func selected_car_id() -> String:
	for row in GARAGE_CARS:
		if String(row[0]) == selected_car:
			return String(row[3])
	return ""

func _mk_label(text: String, size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _mk_button(text: String, size: int, gold_fill: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05) if gold_fill else Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.07, 0.05) if gold_fill else GOLD)
	var sb := StyleBoxFlat.new()
	sb.bg_color = GOLD if gold_fill else Color(0.08, 0.09, 0.12, 0.85)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate() as StyleBoxFlat
	sb2.bg_color = Color(1.0, 0.9, 0.5) if gold_fill else Color(0.28, 0.22, 0.06, 0.9)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	return b

# v0.9.0 U3: a picture button. The artwork IS the button — the baked
# text is the label, so no Button text is set on top of it. Hover
# brightens it (modulate), press dims it briefly. If the artwork
# file is missing (bad checkout), fall back to a plain gold button
# with the same action so the menu never loses a function.
func _mk_pic_button(tex_path: String, fallback_text: String, min_size: Vector2) -> TextureButton:
	var b := TextureButton.new()
	b.custom_minimum_size = min_size
	# v0.9.0 U3: TextureButton's minimum size IS its texture size by
	# default — the 1120x560 art forced the button (and the whole menu
	# card) to 1120 px wide (first v090_u3_home.png). ignore_texture_
	# size lets the container decide; STRETCH_SCALE draws the art in.
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_SCALE
	b.focus_mode = Control.FOCUS_NONE
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		b.texture_normal = tex
		b.texture_hover = tex
		b.texture_pressed = tex
		b.texture_focused = tex
	else:
		push_warning("HOME: button art missing: " + tex_path + " — text fallback")
		# No art: draw a gold plate behind the same-size button by
		# using the button's own modulate + a text child label.
		var l := Label.new()
		l.text = fallback_text
		l.add_theme_font_size_override("font_size", 30)
		l.add_theme_color_override("font_color", Color(0.08, 0.07, 0.05))
		l.set_anchors_preset(Control.PRESET_CENTER)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
		b.modulate = GOLD
	b.mouse_entered.connect(func() -> void: b.modulate = Color(1.18, 1.18, 1.12))
	b.mouse_exited.connect(func() -> void: b.modulate = Color.WHITE)
	b.button_down.connect(func() -> void: b.modulate = Color(0.85, 0.85, 0.85))
	b.button_up.connect(func() -> void: b.modulate = Color.WHITE)
	return b

# v0.9.0 Update 2 (Worker 1): the REAL UI click (sound.gd API).
# Home is a child of Main, so Main.sound is the parent's "sound".
# The resolution slider is deliberately NOT wired: value_changed
# fires continuously while dragging and would spam clicks.
func _play_click() -> void:
	var p := get_parent()
	if p == null:
		return
	var s = p.get("sound")
	if s != null and s.has_method("play_click"):
		s.play_click()

# v1.0.0 Final (Worker 5): PICTURE TILE for a settings row.
# Every settings option is presented with a picture, not a plain
# text row (same idea as the home screen's picture buttons): a
# small piece of the game's own backdrop art that says what the
# setting is about — peak vista = quality / draw distance, meadow
# = textures, town = resolution, beach sky = clouds, jungle =
# shadows, icon art = sound. If the art file is missing the row
# still works (the tile just stays empty gold).
func _mk_pic_tile(tex_path: String, size: int = 56) -> TextureRect:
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

# v1.0.0 Final (Worker 5): a slider a thumb can actually grab on
# a phone. The old default slider was a thin track with a tiny
# knob (Worker 4 open item: "visually faint, hard to see/drag").
# Thick gold track (10 px), thick fill, big round grabber (28 px).
func _mk_slider(min_v: float, max_v: float, step: float, value: float, width: float = 180.0) -> HSlider:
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

# Gold disc with a dark rim, drawn once and reused as the slider
# grabber icon (HSlider draws the grabber from a theme ICON, not
# a stylebox — a stylebox override alone leaves the tiny default
# knob in place).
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

func _card_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	# v1.0.0 Final (Worker 5): 0.82 -> 0.90 — the old card was so
	# transparent the busy town backdrop washed out small labels
	# (Worker 4 open item); the wash still shows through, but the
	# text now has real contrast on a phone.
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.90)
	sb.border_color = Color(1, 0.84, 0.3, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
	return sb

func _mk_card(min_size: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style())
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-min_size.x / 2.0, -min_size.y / 2.0)
	card.custom_minimum_size = min_size
	return card

# v1.0.0 Update 2 (Part B): the fullscreen menu panel — fills the
# whole screen, dark wash (the cinematic pictures show through),
# no border, square corners. Not a floating card any more.
func _full_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.66)
	sb.set_border_width_all(0)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 40
	sb.content_margin_right = 40
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

func _mk_full_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _full_style())
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	return card

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	# Backdrop layer 0: the old gradient sky (fallback if no pictures).
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(0.16, 0.42, 0.85),
		Color(0.62, 0.80, 0.93),
		Color(0.55, 0.72, 0.45),
		Color(0.22, 0.42, 0.20),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	gtex.width = 16
	gtex.height = 512
	_bg_grad = TextureRect.new()
	_bg_grad.texture = gtex
	_bg_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_grad.stretch_mode = TextureRect.STRETCH_SCALE
	_bg_grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_bg_grad)
	# Backdrop layer 1: cinematic Ken Burns pictures (two rects for
	# the crossfade). v1.0.0 Final (Worker 4): NO big zoom any more.
	# The old 1.10 -> 1.18 zoom meant the 1920 px art was stretched
	# to ~2408 px on the phone (1.48x upscale) — the "pixelated
	# noise" loading background. At 1.00 -> 1.04 the upscale stays
	# ~1.25x, the sharpest the 1920 px art can be on this phone.
	# (texture_filter is set below so minification stays smooth too.)
	for i in 2:
		var r := TextureRect.new()
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.scale = Vector2(1.0, 1.0)
		r.modulate = Color(1, 1, 1, 0.0 if i == 1 else 1.0)
		_root.add_child(r)
		_cine_rects.append(r)
	if ResourceLoader.exists(CINE_SHOTS[0]):
		_cine_rects[0].texture = load(CINE_SHOTS[0]) as Texture2D
	if CINE_SHOTS.size() > 1 and ResourceLoader.exists(CINE_SHOTS[1]):
		_cine_rects[1].texture = load(CINE_SHOTS[1]) as Texture2D
	# Soft dark wash so the gold title still pops on the bright pictures
	_wash = ColorRect.new()
	_wash.color = Color(0.02, 0.03, 0.05, 0.30)
	_wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_wash)

	_build_menu_card()
	_build_settings_card()
	_build_garage_card()
	_build_missions_card()
	_build_loading_card()

func _build_menu_card() -> void:
	# v1.0.0 Update 2 (Part B): FULLSCREEN menu. The panel fills
	# the screen (see _mk_full_card); a CenterContainer holds the
	# 680 px column in the middle, so the buttons stay a fixed
	# readable size on any screen instead of stretching edge to
	# edge. The old centred 640x644 card is gone. The column is
	# sized to fit the 720 px logical viewport height (PLAY 220 +
	# row 96 + tight separations) — the first fullscreen version
	# was 859 px tall and the row buttons + activity strip ran off
	# the bottom of the screen (caught in v100_u2_home_after.png).
	var card := _mk_full_card()
	_menu_card = card
	_root.add_child(card)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.add_child(center)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(680, 0)
	_menu.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu.add_theme_constant_override("separation", 10)
	center.add_child(_menu)
	_menu.add_child(_mk_label("RAKIB", 58, GOLD))
	_menu.add_child(_mk_label("OPEN WORLD", 34, Color.WHITE))
	_menu.add_child(_mk_label("8 KM  •  CITY  •  VILLAGE  •  JUNGLE  •  MOUNTAIN  •  COAST", 16, Color(1, 1, 1, 0.75)))
	_menu.add_child(_mk_label("GO DOT OPEN WORLD  —  first-person open world for Android", 14, Color(1, 1, 1, 0.55)))
	var rule := ColorRect.new()
	rule.color = GOLD
	rule.custom_minimum_size = Vector2(520, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu.add_child(rule)
	# PLAY — the big picture button. Tapping the picture starts the game.
	_play_pic = _mk_pic_button("res://assets/ui/btn_play_btn.png", "▶ PLAY", Vector2(680, 220))
	_play_pic.pressed.connect(func() -> void: _play_click(); play_requested.emit(false))
	_menu.add_child(_play_pic)
	_continue_btn = _mk_button("Continue — saved game", 18)
	_continue_btn.pressed.connect(func() -> void: _play_click(); play_requested.emit(true))
	_continue_btn.visible = false
	_menu.add_child(_continue_btn)
	# The three smaller picture buttons in one row.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_settings_pic = _mk_pic_button("res://assets/ui/btn_settings_btn.png", "SETTINGS", Vector2(216, 96))
	_settings_pic.pressed.connect(func() -> void: _play_click(); _show_panel("settings"))
	row.add_child(_settings_pic)
	_garage_pic = _mk_pic_button("res://assets/ui/btn_garage_btn.png", "GARAGE", Vector2(216, 96))
	_garage_pic.pressed.connect(func() -> void: _play_click(); _show_panel("garage"))
	row.add_child(_garage_pic)
	_missions_pic = _mk_pic_button("res://assets/ui/btn_missions_btn.png", "MISSIONS", Vector2(216, 96))
	_missions_pic.pressed.connect(func() -> void: _play_click(); _show_panel("missions"))
	row.add_child(_missions_pic)
	_menu.add_child(row)
	# v1.0.0 Update 2 (Part B): the new activities, on the home
	# screen itself so the player sees them before pressing PLAY.
	# v1.0.0 Final (Worker 4): plain text, no emoji — the 🎣🛍️🛝📷
	# glyphs are colour emoji the phone font may not carry.
	_menu.add_child(_mk_label("FISHING  •  BAZAAR  •  PLAYGROUND  •  VIEWPOINT  —  NEW IN UPDATE 2!", 15, GOLD))
	_menu.add_child(_mk_label("v1.0.0 Update 2 — Godot 4.7.2  •  Jolt Physics  •  Terrain3D", 13, Color(1, 1, 1, 0.5)))
	_menu.add_child(_mk_label("WASD move  •  Mouse look  •  Shift sprint  •  Space jump  •  E talk  •  F flashlight  •  Esc pause", 13, Color(1, 1, 1, 0.5)))

func _back_button() -> Button:
	var b := _mk_button("← Back", 18)
	b.pressed.connect(func() -> void: _play_click(); _show_panel("menu"))
	return b

# v1.0.0 Final (Worker 4): card header — title + a plain "X"
# close button. The user reported there was no X to close the
# settings from inside the game: the old cards only had a "Back"
# button at the BOTTOM (easy to miss / off-screen on a phone).
# "X" is a plain ASCII letter, so it renders in every font.
func _mk_header(title: String, size: int = 34) -> HBoxContainer:
	var hrow := HBoxContainer.new()
	hrow.alignment = BoxContainer.ALIGNMENT_CENTER
	hrow.add_theme_constant_override("separation", 10)
	var t := _mk_label(title, size, GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hrow.add_child(t)
	var x := _mk_button("X", 20, true)
	x.custom_minimum_size = Vector2(52, 44)
	x.pressed.connect(func() -> void: _play_click(); _show_panel("menu"))
	hrow.add_child(x)
	return hrow

# v1.0.0 Final (Worker 4): one extra-setting picker row.
# v1.0.0 Final (Worker 5): picture tile at the left of the row —
# every setting is presented with a picture, not a plain text row.
# items[0] is always "Auto"; selected index = value + 1.
func _mk_extra_row(label_text: String, key: String, items: Array, tile_path: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	if tile_path != "":
		row.add_child(_mk_pic_tile(tile_path, 44))
	row.add_child(_mk_label(label_text, 16))
	var opt := OptionButton.new()
	for it in items:
		opt.add_item(String(it))
	opt.selected = clampi(_extra_value(key) + 1, 0, items.size() - 1)
	opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing:
			_play_click()
		_set_extra(key, idx - 1))
	row.add_child(opt)
	_extra_options[key] = opt
	return row

func _extra_value(key: String) -> int:
	match key:
		"shadow":
			return extra_shadow
		"clouds":
			return extra_clouds
		"npc":
			return extra_npc
		"draw":
			return extra_draw
	return -1

func _set_extra(key: String, value: int) -> void:
	match key:
		"shadow":
			extra_shadow = value
		"clouds":
			extra_clouds = value
		"npc":
			extra_npc = value
		"draw":
			extra_draw = value
	extra_changed.emit(key, value)
	SaveSystem.save_extra_settings({
		"shadow": extra_shadow, "clouds": extra_clouds,
		"npc": extra_npc, "draw": extra_draw})

# v1.0.0 Final (Worker 4): sync one extra picker from outside
# (HUD pause panel changes the same settings while playing).
# -2 = leave this key alone.
func set_extra(key: String, value: int) -> void:
	if value < -1:
		return
	_set_extra_silent(key, value)

func _set_extra_silent(key: String, value: int) -> void:
	match key:
		"shadow":
			extra_shadow = value
		"clouds":
			extra_clouds = value
		"npc":
			extra_npc = value
		"draw":
			extra_draw = value
	var opt: OptionButton = _extra_options.get(key)
	if opt != null:
		_syncing = true
		opt.selected = clampi(value + 1, 0, opt.item_count - 1)
		_syncing = false

func _build_settings_card() -> void:
	# v1.0.0 Final (Worker 4): taller card (640) — the 4 extra
	# settings rows need room; the old 520 px card would overflow.
	# v1.0.0 Final (Worker 5): 660 px — the sound rows need room too.
	var card := _mk_card(Vector2(700, 660))
	_settings_card = card
	card.visible = false
	_root.add_child(card)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(620, 604)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	v.add_child(_mk_header("SETTINGS"))
	var srow := HBoxContainer.new()
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	srow.add_theme_constant_override("separation", 16)
	# v1.0.0 Final (Worker 5): picture tile on every settings row.
	srow.add_child(_mk_pic_tile("res://assets/ui/backdrop_peak.png", 44))
	srow.add_child(_mk_label("Quality:", 16))
	_quality_option = OptionButton.new()
	_quality_option.add_item("Low", 0)
	_quality_option.add_item("Medium", 1)
	_quality_option.add_item("High", 2)
	_quality_option.add_item("Ultra", 3) # v0.7.0 W3
	_quality_option.selected = quality
	# v0.7.0 W3: the old lambda only emitted — home.quality stayed 1
	# forever, so Main._on_play_requested always played Medium no
	# matter what the player picked. Store the pick AND emit it.
	_quality_option.item_selected.connect(func(idx: int) -> void:
		if not _syncing:
			_play_click()
		quality = idx
		quality_changed.emit(idx)
		_save_graphics())
	srow.add_child(_quality_option)
	_touch_check = CheckButton.new()
	_touch_check.text = "Touch controls"
	_touch_check.button_pressed = false
	_touch_check.toggled.connect(func(_pressed: bool) -> void:
		if not _syncing:
			_play_click())
	srow.add_child(_touch_check)
	_booster_check = CheckButton.new()
	_booster_check.text = "FPS Booster"
	_booster_check.button_pressed = fps_booster
	_booster_check.toggled.connect(func(pressed: bool) -> void:
		if not _syncing:
			_play_click()
		fps_booster = pressed
		booster_changed.emit(pressed)
		_save_graphics())
	srow.add_child(_booster_check)
	v.add_child(srow)
	# v0.7.0 W3: second settings row — resolution scale slider +
	# dynamic-resolution toggle.
	var rrow := HBoxContainer.new()
	rrow.alignment = BoxContainer.ALIGNMENT_CENTER
	rrow.add_theme_constant_override("separation", 10)
	rrow.add_child(_mk_pic_tile("res://assets/ui/backdrop_town.png", 44))
	rrow.add_child(_mk_label("Resolution:", 16))
	# v1.0.0 Final (Worker 5): thick phone-friendly slider (see
	# _mk_slider) instead of the faint default one.
	_res_slider = _mk_slider(0.7, 1.0, 0.05, res_scale, 180.0)
	# v1.0.0 Final (Worker 4): floor 0.7, was 0.5. Below 0.7 the
	# whole frame goes soft on the phone (user's screenshots);
	# the slider is 3D-only, but 0.5x 3D is what he photographed.
	_res_slider.value_changed.connect(func(val: float) -> void:
		res_scale = val
		_res_label.text = "%d%%" % int(val * 100.0)
		res_scale_changed.emit(val)
		_save_graphics())
	rrow.add_child(_res_slider)
	_res_label = _mk_label("%d%%" % int(res_scale * 100.0), 16, GOLD)
	rrow.add_child(_res_label)
	_dynamic_check = CheckButton.new()
	_dynamic_check.text = "Dynamic resolution"
	_dynamic_check.button_pressed = dynamic_res
	_dynamic_check.toggled.connect(func(pressed: bool) -> void:
		if not _syncing:
			_play_click()
		dynamic_res = pressed
		dynamic_res_changed.emit(pressed)
		_save_graphics())
	rrow.add_child(_dynamic_check)
	v.add_child(rrow)
	# v0.9.0 Update 3 (W4): third settings row — texture quality.
	# Low (128 px, no normal maps) is the weak-phone lifeline: it
	# cuts managed texture memory from ~19 MiB (High) to ~0.7 MiB.
	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_theme_constant_override("separation", 10)
	trow.add_child(_mk_pic_tile("res://assets/ui/backdrop_meadow.png", 44))
	trow.add_child(_mk_label("Textures:", 16))
	_tex_option = OptionButton.new()
	_tex_option.add_item("High", 0)
	_tex_option.add_item("Med", 1)
	_tex_option.add_item("Low", 2)
	_tex_option.selected = texture_quality
	_tex_option.item_selected.connect(func(idx: int) -> void:
		if not _syncing:
			_play_click()
		texture_quality = idx
		texture_quality_changed.emit(idx)
		_save_graphics())
	trow.add_child(_tex_option)
	# v0.9.0 Update 4 Part A: say what the setting does NOT do yet —
	# terrain textures only change on the next build/load (a runtime
	# change swaps the road materials immediately), and GLB prop/NPC
	# textures are embedded and never change (see texture_quality.gd).
	trow.add_child(_mk_label("Low = 128 px, no normal maps • terrain applies on next load", 13, Color(1, 1, 1, 0.55)))
	v.add_child(trow)
	# v1.0.0 Final (Worker 4): extra phone settings — each one is
	# wired to a real effect in World (shadow/cloud/npc/draw) and
	# saved at once. Auto = follow the quality preset (today's
	# behaviour); the other picks override it live.
	# v1.0.0 Final (Worker 5): picture tile per row.
	v.add_child(_mk_extra_row("Shadows:", "shadow", ["Auto", "Off", "Low", "High"], "res://assets/ui/backdrop_jungle.png"))
	v.add_child(_mk_extra_row("Clouds:", "clouds", ["Auto", "Off", "Few", "Full"], "res://assets/ui/backdrop_beach.png"))
	v.add_child(_mk_extra_row("People:", "npc", ["Auto", "Few", "Normal", "Many"], "res://assets/ui/backdrop_town.png"))
	v.add_child(_mk_extra_row("Draw distance:", "draw", ["Auto", "Near", "Normal", "Far"], "res://assets/ui/backdrop_peak.png"))
	# v1.0.0 Final (Worker 5): SOUND — the genuinely missing
	# settings. SoundSystem has had music/ambient volume + music
	# mute (with persistence in sound/settings.cfg) for months
	# and NO UI anywhere; the sliders below are its first UI.
	# Music row: game-icon tile + volume slider + mute check.
	v.add_child(_mk_label("— SOUND —", 14, GOLD))
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_CENTER
	mrow.add_theme_constant_override("separation", 10)
	mrow.add_child(_mk_pic_tile("res://assets/ui/icons/icon_192.png", 44))
	mrow.add_child(_mk_label("Music:", 16))
	_music_slider = _mk_slider(0.0, 1.0, 0.05, music_volume, 180.0)
	_music_slider.value_changed.connect(func(val: float) -> void:
		if _syncing:
			return
		music_volume = val
		_music_label.text = "%d%%" % int(val * 100.0)
		sound_changed.emit("music_volume", val))
	mrow.add_child(_music_slider)
	_music_label = _mk_label("%d%%" % int(music_volume * 100.0), 16, GOLD)
	mrow.add_child(_music_label)
	_music_mute_check = CheckButton.new()
	_music_mute_check.text = "Mute"
	_music_mute_check.button_pressed = music_muted
	_music_mute_check.toggled.connect(func(pressed: bool) -> void:
		if not _syncing:
			_play_click()
		music_muted = pressed
		sound_changed.emit("music_muted", pressed))
	mrow.add_child(_music_mute_check)
	v.add_child(mrow)
	var arow := HBoxContainer.new()
	arow.alignment = BoxContainer.ALIGNMENT_CENTER
	arow.add_theme_constant_override("separation", 10)
	arow.add_child(_mk_pic_tile("res://assets/ui/backdrop_beach.png", 44))
	arow.add_child(_mk_label("Ambient:", 16))
	_ambient_slider = _mk_slider(0.0, 1.0, 0.05, ambient_volume, 180.0)
	_ambient_slider.value_changed.connect(func(val: float) -> void:
		if _syncing:
			return
		ambient_volume = val
		_ambient_label.text = "%d%%" % int(val * 100.0)
		sound_changed.emit("ambient_volume", val))
	arow.add_child(_ambient_slider)
	_ambient_label = _mk_label("%d%%" % int(ambient_volume * 100.0), 16, GOLD)
	arow.add_child(_ambient_label)
	v.add_child(arow)
	v.add_child(_mk_label("Low + FPS Booster runs best on older phones.", 14, Color(1, 1, 1, 0.6)))
	v.add_child(_back_button())

func _build_garage_card() -> void:
	var card := _mk_card(Vector2(700, 560))
	_garage_card = card
	card.visible = false
	_root.add_child(card)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(620, 504)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)
	v.add_child(_mk_header("GARAGE  •  গ্যারেজ"))
	v.add_child(_mk_label("All four cars are drivable — pick your ride,", 15, Color(1, 1, 1, 0.75)))
	v.add_child(_mk_label("and it will be parked beside you when you start.", 15, Color(1, 1, 1, 0.75)))
	_garage_label = _mk_label("Selected: " + selected_car, 17, GOLD)
	v.add_child(_garage_label)
	for row in GARAGE_CARS:
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_theme_constant_override("separation", 12)
		var name_l := _mk_label(String(row[0]), 17, Color.WHITE)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_l.custom_minimum_size = Vector2(230, 0)
		h.add_child(name_l)
		h.add_child(_mk_label(String(row[1]), 15, GOLD))
		var note := _mk_label(String(row[2]) + "  •  Drivable", 14, Color(0.5, 1.0, 0.5, 0.85))
		note.custom_minimum_size = Vector2(170, 0)
		h.add_child(note)
		var sel := _mk_button("Select", 15)
		var car_name := String(row[0])
		sel.pressed.connect(func() -> void:
			_play_click()
			selected_car = car_name
			_garage_label.text = "Selected: " + selected_car
			_save_garage_pick()
			garage_car_changed.emit(selected_car)
			_refresh_garage_buttons())
		h.add_child(sel)
		_garage_buttons.append(sel)
		v.add_child(h)
	_refresh_garage_buttons()
	v.add_child(_back_button())

func _refresh_garage_buttons() -> void:
	for i in _garage_buttons.size():
		var car_name := String(GARAGE_CARS[i][0])
		_garage_buttons[i].text = "✓ Selected" if car_name == selected_car else "Select"
		_garage_buttons[i].disabled = car_name == selected_car

func _build_missions_card() -> void:
	var card := _mk_card(Vector2(700, 560))
	_missions_card = card
	card.visible = false
	_root.add_child(card)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(620, 504)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	v.add_child(_mk_header("MISSIONS  •  মিশন"))
	v.add_child(_mk_label("300 missions — 6 story + 294 across the 5 zones", 15, Color(1, 1, 1, 0.75)))
	for d in Missions.DEFS:
		var l := _mk_label("★  " + String(d["title"]) + "  •  " + String(d["title_bn"]), 16, Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(l)
	v.add_child(_mk_label("…and 294 more — open the full board in-game", 14, Color(1, 1, 1, 0.6)))
	v.add_child(_mk_label("with the M key or the ★ Missions button.", 14, Color(1, 1, 1, 0.6)))
	v.add_child(_back_button())

func _build_loading_card() -> void:
	# v1.0.0 Final (Worker 5): FULLSCREEN loading screen. The old
	# loading view was a small 700x340 card floating over the menu
	# backdrop — it looked like a popup, not a loading screen, and
	# on the phone it read as more pixelated noise. Now it fills
	# the whole screen: the generated mountain/town vista drifts
	# behind it (the same Ken Burns pictures as the menu, zoom
	# capped at 1.00 -> 1.04 so the 1920 px art stays sharp on
	# the 2408 px phone — Worker 4's fix, kept), with a big gold
	# title, a wide progress bar, the current stage in large text
	# at the bottom, a stage checklist, spinner and rotating tip.
	# The loading screen is a view of Home (CanvasLayer 10), NOT
	# a separate scene: the boot scene already IS light (Main
	# proves it at boot), so a second scene would only add a
	# load of its own. What changed is that the world is built
	# ONLY after PLAY, in stages, behind this screen.
	var lcard := _mk_full_card()
	_loading_card = lcard
	lcard.visible = false
	_root.add_child(lcard)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	lcard.add_child(center)
	_loading = VBoxContainer.new()
	_loading.custom_minimum_size = Vector2(900, 0)
	_loading.alignment = BoxContainer.ALIGNMENT_CENTER
	_loading.add_theme_constant_override("separation", 14)
	center.add_child(_loading)
	_loading.add_child(_mk_label("RAKIB OPEN WORLD", 26, Color(1, 1, 1, 0.75)))
	_loading.add_child(_mk_label("LOADING WORLD", 44, GOLD))
	# Animated spinner (frames cycle in _process) + bar + % + status.
	var srow := HBoxContainer.new()
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	srow.add_theme_constant_override("separation", 12)
	_spinner = _mk_label(SPIN_FRAMES[0], 26, GOLD)
	srow.add_child(_spinner)
	_status = _mk_label("Preparing...", 22, Color(1, 1, 1, 0.9))
	srow.add_child(_status)
	_loading.add_child(srow)
	_bar = ProgressBar.new()
	_bar.min_value = 0
	_bar.max_value = 1
	_bar.value = 0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(900, 26)
	var bbg := StyleBoxFlat.new()
	bbg.bg_color = Color(0, 0, 0, 0.6)
	bbg.set_corner_radius_all(13)
	_bar.add_theme_stylebox_override("background", bbg)
	var bfg := StyleBoxFlat.new()
	bfg.bg_color = GOLD
	bfg.set_corner_radius_all(13)
	_bar.add_theme_stylebox_override("fill", bfg)
	_loading.add_child(_bar)
	var prow := HBoxContainer.new()
	prow.alignment = BoxContainer.ALIGNMENT_CENTER
	prow.add_theme_constant_override("separation", 12)
	_percent = _mk_label("0%", 22, GOLD)
	prow.add_child(_percent)
	_loading.add_child(prow)
	# Stage checklist: every stage the loader will run, in order.
	# set_progress() marks them ✓ / "…" as the stages arrive.
	for st in LOAD_STAGES:
		var l := _mk_label("·  " + String(st[1]), 16, Color(1, 1, 1, 0.55))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_loading.add_child(l)
		_stage_labels[String(st[0])] = l
	_tip_label = _mk_label(TIPS[0], 15, Color(1, 1, 1, 0.65))
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loading.add_child(_tip_label)

func _show_panel(which: String) -> void:
	_menu_card.visible = which == "menu"
	_settings_card.visible = which == "settings"
	_garage_card.visible = which == "garage"
	_missions_card.visible = which == "missions"
	if _loading_card != null:
		_loading_card.visible = false
	print("HOME: panel=", which)

# v0.9.0 U3: Ken Burns drift + crossfade over the real screenshots.
# _process delta timers (never tweens — same VM reason as the HUD).
func _process(delta: float) -> void:
	# Loading tip rotation (v0.6.0 Phase 5).
	if _loading_card != null and _loading_card.visible and _tip_label != null:
		_tip_timer += delta
		if _tip_timer >= 4.0:
			_tip_timer = 0.0
			_tip_idx = (_tip_idx + 1) % TIPS.size()
			_tip_label.text = TIPS[_tip_idx]
	# Animated spinner: a new frame every 0.15 s of game time.
	if _loading_card != null and _loading_card.visible and _spinner != null:
		_spin_timer += delta
		if _spin_timer >= 0.15:
			_spin_timer = 0.0
			_spin_frame = (_spin_frame + 1) % SPIN_FRAMES.size()
			_spinner.text = SPIN_FRAMES[_spin_frame]
		# Pulsing gold bar: the fill brightens and dims in a slow wave.
		_bar_pulse += delta
		var k := 0.82 + 0.18 * sin(_bar_pulse * 4.0)
		_bar.modulate = Color(k, k, k)
	# Cinematic backdrop drift (menu + loading both show it).
	if _cine_enabled and not _cine_3d and _cine_rects.size() == 2:
		_cine_time += delta
		var front := _cine_rects[_cine_front]
		var back := _cine_rects[1 - _cine_front]
		# Slow zoom 1.00 -> 1.04 across the 8 s hold, centred.
		# (Was 1.10 -> 1.18: see the backdrop note in _build — the
		# big zoom upscaled the 1920 px art into pixelated noise
		# on the 2408 px-wide phone screen.)
		var phase := clampf(_cine_time / CINE_HOLD, 0.0, 1.0)
		var zs := 1.00 + 0.04 * phase
		front.pivot_offset = front.size * 0.5
		front.scale = Vector2(zs, zs)
		front.position = Vector2(-4.0 * phase, -2.0 * phase)
		if _cine_fade >= 0.0:
			_cine_fade += delta / 1.2
			if _cine_fade >= 1.0:
				_cine_fade = -1.0
				_cine_front = 1 - _cine_front
				_cine_time = 0.0
				_cine_rects[_cine_front].modulate = Color(1, 1, 1, 1)
				_cine_rects[1 - _cine_front].modulate = Color(1, 1, 1, 0)
			else:
				front.modulate = Color(1, 1, 1, 1.0 - _cine_fade)
				back.modulate = Color(1, 1, 1, _cine_fade)
		elif _cine_time >= CINE_HOLD:
			# Start the crossfade: the hidden rect already holds the
			# NEXT picture (loaded below when the fade finishes).
			_cine_fade = 0.0
			var next_idx := (_cine_shot_idx() + 1) % CINE_SHOTS.size()
			_set_cine_shot(1 - _cine_front, next_idx)

var _cine_shot: int = 0

func _cine_shot_idx() -> int:
	return _cine_shot

func _set_cine_shot(rect_i: int, shot_i: int) -> void:
	_cine_shot = shot_i
	var path: String = CINE_SHOTS[shot_i]
	if ResourceLoader.exists(path):
		_cine_rects[rect_i].texture = load(path) as Texture2D
		print("HOME: cine backdrop -> ", path)

# v0.9.0 U3: Main switches the backdrop between the Ken Burns
# pictures (world not built yet) and the live 3D orbit (world built).
func set_cinematic_3d(v: bool) -> void:
	_cine_3d = v
	_bg_grad.visible = not v
	_wash.visible = not v
	for r in _cine_rects:
		r.visible = not v
	print("HOME: cinematic_3d=", v)

func show_menu(p_has_save: bool) -> void:
	has_save = p_has_save
	visible = true
	_show_panel("menu")
	_continue_btn.visible = p_has_save

func show_loading() -> void:
	if _menu_card != null:
		_menu_card.visible = false
	if _settings_card != null:
		_settings_card.visible = false
	if _garage_card != null:
		_garage_card.visible = false
	if _missions_card != null:
		_missions_card.visible = false
	if _loading_card != null:
		_loading_card.visible = true
	_bar.value = 0.0
	_status.text = "Preparing..."
	_percent.text = "0%"
	_tip_idx = 0
	_tip_timer = 0.0
	_tip_label.text = TIPS[0]
	_spin_frame = 0
	_spin_timer = 0.0
	# v1.0.0 Final (Worker 5): reset the stage checklist.
	_stage_current = -1
	for k in _stage_labels:
		var l: Label = _stage_labels[k]
		l.text = "·  " + l.text.trim_prefix("·  ").trim_prefix("... ").trim_prefix("✓  ")
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	if _spinner != null:
		_spinner.text = SPIN_FRAMES[0]

func set_progress(frac: float, text: String) -> void:
	_bar.value = clampf(frac, 0.0, 1.0)
	_status.text = text
	_percent.text = "%d%%" % int(clampf(frac, 0.0, 1.0) * 100.0)
	# v1.0.0 Final (Worker 5): stage checklist — the stage whose
	# name is a prefix of the status text is "running" (…), every
	# earlier stage is done (✓), later ones still waiting (·).
	# "Loading props... autumn_house.glb" still matches the
	# "Loading props..." stage by prefix, so per-file progress
	# does not reset the checklist. "Ready" completes them all.
	if text == "Ready":
		for k in _stage_labels:
			var ld: Label = _stage_labels[k]
			if not ld.text.begins_with("✓"):
				ld.text = "✓  " + ld.text.trim_prefix("·  ").trim_prefix("... ")
				ld.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6, 0.9))
		_stage_current = LOAD_STAGES.size()
		return
	for i in LOAD_STAGES.size():
		if text.begins_with(String(LOAD_STAGES[i][0])):
			if i != _stage_current:
				_stage_current = i
				for j in LOAD_STAGES.size():
					var lj: Label = _stage_labels[String(LOAD_STAGES[j][0])]
					var nm := String(LOAD_STAGES[j][1])
					if j < i:
						lj.text = "✓  " + nm
						lj.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6, 0.9))
					elif j == i:
						lj.text = "... " + nm
						lj.add_theme_color_override("font_color", GOLD)
					else:
						lj.text = "·  " + nm
						lj.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
			break

# v1.0.0 Final (Worker 5): sync the sound controls from outside
# (Main pushes SoundSystem's persisted values at boot).
func set_sound(music_vol: float, ambient_vol: float, muted: bool) -> void:
	music_volume = clampf(music_vol, 0.0, 1.0)
	ambient_volume = clampf(ambient_vol, 0.0, 1.0)
	music_muted = muted
	_syncing = true
	if _music_slider != null:
		_music_slider.value = music_volume
	if _music_label != null:
		_music_label.text = "%d%%" % int(music_volume * 100.0)
	if _ambient_slider != null:
		_ambient_slider.value = ambient_volume
	if _ambient_label != null:
		_ambient_label.text = "%d%%" % int(ambient_volume * 100.0)
	if _music_mute_check != null:
		_music_mute_check.button_pressed = muted
	_syncing = false

func hide_all() -> void:
	visible = false

func touch_wanted() -> bool:
	return _touch_check.button_pressed

# v0.6.0 Phase 6: sync the Booster checkbox (e.g. after loading a save).
func set_booster(b: bool) -> void:
	fps_booster = b
	if _booster_check != null:
		_syncing = true
		_booster_check.button_pressed = b
		_syncing = false

# v0.7.0 W3: persist the four graphics settings the moment any of
# them changes (load-modify-save — player/mission data is untouched).
func _save_graphics() -> void:
	SaveSystem.save_settings(quality, fps_booster, res_scale, dynamic_res, texture_quality)

# v0.7.0 W3: sync the whole settings row from the outside (HUD pause
# panel changes the same settings while playing).
# v0.9.0 U3 W4: fifth setting (texture quality, -1 = keep current).
# v1.0.0 Final (Worker 4): sixth part — extra settings dict
# (shadow/clouds/npc/draw, -2 = leave alone); res floor now 0.7.
func set_graphics(q: int, res: float, booster: bool, dyn: bool, tex_q: int = -1, extra: Dictionary = {}) -> void:
	quality = clampi(q, 0, 3)
	res_scale = clampf(res, 0.7, 1.0)
	fps_booster = booster
	dynamic_res = dyn
	if tex_q >= 0:
		texture_quality = clampi(tex_q, 0, 2)
	if not extra.is_empty():
		for k in ["shadow", "clouds", "npc", "draw"]:
			if extra.has(k):
				_set_extra_silent(k, int(extra[k]))
	_syncing = true
	if _quality_option != null:
		_quality_option.selected = quality
	if _tex_option != null:
		_tex_option.selected = texture_quality
	if _res_slider != null:
		_res_slider.value = res_scale
	if _res_label != null:
		_res_label.text = "%d%%" % int(res_scale * 100.0)
	if _booster_check != null:
		_booster_check.button_pressed = booster
	if _dynamic_check != null:
		_dynamic_check.button_pressed = dyn
	if _tex_option != null:
		_tex_option.selected = texture_quality
	_syncing = false
