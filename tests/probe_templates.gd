# v0.4 diagnostic: merge every newly copied GLB with PropsBuilder._merge_glb
# and print template count / total tris / height / radius, so the realism
# round can pick light, good-looking trees/grass/houses (phone tri budget).
extends Node

const CANDS := [
	["birch_tree.glb", "height", 10.0, 0.0],
	["cypress_tree.glb", "height", 12.0, 0.0],
	["sakura_tree.glb", "height", 9.0, 0.0],
	["maple_tree.glb", "height", 12.0, 0.0],
	["oak_tree.glb", "height", 10.0, 0.0],
	["oak_trees.glb", "height", 12.0, 1.0],
	["pine_small.glb", "height", 10.0, 0.0],
	["pine_tree.glb", "height", 12.0, 0.0],
	["pine_tree_big.glb", "height", 14.0, 0.0],
	["tree_unknown.glb", "height", 12.0, 0.0],
	["palm_tree2.glb", "height", 8.0, 0.0],
	["realistic_grass.glb", "height", 0.7, 0.0],
	["tuft_of_grass.glb", "height", 0.8, 0.0],
	["grass_pack_9_vars.glb", "height", 0.8, 1.0],
	["grass_pack_pbr.glb", "height", 0.8, 1.0],
	["stylised_grass_cover.glb", "length", 2.0, 0.0],
	["grass_patches.glb", "height", 1.0, 0.0],
	["grass_pack_4pcs.glb", "height", 0.6, 0.5],
	["grass_pack_small.glb", "height", 0.6, 0.5],
	["wildflower_bouquet.glb", "height", 0.9, 0.0],
	["flowers_daisies.glb", "height", 0.5, 0.0],
	["flower_single.glb", "height", 0.6, 0.0],
	["flowers_bunch.glb", "height", 0.7, 0.0],
	["house_pack_8.glb", "height", 9.0, 1.0],
	["houses_free.glb", "height", 9.0, 1.0],
	["city_buildings.glb", "height", 15.0, 1.0],
	["house_single.glb", "height", 8.0, 0.0],
	["bush_simple.glb", "height", 1.2, 0.0],
	["bush_buxus.glb", "height", 1.5, 0.0],
	["bush_stylized.glb", "height", 1.2, 0.0],
	["snake_plant.glb", "height", 0.8, 0.0],
	["rocks_lowpoly.glb", "height", 2.0, 0.5],
	["street_lights.glb", "height", 6.0, 1.0],
]

func _ready() -> void:
	var pb := PropsBuilder.new()
	add_child(pb)
	for c in CANDS:
		var arr: Array = pb._merge_glb("res://assets/sketchfab/" + c[0], c[1], float(c[2]), float(c[3]), [])
		var tris := 0
		var hs := ""
		for t in arr:
			tris += int(t["tris"])
			hs += "h=%.1f r=%.1f tris=%d | " % [float(t["height"]), float(t["radius"]), int(t["tris"])]
		print("TEMPLATE: ", c[0], " templates=", arr.size(), " total_tris=", tris, " ", hs)
	print("TEMPLATE: DONE")
	get_tree().quit()
