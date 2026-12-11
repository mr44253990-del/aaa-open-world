# v0.9.0 — coordinate diagnostic (fast, no world build).
# The probe's minimap rect / tap points did not match the screenshots,
# so this prints the ground truth about the canvas/viewport transforms
# and the HUD minimap + TouchControls geometry.
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/diag_coords.tscn
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var vp := get_viewport()
	print("DIAG: viewport size=", vp.size, " visible_rect=", vp.get_visible_rect())
	print("DIAG: canvas_transform=", vp.get_canvas_transform())
	print("DIAG: stretch mode=", ProjectSettings.get_setting("display/window/stretch/mode"),
		" aspect=", ProjectSettings.get_setting("display/window/stretch/aspect"))
	print("DIAG: window size=", DisplayServer.window_get_size())
	var hud: Node = main.get_node("HUD")
	var touch: Node = hud.get("touch")
	print("DIAG: touch size=", touch.size, " pos=", touch.position,
		" global_rect=", touch.get_global_rect())
	print("DIAG: touch global_transform_with_canvas=", touch.get_global_transform_with_canvas())
	print("DIAG: touch _to_local(190,530)=", touch._to_local(Vector2(190, 530)),
		" _to_local(285,795)=", touch._to_local(Vector2(285, 795)))
	print("DIAG: touch enabled=", touch.get("enabled_touch"), " size.x*0.45=", touch.size.x * 0.45)
	var mm = hud.get("_minimap_rect")
	print("DIAG: minimap pos=", mm.position, " size=", mm.size,
		" global_rect=", mm.get_global_rect())
	print("DIAG: minimap global_transform=", mm.get_global_transform())
	print("DIAG: minimap global_transform_with_canvas=", mm.get_global_transform_with_canvas())
	print("DIAG: minimap gt_with_canvas * centre=", mm.get_global_transform_with_canvas() * (mm.size * 0.5))
	print("DIAG: minimap gt * centre=", mm.get_global_transform() * (mm.size * 0.5))
	print("DIAG: canvas_transform * rect_centre=", vp.get_canvas_transform() * mm.get_global_rect().get_center())
	print("DIAG: minimap texture size=", mm.texture.get_size() if mm.texture != null else null)
	get_tree().quit()
