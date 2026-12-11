# v0.5 probe: which pine GLB carries snow-white vertex colours / textures?
extends Node

func _ready() -> void:
	for f in ["pine_tree.glb", "pine_small.glb", "handpainted_pine_tree.glb", "jungle_tree.glb", "birch_tree.glb"]:
		var glb: PackedScene = load("res://assets/sketchfab/" + f)
		var inst: Node = glb.instantiate()
		add_child(inst)
		var total := 0
		var white := 0
		var tex_names := {}
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for ch in cur.get_children():
				stack.append(ch)
			var mi := cur as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				for c in cols:
					total += 1
					if c.r > 0.85 and c.g > 0.85 and c.b > 0.85:
						white += 1
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m != null and m.albedo_texture != null:
					tex_names[m.albedo_texture.resource_path] = true
		print("SNOW: ", f, " verts=", total, " near-white verts=", white, " textures=", tex_names.keys())
		inst.free()
	print("PROBE: DONE")
	get_tree().quit()
