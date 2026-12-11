# v0.2: fix Terrain3D asset albedo colours.
# The generator set albedo_color = base colour AND baked the same colour into
# the albedo texture PNG, so the shader multiplies them (0.30*0.30=0.09) and
# the whole ground renders near-black. Setting albedo_color to WHITE lets the
# (already correctly coloured, mottled) texture define the colour.
extends Node

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		print("FIXASSETS: ", ta.get_name(), " albedo ", ta.get_albedo_color(), " -> WHITE")
		ta.set_albedo_color(Color.WHITE)
	var err := ResourceSaver.save(assets, "res://terrain/assets.tres")
	print("FIXASSETS: saved err=", err)
	get_tree().quit()
