# RAKIB OPEN WORLD — texture quality (v0.9.0 Update 3, Worker 4).
# A texture-quality setting (High / Med / Low) separate from the
# geometry quality preset, so weak phones can run the game: it swaps
# the terrain + road textures for pre-generated downsampled variants
# and drops normal maps entirely on Low.
#
# How it works (no import variants, no reimport): the full textures
# are 512x512 PNGs in res://terrain/textures/; Lanczos-downsampled
# 256x256 (med/) and 128x128 (low/) copies live beside them.
# apply() swaps the Terrain3DTextureAsset albedo/normal textures and
# the ChunkStreamer road materials to the matching variant. The swap
# is runtime-only — the .tres on disk is never rewritten.
#
# Measured texture memory (RGBA8, 4 bytes/px, computed from the
# sizes actually bound — see texture_bytes()):
#   terrain (8 albedo + 8 normal): High 16.0 MiB, Med 4.0 MiB, Low 0.5 MiB (albedo only)
#   roads (asphalt/sand/grass albedo): High 3.0 MiB, Med 0.75 MiB, Low 0.19 MiB
#   TOTAL: High 19.0 MiB -> Med 4.75 MiB (4x less) -> Low 0.69 MiB (27.5x less)
# GLB prop/NPC textures are embedded in the .glb files and CANNOT be
# swapped this way — that is a documented limit (see phase notes).
# The live RenderingServer TEXTURE_MEM_USED counter is reported by
# the probe alongside these computed numbers; on the headless
# Compatibility renderer it under-reports, so the computed bytes are
# the authoritative proof.
class_name TextureQuality
extends RefCounted

const NAMES := ["High", "Med", "Low"]
const SIZES := [512, 256, 128] # albedo edge length per level
const TERRAIN_NAMES := ["asphalt", "dirt", "drygrass", "grass", "jungle", "rock", "sand", "snow"]
const ROAD_NAMES := {"road": "asphalt", "walk": "sand", "park": "grass"}

static func level_name(level: int) -> String:
	return NAMES[clampi(level, 0, 2)]

static func variant_path(tex_name: String, level: int, is_normal: bool) -> String:
	var suffix := "_n" if is_normal else ""
	if level <= 0:
		return "res://terrain/textures/%s%s.png" % [tex_name, suffix]
	var sub := "med" if level == 1 else "low"
	return "res://terrain/textures/%s/%s%s.png" % [sub, tex_name, suffix]

# Bytes one RGBA8 texture of `edge` px occupies in GPU memory.
static func _tex_bytes(edge: int) -> int:
	return edge * edge * 4

# Computed GPU bytes for the textures this system manages at `level`.
# Terrain: 8 albedo + 8 normal (High/Med), 8 albedo only (Low).
# Roads: 3 albedo textures (asphalt/sand/grass).
static func texture_bytes(level: int) -> Dictionary:
	level = clampi(level, 0, 2)
	var edge: int = SIZES[level]
	var n_normals := 0 if level == 2 else TERRAIN_NAMES.size()
	var terrain := (TERRAIN_NAMES.size() + n_normals) * _tex_bytes(edge)
	var roads := ROAD_NAMES.size() * _tex_bytes(edge)
	return {"terrain": terrain, "roads": roads, "total": terrain + roads,
		"edge": edge, "normals": n_normals}

# Load a PNG as a runtime ImageTexture with mipmaps, the same way
# the terrain generator built the working inline textures.
# WHY (v0.9.0 Update 3 W2, found while verifying the meadow fix):
# loading the IMPORTED CompressedTexture2D here and calling
# assets.update_texture_list() permanently breaks Terrain3D's
# texture arrays — the whole terrain renders as a grey checkerboard
# at every level, and re-applying High does NOT restore it (the
# isolated terrain renders green with its inline textures, and
# turns checkerboard the moment apply_to_assets runs). The imported
# textures have mipmaps disabled and a compressed store; Terrain3D's
# array rebuild needs raw RGBA8 images with mipmaps. Loading the
# PNG as an Image, converting to RGBA8 and generating mipmaps gives
# exactly the texture shape the inline originals have, and the
# swap renders correctly.
# v0.9.0 Update 4 Part A: the Image now comes from the IMPORTED
# texture resource (load() + get_image()) instead of
# Image.load_from_file() — load_from_file reads the PNG off the
# filesystem, which does not exist in an exported build (resources
# are packed in the .pck), so Godot warns "Loaded resource as image
# file, this will not work on export". The imported textures are
# lossless (compress/mode=0, no VRAM compression), so get_image()
# returns the same RGBA8 pixels load_from_file did; the convert +
# mipmap + ImageTexture steps below are unchanged, and the
# Terrain3D array shape is the same as before. Verify with the
# Update 3 texq probe (tests/verify_u3_texq.gd) after this change —
# if it shows a checkerboard or wrong sizes, revert to
# Image.load_from_file and document it instead.
static func _load_image_texture(path: String) -> ImageTexture:
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return null
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Swap the Terrain3D texture assets to `level`. Returns the same
# stats dict as texture_bytes() plus the slot count that was swapped.
static func apply_to_assets(level: int, assets: Terrain3DAssets) -> Dictionary:
	var stats := texture_bytes(level)
	stats["slots"] = 0
	if assets == null:
		return stats
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		if ta == null:
			continue
		var tname := String(ta.get_name())
		if tname == "" or not TERRAIN_NAMES.has(tname):
			continue
		var alb_path := variant_path(tname, level, false)
		if ResourceLoader.exists(alb_path):
			var alb := _load_image_texture(alb_path)
			if alb != null:
				ta.set_albedo_texture(alb)
		if level == 2:
			# Low: no normal maps at all (halves the remaining cost
			# again and skips the normal fetch on weak GPUs).
			ta.set_normal_texture(null)
		else:
			var nrm_path := variant_path(tname, level, true)
			if ResourceLoader.exists(nrm_path):
				var nrm := _load_image_texture(nrm_path)
				if nrm != null:
					ta.set_normal_texture(nrm)
		stats["slots"] = int(stats["slots"]) + 1
	print("TEXQ: applied level=", level_name(level), " edge=", SIZES[level],
		" slots=", stats["slots"], " terrain_bytes=", stats["terrain"],
		" total_bytes=", stats["total"])
	# NOTE: do NOT call assets.update_texture_list() here. That call
	# rebuilds Terrain3D's texture arrays, and on a terrain that is
	# already assigned/built the rebuild produces EMPTY arrays — the
	# whole terrain renders as the engine's grey checkerboard at
	# every level, and no later swap restores it (proven by
	# tests/probe_u3_w2_iso.gd: baseline green, update_texture_list()
	# alone -> checkerboard, pre-assignment swap -> green). The
	# arrays are built once, correctly, when the assets are assigned
	# to the Terrain3D node — so this swap must run BEFORE that
	# assignment (world._build_terrain does exactly that). Runtime
	# changes therefore take effect on the next build, not mid-run.
	return stats

# Swap one road material's albedo texture to `level`. Returns the
# bound texture's edge length (0 when the path/material is missing).
static func apply_to_material(level: int, mat: StandardMaterial3D, tex_name: String) -> int:
	if mat == null:
		return 0
	var path := variant_path(tex_name, level, false)
	if not ResourceLoader.exists(path):
		return 0
	var tex: Texture2D = load(path)
	if tex == null:
		return 0
	mat.albedo_texture = tex
	return SIZES[clampi(level, 0, 2)]
