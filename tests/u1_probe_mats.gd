extends Node
func _ready() -> void:
	var glb_path := "res://assets/cars/goblin_fixed.glb"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--glb="):
			glb_path = a.trim_prefix("--glb=")
	var ps: PackedScene = load(glb_path)
	var inst: Node = ps.instantiate()
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mesh: Mesh = (n as MeshInstance3D).mesh
			if mesh == null:
				continue
			for si in mesh.get_surface_count():
				var mat: Material = mesh.surface_get_material(si)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					print("MAT node=", n.name, " surf=", si, " albedo_tex=", "null" if sm.albedo_texture == null else sm.albedo_texture.resource_path, " albedo_color=", sm.albedo_color, " metallic=", sm.metallic, " rough=", sm.roughness)
	get_tree().quit()
