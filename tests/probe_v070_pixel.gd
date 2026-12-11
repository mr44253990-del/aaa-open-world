# v0.7.0 W1 — terrain pixel probe WITHOUT overriding albedo colours:
# renders the real v0.7.0 textures under a controlled environment
# (white ambient, linear tonemap, no fog, top-down sun) and samples
# the centre pixel at 5 known points + prints the control value.
# Tells whether the white/grey terrain in the game shots is the
# texture assets (broken here too) or the game's env/fog (fine here).
extends Node

const POINTS := [
	["city street (expect asphalt ~0.34,0.32,0.28)", Vector3(0, 0, 1200)],
	["jungle (expect jungle green ~0.15,0.28,0.11)", Vector3(-2500, 0, -1000)],
	["village (expect grass/drygrass)", Vector3(2900, 0, 1200)],
	["mountain peak (expect snow ~0.9)", Vector3(0, 0, -3900)],
	["coast sand (expect sand ~0.61,0.54,0.43)", Vector3(-3200, 0, 3300)],
	["meadow (expect grass ~0.2,0.26,0.08 or drygrass)", Vector3(-1800, 0, 1800)],
]

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	for i in 8:
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		print("PIX070: slot ", i, " name=", ta.get_name(), " albedo_color=", ta.get_albedo_color(), " uv=", ta.get_uv_scale())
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
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-90, 0, 0)
	sun.light_color = Color(1, 1, 1)
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.far = 12000
	cam.current = true
	add_child(cam)
	var wt := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wt < 4000:
		await get_tree().process_frame
	for p in POINTS:
		var pos: Vector3 = p[1]
		var g := t.data.get_height(pos)
		cam.position = Vector3(pos.x, g + 300.0, pos.z)
		cam.rotation_degrees = Vector3(-90, 0, 0)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var c: Color = img.get_pixel(640, 360)
		print("PIX070: ", p[0], " center RGB = (%.2f, %.2f, %.2f) control=" % [c.r, c.g, c.b],
			t.data.get_pixel(Terrain3DRegion.TYPE_CONTROL, pos))
	print("PIX070: DONE")
	get_tree().quit()
