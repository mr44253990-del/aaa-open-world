# v1.0.0 Update 1 (W2) — probe: does a GLB scene still load its textures
# after its loose extracted PNGs (+ .import files) are deleted?
# Loads res://assets/sketchfab/banana_plant.glb, instantiates it, walks all
# MeshInstance3D nodes and reports material albedo textures (null vs loaded).
# Usage: /tmp/godot471 --headless --path . res://tests/u1_probe_glb.tscn
# Log: tests/u2a_probe_glb.log
extends Node

func _ready() -> void:
	var logf := FileAccess.open("res://tests/u2a_probe_glb.log", FileAccess.WRITE)
	var lines: Array[String] = []
	var glb_path := "res://assets/sketchfab/banana_plant.glb"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--glb="):
			glb_path = a.trim_prefix("--glb=")
	lines.append("PROBE: glb=" + glb_path)
	var ps: PackedScene = load(glb_path)
	if ps == null:
		lines.append("PROBE: FAIL scene is null")
	else:
		lines.append("PROBE: scene loaded ok")
		var inst: Node = ps.instantiate()
		var meshes := 0
		var mats := 0
		var with_tex := 0
		var null_tex := 0
		var sample_paths: Array[String] = []
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is MeshInstance3D:
				meshes += 1
				var mi := n as MeshInstance3D
				var mesh: Mesh = mi.mesh
				if mesh == null:
					continue
				for si in mesh.get_surface_count():
					var mat: Material = mesh.surface_get_material(si)
					if mat == null:
						continue
					mats += 1
					if mat is StandardMaterial3D:
						var sm := mat as StandardMaterial3D
						var tex: Texture2D = sm.albedo_texture
						if tex == null:
							null_tex += 1
						else:
							with_tex += 1
							if sample_paths.size() < 3:
								sample_paths.append(tex.resource_path)
		lines.append("PROBE: meshes=%d materials=%d with_albedo_tex=%d null_albedo_tex=%d" % [meshes, mats, with_tex, null_tex])
		for p in sample_paths:
			lines.append("PROBE: sample tex path: " + p)
		if mats > 0 and null_tex == 0:
			lines.append("PROBE: RESULT TEXTURES_OK")
		elif mats > 0:
			lines.append("PROBE: RESULT TEXTURES_MISSING")
		else:
			lines.append("PROBE: RESULT NO_MATERIALS")
	for l in lines:
		print(l)
		logf.store_line(l)
	logf.close()
	get_tree().quit()
