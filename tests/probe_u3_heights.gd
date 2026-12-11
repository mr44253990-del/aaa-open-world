# v1.0.0 Update 3 Worker 1 — height probe (BUILD-TIME diag, headless).
# Samples the BAKED terrain .res heights on grids around the summit
# and along candidate trail corridors, to find the striped-wall face
# and to design switchback waypoints from real ground truth.
# Run: /tmp/godot_bin --headless --path . res://tests/probe_u3_heights.tscn
# Log: tests/probe_u3_heights.log
extends Node

func _ready() -> void:
	var logf := FileAccess.open("res://tests/probe_u3_heights.log", FileAccess.WRITE)
	var log := func(s: String) -> void:
		print(s)
		logf.store_line(s)
		logf.flush()
	var t := Terrain3D.new()
	add_child(t)
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	await get_tree().process_frame
	var data: Terrain3DData = t.data
	log.call("HEIGHTS: regions=%d range=%s" % [data.get_regions_active().size(), str(data.get_height_range())])
	var h := func(x: float, z: float) -> float:
		return data.get_height(Vector3(x, 0, z))
	# Summit + approach grid: x -400..1400 step 100, z -3800..-1400 step 100
	log.call("HEIGHTS: grid x -400..1400, z -3800..-1400 (step 100)")
	for z in range(-3800, -1399, 100):
		var row := "z=%d:" % z
		for x in range(-400, 1401, 100):
			row += " %4.0f" % h.call(float(x), float(z))
		log.call(row)
	# Fine E-W profile across the peak at z=-3400 (step 25 m) — finds the wall
	log.call("HEIGHTS: E-W profile z=-3400, x -600..1600 step 25")
	var row := ""
	for x in range(-600, 1601, 25):
		row += " %d:%.0f" % [x, h.call(float(x), -3400.0)]
	log.call(row)
	# N-S profile through the peak at x=500 (step 25 m)
	log.call("HEIGHTS: N-S profile x=500, z -4000..-1400 step 25")
	row = ""
	for z in range(-4000, -1399, 25):
		row += " %d:%.0f" % [z, h.call(500.0, float(z))]
	log.call(row)
	# Local slope map around the peak: max |dh| over 20 m stencil, step 50 m
	log.call("HEIGHTS: max slope (deg, 20 m stencil) x 0..1000, z -3800..-3000 step 50")
	for z in range(-3800, -2999, 50):
		row = "z=%d:" % z
		for x in range(0, 1001, 50):
			var hx := absf(h.call(float(x + 10), float(z)) - h.call(float(x - 10), float(z))) / 20.0
			var hz := absf(h.call(float(x), float(z + 10)) - h.call(float(x), float(z - 10))) / 20.0
			var sl := rad_to_deg(atan(Vector2(hx, hz).length()))
			row += " %2.0f" % sl
		log.call(row)
	# Trailhead area heights (south approach, z -1600..-2400)
	log.call("HEIGHTS: trailhead grid x 0..1000, z -2400..-1400 step 100")
	for z in range(-2400, -1399, 100):
		row = "z=%d:" % z
		for x in range(0, 1001, 100):
			row += " %4.0f" % h.call(float(x), float(z))
		log.call(row)
	log.call("HEIGHTS: DONE")
	logf.close()
	get_tree().quit()
