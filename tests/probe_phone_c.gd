# v1.0.0 Final (Worker 4) — PHONE EVIDENCE probe C: pause-click
# delivery, fast (NO world build). Isolates the last 2 probe-B
# failures: real mouse clicks on the pause panel while paused.
# Compares two delivery paths while paused:
#   A) Viewport.push_input (probe B's method)
#   B) Input.parse_input_event (the path Esc uses — proven working)
# Each click: press, await 1 frame, release, await 2 frames.
# Log: tests/probe_phone_c.log
# Run: xvfb-run ~/.local/bin/godot471 --path . --resolution 2408x1080
#   --rendering-driver opengl3 res://tests/probe_phone_c.tscn
extends Node

var _logf: FileAccess
var _fails := 0
var _passes := 0

func _log(s: String) -> void:
	print(s)
	if _logf != null:
		_logf.store_line(s)
		_logf.flush()

func _check(tag: String, ok: bool, detail: String = "") -> void:
	_log("PHONE-C: [" + ("PASS" if ok else "FAIL") + "] " + tag + " " + detail)
	if ok:
		_passes += 1
	else:
		_fails += 1

func _find_button(root: Node, text: String) -> Button:
	for n in root.get_children():
		if n is Button and (n as Button).text == text:
			return n
		var b := _find_button(n, text)
		if b != null:
			return b
	return null

func _stretch() -> Vector2:
	# The stretch factor: viewport pixels / canvas logical px.
	# (2408,1080) / (1605,720) = (1.5005, 1.5). No transform API
	# exposes it — get_canvas_transform() and
	# get_global_transform_with_canvas() both return IDENTITY here —
	# so compute it from the viewport sizes (probe C2 proved the
	# mapping: hover at canvas*1.5 hits the button, raw canvas
	# coords miss).
	return Vector2(get_viewport().size) / get_viewport().get_visible_rect().size

func _pos(b: Button) -> Vector2:
	return b.get_global_rect().get_center() * _stretch()

func _click_push(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = true
	get_viewport().push_input(ev)
	await get_tree().process_frame
	ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = false
	get_viewport().push_input(ev)
	await get_tree().process_frame
	await get_tree().process_frame

func _click_parse(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = false
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/probe_phone_c.log", FileAccess.WRITE)
	_log("PHONE-C: probe started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var hud = main.get_node("HUD")
	# Mimic the real in-game state: Main._ready hides the HUD until
	# play starts, and a HIDDEN subtree never lays out its children
	# (first probe-C run: every rect stayed (0,0) while paused —
	# a probe artifact, not a game bug). Show it, as play does.
	hud.visible = true
	# Hide Home: it is CanvasLayer layer=10, ABOVE the HUD (layer 1)
	# — while visible it eats every mouse event (probe C2: both
	# candidate positions hovered the home menu VBox). In real play
	# Main.hide_all() hides it; do the same here.
	var home = main.get_node("Home")
	home.visible = false
	await get_tree().process_frame
	# Fake "playing" so pause_game() runs (no world build needed:
	# the pause panel is built in HUD.bind()).
	main.set("_playing", true)
	main.pause_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("paused", get_tree().paused, "")
	_check("pause panel visible", hud._pause_wrap.visible, "")
	# Wait for layout: a newly-shown panel reports its buttons at
	# (0,0) with minimum size until the container sorts. Poll the
	# rect for up to 15 frames and log when it becomes real — if it
	# never does while paused, that is itself the finding (and the
	# reason probe B's clicks missed: they went to the top-left
	# corner, not the button).
	var rb := _find_button(hud._pause_wrap, "Resume")
	var xb := _find_button(hud._pause_wrap, "X")
	_check("Resume found", rb != null, "")
	_check("X found", xb != null, "")
	if rb != null and xb != null:
		var laid_out := false
		for i in 15:
			await get_tree().process_frame
			var r := rb.get_global_rect()
			_log("PHONE-C: frame " + str(i) + " Resume rect=" + str(r))
			if r.position != Vector2.ZERO and r.size.x > 200.0:
				laid_out = true
				break
		_check("layout lands while paused", laid_out, "")
		_log("PHONE-C: stretch=" + str(_stretch()))
		_log("PHONE-C: Resume rect=" + str(rb.get_global_rect())
			+ " viewport pos=" + str(_pos(rb)))
		_log("PHONE-C: X rect=" + str(xb.get_global_rect())
			+ " viewport pos=" + str(_pos(xb)))
		# A) push_input on Resume.
		await _click_push(_pos(rb))
		_check("A push_input Resume resumes", not get_tree().paused,
			"paused=" + str(get_tree().paused))
		if get_tree().paused:
			# Still paused: try B on the same button.
			await _click_parse(_pos(rb))
			_check("B parse_input Resume resumes", not get_tree().paused,
				"paused=" + str(get_tree().paused))
		if not get_tree().paused:
			# Re-pause, then test B on X directly.
			main.pause_game()
			await get_tree().process_frame
			_check("re-paused for X test", get_tree().paused, "")
			await _click_parse(_pos(xb))
			_check("B parse_input X resumes", not get_tree().paused,
				"paused=" + str(get_tree().paused))
	_log("PHONE-C: DONE passes=" + str(_passes) + " fails=" + str(_fails))
	_logf.close()
	get_tree().quit()
