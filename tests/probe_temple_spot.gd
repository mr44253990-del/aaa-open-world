# v0.6.0 Phase 1c: probe terrain heights on a grid around candidate
# temple spots, to find ~75 m of flat-enough ground for the Aztec temple.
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
	for spot in [Vector2(1200, -2600), Vector2(800, -2600), Vector2(500, -2600), Vector2(1500, -2000), Vector2(2000, -1800), Vector2(-1500, -800), Vector2(2500, 1500), Vector2(-2500, 2200)]:
		var hs: Array[float] = []
		for dx in [-35.0, 0.0, 35.0]:
			for dz in [-35.0, 0.0, 35.0]:
				hs.append(data.get_height(Vector3(spot.x + dx, 0, spot.y + dz)))
		var mn: float = hs.min()
		var mx: float = hs.max()
		print("TEMPLE: spot ", spot, " centre_h=", snappedf(data.get_height(Vector3(spot.x, 0, spot.y)), 0.1), " 70m_span min=", snappedf(mn, 0.1), " max=", snappedf(mx, 0.1), " range=", snappedf(mx - mn, 0.1))
	print("TEMPLE: DONE")
	get_tree().quit()
