# v0.9.0 Update 1 — house template AABB probe: the floating-houses
# fix sinks each house to the LOWEST terrain height under its
# footprint, so I need each house template's real footprint (merged
# AABB size at scale 1) to size the sampling radius. Prints the
# merged AABB for every house/building template.
# Headless, no world build.
extends Node

const HOUSE_FILES := [
	["houses_free.glb", "height", 9.0, 1.0],
	["house_pack_8.glb", "height", 9.0, 1.0],
	["house_single.glb", "height", 8.0, 0.0],
	["medieval_house.glb", "height", 9.0, 0.0],
	["farmhouse.glb", "height", 9.0, 0.0],
	["autumn_house.glb", "height", 9.0, 0.0],
	["simple_low_poly_village_buildings.glb", "height", 6.0, 0.8],
	["city_buildings.glb", "height", 15.0, 1.0],
	["low_poly_-_soviet__apartment_building_8k.glb", "height", 18.0, 0.0],
	["low_poly_night_city_building_skyline.glb", "height", 60.0, 0.0],
	["asian_shop_pack_free_gameready.glb", "height", 7.0, 0.0],
	["low_poly__school_building.glb", "height", 12.0, 0.0],
	["mosque_low_poly.glb", "height", 20.0, 0.0],
	["barn.glb", "height", 9.0, 0.0],
	["log_cabin.glb", "height", 9.0, 0.0],
]

func _ready() -> void:
	var pb := PropsBuilder.new()
	add_child(pb)
	for def in HOUSE_FILES:
		var arr: Array = pb._merge_glb(PropsBuilder.SKETCHFAB_DIR + def[0], def[1], float(def[2]), float(def[3]), [])
		for t in arr:
			var m: ArrayMesh = t["mesh"]
			var ab := m.get_aabb()
			print("HOUSE_AABB: ", def[0], " size=", ab.size, " pos=", ab.position, " tris=", t["tris"])
	print("HOUSE_AABB: DONE")
	get_tree().quit()
