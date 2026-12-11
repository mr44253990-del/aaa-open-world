# v0.3 debug: print Godot's bone rests + global poses for the arm chain,
# before and after the shoulder pose, to compare with the Python sim.
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://assets/npcs/low_poly_queenskings_guard_fixed.glb")
	var inst: Node = packed.instantiate()
	var holder := Node3D.new()
	holder.add_child(inst)
	add_child(holder)
	await get_tree().process_frame
	await get_tree().process_frame
	var sk := holder.find_child("Skeleton3D", true, false) as Skeleton3D
	print("BONES: count=", sk.get_bone_count())
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		if bn.contains("Shoulder") or bn.contains("Arm.l") or bn.contains("Arm.r") or bn.contains("Hand.l") or bn.contains("Hand.r") or bn.contains("Blade"):
			var rest: Transform3D = sk.get_bone_rest(bi)
			var gp: Transform3D = sk.get_bone_global_pose(bi)
			print("BONE ", bi, " ", bn, " parent=", sk.get_bone_parent(bi),
				" rest_origin=", rest.origin, " rest_euler=", rest.basis.get_euler(),
				" global_origin=", gp.origin)
	# apply pose
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		var rest: Transform3D = sk.get_bone_rest(bi)
		if bn.contains("Shoulder.l"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), -1.35), rest.origin))
		elif bn.contains("Shoulder.r"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), 1.35), rest.origin))
	await get_tree().process_frame
	print("--- AFTER POSE ---")
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		if bn.contains("Shoulder") or bn.contains("Arm.l") or bn.contains("Arm.r") or bn.contains("Hand.l") or bn.contains("Hand.r"):
			var gp: Transform3D = sk.get_bone_global_pose(bi)
			print("POSE ", bi, " ", bn, " global_origin=", gp.origin, " global_euler=", gp.basis.get_euler())
	print("BONES: DONE")
	get_tree().quit()
