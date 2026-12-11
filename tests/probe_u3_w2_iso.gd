# v0.9.0 Update 3 Worker 2 — terrain isolation test.
# Builds ONLY the Terrain3D node (world._build_terrain) with the
# original inline textures from assets.tres — NO texture-quality
# swap, NO props, NO streamer. Adds a basic sun + sky so the
# terrain is visible. If this renders GREEN, the texture-quality
# swap (any level) is what breaks the array. If it still renders
# checkerboard, assets.tres / the terrain data itself is broken.
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u3_w2_iso.tscn
extends Node

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var world: World = load("res://scripts/world.gd").new()
	add_child(world)
	await get_tree().process_frame
	# Test B: apply the texture-quality swap BEFORE the terrain is
	# built (pre-assignment), so the initial array build uses the
	# swapped textures. If this stays green, the fix is to apply
	# the quality before assignment and never call
	# update_texture_list() on a live terrain.
	# (ResourceLoader caches by path, so this is the SAME assets
	# instance _build_terrain will load and assign.)
	var pre_assets: Terrain3DAssets = load("res://terrain/assets.tres")
	TextureQuality.apply_to_assets(1, pre_assets)
	world._build_terrain()
	print("U3W2ISO: terrain built, regions=", world.terrain_data.get_regions_active().size())
	# Basic light + sky (no DayNight, no props).
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.22, 0.48, 0.88)
	psm.sky_horizon_color = Color(0.74, 0.83, 0.93)
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.2
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 75.0
	add_child(cam)
	var h := world.ground_height(-1800.0, 1800.0)
	cam.global_position = Vector3(-1800, h + 1.7, 1800)
	cam.rotation = Vector3(-0.12, -1.85, 0)
	cam.current = true
	await _wait_s(3.0)
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("U3W2ISO: FAILED baseline")
	else:
		var err := img.save_png("res://screenshots/u3w2_iso_meadow.png")
		print("U3W2ISO: baseline err=", err)
	# Test A: update_texture_list() ALONE (no texture changes).
	# If this alone checkerboards, the rebuild call itself is broken
	# at runtime in this build and the swap must not call it.
	# (SKIPPED in this run: Test B above already applies the swap
	# pre-build; the post-build update-only test was run before and
	# DID checkerboard — see phase notes.)
	# Now apply the texture-quality swap levels one at a time and
	# re-shoot, to find which rebuild breaks the array.
	# (SKIPPED in this run: only the pre-build Med shot matters.)
	print("U3W2ISO: DONE")
	get_tree().quit()
