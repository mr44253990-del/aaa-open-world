# Minimal CLOSE/Back button click test (v0.9.0).
# The full probe (probe_map_v090) passed 14/14 with Esc as the back
# path, but injected clicks on CLOSE and Back did not fire `pressed`
# in the VM while the identical + button clicks did. This test isolates
# the question WITHOUT the 1.3 GB world build: it opens a bare
# FullscreenMap (no HUD/player/world — all null-safe) and clicks the
# real CLOSE and Back buttons via Input.parse_input_event, the same
# path a real tap takes. Run at 1280x720 so viewport == canvas.
extends Node

var _fmap: CanvasLayer
var _logf: FileAccess
var _fails := 0

func _log(a, b = null, c = null, d = null, e = null, f = null) -> void:
	var s := str(a)
	for x in [b, c, d, e, f]:
		if x != null:
			s += str(x)
	print(s)
	if _logf != null:
		_logf.store_line(s)

func _check(name: String, ok: bool, detail: String = "") -> void:
	_log("V090-CLICK-CHECK: ", name, "   ", "PASS" if ok else "FAIL", "   ", detail)
	if not ok:
		_fails += 1

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _click(pos: Vector2) -> void:
	var dn := InputEventMouseButton.new()
	dn.button_index = MOUSE_BUTTON_LEFT
	dn.position = pos
	dn.pressed = true
	Input.parse_input_event(dn)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = pos
	up.pressed = false
	Input.parse_input_event(up)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/click_close_v090.log", FileAccess.WRITE)
	_log("V090-CLICK: minimal CLOSE/Back button test started, viewport=", get_viewport().size)
	var FMScript := load("res://scripts/fullscreen_map.gd")
	_fmap = FMScript.new()
	_fmap.name = "FullscreenMap"
	add_child(_fmap)
	await _wait_s(0.5)
	_log("V090-CLICK: fmap layer=", _fmap.layer, " visible=", _fmap.visible)

	# --- wiring proof first (no input involved) ---
	_fmap.set("_open", true)
	_fmap.visible = true
	await _wait_s(0.3)
	(_fmap.get("_close_btn") as Button).pressed.emit()
	await _wait_s(0.3)
	_check("CLOSE pressed.emit() runs close()", not bool(_fmap.is_open()))

	# --- real click on CLOSE ---
	_fmap.open()
	await _wait_s(0.5)
	var close_rect: Rect2 = (_fmap.get("_close_btn") as Button).get_global_rect()
	var cc := close_rect.get_center()
	_log("V090-CLICK: CLOSE rect=", close_rect, " click=", cc)
	var hovered = get_viewport().gui_get_hovered_control()
	_log("V090-CLICK: hovered before click=", hovered, " is CLOSE=", hovered == _fmap.get("_close_btn"))
	_click(cc)
	await _wait_s(0.8)
	_check("real click on CLOSE closes the map", not bool(_fmap.is_open()), "rect=" + str(close_rect))

	# --- real click on Back ---
	if bool(_fmap.is_open()):
		_fmap.close()
		await _wait_s(0.3)
	_fmap.open()
	await _wait_s(0.5)
	var back_rect: Rect2 = (_fmap.get("_back_btn") as Button).get_global_rect()
	var bc := back_rect.get_center()
	_log("V090-CLICK: Back rect=", back_rect, " click=", bc)
	_click(bc)
	await _wait_s(0.8)
	_check("real click on Back closes the map", not bool(_fmap.is_open()), "rect=" + str(back_rect))

	# --- control: real click on + zooms (same helper, known good) ---
	if bool(_fmap.is_open()):
		_fmap.close()
		await _wait_s(0.3)
	_fmap.open()
	await _wait_s(0.5)
	var z0: float = _fmap.get_zoom()
	var zin_rect: Rect2 = (_fmap.get("_zoom_in_btn") as Button).get_global_rect()
	_click(zin_rect.get_center())
	await _wait_s(0.5)
	_check("real click on + zooms (control)", _fmap.get_zoom() > z0, str(z0) + " -> " + str(_fmap.get_zoom()))

	_log("V090-CLICK: DONE fails=", _fails)
	if _logf != null:
		_logf.close()
	get_tree().quit(1 if _fails > 0 else 0)
