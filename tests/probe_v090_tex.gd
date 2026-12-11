# v0.9.0 Update 2 (Worker 3): dump the Terrain3D texture assets —
# name, albedo/normal present?, uv_scale, albedo_color — so the
# meadow-ground fix knows what _fixup_textures can actually change.
extends Node

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	if assets == null:
		print("TEXV090: FAIL load assets.tres")
		get_tree().quit()
		return
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		if ta == null:
			print("TEXV090: slot ", i, " NULL")
			continue
		print("TEXV090: ", ta.get_name(), " albedo=", ta.get_albedo_texture() != null,
			" normal=", ta.get_normal_texture() != null,
			" uv_scale=", ta.get_uv_scale(),
			" albedo_color=", ta.get_albedo_color(),
			" roughness=", ta.get_roughness())
	print("TEXV090: DONE")
	get_tree().quit()
