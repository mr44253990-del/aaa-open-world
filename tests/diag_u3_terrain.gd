extends Node
# Diagnostic: baked heights + control-map texture ids around the
# summit and viewpoint 2, to explain the summit dirt field, the
# blue wall (view1) and the white-out (view2).
# Run headless: /tmp/godot_bin --headless --path . res://tests/diag_u3_terrain.tscn
# Log: tests/diag_u3_terrain.log
# Texture ids: 0 grass, 1 dirt, 2 sand, 3 rock, 4 snow, 5 asphalt, 6 jungle, 7 dry grass

const SIZE := 4096
const SPACING := 2.0
const HALF := 4000.0

var _logf: FileAccess
var _data: Terrain3DData
var _cmap: Image

func _log(s: String) -> void:
	print(s)
	_logf.store_line(s)
	_logf.flush()

func _h(x: float, z: float) -> float:
	return _data.get_height(Vector3(x, 0.0, z))

func _tex(x: float, z: float) -> int:
	if _cmap == null:
		return -1
	var ti := clampi(int((x + HALF) / SPACING), 0, SIZE - 1)
	var tj := clampi(int((z + HALF) / SPACING), 0, SIZE - 1)
	var r: float = _cmap.get_pixel(ti, tj).r
	var bits: int = PackedFloat32Array([r]).to_byte_array().decode_u32(0)
	return bits & 0xFF

func _ready() -> void:
	_logf = FileAccess.open("res://tests/diag_u3_terrain.log", FileAccess.WRITE)
	var t := Terrain3D.new()
	t.region_size = 256
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	add_child(t)
	await get_tree().process_frame
	await get_tree().process_frame
	_data = t.data
	_log("DIAG: regions=%d range=%s" % [_data.get_regions_active().size(), str(_data.get_height_range())])
	var methods: Array = []
	for m in _data.get_method_list():
		if "control" in m["name"] or "texture" in m["name"]:
			methods.append(m["name"])
	_log("DIAG: control methods: %s" % str(methods))
	if _data.has_method("get_control_map"):
		_cmap = _data.get_control_map()
		_log("DIAG: control map size=%s fmt=%d" % [str(_cmap.get_size()), _cmap.get_format()])

	# (1) Sightline SOUTH from viewpoint 2 (-900,-2950): heights every 25 m.
	# Is there a bank/scarp south of the trail that would fill the frame?
	_log("DIAG: --- sightline south from viewpoint 2 (x=-900) ---")
	for z in range(-2950, -2326, 25):
		var h := _h(-900.0, float(z))
		var h2 := _h(-900.0, float(z) + 25.0)
		var grade := (h2 - h) / 25.0 * 100.0
		_log("DIAG: VP2-S z=%d h=%.1f tex=%d grade_to_next=%.1f%%" % [z, h, _tex(-900.0, float(z)), grade])

	# (2) Summit area grid: heights + texture ids (x 440..560, z -3460..-3340, step 20).
	_log("DIAG: --- summit grid (x 440..560, z -3460..-3340, step 20) h/tex ---")
	for z in range(-3460, -3321, 20):
		var row := ""
		for x in range(440, 561, 20):
			row += " %d:%.0f" % [_tex(float(x), float(z)), _h(float(x), float(z))]
		_log("DIAG: SUMMIT z=%d%s" % [z, row])

	# (3) Viewpoint 1 line (z=-2325, x -1000..-400, step 25): the blue wall is
	# on the RIGHT of the south view = WEST (x < -600).
	_log("DIAG: --- view1 line z=-2325, x -1000..-400 ---")
	for x in range(-1000, -376, 25):
		_log("DIAG: V1 x=%d h=%.1f tex=%d" % [x, _h(float(x), -2325.0), _tex(float(x), -2325.0)])

	# (4) Viewpoint 2 local grid (x -1000..-800, z -3050..-2850, step 25).
	_log("DIAG: --- viewpoint 2 grid (x -1000..-800, z -3050..-2850) h/tex ---")
	for z in range(-3050, -2826, 25):
		var row := ""
		for x in range(-1000, -776, 25):
			row += " %d:%.0f" % [_tex(float(x), float(z)), _h(float(x), float(z))]
		_log("DIAG: VP2 z=%d%s" % [z, row])

	_log("DIAG: DONE")
	get_tree().quit()
