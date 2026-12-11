# Does set_bone_pose_rotation actually stick? Print pose + global pose
# before/after, in and out of the tree.
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://assets/npcs/hiker.glb")
	var inst: Node = packed.instantiate()
	add_child(inst)
	await get_tree().process_frame
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	var bi: int = sk.find_bone("mixamorig_LeftShoulder_010")
	print("POSE: shoulder idx=", bi)
	var g0: Transform3D = sk.get_bone_global_pose(bi)
	print("POSE: before rest=", sk.get_bone_rest(bi).basis.get_euler(), " pose=", sk.get_bone_pose(bi).basis.get_euler(), " global=", g0.basis.get_euler())
	sk.set_bone_pose_rotation(bi, Quaternion(Vector3(1, 0, 0), 1.35))
	print("POSE: after set getter pose=", sk.get_bone_pose(bi).basis.get_euler(), " global=", sk.get_bone_global_pose(bi).basis.get_euler())
	await get_tree().process_frame
	print("POSE: +1 frame global=", sk.get_bone_global_pose(bi).basis.get_euler())
	# Also try set_bone_pose with a full transform (rest * rotation).
	var rest: Transform3D = sk.get_bone_rest(bi)
	var nt := Transform3D(Basis(Vector3(1, 0, 0), 1.35) * rest.basis, rest.origin)
	sk.set_bone_pose(bi, nt)
	print("POSE: after set_bone_pose(rest*rot) global=", sk.get_bone_global_pose(bi).basis.get_euler())
	await get_tree().process_frame
	print("POSE: +1 frame global=", sk.get_bone_global_pose(bi).basis.get_euler())
	print("POSE: DONE")
	# Out-of-tree test: set the pose BEFORE adding to the tree (as the
	# model viewer does), then add and check whether it survived.
	var packed2: PackedScene = load("res://assets/npcs/hiker.glb")
	var inst2: Node = packed2.instantiate()
	var sk2 := inst2.find_child("Skeleton3D", true, false) as Skeleton3D
	var bi2: int = sk2.find_bone("mixamorig_LeftShoulder_010")
	sk2.set_bone_pose_rotation(bi2, Quaternion(Vector3(1, 0, 0), 1.35))
	print("POSE2: set out-of-tree getter=", sk2.get_bone_pose(bi2).basis.get_euler())
	add_child(inst2)
	await get_tree().process_frame
	print("POSE2: after add_child getter=", sk2.get_bone_pose(bi2).basis.get_euler(), " global=", sk2.get_bone_global_pose(bi2).basis.get_euler())
	await get_tree().process_frame
	print("POSE2: +1 frame getter=", sk2.get_bone_pose(bi2).basis.get_euler(), " global=", sk2.get_bone_global_pose(bi2).basis.get_euler())
	print("POSE2: DONE")
	get_tree().quit()
