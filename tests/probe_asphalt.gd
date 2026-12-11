extends Node

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	t.material = load("res://terrain/material.tres")
	t.assets = load("res://terrain/assets.tres")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.25, 0.45, 0.75)
	psm.sky_horizon_color = Color(0.95, 0.65, 0.35)
	psm.ground_horizon_color = Color(0.85, 0.6, 0.4)
	sky.sky_material = psm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -140, 0)
	sun.light_color = Color(1.0, 0.85, 0.65)
	sun.light_energy = 1.25
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 14, 1100)
	cam.rotation_degrees = Vector3(-5, 0, 0)
	cam.fov = 75
	cam.far = 9000
	cam.current = true
	add_child(cam)
	# Let the terrain texture arrays fully upload before the first shot
	var wt := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wt < 5000:
		await get_tree().process_frame
	await _shot("asphalt_normal")
	var assets: Terrain3DAssets = t.assets
	var ta: Terrain3DTextureAsset = assets.get_texture(5)
	ta.set_albedo_color(Color(1, 0, 0))
	var red_img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	red_img.fill(Color(1, 0, 0))
	ta.set_albedo_texture(ImageTexture.create_from_image(red_img))
	assets.update_texture_list()
	t.material.update()
	var wt2 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wt2 < 2000:
		await get_tree().process_frame
	await _shot("asphalt_red")
	print("ASPHALT: DONE")
	get_tree().quit()

func _shot(n: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/%s.png" % n)
	print("ASPHALT: saved ", n)
