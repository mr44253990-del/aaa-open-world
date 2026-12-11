extends Node

func _ready() -> void:
	print("PROBE: start")
	DirAccess.make_dir_recursive_absolute("res://terrain_probe")
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	print("PROBE: Terrain3D in tree")
	t.region_size = 64
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain_probe"
	var data: Terrain3DData = t.data
	print("PROBE: data is null? ", data == null)
	if data == null:
		print("PROBE: FAIL data null")
		get_tree().quit()
		return
	print("PROBE: data class: ", data.get_class())
	print("PROBE: region_size now: ", t.region_size)
	var img := Image.create(64, 64, false, Image.FORMAT_RH)
	for y in 64:
		for x in 64:
			var v := 10.0 if x < 32 else 20.0
			img.set_pixel(x, y, Color(v, 0, 0, 1))
	var imgs: Array[Image] = []
	imgs.resize(Terrain3DRegion.TYPE_MAX)
	imgs[Terrain3DRegion.TYPE_HEIGHT] = img
	data.import_images(imgs, Vector3(0, 0, 0), 0.0, 1.0)
	print("PROBE: RH import done, regions active: ", data.get_regions_active().size())
	for px in [Vector3(-60, 0, -60), Vector3(-60, 0, 0), Vector3(0, 0, 0), Vector3(30, 0, 0), Vector3(60, 0, 60)]:
		print("PROBE: RH get_height ", px, " = ", data.get_height(px))
	print("PROBE: height range: ", data.get_height_range())
	var img2 := Image.create(64, 64, false, Image.FORMAT_R8)
	img2.fill(Color(0.5, 0, 0, 1))
	var imgs2: Array[Image] = []
	imgs2.resize(Terrain3DRegion.TYPE_MAX)
	imgs2[Terrain3DRegion.TYPE_HEIGHT] = img2
	data.import_images(imgs2, Vector3(0, 0, 0), 0.0, 100.0)
	print("PROBE: R8 import scale100: get_height(0,0,0) = ", data.get_height(Vector3(0, 0, 0)))
	var cimg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	cimg.fill(Color(3.0/255.0, 0, 0, 1.0))
	var imgs3: Array[Image] = []
	imgs3.resize(Terrain3DRegion.TYPE_MAX)
	imgs3[Terrain3DRegion.TYPE_CONTROL] = cimg
	data.import_images(imgs3, Vector3(0, 0, 0), 0.0, 1.0)
	var px: Vector3 = Vector3(0, 0, 0)
	print("PROBE: control get_pixel(0,0,0) = ", data.get_pixel(Terrain3DRegion.TYPE_CONTROL, px))
	print("PROBE: control get_texture_id(0,0,0) = ", data.get_texture_id(px))
	data.set_control_base_id(Vector3(10, 0, 10), 5)
	print("PROBE: after set_control_base_id 5 at (10,10): get_pixel = ", data.get_pixel(Terrain3DRegion.TYPE_CONTROL, Vector3(10, 0, 10)))
	print("PROBE: get_texture_id(10,10) = ", data.get_texture_id(Vector3(10, 0, 10)))
	print("PROBE: DONE")
	get_tree().quit()
