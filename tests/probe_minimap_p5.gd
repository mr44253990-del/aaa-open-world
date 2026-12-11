# v0.6.0 Phase 5b: verify the minimap close-ups at the right size.
# Lessons from the first two probe runs:
# 1. The project stretches a 1280x720 canvas to the 1920x1080 window
#    (1.5x), so a 1024 px TextureRect ran off the right/bottom edges.
# 2. TextureRect sizing is unreliable here: setting .size before
#    expand_mode rendered at native size; setting only .scale left
#    the rect at size 0 (texture invisible, markers still drawn).
# This version pre-scales the IMAGE itself (Image.resize to 680 px)
# and shows it at native size with the default expand mode — no
# TextureRect sizing tricks at all. Markers use the 680 px space.
# No world build — positions are the same fixed points the full probe
# used (player in the village, objective = Rahim).
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_minimap_p5.tscn
extends Node

const MAP_SIZE := 680 # canvas px; 680 * 1.5 = 1020 px on screen
const MAP_POS := Vector2(300, 20) # canvas units: (1280-680)/2, (720-680)/2

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/v060_phase5_%s.png" % name)
	print("P5B: shot saved res://screenshots/v060_phase5_%s.png" % name)

func _add_marker(parent: Control, uv: Vector2, col: Color, size: int) -> void:
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return
	var m := ColorRect.new()
	m.color = col
	m.custom_minimum_size = Vector2(size, size)
	m.size = Vector2(size, size)
	m.position = Vector2(uv.x * MAP_SIZE - size / 2.0, uv.y * MAP_SIZE - size / 2.0)
	parent.add_child(m)

func _make_map(parent: Node, img: Image, caption: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = ImageTexture.create_from_image(img)
	r.position = MAP_POS
	parent.add_child(r)
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 20)
	cap.add_theme_color_override("font_color", Color.WHITE)
	cap.position = Vector2(400, 0)
	parent.add_child(cap)
	return r

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var tex: Texture2D = load("res://terrain/map_topdown.png")
	if tex == null:
		print("P5B: FAILED — map_topdown.png missing")
		get_tree().quit()
		return
	var img: Image = tex.get_image()
	# Player in the village (2750,950), objective Rahim (10,1020).
	var puv := (Vector2(2750, 950) + Vector2(4096, 4096)) / 8192.0
	var ouv := (Vector2(10, 1020) + Vector2(4096, 4096)) / 8192.0
	print("P5B: player_uv=", puv, " objective_uv=", ouv)
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	# --- full map, pre-scaled to 680 px ---
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var full_img := img.duplicate()
	full_img.resize(MAP_SIZE, MAP_SIZE, Image.INTERPOLATE_BILINEAR)
	var full := _make_map(layer, full_img, "MINIMAP — FULL 8 KM MAP (player red, objective gold)")
	_add_marker(full, puv, Color(1, 0.2, 0.25), 14)
	_add_marker(full, ouv, Color(1.0, 0.8, 0.15), 18)
	await _shot("minimap_full")
	# --- zoomed city crop: 256x256 px of the texture = 2048 m ---
	var crop: Image = img.get_region(Rect2(384, 534, 256, 256))
	crop.resize(MAP_SIZE, MAP_SIZE, Image.INTERPOLATE_NEAREST)
	for ch in layer.get_children():
		ch.queue_free()
	await get_tree().process_frame
	var bg2 := ColorRect.new()
	bg2.color = Color(0.05, 0.05, 0.07)
	bg2.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg2)
	var zoom := _make_map(layer, crop, "MINIMAP — CITY CLOSE-UP, 2048 m ACROSS (roofs / streets / trees)")
	var cpuv := Vector2((puv.x * 1024.0 - 384.0) / 256.0, (puv.y * 1024.0 - 534.0) / 256.0)
	var couv := Vector2((ouv.x * 1024.0 - 384.0) / 256.0, (ouv.y * 1024.0 - 534.0) / 256.0)
	_add_marker(zoom, cpuv, Color(1, 0.2, 0.25), 16)
	_add_marker(zoom, couv, Color(1.0, 0.8, 0.15), 20)
	await _shot("minimap_city")
	print("P5B: DONE")
	get_tree().quit()
