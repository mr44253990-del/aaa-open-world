# v0.5 probe: Terrain3DTextureAsset property list (does it have normal_texture?)
# + material albedo colours of the pine GLBs (which one is snow-tipped?).
extends Node

func _ready() -> void:
	var ta := Terrain3DTextureAsset.new()
	for p in ta.get_property_list():
		print("TEXAPI: ", p["name"], " type=", p["type"], " usage=", p["usage"])
	# pine material check
	for f in ["pine_tree.glb", "pine_small.glb", "handpainted_pine_tree.glb", "jungle_tree.glb", "banana_tree_low_poly.glb", "oak_tree.glb", "birch_tree.glb", "maple_tree.glb"]:
		var glb: PackedScene = load("res://assets/sketchfab/" + f)
		if glb == null:
			print("PINE: FAIL ", f)
			continue
		var inst: Node = glb.instantiate()
		add_child(inst)
		var mats := {}
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for ch in cur.get_children():
				stack.append(ch)
			var mi := cur as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m == null:
					m = mi.get_active_material(s) as StandardMaterial3D
				if m != null:
					var key := str(m.albedo_color)
					mats[key] = mats.get(key, 0) + 1
		print("PINE: ", f, " materials=", mats)
		inst.free()
	print("PROBE: DONE")
	get_tree().quit()
