# v0.9.0 Update 2 (Worker 3): verify placement WITHOUT the full world
# (world.gd is mid-edit by the sky worker — this probe loads only
# Terrain3D data + PropsBuilder + VegetationBuilder). Prints:
#  - per-label instance counts for the 6 new trees
#  - dirt-road ("path" bucket) quad counts
#  - total prop stats (instances / tris / nodes)
#  - vegetation chunk tris + meadow grass colour buckets (patchiness)
extends Node

func _mesh_tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var arrs: Array = m.surface_get_arrays(s)
		var idx: PackedInt32Array = arrs[Mesh.ARRAY_INDEX]
		var vx: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		n += (idx.size() if not idx.is_empty() else vx.size()) / 3
	return n

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	print("VERIFY_V090: terrain regions=", data.get_regions_active().size())
	var pb := PropsBuilder.new()
	add_child(pb)
	var root := pb.build_all(data, 2) # High
	root.queue_free()
	# --- new-tree instance counts from the buckets ---
	var labels := ["palm_tree_v090.glb", "tropical_palm_tree.glb", "willow_tree.glb",
		"banana_plant.glb", "pine_tree_v090.glb", "cherry_blossom_tree.glb"]
	var counts := {}
	for l in labels:
		counts[l] = 0
	for key in pb._mm_buckets.keys():
		var parts := (key as String).split("|")
		var lab: String = parts[0]
		if counts.has(lab):
			counts[lab] = int(counts[lab]) + (pb._mm_buckets[key]["xfs"] as Array).size()
	# cherry is the only new species placed via _inst: count instances
	# whose mesh == the cherry template mesh.
	var cherry_mesh: Mesh = (pb.templates["cherry_blossom_tree.glb"] as Array)[0]["mesh"]
	var cherry_n := 0
	for key in pb._inst_buckets.keys():
		for rec in pb._inst_buckets[key]:
			if (rec["template"] as Dictionary)["mesh"] == cherry_mesh:
				cherry_n += 1
	counts["cherry_blossom_tree.glb"] = cherry_n
	for l in labels:
		print("VERIFY_V090: tree ", l, " instances=", counts[l])
	# --- dirt-road path buckets ---
	var path_quads := 0
	var path_keys := 0
	for key in pb._mesh_buckets.keys():
		if (key as String).begins_with("path|"):
			path_keys += 1
			var mb: VegetationBuilder.MeshBuilder = pb._mesh_buckets[key]
			path_quads += mb.indices.size() / 3
	print("VERIFY_V090: path buckets=", path_keys, " path quads=", path_quads)
	var stats := pb.total_prop_stats()
	print("VERIFY_V090: props total instances=", stats["instances"], " tris=", stats["tris"], " nodes=", stats["nodes"])
	# --- vegetation chunks: meadow (2,5), jungle (1,2), city (4,5) ---
	for c in [Vector2i(2, 5), Vector2i(1, 2), Vector2i(4, 5)]:
		var veg := VegetationBuilder.build_chunk(c.x, c.y, data, 1.0)
		if veg == null:
			print("VERIFY_V090: veg chunk ", c, " NULL")
			continue
		var tris := _mesh_tris(veg.mesh)
		print("VERIFY_V090: veg chunk ", c, " tris=", tris)
		if c == Vector2i(2, 5):
			# meadow colour buckets: dry straw / dark green / mid green
			var arrs: Array = veg.mesh.surface_get_arrays(0)
			var cols: PackedColorArray = arrs[Mesh.ARRAY_COLOR]
			var dry := 0
			var dark := 0
			var mid := 0
			for col in cols:
				if col.r > 0.38 and col.g > 0.40 and col.b < 0.25:
					dry += 1
				elif col.g < 0.40 and col.r < 0.25:
					dark += 1
				elif col.g > 0.20:
					mid += 1
			print("VERIFY_V090: meadow grass verts dry=", dry, " dark=", dark, " mid=", mid, " total_coloured=", cols.size())
	print("VERIFY_V090: DONE")
	get_tree().quit()
