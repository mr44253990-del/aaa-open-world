extends Node

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	print("VERIFY: regions=", data.get_regions_active().size(), " range=", data.get_height_range())
	for p in [Vector3(-1712, 0, 1200), Vector3(-1712, 0, 0), Vector3(-1900, 0, -2000), Vector3(0, 0, 1200), Vector3(-2600, 0, -600), Vector3(0, 0, -3900), Vector3(3500, 0, 3800)]:
		print("VERIFY: h", p, " = ", data.get_height(p))
	# control texture ids at zone points
	for p in [Vector3(0, 0, 1200), Vector3(2500, 0, 1000), Vector3(-2500, 0, -1000), Vector3(-2000, 0, -3200), Vector3(-3000, 0, 3300)]:
		print("VERIFY: tex", p, " = ", data.get_texture_id(p))
	print("VERIFY: DONE")
	get_tree().quit()
