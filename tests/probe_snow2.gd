# v0.5 probe: snow/rock coverage in the mountain zone + drygrass cells near the village check point.
extends Node

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	# mountain zone sample: count texture ids over the far north band
	var counts := {}
	var snow_h := 0
	var tot := 0
	for zi in range(-3900, -2300, 100):
		for xi in range(-3000, 3001, 100):
			var h := data.get_height(Vector3(xi, 0, zi))
			if is_nan(h):
				continue
			var tid := int(data.get_texture_id(Vector3(xi, 0, zi)).x)
			counts[tid] = counts.get(tid, 0) + 1
			tot += 1
			if h > 400.0 and tid == 4:
				snow_h += 1
	print("SNOWPROBE: mountain band texture counts (0 grass,3 rock,4 snow,6 jungle)=", counts, " total=", tot, " snow-above-400=", snow_h)
	for p in [Vector3(0, 0, -3900), Vector3(-1000, 0, -3900), Vector3(1000, 0, -3900), Vector3(0, 0, -3700), Vector3(500, 0, -3400), Vector3(-500, 0, -3500)]:
		var hx0 := data.get_height(Vector3(p.x - 20, 0, p.z))
		var hx1 := data.get_height(Vector3(p.x + 20, 0, p.z))
		var hz0 := data.get_height(Vector3(p.x, 0, p.z - 20))
		var hz1 := data.get_height(Vector3(p.x, 0, p.z + 20))
		var ws := Vector2((hx1 - hx0) / 40.0, (hz1 - hz0) / 40.0).length()
		print("SNOWPROBE: ", p, " h=", data.get_height(p), " tex=", int(data.get_texture_id(p).x), " wslope=", ws)
	# village: find drygrass cells near (2400,840)
	for dz in range(-60, 61, 15):
		for dx in range(-60, 61, 15):
			var p2 := Vector3(2400 + dx, 0, 840 + dz)
			if int(data.get_texture_id(p2).x) == 7:
				print("SNOWPROBE: village drygrass cell at ", p2)
				get_tree().quit()
				return
	print("SNOWPROBE: no drygrass cell within 60 m of (2400,840)")
	get_tree().quit()
