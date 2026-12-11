# Probe bone rest transforms for the two T-posed rigs, to find the axis
# that swings the arms down.
extends Node

func _ready() -> void:
	for f in ["hiker.glb", "low_poly_queenskings_guard.glb"]:
		print("BONES: === ", f, " ===")
		var packed: PackedScene = load("res://assets/npcs/" + f)
		var inst: Node = packed.instantiate()
		add_child(inst)
		await get_tree().process_frame
		var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk == null:
			print("BONES: no skeleton")
			continue
		for bi in sk.get_bone_count():
			var bn := sk.get_bone_name(bi)
			if bn.contains("Arm") or bn.contains("Shoulder") or bn.contains("Hips") or bn.contains("Spine"):
				var rest: Transform3D = sk.get_bone_rest(bi)
				var parent := sk.get_bone_parent(bi)
				var pbn := sk.get_bone_name(parent) if parent >= 0 else "-"
				print("BONES: ", bn, " parent=", pbn, " rest_pos=", rest.origin, " rest_basis_x=", rest.basis.x, " y=", rest.basis.y, " z=", rest.basis.z)
		inst.queue_free()
		await get_tree().process_frame
	print("BONES: DONE")
	get_tree().quit()
