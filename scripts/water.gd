# RAKIB OPEN WORLD — water helpers (v0.9.0 Update 2, Worker 4: LIVING WORLD)
# Static helpers only — no node, no _process. Used by World
# (_build_sky_water) and DayNight (time-of-day water light).
#
# Research summary (see tests/phase_notes_v090_living_world.md):
# real planar reflections / SSR are too expensive for a 16 km water
# plane on Low (a second full scene render per frame). The feasible
# approach on mobile is the one already in shaders/water.gdshader:
# per-pixel analytic wave normals + fresnel sky reflection + sun
# glint + baked shore-foam mask. This round adds (a) a second
# TIME-scrolling normal layer so the surface never looks static,
# (b) time-of-day driven sky/sun colours pushed into the shader
# uniforms, and (c) procedural billboard clouds + a moon billboard
# (textures generated here — no downloads, no extra files).
class_name WaterFX
extends RefCounted

# Soft cloud texture: several overlapping radial blobs on a
# transparent background. 256x128, generated once at build.
static func make_cloud_texture() -> ImageTexture:
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	# 12 blobs: wide flat puffs, denser in the middle band.
	for b in 12:
		var cx := rng.randf_range(20.0, w - 20.0)
		var cy := rng.randf_range(h * 0.35, h * 0.65)
		var rx := rng.randf_range(28.0, 62.0)
		var ry := rng.randf_range(10.0, 22.0)
		var x0 := maxi(0, int(cx - rx))
		var x1 := mini(w - 1, int(cx + rx))
		var y0 := maxi(0, int(cy - ry))
		var y1 := mini(h - 1, int(cy + ry))
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var dx := (float(x) - cx) / rx
				var dy := (float(y) - cy) / ry
				var d := dx * dx + dy * dy
				if d >= 1.0:
					continue
				# smooth falloff: 1 at centre -> 0 at edge
				var a := (1.0 - d) * (1.0 - d)
				var old := img.get_pixel(x, y)
				var na := minf(1.0, old.a + a * 0.85)
				img.set_pixel(x, y, Color(1, 1, 1, na))
	return ImageTexture.create_from_image(img)

# Moon texture: soft white disc with a slightly darker maria blotch.
static func make_moon_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(s * 0.5, s * 0.5)
	for y in s:
		for x in s:
			var d := (Vector2(x, y) - c).length() / (s * 0.5)
			if d >= 1.0:
				continue
			var edge := 1.0 - smoothstep(0.85, 1.0, d)
			# two darker blotches so it is not a perfect flat disc
			var blotch := 0.0
			blotch += 0.18 * exp(-Vector2(x - 26, y - 24).length_squared() / 90.0)
			blotch += 0.14 * exp(-Vector2(x - 40, y - 38).length_squared() / 70.0)
			var v := 0.92 - blotch
			img.set_pixel(x, y, Color(v, v, v * 1.02, edge))
	return ImageTexture.create_from_image(img)

# Push time-of-day light into the water shader. Called by DayNight
# every frame (cheap uniform sets). sky_reflect follows the sky
# horizon colour, glint follows the sun/moon colour, sun_dir is the
# direction FROM the water TO the sun/moon.
static func apply_light(mat: ShaderMaterial, sky_reflect: Color,
		sun_glint: Color, sun_dir: Vector3) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("sky_reflect_color", Vector4(sky_reflect.r, sky_reflect.g, sky_reflect.b, 1.0))
	mat.set_shader_parameter("sun_glint_color", Vector4(sun_glint.r, sun_glint.g, sun_glint.b, 1.0))
	mat.set_shader_parameter("sun_dir", sun_dir)
