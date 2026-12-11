# v0.5 beam probe 4: beam3_b hid 7 meshes (far-mtn x3, roofs, city
# blocks, lamps, cars) and the beam vanished; far-mtn alone is now
# removed and the beam PERSISTS, so it is one of the other four.
# Hide each by mesh AABB: roofs 6062x3920, city-blocks 1828x2428,
# lamps 18x10x2160, cars 18x5x1984. Shots: control, no-roofs,
# no-blocks, no-lamps, no-cars.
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
		print("BEAM4: ", name, " image NULL")
		return
	img.save_png("res://screenshots/" + name + ".png")
	print("BEAM4: saved ", name)

func _hide_aabb(root: Node, pred: Callable) -> int:
	var n := 0
	for c in root.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null and mi.visible and pred.call(mi.mesh.get_aabb().size):
				mi.visible = false
				_hidden.append(mi)
				n += 1
		n += _hide_aabb(c, pred)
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
	await _shot("beam4_a_control")
	print("BEAM4: hid roofs=", _hide_aabb(props_root, func(sz: Vector3) -> bool: return sz.x > 5000.0))
	await _shot("beam4_b_noroofs")
	_unhide_all()
	print("BEAM4: hid blocks=", _hide_aabb(props_root, func(sz: Vector3) -> bool: return sz.x > 1000.0 and sz.x < 5000.0 and sz.z > 2000.0))
	await _shot("beam4_c_noblocks")
	_unhide_all()
	print("BEAM4: hid lamps=", _hide_aabb(props_root, func(sz: Vector3) -> bool: return sz.x < 50.0 and sz.y > 8.0 and sz.z > 2000.0))
	await _shot("beam4_d_nolamps")
	_unhide_all()
	print("BEAM4: hid cars=", _hide_aabb(props_root, func(sz: Vector3) -> bool: return sz.x < 50.0 and sz.y < 8.0 and sz.z > 1500.0))
	await _shot("beam4_e_nocars")
	print("BEAM4: DONE")
	get_tree().quit()
