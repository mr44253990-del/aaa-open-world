# v1.0.0 Update 3 Worker 1 — dump baked heights as CSV for trail routing.
# Grid: x -800..1600 step 25, z -3600..-1400 step 25 (97 x 89).
# Run: /tmp/godot_bin --headless --path . res://tests/probe_u3_grid.tscn
# Log: tests/probe_u3_grid.csv  (rows: z, cols: x, values: height metres)
extends Node

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	await get_tree().process_frame
	var data: Terrain3DData = t.data
	var f := FileAccess.open("res://tests/probe_u3_grid.csv", FileAccess.WRITE)
	var xs: Array[int] = []
	for x in range(-800, 1601, 25):
		xs.append(x)
	f.store_line("z/x," + ",".join(xs.map(func(v: int) -> String: return str(v))))
	for z in range(-3600, -1399, 25):
		var cells: Array[String] = [str(z)]
		for x in xs:
			cells.append("%.1f" % data.get_height(Vector3(float(x), 0, float(z))))
		f.store_line(",".join(cells))
	f.close()
	print("GRID: dumped tests/probe_u3_grid.csv")
	get_tree().quit()
