# RAKIB OPEN WORLD — world assembly: Terrain3D, water, sky/sun, streaming,
# props, quality settings, zone queries. Built in steps (async) so the
# home/loading screen can show progress.
class_name World
extends Node3D

var terrain_node: Terrain3D
var terrain_data: Terrain3DData
var player: Player
var streamer: ChunkStreamer
var props: PropsBuilder
var npcs: NPCBuilder
var missions: Missions
var activities: Activities # v1.0.0 Update 2 Part B: fishing / bazaar / playground / viewpoint
var sun: DirectionalLight3D
var world_env: WorldEnvironment

var quality: int = 1 # 0 Low, 1 Med, 2 High
var built: bool = false
# v0.9.0 Update 3 (W4): texture quality — 0 High (512 px + normals),
# 1 Med (256 px + normals), 2 Low (128 px, no normals). Independent
# of the geometry quality preset; default Med.
var texture_quality: int = 1
var terrain_assets: Terrain3DAssets = null
# v0.6.0 Phase 6: FPS Booster — dynamic resolution 0.75-1.0 driven by (Worker 4 floor)
# measured fps (target 30), shadows + MSAA off while on. Default ON:
# the Infinix HOT 40 should play on Low + Booster ON.
var fps_booster: bool = true
var booster_scale: float = 1.0
# v0.6.0 Phase 6b: the booster clock is WALL-CLOCK frame counting,
# NOT _delta. Measured on this VM: _process _delta is ~0.1 s while
# a frame really takes ~0.9 s wall (llvmpipe), so a delta-based
# 2 s timer took ~18 s wall and the scale never fell in the probe
# window. Counting frames over wall time is also the right design
# on a phone (it measures real fps, whatever _delta does).
var booster_fps: float = 60.0 # last 2 s window's measured fps
var _booster_frames := 0
var _booster_last_ms := 0

# v1.0.0 Final (Worker 4, phone evidence): LOAD-TIME LOGS. The
# phone takes 5-7 min to load; every build stage is timed with
# Time.get_ticks_msec() so the bottleneck is measured, not guessed.
# LOADTIME lines print per stage + the running total. (VM numbers
# are wall ms on this 1.5-CPU llvmpipe box — never phone load time,
# which only the user's Infinix can prove — but the RANKING of
# stages and the assets.tres parse cost transfer: it is 102 MB of
# ASCII decimal text the engine must parse before the first frame.)
var menu_mode: bool = true # home/loading visible: full-res UI, booster parked
# v1.0.0 Final (Worker 4): extra phone settings, -1 = Auto (preset).
var shadow_quality: int = -1 # -1 Auto / 0 Off / 1 Low / 2 High
var cloud_density: int = -1 # -1 Auto / 0 Off / 1 Few / 2 Full
var npc_density: int = -1 # -1 Auto / 0 Few / 1 Normal / 2 Many
var draw_distance: int = -1 # -1 Auto / 0 Near / 1 Normal / 2 Far
var clouds_root: Node3D = null # set in _build_sky_water

# v1.0.0 Final (Worker 4): RESOLUTION FLOOR 0.75 for the dynamic
# scale. The old floor was 0.6: on the 2408x1080 phone that is a
# 1445x648 3D render bilinear-upscaled 1.67x — the uniformly soft
# frame the user photographed. 0.75 (1806x810, 1.33x upscale) is
# the lowest that stays readable; the Booster still saves the
# phone by stepping 1.0 -> 0.9 -> 0.8 -> 0.75 instead of to 0.6.
const BOOSTER_MIN_SCALE := 0.75
const LOW_PRESET_SCALE := 0.75 # Low preset's static scale (was 0.6)

func _loadtime(t0: int, stage: String) -> int:
	var now := Time.get_ticks_msec()
	print("LOADTIME: stage=", stage, " ms=", now - t0, " total_ms=", now - _load_t0)
	return now

var _load_t0: int = 0

# v1.0.0 Final (Worker 5): threaded resource load with live
# progress. Requests the resource on a loader thread, then polls
# its status once per frame, moving the loading bar from
# frac_from to frac_to while it loads. Falls back to a plain
# blocking load if the threaded request errors (e.g. a resource
# type that cannot load threaded) so a loader quirk never blocks
# the game from starting at all.
func _load_threaded(path: String, frac_from: float, frac_to: float, label: String) -> Resource:
	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		push_warning("WORLD: threaded request failed for " + path + " err=" + str(err) + " — blocking load")
		return ResourceLoader.load(path)
	while true:
		var prog := []
		var status := ResourceLoader.load_threaded_get_status(path, prog)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				var p := float(prog[0]) if prog.size() > 0 else 0.0
				emit_signal("build_progress", label, lerpf(frac_from, frac_to, clampf(p, 0.0, 1.0)))
				await get_tree().process_frame
			ResourceLoader.THREAD_LOAD_LOADED:
				emit_signal("build_progress", label, frac_to)
				return ResourceLoader.load_threaded_get(path)
			_:
				push_warning("WORLD: threaded load failed for " + path + " status=" + str(status) + " — blocking load")
				return ResourceLoader.load(path)
	# Unreachable (the loop only exits via return) — the parser
	# needs a return on every code path.
	return null

signal build_progress(step: String, frac: float)

# v1.0.0 Final (Worker 5): Main reports its own load stages
# (cars, sounds, Ready) through this funnel instead of calling
# Home directly, so every stage — World stages AND Main stages —
# flows through the one build_progress signal. Anything listening
# to the signal (the loading screen via Main._on_build_progress,
# probes) sees the full stage list with nothing skipped. (Probe
# run 3 caught this: Main called home.set_progress("Loading
# sounds...") directly, so the signal listener never saw it.)
func emit_load_progress(frac: float, text: String) -> void:
	emit_signal("build_progress", text, frac)

func ground_height(x: float, z: float) -> float:
	if terrain_data == null:
		return 12.0
	var h := terrain_data.get_height(Vector3(x, 0, z))
	if is_nan(h):
		return 12.0
	return h

func zone_at(pos: Vector3) -> int:
	return ZoneLogic.zone_at(pos.x, pos.z, ground_height(pos.x, pos.z))

func zone_at_player() -> int:
	if player == null:
		return ZoneLogic.Zone.CITY
	return zone_at(player.global_position)

# Async build, called by Main after the home screen shows.
# v1.0.0 Final (Worker 5): REAL STAGED LOADING. The old build
# ran each stage as one synchronous block (props GLB merge alone
# ~10.8 s on the VM) with only a single awaited frame between
# stages — the loading screen froze solid mid-stage. Now every
# stage yields repeatedly while it works, so the loading screen
# (spinner, Ken Burns drift, progress bar, stage text) stays
# alive and animated:
#   1 terrain   — material + assets.tres via THREADED loader,
#                 progress polled per frame (0.05-0.25)
#   2 sky & sea — environment, sun, water, clouds, moon (0.25-0.32)
#   3 props     — 13 GLBs merged one per frame, then placement
#                 one group per frame (0.32-0.58)
#   4 vegetation— streamer first pass (0.58-0.68)
#   5 people    — NPCs, missions, activities, one awaited frame
#                 between each (0.68-0.85)
#   6 cars + sounds — driven by Main after build() returns, so
#                 the stage text keeps moving to 1.0 (see main.gd)
#   7 quality   — apply_quality / textures / extras (0.85-0.92)
# The Terrain3D region files themselves still load synchronously
# inside _build_terrain (Terrain3D loads its data directory when
# the node enters the tree — no threaded API for that); that part
# is ~2.2 s on the VM and is the next bottleneck, not this worker.
func build(p_player: Player, p_hud: HUD) -> void:
	player = p_player
	_load_t0 = Time.get_ticks_msec()
	print("LOADTIME: build START total_ms=0")
	emit_signal("build_progress", "Loading terrain...", 0.05)
	await get_tree().process_frame
	var t := Time.get_ticks_msec()
	await _build_terrain()
	_loadtime(t, "terrain (assets.tres + regions + markers)")
	# v1.0.0 Update 3 W1: summit flag + trailhead sign for the
	# climbable mountain (terrain section — see _build_trail_markers).
	_build_trail_markers()
	_loadtime(t, "terrain+trail_markers")
	emit_signal("build_progress", "Loading sky and sea...", 0.28)
	await get_tree().process_frame
	t = Time.get_ticks_msec()
	_build_sky_water()
	_loadtime(t, "sky+water+clouds")
	emit_signal("build_progress", "Loading props...", 0.35)
	await get_tree().process_frame
	t = Time.get_ticks_msec()
	props = PropsBuilder.new()
	add_child(props)
	props.merge_progress.connect(_on_merge_progress)
	props.placement_progress.connect(_on_placement_progress)
	var props_root := await props.build_all(terrain_data, quality)
	add_child(props_root)
	_loadtime(t, "props (GLB merge + placement)")
	emit_signal("build_progress", "Loading vegetation...", 0.60)
	await get_tree().process_frame
	t = Time.get_ticks_msec()
	streamer = ChunkStreamer.new()
	add_child(streamer)
	streamer.setup(terrain_data, player)
	# v0.6.0 Phase 6: props stream through the same chunks.
	streamer.props = props
	# v0.2: set the quality density BEFORE the first chunk load, so the
	# first streaming pass already uses the right vegetation density.
	streamer.density_scale = [0.35, 0.6, 1.0][clampi(quality, 0, 2)]
	streamer.radius = 1 if quality < 2 else 2
	streamer.update_streaming()
	_loadtime(t, "streamer first pass")
	emit_signal("build_progress", "Loading people & missions...", 0.70)
	await get_tree().process_frame
	t = Time.get_ticks_msec()
	npcs = NPCBuilder.new()
	add_child(npcs)
	add_child(npcs.build(terrain_data, player))
	emit_signal("build_progress", "Loading people & missions...", 0.76)
	await get_tree().process_frame
	# v0.9.0 Update 3 (W4): NPCs stream through the same chunks as
	# vegetation/props — far NPCs are hidden (and stop walking) until
	# the player comes back into range.
	streamer.npcs = npcs
	missions = Missions.new()
	add_child(missions)
	missions.setup(player, self, p_hud, npcs, terrain_data)
	emit_signal("build_progress", "Loading activities...", 0.81)
	await get_tree().process_frame
	# v1.0.0 Update 2 Part B: playable activities (fishing pier,
	# village bazaar, meadow playground, peak viewpoint). Built
	# after missions so they can share its gold + HUD.
	activities = Activities.new()
	add_child(activities)
	activities.setup(self, player, p_hud, missions, terrain_data)
	_loadtime(t, "npcs+missions+activities")
	emit_signal("build_progress", "Applying quality...", 0.86)
	await get_tree().process_frame
	t = Time.get_ticks_msec()
	apply_quality(quality)
	apply_texture_quality(texture_quality)
	_apply_extra_settings()
	_loadtime(t, "apply_quality+textures+extra")
	emit_signal("build_progress", "Loading cars...", 0.92)
	built = true
	print("LOADTIME: build DONE total_ms=", Time.get_ticks_msec() - _load_t0)

# v1.0.0 Final (Worker 5): per-GLB merge progress (0.35-0.52) and
# per-group placement progress (0.52-0.58) feed the loading bar.
func _on_merge_progress(frac: float, file: String) -> void:
	emit_signal("build_progress", "Loading props... " + file, 0.35 + 0.17 * clampf(frac, 0.0, 1.0))

func _on_placement_progress(frac: float, step: String) -> void:
	emit_signal("build_progress", "Loading props... " + step, 0.52 + 0.06 * clampf(frac, 0.0, 1.0))

func _build_terrain() -> void:
	terrain_node = Terrain3D.new()
	terrain_node.name = "Terrain3D"
	terrain_node.region_size = 1024
	terrain_node.vertex_spacing = 2.0
	terrain_node.data_directory = "res://terrain"
	terrain_node.collision_mode = 1 # DYNAMIC_GAME: collision near the camera
	terrain_node.collision_layer = 1
	terrain_node.collision_mask = 1
	terrain_node.mesh_lods = 8
	# LOADTIME: the two loads below are the prime load suspects.
	# material.tres is 60 bytes; assets.tres is ~102 MB of ASCII
	# decimal (16 embedded 512x512 RGBA8+mipmap Images, ~6.6 MB of
	# text each) — the engine must parse ~22 M decimal numbers
	# before the terrain exists. Timed separately on purpose.
	# v1.0.0 Final (Worker 5): THREADED load. The old code did a
	# blocking ResourceLoader.load() here — the loading screen
	# froze for the whole parse (24.5 s on the VM before the
	# Worker 4 fix, ~0.3 s after it, but the pattern is what
	# matters on a slow phone). load_threaded_request + per-frame
	# status polling keeps the loading UI alive and moves the
	# progress bar while the file loads.
	var t_mat := Time.get_ticks_msec()
	var mat: Terrain3DMaterial = await _load_threaded(
		"res://terrain/material.tres", 0.05, 0.08, "Loading terrain... material")
	print("LOADTIME: load material.tres ms=", Time.get_ticks_msec() - t_mat)
	if mat != null:
		terrain_node.material = mat
	var t_assets := Time.get_ticks_msec()
	var assets: Terrain3DAssets = await _load_threaded(
		"res://terrain/assets.tres", 0.08, 0.20, "Loading terrain... textures")
	var _af := FileAccess.open("res://terrain/assets.tres", FileAccess.READ)
	print("LOADTIME: load assets.tres ms=", Time.get_ticks_msec() - t_assets,
		" bytes=", _af.get_length() if _af != null else -1,
		" (was 106664457 ASCII; fixed 2026-12-11, see tests/fix_assets_tres.py)")
	if assets != null:
		# v0.9.0 Update 3 (W2): apply the texture quality BEFORE the
		# assets are assigned to the terrain node. Terrain3D builds
		# its texture arrays once, at assignment; calling
		# update_texture_list() on a live terrain rebuilds them
		# empty (whole terrain renders as a grey checkerboard) and
		# no later swap restores it. So the swap must happen here,
		# pre-assignment (see texture_quality.gd + probe_u3_w2_iso).
		TextureQuality.apply_to_assets(texture_quality, assets)
		terrain_node.assets = assets
		terrain_assets = assets
		_fixup_textures(assets)
	add_child(terrain_node)
	terrain_data = terrain_node.data
	print("WORLD: terrain regions=", terrain_data.get_regions_active().size(),
		" range=", terrain_data.get_height_range())

# v1.0.0 Update 3 W1 — TRAIL MARKERS: the summit flag + cairn and
# the trailhead sign for the climbable snow mountain (trail in
# tests/generate_terrain.gd TRAIL_WAYPOINTS). Built from primitives
# (no new assets); grounded via ground_height(), so the markers sit
# on the terrain after any regen. The summit viewpoint stone circle
# (activities.gd VIEW_POS = (500,-3400)) already marks the photo
# spot, so the flag stands 4.5 m NORTH of it — on the flat summit
# pad, clear of the stones and out of the south-facing photo.
func _build_trail_markers() -> void:
	var root := Node3D.new()
	root.name = "TrailMarkers"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.35, 0.25, 0.15)
	# Summit flag: pole + red flag at (500,-3404.5).
	var sy := ground_height(500.0, -3404.5)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.09
	cyl.height = 4.5
	pole.mesh = cyl
	pole.position = Vector3(500.0, sy + 2.25, -3404.5)
	pole.material_override = wood
	root.add_child(pole)
	var flag := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(1.4, 0.8, 0.05)
	flag.mesh = fbox
	flag.position = Vector3(500.75, sy + 4.0, -3404.5)
	var flag_mat := StandardMaterial3D.new()
	flag_mat.albedo_color = Color(0.85, 0.12, 0.12)
	flag.material_override = flag_mat
	root.add_child(flag)
	# Cairn: three stacked stones beside the flag.
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.55, 0.55, 0.58)
	var cairn_y := ground_height(503.0, -3403.0)
	for i in 3:
		var stone := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		var s := 0.9 - float(i) * 0.2
		sbox.size = Vector3(s, 0.45, s)
		stone.mesh = sbox
		stone.position = Vector3(503.0, cairn_y + 0.22, -3403.0)
		stone.material_override = stone_mat
		root.add_child(stone)
		cairn_y += 0.45
	# Trailhead sign at (500,-1450): post + board + label.
	var ty := ground_height(500.0, -1450.0)
	var post := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(0.15, 2.2, 0.15)
	post.mesh = pbox
	post.position = Vector3(500.0, ty + 1.1, -1450.0)
	post.material_override = wood
	root.add_child(post)
	var board := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(2.2, 0.9, 0.08)
	board.mesh = bbox
	board.position = Vector3(500.0, ty + 2.2, -1450.0)
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.45, 0.33, 0.18)
	board.material_override = board_mat
	root.add_child(board)
	var label := Label3D.new()
	label.text = "SUMMIT TRAIL\n7 km to the top"
	label.position = Vector3(500.0, ty + 2.2, -1450.06)
	label.font_size = 64
	label.pixel_size = 0.01
	label.modulate = Color(1.0, 0.95, 0.8)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.shaded = false
	root.add_child(label)
	add_child(root)
	print("WORLD: trail markers built (summit flag + cairn, trailhead sign)")

func _fixup_textures(assets: Terrain3DAssets) -> void:
	# The generator saved ImageTextures inline; if any came back null
	# (import quirk), rebuild from the PNGs it also wrote.
	for i in assets.get_texture_count():
		var ta: Terrain3DTextureAsset = assets.get_texture(i)
		if ta == null:
			continue
		if ta.get_albedo_texture() == null:
			var path := "res://terrain/textures/%s.png" % ta.get_name()
			if ResourceLoader.exists(path):
				var tex: Texture2D = load(path)
				ta.set_albedo_texture(tex)
				print("WORLD: fixed texture ", ta.get_name(), " from PNG")
	assets.update_texture_list()

func _build_sky_water() -> void:
	# Environment: v0.5 REALISM — the golden-hour pink/purple sky was
	# the single biggest "not a photo" tell (every reference is bright
	# daylight with a BLUE sky). Daytime: blue sky, white horizon haze,
	# pale-blue distance fog, whiter sun higher in the sky, softer
	# shadows with a wider shadow range so trees/roofs cast visibly.
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ProceduralSkyMaterial.new()
	psm.sky_top_color = Color(0.22, 0.48, 0.88)
	psm.sky_horizon_color = Color(0.74, 0.83, 0.93)
	psm.sky_curve = 0.09
	psm.ground_bottom_color = Color(0.20, 0.22, 0.20)
	psm.ground_horizon_color = Color(0.60, 0.66, 0.68)
	psm.sun_angle_max = 30.0
	psm.sun_curve = 0.05
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# v0.6.0 Phase 3: sun 1.25 -> 1.45, ambient 1.15 -> 0.95. The
	# old balance washed every surface toward flat white-green
	# (ambient was nearly as strong as the sun, so nothing had a
	# shadow side). More sun / less sky fill gives real modelling:
	# lit faces warm, shadowed faces readable but darker, tree and
	# roof shadows that actually show on the ground.
	env.ambient_light_energy = 0.95 # v0.5c: 1.35 blew every mid-tone
	# colour out (lime grass, white flowers). Rock albedo is now
	# 0.58, so 1.15 keeps shadowed faces grey, not black.
	# faces near-black (rock albedo was already dark); the sky is the
	# fill light in the reference photos too.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	# v1.0.0 Final (cinematic, W3): ACES white point 6.0 — highlights
	# roll off to warm white instead of clipping (research technique
	# 1). Exposure is driven per time of day by DayNight (dawn/dusk
	# slightly lower, noon 1.05, night 0.85).
	env.tonemap_white = 6.0
	# Colour grading (technique 6): warm golden-hour grade by
	# default; DayNight crossfades it with the time of day (cooler
	# + desaturated at night, warmer + more saturated at dusk).
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.84, 0.92)
	env.fog_light_energy = 0.45
	env.fog_sun_scatter = 0.3
	env.fog_density = 0.00008
	env.fog_sky_affect = 0.6
	# Aerial perspective (technique 3): distant ridges fade toward
	# the sky colour instead of a white wall; DayNight raises it at
	# golden hour and lowers it at night. A whisper of height fog
	# for the valleys (kept tiny — a big value whites out the map).
	env.fog_aerial_perspective = 0.35
	env.fog_height_density = 0.0004
	env.glow_enabled = true
	env.glow_intensity = 0.25
	# Bloom with an HDR threshold (technique 5): only the sun, water
	# glint and lamps bloom, not the whole frame; softlight blend.
	# The quality gate (_apply_cinematic_fx) raises the intensity
	# on Med+ and turns glow off on Low.
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 1.0
	env.glow_strength = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Volumetric fog (technique 4) + SSR (technique 7): OFF here;
	# _apply_cinematic_fx enables them only on Med+ / High (the
	# Compatibility renderer the VM uses ignores them anyway).
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.015
	env.ssr_enabled = false
	# v0.7.0 W1: SSAO (contact shading) ON, modest settings. It is a
	# no-op in the Compatibility (GLES3) renderer the VM runner uses,
	# so it cannot be verified in VM screenshots — it takes effect on
	# the phone (Forward+/Mobile renderer), grounding trees/houses on
	# the ground. The quality/booster worker may want to gate it on
	# quality; this phase only enables it.
	env.ssao_enabled = true
	env.ssao_intensity = 0.7
	env.ssao_radius = 1.2
	env.ssao_power = 1.0
	world_env.environment = env
	add_child(world_env)
	# Sun: bright daytime, shadows on, wider range + soft blur
	# v0.7.0 W1 SOFT SHADOWS: lower sun (-58 -> -50 deg, longer
	# shadows that actually show under trees/houses), PSSM 4-split
	# shadows (crisper near the camera, softer far), max distance
	# 800 -> 600 m (denser shadow map over the play area), blur
	# 1.0 -> 2.0, opacity 0.85 (shadows are soft grey, not black
	# blobs). FPS Booster still kills shadows via shadow_enabled
	# (apply_quality / set_fps_booster, untouched by this phase).
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -135, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.45 # v0.5c: 1.35 + ambient 1.35 clipped colours
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 600.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_blur = 2.0
	sun.shadow_opacity = 0.85
	add_child(sun)
	# Water: one big plane at sea level (covers sea, river, lake)
	var water := MeshInstance3D.new()
	water.name = "Water"
	var pm := PlaneMesh.new()
	# v0.6.0 Phase 3: 9200 -> 16000 m. The old plane ended 500 m
	# past the terrain edge, so from the beach the sea stopped at a
	# hard white horizon strip (coast.png). Now the sea runs to the
	# fog, like the reference coast.
	pm.size = Vector2(16000, 16000)
	pm.subdivide_width = 128
	pm.subdivide_depth = 128
	water.mesh = pm
	var wshader: Shader = load("res://shaders/water.gdshader")
	var wmat := ShaderMaterial.new()
	wmat.shader = wshader
	# v0.6.0 Phase 3: shoreline foam mask (baked by the terrain
	# generator, res://terrain/foam_mask.png) — foam hugs the real
	# shoreline instead of whitening random wave crests.
	if ResourceLoader.exists("res://terrain/foam_mask.png"):
		wmat.set_shader_parameter("shore_mask", load("res://terrain/foam_mask.png"))
		wmat.set_shader_parameter("shore_foam", 1.0)
	water.material_override = wmat
	water.position = Vector3(0, 0, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# v0.9.0 Update 2 — REALISTIC CLOUDS: drifting billboard clouds.
	# ProceduralSkyMaterial has no clouds, and a custom sky shader
	# with raymarched clouds is too heavy for Low on a phone. Cheap
	# approach that looks good at 1920x1080: ~18 large soft billboards
	# (one shared procedural texture from WaterFX, one shared
	# unshaded material so DayNight can tint them all at once),
	# drifting slowly with the wind in DayNight._process.
	var cloud_tex := WaterFX.make_cloud_texture()
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_texture = cloud_tex
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cloud_mat.albedo_color = Color(1, 1, 1, 0.85)
	# v0.9.0 Update 4 Part A: a second, SOFTER shared material for
	# the wide base puff below — layered alpha (0.85 core / 0.65
	# top puff / 0.5 base) so the silhouette fades at the edges
	# instead of cutting off as a flat white billboard.
	var cloud_mat_soft := StandardMaterial3D.new()
	cloud_mat_soft.albedo_texture = cloud_tex
	cloud_mat_soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat_soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat_soft.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cloud_mat_soft.albedo_color = Color(1, 1, 1, 0.5)
	# v0.9.0 Update 3 Worker 2 — LAYERED clouds: a single flat quad
	# reads as a cardboard cut-out (every v090 sky shot). Each cloud
	# is now a small group: a main quad + a smaller "puff" quad offset
	# up/sideways with the same shared texture/material, so the
	# silhouette has two lobes and a stepped top instead of one flat
	# slab. Drift speed varies per cloud (see day_night.gd).
	# v0.9.0 Update 4 Part A: a THIRD quad — a wide, low, soft base
	# puff — so each cloud has three lobes (wide soft base + main
	# body + small top puff) and a stepped, fading silhouette
	# instead of a flat slab with a bump. Still one shared texture
	# and two shared materials; no sky rebuild.
	var clouds := Node3D.new()
	clouds.name = "Clouds"
	var crng := RandomNumberGenerator.new()
	crng.seed = 777
	for i in 18:
		var cgroup := Node3D.new()
		cgroup.name = "Cloud_%02d" % i
		var main_w := crng.randf_range(500.0, 950.0)
		var main_h := crng.randf_range(170.0, 320.0)
		var cm := MeshInstance3D.new()
		cm.name = "Main"
		var qm := QuadMesh.new()
		qm.size = Vector2(main_w, main_h)
		cm.mesh = qm
		cm.material_override = cloud_mat
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cgroup.add_child(cm)
		var puff := MeshInstance3D.new()
		puff.name = "Puff"
		var pqm := QuadMesh.new()
		pqm.size = Vector2(main_w * crng.randf_range(0.45, 0.65), main_h * crng.randf_range(0.55, 0.75))
		puff.mesh = pqm
		puff.material_override = cloud_mat
		puff.position = Vector3(crng.randf_range(-140.0, 140.0), crng.randf_range(25.0, 55.0), crng.randf_range(-50.0, 50.0))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cgroup.add_child(puff)
		# v0.9.0 Update 4 Part A: wide soft base puff (see above).
		var base := MeshInstance3D.new()
		base.name = "Base"
		var bqm := QuadMesh.new()
		bqm.size = Vector2(main_w * crng.randf_range(0.7, 0.95), main_h * crng.randf_range(0.4, 0.6))
		base.mesh = bqm
		base.material_override = cloud_mat_soft
		base.position = Vector3(crng.randf_range(-180.0, 180.0), crng.randf_range(-30.0, 0.0), crng.randf_range(-40.0, 40.0))
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cgroup.add_child(base)
		cgroup.position = Vector3(crng.randf_range(-3500.0, 3500.0),
			# v1.0.0 Update 2 Part B: cloud band 300-420 m (was
			# 380-560). The summit viewpoint sits at 569 m — inside
			# the OLD band, so the peak photo was a white cloud blur
			# (v100_u2_photo_1.png). With tops at 420 m the summit
			# stands ABOVE the clouds and the photo shows the world
			# + a cloud sea below. From the ground it reads the same.
			crng.randf_range(300.0, 420.0), crng.randf_range(-3500.0, 3500.0))
		clouds.add_child(cgroup)
	add_child(clouds)
	clouds_root = clouds # Worker 4: cloud-density setting needs the root
	# Moon billboard (hidden by day): DayNight positions it high in
	# the night sky and shows it when the night factor rises.
	var moon := MeshInstance3D.new()
	moon.name = "Moon"
	var mm := QuadMesh.new()
	mm.size = Vector2(220, 220)
	moon.mesh = mm
	var moon_mat := StandardMaterial3D.new()
	moon_mat.albedo_texture = WaterFX.make_moon_texture()
	moon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	moon.material_override = moon_mat
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon.visible = false
	add_child(moon)
	print("WORLD: sky+water built (clouds=18, moon billboard, water shader with scrolling normals)")

# v0.9.0 Update 3 (W4): texture quality. Records the level and swaps
# the streamer's road materials to the matching downsampled variant;
# Low also drops normal maps. Returns the computed texture bytes at
# the new level. Safe to call before build (stores the level for
# build()) and repeatedly.
# v0.9.0 Update 3 (W2): the TERRAIN texture swap does NOT happen
# here. Terrain3D builds its texture arrays once, when the assets
# are assigned to the terrain node, and any later rebuild (via
# update_texture_list()) produces empty arrays — the whole terrain
# renders as a grey checkerboard and no later swap restores it
# (proven by tests/probe_u3_w2_iso.gd). So the terrain swap runs
# only in _build_terrain, BEFORE assignment, at the level stored
# here. A runtime change (settings UI, save restore) therefore
# swaps the road materials immediately, but the terrain textures
# only change on the next build/load — that is a real limitation,
# not a bug in this function.
func apply_texture_quality(level: int) -> Dictionary:
	level = clampi(level, 0, 2)
	texture_quality = level
	var stats := TextureQuality.texture_bytes(level)
	if streamer != null:
		streamer.apply_texture_quality(level)
	print("WORLD: texture_quality=", TextureQuality.level_name(level),
		" tex_bytes=", stats.get("total", 0))
	return stats

func apply_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	var vp := get_viewport()
	var new_density: float = [0.35, 0.6, 1.0][quality]
	var new_radius := 1 if quality < 2 else 2
	match quality:
		0: # Low
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = LOW_PRESET_SCALE # 0.75, was 0.6 (phone evidence)
			vp.msaa_3d = Viewport.MSAA_DISABLED
			if sun:
				sun.shadow_enabled = false
		1: # Medium
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 0.8
			vp.msaa_3d = Viewport.MSAA_2X
			if sun:
				sun.shadow_enabled = true
		2: # High
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_4X
			if sun:
				sun.shadow_enabled = true
	if fps_booster:
		# FPS Booster ON: shadows + MSAA off, resolution scale is
		# dynamic (see _process) — it starts at 1.0 and drops toward
		# 0.6 when the frame rate falls.
		if sun:
			sun.shadow_enabled = false
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.scaling_3d_scale = booster_scale
	# v0.6.0 Phase 6: prop counts scale with quality too — rebuild
	# the prop buckets before the streamer re-materialises chunks.
	if props != null and props.prop_scale != new_density:
		props.rebuild(quality)
	# v0.2: the quality toggle now REALLY scales vegetation density — if the
	# density/radius changed after chunks were loaded, rebuild them.
	if streamer:
		if streamer.density_scale != new_density or streamer.radius != new_radius:
			streamer.density_scale = new_density
			streamer.radius = new_radius
			if streamer.loaded_count() > 0:
				streamer.rebuild()
			else:
				streamer.update_streaming()
		else:
			streamer.update_streaming()
	# v0.6.0 Phase 4: mission effects scale with quality too
	# (Low 0.35x particles, no confetti; Med 0.6x; High 1.0x).
	if missions != null and missions.effects != null:
		missions.effects.set_quality(quality)
	# v1.0.0 Final (cinematic, W3): expensive post effects are
	# gated by the quality preset (see _apply_cinematic_fx).
	_apply_cinematic_fx()
	print("WORLD: quality=", ["Low", "Medium", "High"][quality], " density=", new_density)

# v1.0.0 Final (cinematic, W3) — PERFORMANCE GUARDRAILS: every
# expensive effect is gated by the quality preset. Low (+ FPS
# Booster, the phone default) renders with ALL of them off:
# volumetric fog OFF, SSAO OFF, glow OFF, SSR OFF, flashlight beam
# OFF (pool only). Med gets glow + SSAO + volumetric fog; High
# adds SSR. DoF lives on the cinematic camera only (cinematic.gd)
# and is never enabled on the gameplay camera at any preset.
func _apply_cinematic_fx() -> void:
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	match quality:
		0: # Low
			env.volumetric_fog_enabled = false
			env.ssao_enabled = false
			env.glow_enabled = false
			env.ssr_enabled = false
		1: # Medium
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.015
			env.ssao_enabled = true
			env.glow_enabled = true
			env.glow_intensity = 0.6
			env.ssr_enabled = false
		2: # High
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.015
			env.ssao_enabled = true
			env.glow_enabled = true
			env.glow_intensity = 0.8
			env.ssr_enabled = true
	# Flashlight beam (visible shaft): Med+ only, Low keeps the pool.
	if player != null and player.has_method("set_flashlight_beam_enabled"):
		player.set_flashlight_beam_enabled(quality >= 1)
	print("WORLD: cinematic fx quality=", ["Low", "Medium", "High"][quality],
		" volfog=", env.volumetric_fog_enabled, " ssao=", env.ssao_enabled,
		" glow=", env.glow_enabled, " ssr=", env.ssr_enabled)

func _process(_delta: float) -> void:
	if built and streamer != null and player != null and player.controls_enabled:
		streamer.update_streaming()
	# Worker 4: menu_mode parks the Booster — on home/loading the
	# 3D behind the menu (cinematic orbit) renders at full 1.0 and
	# the dynamic scale never drops, so home/loading are always
	# sharp. Main sets menu_mode=false when play starts.
	if built and fps_booster and not menu_mode:
		# Dynamic resolution: count frames over each 2 s WALL window
		# and step the 3D scale from the REAL fps — below 25 fps step
		# down (min BOOSTER_MIN_SCALE = 0.75, was 0.6), above 45 fps
		# step back up (max 1.0).
		# (See the var comment: _delta under-reports frame time here,
		# so a delta-based timer/smoother runs ~9x slow on this VM.)
		if _booster_last_ms == 0:
			_booster_last_ms = Time.get_ticks_msec()
		_booster_frames += 1
		var now := Time.get_ticks_msec()
		if now - _booster_last_ms >= 2000:
			booster_fps = float(_booster_frames) * 1000.0 / maxf(1.0, float(now - _booster_last_ms))
			_booster_frames = 0
			_booster_last_ms = now
			var target := booster_scale
			if booster_fps < 25.0 and booster_scale > BOOSTER_MIN_SCALE:
				target = maxf(BOOSTER_MIN_SCALE, booster_scale - 0.1)
			elif booster_fps > 45.0 and booster_scale < 1.0:
				target = minf(1.0, booster_scale + 0.05)
			if target != booster_scale:
				booster_scale = target
				get_viewport().scaling_3d_scale = booster_scale
				print("WORLD: booster scale=", booster_scale, " fps=", int(booster_fps))

# v1.0.0 Final (Worker 4): EXTRA phone settings. Each is -1 Auto
# (follow the quality preset — today's behaviour) or an explicit
# override, applied AFTER apply_quality so the override wins.
# Shadow: 0 Off, 1 Low (300 m, 2 splits, blur 1), 2 High (600 m,
# 4 splits, blur 2). Clouds: 0 hide all, 1 first 6 of 18 groups,
# 2 all 18. NPC: explicit pedestrian counts (Few 6 / Normal 14 /
# Many 28 — the preset counts are 8/14/20/28). Draw: streamer
# radius 1/2/3 (3x3 / 5x5 / 7x7 chunks; 3 is Ultra's radius).
# All four are no-ops before build (world not built yet) and are
# re-applied by build() after apply_quality.
func set_shadow_quality(v: int) -> void:
	shadow_quality = clampi(v, -1, 2)
	if not built or sun == null:
		return
	_apply_shadow()

func _apply_shadow() -> void:
	if sun == null:
		return
	match shadow_quality:
		0:
			sun.shadow_enabled = false
		1:
			sun.shadow_enabled = true
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 300.0
			sun.shadow_blur = 1.0
			sun.shadow_opacity = 0.85
		2:
			sun.shadow_enabled = true
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_max_distance = 600.0
			sun.shadow_blur = 2.0
			sun.shadow_opacity = 0.85
		_:
			pass # -1 Auto: whatever apply_quality / Booster set stands
	print("WORLD: shadow_quality=", shadow_quality, " sun.shadow_enabled=", sun.shadow_enabled)

func set_cloud_density(v: int) -> void:
	cloud_density = clampi(v, -1, 2)
	if not built:
		return
	_apply_clouds()

func _apply_clouds() -> void:
	if clouds_root == null:
		return
	match cloud_density:
		0:
			clouds_root.visible = false
		1:
			clouds_root.visible = true
			for i in clouds_root.get_child_count():
				clouds_root.get_child(i).visible = i < 6
		2:
			clouds_root.visible = true
			for c in clouds_root.get_children():
				c.visible = true
		_:
			clouds_root.visible = true
			for c in clouds_root.get_children():
				c.visible = true
	print("WORLD: cloud_density=", cloud_density, " clouds_visible=",
		clouds_root.visible, " groups=", clouds_root.get_child_count())

func set_npc_density(v: int) -> void:
	npc_density = clampi(v, -1, 2)
	if not built or npcs == null:
		return
	_apply_npcs()

func _apply_npcs() -> void:
	if npcs == null:
		return
	match npc_density:
		0:
			npcs.set_pedestrian_count(6)
		1:
			npcs.set_pedestrian_count(14)
		2:
			npcs.set_pedestrian_count(28)
		_:
			npcs.set_pedestrian_count(NPCBuilder.PEDESTRIAN_COUNTS[clampi(quality, 0, 2)])
	if streamer != null:
		streamer.refresh_npc_visibility()
	print("WORLD: npc_density=", npc_density, " pedestrians=", npcs.pedestrian_count())

func set_draw_distance(v: int) -> void:
	draw_distance = clampi(v, -1, 2)
	if not built or streamer == null:
		return
	_apply_draw()

func _apply_draw() -> void:
	if streamer == null:
		return
	match draw_distance:
		0:
			streamer.radius = 1
		1:
			streamer.radius = 2
		2:
			streamer.radius = 3
		_:
			return # -1 Auto: preset radius stands (1, or 2/3 via Ultra)
	if streamer.loaded_count() > 0:
		streamer.rebuild()
	else:
		streamer.update_streaming()
	print("WORLD: draw_distance=", draw_distance, " streamer.radius=", streamer.radius)

func _apply_extra_settings() -> void:
	_apply_shadow()
	_apply_clouds()
	_apply_npcs()
	_apply_draw()

# v0.6.0 Phase 6: FPS Booster toggle. Turning it ON resets the
# dynamic scale to 1.0 and kills shadows + MSAA at once; turning it
# OFF restores the quality's static settings via apply_quality.
# (Worker 4: the dynamic floor is now BOOSTER_MIN_SCALE = 0.75.)
func set_fps_booster(b: bool) -> void:
	fps_booster = b
	if fps_booster:
		booster_scale = 1.0
		booster_fps = 60.0
		_booster_frames = 0
		_booster_last_ms = 0
		if built:
			var vp := get_viewport()
			if sun:
				sun.shadow_enabled = false
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_scale = booster_scale
	else:
		if built:
			apply_quality(quality)
	print("WORLD: fps_booster=", fps_booster)
