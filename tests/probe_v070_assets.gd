# v0.7.0 W1 — print the 8 terrain texture assets actually loaded from
# terrain/assets.tres (name, id, albedo_color, uv_scale, albedo mean).
extends Node

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	for idx in range(8):
		var ta: Terrain3DTextureAsset = assets.get_texture(idx)
		if ta == null:
			print("ASSET070: slot ", idx, " NULL")
			continue
		var tex: Texture2D = ta.get_albedo_texture()
		var mean := "no-tex"
		if tex != null:
			var img := tex.get_image()
			if img != null:
				var n := 0
				var sr := 0.0
				var sg := 0.0
				var sb := 0.0
				for y in range(0, img.get_height(), 32):
					for x in range(0, img.get_width(), 32):
						var c: Color = img.get_pixel(x, y)
						sr += c.r
						sg += c.g
						sb += c.b
						n += 1
				mean = "(%d,%d,%d)" % [int(sr / n * 255), int(sg / n * 255), int(sb / n * 255)]
		print("ASSET070: slot ", idx, " name=", ta.get_name(), " id=", ta.get_id(), " albedo_color=", ta.get_albedo_color(), " uv=", ta.get_uv_scale(), " rough=", ta.get_roughness(), " tex_mean=", mean)
	print("ASSET070: DONE")
	get_tree().quit()
