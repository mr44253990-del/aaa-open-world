# v0.2 probe: asset albedo colours + candidate viewpoints (beach, mountain, meadow)
extends Node

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		print("PROBE: tex ", i, " ", ta.get_name(), " albedo=", ta.get_albedo_color(), " uv_scale=", ta.get_uv_scale())
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	print("PROBE: regions=", data.get_regions_active().size(), " range=", data.get_height_range())
	# Beach scan: SW coast + south strip, ground 1..3 m
	print("PROBE: --- beach candidates (h 1..3) ---")
	var found := 0
	for z in range(2400, 3950, 100):
		for x in range(-3600, 500, 100):
			var h := data.get_height(Vector3(x, 0, z))
			if h >= 1.0 and h <= 3.0:
				print("PROBE: beach x=", x, " z=", z, " h=", snappedf(h, 0.1), " zone=", ZoneLogic.zone_name(ZoneLogic.zone_at(x, z, h)))
				found += 1
				if found >= 12:
					break
		if found >= 12:
			break
	# Mountain viewpoint scan: high points with a flatter local patch, z -3600..-2000
	print("PROBE: --- mountain candidates ---")
	for p in [Vector3(0, 0, -3200), Vector3(-500, 0, -3000), Vector3(500, 0, -3400), Vector3(-1000, 0, -2600), Vector3(0, 0, -2600), Vector3(-1400, 0, -2300), Vector3(800, 0, -2800), Vector3(-200, 0, -3600), Vector3(-900, 0, -2900), Vector3(1500, 0, -3000)]:
		var h := data.get_height(p)
		var h_s := data.get_height(Vector3(p.x, 0, p.z + 60))
		var h_n := data.get_height(Vector3(p.x, 0, p.z - 60))
		print("PROBE: mtn ", p, " h=", snappedf(h, 0.1), " h+60z=", snappedf(h_s, 0.1), " h-60z=", snappedf(h_n, 0.1), " zone=", ZoneLogic.zone_name(ZoneLogic.zone_at(p.x, p.z, h)))
	# Meadow / field candidates west + north of city (plain grass texture)
	print("PROBE: --- meadow candidates ---")
	for p in [Vector3(-1000, 0, 500), Vector3(-800, 0, 1800), Vector3(-1200, 0, 900), Vector3(600, 0, -600), Vector3(-600, 0, -400), Vector3(1000, 0, 2600), Vector3(-1800, 0, 1800)]:
		var h := data.get_height(p)
		var tid: Vector3 = data.get_texture_id(p)
		print("PROBE: meadow ", p, " h=", snappedf(h, 0.1), " tex=", int(tid.x), " zone=", ZoneLogic.zone_name(ZoneLogic.zone_at(p.x, p.z, h)))
	# NPC anchor heights
	print("PROBE: --- npc anchors ---")
	for p in [Vector3(-1450, 0, 1200), Vector3(300, 0, 1520), Vector3(2880, 0, 1180), Vector3(2600, 0, 800), Vector3(2700, 0, 500), Vector3(-2350, 0, 3250), Vector3(-1200, 0, -1700), Vector3(-2500, 0, -1000), Vector3(-3200, 0, 2900), Vector3(2860, 0, 1140)]:
		var h := data.get_height(p)
		print("PROBE: npc ", p, " h=", snappedf(h, 0.1), " zone=", ZoneLogic.zone_name(ZoneLogic.zone_at(p.x, p.z, h)))
	# Herb spots around jungle centre
	print("PROBE: --- herb spots ---")
	for p in [Vector3(-2300, 0, -800), Vector3(-2700, 0, -1200), Vector3(-2400, 0, -1400), Vector3(-2800, 0, -700), Vector3(-2100, 0, -1100)]:
		var h := data.get_height(p)
		print("PROBE: herb ", p, " h=", snappedf(h, 0.1), " zone=", ZoneLogic.zone_name(ZoneLogic.zone_at(p.x, p.z, h)))
	print("PROBE: DONE")
	get_tree().quit()
