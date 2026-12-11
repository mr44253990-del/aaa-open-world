# Which skeleton bones actually drive each skinned mesh (skin bind names)?
extends Node

func _ready() -> void:
	for f in ["hiker.glb", "low_poly_queenskings_guard.glb", "old_village_granny.glb"]:
		print("SKIN: === ", f, " ===")
		var packed: PackedScene = load("res://assets/npcs/" + f)
		var inst: Node = packed.instantiate()
		add_child(inst)
		await get_tree().process_frame
		var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for ch in cur.get_children():
				stack.append(ch)
			var mi := cur as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var skin: Skin = mi.skin
			if skin == null:
				print("SKIN: ", mi.name, " NO skin (static mesh)")
				continue
			var names: Array[String] = []
			for bi in skin.get_bind_count():
				var bname: String = skin.get_bind_name(bi)
				if bname != "":
					names.append(bname)
			print("SKIN: ", mi.name, " binds=", skin.get_bind_count(), " bones=", names)
		inst.queue_free()
		await get_tree().process_frame
	print("SKIN: DONE")
	get_tree().quit()
