# v0.9.0 Update 3 Worker 2 — fine probe of the jungle "slab" area.
# Texture ids + heights at 10 m steps over x -2650..-2150,
# z -1300..-900 (the pale slab in the jungle beauty shot sits
# south of the camera at (-2400,-1300), looking SE).
# Run: godot --headless --path . res://tests/probe_u3_w2_slab.tscn
extends Node

const GLYPH := ["g", "d", "s", "R", "W", "A", "J", "D"]

func _ready() -> void:
	var tn := Terrain3D.new()
	tn.region_size = 1024
	tn.vertex_spacing = 2.0
	tn.data_directory = "res://terrain"
	add_child(tn)
	await get_tree().process_frame
	await get_tree().process_frame
	var data: Terrain3DData = tn.data
	print("U3W2SLAB: texture map x -2650..-2150 (10 m/char), z -1300 top .. -900 bottom")
	for z in range(-1300, -890, 10):
		var line := ""
		for x in range(-2650, -2140, 10):
			var tid: Vector3 = data.get_texture_id(Vector3(x, 0, z))
			line += GLYPH[clampi(int(tid.x), 0, 7)]
		print("U3W2SLAB: z=%d %s" % [z, line])
	print("U3W2SLAB: height map same area (m, 10 m/char)")
	for z in range(-1300, -890, 10):
		var line := ""
		for x in range(-2650, -2140, 10):
			var h: float = data.get_height(Vector3(x, 0, z))
			line += "%3.0f" % h
		print("U3W2SLAB: z=%d%s" % [z, line])
	print("U3W2SLAB: DONE")
	get_tree().quit()
