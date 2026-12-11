# v0.5 AABB probe: print the MERGED template AABBs (after _merge_glb
# scaling) to find which template has a kilometre-scale wild triangle
# that renders as the pale sky beam. Headless, no world build.
extends Node

func _ready() -> void:
	var pb := PropsBuilder.new()
	add_child(pb)
	for def in PropsBuilder.PROP_DEFS:
		var arr: Array = pb._merge_glb(PropsBuilder.SKETCHFAB_DIR + def[0], def[1], float(def[2]), float(def[3]), def[4])
		for t in arr:
			var m: ArrayMesh = t["mesh"]
			var ab := m.get_aabb()
			var big := ab.size.length() > 200.0
			print("AABB: ", def[0], " size=", ab.size, " pos=", ab.position, " tris=", t["tris"], " BIG" if big else "")
	print("AABB: DONE")
	get_tree().quit()
