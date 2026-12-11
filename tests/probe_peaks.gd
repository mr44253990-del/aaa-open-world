# v0.4 probe: heights around the mountain peak + south-drop vista score.
# Vista score for a viewpoint: ground height, and how far the terrain
# drops to the south (a viewpoint on a south-facing shoulder shows the
# valley; a point in a bowl shows only snow).
extends Node

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	print("PEAKS: peak (500,-3400) h=", data.get_height(Vector3(500, 0, -3400)))
	print("PEAKS: grid x=-1000..1500 step 250, z=-3600..-2800 step 100 (h / drop400S)")
	for z in range(-3600, -2701, 100):
		var line := "z=%d: " % z
		for x in range(-1000, 1501, 250):
			var h: float = data.get_height(Vector3(x, 0, z))
			var hs: float = data.get_height(Vector3(x, 0, z + 400))
			line += "(%d:%.0f/%.0f) " % [x, h, h - hs]
		print(line)
	print("PEAKS: DONE")
	get_tree().quit()
