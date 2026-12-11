# v1.0.0 Final (Worker 4) — PHONE EVIDENCE probe C2: where does a
# mouse event land while paused? Pushes a mouse MOTION to each
# candidate position and reads Viewport.gui_get_hovered_control()
# — that settles the canvas-vs-viewport coordinate question without
# needing a button to fire.
# Log: tests/probe_phone_c2.log
# Run: xvfb-run ~/.local/bin/godot471 --path . --resolution 2408x1080
#   --rendering-driver opengl3 res://tests/probe_phone_c2.tscn
extends Node

var _logf: FileAccess

func _log(s: String) -> void:
	print(s)
	if _logf != null:
		_logf.store_line(s)
		_logf.flush()

func _find_button(root: Node, text: String) -> Button:
	for n in root.get_children():
		if n is Button and (n as Button).text == text:
			return n
		var b := _find_button(n, text)
		if b != null:
			return b
	return null

func _hover_at(pos: Vector2) -> String:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	get_viewport().push_input(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	var h := get_viewport().gui_get_hovered_control()
	if h == null:
		return "<none>"
	return str(h.get_class()) + " '" + str(h.get("text")) + "' rect=" + str(h.get_global_rect())

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logf = FileAccess.open("res://tests/probe_phone_c2.log", FileAccess.WRITE)
	_log("PHONE-C2: probe started")
	_log("PHONE-C2: visible_rect=" + str(get_viewport().get_visible_rect().size)
		+ " vp.size=" + str(get_viewport().size)
		+ " window=" + str(DisplayServer.window_get_size()))
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var hud = main.get_node("HUD")
	var home = main.get_node("Home")
	hud.visible = true
	# Hide Home first: Home is CanvasLayer layer=10, ABOVE the HUD
	# (layer 1) — while it is visible it eats every mouse event
	# (first C2 run: both candidate positions hovered the home menu
	# VBox). In real play Main.hide_all() hides it; do the same.
	home.visible = false
	await get_tree().process_frame
	main.set("_playing", true)
	main.pause_game()
	await get_tree().process_frame
	await get_tree().process_frame
	var rb := _find_button(hud._pause_wrap, "Resume")
	_log("PHONE-C2: Resume rect=" + str(rb.get_global_rect()))
	var c := rb.get_global_rect().get_center()
	_log("PHONE-C2: canvas centre=" + str(c))
	var candidates := {
		"canvas centre": c,
		"canvas x1.5": c * 1.5,
		"origin x1.5 + half-size x1.5": rb.get_global_rect().position * 1.5 + rb.size * 0.75,
		"top-left corner": Vector2(50, 50),
	}
	for k in candidates.keys():
		var pos: Vector2 = candidates[k]
		_log("PHONE-C2: hover at " + k + " " + str(pos) + " -> " + await _hover_at(pos))
	_log("PHONE-C2: DONE")
	_logf.close()
	get_tree().quit()
