# v0.8.0 W3 — rocks AABB probe: why does the peak boulder cluster
# float in mission_peak.png? Prints the RAW rocks_lowpoly.glb
# per-mesh AABBs (local offsets) AND the MERGED template AABB that
# _place_cluster actually places at (x, ground-0.1, z). If the merged
# mesh sits above its origin, every placed rock floats by that offset.
# Headless, no world build.
extends Node

func _ready() -> void:
	var pb := PropsBuilder.new()
	add_child(pb)
	# --- raw GLB: where is the geometry relative to the file origin?
	var glb: PackedScene = load(PropsBuilder.SKETCHFAB_DIR + "rocks_lowpoly.glb")
	var inst: Node = glb.instantiate()
	add_child(inst)
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != inst:
			var n3 := n as Node3D
			if n3 != null:
				xf = n3.transform * xf
			n = n.get_parent()
		var ab := (xf * mi.mesh.get_aabb())
		print("RAW: ", mi.name, " aabb pos=", ab.position, " size=", ab.size)
	inst.free()
	# --- merged template (what _place_cluster places) ---
	var arr: Array = pb._merge_glb(PropsBuilder.SKETCHFAB_DIR + "rocks_lowpoly.glb", "height", 2.0, 0.5, [])
	for t in arr:
		var m: ArrayMesh = t["mesh"]
		var ab2 := m.get_aabb()
		print("MERGED: rocks_lowpoly tris=", t["tris"], " aabb pos=", ab2.position, " size=", ab2.size, " bottom_y=", ab2.position.y, " top_y=", ab2.end.y)
	print("ROCKS_AABB: DONE")
	get_tree().quit()
