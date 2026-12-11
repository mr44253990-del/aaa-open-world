# Guard arm bone global positions before/after the composed shoulder pose.
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://assets/npcs/low_poly_queenskings_guard.glb")
	var inst: Node = packed.instantiate()
	add_child(inst)
	await get_tree().process_frame
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	var watch := ["Shoulder.l_17", "Arm.l_16", "Hand.l_15", "Finger.l_9",
		"Shoulderblade.l_18", "Bone.005_31", "Shoulder.r_29", "Arm.r_28", "Hand.r_27"]
	print("GP: BEFORE")
	for bn in watch:
		var bi := sk.find_bone(bn)
		var g := sk.get_bone_global_pose(bi)
		print("GP: ", bn, " pos=", g.origin, " +Y=", g.basis * Vector3(0, 1, 0))
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		var rest: Transform3D = sk.get_bone_rest(bi)
		if bn.contains("Shoulder.l"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), -1.35), rest.origin))
		elif bn.contains("Shoulder.r"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), 1.35), rest.origin))
	await get_tree().process_frame
	print("GP: AFTER")
	for bn in watch:
		var bi := sk.find_bone(bn)
		var g := sk.get_bone_global_pose(bi)
		print("GP: ", bn, " pos=", g.origin, " +Y=", g.basis * Vector3(0, 1, 0))
	print("GP: DONE")
	get_tree().quit()
