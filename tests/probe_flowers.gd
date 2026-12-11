# v0.3b debug: build the meadow chunk (2,5) directly and count verts by
# colour — are the new add_flower() heads actually in the mesh?
extends Node

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	var mi := VegetationBuilder.build_chunk(2, 5, data, 1.0)
	if mi == null:
		print("FLOWERS: chunk build returned null")
		get_tree().quit()
		return
	var mesh: ArrayMesh = mi.mesh
	var arr: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	print("FLOWERS: chunk(2,5) verts=", verts.size())
	var pink := 0
	var yellow := 0
	var white := 0
	var purple := 0
	var stem := 0
	var grass := 0
	for i in cols.size():
		var c: Color = cols[i]
		if c.r > 0.9 and c.g > 0.35 and c.g < 0.55 and c.b > 0.55 and c.b < 0.75:
			pink += 1
		elif c.r > 0.9 and c.g > 0.75 and c.b < 0.35:
			yellow += 1
		elif c.r > 0.9 and c.g > 0.9 and c.b > 0.85:
			white += 1
		elif c.r > 0.7 and c.r < 0.8 and c.g > 0.4 and c.g < 0.5 and c.b > 0.85:
			purple += 1
		elif c.r > 0.15 and c.r < 0.25 and c.g > 0.5 and c.g < 0.6 and c.b < 0.25:
			stem += 1
	print("FLOWERS: pink=", pink, " yellow=", yellow, " white=", white, " purple=", purple, " stem-green=", stem)
	print("FLOWERS: DONE")
	get_tree().quit()
