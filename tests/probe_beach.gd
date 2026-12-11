# v0.6.0 Phase 1c: sample terrain heights inside the two coconut
# cluster circles that placed 0 instances, to find a working height
# window (controls: the two circles that DID place).
extends Node

func _ready() -> void:
	var tn := Terrain3D.new()
	tn.region_size = 1024
	tn.vertex_spacing = 2.0
	tn.data_directory = "res://terrain"
	add_child(tn)
	await get_tree().process_frame
	await get_tree().process_frame
	var data: Terrain3DData = tn.data
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for c in [[Vector2(-1800, 2800), 500.0, 0.5, 8.0], [Vector2(1000, 3700), 400.0, 0.5, 8.0], [Vector2(-2800, 3200), 400.0, 0.5, 8.0], [Vector2(-1700, 1200), 300.0, 1.0, 20.0]]:
		var centre: Vector2 = c[0]
		var radius: float = c[1]
		var hmin: float = c[2]
		var hmax: float = c[3]
		var ok := 0
		var mn := 1e9
		var mx := -1e9
		for i in 200:
			var x := centre.x + rng.randf_range(-radius, radius)
			var z := centre.y + rng.randf_range(-radius, radius)
			if Vector2(x - centre.x, z - centre.y).length() > radius:
				continue
			var h := data.get_height(Vector3(x, 0, z))
			if is_nan(h):
				continue
			mn = minf(mn, h)
			mx = maxf(mx, h)
			if h >= hmin and h <= hmax:
				ok += 1
		print("BEACH: centre=", centre, " r=", radius, " h[", hmin, ",", hmax, "] hits=", ok, "/200 min_h=", snappedf(mn, 0.1), " max_h=", snappedf(mx, 0.1))
	print("BEACH: DONE")
	get_tree().quit()
