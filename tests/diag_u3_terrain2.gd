extends Node
# Diagnostic 2: control-map BASE texture ids (get_control_base_id) on the
# summit grid, the view1 line and the viewpoint-2 grid.
# Ids: 0 grass, 1 dirt, 2 sand, 3 rock, 4 snow, 5 asphalt, 6 jungle, 7 dry grass
# Log: tests/diag_u3_terrain2.log

var _logf: FileAccess
var _data: Terrain3DData

func _log(s: String) -> void:
	print(s)
	_logf.store_line(s)
	_logf.flush()

func _tex(x: float, z: float) -> int:
	return _data.get_control_base_id(Vector3(x, 0.0, z))

func _h(x: float, z: float) -> float:
	return _data.get_height(Vector3(x, 0.0, z))

func _ready() -> void:
	_logf = FileAccess.open("res://tests/diag_u3_terrain2.log", FileAccess.WRITE)
	var t := Terrain3D.new()
	t.region_size = 256
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	add_child(t)
	await get_tree().process_frame
	await get_tree().process_frame
	_data = t.data
	_log("DIAG2: regions=%d" % _data.get_regions_active().size())

	_log("DIAG2: --- summit grid (x 440..560 step 20, z -3460..-3340 step 20) tex:h ---")
	for z in range(-3460, -3321, 20):
		var row := ""
		for x in range(440, 561, 20):
			row += " %d:%.0f" % [_tex(float(x), float(z)), _h(float(x), float(z))]
		_log("DIAG2: SUMMIT z=%d%s" % [z, row])

	_log("DIAG2: --- view1 line z=-2325, x -1000..-400 step 25 ---")
	for x in range(-1000, -376, 25):
		_log("DIAG2: V1 x=%d h=%.1f tex=%d" % [x, _h(float(x), -2325.0), _tex(float(x), -2325.0)])

	_log("DIAG2: --- viewpoint 2 grid (x -1000..-800 step 25, z -3050..-2850 step 25) tex:h ---")
	for z in range(-3050, -2826, 25):
		var row := ""
		for x in range(-1000, -776, 25):
			row += " %d:%.0f" % [_tex(float(x), float(z)), _h(float(x), float(z))]
		_log("DIAG2: VP2 z=%d%s" % [z, row])

	# Trail centreline texture check: every 10th centreline sample.
	_log("DIAG2: --- trail centreline tex (every 20th sample) ---")
	var f := FileAccess.open("res://tests/trail_waypoints.txt", FileAccess.READ)
	var i := 0
	var counts := {}
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line == "":
			continue
		var p := line.split(" ")
		if p.size() < 2:
			continue
		if i % 20 == 0:
			var tx := _tex(float(p[0]), float(p[1]))
			counts[tx] = counts.get(tx, 0) + 1
			_log("DIAG2: TRAIL i=%d (%s,%s) h=%.1f tex=%d" % [i, p[0], p[1], _h(float(p[0]), float(p[1])), tx])
		i += 1
	_log("DIAG2: centreline tex counts (every 20th): %s" % str(counts))

	_log("DIAG2: DONE")
	get_tree().quit()
