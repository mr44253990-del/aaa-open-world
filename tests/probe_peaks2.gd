extends Node
func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	print("PEAKS2: fine grid around peak (500,-3400), step 50: h / drop100S / drop200S")
	for z in range(-3550, -3249, 50):
		var line := "z=%d: " % z
		for x in range(300, 701, 50):
			var h: float = data.get_height(Vector3(x, 0, z))
			var h1: float = data.get_height(Vector3(x, 0, z + 100))
			var h2: float = data.get_height(Vector3(x, 0, z + 200))
			line += "(%d:%.0f/%.0f/%.0f) " % [x, h, h - h1, h - h2]
		print(line)
	print("PEAKS2: around (-500,-2900) and (0,-3100)")
	for z in [-2950, -2900, -2850, -3150, -3100, -3050]:
		var line := "z=%d: " % z
		for x in [-600, -550, -500, -450, -400, -50, 0, 50]:
			var h: float = data.get_height(Vector3(x, 0, z))
			var h1: float = data.get_height(Vector3(x, 0, z + 100))
			var h2: float = data.get_height(Vector3(x, 0, z + 200))
			line += "(%d:%.0f/%.0f/%.0f) " % [x, h, h - h1, h - h2]
		print(line)
	print("PEAKS2: DONE")
	get_tree().quit()
