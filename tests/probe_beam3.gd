# v0.5 beam probe 3: the beam is a prop (beam2_c killed it), but the
# merged meshes have no resource_path, so hide by MESH AABB size:
# far-mtn 680x426x1600, cliff 295x120x320, skyline 143x60x126.
# Shots: (a) control, (b) no far-mtn, (c) no cliff, (d) no skyline,
# (e) none of the three.
extends Node

var main: Node
var world: World
var player: Player
var _hidden: Array = []

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("BEAM3: ", name, " image NULL")
		return
	img.save_png("res://screenshots/" + name + ".png")
	print("BEAM3: saved ", name)

func _hide_kind(root: Node, kind: String) -> int:
	var n := 0
	for c in root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh == null:
				continue
			var sz := mi.mesh.get_aabb().size
			var hit := false
			if kind == "farmtn" and sz.z > 1000.0:
				hit = true
			elif kind == "cliff" and sz.x > 200.0 and sz.z < 500.0:
				hit = true
			elif kind == "skyline" and sz.y < 100.0 and sz.x > 100.0 and sz.z > 100.0:
				hit = true
			if hit and mi.visible:
				mi.visible = false
				_hidden.append(mi)
				n += 1
		n += _hide_kind(c, kind)
	return n

func _unhide_all() -> void:
	for mi in _hidden:
		(mi as MeshInstance3D).visible = true
	_hidden.clear()

func _ready() -> void:
	get_tree().create_timer(420.0).timeout.connect(get_tree().quit)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	world.quality = 2
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
	world.apply_quality(2)
	await get_tree().create_timer(2.0).timeout
	player.spawn_at(Vector3(0, world.ground_height(0, 1040) + 2.0, 1040), 0.0)
	player.pitch = -0.03
	player.head.rotation.x = player.pitch
	var props_root := world.get_node("Props")
	await _shot("beam3_a_control")
	print("BEAM3: hid farmtn=", _hide_kind(props_root, "farmtn"))
	await _shot("beam3_b_nofarmtn")
	_unhide_all()
	print("BEAM3: hid cliff=", _hide_kind(props_root, "cliff"))
	await _shot("beam3_c_nocliff")
	_unhide_all()
	print("BEAM3: hid skyline=", _hide_kind(props_root, "skyline"))
	await _shot("beam3_d_noskyline")
	_unhide_all()
	_hide_kind(props_root, "farmtn")
	_hide_kind(props_root, "cliff")
	_hide_kind(props_root, "skyline")
	await _shot("beam3_e_none")
	print("BEAM3: DONE")
	get_tree().quit()
