# v1.0.0 Update 2 Part B — AFTER probe (home only, no world build).
# Verifies the FULLSCREEN home screen by simulated clicks:
#  1) Menu card fills the whole screen (1920x1080), PLAY is 760 px.
#  2) PLAY / SETTINGS / GARAGE / MISSIONS are TextureButtons with
#     real artwork; PLAY emits play_requested(false), CONTINUE (with
#     a save) emits play_requested(true).
#  3) SETTINGS opens the settings panel (quality OptionButton +
#     texture quality picker) and Back returns to the menu.
#  4) GARAGE opens the garage panel; Select picks "V12 Goblin
#     Supercar", updates the label, writes user://garage.cfg.
#  5) MISSIONS opens the mission list with the 6 story missions.
#  6) Loading view: set_progress(0.62) shows 62%, spinner animates.
#  7) Cinematic backdrop: real beauty shot loaded, slow zoom drifts,
#     crossfade starts after the 8 s hold.
#  8) Activities strip is on the home screen.
# Shots: screenshots/v100_u2_home_after.png, v100_u2_loading_after.png
# Log: tests/probe_u2_partb_after.log
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" <godot> --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u2_partb_after.tscn
extends Node

var _logf: FileAccess
var _pass := 0
var _fail := 0
var _play_args: Array = []
var _home: Home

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

func _check(tag: String, ok: bool, detail: String = "") -> void:
	_log("U2BHOME: [", "PASS" if ok else "FAIL", "] ", tag, " ", detail)
	if ok:
		_pass += 1
	else:
		_fail += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/%s.png" % name
	var err := img.save_png(path)
	_log("U2BHOME: shot ", path, " err=", err, " size=", img.get_size())
	_check("screenshot " + name, err == OK and img.get_size() == Vector2i(1920, 1080), str(img.get_size()))

func _find_button(root: Node, text: String) -> Button:
	for ch in root.get_children():
		if ch is Button and String((ch as Button).text) == text:
			return ch
		var sub := _find_button(ch, text)
		if sub != null:
			return sub
	return null

func _count_labels_with(root: Node, needle: String) -> int:
	var n := 0
	for ch in root.get_children():
		if ch is Label and String((ch as Label).text).begins_with(needle):
			n += 1
		n += _count_labels_with(ch, needle)
	return n

# Find the first label containing `needle` anywhere under root.
func _find_label_with(root: Node, needle: String) -> Label:
	for ch in root.get_children():
		if ch is Label and needle in String((ch as Label).text):
			return ch
		var sub := _find_label_with(ch, needle)
		if sub != null:
			return sub
	return null

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u2_partb_after.log", FileAccess.WRITE)
	_log("U2BHOME: probe started")
	_home = Home.new()
	add_child(_home)
	await _frames(3)
	_home.play_requested.connect(func(c: bool) -> void: _play_args.append(c))

	# --- 0) fullscreen geometry ---
	_home.show_menu(false)
	await _frames(3)
	var vp := get_viewport().get_visible_rect().size
	var cr: Rect2 = _home._menu_card.get_global_rect()
	_log("U2BHOME: viewport=", vp, " menu_card rect=", cr)
	_check("menu fills screen width", cr.size.x >= vp.x * 0.98, "card_w=" + str(cr.size.x))
	_check("menu fills screen height", cr.size.y >= vp.y * 0.98, "card_h=" + str(cr.size.y))
	_check("menu does NOT overflow the screen height", cr.size.y <= vp.y * 1.02,
		"card_h=" + str(cr.size.y) + " vp_h=" + str(vp.y))
	_check("menu starts at screen origin", cr.position.x <= 2.0 and cr.position.y <= 2.0, "pos=" + str(cr.position))
	_check("PLAY button is 680x220", _home._play_pic.custom_minimum_size == Vector2(680, 220),
		str(_home._play_pic.custom_minimum_size))
	_check("row buttons are 216x96", _home._settings_pic.custom_minimum_size == Vector2(216, 96),
		str(_home._settings_pic.custom_minimum_size))
	_check("activities strip on home", _find_label_with(_home._menu_card, "FISHING") != null)
	var strip := _find_label_with(_home._menu_card, "FISHING")
	_check("activities strip is on-screen (not cut off)",
		strip != null and strip.get_global_rect().end.y <= vp.y * 1.01,
		"strip_end_y=" + str(strip.get_global_rect().end.y if strip != null else -1) + " vp_h=" + str(vp.y))
	_check("version says v1.0.0 Update 2", _count_labels_with(_home._menu_card, "v1.0.0 Update 2") >= 1)

	# --- 1) picture buttons exist, are TextureButtons, have art ---
	for pair in [["play", _home._play_pic], ["settings", _home._settings_pic], ["garage", _home._garage_pic], ["missions", _home._missions_pic]]:
		var b: TextureButton = pair[1]
		_check("pic button " + String(pair[0]) + " is TextureButton", b != null and b is TextureButton)
		_check("pic button " + String(pair[0]) + " has artwork", b != null and b.texture_normal != null)
	_check("PLAY art is 2:1", _home._play_pic.texture_normal.get_width() == 1120 and _home._play_pic.texture_normal.get_height() == 560,
		str(_home._play_pic.texture_normal.get_size()))

	# --- 2) PLAY + CONTINUE emit play_requested ---
	_check("menu visible, continue hidden", _home._menu_card.visible and not _home._continue_btn.visible)
	_home._play_pic.pressed.emit()
	await _frames(1)
	_check("PLAY emits play_requested(false)", _play_args.size() == 1 and _play_args[0] == false, str(_play_args))
	_home.show_menu(true)
	await _frames(2)
	_check("continue visible with save", _home._continue_btn.visible)
	_home._continue_btn.pressed.emit()
	await _frames(1)
	_check("CONTINUE emits play_requested(true)", _play_args.size() == 2 and _play_args[1] == true, str(_play_args))

	# --- 3) SETTINGS panel + Back ---
	_home._settings_pic.pressed.emit()
	await _frames(2)
	_check("SETTINGS opens settings panel", _home._settings_card.visible and not _home._menu_card.visible)
	_check("settings has quality option (4 items)", _home._quality_option != null and _home._quality_option.item_count == 4)
	_check("settings has texture option (3 items)", _home._tex_option != null and _home._tex_option.item_count == 3)
	_home._quality_option.select(0)
	_home._quality_option.item_selected.emit(0)
	await _frames(1)
	_check("quality pick stored", _home.quality == 0, "quality=" + str(_home.quality))
	_home._tex_option.select(2)
	_home._tex_option.item_selected.emit(2)
	await _frames(1)
	_check("texture quality pick stored", _home.texture_quality == 2, "texq=" + str(_home.texture_quality))
	var back1 := _find_button(_home._settings_card, "← Back")
	_check("settings Back button found", back1 != null)
	if back1 != null:
		back1.pressed.emit()
		await _frames(2)
	_check("Back returns to menu", _home._menu_card.visible and not _home._settings_card.visible)

	# --- 4) GARAGE panel + Select ---
	_home._garage_pic.pressed.emit()
	await _frames(2)
	_check("GARAGE opens garage panel", _home._garage_card.visible and not _home._menu_card.visible)
	_check("garage lists 4 cars", _home._garage_buttons.size() == 4, str(_home._garage_buttons.size()))
	_home.selected_car = "On foot"
	_home._refresh_garage_buttons()
	_home._garage_label.text = "Selected: On foot"
	var sel1: Button = _home._garage_buttons[0]
	_check("first garage button is Select", sel1.text == "Select", sel1.text)
	sel1.pressed.emit()
	await _frames(1)
	_check("Select picks V12 Goblin Supercar", _home.selected_car == "V12 Goblin Supercar", _home.selected_car)
	_check("garage label updates", "V12 Goblin Supercar" in _home._garage_label.text, _home._garage_label.text)
	_check("garage.cfg written", FileAccess.file_exists("user://garage.cfg"))
	var back2 := _find_button(_home._garage_card, "← Back")
	if back2 != null:
		back2.pressed.emit()
		await _frames(2)
	_check("garage Back returns to menu", _home._menu_card.visible)

	# --- 5) MISSIONS panel ---
	_home._missions_pic.pressed.emit()
	await _frames(2)
	_check("MISSIONS opens missions panel", _home._missions_card.visible and not _home._menu_card.visible)
	var n_missions := _count_labels_with(_home._missions_card, "★")
	_check("missions panel lists 6 story missions", n_missions == 6, "found=" + str(n_missions))
	var back3 := _find_button(_home._missions_card, "← Back")
	if back3 != null:
		back3.pressed.emit()
		await _frames(2)
	_check("missions Back returns to menu", _home._menu_card.visible)

	# --- 6) loading view ---
	_home.show_loading()
	_home.set_progress(0.62, "Growing vegetation...")
	await _frames(2)
	_check("loading bar 0.62", is_equal_approx(_home._bar.value, 0.62), str(_home._bar.value))
	_check("loading percent 62%", _home._percent.text == "62%", _home._percent.text)
	_check("loading status text", _home._status.text == "Growing vegetation...", _home._status.text)
	_home._spin_timer = 0.14
	await _frames(2)
	var spin0 := _home._spinner.text
	_home._spin_timer = 0.14
	await _frames(2)
	var spin1 := _home._spinner.text
	_check("spinner animates", spin0 != spin1, spin0 + " -> " + spin1)
	await _shot("v100_u2_loading_after")

	# --- 7) home menu + cinematic backdrop ---
	_home.show_menu(false)
	await _frames(3)
	var cine_tex: Texture2D = _home._cine_rects[0].texture
	_check("cine backdrop is a real beauty shot", cine_tex != null and cine_tex.get_size().x >= 1000,
		str(cine_tex.get_size()) if cine_tex != null else "null")
	_home._cine_time = 1.0
	await _frames(2)
	var scale0: Vector2 = _home._cine_rects[0].scale
	_home._cine_time = 7.0
	await _frames(2)
	var scale1: Vector2 = _home._cine_rects[0].scale
	_check("cine backdrop drifts (zoom grows)", scale1.x > scale0.x, str(scale0) + " -> " + str(scale1))
	_home._cine_time = 8.5
	await _frames(2)
	_check("cine crossfade started", _home._cine_fade >= 0.0, "fade=" + str(_home._cine_fade))
	_home._cine_fade = 0.99
	await _frames(2)
	_check("cine crossfade completes to next shot", _home._cine_front == 1,
		"front=" + str(_home._cine_front) + " shot=" + str(_home._cine_shot))
	await _shot("v100_u2_home_after")

	_log("U2BHOME: SUMMARY pass=", _pass, " fail=", _fail)
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
