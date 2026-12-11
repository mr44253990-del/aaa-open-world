# v0.7.0 W1 probe: merged-template tri counts for the files this phase
# touches (houses for the city/village centre swap, jungle/fruit trees
# for the density pass). Uses PropsBuilder._merge_glb so the numbers are
# the real in-game template costs, not the raw GLB totals.
extends Node

func _ready() -> void:
	var pb := PropsBuilder.new()
	add_child(pb)
	var files := [
		["barn.glb", "height", 7.0, 0.0], ["medieval_house.glb", "height", 8.0, 0.0],
		["farmhouse.glb", "height", 8.0, 0.0], ["log_cabin.glb", "height", 7.0, 0.0],
		["houses_free.glb", "height", 9.0, 1.0], ["house_pack_8.glb", "height", 9.0, 1.0],
		["house_single.glb", "height", 8.0, 0.0], ["city_buildings.glb", "height", 15.0, 1.0],
		["autumn_house.glb", "height", 9.0, 0.0],
		["simple_low_poly_village_buildings.glb", "height", 6.0, 0.8],
		["jungle_tree.glb", "height", 18.0, 0.0],
		["banana_tree_low_poly.glb", "height", 6.0, 0.0],
		["bamboo_bush.glb", "height", 3.0, 0.0],
		["fern_grass_02.glb", "height", 0.6, 0.0],
		["oak_tree.glb", "height", 10.0, 0.0],
		["mango_tree.glb", "height", 10.0, 0.0],
		["coconut_tree.glb", "height", 9.0, 0.0],
		["bush_simple.glb", "height", 1.2, 0.0],
		["bush_buxus.glb", "height", 1.5, 0.0],
		["stylized_bush.glb", "height", 1.2, 0.0],
		["grass_pack_9_vars.glb", "height", 0.8, 1.0],
		["stylized_grass_tuft.glb", "height", 0.7, 0.0],
		["flowers_daisies.glb", "height", 0.5, 0.0],
		["birch_tree.glb", "height", 10.0, 0.0],
		["maple_tree.glb", "height", 12.0, 0.0],
		["cypress_tree.glb", "height", 12.0, 0.0],
		["pine_tree.glb", "height", 12.0, 0.0],
	]
	for f in files:
		var arr: Array = pb._merge_glb("res://assets/sketchfab/" + f[0], f[1], float(f[2]), float(f[3]), [])
		var total := 0
		for t in arr:
			total += int(t["tris"])
		print("TRIS: %s templates=%d tris_total=%d tris0=%d h0=%.1f r0=%.1f" % [
			f[0], arr.size(), total,
			int(arr[0]["tris"]) if not arr.is_empty() else -1,
			float(arr[0]["height"]) if not arr.is_empty() else -1.0,
			float(arr[0]["radius"]) if not arr.is_empty() else -1.0])
	print("TRIS: DONE")
	get_tree().quit()
