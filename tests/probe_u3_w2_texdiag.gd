# v0.9.0 Update 3 Worker 2 — texture-swap diagnostic (headless).
# Prints what apply_to_assets actually leaves in the texture slots:
# texture type, size, and whether get_image() returns data. Run:
#   godot --headless --path . res://tests/probe_u3_w2_texdiag.tscn
extends Node

func _dump(assets: Terrain3DAssets, tag: String) -> void:
	print("U3W2DIAG: --- ", tag, " ---")
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		if ta == null:
			print("U3W2DIAG: slot ", i, " NULL")
			continue
		var alb: Texture2D = ta.get_albedo_texture()
		var nrm: Texture2D = ta.get_normal_texture()
		var alb_info := "null"
		if alb != null:
			var im: Image = alb.get_image()
			alb_info = "%s %dx%d img=%s fmt=%s" % [alb.get_class(), alb.get_width(), alb.get_height(),
				"null" if im == null else "%dx%d" % [im.get_width(), im.get_height()],
				"?" if im == null else str(im.get_format())]
		var nrm_info := "null"
		if nrm != null:
			var im2: Image = nrm.get_image()
			nrm_info = "%s %dx%d img=%s" % [nrm.get_class(), nrm.get_width(), nrm.get_height(),
				"null" if im2 == null else "%dx%d" % [im2.get_width(), im2.get_height()]]
		print("U3W2DIAG: slot ", i, " ", ta.get_name(), " alb=", alb_info, " nrm=", nrm_info)

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	_dump(assets, "before (inline)")
	TextureQuality.apply_to_assets(1, assets)
	_dump(assets, "after Med swap")
	TextureQuality.apply_to_assets(0, assets)
	_dump(assets, "after High swap")
	# Also test the raw loader directly.
	var img := Image.load_from_file("res://terrain/textures/med/grass.png")
	print("U3W2DIAG: load_from_file med/grass.png -> ", "null" if img == null else "%dx%d fmt=%s" % [img.get_width(), img.get_height(), str(img.get_format())])
	print("U3W2DIAG: DONE")
	get_tree().quit()
