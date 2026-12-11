# v0.9.0 Update 3 Worker 2 — regenerate ground textures.
# ROCK: the old texture had horizontal sinusoidal "strata" bands
# (sin(y*0.25)) + brown-grey strata lerps — on steep cliffs the
# bands tile into obvious horizontal stripes (compare_v090_peak).
# New rock: isotropic multi-scale blotches + irregular crack ridges
# (ridged detail noise), NO directional / horizontal features.
# DIRT: the disk dirt.png is stale (brick-red blotches) while the
# generator's dirt branch is plain brown — the dirt PATH quads load
# the disk PNG, so the path reads red-orange. Regenerate dirt from
# the current (brown) branch so path + terrain dirt match.
# Updates: terrain/textures/{rock,dirt}.png + _n.png, AND the inline
# ImageTextures inside terrain/assets.tres (the terrain shader uses
# the inline copies; the path quads use the disk PNGs).
# Run: godot --headless --path . res://tests/regen_u3_w2_textures.tscn
extends Node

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

# Copied from tests/generate_terrain.gd _ground_texture, with the
# rock strata bands removed and dirt regenerated as-is (brown).
func _ground_texture(kind: String, size: int, seed: int) -> Array:
	var base := Color(0.5, 0.5, 0.5)
	var ndepth := 0.8
	match kind:
		"dirt": base = Color(0.42, 0.30, 0.19); ndepth = 1.0
		"rock": base = Color(0.58, 0.56, 0.54); ndepth = 1.2
	var blotch := _tex_noise(seed + 11, 0.035, 3)
	var detail := _tex_noise(seed + 23, 0.12, 3)
	var fine := _tex_noise(seed + 37, 0.30, 2)
	var b01 := PackedFloat32Array()
	var d01 := PackedFloat32Array()
	var hgt := PackedFloat32Array()
	b01.resize(size * size)
	d01.resize(size * size)
	hgt.resize(size * size)
	for y in size:
		for x in size:
			var b := blotch.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var d := detail.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var f := fine.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			b01[y * size + x] = b
			d01[y * size + x] = d
			hgt[y * size + x] = b * 0.65 + d * 0.25 + f * 0.10
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var i := y * size + x
			var hv := hgt[i]
			var b := b01[i]
			var d := d01[i]
			var col := base
			var m := 0.72 + hv * 0.52
			col = Color(col.r * m, col.g * m, col.b * m)
			var hs := _hash_px(x, y, seed)
			match kind:
				"dirt":
					if d > 0.70:
						col = Color(col.r * 0.72, col.g * 0.72, col.b * 0.72) # clods
					if hs < 0.05:
						col = col.lerp(Color(0.55, 0.50, 0.44), 0.8) # pebbles
					elif hs > 0.96:
						col = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6)
				"rock":
					# U3W2: NO strata sin bands, NO directional features.
					# Irregular dark crack ridges (ridged detail noise
					# is isotropic — no horizontal alignment), warm
					# grey-brown blotch patches, pale speckle, a hint
					# of moss in the darkest crevices.
					var cr := 1.0 - absf(detail.get_noise_2d(float(x), float(y)))
					if cr > 0.90:
						col = Color(col.r * 0.5, col.g * 0.5, col.b * 0.5)
					if b > 0.62:
						col = col.lerp(Color(0.48, 0.44, 0.38), 0.45) # warm grey-brown patches
					if b < 0.30:
						col = col.lerp(Color(0.42, 0.46, 0.40), 0.35) # faint moss in dark patches
					if hs < 0.04:
						col = Color(minf(col.r * 1.3, 1.0), minf(col.g * 1.3, 1.0), minf(col.b * 1.3, 1.0))
					elif hs > 0.97:
						col = Color(col.r * 0.65, col.g * 0.65, col.b * 0.65)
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

func _avg(img: Image) -> Vector3:
	var s := Vector3.ZERO
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			s += Vector3(c.r, c.g, c.b)
			n += 1
	return s / float(n) * 255.0

func _ready() -> void:
	# Same seeds as the generator's defs order (idx*991+7): dirt idx 1,
	# rock idx 3. Size 512 — Terrain3D requires ALL texture assets
	# the same size, and the existing textures are 512x512 (the
	# first regen at 256 broke the terrain into a checkerboard:
	# "Texture ID 1 albedo size (256,256) doesn't match (512,512)").
	var out := {}
	for pair in [["dirt", 1], ["rock", 3]]:
		var kind: String = pair[0]
		var seed: int = int(pair[1]) * 991 + 7
		var res: Array = _ground_texture(kind, 512, seed)
		var img: Image = res[0]
		var nimg: Image = res[1]
		var path := "res://terrain/textures/%s.png" % kind
		img.save_png(path)
		nimg.save_png("res://terrain/textures/%s_n.png" % kind)
		out[kind] = [img, nimg]
		print("U3W2TEX: ", kind, " regenerated, avg RGB=", _avg(img).snapped(Vector3.ONE * 0.1))
	# Push the new images into the inline textures in assets.tres.
	var assets: Terrain3DAssets = load("res://terrain/assets.tres")
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		var nm := ta.get_name()
		if out.has(nm):
			var imgs: Array = out[nm]
			ta.set_albedo_texture(ImageTexture.create_from_image(imgs[0]))
			ta.set_normal_texture(ImageTexture.create_from_image(imgs[1]))
			print("U3W2TEX: assets.tres texture replaced: ", nm)
	var err := ResourceSaver.save(assets, "res://terrain/assets.tres")
	print("U3W2TEX: assets.tres saved err=", err)
	print("U3W2TEX: DONE")
	get_tree().quit()
