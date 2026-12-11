# v0.7.0 W1 — regenerate ONLY the ground textures (terrain/textures/*.png
# + terrain/assets.tres + terrain/material.tres). Terrain HEIGHTS and the
# control map are NOT touched (generate_terrain.gd owns those).
# Improvements over the v0.6.0 textures: 512 px for grass/jungle (the two
# most-viewed grounds), stronger multi-scale blotch contrast, vertical
# grass-blade streaks, flower specks in the grass, leaf litter in the
# jungle, pebbles/clods in the dirt, straw flecks in dry grass, lichen
# on rock, soft ripples on sand. NO flat single-colour ground anywhere.
# Run: godot --headless --path . res://tests/regen_textures_v070.tscn
# then re-import (headless --editor --quit) so the PNG .import files
# pick up the new sizes.
extends Node

func _ready() -> void:
	_make_textures_and_material()
	print("REGEN070: DONE")
	get_tree().quit()

func _make_textures_and_material() -> void:
	DirAccess.make_dir_recursive_absolute("res://terrain/textures")
	# name, mode (pbr/proc), uv_scale, roughness, normal_depth, size, darken
	# v0.7.0 W1: grass/dirt/sand/asphalt/rock come from REAL AmbientCG
	# size (d[5]) is only the GENERATION resolution now — every
	# albedo/normal is resized to 512 px RGBA8 before saving (see
	# the Texture2DArray note below). PBR sets (sess-2986115311, CC0)
	# — see _pbr_texture. Snow015 was REJECTED (patchy snow over
	# green grass + brown leaves — it would turn the white peaks
	# mottled green-brown); snow stays procedural.
	# Jungle + drygrass stay procedural (no PBR set downloaded for them).
	var defs := [
		["grass", "pbr", 0.25, 0.95, 0.7, 1024, 0.50],
		["dirt", "pbr", 0.20, 1.0, 0.8, 1024, 0.80],
		["sand", "pbr", 0.15, 0.95, 0.5, 1024, 0.90],
		["rock", "pbr", 0.20, 0.95, 1.0, 1024, 1.0],
		["snow", "proc", 0.08, 0.85, 0.5, 256, 1.0],
		["asphalt", "pbr", 0.18, 0.90, 0.6, 1024, 1.0],
		["jungle", "proc", 0.12, 0.95, 1.1, 512, 1.0],
		["drygrass", "proc", 0.12, 0.95, 1.0, 384, 1.0],
	]
	var assets := Terrain3DAssets.new()
	for idx in defs.size():
		var d: Array = defs[idx]
		var pair: Array
		if String(d[1]) == "pbr":
			pair = _pbr_texture(d[0])
		else:
			pair = _ground_texture(d[0], int(d[5]), idx * 991 + 7)
		var tex_img: Image = pair[0]
		var nrm_img: Image = pair[1]
		# v0.7.0 W1 FIX (turntable/probe proof 2026-12-10): Terrain3D
		# builds ONE Texture2DArray per list, so ALL albedos must
		# share ONE size + format and ALL normals must share ONE
		# size + format. The first regen mixed 1024 PBR (RGB8) with
		# 512/384/256 procedural (RGBA8) — the array build failed
		# silently and the whole terrain rendered WHITE (jungle) /
		# GREY (village, = albedo_color only). v0.6 worked because
		# all 8 were 256 px. Now: everything to 512 px RGBA8.
		# (512 keeps real blade detail; the .tres drops 223 MB -> ~40 MB
		# and the world build gets much faster + lighter on RAM.)
		if tex_img.get_width() != 512 or tex_img.get_height() != 512:
			tex_img.resize(512, 512)
		if tex_img.get_format() != Image.FORMAT_RGBA8:
			tex_img.convert(Image.FORMAT_RGBA8)
		if nrm_img.get_width() != 512 or nrm_img.get_height() != 512:
			nrm_img.resize(512, 512)
		if nrm_img.get_format() != Image.FORMAT_RGBA8:
			nrm_img.convert(Image.FORMAT_RGBA8)
		var path := "res://terrain/textures/%s.png" % d[0]
		tex_img.save_png(path)
		nrm_img.save_png("res://terrain/textures/%s_n.png" % d[0])
		var img_tex := ImageTexture.create_from_image(tex_img)
		var nrm_tex := ImageTexture.create_from_image(nrm_img)
		var ta := Terrain3DTextureAsset.new()
		ta.set_name(d[0])
		ta.set_id(idx)
		# v0.7.0 W1: PBR albedos are darkened via albedo_color
		# (0.50 grass / 0.80 dirt / 0.90 sand) — real photo albedos
		# render brighter than their sRGB values under sun 1.45 +
		# ambient 0.95 (v0.6 lesson; the turntable still read lime at
		# 0.65, so grass went to 0.50). Procedural kinds stay WHITE
		# (the PNG already carries the full colour).
		ta.set_albedo_color(Color(float(d[6]), float(d[6]), float(d[6])))
		ta.set_albedo_texture(img_tex)
		ta.set_normal_texture(nrm_tex)
		ta.set_normal_depth(float(d[4]))
		ta.set_uv_scale(float(d[2]))
		ta.set_roughness(float(d[3]))
		assets.set_texture(idx, ta)
		print("REGEN070: ", d[0], " ", String(d[1]), " saved")
	ResourceSaver.save(assets, "res://terrain/assets.tres")
	var mat := Terrain3DMaterial.new()
	mat.set_auto_shader(false)
	mat.set_texture_filtering(0) # Linear
	ResourceSaver.save(mat, "res://terrain/material.tres")
	print("REGEN070: assets.tres + material.tres saved (8 textures + normal maps)")

# v0.7.0 W1: load a real AmbientCG PBR pair (res://terrain/pbr/) and
# return [albedo Image, normal Image]. Source files are the 1K JPGs
# (Color + NormalGL — Godot uses OpenGL normal convention, so the GL
# variant is the right one). Falls back to procedural on any load error.
func _pbr_texture(kind: String) -> Array:
	var col: Image = Image.load_from_file("res://terrain/pbr/%s_color.jpg" % kind)
	if col == null or col.is_empty():
		push_error("REGEN070: missing PBR albedo " + kind + " — procedural fallback")
		return _ground_texture(kind, 256, 7)
	var nrm: Image = Image.load_from_file("res://terrain/pbr/%s_normal.jpg" % kind)
	if nrm == null or nrm.is_empty():
		push_error("REGEN070: missing PBR normal " + kind + " — procedural fallback")
		return _ground_texture(kind, 256, 7)
	col.generate_mipmaps()
	nrm.generate_mipmaps()
	return [col, nrm]

func _tex_noise(seed: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	return n

func _hash_px(x: int, y: int, seed: int) -> float:
	var v := sin(float(x * 127 + y * 311 + seed * 57) * 12.9898) * 43758.5453
	return v - floor(v)

# Returns [albedo Image, normal Image] for one ground texture kind.
# Same structure as generate_terrain.gd _ground_texture, with v0.7.0
# detail: stronger contrast, blade streaks, flower/leaf/pebble specks.
func _ground_texture(kind: String, size: int, seed: int) -> Array:
	var base := Color(0.5, 0.5, 0.5)
	var ndepth := 0.8
	match kind:
		"grass": base = Color(0.23, 0.34, 0.15); ndepth = 1.1
		"dirt": base = Color(0.42, 0.30, 0.19); ndepth = 1.0
		"sand": base = Color(0.58, 0.50, 0.34); ndepth = 0.7
		"rock": base = Color(0.58, 0.56, 0.54); ndepth = 1.2
		"snow": base = Color(0.90, 0.92, 0.96); ndepth = 0.5
		"asphalt": base = Color(0.17, 0.16, 0.15); ndepth = 0.5
		"jungle": base = Color(0.17, 0.33, 0.13); ndepth = 1.1
		"drygrass": base = Color(0.40, 0.42, 0.20); ndepth = 1.0
	var blotch := _tex_noise(seed + 11, 0.035, 3)
	var detail := _tex_noise(seed + 23, 0.12, 3)
	var fine := _tex_noise(seed + 37, 0.30, 2)
	# v0.7.0: vertical blade streaks (grass/drygrass) — sampled with a
	# squashed Y so the noise stretches into 2-4 px vertical dashes.
	var streak := _tex_noise(seed + 53, 0.22, 2)
	var b01 := PackedFloat32Array()
	var d01 := PackedFloat32Array()
	var hgt := PackedFloat32Array()
	var st01 := PackedFloat32Array()
	b01.resize(size * size)
	d01.resize(size * size)
	hgt.resize(size * size)
	st01.resize(size * size)
	for y in size:
		for x in size:
			var b := blotch.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var d := detail.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var f := fine.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			b01[y * size + x] = b
			d01[y * size + x] = d
			hgt[y * size + x] = b * 0.65 + d * 0.25 + f * 0.10
			st01[y * size + x] = streak.get_noise_2d(float(x), float(y) * 0.3) * 0.5 + 0.5
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var i := y * size + x
			var hv := hgt[i]
			var b := b01[i]
			var d := d01[i]
			var st := st01[i]
			var col := base
			# v0.7.0: stronger multi-scale brightness variation
			# (was 0.72+0.52*hv) so the ground never reads as one
			# flat colour, even from 400 m up.
			var m := 0.66 + hv * 0.62
			col = Color(col.r * m, col.g * m, col.b * m)
			var hs := _hash_px(x, y, seed)
			match kind:
				"grass":
					if d > 0.72:
						col = col.lerp(Color(0.45, 0.48, 0.16), (d - 0.72) * 2.5)
					if b < 0.30:
						col = col.lerp(Color(0.20, 0.28, 0.12), (0.30 - b) * 2.0)
					if hs < 0.03:
						col = col.lerp(Color(0.42, 0.38, 0.20), 0.6)
					if hs < 0.015:
						col = Color(col.r * 0.7, col.g * 0.7, col.b * 0.7)
					elif hs > 0.985:
						col = Color(minf(col.r * 1.25, 1.0), minf(col.g * 1.25, 1.0), minf(col.b * 1.25, 1.0))
					# v0.7.0: grass-blade streaks — thin vertical dashes
					# in lighter/darker green, so the ground has blade
					# texture at 1-2 m instead of smooth paint.
					if st > 0.68:
						col = col.lerp(Color(0.38, 0.55, 0.18), (st - 0.68) * 2.0)
					elif st < 0.30:
						col = col.lerp(Color(0.14, 0.26, 0.09), (0.30 - st) * 1.8)
					# v0.7.0: wildflower specks in the grass — tiny
					# pink/yellow/white dots, ~0.9% of pixels.
					if hs > 0.991:
						var fc := _hash_px(x, y, seed + 77)
						if fc < 0.4:
							col = Color(0.85, 0.45, 0.60)
						elif fc < 0.75:
							col = Color(0.88, 0.78, 0.25)
						else:
							col = Color(0.90, 0.90, 0.85)
				"jungle":
					col = Color(col.r * 0.85, col.g * 0.85, col.b * 0.85)
					if hs < 0.05:
						col = col.lerp(Color(0.26, 0.20, 0.11), 0.5)
					elif hs > 0.94:
						col = Color(minf(col.r * 1.4, 1.0), minf(col.g * 1.4, 1.0), minf(col.b * 1.4, 1.0))
					if b < 0.32:
						col = col.lerp(Color(0.10, 0.22, 0.08), (0.32 - b) * 2.0)
					# v0.7.0: leaf litter — brown/orange flecks + a few
					# bright leaf-green speckles, so the jungle floor
					# is not one flat dark green.
					if hs > 0.965 and hs < 0.985:
						col = col.lerp(Color(0.45, 0.30, 0.12), 0.7)
					elif hs > 0.985:
						col = col.lerp(Color(0.30, 0.55, 0.18), 0.8)
					if st > 0.72:
						col = col.lerp(Color(0.12, 0.30, 0.10), (st - 0.72) * 1.5)
				"dirt":
					if d > 0.70:
						col = Color(col.r * 0.72, col.g * 0.72, col.b * 0.72)
					if hs < 0.05:
						col = col.lerp(Color(0.55, 0.50, 0.44), 0.8)
					elif hs > 0.96:
						col = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6)
					# v0.7.0: wet dark patches + small grass specks at
					# the dirt edge, so dirt reads as trodden earth.
					if b < 0.25:
						col = col.lerp(Color(0.30, 0.20, 0.12), (0.25 - b) * 2.0)
					if hs > 0.975:
						col = col.lerp(Color(0.30, 0.42, 0.16), 0.7)
				"sand":
					if hs < 0.04:
						col = Color(col.r * 0.8, col.g * 0.8, col.b * 0.8)
					elif hs > 0.97:
						col = Color(minf(col.r * 1.12, 1.0), minf(col.g * 1.12, 1.0), minf(col.b * 1.12, 1.0))
					# v0.7.0: soft wind ripples — wavy bands from the
					# blotch noise, NOT diagonal stripes (v0.6 lesson).
					var rip := sin(float(y) * 0.22 + b * 9.0)
					col = Color(col.r * (1.0 + rip * 0.05), col.g * (1.0 + rip * 0.05), col.b * (1.0 + rip * 0.05))
					if hs > 0.98:
						col = col.lerp(Color(0.92, 0.88, 0.80), 0.6) # shell specks
				"rock":
					var cr := 1.0 - absf(detail.get_noise_2d(float(x), float(y)))
					if cr > 0.90:
						col = Color(col.r * 0.5, col.g * 0.5, col.b * 0.5)
					var strata := sin(float(y) * 0.25 + b * 4.0)
					var stm := 0.94 + 0.06 * strata
					col = Color(col.r * stm, col.g * stm, col.b * stm)
					if b > 0.60:
						col = col.lerp(Color(0.45, 0.40, 0.34), 0.5)
					if hs < 0.04:
						col = Color(minf(col.r * 1.3, 1.0), minf(col.g * 1.3, 1.0), minf(col.b * 1.3, 1.0))
					# v0.7.0: lichen — pale green-grey dots on the rock.
					if hs > 0.96:
						col = col.lerp(Color(0.55, 0.62, 0.45), 0.6)
				"snow":
					col = Color(col.r * (0.88 + hv * 0.20), col.g * (0.88 + hv * 0.20), col.b * (0.88 + hv * 0.20))
					col.b = minf(col.b * 1.04, 1.0)
					if b < 0.35:
						col = col.lerp(Color(0.75, 0.82, 0.92), 0.35)
					if hs < 0.02:
						col = Color(1.0, 1.0, 1.0)
					# v0.7.0: wind-drift shading — soft blue-grey drifts.
					if d > 0.75:
						col = col.lerp(Color(0.80, 0.85, 0.95), (d - 0.75) * 1.5)
				"asphalt":
					if hs < 0.14:
						var am := 0.82 + hs * 0.9
						col = Color(col.r * am, col.g * am, col.b * am)
					var cr2 := 1.0 - absf(detail.get_noise_2d(float(x), float(y)))
					if cr2 > 0.95:
						col = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6)
					var cell := _hash_px(x / 32, y / 32, seed + 5)
					if cell < 0.08:
						col = Color(col.r * 0.88, col.g * 0.88, col.b * 0.88)
				"drygrass":
					if d > 0.70:
						col = col.lerp(Color(0.65, 0.60, 0.30), 0.5)
					if b < 0.30:
						col = col.lerp(Color(0.35, 0.38, 0.16), (0.30 - b) * 2.0)
					if hs < 0.04:
						col = col.lerp(Color(0.65, 0.60, 0.30), 0.6)
					# v0.7.0: pale straw flecks + blade streaks, like grass.
					if st > 0.70:
						col = col.lerp(Color(0.68, 0.62, 0.32), (st - 0.70) * 1.8)
					elif st < 0.30:
						col = col.lerp(Color(0.28, 0.30, 0.12), (0.30 - st) * 1.5)
			img.set_pixel(x, y, Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0), 1.0))
	img.generate_mipmaps()
	var nimg := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var ns := ndepth * 2.2
	for y in size:
		for x in size:
			var hx := hgt[y * size + mini(x + 1, size - 1)] - hgt[y * size + maxi(x - 1, 0)]
			var hy := hgt[mini(y + 1, size - 1) * size + x] - hgt[maxi(y - 1, 0) * size + x]
			var n := Vector3(-hx * ns, -hy * ns, 1.0).normalized()
			nimg.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	nimg.generate_mipmaps()
	return [img, nimg]
