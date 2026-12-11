# v0.9.0 Update 3 Worker 2 — regenerate the ORIGINAL foam mask.
# The dilated mask (MaxFilter 5) turned out too wide (40-48 m) for
# a foam edge, and the /tmp backup of the original was lost when
# /tmp was cleaned. This re-bakes the mask from the terrain heights
# with the generator's exact formula (generate_terrain.gd:116-131):
# band = clamp(1 - |h+0.4|/1.6, 0, 1), 25% of pixels dimmed to 0.4
# for a ragged edge. 1024x1024, 8 m/px, pixel (i,j) = world
# x=-4096+(i+0.5)*8, z=-4096+(j+0.5)*8.
# Run: godot --headless --path . res://tests/regen_u3_w2_foam.tscn
extends Node

func _hash2(x: float, z: float) -> float:
	var v := sin(x * 12.9898 + z * 78.233) * 43758.5453
	return v - floor(v)

func _ready() -> void:
	var tn := Terrain3D.new()
	tn.region_size = 1024
	tn.vertex_spacing = 2.0
	tn.data_directory = "res://terrain"
	add_child(tn)
	await get_tree().process_frame
	await get_tree().process_frame
	var data: Terrain3DData = tn.data
	var fimg := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	var nonzero := 0
	for j in 1024:
		var z := -4096.0 + (float(j) + 0.5) * 8.0
		for i in 1024:
			var x := -4096.0 + (float(i) + 0.5) * 8.0
			var fh: float = data.get_height(Vector3(x, 0, z))
			var band := clampf(1.0 - absf(fh + 0.4) / 1.6, 0.0, 1.0)
			if _hash2(float(i), float(j)) < 0.25:
				band *= 0.4
			if band > 0.0:
				nonzero += 1
			fimg.set_pixel(i, j, Color(band, band, band, 1.0))
	var err := fimg.save_png("res://terrain/foam_mask.png")
	print("U3W2FOAMMASK: saved err=", err, " nonzero px=", nonzero)
	print("U3W2FOAMMASK: DONE")
	get_tree().quit()
