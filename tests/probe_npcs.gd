# v0.2 probe: NPC GLB structure — node tree, animations, skeletons,
# per-mesh AABB (global) to explain odd raw heights + the boy load failure.
# Also terrain heights at candidate mountain-base points.
extends Node

const FILES := [
	"low_poly_queenskings_guard.glb", "the_noble_craftsman.glb",
	"simple_low-poly_woman_villager.glb", "desi_villager.glb",
	"low_poly_farmer_man.glb", "fisherman_low_poly.glb", "hiker.glb",
	"the_adventurer.glb", "low-poly_cartoon_boy_character.glb",
	"old_village_granny.glb",
]

func _ready() -> void:
	for f in FILES:
		print("NPCPROBE: === ", f, " ===")
		var packed: PackedScene = load("res://assets/npcs/" + f)
		if packed == null:
			print("NPCPROBE: LOAD FAIL")
			continue
		var inst: Node = packed.instantiate()
		add_child(inst)
		await get_tree().process_frame
		_print_tree(inst, 0)
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for ch in cur.get_children():
				stack.append(ch)
			var ap := cur as AnimationPlayer
			if ap != null:
				print("NPCPROBE: AnimationPlayer ", cur.name, " anims=", ap.get_animation_list())
			var sk := cur as Skeleton3D
			if sk != null:
				var bones: Array[String] = []
				for bi in sk.get_bone_count():
					bones.append(sk.get_bone_name(bi))
				print("NPCPROBE: Skeleton ", cur.name, " bones=", bones)
			var mi := cur as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var xf: Transform3D = mi.get_global_transform()
			var ab := mi.mesh.get_aabb()
			var lmn := Vector3(1e9, 1e9, 1e9)
			var lmx := Vector3(-1e9, -1e9, -1e9)
			for corner in [ab.position, ab.position + Vector3(ab.size.x, 0, 0),
					ab.position + Vector3(0, ab.size.y, 0), ab.position + Vector3(0, 0, ab.size.z),
					ab.position + Vector3(ab.size.x, ab.size.y, 0), ab.position + Vector3(ab.size.x, 0, ab.size.z),
					ab.position + Vector3(0, ab.size.y, ab.size.z), ab.position + ab.size]:
				var p: Vector3 = xf * corner
				lmn = Vector3(minf(lmn.x, p.x), minf(lmn.y, p.y), minf(lmn.z, p.z))
				lmx = Vector3(maxf(lmx.x, p.x), maxf(lmx.y, p.y), maxf(lmx.z, p.z))
				mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
				mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
			print("NPCPROBE: mesh ", mi.name, " local_aabb=", ab, " global_min=", lmn, " global_max=", lmx, " skin=", mi.skin != null)
		print("NPCPROBE: COMBINED min=", mn, " max=", mx, " height=", snappedf(mx.y - mn.y, 0.01))
		inst.queue_free()
		await get_tree().process_frame
	# mountain base candidates
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	for p in [Vector3(0, 0, -1750), Vector3(0, 0, -1800), Vector3(-200, 0, -1800), Vector3(200, 0, -1900), Vector3(-500, 0, -2000)]:
		var h := data.get_height(p)
		print("NPCPROBE: base ", p, " h=", snappedf(h, 0.1), " zone=", ZoneLogic.zone_name(ZoneLogic.zone_at(p.x, p.z, h)))
	print("NPCPROBE: DONE")
	get_tree().quit()

func _print_tree(n: Node, depth: int) -> void:
	if depth > 3:
		return
	var pad := ""
	for i in depth:
		pad += "  "
	var extra := ""
	var n3 := n as Node3D
	if n3 != null:
		extra = " pos=" + str(n3.position) + " scale=" + str(n3.scale) + " rot=" + str(n3.rotation)
	print("NPCPROBE: ", pad, n.name, " (", n.get_class(), ")", extra)
	for ch in n.get_children():
		_print_tree(ch, depth + 1)
