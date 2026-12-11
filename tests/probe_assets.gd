extends Node

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	print("ASSETS: count=", assets.get_texture_count())
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		var tex = ta.get_albedo_texture() if ta != null else null
		print("ASSETS: slot ", i, " name=", ta.get_name() if ta != null else "null", " id=", ta.get_id() if ta != null else -1, " color=", ta.get_albedo_color() if ta != null else "null", " tex_null=", tex == null, " uv_scale=", ta.get_uv_scale() if ta != null else 0.0)
	var mat: Terrain3DMaterial = load("res://terrain/material.tres")
	print("MAT: auto_shader=", mat.get_auto_shader(), " texture_filtering=", mat.get_texture_filtering())
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	t.material = mat
	t.assets = assets
	var data: Terrain3DData = t.data
	for p in [Vector3(0, 0, 1100), Vector3(500, 0, 1500), Vector3(-2500, 0, -1000), Vector3(2500, 0, 1000)]:
		print("ASSETS: control ", p, " = ", data.get_pixel(Terrain3DRegion.TYPE_CONTROL, p))
	print("ASSETS: DONE")
	get_tree().quit()
