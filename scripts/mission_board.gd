# RAKIB OPEN WORLD — mission board (v0.7.0)
# Beautiful mission list UI, built entirely in code and owned by
# missions.gd (it is instanced there and added as a child of the HUD
# CanvasLayer — hud.gd / home.gd / main.gd are NOT touched).
# Layout rules (the v0.3 dialogue lesson): the panel is 720x640 and
# placed by explicit viewport math (NOT PRESET_CENTER + position —
# that left it half off-screen in the first probe: anchors computed
# from a zero size put it at (-390,-320)). It is centred vertically
# and shifted left just enough to clear the top-right minimap column
# (the HUD's top-right VBox starts at viewport_width-352, so the
# panel's right edge stops there) and the bottom-right INTERACT /
# JUMP / SPRINT buttons. It DOES cover part of the mission tracker
# and the compass while open — that is a menu overlay, and the board
# shows the same mission info; the minimap and touch buttons are
# never covered. The open button sits top-left BELOW the tracker
# panel (y 210). When the board is closed nothing is visible and
# nothing intercepts input. Open/close: the ★ Missions button, the
# Close button, or the M key. Opening closes any open dialogue first,
# and shows the mouse cursor; closing restores mouse-captured look
# (PC only).
class_name MissionBoard
extends Control

const GOLD := Color(1.0, 0.84, 0.3)
const PANEL_W := 720.0
const PANEL_H := 640.0
# The HUD's top-right column (Pause + minimap + FPS + Quality) starts
# this far from the right edge — the panel must end before it.
const TOP_RIGHT_COL_W := 352.0

# Display fallbacks for the 6 ORIGINAL missions: their DEFS dicts
# (missions.gd, untouched) have no desc / zone / reward_text /
# target_text keys, so the board fills them in here instead of
# touching DEFS. [zone, zone_bn, desc, desc_bn, reward, target]
const ORIG_INFO := {
	"welcome": ["City", "শহর", "Talk to Rahim, the City Guard.", "শহরের প্রহরী রহিমের সঙ্গে কথা বলুন।", "HP/ST refill", "Talk to Rahim"],
	"delivery": ["Village", "গ্রাম", "Take the parcel from Karim to Jamal in the Village.", "করিমের কাছ থেকে পার্সেল নিয়ে গ্রামের জামালকে দিন।", "HP/ST refill", "Karim → Jamal"],
	"herbs": ["Jungle", "জঙ্গল", "Collect 5 glowing herbs in the Jungle.", "জঙ্গলে ৫টি জ্বলজ্বলে ভেষজ সংগ্রহ করুন।", "HP/ST refill", "5 × Herb • ভেষজ"],
	"peak": ["Mountain", "পাহাড়", "Climb to the Mountain Peak.", "পাহাড়ের চূড়ায় উঠুন।", "HP/ST refill", "Mountain Peak • পাহাড়ের চূড়া"],
	"lighthouse": ["Coast", "উপকূল", "Reach the Lighthouse on the Coast.", "উপকূলের বাতিঘরে পৌঁছান।", "HP/ST refill", "Lighthouse • বাতিঘর"],
	"market": ["Village", "গ্রাম", "Visit the market stall and the old well in the Village.", "গ্রামের বাজারের দোকান ও পুরনো কূয়ো ঘুরে আসুন।", "HP/ST refill", "Stall → Well"],
}

# A def with every display key filled: generated defs already have
# them; originals get them from ORIG_INFO above.
func _disp(d: Dictionary) -> Dictionary:
	if bool(d.get("generated", false)):
		return d
	var info: Array = ORIG_INFO.get(String(d["id"]), ["City", "শহর", "", "", "HP/ST refill", "Follow the gold beacon"])
	var out := d.duplicate()
	out["zone"] = info[0]
	out["zone_bn"] = info[1]
	out["desc"] = info[2]
	out["desc_bn"] = info[3]
	out["reward_text"] = info[4]
	out["target_text"] = info[5]
	return out

var missions: Missions
var hud: HUD

var _open_btn: Button
var _panel: PanelContainer
var _header_gold: Label
var _header_done: Label
var _current_box: VBoxContainer
var _next_box: VBoxContainer
var _done_label: Label
var _done_box: VBoxContainer
var _open := false
var _refresh_sig := ""
var _place_tries := 0 # v0.8.0 W2: refresh() change-detection signature (see refresh)

func setup(p_missions: Missions, p_hud: HUD) -> void:
	missions = p_missions
	hud = p_hud
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_open_button()
	_build_panel()
	_panel.visible = false
	print("BOARD: ready, open button at top-left, panel centred ", PANEL_W, "x", PANEL_H)

func is_open() -> bool:
	return _open

func _style(bg: Color, border: Color, radius: int, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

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
	b.add_theme_stylebox_override("normal", _style(Color(0.05, 0.06, 0.08, 0.82), GOLD, 10))
	b.add_theme_stylebox_override("hover", _style(Color(0.16, 0.14, 0.06, 0.9), GOLD, 10))
	b.add_theme_stylebox_override("pressed", _style(Color(0.3, 0.24, 0.08, 0.95), GOLD, 10))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func _build_open_button() -> void:
	_open_btn = _mk_button("★ Missions • মিশন", 17)
	_open_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_open_btn.position = Vector2(16, 210)
	_open_btn.custom_minimum_size = Vector2(180, 46)
	_open_btn.pressed.connect(toggle)
	add_child(_open_btn)

# Explicit viewport math for the panel rect (see the header note):
# top-left anchor + computed position/size, re-placed on every open
# so a resize cannot leave it off-centre. Never negative: on a
# viewport smaller than the panel it pins to the top-left.
# v0.9.0 Update 4 Part A: the panel's right edge stops 8 px SHORT of
# the HUD's top-right column (not flush with it). The old cap put
# the edge exactly at the column start, and the minimap's 360 px
# panning content bleeds up to 180 px left of its 180 px clip — so
# at 1280x720 the panel (208,40,720x640) overlapped the minimap
# content rect (901,-71,360x360) by 27 px and failed the E2E check
# in both Update 3 runs (it had passed in Update 2, before the
# Update 3 HUD layout moved the minimap). The 8 px margin plus the
# hud.gd minimap change (content rect == visible dial, see there)
# keeps the panel clear of the minimap at every viewport size and
# every player position.
func _place_panel() -> void:
	var vp := get_viewport_rect().size
	var x := (vp.x - PANEL_W) / 2.0
	x = minf(x, vp.x - TOP_RIGHT_COL_W - PANEL_W - 8.0)
	var y := (vp.y - PANEL_H) / 2.0
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.position = Vector2(maxf(x, 0.0), maxf(y, 0.0))
	_panel.size = Vector2(PANEL_W, PANEL_H)

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(Color(0.04, 0.05, 0.08, 0.96), GOLD, 16, 3))
	add_child(_panel)
	_place_panel()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	# Header: title + gold + done count + close
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(_mk_label("MISSIONS • মিশন", 26, GOLD))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	_header_gold = _mk_label("★ 0 gold", 18, GOLD)
	h.add_child(_header_gold)
	_header_done = _mk_label("0/100", 18, Color(1, 1, 1, 0.8))
	h.add_child(_header_done)
	var close_btn := _mk_button("✕ Close • বন্ধ", 16)
	close_btn.pressed.connect(close_board)
	h.add_child(close_btn)
	v.add_child(h)
	# Current mission card (gold border, rebuilt on refresh)
	var cur_card := PanelContainer.new()
	cur_card.add_theme_stylebox_override("panel", _style(Color(0.12, 0.10, 0.04, 0.95), GOLD, 12))
	v.add_child(cur_card)
	_current_box = VBoxContainer.new()
	_current_box.add_theme_constant_override("separation", 4)
	cur_card.add_child(_current_box)
	# Next missions
	v.add_child(_mk_label("NEXT • পরের মিশন", 15, GOLD))
	_next_box = VBoxContainer.new()
	_next_box.add_theme_constant_override("separation", 4)
	v.add_child(_next_box)
	# Completed list (scrollable — up to 99 rows)
	_done_label = _mk_label("DONE • সম্পন্ন (0)", 15, Color(0.5, 1.0, 0.6))
	v.add_child(_done_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_done_box = VBoxContainer.new()
	_done_box.add_theme_constant_override("separation", 2)
	_done_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_done_box)

func _clear(box: Container) -> void:
	# v0.8.0 W2: free() AT ONCE, not queue_free(). refresh() runs
	# every frame while the board is open (missions.gd _process);
	# queue_free left the old rows in the tree until frame end, so
	# each refresh transiently doubled the content and the panel's
	# combined minimum size spiked to ~2592 px (mech probe) — the
	# panel then kept the grown height. Immediate free keeps the
	# minimum size at the true content size (~435 px). The freed nodes
	# are plain labels/containers with no pending signals, so an
	# immediate free is safe here.
	for ch in box.get_children():
		ch.free()

func _dot(color: Color) -> Label:
	var l := _mk_label("●", 16, color)
	return l

func _chip_row(icon_color: Color, text: String, dim: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_dot(icon_color))
	var l := _mk_label(text, 15, Color(1, 1, 1, 0.45) if dim else Color.WHITE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	# v0.8.0 W2: elide with "…" instead of cutting words mid-glyph.
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	return row

func refresh() -> void:
	if missions == null:
		return
	var total := missions.mission_count()
	var done_n := 0
	for i in total:
		if missions.mission_state(i) == 2:
			done_n += 1
	# v0.8.0 W2: change detection — the board is refreshed every frame
	# while open (missions.gd _process), but its content only changes
	# on mission events. Rebuilding 30+ labels every frame churned the
	# tree for nothing; skip the rebuild when nothing changed.
	var prog := ""
	if not missions.is_all_done():
		prog = missions.mission_progress_text(missions.active_idx)
	var sig := "%d|%d|%d|%s|%d" % [missions.active_idx, missions.gold, done_n, prog, 1 if missions.is_all_done() else 0]
	if sig == _refresh_sig:
		return
	_refresh_sig = sig
	_header_gold.text = "★ %d gold • সোনা" % missions.gold
	# v0.8.0 W2: short done text ("16/100 • সম্পন্ন", not "16/100 done
	# • সম্পন্ন") so the header's natural width stays under the 720 px
	# panel — the count + সম্পন্ন already says "done".
	_header_done.text = "%d/%d • সম্পন্ন" % [done_n, total]
	# --- current mission ---
	_clear(_current_box)
	if missions.is_all_done():
		_current_box.add_child(_mk_label("★ ALL MISSIONS COMPLETE! • সব মিশন শেষ!", 22, GOLD))
		_current_box.add_child(_mk_label("You finished all %d missions. Rakib's world is yours! • আপনি %dটি মিশনই শেষ করেছেন!" % [total, total], 15, Color(1, 1, 1, 0.85)))
	else:
		var d := _disp(missions.mission_def_at(missions.active_idx))
		_current_box.add_child(_mk_label("▶ CURRENT • বর্তমান মিশন", 14, GOLD))
		# v0.8.0 W2: long titles WRAP instead of overflowing the card.
		# ROOT CAUSE of the tall panel (v0.7.0 + runs 3/4/6): an
		# autowrap label reports a huge minimum HEIGHT until it has
		# been laid out once — it wraps per-character at ~zero width,
		# so the panel's combined minimum spiked to ~2154 px and
		# PanelContainer.set_size clamped the panel to it (the panel
		# never shrinks back). Pinning custom_minimum_size.x to 600
		# (card inner width is ~664) makes the minimum height be
		# computed by wrapping at 600 px — sane (~408 px total)
		# IMMEDIATELY, no layout pass or deferred/retry placement
		# needed. Mech probe board4: min (648, 408) right after
		# populate, sync place -> exactly (720, 640).
		var title_l := _mk_label(String(d["title"]), 21, Color.WHITE)
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_l.custom_minimum_size = Vector2(600, 0)
		_current_box.add_child(title_l)
		var title_bn_l := _mk_label(String(d["title_bn"]), 16, Color(1.0, 0.9, 0.6))
		title_bn_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_bn_l.custom_minimum_size = Vector2(600, 0)
		_current_box.add_child(title_bn_l)
		var desc := _mk_label(String(d["desc"]), 14, Color(1, 1, 1, 0.8))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(600, 0)
		_current_box.add_child(desc)
		var desc_bn := _mk_label(String(d["desc_bn"]), 14, Color(1, 1, 1, 0.65))
		desc_bn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_bn.custom_minimum_size = Vector2(600, 0)
		_current_box.add_child(desc_bn)
		var meta := HBoxContainer.new()
		meta.add_theme_constant_override("separation", 14)
		var tcol: Color = MissionsData.TYPE_COLORS.get(String(d["type"]), GOLD)
		meta.add_child(_dot(tcol))
		meta.add_child(_mk_label(String(MissionsData.TYPE_LABELS.get(String(d["type"]), String(d["type"]))), 14, tcol))
		meta.add_child(_mk_label("◆ " + String(d["zone"]) + " • " + String(d["zone_bn"]), 14, Color(0.6, 0.9, 1.0)))
		meta.add_child(_mk_label(missions.mission_progress_text(missions.active_idx), 15, GOLD))
		meta.add_child(_mk_label(String(d["reward_text"]), 14, GOLD))
		_current_box.add_child(meta)
		_current_box.add_child(_mk_label("Target: " + String(d["target_text"]), 14, Color(1.0, 0.9, 0.5)))
	# --- next 3 ---
	_clear(_next_box)
	var shown := 0
	for i in range(missions.active_idx + 1, total):
		if shown >= 3:
			break
		var d2 := _disp(missions.mission_def_at(i))
		var tcol2: Color = MissionsData.TYPE_COLORS.get(String(d2["type"]), GOLD)
		_next_box.add_child(_chip_row(tcol2, "%s • %s   —   %s • %s • %s" % [
			String(d2["title"]), String(d2["title_bn"]),
			String(MissionsData.TYPE_LABELS.get(String(d2["type"]), "")),
			String(d2["zone"]), String(d2["reward_text"])]))
		shown += 1
	if shown == 0:
		_next_box.add_child(_chip_row(Color(0.5, 0.5, 0.5), "No more missions after this one • এর পরে আর মিশন নেই", true))
	# --- completed (newest first) ---
	_clear(_done_box)
	_done_label.text = "DONE • সম্পন্ন (%d)" % done_n
	var any_done := false
	for i in range(total - 1, -1, -1):
		if missions.mission_state(i) != 2:
			continue
		any_done = true
		var d3 := _disp(missions.mission_def_at(i))
		_done_box.add_child(_chip_row(Color(0.4, 1.0, 0.55), "✓  %s • %s   —   %s" % [
			String(d3["title"]), String(d3["title_bn"]), String(d3["reward_text"])]))
	if not any_done:
		_done_box.add_child(_chip_row(Color(0.5, 0.5, 0.5), "No missions done yet — good luck! • এখনও কোনো মিশন শেষ হয়নি", true))
	# NOTE (v0.8.0 W2): NO _place_panel() here. Placing the panel
	# synchronously right after the rebuild clamps its height to the
	# transient minimum size (~2154 px — see open_board): the autowrap
	# title/desc labels report a huge minimum height until they have
	# been laid out once. The panel is placed deferred in open_board
	# instead, after a layout pass, when the minimum is the true ~435 px.

func open_board() -> void:
	if _open:
		return
	_open = true
	if hud != null and hud.is_dialogue_open():
		hud.hide_dialogue()
	refresh()
	# v0.8.0 W2: place + show DEFERRED (one idle frame) with RETRY.
	# Placing the panel synchronously right after the rebuild clamped
	# its height to the transient minimum size (~2154 px, real-game
	# measurement): the autowrap title/desc labels report a huge
	# minimum height until they have been laid out once (they wrap
	# per-character at zero width), and PanelContainer.set_size
	# clamps UP to the minimum — so the panel kept the grown height
	# (v0.7.0 screenshots: no bottom border, DONE list running
	# off-screen). A single deferred place was not enough either
	# (run 4 still measured 2154 — the deferred call can run before
	# the layout pass settles the minimum), so _place_and_show
	# re-checks the size and retries each frame until it sticks on
	# 720x640, keeping the panel hidden until then. The _open guard
	# stops a deferred show after a fast open/close (M key twice).
	_place_tries = 0
	_place_and_show.call_deferred()
	if not OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("BOARD: opened, active=", missions.active_idx if missions != null else -1)

func _place_and_show() -> void:
	if not _open:
		return
	_place_panel()
	if _panel.size != Vector2(PANEL_W, PANEL_H) and _place_tries < 5:
		# Size clamped to the transient minimum — the autowrap labels
		# have not been laid out yet. Retry next frame, when the
		# layout has settled the minimum to the true ~435 px. (Cap
		# the retries so a genuinely huge board still shows.)
		_place_tries += 1
		_place_and_show.call_deferred()
		return
	_place_tries = 0
	_panel.visible = true

func close_board() -> void:
	if not _open:
		return
	_open = false
	_panel.visible = false
	if not OS.has_feature("android"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("BOARD: closed")

func toggle() -> void:
	if _open:
		close_board()
	else:
		open_board()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_M:
			toggle()
			get_viewport().set_input_as_handled()
