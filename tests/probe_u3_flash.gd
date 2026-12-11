# v0.9.0 Update 3 (Worker 3) — FLASHLIGHT placement probe (NO world
# build: the full world probe already passed 25/25, and a rerun was
# OOM-killed by 4 concurrent Godot processes; this probe only needs
# the real main scene, HUD + TouchControls + Player).
# Proves the fixed placement: the button is a child of TouchControls
# (size (0,0)), so bottom-right anchoring put it at negative coords
# off-screen; it is now placed by absolute canvas coords (780,276)
# in the 1280x720 design space. Checks: position, size 132x56,
# global rect on-screen, press toggles the real SpotLight3D, and a
# screenshot with the HUD forced visible.
# Shot: screenshots/v090_u3_flashlight_button.png (HUD over the menu
# backdrop — the in-game framing was already shot in probe_u3_world).
# Log: tests/probe_u3_flash.log
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" /tmp/godot_bin
#   --path . --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u3_flash.tscn
extends Node

var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null, e = null, f = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, detail: String = "") -> void:
	_log("U3FLASH: [", "PASS" if ok else "FAIL", "] ", tag, " ", detail)
	if ok:
		_pass += 1
	else:
		_fail += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_flash.log", FileAccess.WRITE)
	_log("U3FLASH: probe started (no world build)")
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await _frames(3)
	var player = main.get_node("Player")
	var hud = main.get_node("HUD")
	hud.visible = true # probe-only: HUD starts hidden until PLAY
	hud.set_touch_ui(true)
	await _frames(3)
	var touch = hud.touch
	_check("touch controls exist", touch != null)
	var fbtn: Button = touch.flashlight_button() if touch != null else null
	_check("flashlight button exists", fbtn != null)
	_check("flashlight button visible", fbtn != null and fbtn.visible)
	if fbtn != null:
		_check("flashlight button at (780,276)", fbtn.position == Vector2(780, 276), "pos=" + str(fbtn.position))
		_check("flashlight button size 132x56", fbtn.size == Vector2(132, 56), "size=" + str(fbtn.size))
		var gr := fbtn.get_global_rect()
		var vr := get_viewport().get_visible_rect()
		_check("flashlight button on-screen", vr.grow(-1).intersects(gr),
			"rect=" + str(gr) + " viewport=" + str(vr))
		_check("flashlight button not under top-right column", gr.position.x + gr.size.x <= 928.0 or gr.position.y >= 340.0,
			"rect=" + str(gr))
	var fl = player.get("_flashlight")
	_check("flashlight starts OFF", not player.flashlight_on and is_equal_approx(float(fl.get("light_energy")), 0.0))
	touch.press_flashlight_button()
	await _frames(2)
	_check("press turns flashlight ON", player.flashlight_on and is_equal_approx(float(fl.get("light_energy")), 3.0),
		"on=" + str(player.flashlight_on) + " energy=" + str(fl.get("light_energy")))
	_check("label reads ON", fbtn.text == "🔦 ON", fbtn.text)
	# Screenshot: Home sits on layer 10, ABOVE the HUD (layer 1),
	# so its card would cover the button in this no-build probe (in
	# the real game the HUD is hidden until PLAY anyway). Hide the
	# menu for the shot so the HUD — and the 🔦 ON pill — can be seen.
	# The in-game toggle itself was already proven in the full world
	# probe (25 PASS, Low build): press -> ON / energy 3.0.
	main.get_node("Home").visible = false
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/v090_u3_flashlight_button.png")
	_check("screenshot v090_u3_flashlight_button", err == OK and img.get_size().x == 1920, str(img.get_size()))
	touch.press_flashlight_button()
	await _frames(2)
	_check("press turns flashlight OFF again", not player.flashlight_on and is_equal_approx(float(fl.get("light_energy")), 0.0))
	_log("U3FLASH: SUMMARY pass=", _pass, " fail=", _fail)
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
