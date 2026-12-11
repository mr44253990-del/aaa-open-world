extends Node

# Recolor ALL 8 terrain textures BEFORE the terrain is created, then render
# an aerial view of the whole map. The color each zone shows reveals the
# exact control-id -> texture mapping.
const COLORS := [
	Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 0),
	Color(1, 0, 1), Color(0, 1, 1), Color(1, 1, 1), Color(1, 0.5, 0),
]

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	for i in 8:
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		ta.set_albedo_color(COLORS[i])
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(COLORS[i])
		ta.set_albedo_texture(ImageTexture.create_from_image(img))
	assets.update_texture_list()
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	t.material = load("res://terrain/material.tres")
	t.assets = assets
	t.material.update()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.25, 0.45, 0.75)
	psm.sky_horizon_color = Color(0.95, 0.65, 0.35)
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_color = Color(1, 1, 1)
	sun.light_energy = 1.3
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2500, 2500)
	cam.rotation_degrees = Vector3(-45, 0, 0)
	cam.fov = 70
	cam.far = 12000
	cam.current = true
	add_child(cam)
	var wt := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wt < 5000:
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/colormap_aerial.png")
	print("COLORMAP: saved. Expected: city=cyan(5) jungle=white(6) village=orange(7) mountain=yellow(3)/magenta(4) coast=blue(2)")
	get_tree().quit()
