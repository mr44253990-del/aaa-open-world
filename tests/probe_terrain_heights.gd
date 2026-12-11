extends Node

# Lightweight terrain-height probe: load ONLY the Terrain3D data
# (no props/NPCs/streaming) and print ground heights at the car
# parking spots, the spawn, and the bridge banks/riverbed, so the
# bridge deck + approach ramps can be sized from real numbers.
# Run: godot --headless --path . res://tests/probe_terrain_heights.tscn

func _ready() -> void:
	var t := Terrain3D.new()
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	add_child(t)
	await get_tree().process_frame
	await get_tree().process_frame
	var d: Terrain3DData = t.data
	if d == null:
		print("HEIGHTS: terrain data NULL")
		get_tree().quit()
		return
	print("HEIGHTS: regions=", d.get_regions_active().size(), " range=", d.get_height_range())
	var pts := {
		"spawn(0,1050)": Vector2(0, 1050),
		"park_goblin(3.6,1024)": Vector2(3.6, 1024),
		"park_roma(-3.6,1036)": Vector2(-3.6, 1036),
		"park_porsche(3.6,1048)": Vector2(3.6, 1048),
		"park_jeep(-3.6,1060)": Vector2(-3.6, 1060),
		"road_south(0,1400)": Vector2(0, 1400),
		"road_south(0,1800)": Vector2(0, 1800),
		"road_south(0,2200)": Vector2(0, 2200),
		"road_south(0,2600)": Vector2(0, 2600),
		"ew1200_x-900": Vector2(-900, 1200),
		"ew1200_x-1200": Vector2(-1200, 1200),
		"ew1200_x-1500": Vector2(-1500, 1200),
		"bridge_east_bank(-1640,1200)": Vector2(-1640, 1200),
		"bridge_east_appr(-1646,1200)": Vector2(-1646, 1200),
		"bridge_river(-1711,1200)": Vector2(-1711, 1200),
		"bridge_west_appr(-1776,1200)": Vector2(-1776, 1200),
		"bridge_west_bank(-1780,1200)": Vector2(-1780, 1200),
		"bridge_west_far(-1850,1200)": Vector2(-1850, 1200),
		"bridge_east_far(-1600,1200)": Vector2(-1600, 1200),
	}
	for k in pts:
		var p: Vector2 = pts[k]
		var h := d.get_height(Vector3(p.x, 0, p.y))
		print("HEIGHTS: %s = %.2f" % [k, h])
	get_tree().quit()
