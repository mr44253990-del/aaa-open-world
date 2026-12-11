# v0.6.0 Phase 2 diagnostic: list every MeshInstance3D node name + world
# AABB inside the jungle-village house GLBs, to find the white circular
# disc platforms under the huts and the big grey slab in the jungle shot.
# Also renders each file's merged template from above (top-down) so a
# flat platform/disc is visible as a shape.
extends Node

const FILES := [
	"autumn_house.glb",
	"simple_low_poly_village_buildings.glb",
	"log_cabin.glb",
	"farmhouse.glb",
]

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots/probe_v060")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.75, 0.90)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.95, 0.95, 0.95)
	e.ambient_light_energy = 1.15
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	cam.current = true
	for f in FILES:
		var glb: PackedScene = load("res://assets/sketchfab/" + f)
		if glb == null:
			print("DISCS: FAIL load ", f)
			continue
		var inst: Node = glb.instantiate()
		add_child(inst)
		await get_tree().process_frame
		# list meshes with world AABB + vertex colour/material albedo
		var stack: Array[Node] = [inst]
		var n := 0
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for ch in cur.get_children():
				stack.append(ch)
			var mi := cur as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			n += 1
			var xf := Transform3D.IDENTITY
			var node: Node = mi
			while node != null and node != inst:
				var n3 := node as Node3D
				if n3 != null:
					xf = n3.transform * xf
				node = node.get_parent()
			var ab := mi.mesh.get_aabb()
			var mn: Vector3 = xf * ab.position
			var mx: Vector3 = xf * (ab.position + ab.size)
			# world-space AABB corners (rotation may skew it, corners give the true box)
			var wmn := Vector3(1e9, 1e9, 1e9)
			var wmx := Vector3(-1e9, -1e9, -1e9)
			for corner in [ab.position, ab.position + Vector3(ab.size.x, 0, 0), ab.position + Vector3(0, ab.size.y, 0), ab.position + Vector3(0, 0, ab.size.z), ab.position + Vector3(ab.size.x, ab.size.y, 0), ab.position + Vector3(ab.size.x, 0, ab.size.z), ab.position + Vector3(0, ab.size.y, ab.size.z), ab.position + ab.size]:
				var p: Vector3 = xf * corner
				wmn = Vector3(minf(wmn.x, p.x), minf(wmn.y, p.y), minf(wmn.z, p.z))
				wmx = Vector3(maxf(wmx.x, p.x), maxf(wmx.y, p.y), maxf(wmx.z, p.z))
			var mat_desc := "?"
			for s in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
				if m != null:
					var tex := "notex"
					if m.albedo_texture != null:
						tex = m.albedo_texture.resource_path.get_file()
					mat_desc = "albedo=%s tex=%s" % [str(m.albedo_color), tex]
					break
			print("DISCS: %s | node='%s' tris~%d size=(%.1f,%.1f,%.1f) y=[%.2f..%.2f] %s" % [
				f, String(mi.name), mi.mesh.get_faces().size() / 3,
				wmx.x - wmn.x, wmx.y - wmn.y, wmx.z - wmn.z, wmn.y, wmx.y, mat_desc])
		print("DISCS: ", f, " mesh nodes=", n)
		# top-down render of the merged template (flat platforms show up)
		var pb := PropsBuilder.new()
		add_child(pb)
		var arr: Array = pb._merge_glb("res://assets/sketchfab/" + f, "height", 8.0, 0.0, [])
		if not arr.is_empty():
			var t: Dictionary = arr[0]
			var mi2 := MeshInstance3D.new()
			mi2.mesh = t["mesh"]
			add_child(mi2)
			var r := float(t["radius"])
			cam.look_at_from_position(Vector3(0, r * 2.5 + 12.0, 0.01), Vector3(0, 0, 0))
			await get_tree().process_frame
			await get_tree().process_frame
			await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			img.save_png("res://screenshots/probe_v060/top_%s.png" % f.replace(".glb", ""))
			print("DISCS: top shot saved for ", f)
			mi2.queue_free()
		pb.queue_free()
		inst.queue_free()
		await get_tree().process_frame
	print("DISCS: DONE")
	get_tree().quit()
