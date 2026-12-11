# v0.9.0 Update 2 (Worker 3): merge the 7 new tree GLBs from
# sess-3765608656 and print template count / total tris / height /
# radius, so placement can pick light, good-looking trees (phone tri
# budget). Same pattern as tests/probe_templates.gd (v0.4).
extends Node

const CANDS := [
	["palm_tree_v090.glb", "height", 9.0, 0.0],
	["tropical_palm_tree.glb", "height", 9.0, 0.0],
	["banyan_tree.glb", "height", 18.0, 0.0],
	["willow_tree.glb", "height", 12.0, 0.0],
	["banana_plant.glb", "height", 6.0, 0.0],
	["pine_tree_v090.glb", "height", 12.0, 0.0],
	["cherry_blossom_tree.glb", "height", 9.0, 0.0],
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
		print("TEMPLATE_V090: ", c[0], " templates=", arr.size(), " total_tris=", tris, " ", hs)
	print("TEMPLATE_V090: DONE")
	get_tree().quit()
