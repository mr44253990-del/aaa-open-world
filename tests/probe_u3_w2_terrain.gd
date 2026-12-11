# v0.9.0 Update 3 Worker 2 — terrain-data probe (NO world build).
# 1) ASCII texture-id map around the jungle beauty spot (-2400,-1300)
#    to identify the pale "seam slab" (texture id? extent?).
# 2) Height grid around the meadow viewpoint (-1800,1800) to look for
#    a terrain spike (the giant brown boulder in the meadow shot).
# 3) Texture-id map around the meadow too.
# Run: godot --headless --path . res://tests/probe_u3_w2_terrain.tscn
extends Node

const NAMES := ["grass", "dirt", "sand", "rock", "snow", "asph", "jungle", "drygr"]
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
	print("U3W2: regions=", data.get_regions_active().size(), " range=", data.get_height_range())

	# --- 1) jungle texture map: x -2700..-1900, z -1700..-800, 25 m steps ---
	print("U3W2: jungle texture map (x -2700..-1900 L->R, z -1700 top .. -800 bottom, 25 m/char)")
	for z in range(-1700, -775, 25):
		var line := ""
		for x in range(-2700, -1875, 25):
			var tid: Vector3 = data.get_texture_id(Vector3(x, 0, z))
			var id := clampi(int(tid.x), 0, 7)
			line += GLYPH[id]
		print("U3W2: z=%d %s" % [z, line])

	# --- 2) meadow heights: x -2000..-1500, z 1600..2100, 25 m steps ---
	print("U3W2: meadow height map (x -2000..-1500, z 1600..2100, 25 m/char, H=height m)")
	var hmax := -999.0
	var hmax_at := Vector2.ZERO
	for z in range(1600, 2125, 25):
		var line := ""
		for x in range(-2000, -1475, 25):
			var h: float = data.get_height(Vector3(x, 0, z))
			if h > hmax:
				hmax = h
				hmax_at = Vector2(x, z)
			line += "%4.0f" % h
		print("U3W2: z=%d%s" % [z, line])
	print("U3W2: meadow max height ", snappedf(hmax, 0.1), " at ", hmax_at)

	# --- 3) meadow texture map ---
	print("U3W2: meadow texture map (x -2000..-1500, z 1600..2100, 25 m/char)")
	for z in range(1600, 2125, 25):
		var line := ""
		for x in range(-2000, -1475, 25):
			var tid: Vector3 = data.get_texture_id(Vector3(x, 0, z))
			line += GLYPH[clampi(int(tid.x), 0, 7)]
		print("U3W2: z=%d %s" % [z, line])

	# --- 4) river centre vs jungle path points ---
	for p in [Vector2(-2650, -1650), Vector2(-2500, -1450), Vector2(-2350, -1250), Vector2(-2200, -1080), Vector2(-2050, -950)]:
		var cx := -1900.0 + 500.0 * sin(p.y / 1400.0) + 250.0 * sin(p.y / 520.0 + 1.7)
		var h: float = data.get_height(Vector3(p.x, 0, p.y))
		var tid: Vector3 = data.get_texture_id(Vector3(p.x, 0, p.y))
		print("U3W2: path ", p, " river_cx=", snappedf(cx, 1), " dist=", snappedf(absf(p.x - cx), 1), " h=", snappedf(h, 1), " tex=", NAMES[clampi(int(tid.x), 0, 7)])
	print("U3W2: DONE")
	get_tree().quit()
