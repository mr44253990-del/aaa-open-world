# v0.5 sky probe: does the ProceduralSkyMaterial sun disc (30 deg)
# create the pale beam in the NW sky? Camera faces north, same sun.
extends Node

func _ready() -> void:
	var env := Environment.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.28, 0.52, 0.90)
	psm.sky_horizon_color = Color(0.76, 0.85, 0.94)
	psm.ground_bottom_color = Color(0.30, 0.35, 0.38)
	psm.ground_horizon_color = Color(0.60, 0.66, 0.68)
	psm.sun_angle_max = 30.0
	psm.sun_curve = 0.05
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = psm
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -135, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.35
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 75.0
	cam.rotation = Vector3(-0.03, 0.0, 0.0)
	add_child(cam)
	cam.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("res://screenshots/sky_probe.png")
		print("SKYPROBE: saved sky_probe.png")
	else:
		print("SKYPROBE: image NULL")
	get_tree().quit()
