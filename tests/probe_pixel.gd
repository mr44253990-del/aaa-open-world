extends Node

const COLORS := [
	Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 0),
	Color(1, 0, 1), Color(0, 1, 1), Color(1, 1, 1), Color(1, 0.5, 0),
]
const POINTS := [
	["city (control 5, expect cyan)", Vector3(0, 0, 1200)],
	["jungle (control 6, expect white)", Vector3(-2500, 0, -1000)],
	["village (control 7, expect orange)", Vector3(2900, 0, 1200)],
	["mountain peak (control 4 snow, expect magenta)", Vector3(0, 0, -3900)],
	["coast sand (control 2, expect blue)", Vector3(-3200, 0, 3300)],
]

func _ready() -> void:
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	for i in 8:
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		ta.set_albedo_color(COLORS[i])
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
		print("PIXEL: ", p[0], " center RGB = (%.2f, %.2f, %.2f) control=" % [c.r, c.g, c.b],
			t.data.get_pixel(Terrain3DRegion.TYPE_CONTROL, pos))
	print("PIXEL: DONE")
	get_tree().quit()
