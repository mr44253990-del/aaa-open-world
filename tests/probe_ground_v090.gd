# Verifier ground-height probe: is the objective beacon (placed at the
# mission def's raw y=0) buried under the terrain? Prints terrain
# height at the beacon target and at several reach-mission spots.
# Headless run: no rendering, log only.
extends Node

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	await get_tree().process_frame
	await get_tree().process_frame
	var data: Terrain3DData = t.data
	var spots := {
		"High Pass beacon (-1000,-2800)": Vector2(-1000, -2800),
		"Mountain Peak (500,-3400)": Vector2(500, -3400),
		"city centre (0,1200)": Vector2(0, 1200),
		"city ped spot (-892,2385)": Vector2(-892, 2385),
		"beach (-1750,2880)": Vector2(-1750, 2880),
		"beach Maya (-1787,2692)": Vector2(-1787, 2692),
		"village pond (2900,1200)": Vector2(2900, 1200),
		"jungle path (-2500,-1450)": Vector2(-2500, -1450),
		"river near bridge (-1713,1200)": Vector2(-1713, 1200),
	}
	for k in spots:
		var p: Vector2 = spots[k]
		var h := data.get_height(Vector3(p.x, 0, p.y))
		print("GROUND: ", k, " height=", h, " (beacon beam spans y 0..8, label y 8)")
	print("GROUND: DONE")
	get_tree().quit()
