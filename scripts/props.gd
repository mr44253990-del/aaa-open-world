# RAKIB OPEN WORLD — Sketchfab props: runtime merge + placement
# Sketchfab GLBs are NEVER instanced raw (autumn_house = 276 meshes,
# lighthouse = 119): every file is merged once at load into per-material
# ArrayMesh templates (adapted from go-dot-game's proven merge code),
# recentred on XZ 0 with base at y = 0, scaled to a target size.
# Placement is deterministic (seeded) per zone. Pines/palms use MultiMesh.
class_name PropsBuilder
extends Node

const SKETCHFAB_DIR := "res://assets/sketchfab/"

# file, scale mode, target size (m), group radius (0 = single group), excludes
const PROP_DEFS := [
	# v0.6.0 Phase 2: the diorama base is EXCLUDED — polySurface637 is
	# the 50x50 m pale platform (autumn_house_4.png, yellow-spotted)
	# and polySurface638 is a 50x50 m flat BLACK plane at y=0. Merged
	# to a 9 m template they became a ~25 m white disc under EVERY
	# autumn house + the big grey slab in the jungle shot (the probe
	# tests/probe_discs.gd proved it). The house + car + tree stay.
	["autumn_house.glb", "height", 9.0, 0.0, ["polySurface637", "polySurface638"]],
	["simple_low_poly_village_buildings.glb", "height", 6.0, 0.8, []],
	["low_poly_-_soviet__apartment_building_8k.glb", "height", 18.0, 0.0, []],
	["low_poly_night_city_building_skyline.glb", "height", 60.0, 0.0, []],
	["asian_shop_pack_free_gameready.glb", "height", 7.0, 0.0, []],
	["low_poly__school_building.glb", "height", 12.0, 0.0, []],
	["mosque_low_poly.glb", "height", 20.0, 0.0, []],
	["bridge.glb", "length", 130.0, 0.0, []],
	["stylized_rowboat__wooden_dock.glb", "height", 4.0, 0.0, []],
	["boat.glb", "length", 24.0, 0.0, []],
	["fountain.glb", "height", 6.0, 0.0, []],
	["low_poly_waterfall_diorama.glb", "height", 30.0, 0.0, []],
	["the_lighthouse.glb", "height", 45.0, 0.0, []],
	["mountain_low_poly_for_distant_mountains.glb", "length", 1600.0, 0.0, []],
	["cliff.glb", "height", 120.0, 0.0, []],
	["low_poly_stone_cave.glb", "height", 25.0, 0.0, []],
	["handpainted_pine_tree.glb", "height", 12.0, 0.0, []],
	["palm_trees.glb", "height", 9.0, 2.0, []],
	["free_pack_-_stylized_hay_bale.glb", "height", 2.5, 1.0, []],
	# --- Batch 2 (9 files, verified 2026-12-09) ---
	["banana_tree_low_poly.glb", "height", 6.0, 0.0, []],
	["bamboo_bush.glb", "height", 3.0, 0.0, []],
	["jungle_tree.glb", "height", 18.0, 0.0, []],
	["stylized_bush.glb", "height", 1.2, 0.0, []],
	["fern_grass_02.glb", "height", 0.6, 0.0, []],
	["old_well_with_hanging_bucket.glb", "height", 3.0, 0.0, []],
	["low_poly_wooden_cart.glb", "length", 4.0, 0.0, []],
	["fence_pack_-_low_poly_game_ready.glb", "height", 1.5, 0.5, []],
	["low_poly_traditional_market_stall.glb", "height", 3.5, 0.0, []],
	# --- v0.4 REALISM (verified tri counts, 2026-12-09 probe_templates) ---
	# Light real trees (skip: pine_tree_big 44.8k, palm_tree2 14.1k,
	# oak_trees template[0] is a 157 m-wide scene cluster, maple 12.5k
	# used only x3). Grass: 9_vars 92 tris is the workhorse (skip
	# realistic_grass 51k, tuft 28.7k, wildflower_bouquet 36.8k).
	["birch_tree.glb", "height", 10.0, 0.0, []],
	["cypress_tree.glb", "height", 12.0, 0.0, []],
	["oak_tree.glb", "height", 10.0, 0.0, []],
	["sakura_tree.glb", "height", 9.0, 0.0, []],
	["maple_tree.glb", "height", 12.0, 0.0, []],
	["tree_unknown.glb", "height", 12.0, 0.0, []],
	["pine_small.glb", "height", 10.0, 0.0, []],
	["pine_tree.glb", "height", 12.0, 0.0, []],
	["grass_pack_9_vars.glb", "height", 0.8, 1.0, []],
	["grass_pack_4pcs.glb", "height", 0.6, 0.5, []],
	["grass_patches.glb", "height", 1.0, 0.0, []],
	["flowers_daisies.glb", "height", 0.5, 0.0, []],
	["flowers_bunch.glb", "height", 0.7, 0.0, []],
	["flower_single.glb", "height", 0.6, 0.0, []],
	["houses_free.glb", "height", 9.0, 1.0, []],
	["house_single.glb", "height", 8.0, 0.0, []],
	["house_pack_8.glb", "height", 9.0, 1.0, []],
	["city_buildings.glb", "height", 15.0, 1.0, []],
	["bush_simple.glb", "height", 1.2, 0.0, []],
	["bush_buxus.glb", "height", 1.5, 0.0, []],
	["rocks_lowpoly.glb", "height", 2.0, 0.5, []],
	["street_lights.glb", "height", 6.0, 1.0, []],
	# --- v0.6.0 Phase 1: Palworld batch (sess-630061060, verified 2026-12-09) ---
	# Sakura is a byte-identical duplicate of the existing sakura_tree.glb
	# (same md5) — NOT re-copied. grass_pack_15 excludes the Sketchfab
	# display platform ("Ground") + scale figure ("Man ref"): without the
	# excludes the template is a checkerboard box (probe_v060).
	# Lungwort (35.1k) + tuft_of_grass (28.7k) are hero-only (see _place_v060).
	["tuft_of_grass.glb", "height", 0.8, 0.0, []],
	["stylized_grass_tuft.glb", "height", 0.7, 0.0, []],
	["spring_lungwort.glb", "height", 0.9, 0.0, []],
	["stylized_flowers_dandelions.glb", "height", 0.7, 0.0, []],
	["coconut_tree.glb", "height", 9.0, 0.0, []],
	["mango_tree.glb", "height", 10.0, 0.0, []],
	["medieval_house.glb", "height", 8.0, 0.0, []],
	["farmhouse.glb", "height", 8.0, 0.0, []],
	["log_cabin.glb", "height", 7.0, 0.0, []],
	["barn.glb", "height", 7.0, 0.0, []],
	["windmill.glb", "height", 15.0, 0.0, []],
	["stone_lantern.glb", "height", 2.5, 0.0, []],
	["park_bench.glb", "height", 1.0, 0.0, []],
	["grass_pack_15.glb", "height", 0.8, 0.0, ["Ground", "Man ref"]],
	["big_old_tree.glb", "height", 18.0, 0.0, []],
	["aztec_temple.glb", "height", 12.0, 0.0, []],
	["stone_pack.glb", "height", 2.0, 2.0, []],
	# --- v0.7.0 W1: hero batch (sess-2986115311, verified 2026-12-10) ---
	# Houses are low-poly STYLISED with real roofs (not photoreal —
	# realistic houses under 50k tris were scarce). Fruit trees:
	# apple/orange/lemon + papaya (NO fruit per its author — leafy
	# tree only). Flowers pack2 is the cheap mass flower (216 tris);
	# the big flowers pack (7200 tris) is hero-only.
	["hero_house_1.glb", "height", 8.0, 0.0, []],
	["hero_house_2.glb", "height", 9.0, 0.0, []],
	["hero_house_3.glb", "height", 8.0, 0.0, []],
	["hero_house_4.glb", "height", 8.0, 0.0, []],
	["hero_house_5.glb", "height", 8.0, 0.0, []],
	["hero_house_sweet.glb", "height", 9.0, 0.0, []],
	["hero_house_small.glb", "height", 7.0, 0.0, []],
	["apple_tree.glb", "height", 8.0, 0.0, []],
	["orange_tree.glb", "height", 7.0, 0.0, []],
	["lemon_tree.glb", "height", 8.0, 0.0, []],
	["papaya_tree.glb", "height", 9.0, 0.0, []],
	["hero_flowers_pack.glb", "height", 0.9, 0.0, []],
	["hero_flowers_pack2.glb", "height", 0.7, 0.0, []],
	["hero_street_lamp.glb", "height", 6.0, 0.0, []],
	["hero_traffic_light.glb", "height", 5.0, 0.0, []],
	["hero_fire_hydrant.glb", "height", 1.0, 0.0, []],
	# hero_house_forest.glb DROPPED (v0.7.0 W1, turntable proof):
	# a full DIORAMA (house + tower + trees + garden on a thick
	# platform slab) — the same platform bug as autumn_house.
	# hero_traffic_sign.glb DROPPED (v0.7.0 W1): 7206 tris for a
	# 9.8 m-wide multi-sign pack + author-reported texture problem.
	# --- v0.9.0 Update 2 (Worker 3): 6 new trees, sess-3765608656 ---
	# Tri counts probed in Godot (tests/probe_v090_trees.log):
	# palm 571 / tropical palm 3460 / willow 6258 / banana plant 4342
	# / pine v090 2173 / cherry blossom 7920.
	# banyan_tree.glb is NOT in this list: it is 24 flat TaroLeaf
	# meshes squashed to 0.02 m tall (tests/probe_v090_banyan2.log) —
	# a ground-cover patch, not a tree. Scaling it to 18 m tall makes
	# it 4.5 km wide, so it is DROPPED (file stays in assets/
	# sketchfab/ unplaced, see CREDITS.md). pine_tree_v090.glb is a
	# DIFFERENT model from the existing pine_tree.glb (different md5),
	# so it keeps its own name instead of overwriting it.
	["palm_tree_v090.glb", "height", 9.0, 0.0, []],
	["tropical_palm_tree.glb", "height", 9.0, 0.0, []],
	["willow_tree.glb", "height", 12.0, 0.0, []],
	["banana_plant.glb", "height", 6.0, 0.0, []],
	["pine_tree_v090.glb", "height", 12.0, 0.0, []],
	["cherry_blossom_tree.glb", "height", 9.0, 0.0, []],
]

var templates: Dictionary = {} # file -> Array of {mesh, height, radius, tris}
var terrain: Terrain3DData
var _bobbing: Array = [] # {node, base_y, phase}
# v0.6.0 Phase 3: materials already foliage-brightened (by instance
# id) — a multi-group GLB must not be brightened once per group.
var _brightened_mats: Dictionary = {}
# v0.4: roof caps collected during placement, merged into one mesh at
# the end of build_all — a coloured slab on top of every building so
# roofs are identifiable from above (the v0.3 aerial showed no roofs).
var _roofs: Array = [] # {pos, w, h, col, rot}
const ROOF_COLS := [
	Color(0.72, 0.30, 0.20), # terracotta
	Color(0.32, 0.35, 0.40), # slate blue-grey
	Color(0.48, 0.32, 0.20), # brown
	Color(0.22, 0.38, 0.24), # dark green
	Color(0.62, 0.22, 0.18), # brick red
	Color(0.45, 0.45, 0.47), # grey
]

# v0.7.0 W1: the 7 hero houses (sess-2986115311) for the city-centre
# GLB pick — round-robin by hash. Tri counts (probe_v070_hero):
# 1979 / 2012 / 3700 / 4278 / 4503 / 4690 / 4742. (An 8th house,
# hero_house_forest, was dropped: it is a diorama on a platform slab.)
const HERO_HOUSES := ["hero_house_1.glb", "hero_house_2.glb", "hero_house_3.glb", "hero_house_4.glb", "hero_house_5.glb", "hero_house_sweet.glb", "hero_house_small.glb"]

var prop_scale := 1.0 # quality scale for prop counts: Low 0.35 / Med 0.6 / High 1.0

# v0.6.0 Phase 6 — CHUNK STREAMING for props. The old build created
# ~40 GLOBAL MultiMeshes + ~150 global MeshInstances + 4 global
# merged meshes (~8.9M tris on High, always in memory, always
# submitted to the GPU). Now placement writes into per-chunk BUCKETS
# and the ChunkStreamer materialises only the loaded chunks (see
# build_prop_chunk); far chunks are freed on unload, so tris / draw
# calls / memory scale with the loaded radius, not the whole map.
# The chunk grid is IDENTICAL to streaming.gd: 8x8 chunks of 1000 m,
# chunk (cx,cz) covers x in [cx*1000-4000, +1000), same for z.
# Placement RULES are unchanged (same seeds, same RNG order, same
# positions) — only the container changed, so the minimap painter
# (tests/generate_minimap.gd, which mirrors these rules) stays true.
const PROP_CHUNKS := 8
const PROP_CHUNK_SIZE := 1000.0

static func chunk_of_xz(x: float, z: float) -> Vector2i:
	return Vector2i(
		clampi(int(floor((x + 4000.0) / PROP_CHUNK_SIZE)), 0, PROP_CHUNKS - 1),
		clampi(int(floor((z + 4000.0) / PROP_CHUNK_SIZE)), 0, PROP_CHUNKS - 1))

# Buckets (placement-time only, plain data — no scene nodes):
# _mm_buckets: "label|cx|cz" -> {"mesh","tris","shadow","xfs":[],"cols":[]}
# _inst_buckets: "cx|cz" -> [{"template","pos","rot","scale","bob","phase"}]
# _mesh_buckets: "matkey|cx|cz" -> MeshBuilder (city/roof/lamp/car/path)
var _mm_buckets: Dictionary = {}
var _inst_buckets: Dictionary = {}
var _mesh_buckets: Dictionary = {}
var _canopy_mesh: Mesh = null
var _mats: Dictionary = {} # matkey -> shared Material (created once)
const _MESH_SHADOW := {"city": true, "roof": false, "lamp": true, "car": true, "path": false}

func _mm_add(label: String, mesh: Mesh, tris: int, shadow: bool, xf: Transform3D, col: Color = Color(-1, -1, -1)) -> void:
	var c := chunk_of_xz(xf.origin.x, xf.origin.z)
	var key := "%s|%d|%d" % [label, c.x, c.y]
	var b: Dictionary
	if _mm_buckets.has(key):
		b = _mm_buckets[key]
	else:
		b = {"mesh": mesh, "tris": tris, "shadow": shadow, "xfs": [], "cols": []}
		_mm_buckets[key] = b
	(b["xfs"] as Array).append(xf)
	if col.r >= 0.0:
		(b["cols"] as Array).append(col)

func _mesh_builder_for(matkey: String, x: float, z: float) -> VegetationBuilder.MeshBuilder:
	var c := chunk_of_xz(x, z)
	var key := "%s|%d|%d" % [matkey, c.x, c.y]
	if _mesh_buckets.has(key):
		return _mesh_buckets[key]
	var mb := VegetationBuilder.MeshBuilder.new()
	_mesh_buckets[key] = mb
	return mb

func _mat_for(matkey: String) -> Material:
	if _mats.has(matkey):
		return _mats[matkey]
	var mat := StandardMaterial3D.new()
	match matkey:
		"city":
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.9
		"roof":
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.85
		"lamp":
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.8
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.9, 0.55)
			mat.emission_energy_multiplier = 0.35
		"car":
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.6
		"path":
			mat.albedo_texture = load("res://terrain/textures/dirt.png")
			mat.albedo_color = Color(0.95, 0.92, 0.88)
			mat.vertex_color_use_as_albedo = true
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 1.0
		_:
			mat.vertex_color_use_as_albedo = true
			mat.roughness = 0.9
	_mats[matkey] = mat
	return mat

# v1.0.0 Final (Worker 5): STAGED props build. The old build_all()
# merged all 13 GLBs + ran all placement in ONE synchronous block
# (~10.8 s on the VM) — the loading screen froze solid for the
# whole stage, spinner and progress bar included. The merge is now
# a coroutine (one awaited frame per GLB, merge_progress emitted
# so the loading screen can show per-file progress) and placement
# is a coroutine too (one frame between placement groups).
# build_all() keeps its old synchronous-looking call shape for
# existing callers: it awaits both coroutines itself.
signal merge_progress(frac: float, file: String)
signal placement_progress(frac: float, step: String)

func merge_templates(p_quality: int = 2) -> void:
	prop_scale = [0.35, 0.6, 1.0][clampi(p_quality, 0, 2)]
	for i in PROP_DEFS.size():
		var def: Array = PROP_DEFS[i]
		var arr: Array = _merge_glb(SKETCHFAB_DIR + def[0], def[1], float(def[2]), float(def[3]), def[4])
		templates[def[0]] = arr
		print("PROPS: ", def[0], " -> ", arr.size(), " template(s), tris=",
			arr.reduce(func(acc: int, t: Dictionary) -> int: return acc + int(t["tris"]), 0))
		emit_signal("merge_progress", float(i + 1) / float(PROP_DEFS.size()), String(def[0]))
		await get_tree().process_frame

func place_all() -> Node3D:
	# Placement groups in the same order as _run_placement, but
	# yielding a frame between groups so the loading UI stays alive.
	var root := Node3D.new()
	root.name = "Props"
	var groups: Array = [
		["_place_fixed", "Fixed props"], ["_place_city_street", "City street"],
		["_place_city_blocks", "City blocks"], ["_place_trees", "Trees"],
		["_place_realism", "Realism props"], ["_place_canopy_layer", "Canopy"],
		["_place_v060", "v0.6 props"], ["_place_v070_hero", "Hero houses"],
		["_place_v090_trees", "New trees"], ["_place_v090_roads", "Dirt roads"],
		["_place_new", "New props"], ["_place_boats", "Boats"],
		["_build_roofs", "Roofs"],
	]
	for gi in groups.size():
		call(String(groups[gi][0]), root)
		emit_signal("placement_progress", float(gi + 1) / float(groups.size()), String(groups[gi][1]))
		await get_tree().process_frame
	if root.get_child_count() > 0:
		push_warning("PROPS: %d nodes leaked into Props root — a _place_* still add_child()s" % root.get_child_count())
	return root

func build_all(p_terrain: Terrain3DData, p_quality: int = 2) -> Node3D:
	terrain = p_terrain
	await merge_templates(p_quality)
	var root := await place_all()
	return root

# v0.6.0 Phase 6: placement runs into per-chunk BUCKETS (no scene
# nodes) — the ChunkStreamer materialises each loaded chunk from
# them (see build_prop_chunk). `root` is a throwaway parent kept so
# the _place_* call sites stay unchanged; if any of them still
# add_child()s a node, it lands here and the warning below fires
# instead of silently going global again.
func _run_placement() -> void:
	var root := Node3D.new()
	root.name = "PlacementRoot"
	add_child(root)
	_place_fixed(root)
	_place_city_street(root)
	_place_city_blocks(root) # v0.5: dense procedural block houses + street trees
	_place_trees(root)
	_place_realism(root)
	_place_canopy_layer(root) # v0.6.0 Phase 3: cheap closed canopy
	_place_v060(root)
	_place_v070_hero(root) # v0.7.0 W1: hero houses / fruit trees / flowers / street props
	_place_v090_trees(root) # v0.9.0 Update 2: 6 new trees (jungle / river / coast / streets)
	_place_v090_roads(root) # v0.9.0 Update 2: dirt-road connectors (bridge + village + jungle path)
	_place_new(root)
	_place_boats(root)
	_build_roofs(root)
	if root.get_child_count() > 0:
		push_warning("PROPS: %d nodes leaked into PlacementRoot — a _place_* still add_child()s" % root.get_child_count())
	root.queue_free()

# v0.6.0 Phase 6: re-run placement at a new quality (prop counts
# scale with prop_scale). Templates are NOT re-merged — only the
# buckets are rebuilt. The streamer then re-materialises the loaded
# chunks from the fresh buckets (see World.apply_quality).
func rebuild(p_quality: int) -> void:
	prop_scale = [0.35, 0.6, 1.0][clampi(p_quality, 0, 2)]
	_mm_buckets.clear()
	_inst_buckets.clear()
	_mesh_buckets.clear()
	_roofs.clear()
	_bobbing.clear()
	_canopy_mesh = null
	_run_placement()
	print("PROPS: rebuilt prop_scale=", prop_scale, " mm_buckets=", _mm_buckets.size(), " inst_chunks=", _inst_buckets.size(), " mesh_chunks=", _mesh_buckets.size())

# v0.6.0 Phase 6: materialise one chunk's props from the buckets.
# Called by ChunkStreamer._load_chunk; the returned node is freed
# (with everything under it) when the chunk unloads. Returns null
# when the chunk has no props at all (e.g. open sea).
func build_prop_chunk(cx: int, cz: int) -> Node3D:
	var root := Node3D.new()
	root.name = "PropsChunk_%d_%d" % [cx, cz]
	var any := false
	for key in _mm_buckets.keys():
		var parts := (key as String).split("|")
		if int(parts[1]) != cx or int(parts[2]) != cz:
			continue
		var b: Dictionary = _mm_buckets[key]
		var xfs: Array = b["xfs"]
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = b["mesh"]
		var cols: Array = b["cols"]
		if not cols.is_empty():
			mm.use_colors = true
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			if mm.use_colors:
				mm.set_instance_color(i, cols[i])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(b["shadow"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(inst)
		any = true
	var ikey := "%d|%d" % [cx, cz]
	if _inst_buckets.has(ikey):
		for rec in _inst_buckets[ikey]:
			var mi := MeshInstance3D.new()
			mi.mesh = (rec["template"] as Dictionary)["mesh"]
			mi.position = rec["pos"]
			mi.rotation.y = float(rec["rot"])
			var sc := float(rec["scale"])
			if sc != 1.0:
				mi.scale = Vector3.ONE * sc
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(mi)
			if bool(rec["bob"]):
				_bobbing.append({"node": mi, "base_y": float((rec["pos"] as Vector3).y), "phase": float(rec["phase"])})
			any = true
	for key in _mesh_buckets.keys():
		var parts2 := (key as String).split("|")
		if int(parts2[1]) != cx or int(parts2[2]) != cz:
			continue
		var mb: VegetationBuilder.MeshBuilder = _mesh_buckets[key]
		var mesh := mb.build()
		if mesh == null:
			continue
		var mi2 := MeshInstance3D.new()
		mi2.mesh = mesh
		mi2.material_override = _mat_for(parts2[0])
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(_MESH_SHADOW.get(parts2[0], true)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi2)
		any = true
	if not any:
		root.free()
		return null
	return root

# v0.6.0 Phase 6: placement stats for one chunk, from the buckets
# (no nodes needed) — instances, tris and node count the streamer
# will materialise for it.
func chunk_prop_stats(cx: int, cz: int) -> Dictionary:
	var instances := 0
	var tris := 0
	var nodes := 0
	for key in _mm_buckets.keys():
		var parts := (key as String).split("|")
		if int(parts[1]) != cx or int(parts[2]) != cz:
			continue
		var b: Dictionary = _mm_buckets[key]
		var n := (b["xfs"] as Array).size()
		instances += n
		tris += n * int(b["tris"])
		nodes += 1
	var ikey := "%d|%d" % [cx, cz]
	if _inst_buckets.has(ikey):
		for rec in _inst_buckets[ikey]:
			instances += 1
			tris += int((rec["template"] as Dictionary)["tris"])
			nodes += 1
	for key in _mesh_buckets.keys():
		var parts2 := (key as String).split("|")
		if int(parts2[1]) != cx or int(parts2[2]) != cz:
			continue
		var mb: VegetationBuilder.MeshBuilder = _mesh_buckets[key]
		tris += mb.indices.size() / 3
		nodes += 1
	return {"instances": instances, "tris": tris, "nodes": nodes}

# v0.6.0 Phase 6: placement stats for the WHOLE map (all buckets) —
# the old global tri budget, for comparison with the streamed one.
func total_prop_stats() -> Dictionary:
	var instances := 0
	var tris := 0
	var nodes := 0
	for key in _mm_buckets.keys():
		var b: Dictionary = _mm_buckets[key]
		var n := (b["xfs"] as Array).size()
		instances += n
		tris += n * int(b["tris"])
		nodes += 1
	for key in _inst_buckets.keys():
		for rec in _inst_buckets[key]:
			instances += 1
			tris += int((rec["template"] as Dictionary)["tris"])
			nodes += 1
	for key in _mesh_buckets.keys():
		var mb: VegetationBuilder.MeshBuilder = _mesh_buckets[key]
		tris += mb.indices.size() / 3
		nodes += 1
	return {"instances": instances, "tris": tris, "nodes": nodes}

# v0.6.0 Phase 3: JUNGLE CANOPY LAYER. Closing the canopy with
# 13.7k-tri jungle trees is unaffordable (trees are 15-20 m apart
# and the hills read as bare green between them), so the canopy is
# a cheap layer: crossed quads with a procedural leaf texture
# (alpha scissor, res://assets/canopy_leaf.png) in two horizontal
# layers over the jungle core — a top canopy (13-19 m) and an
# understory (6-9 m). From inside, leaf masses cover the sky; from
# above, the core reads as closed green canopy. One cluster mesh:
# v1.0.0 Final (cinematic, W3): a TENT — 2 horizontal quads (one
# flat 4.5 m, one pitched ~35 deg) + 2 vertical crossed quads,
# 8 tris/instance. ~17k instances on High = ~136k tris.
func _place_canopy_layer(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60603
	# cluster mesh (local space, centre y=0)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var add_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var base := verts.size()
		verts.append_array([a, b, c, d])
		normals.append_array([n, n, n, n])
		uvs.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	# v0.6.0 Phase 3b: 6 m clumps, not 9 m sheets — the 9 m
	# horizontal quads tiled into a flat camouflage ceiling
	# (jungle.png v3). One horizontal + 2 vertical crossed quads.
	# v1.0.0 Final (cinematic, W3): the single FLAT horizontal quad
	# is what reads as torn paper at eye level (the jungle compare
	# camera sits inside the canopy layer). Now a TENT: the flat
	# quad shrinks to 4.5 m and a SECOND horizontal quad is pitched
	# ~35 deg, so each clump has two sloped leaf planes meeting at
	# a ridge instead of one flat sheet — a crown with volume from
	# below and the side, not a ceiling. 4 quads = 8 tris/instance.
	add_quad.call(Vector3(-2.25, 0, -2.25), Vector3(2.25, 0, -2.25), Vector3(2.25, 0, 2.25), Vector3(-2.25, 0, 2.25), Vector3.UP)
	add_quad.call(Vector3(-2.25, 1.27, -1.86), Vector3(2.25, 1.27, -1.86), Vector3(2.25, -1.27, 1.86), Vector3(-2.25, -1.27, 1.86), Vector3(0, 0.825, 0.565))
	add_quad.call(Vector3(-3.0, -1.2, 0), Vector3(3.0, -1.2, 0), Vector3(3.0, 1.2, 0), Vector3(-3.0, 1.2, 0), Vector3.BACK)
	add_quad.call(Vector3(0, -1.2, -3.0), Vector3(0, -1.2, 3.0), Vector3(0, 1.2, 3.0), Vector3(0, 1.2, -3.0), Vector3.LEFT)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var cmesh := ArrayMesh.new()
	cmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/canopy_leaf.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	# v0.6.0 Phase 3d: emission lift. The horizontal quads' underside
	# gets almost no sun (normal points down) and rendered BLACK in
	# jungle.png 3b. Emission with the same leaf texture lifts the
	# shadow side to readable dark green without washing the top.
	mat.emission_enabled = true
	mat.emission_texture = load("res://assets/canopy_leaf.png")
	mat.emission_energy_multiplier = 0.4
	cmesh.surface_set_material(0, mat)
	# v0.6.0 Phase 6: the mesh is built once and shared; the
	# instances are bucketed per chunk (see _place_canopy_disc).
	_canopy_mesh = cmesh
	# placements: two layers over the jungle core circle (-2350,-1250)
	# r=550 — covers the jungle village, the dirt path and the herbs
	# area (all three jungle cameras sit inside it).
	# v0.7.0 W1: canopy CLOSER (top 11->9 m, understory 16->13 m) —
	# the v0.6 jungle still read as bare green hill between trees.
	# ~17k instances, ~100k tris — the cheapest way to close the canopy.
	var centre := Vector2(-2350, -1250)
	var n := 0
	n += _place_canopy_disc(centre, 550.0, 9.0, 12.0, 21.0, rng)
	n += _place_canopy_disc(centre, 550.0, 13.0, 6.0, 9.0, rng)
	print("PROPS: canopy layer instances=", n, " tris=", n * 8)

func _place_canopy_disc(centre: Vector2, radius: float, spacing: float, h_min: float, h_max: float, rng: RandomNumberGenerator) -> int:
	var n := 0
	var gx := -radius
	while gx <= radius:
		var gz := -radius
		while gz <= radius:
			var px := centre.x + gx + rng.randf_range(-spacing * 0.4, spacing * 0.4)
			var pz := centre.y + gz + rng.randf_range(-spacing * 0.4, spacing * 0.4)
			if Vector2(px - centre.x, pz - centre.y).length() > radius:
				gz += spacing
				continue
			# quality scale: Low/Med keep a subset (deterministic per seed)
			if rng.randf() > prop_scale:
				gz += spacing
				continue
			var gh := ground_y(px, pz)
			if gh < 1.0 or gh > 200.0 or ZoneLogic.jungle_mask(px, pz) < 0.4:
				gz += spacing
				continue
			var sc := 0.8 + rng.randf() * 0.6
			var cy := gh + h_min + rng.randf() * (h_max - h_min)
			# v0.6.0 Phase 3b: random tilt (±18 deg) — perfectly
			# horizontal quads tiled into a flat ceiling (jungle.png
			# v3). Tilted clumps at varied heights read as foliage.
			var cbasis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.FORWARD, rng.randf_range(-0.3, 0.3))
			var col := Color(0.70 + rng.randf() * 0.35, 0.75 + rng.randf() * 0.30, 0.65 + rng.randf() * 0.30)
			# v0.6.0 Phase 6: bucket per chunk instead of one global MultiMesh.
			# v1.0.0 Final (cinematic, W3): 4 quads = 8 tris now (the
			# tent canopy has two horizontal leaf planes, not one).
			_mm_add("canopy", _canopy_mesh, 8, false, Transform3D(cbasis.scaled(Vector3.ONE * sc), Vector3(px, cy, pz)), col)
			n += 1
			gz += spacing
		gx += spacing
	return n

# v0.5 REALISM — dense city blocks. The v0.4 aerial showed a road grid
# with EMPTY green blocks because the ~55 GLB houses were scattered over
# 4.8 km². Real GLB houses at reference density (20-30 m apart) would
# cost ~2M tris, so the block interiors are procedural: a wall box +
# pitched pyramid roof per house, ~30 tris each, on a 30 m grid (v0.6.0
# Phase 2: was 42 m) with hash jitter and ~15% skipped as yards/gardens
# (was 30%). ~2700 houses for ~55k tris — from above the town finally
# reads as a town (roof colours vary per house), and ~230 REAL GLB
# houses (see _city_glb_at) sit in the town core so the streets read as
# real houses at eye level too. Street trees (trunk + round canopy blob)
# line every street so the grid reads green from above.
# The grid logic is DETERMINISTIC (sin-hash, no RNG) and is mirrored in
# tests/generate_minimap.gd so the minimap shows the same roofs.
static func _block_hash(x: float, z: float) -> float:
	var v := sin(x * 12.9898 + z * 78.233) * 43758.5453
	return v - floor(v)

static func _block_house_at(x: float, z: float) -> bool:
	# same rule as the minimap painter — keep them in sync
	if ZoneLogic.city_mask(x, z) < 0.55:
		return false
	if _near_street_static(x, z, 20.0):
		return false
	if absf(x) < 50.0 and z > 0.0 and z < 1800.0:
		return false # main street frontage strip (real GLB buildings)
	if absf(x) < 100.0 and absf(z - 1200.0) < 150.0:
		return false # spawn plaza
	if _block_hash(x, z) < 0.15:
		return false # yards / gardens (v0.6.0 Phase 2: was 0.30 — the
		# town was 30% empty lawn; 15% leaves small lawns, not fields)
	return true

# v0.9.0 Update 2: COHERENT ROOF PALETTE PER CITY BLOCK. The old
# per-house random pick made the aerial read as confetti dots — every
# roof a different colour. Now each 300 m block gets ONE palette (a
# main colour + an accent, 75/25), so the town reads as districts
# from above. Deterministic (sin-hash, no RNG) and mirrored in
# tests/generate_minimap.gd — keep the rule in sync or the map lies.
static func _block_roof_col(x: float, z: float) -> Color:
	var bi := int(floor((x + 900.0) / 300.0))
	var bj := int(floor(z / 300.0))
	var main_i := int(_block_hash(float(bi) * 3.1, float(bj) * 7.7) * float(ROOF_COLS.size())) % ROOF_COLS.size()
	var acc_i := (main_i + 1 + int(_block_hash(float(bi) * 5.3, float(bj) * 2.9) * 5.0)) % ROOF_COLS.size()
	if _block_hash(x * 1.3, z * 1.7) < 0.75:
		return ROOF_COLS[main_i]
	return ROOF_COLS[acc_i]

# v0.7.0 W1 HERO HOUSES: the town core is REAL GLB houses now, not
# coloured boxes. Inner core (spawn streets, |x|<=300, z 600..1800)
# is 65% GLB; outer core 25% — procedural boxes survive only in the
# outer blocks. Mirrored in tests/generate_minimap.gd — keep the
# thresholds in sync or the map will lie.
static func _city_glb_at(x: float, z: float) -> bool:
	if absf(x) > 630.0 or z < 210.0 or z > 2100.0:
		return false
	if not _block_house_at(x, z):
		return false
	var inner := absf(x) <= 300.0 and z >= 600.0 and z <= 1800.0
	var th := 0.65 if inner else 0.25
	return _block_hash(x * 7.0, z * 7.0) < th

static func _near_street_static(x: float, z: float, half_w: float) -> bool:
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		if absf(x - sx) < half_w:
			return true
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		if absf(z - sz) < half_w:
			return true
	return false

const BLOCK_WALL_COLS := [
	Color(0.85, 0.80, 0.70), # cream
	Color(0.80, 0.72, 0.55), # sand
	Color(0.78, 0.78, 0.76), # light grey
	Color(0.70, 0.45, 0.35), # brick
	Color(0.65, 0.72, 0.80), # pale blue
	Color(0.92, 0.90, 0.85), # white
	Color(0.75, 0.65, 0.50), # tan
]

# v0.6.0 Phase 3: 3-lobe canopy (was: one 5-sided bipyramid that
# read as a flat green umbrella / pyramid up close — city_spawn.png).
# Three overlapping boulders around the crown + a smaller top lobe,
# each a slightly different shade (light on top, dark underneath),
# so the crown reads as a leafy tree, not a geometric solid.
# Cost: 4 boulders x 10 tris = 40 tris/tree (was 10) — +26k tris
# for all ~860 street trees.
static func _street_canopy(mb: VegetationBuilder.MeshBuilder, tx: float, th: float, tz: float, tc: Color, rng: RandomNumberGenerator, hx: float, hz: float) -> void:
	var ang := _block_hash(hx, hz) * TAU
	var c := cos(ang)
	var s := sin(ang)
	# trunk 3.0 m
	mb.add_box(Vector3(tx, th + 1.5, tz), Vector3(0.5, 3.0, 0.5), Color(0.35, 0.22, 0.12))
	var r0 := 1.7 + _block_hash(hx * 2.0, hz) * 0.4
	var top_c := Color(minf(tc.r * 1.25, 1.0), minf(tc.g * 1.25, 1.0), minf(tc.b * 1.25, 1.0))
	var dark_c := Color(tc.r * 0.75, tc.g * 0.75, tc.b * 0.75)
	var offs := [Vector3(1.1, 0, 0), Vector3(-0.9, 0, 0.6), Vector3(-0.2, 0, -1.0)]
	var cols := [tc, dark_c, tc]
	for li in 3:
		var o: Vector3 = offs[li]
		var ro := Vector3(o.x * c - o.z * s, 0, o.x * s + o.z * c)
		mb.add_boulder(Vector3(tx + ro.x, th + 4.0, tz + ro.z), r0, cols[li], rng)
	mb.add_boulder(Vector3(tx + 0.2, th + 5.1, tz - 0.2), r0 * 0.75, top_c, rng)

func _place_city_blocks(root: Node3D) -> void:
	# v0.6.0 Phase 6: procedural houses + street trees go into
	# per-chunk "city" MeshBuilders and the GLB houses into per-chunk
	# MultiMesh buckets — no global merged mesh anymore.
	var houses := 0
	var glb_houses := 0
	var trees := 0
	# v0.6.0 Phase 2 — DENSE 30 m grid (was 42 m). Houses 18-24 m wide
	# on a 30 m pitch with ±7 m jitter = street-aligned rows with
	# SMALL lawns (6-12 m gaps), not 30 m of empty grass per house.
	# v0.7.0 W1 — ~65% of inner-core cells / 25% of outer-core cells
	# are REAL GLB houses (see _city_glb_at, ~850 houses, ~770k tris);
	# the rest stay procedural (box + pitched pyramid roof, ~20 tris).
	# --- block houses on a 30 m grid ---
	var gx := -900.0
	while gx <= 900.0:
		var gz := 0.0
		while gz <= 2400.0:
			var jx := gx + (_block_hash(gx, gz) - 0.5) * 14.0
			var jz := gz + (_block_hash(gz, gx) - 0.5) * 14.0
			if _city_glb_at(jx, jz):
				var gh := ground_y(jx, jz)
				if gh > 1.0 and gh < 60.0:
					# v0.7.0 W1: weighted CHEAP (probe_v070_tris: barn
					# 253 / medieval 693 / farmhouse 2479 / log cabin
					# 8776 tris) + 18% HERO houses (probe_v070_hero:
					# ~2-10k tris each). Hero picks are quality-scaled
					# (hash < prop_scale) so Low/Med fall back to barn
					# instead of carrying ~4.6k-tri houses everywhere.
					# NO _roof_for cap: every GLB has its own real roof.
					var pick := _block_hash(jx * 3.1, jz * 3.7)
					var gf := "barn.glb"
					if pick < 0.45:
						gf = "barn.glb"
					elif pick < 0.68:
						gf = "medieval_house.glb"
					elif pick < 0.79:
						gf = "farmhouse.glb"
					elif pick < 0.97:
						if _block_hash(jx * 9.1, jz * 9.7) < prop_scale:
							gf = HERO_HOUSES[int(_block_hash(jx * 5.3, jz * 5.9) * 7.0) % 7]
						else:
							gf = "barn.glb"
					else:
						gf = "log_cabin.glb"
					var grot := 0.0 if _block_hash(jx, jz) < 0.5 else PI * 0.5
					var gsc := 0.9 + _block_hash(jx * 5.0, jz * 5.0) * 0.3
					var gt: Dictionary = (templates[gf] as Array)[0]
					# v0.9.0 Update 1: ground the house — sink its base
					# to the lowest terrain point under its footprint
					# (template AABB half-width x scale), so no edge
					# overhangs a slope gap. Keeps the -0.3 sink.
					var gab: AABB = (gt["mesh"] as Mesh).get_aabb()
					var ghalf := maxf(gab.size.x, gab.size.z) * 0.5 * gsc
					var gy := _ground_low(jx, jz, ghalf)
					_mm_add(gf, gt["mesh"], int(gt["tris"]), true, Transform3D(Basis(Vector3.UP, grot).scaled(Vector3.ONE * gsc), Vector3(jx, gy - 0.3, jz)))
					glb_houses += 1
			elif _block_house_at(jx, jz):
				var h := ground_y(jx, jz)
				if h > 1.0 and h < 60.0:
					var idx := int(_block_hash(jx * 1.3, jz * 1.7) * 1000.0)
					var wall: Color = BLOCK_WALL_COLS[idx % BLOCK_WALL_COLS.size()]
					# v0.9.0 Update 2: roof colour is coherent per 300 m
					# block now (see _block_roof_col) — the old
					# per-house random pick was the aerial confetti.
					var roof: Color = _block_roof_col(jx, jz)
					# v0.9.0 Update 2: BIGGER footprints on the same
					# 30 m pitch — 20-26 x 18-22 m houses with small
					# lawns read as a town from the air; the old
					# 18-24 m houses were still dots at 400 m up.
					var w := 20.0 + _block_hash(jx, jz * 2.0) * 6.0
					var d := 18.0 + _block_hash(jx * 2.0, jz) * 4.0
					var hh := 5.0 + _block_hash(jx * 3.0, jz * 3.0) * 4.0
					var rot := 0.0 if _block_hash(jx, jz) < 0.6 else PI * 0.5
					# v0.9.0 Update 1: ground the box — its base sits
					# at the lowest terrain point under the footprint,
					# so the downhill edge can never float (the box
					# was built at the CENTRE height before).
					var pos := Vector3(jx, _ground_low(jx, jz, maxf(w, d) * 0.5), jz)
					var mb := _mesh_builder_for("city", jx, jz)
					mb.add_box(pos + Vector3(0, hh * 0.5, 0), Vector3(w, hh, d), wall, rot)
					# v0.9.0 Update 3 Worker 2: GABLE roof (triangular
					# prism) instead of the 4-seg pyramid cone — the
					# pyramid read as a flat coloured diamond from
					# above, so the town aerial looked like flat
					# slabs. Two shaded slopes + gable ends read as
					# a real roof from 400-1200 m up.
					var pyr_h := 4.0 + _block_hash(jx * 5.0, jz) * 2.0
					mb.add_gable_roof(pos + Vector3(0, hh - 0.1, 0), w, d, pyr_h, roof, wall, rot)
					houses += 1
			gz += 30.0
		gx += 30.0
	# --- street trees: trunk + round canopy along every street ---
	# v0.6.0 Phase 3: 3-lobe canopy (see _street_canopy) — the
	# single bipyramid read as a flat green umbrella at eye level
	# (city_spawn.png). GLB oak/cypress rows run just outside this
	# line at 13.5 m (see _place_city_street_trees).
	var tree_cols := [Color(0.16, 0.42, 0.16), Color(0.22, 0.50, 0.18), Color(0.12, 0.38, 0.14), Color(0.30, 0.52, 0.20)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		var z := 20.0
		while z <= 2380.0:
			if _block_hash(sx, z) > 0.35:
				for side: float in [-11.0, 11.0]:
					var tx: float = sx + side
					var th := ground_y(tx, z)
					if th > 1.0 and th < 60.0:
						var tc: Color = tree_cols[int(_block_hash(tx, z) * 4.0) % 4]
						_street_canopy(_mesh_builder_for("city", tx, z), tx, th, z, tc, rng, tx, z)
						trees += 1
			z += 50.0
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		var x := -880.0
		while x <= 880.0:
			if _block_hash(x, sz) > 0.35:
				for side: float in [-11.0, 11.0]:
					var tz: float = sz + side
					var th2 := ground_y(x, tz)
					if th2 > 1.0 and th2 < 60.0:
						var tc2: Color = tree_cols[int(_block_hash(x, tz) * 4.0) % 4]
						_street_canopy(_mesh_builder_for("city", x, tz), x, th2, tz, tc2, rng, x, tz)
						trees += 1
			x += 50.0
	print("PROPS: city blocks houses=", houses, " glb_houses=", glb_houses, " street_trees=", trees)

# v0.5: jungle village on the dirt path — wooden houses clustered along
# the path through the jungle (the reference: huts + ferns + banana +
# dirt path with dappled light). Houses are WOODEN autumn_house /
# village_buildings GLBs at fixed offsets so the minimap painter can
# mirror them. v0.5b: house_single / houses_free are MODERN white
# houses with glass — they read as a suburb, not a jungle village
# (jungle.png v0.5). 8 wooden huts instead of 12 modern ones.
func _place_jungle_village(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60606
	var autumn: Array = templates["autumn_house.glb"]
	var village: Array = templates["simple_low_poly_village_buildings.glb"]
	var stalls: Array = templates["low_poly_traditional_market_stall.glb"]
	# path polyline (mirrored in generate_minimap.gd)
	# v0.9.0 Update 3 Worker 2: the two western points hugged the
	# river (39 m and 52 m from the river centre at z=-1650/-1450 —
	# the river mask fades out at 60 m, so the path ran along the
	# water's edge and read as dipping into the river on the minimap).
	# Shifted east so both sit 70-80 m from the centre, on dry land.
	var path_pts := [Vector2(-2540, -1650), Vector2(-2470, -1450), Vector2(-2350, -1250), Vector2(-2200, -1080), Vector2(-2050, -950)]
	# houses along the path (offset left/right, facing the path)
	var spots := [
		[Vector2(-2430, -1330), autumn, 0.9], [Vector2(-2280, -1180), village, -0.9],
		[Vector2(-2440, -1470), autumn, 0.6], [Vector2(-2380, -1220), village, 0.4],
		[Vector2(-2320, -1290), autumn, 1.2], [Vector2(-2460, -1410), village, -1.2],
		[Vector2(-2400, -1260), autumn, 2.2], [Vector2(-2340, -1190), village, -2.0],
	]
	for s in spots:
		var p: Vector2 = s[0]
		var arr: Array = s[1]
		var t: Dictionary = arr[rng.randi() % arr.size()]
		var rot: float = s[2] + rng.randf_range(-0.3, 0.3)
		# v0.6.0 Phase 2: sunk -0.5 m (was -0.2) so the hut base sits
		# INTO the slope — on jungle slopes the flat base floated on
		# the downhill edge, and the autumn diorama platform (now
		# excluded) made it read as a white disc hanging in the air.
		# v0.9.0 Update 1: grounded — the hut base sits at the lowest
		# terrain point under its (up to 24 m wide autumn) footprint,
		# so the downhill edge can never float (the old -0.5 sink on
		# the centre height still left gaps on jungle slopes).
		_inst(t, Vector3(p.x, _ground_low(p.x, p.y, 13.0) - 0.5, p.y), rot, root)
		# v0.5d: NO _roof_for cap here. The GLB huts already have their
		# own roofs; the cap sits at the pack AABB height (9 m for
		# autumn_house) while a single hut's eave is ~4-5 m, so the
		# pyramid FLOATED metres above the hut (jungle.png v0.5: white
		# + pink pyramids hovering over the huts). Same root cause as
		# the v0.5c beam, vertical axis. City GLB caps stay — their
		# template height matches the building (city_spawn.png).
	# market stalls at the village centre
	for p in [Vector2(-2360, -1240), Vector2(-2330, -1270)]:
		_inst(stalls[0], Vector3(p.x, _ground_low(p.x, p.y, 2.5) - 0.3, p.y), rng.randf() * TAU, root)
	# dirt path: terrain-following quads along the polyline, dirt texture
	# v0.6.0 Phase 2 — VISIBLE path (the v0.5 path never read in the
	# jungle shot): 6.4 m wide (was 4.6), +0.45 above ground (was
	# +0.25 — terrain bulges between 12 m segments buried it), 6 m
	# segments so it follows the slope, brighter dirt, DOUBLE-SIDED
	# so it can never vanish from above through a winding flip.
	# v0.6.0 Phase 6: quads bucketed per chunk ("path" material).
	for pi in path_pts.size() - 1:
		var a: Vector2 = path_pts[pi]
		var b: Vector2 = path_pts[pi + 1]
		var seg := (b - a)
		var n := maxi(1, int(seg.length() / 6.0))
		var perp := Vector2(-seg.y, seg.x).normalized() * 3.2
		for k in n:
			var t0 := float(k) / float(n)
			var t1 := float(k + 1) / float(n)
			var p0: Vector2 = a.lerp(b, t0)
			var p1: Vector2 = a.lerp(b, t1)
			var h0 := ground_y(p0.x, p0.y)
			var h1 := ground_y(p1.x, p1.y)
			# v0.9.0 Update 3 Worker 2: vertex colours were red-brown
			# (0.62,0.45,0.28) — multiplied by the old red-blotch
			# dirt.png the path read as saturated red-orange. Now a
			# neutral dirt brown to match the regenerated dirt.png.
			var dc := Color(0.58, 0.50, 0.40)
			var dc2 := Color(0.53, 0.46, 0.37)
			var mb := _mesh_builder_for("path", (p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5)
			mb.add_quad(Vector3(p0.x - perp.x, h0 + 0.45, p0.y - perp.y), Vector3(p0.x + perp.x, h0 + 0.45, p0.y + perp.y), Vector3(p1.x + perp.x, h1 + 0.45, p1.y + perp.y), Vector3(p1.x - perp.x, h1 + 0.45, p1.y - perp.y), dc if k % 2 == 0 else dc2)
	print("PROPS: jungle village houses=", spots.size(), " path segments=", path_pts.size() - 1)

# v0.4: merge all collected roof caps into one vertex-coloured mesh.
# REALISM: 4-segment pyramids (pitched roofs) sitting ON TOP of the
# building, not flat slabs coplanar with the building top (the v0.4b
# slabs z-fought with the GLB's own dark roof and read as black squares
# from above). Pyramid base = building top, slight sink (-0.15) so no
# gap; vertices at the building corners (rot + PI/4).
# v0.6.0 Phase 6: each roof cone goes to its chunk's "roof" builder
# instead of one global mesh.
# v0.9.0 Update 4 Part A: GABLE roofs sized to the building's real
# footprint (see _roof_for) instead of 4-seg pyramids. The pyramid
# path passed w*0.9 as add_cone's RADIUS, so a cap of width w came
# out 1.8*w across (~52 m over a ~10 m apartment in the Update 3
# cinematic shot), and with no base face it read as floating above
# the roof. A gable's base IS the footprint (plus a 0.6 m eave), its
# base plane is sunk 0.5 m into the building top so no gap can show,
# and the ridge runs along the longer axis — the same roof the
# procedural block houses already use (their roofs read fine).
func _build_roofs(root: Node3D) -> void:
	if _roofs.is_empty():
		return
	for r in _roofs:
		var fw := float(r.get("foot_w", float(r["w"])))
		var fd := float(r.get("foot_d", float(r["w"])))
		# Roof height scales with the SHORTER footprint side so a
		# long block does not get a circus-tent ridge.
		var pyr_h := clampf(minf(fw, fd) * 0.28, 1.8, 5.0)
		var rp: Vector3 = r["pos"]
		var wall := Color(0.75, 0.75, 0.73)
		_mesh_builder_for("roof", rp.x, rp.z).add_gable_roof(
			rp + Vector3(0, float(r["h"]) - 0.5, 0), fw, fd, pyr_h, Color(r["col"]), wall, float(r["rot"]))
	print("PROPS: roof gables=", _roofs.size())

# Record a roof cap for a placed building template.
func _roof_for(t: Dictionary, pos: Vector3, rot_y: float) -> void:
	# v0.9.0 Update 4 Part A: size the roof from the template's real
	# FOOTPRINT (foot_w/foot_d from _merge_glb), never from the pack
	# AABB radius. The old rule w = radius*1.9 capped at h*1.6 made
	# the Soviet apartment's cap ~29 m wide over a ~10 m building
	# (radius counts the whole pack span, and add_cone then treated
	# w*0.9 as a radius, doubling it again to ~52 m). A roof may be
	# at most the building it sits on, plus the gable's own 0.6 m
	# eave overhang. Templates merged before this round have no
	# foot_* keys — fall back to the old width for those, still
	# capped at the footprint the radius implies.
	var fw := float(t.get("foot_w", 0.0))
	var fd := float(t.get("foot_d", 0.0))
	var h := float(t["height"])
	if h < 2.0:
		return # skip tiny props
	if fw <= 0.0 or fd <= 0.0:
		var w0 := maxf(float(t["radius"]) * 1.9, 5.0)
		w0 = minf(w0, h * 1.6)
		fw = w0
		fd = w0
	if maxf(fw, fd) > 60.0:
		return # skip the 60 m skyline (its roof reads already)
	var idx := int(absf(pos.x * 13.7 + pos.z * 7.3)) % ROOF_COLS.size()
	_roofs.append({"pos": pos, "w": maxf(fw, fd), "h": h, "col": ROOF_COLS[idx], "rot": rot_y, "foot_w": fw, "foot_d": fd})

func ground_y(x: float, z: float) -> float:
	var h := terrain.get_height(Vector3(x, 0, z))
	if is_nan(h):
		return 12.0
	return h

# v0.9.0 Update 1: FOOTPRINT GROUNDING — houses (and rocks) were
# placed at the terrain height sampled at their CENTRE only, so on
# any slope the flat base overhung the downhill ground and the house
# read as floating with a visible gap underneath (village + city
# edge, rolling terrain). Sample the terrain over the footprint
# (centre + 8 points at half_w) and return the LOWEST height: a base
# sunk to the lowest point can never overhang, and the uphill side
# reads as dug into the slope, like a real hillside house.
func _ground_low(x: float, z: float, half_w: float) -> float:
	var low := ground_y(x, z)
	var pts := [Vector2(half_w, 0.0), Vector2(-half_w, 0.0), Vector2(0.0, half_w), Vector2(0.0, -half_w),
		Vector2(half_w, half_w), Vector2(-half_w, half_w), Vector2(half_w, -half_w), Vector2(-half_w, -half_w)]
	for p in pts:
		low = minf(low, ground_y(x + p.x, z + p.y))
	return low

# v0.6.0 Phase 6: _inst no longer creates a node — it records the
# placement in the per-chunk bucket for this position and returns
# the record. The ChunkStreamer materialises it via
# build_prop_chunk() when the chunk loads (and frees it on unload).
# `parent` is kept only so the ~150 call sites stay unchanged.
func _inst(template: Dictionary, pos: Vector3, rot_y: float, parent: Node3D, scale_mul: float = 1.0) -> Dictionary:
	var c := chunk_of_xz(pos.x, pos.z)
	var key := "%d|%d" % [c.x, c.y]
	if not _inst_buckets.has(key):
		_inst_buckets[key] = []
	var rec := {"template": template, "pos": pos, "rot": rot_y, "scale": scale_mul, "bob": false, "phase": 0.0}
	(_inst_buckets[key] as Array).append(rec)
	return rec

func _place_fixed(root: Node3D) -> void:
	var apt: Array = templates["low_poly_-_soviet__apartment_building_8k.glb"]
	var sky: Array = templates["low_poly_night_city_building_skyline.glb"]
	var shops: Array = templates["asian_shop_pack_free_gameready.glb"]
	var school: Array = templates["low_poly__school_building.glb"]
	var mosque: Array = templates["mosque_low_poly.glb"]
	var fountain: Array = templates["fountain.glb"]
	var village: Array = templates["simple_low_poly_village_buildings.glb"]
	var houses: Array = templates["autumn_house.glb"]
	var bridge: Array = templates["bridge.glb"]
	var dock: Array = templates["stylized_rowboat__wooden_dock.glb"]
	var light: Array = templates["the_lighthouse.glb"]
	var falls: Array = templates["low_poly_waterfall_diorama.glb"]
	var far_mtn: Array = templates["mountain_low_poly_for_distant_mountains.glb"]
	var cliff: Array = templates["cliff.glb"]
	var cave: Array = templates["low_poly_stone_cave.glb"]
	var hay: Array = templates["free_pack_-_stylized_hay_bale.glb"]
	# Pine trunk has reported flipped normals on Sketchfab — render the pine
	# double-sided so the trunk can never vanish from the outside.
	for t in templates["handpainted_pine_tree.glb"]:
		var pm: Mesh = t["mesh"]
		for s in pm.get_surface_count():
			var m := pm.surface_get_material(s) as StandardMaterial3D
			if m != null:
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261209
	# v0.9.0 Update 1: every fixed building below is grounded with
	# _ground_low (lowest terrain point under its footprint) instead
	# of the centre height, so no house can float over a slope gap.
	# Roof caps (_roof_for) MUST use the same grounded position.
	# City plaza fountain — offset from the spawn point (0,1200) so the
	# player never spawns inside it.
	_inst(fountain[0], Vector3(80, _ground_low(80, 1330, 4.0) - 0.2, 1330), 0.0, root)
	# Shops along the city main street (z=900)
	# v0.6.0 Phase 3: NO _roof_for cap — the shop pack has its own
	# roofs, and the cap (11 m wide, floating ~2 m above the single
	# shop's roof) read as a pink triangle intruding at the top-left
	# of city_spawn.png. Same rule as the autumn houses / jungle huts.
	for i in 6:
		var x := -360.0 + float(i) * 144.0
		var srot := PI if i % 2 == 0 else 0.0
		_inst(shops[0], Vector3(x, _ground_low(x, 900, 6.0) - 0.2, 900), srot, root)
	# Apartments on city blocks
	for p in [Vector2(-800, 700), Vector2(-400, 700), Vector2(400, 700), Vector2(800, 700), Vector2(-800, 1700), Vector2(800, 1700)]:
		var arot := rng.randf() * PI
		var ap := Vector3(p.x, _ground_low(p.x, p.y, 10.0) - 0.3, p.y)
		_inst(apt[0], ap, arot, root)
		_roof_for(apt[0], ap, arot)
	# Skyline backdrop, north edge of the city
	for p in [Vector2(-1000, 250), Vector2(0, 150), Vector2(1000, 250)]:
		_inst(sky[0], Vector3(p.x, _ground_low(p.x, p.y, 20.0) - 0.5, p.y), 0.0, root)
	# School + mosque
	var scp := Vector3(-600, _ground_low(-600, 1800, 10.0) - 0.3, 1800)
	_inst(school[0], scp, 0.4, root)
	_roof_for(school[0], scp, 0.4)
	var mqp := Vector3(700, _ground_low(700, 1900, 10.0) - 0.3, 1900)
	_inst(mosque[0], mqp, -0.3, root)
	_roof_for(mosque[0], mqp, -0.3)
	# Village: building-pack templates scattered east
	var vi := 0
	for p in [Vector2(2400, 200), Vector2(2700, 600), Vector2(3000, 1000), Vector2(2500, 1400),
			Vector2(2900, 1800), Vector2(3300, 400), Vector2(3400, 1200), Vector2(2600, -200),
			Vector2(3100, 2100), Vector2(3500, 1800), Vector2(2300, 900), Vector2(3200, -500)]:
		var t: Dictionary = village[vi % village.size()]
		var vrot := rng.randf() * TAU
		var vp := Vector3(p.x, _ground_low(p.x, p.y, 8.0) - 0.3, p.y)
		_inst(t, vp, vrot, root)
		_roof_for(t, vp, vrot)
		vi += 1
	# Autumn houses in the village + 2 near the city edge.
	# v0.6.0 Phase 2: NO _roof_for cap here. The autumn template's
	# height (9 m) is the DIORAMA height (tall trees), not the house
	# roof (~6 m) — the cap floated ~3 m above the real roof, the
	# same floating-pyramid bug as the v0.5 jungle huts. The GLB has
	# its own blue-shingled roof (House_roof_part_01).
	for p in [Vector2(2450, 500), Vector2(2750, 900), Vector2(3050, 1500), Vector2(3350, 800),
			Vector2(2550, 1900), Vector2(3150, 300), Vector2(3450, 1600), Vector2(2800, 2200),
			Vector2(-1400, 2400), Vector2(1400, 2400)]:
		var hrot := rng.randf() * TAU
		_inst(houses[0], Vector3(p.x, _ground_low(p.x, p.y, 13.0) - 0.3, p.y), hrot, root)
	# Bridge over the river at z=1200 (river centre x from the zone curve)
	var river_x := -1900.0 + 500.0 * sin(1200.0 / 1400.0) + 250.0 * sin(1200.0 / 520.0 + 1.7)
	_inst(bridge[0], Vector3(river_x, ground_y(river_x, 1200) + 1.0, 1200), PI * 0.5, root)
	# v1.0.0 Final (cinematic, W3): VISIBLE approach ramps. The
	# deck ends sit 5.5 m (east bank, ground 11.4) / 9.2 m (west
	# bank, ground 7.7) above the banks, so the GLB deck hung in
	# the air on its supports and only the INVISIBLE collision
	# ramps (CarManager._build_bridge_deck) connected it to the
	# banks. These dirt ramps follow the EXACT same smoothed curve
	# as the collision deck, so what the player drives on is what
	# they see. Chunked via _mm_add, so they stream with the bridge.
	_place_bridge_ramps(river_x)
	# Dock on the south-west beach, lighthouse ON the beach (v0.2: it was
	# standing in -6.5 m of sea at (-3200,2900) — unreachable on foot).
	_inst(dock[0], Vector3(-2400, 0.4, 3300), PI, root)
	_inst(light[0], Vector3(-1750, _ground_low(-1750, 2950, 5.0) - 0.5, 2950), 0.0, root)
	# Waterfall diorama in the mountains
	_inst(falls[0], Vector3(-900, ground_y(-900, -2900) - 0.5, -2900), 0.6, root)
	# Distant mountain ranges on the far north rim — REMOVED in v0.5b.
	# One of the mesh's peaks poked above the terrain ridge as a pale
	# diagonal "beam" across the sky in every north-facing shot
	# (beam3_b proved it: hiding the far-mtn meshes killed the beam,
	# hiding cliffs/skyline did not). The terrain mountains already
	# form the horizon; the GLB added nothing but the artifact.
	# (Template stays loaded for the tri table; it is just not placed.)
	# Cliffs + caves on mountain slopes
	for p in [Vector2(-3000, -2600), Vector2(-1500, -3000), Vector2(500, -3200), Vector2(2000, -2800),
			Vector2(-500, -3600), Vector2(3000, -3200), Vector2(-2500, -3600), Vector2(1000, -2600)]:
		_inst(cliff[0], Vector3(p.x, ground_y(p.x, p.y) - 2.0, p.y), rng.randf() * TAU, root)
	for p in [Vector2(-2600, -2400), Vector2(1500, -3400)]:
		_inst(cave[0], Vector3(p.x, ground_y(p.x, p.y) - 1.0, p.y), rng.randf() * TAU, root)
	# Hay bales in the village fields
	for i in 24:
		var hx := rng.randf_range(2200.0, 3600.0)
		var hz := rng.randf_range(-400.0, 2200.0)
		var ht: Dictionary = hay[i % hay.size()]
		_inst(ht, Vector3(hx, _ground_low(hx, hz, 1.5) - 0.1, hz), rng.randf() * TAU, root)

# v1.0.0 Final (cinematic, W3): VISIBLE bridge approach ramps.
# The deck profile + bank heights are the SAME numbers as
# CarManager.BRIDGE_PROFILE / _build_bridge_deck (measured from
# the bridge GLB: deck ends place_y+19.50, centre place_y+8.90;
# east bank at d=115, west bank at d=140) and the same cosine
# smoothing, so the visible dirt ramp and the invisible collision
# deck agree within the box thickness. One shared unit BoxMesh
# (dirt material), one _mm_add per ~5 m segment, chunked by
# segment midpoint so the ramps stream with the bridge.
func _place_bridge_ramps(river_x: float) -> void:
	var place_y: float = ground_y(river_x, 1200.0) + 1.0
	var east_ground: float = ground_y(river_x + 115.0, 1200.0)
	var west_ground: float = ground_y(river_x - 140.0, 1200.0)
	# Control points ascending from the centre (d = |x - river_x|,
	# h = height above place_y). Deck profile, then the bank point.
	var prof: Array = [[0.0, 8.90], [19.5, 10.48], [32.4, 13.56], [45.5, 15.99], [58.4, 19.50]]
	var east_pts: Array = prof.duplicate()
	east_pts.append([115.0, east_ground - place_y])
	var west_pts: Array = prof.duplicate()
	west_pts.append([140.0, west_ground - place_y])
	var ramp_mesh := BoxMesh.new()
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.45, 0.33, 0.20)
	rmat.roughness = 1.0
	ramp_mesh.material = rmat
	var n := 0
	for side in [1.0, -1.0]:
		var dense: Array = _bridge_smooth(east_pts if side > 0.0 else west_pts, 5.0)
		for i in range(dense.size() - 1):
			var a: Array = dense[i]
			var b: Array = dense[i + 1]
			var x0: float = river_x + side * float(a[0])
			var y0: float = place_y + float(a[1])
			var x1: float = river_x + side * float(b[0])
			var y1: float = place_y + float(b[1])
			var length := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
			var ang := atan2(y1 - y0, x1 - x0)
			var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.6, 1200.0)
			var basis := Basis(Vector3(0, 0, 1), ang).scaled(Vector3(length, 1.2, 9.0))
			_mm_add("bridge_ramp", ramp_mesh, 12, false, Transform3D(basis, mid))
			n += 1
	print("PROPS: bridge ramps segments=", n, " place_y=", snappedf(place_y, 0.1),
		" banks E=", snappedf(east_ground, 0.1), " W=", snappedf(west_ground, 0.1))

# Cosine interpolation through [[d, h], ...] (ascending d), same
# as CarManager._smooth_curve: C1-smooth, zero slope at control
# points, never leaves the span between two points (no overshoot).
func _bridge_smooth(pts: Array, step: float) -> Array:
	var out: Array = []
	var n := pts.size()
	for i in range(n - 1):
		var d1: float = pts[i][0]
		var h1: float = pts[i][1]
		var d2: float = pts[i + 1][0]
		var h2: float = pts[i + 1][1]
		var span: float = d2 - d1
		var count := maxi(1, int(span / step))
		for k in range(count):
			var t := float(k) / float(count)
			var s := 0.5 - 0.5 * cos(PI * t)
			out.append([d1 + (d2 - d1) * t, h1 + (h2 - h1) * s])
	out.append([float(pts[n - 1][0]), float(pts[n - 1][1])])
	return out

func _place_city_street(root: Node3D) -> void:
	# v0.2: street-front buildings lining the main NS street (x=0) so the
	# spawn view has buildings close on BOTH sides, plus street lamps.
	# v0.3: extended NORTH of spawn (z=300..-420) so the player spawns ON a
	# real street with buildings ahead too — the v0.2 shot still showed
	# empty grey ground in front of spawn. Spawn is (0,1050) facing north:
	# buildings at x=±34, z=780..1740 (v0.2) + z=300..-420 (v0.3).
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var apt: Array = templates["low_poly_-_soviet__apartment_building_8k.glb"]
	var shops: Array = templates["asian_shop_pack_free_gameready.glb"]
	var village: Array = templates["simple_low_poly_village_buildings.glb"]
	var spots: Array = [
		[Vector2(-34, 780), apt], [Vector2(34, 780), shops],
		[Vector2(-34, 1020), shops], [Vector2(34, 1020), apt],
		[Vector2(-34, 1260), apt], [Vector2(34, 1260), village],
		[Vector2(-34, 1500), village], [Vector2(34, 1500), apt],
		[Vector2(-34, 1740), shops], [Vector2(34, 1740), shops],
		[Vector2(-34, 540), apt], [Vector2(34, 540), village],
		# v0.3: north of spawn — buildings the player sees when walking north
		[Vector2(-34, 300), shops], [Vector2(34, 300), apt],
		[Vector2(-34, 60), apt], [Vector2(34, 60), village],
		[Vector2(-34, -180), village], [Vector2(34, -180), shops],
		[Vector2(-34, -420), apt], [Vector2(34, -420), apt],
		# v0.3: cross-street frontage on the EW roads near spawn
		[Vector2(-180, 966), shops], [Vector2(180, 966), village],
		[Vector2(-180, 1134), village], [Vector2(180, 1134), shops],
	]
	for s in spots:
		var p: Vector2 = s[0]
		var arr: Array = s[1]
		var t: Dictionary = arr[rng.randi() % arr.size()]
		# Face the street: buildings on the west side face east (+90°), east side face west (-90°)
		var rot := PI * 0.5 if p.x < 0.0 else -PI * 0.5
		_inst(t, Vector3(p.x, ground_y(p.x, p.y) - 0.3, p.y), rot, root)
		# v0.6.0 Phase 3: no roof cap on shops (own roofs — the cap
		# intruded into the spawn frame as a pink triangle). Apartment
		# and village templates keep their caps.
		if arr != shops:
			_roof_for(t, Vector3(p.x, ground_y(p.x, p.y) - 0.3, p.y), rot)
	# Extra apartments on city blocks (v0.3)
	for p in [Vector2(-400, 300), Vector2(400, 300), Vector2(-800, 300), Vector2(800, 300),
			Vector2(-400, 1500), Vector2(400, 1500), Vector2(-800, 1500), Vector2(800, 1500)]:
		var erot := rng.randf() * PI
		_inst(apt[0], Vector3(p.x, ground_y(p.x, p.y) - 0.3, p.y), erot, root)
		_roof_for(apt[0], Vector3(p.x, ground_y(p.x, p.y) - 0.3, p.y), erot)
	# Street lamps along the main street (x=±9), every 120 m, z=-420..1800 (v0.3: extended north)
	# v0.6.0 Phase 6: lamp boxes bucketed per chunk ("lamp" material).
	for z in range(-420, 1801, 120):
		# v0.4: no lamp right next to Rahim (10,1020) — the lamp at (9,1020)
		# stood 1 m from him and cut across his name label in every shot.
		if absf(float(z) - 1020.0) < 30.0:
			continue
		for side in [-9.0, 9.0]:
			var h := ground_y(side, float(z))
			var pole := Color(0.12, 0.12, 0.14)
			var lamp := Color(1.0, 0.9, 0.55)
			var mb := _mesh_builder_for("lamp", side, float(z))
			mb.add_box(Vector3(side, h + 2.5, float(z)), Vector3(0.22, 5.0, 0.22), pole)
			mb.add_box(Vector3(side + (0.7 if side < 0.0 else -0.7), h + 4.9, float(z)), Vector3(1.5, 0.14, 0.14), pole)
			# v0.3: bigger, brighter lamp head so lamps read as lamps, not bare poles
			mb.add_box(Vector3(side + (1.3 if side < 0.0 else -1.3), h + 4.7, float(z)), Vector3(0.7, 0.45, 0.7), lamp)
	# v0.4: parked cars on the sidewalk edge (x=±8) so the street and the
	# aerial view read as a lived-in town, not an empty road. Simple
	# two-box cars in varied colours; no collision (visual only).
	# v0.6.0 Phase 6: car boxes bucketed per chunk ("car" material).
	var car_cols := [Color(0.75, 0.12, 0.12), Color(0.12, 0.25, 0.65), Color(0.85, 0.75, 0.15),
		Color(0.15, 0.55, 0.25), Color(0.75, 0.75, 0.78), Color(0.55, 0.18, 0.55)]
	var car_i := 0
	for cz in range(-360, 1741, 180):
		for side in [-8.0, 8.0]:
			if (car_i + int(side)) % 3 == 0:
				car_i += 1
				continue # leave gaps — not every spot is parked
			var ch := ground_y(side, float(cz))
			var cc: Color = car_cols[car_i % car_cols.size()]
			var crot := 0.0 if side < 0.0 else PI
			var car_mb := _mesh_builder_for("car", side, float(cz))
			car_mb.add_box(Vector3(side, ch + 0.55, float(cz)), Vector3(1.9, 0.7, 4.2), cc, crot)
			car_mb.add_box(Vector3(side, ch + 1.15, float(cz) - 0.2), Vector3(1.7, 0.6, 2.2), Color(0.15, 0.18, 0.22), crot)
			car_mb.add_box(Vector3(side, ch + 0.35, float(cz)), Vector3(1.95, 0.35, 4.3), Color(0.08, 0.08, 0.09), crot)
			car_i += 1
	print("PROPS: city street frontage + lamps placed")

func _place_new(root: Node3D) -> void:
	# Batch-2 props: village market, well, carts, fences.
	var rng := RandomNumberGenerator.new()
	rng.seed = 987654
	var well: Array = templates["old_well_with_hanging_bucket.glb"]
	var carts: Array = templates["low_poly_wooden_cart.glb"]
	var stalls: Array = templates["low_poly_traditional_market_stall.glb"]
	var fences: Array = templates["fence_pack_-_low_poly_game_ready.glb"]
	# Old well at the village centre
	_inst(well[0], Vector3(2900, ground_y(2900, 1200) - 0.2, 1200), 0.0, root)
	# Wooden carts around the village
	for p in [Vector2(2600, 800), Vector2(3100, 1400), Vector2(2400, 1800), Vector2(3300, 600)]:
		_inst(carts[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), rng.randf() * TAU, root)
	# Market stalls: village market square + city market
	for p in [Vector2(2860, 1140), Vector2(2940, 1140), Vector2(2860, 1260), Vector2(2940, 1260)]:
		_inst(stalls[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), rng.randf() * TAU, root)
	for p in [Vector2(240, 1500), Vector2(360, 1500), Vector2(300, 1620)]:
		_inst(stalls[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), rng.randf() * TAU, root)
	# Fence runs along village field edges
	var fi := 0
	for p in [Vector2(2300, 0), Vector2(2600, 0), Vector2(2900, 0), Vector2(3200, 0),
			Vector2(2300, 2000), Vector2(2600, 2000), Vector2(2900, 2000), Vector2(3200, 2000),
			Vector2(2250, 600), Vector2(2250, 1200), Vector2(3550, 600), Vector2(3550, 1200)]:
		var ft: Dictionary = fences[fi % fences.size()]
		_inst(ft, Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), 0.0 if fi % 2 == 0 else PI * 0.5, root)
		fi += 1

func _place_boats(root: Node3D) -> void:
	var boats: Array = templates["boat.glb"]
	for p in [Vector2(-1500, 3650), Vector2(1200, 3750)]:
		# v0.6.0 Phase 6: the bob is registered at materialisation
		# time (build_prop_chunk) — the node does not exist yet here.
		var rec := _inst(boats[0], Vector3(p.x, 0.4, p.y), randf() * TAU, root)
		rec["bob"] = true
		rec["phase"] = randf() * TAU

func _place_trees(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	# Pines: jungle 250, village 60, mountain 60, city parks 30
	# v0.4: counts scale with prop_scale (quality)
	var pine_target := maxi(1, int(round(400.0 * prop_scale)))
	var pine_t: Array = templates["handpainted_pine_tree.glb"]
	var pine_mesh: Mesh = pine_t[0]["mesh"]
	var pine_tris := int(pine_t[0]["tris"])
	# v0.6.0 Phase 6: bucketed per chunk instead of one global MultiMesh.
	var pine_n := 0
	var tries := 0
	while pine_n < pine_target and tries < 6000:
		tries += 1
		var x := rng.randf_range(-3900.0, 3900.0)
		var z := rng.randf_range(-3900.0, 3900.0)
		var j := ZoneLogic.jungle_mask(x, z)
		var v := ZoneLogic.village_mask(x, z)
		var m := ZoneLogic.mountain_mask(x, z)
		var c := ZoneLogic.city_mask(x, z)
		var want := 0.0
		# v0.5 REALISM: NO pines in the jungle — the pine textures are
		# frosted pale blue-white (pine_tree_0.png is 3.9% green), which
		# is why the v0.4 jungle read as snow-tipped conifers. The
		# jungle is broadleaf only (see _place_realism); pines live in
		# the mountains, where snow tips are correct.
		if j > 0.5:
			want = 0.0
		elif v > 0.5:
			want = 0.25
		elif m > 0.5:
			want = 0.3
		elif c > 0.6:
			want = 0.12
		if want <= 0.0 or rng.randf() > want:
			continue
		var h := ground_y(x, z)
		if h < 1.0 or h > 380.0:
			continue
		if absf(x) < 60.0 and absf(z - 1200.0) < 60.0:
			continue # keep the plaza clear
		var sc := 0.8 + rng.randf() * 0.7
		_mm_add("handpainted_pine_tree.glb", pine_mesh, pine_tris, true, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, h - 0.2, z)))
		pine_n += 1
	# Palms: coast 70, river banks 30, jungle lake 20
	var palm_t: Array = templates["palm_trees.glb"]
	var palm_mesh: Mesh = palm_t[0]["mesh"]
	var palm_tris := int(palm_t[0]["tris"])
	var palm_n := 0
	var palm_target := maxi(1, int(round(120.0 * prop_scale)))
	tries = 0
	while palm_n < palm_target and tries < 6000:
		tries += 1
		var x := rng.randf_range(-3900.0, 3900.0)
		var z := rng.randf_range(-3900.0, 3900.0)
		var co := ZoneLogic.coast_mask(x, z)
		var rv := ZoneLogic.river_mask(x, z)
		var lk := ZoneLogic.lake_mask(x, z)
		var h := ground_y(x, z)
		var ok := false
		if co > 0.5 and h > 0.5 and h < 8.0:
			ok = true
		elif rv > 0.4 and h > 1.0:
			ok = true
		elif lk > 0.3 and h > 0.5:
			ok = true
		if not ok:
			continue
		var sc := 0.8 + rng.randf() * 0.6
		_mm_add("palm_trees.glb", palm_mesh, palm_tris, true, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, h - 0.2, z)))
		palm_n += 1
	print("PROPS: pines=", pine_n, " palms=", palm_n)
	# --- Batch-2 jungle MultiMeshes ---
	# v0.4c: jungle_tree / banana / bamboo / fern moved to _place_realism
	# with higher counts (this block only keeps the bush).
	_place_multimesh(root, "stylized_bush.glb", 150, 0.7, 1.5,
		func(x: float, z: float, h: float) -> bool: return (ZoneLogic.jungle_mask(x, z) > 0.4 or ZoneLogic.village_mask(x, z) > 0.5) and h > 1.0 and h < 200.0, 5150)

# v0.4 REALISM: dense real GLB trees / grass / flowers / houses.
# Counts are HIGH counts; _place_multimesh scales them by prop_scale.
# (Tri counts verified by tests/probe_templates.gd, 2026-12-09.)
static func _near_street(x: float, z: float) -> bool:
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		if absf(x - sx) < 14.0:
			return true
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		if absf(z - sz) < 14.0:
			return true
	return false

func _place_realism(root: Node3D) -> void:
	# --- jungle wall (dense broadleaf, NOT conifers) ---
	# v0.5 REALISM: the v0.4 jungle was 700 pine_tree + 250 pine_small +
	# 400 handpainted pines — and pine_tree_0.png is a FROSTED texture
	# (3.9% green), so the jungle read as snow-tipped conifers on a bare
	# slope. Pines are GONE from the jungle entirely. The jungle is now
	# jungle_tree / banana / bamboo / palm / oak / birch / maple / fern /
	# bush — green broadleaf with a dense core around the herbs area
	# (-2300,-1300) and the new jungle village (-2350,-1250).
	# Tri budget: banana 120->70 and fern 350->220 pay for the broadleaf.
	# v0.6.0 Phase 2 DENSITY: the jungle must read as CANOPY, not a
	# bare slope with a few trees (v0.5 jungle ~8% vs the reference).
	# Broadleaf counts up ~50-70% + a dense grove around the jungle
	# village itself, so the village sits IN the trees, not on a lawn.
	# v0.7.0 W1 JUNGLE DENSITY: much denser broadleaf + FRUIT trees
	# (mango/coconut/banana) + ferns/bushes/undergrowth. Cheap species
	# carry the density (oak 936 / bamboo 1098 / bush 176 tris —
	# probe_v070_tris); the 13.7k-tri jungle_tree and 9.3k-tri banana
	# grow only a little. NO snow pines in the jungle (v0.5 rule).
	_place_multimesh(root, "jungle_tree.glb", 50, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.6 and h > 5.0 and h < 200.0, 115)
	# v0.9.0 Update 2 JUNGLE DENSITY: cheap broadleaf carries the
	# density (oak 936 / bamboo 1098 / bush 176 tris) — oak 200->260,
	# bamboo 260->320, bush 600->750. The old 9.4k-tri banana drops
	# 95->70 to pay for the new 4.3k-tri banana_plant (see
	# _place_v090_trees). Jungle canopy layer unchanged.
	_place_multimesh(root, "banana_tree_low_poly.glb", 70, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return (ZoneLogic.jungle_mask(x, z) > 0.5 or ZoneLogic.coast_mask(x, z) > 0.5) and h > 1.0 and h < 60.0, 116)
	_place_multimesh(root, "bamboo_bush.glb", 320, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.6 and h > 5.0 and h < 150.0, 117)
	_place_multimesh(root, "fern_grass_02.glb", 400, 0.7, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.55 and h > 2.0 and h < 120.0, 118)
	_place_multimesh(root, "oak_tree.glb", 260, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.55 and h > 5.0 and h < 200.0, 125)
	_place_multimesh(root, "birch_tree.glb", 60, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.55 and h > 5.0 and h < 200.0, 126)
	_place_multimesh(root, "maple_tree.glb", 12, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.55 and h > 5.0 and h < 200.0, 127)
	_place_multimesh(root, "palm_trees.glb", 40, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return (ZoneLogic.jungle_mask(x, z) > 0.5 and ZoneLogic.lake_mask(x, z) > 0.2) and h > 1.0 and h < 60.0, 128)
	# v0.6.0 Phase 2b: the multimesh above places only 4/40 — the lake
	# bed is below the h>1.0 gate, so only the thin shore ring accepts.
	# A shore cluster samples the ring directly (cluster heights run
	# 1-60 m, so bed points are rejected and shore points land).
	_place_cluster(root, "palm_trees.glb", 12, Vector2(-2600, -600), 500.0, 0.8, 1.3, 351)
	_place_multimesh(root, "bush_simple.glb", 750, 0.8, 1.5,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.4 and h > 1.0 and h < 200.0, 113)
	_place_multimesh(root, "bush_buxus.glb", 250, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.4 and h > 1.0 and h < 200.0, 114)
	# dense broadleaf core around the herbs area (the player walks here)
	_place_cluster(root, "jungle_tree.glb", 16, Vector2(-2300, -1300), 250.0, 0.8, 1.3, 119)
	_place_cluster(root, "banana_tree_low_poly.glb", 25, Vector2(-2300, -1300), 250.0, 0.8, 1.4, 120)
	_place_cluster(root, "bamboo_bush.glb", 45, Vector2(-2300, -1300), 250.0, 0.8, 1.3, 121)
	_place_cluster(root, "oak_tree.glb", 28, Vector2(-2300, -1300), 250.0, 0.8, 1.4, 129)
	_place_cluster(root, "fern_grass_02.glb", 100, Vector2(-2300, -1300), 250.0, 0.7, 1.4, 130)
	# v0.7.0 W1: FRUIT grove at the herbs clearing — mango + coconut
	# + banana the player walks under, not just distant canopy.
	_place_cluster(root, "mango_tree.glb", 12, Vector2(-2300, -1300), 250.0, 0.8, 1.4, 311)
	_place_cluster(root, "coconut_tree.glb", 8, Vector2(-2300, -1300), 250.0, 0.8, 1.3, 312)
	# v0.6.0 Phase 2: grove around the JUNGLE VILLAGE (-2350,-1250) so
	# the huts sit in the trees like the reference (canopy + ferns +
	# banana at the doorsteps), not on a bare green hill.
	# v0.6.0 Phase 2b: the village grove was still 1 tree per ~12,000 m2
	# — the jungle shot read as a bare hill. Dense CHEAP canopy (oak
	# 936 / bamboo 1098 / bush 176 tris) around the village, plus a
	# fern/bush near-field ring right around the jungle camera so the
	# foreground is not bare green.
	_place_cluster(root, "jungle_tree.glb", 4, Vector2(-2350, -1250), 220.0, 0.8, 1.3, 301)
	_place_cluster(root, "banana_tree_low_poly.glb", 6, Vector2(-2350, -1250), 220.0, 0.8, 1.4, 302)
	_place_cluster(root, "bamboo_bush.glb", 55, Vector2(-2350, -1250), 220.0, 0.8, 1.3, 303)
	_place_cluster(root, "fern_grass_02.glb", 55, Vector2(-2350, -1250), 220.0, 0.7, 1.4, 304)
	_place_cluster(root, "oak_tree.glb", 55, Vector2(-2350, -1250), 220.0, 0.8, 1.4, 305)
	_place_cluster(root, "mango_tree.glb", 10, Vector2(-2350, -1250), 220.0, 0.8, 1.4, 306)
	_place_cluster(root, "bush_simple.glb", 110, Vector2(-2350, -1250), 220.0, 0.8, 1.5, 307)
	# v0.7.0 W1: coconut palms over the village huts + a second fruit
	# ring so the village reads as a fruit grove, not a bare clearing.
	_place_cluster(root, "coconut_tree.glb", 8, Vector2(-2350, -1250), 220.0, 0.8, 1.3, 313)
	_place_cluster(root, "bush_buxus.glb", 40, Vector2(-2350, -1250), 220.0, 0.8, 1.4, 314)
	_place_cluster(root, "fern_grass_02.glb", 30, Vector2(-2400, -1320), 120.0, 0.7, 1.4, 308)
	_place_cluster(root, "bush_simple.glb", 50, Vector2(-2400, -1320), 120.0, 0.8, 1.5, 309)
	_place_cluster(root, "bamboo_bush.glb", 15, Vector2(-2400, -1320), 120.0, 0.8, 1.3, 310)
	# jungle village + dirt path (v0.5, see _place_jungle_village)
	_place_jungle_village(root)
	# hero trees at the meadow viewpoint + spawn (bigger, close to camera)
	_place_cluster(root, "oak_tree.glb", 6, Vector2(-1800, 1800), 80.0, 1.0, 1.4, 181)
	_place_cluster(root, "maple_tree.glb", 2, Vector2(-1800, 1800), 80.0, 1.0, 1.3, 182)
	_place_cluster(root, "birch_tree.glb", 3, Vector2(-1800, 1800), 80.0, 1.0, 1.3, 183)
	_place_cluster(root, "sakura_tree.glb", 3, Vector2(80, 950), 60.0, 1.0, 1.2, 184)
	# --- mountain pine forest on the lower slopes (h 60-380) ---
	# v0.6.0 Phase 2: denser (pine 250->350, small 100->150, cypress
	# 30->50) so the lower slopes read as FOREST from the peak vista.
	_place_multimesh(root, "pine_tree.glb", 350, 0.8, 1.5,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.mountain_mask(x, z) > 0.5 and h > 80.0 and h < 380.0, 121)
	_place_multimesh(root, "pine_small.glb", 150, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.mountain_mask(x, z) > 0.5 and h > 80.0 and h < 380.0, 122)
	_place_multimesh(root, "cypress_tree.glb", 50, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.mountain_mask(x, z) > 0.5 and h > 60.0 and h < 380.0, 123)
	_place_multimesh(root, "rocks_lowpoly.glb", 30, 0.7, 1.6,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.mountain_mask(x, z) > 0.5 and h > 100.0 and h < 500.0, 124, 0.8)
	# v0.5: valley forest the peak vista actually looks DOWN on — a dense
	# pine stand in the valley south of the peak (800,-2600), so the
	# vista shows forest, not bare brown slopes. Snow-tipped pines are
	# correct here (mountains), unlike the jungle.
	_place_cluster(root, "pine_tree.glb", 80, Vector2(800, -2600), 400.0, 0.9, 1.5, 185)
	_place_cluster(root, "pine_small.glb", 40, Vector2(800, -2600), 400.0, 0.9, 1.4, 186)
	_place_cluster(root, "cypress_tree.glb", 20, Vector2(800, -2600), 400.0, 0.9, 1.3, 187)
	# v0.5c: second forest INSIDE the vista wedge (500,-2950) — the
	# v0.5b mission_peak frame showed the valley floor as bare brown
	# dirt with the (800,-2600) forest only as dots off to the side.
	_place_cluster(root, "pine_tree.glb", 60, Vector2(500, -2950), 350.0, 0.9, 1.5, 189)
	_place_cluster(root, "pine_small.glb", 20, Vector2(500, -2950), 350.0, 0.9, 1.4, 190)
	_place_cluster(root, "cypress_tree.glb", 10, Vector2(500, -2950), 350.0, 0.9, 1.3, 191)
	# v0.5: rocky snow foreground at the peak itself (boulders the player
	# stands among — the reference's rocky foreground). h up to 620.
	# v0.8.0 W3: max_drop 0.8 — the old centre-sampled placement left
	# the cluster floating over the ridge drop (mission_peak.png).
	_place_cluster(root, "rocks_lowpoly.glb", 40, Vector2(500, -3400), 250.0, 0.8, 1.8, 188, 300.0, 620.0, 0.8)
	# --- city street trees (never ON a street) + extra houses ---
	# v0.6.0 Phase 2: more GLB trees in the blocks (oak 60->90, birch
	# 30->50, cypress 20->30, sakura 5->10, mango 10->20) + more GLB
	# houses (houses_free 30->40, pack 15->20, city 10->15).
	_place_multimesh(root, "oak_tree.glb", 90, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 131)
	_place_multimesh(root, "birch_tree.glb", 50, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 132)
	_place_multimesh(root, "cypress_tree.glb", 30, 0.8, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 133)
	_place_multimesh(root, "sakura_tree.glb", 10, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 134)
	_place_multimesh(root, "houses_free.glb", 40, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 135, 2.5)
	_place_multimesh(root, "house_pack_8.glb", 20, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 136, 2.5)
	_place_multimesh(root, "city_buildings.glb", 15, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.7 and not _near_street(x, z) and h > 1.0 and h < 60.0, 137, 2.5)
	# v0.6.0 Phase 2: STREET-ALIGNED GLB trees — real oaks/cypress in
	# a row along every street (13.5 m off the centreline, just outside
	# the procedural blob-tree line at 11 m), every 150 m, so the tree
	# line reads as real trees from above and at eye level.
	_place_city_street_trees(root)
	# --- village + meadow leafy trees ---
	# v0.6.0 Phase 2: village groves denser (oak 60->90, birch 10->20,
	# maple 3->6, unknown 12->20, house_single 25->35).
	_place_multimesh(root, "oak_tree.glb", 90, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 141)
	_place_multimesh(root, "birch_tree.glb", 20, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 142)
	_place_multimesh(root, "maple_tree.glb", 6, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 143)
	_place_multimesh(root, "tree_unknown.glb", 20, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 144)
	_place_multimesh(root, "oak_tree.glb", 30, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return (1.0 - maxf(maxf(maxf(ZoneLogic.jungle_mask(x, z), ZoneLogic.village_mask(x, z)), ZoneLogic.mountain_mask(x, z)), maxf(ZoneLogic.city_mask(x, z), ZoneLogic.coast_mask(x, z)))) > 0.6 and h > 2.0 and h < 380.0, 145)
	_place_multimesh(root, "house_single.glb", 35, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 146, 2.5)
	# v0.7.0 W1: village CENTRE is real GLB houses now — denser core
	# clusters + a second cluster at the village approach (2750,950),
	# the camera spot for the village shot, so its foreground has
	# houses + a fruit grove instead of bare green.
	# v0.9.0 Update 1: max_drop 2.5 on every house call below — a
	# house base sunk to the lowest terrain point under its footprint
	# can never float over a downhill gap (village rolling terrain).
	_place_cluster(root, "house_single.glb", 24, Vector2(2920, 1150), 200.0, 0.9, 1.2, 147, 1.0, 380.0, 2.5)
	_place_cluster(root, "houses_free.glb", 10, Vector2(2920, 1150), 200.0, 0.9, 1.1, 148, 1.0, 380.0, 2.5)
	_place_cluster(root, "house_single.glb", 8, Vector2(2750, 950), 200.0, 0.9, 1.2, 149, 1.0, 380.0, 2.5)
	_place_cluster(root, "houses_free.glb", 4, Vector2(2750, 950), 200.0, 0.9, 1.1, 150, 1.0, 380.0, 2.5)
	# v0.6.0 Phase 2: grove around the village core — mango + oak +
	# birch so the market/well sits under trees, not in a bare field.
	_place_cluster(root, "mango_tree.glb", 16, Vector2(2920, 1150), 220.0, 0.8, 1.4, 308)
	_place_cluster(root, "oak_tree.glb", 12, Vector2(2920, 1150), 220.0, 0.8, 1.4, 309)
	_place_cluster(root, "birch_tree.glb", 6, Vector2(2920, 1150), 220.0, 0.8, 1.3, 310)
	# v0.7.0 W1: fruit grove at the village core — banana + coconut
	# beside the mango, so the market square sits in a fruit grove.
	_place_cluster(root, "banana_tree_low_poly.glb", 4, Vector2(2920, 1150), 220.0, 0.8, 1.4, 315)
	_place_cluster(root, "coconut_tree.glb", 6, Vector2(2920, 1150), 220.0, 0.8, 1.3, 316)
	# --- real grass everywhere except roads / buildings / water ---
	# v0.6.0 Phase 2: map-wide grass up (9_vars 1200->1800, 4pcs
	# 600->1000) — the CLUSTERS in _place_v060_meadow do the heavy
	# lifting at viewpoints; the map-wide layer just stops the rest
	# of the world looking bald between clusters.
	_place_multimesh(root, "grass_pack_9_vars.glb", 1800, 0.8, 1.5,
		func(x: float, z: float, h: float) -> bool: return h > 1.0 and h < 380.0 and not _near_street(x, z) and ZoneLogic.coast_mask(x, z) < 0.5, 151)
	_place_multimesh(root, "grass_pack_4pcs.glb", 1000, 0.8, 1.5,
		func(x: float, z: float, h: float) -> bool: return h > 1.0 and h < 380.0 and not _near_street(x, z) and ZoneLogic.coast_mask(x, z) < 0.5, 152)
	_place_multimesh(root, "grass_patches.glb", 40, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return (ZoneLogic.village_mask(x, z) > 0.4 or (1.0 - maxf(maxf(maxf(ZoneLogic.jungle_mask(x, z), ZoneLogic.village_mask(x, z)), ZoneLogic.mountain_mask(x, z)), maxf(ZoneLogic.city_mask(x, z), ZoneLogic.coast_mask(x, z)))) > 0.5) and h > 1.0 and h < 380.0, 153)
	# --- wildflowers: dense clusters in meadows / village fields ---
	# v0.6.0 Phase 2: daisies 300->500 map-wide; the real meadow
	# coverage is the _place_v060_meadow clusters (real GLB flowers
	# replace the procedural star-flowers at every viewpoint).
	_place_multimesh(root, "flowers_daisies.glb", 500, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return (ZoneLogic.village_mask(x, z) > 0.4 or (1.0 - maxf(maxf(maxf(ZoneLogic.jungle_mask(x, z), ZoneLogic.village_mask(x, z)), ZoneLogic.mountain_mask(x, z)), maxf(ZoneLogic.city_mask(x, z), ZoneLogic.coast_mask(x, z)))) > 0.5) and h > 1.0 and h < 380.0, 161)
	_place_multimesh(root, "flowers_bunch.glb", 60, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return (1.0 - maxf(maxf(maxf(ZoneLogic.jungle_mask(x, z), ZoneLogic.village_mask(x, z)), ZoneLogic.mountain_mask(x, z)), maxf(ZoneLogic.city_mask(x, z), ZoneLogic.coast_mask(x, z)))) > 0.6 and h > 1.0 and h < 380.0, 162)
	_place_multimesh(root, "flower_single.glb", 60, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 163)
	# --- river banks + coast: rocks and bushes along the water ---
	# v0.6.0 Phase 2: the map-wide river sampler only ever found
	# ~13 rocks (narrow band, try cap) — CLUSTERS on the river curve
	# below place them for real. Coast rocks/bushes up too.
	_place_multimesh(root, "rocks_lowpoly.glb", 60, 0.7, 1.6,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.river_mask(x, z) > 0.3 and h < 15.0, 171, 0.8)
	_place_multimesh(root, "bush_simple.glb", 60, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.river_mask(x, z) > 0.3 and h > 1.0 and h < 20.0, 172)
	_place_multimesh(root, "rocks_lowpoly.glb", 80, 0.7, 1.6,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.coast_mask(x, z) > 0.5 and h < 8.0, 173, 0.8)
	_place_multimesh(root, "bush_simple.glb", 60, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.coast_mask(x, z) > 0.4 and h > 1.0 and h < 8.0, 174)
	# river rock/bush clusters ON the river curve (z, centre x from
	# the same formula as ZoneLogic.river_mask): the map-wide sampler
	# above misses this narrow band almost entirely.
	var ri := 0
	for rz in [-800.0, 0.0, 800.0, 1600.0, 2400.0]:
		var rcx := -1900.0 + 500.0 * sin(rz / 1400.0) + 250.0 * sin(rz / 520.0 + 1.7)
		_place_cluster(root, "rocks_lowpoly.glb", 8, Vector2(rcx, rz), 120.0, 0.7, 1.6, 331 + ri * 2, 1.0, 15.0, 0.8)
		_place_cluster(root, "bush_simple.glb", 8, Vector2(rcx, rz), 120.0, 0.8, 1.4, 332 + ri * 2, 1.0, 20.0)
		ri += 1
	# beach rock/bush cluster by the lighthouse beach
	_place_cluster(root, "rocks_lowpoly.glb", 10, Vector2(-1800, 2800), 300.0, 0.7, 1.6, 321, 0.5, 8.0, 0.8)
	_place_cluster(root, "bush_simple.glb", 10, Vector2(-1800, 2800), 300.0, 0.8, 1.4, 322, 1.0, 8.0)
	_place_street_lamps(root)

# v0.6.0 Phase 1: place the Palworld batch (sess-630061060) — real GLB
# houses/trees/grass/flowers/props. RULE: new GLB houses NEVER get a
# _roof_for pyramid cap — every one of them has its own real roof (the
# v0.5 beam + floating-pyramid bugs came from capping GLB houses).
# Tri budget (High, this phase): houses ~200k, trees ~200k, grass/flowers
# ~700k, props ~70k, stones ~50k — see TEST_REPORT.md v0.6.0 Phase 1 note.
func _place_v060(root: Node3D) -> void:
	# --- real GLB houses: village scattered + village core cluster ---
	# v0.9.0 Update 1: max_drop 2.5 — ground every house to the lowest
	# terrain point under its footprint (see _ground_low).
	_place_multimesh(root, "medieval_house.glb", 8, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 201, 2.5)
	_place_multimesh(root, "farmhouse.glb", 6, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 202, 2.5)
	_place_multimesh(root, "log_cabin.glb", 3, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 203, 2.5)
	_place_multimesh(root, "barn.glb", 6, 0.9, 1.2,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 204, 2.5)
	_place_cluster(root, "medieval_house.glb", 6, Vector2(2920, 1150), 200.0, 0.9, 1.2, 205, 1.0, 380.0, 2.5)
	_place_cluster(root, "farmhouse.glb", 6, Vector2(2920, 1150), 200.0, 0.9, 1.2, 206, 1.0, 380.0, 2.5)
	_place_cluster(root, "log_cabin.glb", 3, Vector2(2920, 1150), 200.0, 0.9, 1.2, 207, 1.0, 380.0, 2.5)
	_place_cluster(root, "barn.glb", 5, Vector2(2920, 1150), 200.0, 0.9, 1.2, 208, 1.0, 380.0, 2.5)
	# --- city yard houses: real GLBs on the town core grid ---
	# v0.6.0 Phase 2: the old _place_v060_city_houses (32 houses on
	# 42 m yard cells) is DELETED — the 30 m grid in _place_city_blocks
	# now places ~230 real GLB houses as MultiMeshes (see _city_glb_at),
	# mirrored on the minimap. No separate yard pass anymore.
	# --- dense GLB meadow clusters at the viewpoints ---
	_place_v060_meadow(root)
	# --- jungle village: 3 wooden log cabins along the dirt path ---
	var lc: Array = templates["log_cabin.glb"]
	for p in [Vector2(-2460, -1360), Vector2(-2310, -1210), Vector2(-2520, -1420)]:
		_inst(lc[0], Vector3(p.x, ground_y(p.x, p.y) - 0.5, p.y), randf() * TAU, root)
	# --- real GLB trees: coconut (coast/river), mango (village/jungle/city) ---
	_place_multimesh(root, "coconut_tree.glb", 30, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.coast_mask(x, z) > 0.5 and h > 0.5 and h < 8.0, 211)
	_place_multimesh(root, "coconut_tree.glb", 15, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.river_mask(x, z) > 0.4 and h > 1.0, 212)
	# v060b: the map-wide coconut sampling only found 10/30 coast + 3/15
	# river (the beach/river bands are too narrow for uniform sampling
	# over 7800x7800 m — the try cap runs out first). Clusters ON the
	# beaches + river bank instead, so the coast actually has palms.
	# v060c: the (1000,3700) + (-2800,3200) circles were DELETED — the
	# height probe (tests/probe_beach.gd) shows both are 6-8 m UNDERWATER
	# (the south beach band is further north than assumed). Replaced by
	# a second river-bank cluster; the working beach cluster stays.
	_place_cluster(root, "coconut_tree.glb", 12, Vector2(-1800, 2800), 500.0, 0.8, 1.3, 241, 0.5, 8.0)
	_place_cluster(root, "coconut_tree.glb", 8, Vector2(-1700, 1200), 300.0, 0.8, 1.3, 244, 1.0, 20.0)
	_place_cluster(root, "coconut_tree.glb", 8, Vector2(-1570, 2000), 250.0, 0.8, 1.3, 245, 1.0, 20.0)
	_place_multimesh(root, "mango_tree.glb", 25, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 213)
	_place_multimesh(root, "mango_tree.glb", 15, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.55 and h > 5.0 and h < 200.0, 214)
	_place_multimesh(root, "mango_tree.glb", 10, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 215)
	# --- big old tree: AUTUMN orange hero tree (not green!) — 1 accent only ---
	# v0.9.0 Update 3 Worker 2: the meadow instance LANDED at
	# (-1766,1766), 34 m from the beauty camera, with a 32 m wide x
	# 18 m tall brown canopy — that IS the "giant brown boulder"
	# dominating the meadow shot (probe_u3_w2_world: MultiMesh
	# AABB 32.3x18.0x31.9). Moved 200+ m east to (-1600,1700) so it
	# is a background autumn accent, never a frame-filling mass.
	# v0.9.0 Update 4 Part A: REMOVED the meadow instance entirely.
	# The move did not fix it — in the Update 3 verifier's meadow
	# shot it still reads as a golden-brown bowl floating above the
	# ground with sky underneath and a pink cherry crown on top
	# (225 m from the camera, trunk hidden, flat-bottomed 32 m
	# canopy). The canopy IS a bowl by shape; no grounding sink can
	# fix a tree whose crown is a floating disc. The village
	# instance below is kept (it reads as a tree among houses).
	_place_cluster(root, "big_old_tree.glb", 1, Vector2(2920, 1150), 150.0, 1.0, 1.2, 217)
	# --- real GLB grass + flowers ---
	# v0.6.0 Phase 2: map-wide grass up (tuft 700->1000, gp15
	# 250->350) and dandelions 100->200 — the viewpoint CLUSTERS in
	# _place_v060_meadow do the heavy lifting; the map-wide layer
	# just stops the rest of the world looking bald between clusters.
	_place_multimesh(root, "stylized_grass_tuft.glb", 1000, 0.8, 1.5,
		func(x: float, z: float, h: float) -> bool: return h > 1.0 and h < 380.0 and not _near_street(x, z) and ZoneLogic.coast_mask(x, z) < 0.5, 221)
	_place_multimesh(root, "grass_pack_15.glb", 350, 0.8, 1.5,
		func(x: float, z: float, h: float) -> bool: return h > 1.0 and h < 380.0 and not _near_street(x, z) and ZoneLogic.coast_mask(x, z) < 0.5, 222)
	# HERO ONLY: tuft_of_grass (28.7k tris) + lungwort (35.1k tris) would
	# cost ~30k tris PER instance at map scale — 3 each, at FIXED spots
	# in the meadow_flowers camera frame (camera at (-1790,1790), yaw
	# -1.57 faces +X/east, 1.2 m up, pitch -0.35). v060b: the random
	# clusters (r=25-30 m) never landed in frame in the first run, so the
	# close-up showed only the old procedural flowers.
	var tuft: Array = templates["tuft_of_grass.glb"]
	for p in [Vector2(-1782, 1786), Vector2(-1780, 1792), Vector2(-1785, 1798)]:
		_inst(tuft[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root)
	var lung: Array = templates["spring_lungwort.glb"]
	for p in [Vector2(-1783, 1788), Vector2(-1781, 1794), Vector2(-1786, 1783)]:
		_inst(lung[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root)
	# + 6 real grass patches around the same close-up spot (513 tris each)
	var gp15: Array = templates["grass_pack_15.glb"]
	for p in [Vector2(-1784, 1790), Vector2(-1780, 1785), Vector2(-1788, 1796), Vector2(-1778, 1790), Vector2(-1782, 1800), Vector2(-1790, 1782)]:
		_inst(gp15[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root)
	_place_multimesh(root, "stylized_flowers_dandelions.glb", 200, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return (ZoneLogic.village_mask(x, z) > 0.4 or (1.0 - maxf(maxf(maxf(ZoneLogic.jungle_mask(x, z), ZoneLogic.village_mask(x, z)), ZoneLogic.mountain_mask(x, z)), maxf(ZoneLogic.city_mask(x, z), ZoneLogic.coast_mask(x, z)))) > 0.5) and h > 1.0 and h < 380.0, 225)
	# --- fixed props: stone lanterns, park benches, turbine, temple ---
	var lantern: Array = templates["stone_lantern.glb"]
	for p in [Vector2(60, 1300), Vector2(100, 1360), Vector2(2870, 1150), Vector2(2930, 1250), Vector2(-2400, -1300), Vector2(-2380, 3280)]:
		_inst(lantern[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), randf() * TAU, root)
	var bench: Array = templates["park_bench.glb"]
	for p in [Vector2(55, 1330), Vector2(105, 1300), Vector2(2880, 1180), Vector2(2920, 1120), Vector2(-2360, -1250), Vector2(-1800, 2820)]:
		_inst(bench[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), randf() * TAU, root)
	# "windmill" is actually a MODERN white wind TURBINE (3 blades, no
	# sails) — one on an open hill west of the city, NOT in the village.
	var turbine: Array = templates["windmill.glb"]
	_inst(turbine[0], Vector3(-2600, ground_y(-2600, 2200) - 0.2, 2200), 0.4, root)
	# Aztec temple landmark — v060c: was (1200,-2600) on the mountain
	# foothills, but the height probe (tests/probe_temple_spot.gd) shows
	# a 53 m height range over the temple's 70 m span there — the flat
	# platform would clip/float badly, and the v060_temple camera shot
	# was wedged against a cliff face. Moved to the village fields
	# (2500,1500): only 5.0 m range over 70 m. Scaled to 12 m tall
	# (36 m span) so it fits the gentler slope.
	var temple: Array = templates["aztec_temple.glb"]
	_inst(temple[0], Vector3(2500, ground_y(2500, 1500) - 0.5, 1500), 0.0, root)
	# --- real GLB rocks: stone_pack has 20 templates — mixed placement ---
	_place_mixed_multimesh(root, "stone_pack.glb", 12, 0.7, 1.6,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.mountain_mask(x, z) > 0.5 and h > 100.0 and h < 500.0, 231)
	_place_mixed_multimesh(root, "stone_pack.glb", 12, 0.7, 1.6,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.coast_mask(x, z) > 0.5 and h < 8.0, 232)
	print("PROPS: v060 placed")

# v0.6.0 Phase 2: street-aligned GLB trees — real oaks/cypress in a
# row along every street (13.5 m off the centreline, just outside the
# procedural blob-tree line at 11 m), every 150 m, hash-gated 50%.
# Deterministic (sin-hash, no RNG) so the minimap could mirror it;
# one MultiMesh per species. ~200 trees, ~250k tris on High.
func _place_city_street_trees(root: Node3D) -> void:
	var oak_xfs: Array[Transform3D] = []
	var cyp_xfs: Array[Transform3D] = []
	var palm_xfs: Array[Transform3D] = [] # v0.9.0 Update 2: palm row
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		var z := 75.0
		while z <= 2325.0:
			if _block_hash(sx, z) < 0.5:
				for side: float in [-13.5, 13.5]:
					var tx: float = sx + side
					var th := ground_y(tx, z)
					if th > 1.0 and th < 60.0:
						var sc := 0.9 + _block_hash(tx, z * 2.0) * 0.4
						var xf := Transform3D(Basis(Vector3.UP, _block_hash(tx * 2.0, z) * TAU).scaled(Vector3.ONE * sc), Vector3(tx, th - 0.1, z))
						if _block_hash(tx * 3.0, z) < 0.6:
							oak_xfs.append(xf)
						else:
							cyp_xfs.append(xf)
					# v0.9.0 Update 2: real palms one row further out
					# (17.5 m off the centreline), ~every 3rd spot —
					# the street tree line reads as real palms from
					# above and at eye level, not just blob canopies.
					if _block_hash(tx * 1.7, z * 1.3) < 0.35:
						var poff: float = -17.5 if side < 0.0 else 17.5
						var pth := ground_y(sx + poff, z)
						if pth > 1.0 and pth < 60.0:
							var psc := 0.85 + _block_hash(tx * 2.3, z) * 0.4
							palm_xfs.append(Transform3D(Basis(Vector3.UP, _block_hash(tx * 3.1, z * 1.9) * TAU).scaled(Vector3.ONE * psc), Vector3(sx + poff, pth - 0.1, z)))
			z += 150.0
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		var x := -825.0
		while x <= 825.0:
			if _block_hash(x, sz) < 0.5:
				for side: float in [-13.5, 13.5]:
					var tz: float = sz + side
					var th2 := ground_y(x, tz)
					if th2 > 1.0 and th2 < 60.0:
						var sc2 := 0.9 + _block_hash(x, tz * 2.0) * 0.4
						var xf2 := Transform3D(Basis(Vector3.UP, _block_hash(x * 2.0, tz) * TAU).scaled(Vector3.ONE * sc2), Vector3(x, th2 - 0.1, tz))
						if _block_hash(x * 3.0, tz) < 0.6:
							oak_xfs.append(xf2)
						else:
							cyp_xfs.append(xf2)
					# v0.9.0 Update 2: palm row on the EW streets too.
					if _block_hash(x * 1.3, tz * 1.7) < 0.35:
						var poff2: float = -17.5 if side < 0.0 else 17.5
						var pth2 := ground_y(x, sz + poff2)
						if pth2 > 1.0 and pth2 < 60.0:
							var psc2 := 0.85 + _block_hash(x, tz * 2.3) * 0.4
							palm_xfs.append(Transform3D(Basis(Vector3.UP, _block_hash(x * 1.9, tz * 3.1) * TAU).scaled(Vector3.ONE * psc2), Vector3(x, pth2 - 0.1, sz + poff2)))
			x += 150.0
	# v0.6.0 Phase 6: bucketed per chunk instead of two global MultiMeshes.
	for pair in [["oak_tree.glb", oak_xfs], ["cypress_tree.glb", cyp_xfs], ["palm_tree_v090.glb", palm_xfs]]:
		var list: Array = pair[1]
		if list.is_empty():
			continue
		var arr: Array = templates[pair[0]]
		if arr.is_empty():
			continue
		var t0: Dictionary = arr[0]
		for xf in list:
			_mm_add(pair[0], t0["mesh"], int(t0["tris"]), true, xf)
	print("PROPS: city street GLB trees oak=", oak_xfs.size(), " cypress=", cyp_xfs.size(), " palm=", palm_xfs.size())

# v0.6.0 Phase 2: dense GLB meadow clusters — the density pass that
# actually fills the frame. CLUSTER, don't scatter: 950 map-wide grass
# instances over 60 km² were invisible (Phase 1). These clusters sit
# ON the viewpoints (meadow close-up, village core) so the flowers and
# grass are unmistakable in the screenshots. Real GLB flowers replace
# the procedural star-flowers there (vegetation.gd suppresses the
# procedural ones near the same viewpoints).
func _place_v060_meadow(root: Node3D) -> void:
	# meadow viewpoint (-1800,1800), r=200 — the field_meadow (20 m)
	# and meadow_flowers (close-up) cameras both look at this patch
	_place_cluster(root, "flowers_daisies.glb", 500, Vector2(-1800, 1800), 200.0, 0.8, 1.4, 341)
	_place_cluster(root, "stylized_flowers_dandelions.glb", 80, Vector2(-1800, 1800), 200.0, 0.8, 1.4, 342)
	_place_cluster(root, "flowers_bunch.glb", 40, Vector2(-1800, 1800), 200.0, 0.8, 1.3, 343)
	_place_cluster(root, "stylized_grass_tuft.glb", 800, Vector2(-1800, 1800), 200.0, 0.8, 1.5, 344)
	_place_cluster(root, "grass_pack_15.glb", 150, Vector2(-1800, 1800), 200.0, 0.8, 1.5, 345)
	_place_cluster(root, "grass_pack_9_vars.glb", 1000, Vector2(-1800, 1800), 200.0, 0.8, 1.5, 346)
	# village core (2920,1150), r=250 — flowers + grass among the houses
	_place_cluster(root, "flowers_daisies.glb", 300, Vector2(2920, 1150), 250.0, 0.8, 1.4, 347)
	_place_cluster(root, "stylized_flowers_dandelions.glb", 40, Vector2(2920, 1150), 250.0, 0.8, 1.4, 348)
	_place_cluster(root, "stylized_grass_tuft.glb", 400, Vector2(2920, 1150), 250.0, 0.8, 1.5, 349)
	_place_cluster(root, "grass_pack_9_vars.glb", 500, Vector2(2920, 1150), 250.0, 0.8, 1.5, 350)
	# v0.6.0 Phase 2b: the r=200 meadow cluster is 1 flower per ~50 m2 —
	# the 20 m field_meadow shot still read as flat green. A TIGHT
	# inner cluster r=60 around the cameras, plus a village-approach
	# cluster at (2750,950) r=250 — the village shot's foreground was
	# bare green because its clusters sit at the core, 200 m away.
	_place_cluster(root, "flowers_daisies.glb", 300, Vector2(-1790, 1790), 60.0, 0.8, 1.4, 352)
	_place_cluster(root, "stylized_flowers_dandelions.glb", 40, Vector2(-1790, 1790), 60.0, 0.8, 1.4, 353)
	_place_cluster(root, "stylized_grass_tuft.glb", 400, Vector2(-1790, 1790), 60.0, 0.8, 1.5, 354)
	_place_cluster(root, "grass_pack_9_vars.glb", 300, Vector2(-1790, 1790), 60.0, 0.8, 1.5, 355)
	_place_cluster(root, "flowers_daisies.glb", 200, Vector2(2750, 950), 250.0, 0.8, 1.4, 356)
	_place_cluster(root, "stylized_grass_tuft.glb", 300, Vector2(2750, 950), 250.0, 0.8, 1.5, 357)
	_place_cluster(root, "grass_pack_9_vars.glb", 400, Vector2(2750, 950), 250.0, 0.8, 1.5, 358)
	_place_cluster(root, "oak_tree.glb", 8, Vector2(2750, 950), 250.0, 0.8, 1.4, 359)
	# FIXED hero flowers inside the meadow_flowers camera frame:
	# camera at (-1790,1790), yaw -1.57 faces +X (east), 1.2 m up,
	# pitch -0.35 — the frame covers roughly x -1788..-1770,
	# z 1783..1797. These 16 GLB flowers are IN that frame, so the
	# close-up cannot come back empty again.
	var daisies: Array = templates["flowers_daisies.glb"]
	var dand: Array = templates["stylized_flowers_dandelions.glb"]
	var bunch: Array = templates["flowers_bunch.glb"]
	for p in [Vector2(-1784, 1786), Vector2(-1782, 1790), Vector2(-1780, 1788), Vector2(-1778, 1792), Vector2(-1786, 1794), Vector2(-1776, 1786), Vector2(-1783, 1796), Vector2(-1779, 1798)]:
		_inst(daisies[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root)
	for p in [Vector2(-1785, 1792), Vector2(-1781, 1785), Vector2(-1777, 1790), Vector2(-1784, 1799)]:
		# v0.6.0 Phase 2b: scale 0.7 — at 1.0 the dandelion heads were
		# ~1 m across and filled the whole close-up foreground.
		_inst(dand[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root, 0.7)
	for p in [Vector2(-1782, 1795), Vector2(-1778, 1784), Vector2(-1786, 1788), Vector2(-1780, 1793)]:
		_inst(bunch[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root, 0.85)
	print("PROPS: v060 meadow clusters placed")

# v0.6.0: real GLB houses on the EMPTY yard cells of the city block grid.
# The 42 m grid + jitter are mirrored from _place_city_blocks, and a cell
# is used ONLY when _block_hash < 0.30 (a yard — no procedural house there)
# and the cell is NOT on a street, the frontage strip or the spawn plaza,
# so a GLB house can never overlap a procedural house or a road. The pick
# is weighted (2x medieval/barn) because log_cabin costs 8.8k tris.
# NOTE: generate_minimap.gd only mirrors _block_house_at, so these yard
# houses do NOT appear on the minimap (known gap, later phase).
# v0.7.0 W1 HERO BATCH (sess-2986115311): fruit trees, hero flowers,
# street props. Tri counts from probe_v070_hero — heavy files (lemon
# 14.3k, papaya 8.0k, flowers pack 7.2k, hydrant 13.8k) are FIXED hero
# spots only, never map-wide. Papaya has NO fruit (author) — leafy
# tree only. Traffic sign DROPPED (see PROP_DEFS). NO _roof_for caps.
func _place_v070_hero(root: Node3D) -> void:
	# --- fruit trees: apple (2532) + orange (508, cheap) map-wide ---
	_place_multimesh(root, "apple_tree.glb", 25, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.55 and h > 5.0 and h < 200.0, 401)
	_place_multimesh(root, "orange_tree.glb", 40, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 402)
	_place_multimesh(root, "apple_tree.glb", 20, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 403)
	_place_multimesh(root, "orange_tree.glb", 25, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.village_mask(x, z) > 0.5 and h > 1.0 and h < 200.0, 404)
	_place_multimesh(root, "apple_tree.glb", 10, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 405)
	_place_multimesh(root, "orange_tree.glb", 15, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 406)
	# --- lemon (14.3k): NOT a tree — turntable proof shows a potted
	# lemon SAPLING in a red pot. Placed at 0.08 scale (~0.64 m tall)
	# as potted plants beside the market stalls, never as 8 m trees.
	var lemon: Array = templates["lemon_tree.glb"]
	for p in [Vector2(2860, 1145), Vector2(2935, 1155), Vector2(2895, 1195)]:
		_inst(lemon[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root, 0.08)
	_place_cluster(root, "papaya_tree.glb", 6, Vector2(-2350, -1250), 220.0, 0.8, 1.3, 407)
	_place_cluster(root, "papaya_tree.glb", 4, Vector2(2920, 1150), 220.0, 0.8, 1.3, 408)
	_place_cluster(root, "papaya_tree.glb", 4, Vector2(-2300, -1300), 250.0, 0.8, 1.3, 409)
	# --- hero flowers: big pack (7200 tris) fixed in the meadow
	# close-up frame + village core; cheap pack2 (216 tris) clustered ---
	var hfp: Array = templates["hero_flowers_pack.glb"]
	for p in [Vector2(-1784, 1787), Vector2(-1781, 1791), Vector2(-1786, 1795), Vector2(-1779, 1788), Vector2(-1783, 1797), Vector2(-1780, 1784)]:
		_inst(hfp[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root)
	for p in [Vector2(2900, 1160), Vector2(2930, 1130), Vector2(2890, 1190), Vector2(2950, 1170)]:
		_inst(hfp[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root)
	_place_cluster(root, "hero_flowers_pack2.glb", 400, Vector2(-1800, 1800), 200.0, 0.8, 1.4, 410)
	_place_cluster(root, "hero_flowers_pack2.glb", 200, Vector2(2920, 1150), 250.0, 0.8, 1.4, 411)
	_place_multimesh(root, "hero_flowers_pack2.glb", 300, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return (ZoneLogic.village_mask(x, z) > 0.4 or (1.0 - maxf(maxf(maxf(ZoneLogic.jungle_mask(x, z), ZoneLogic.village_mask(x, z)), ZoneLogic.mountain_mask(x, z)), maxf(ZoneLogic.city_mask(x, z), ZoneLogic.coast_mask(x, z)))) > 0.5) and h > 1.0 and h < 380.0, 412)
	# --- street props: lamps (village / jungle path / coast / plaza),
	# traffic lights at 8 intersections near spawn, hydrants on the
	# main street sidewalks (hero spots — 13.8k tris each) ---
	var lamp: Array = templates["hero_street_lamp.glb"]
	for p in [Vector2(2860, 1140), Vector2(2940, 1160), Vector2(2900, 1200), Vector2(2980, 1100),
			Vector2(-2420, -1340), Vector2(-2350, -1250), Vector2(-2280, -1160), Vector2(-2520, -1450),
			Vector2(-1800, 2820), Vector2(-1700, 2900), Vector2(60, 1330), Vector2(100, 1300)]:
		_inst(lamp[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), randf() * TAU, root)
	var tl: Array = templates["hero_traffic_light.glb"]
	for p in [Vector2(12, 900), Vector2(-12, 900), Vector2(12, 1200), Vector2(-12, 1200),
			Vector2(312, 900), Vector2(288, 900), Vector2(12, 600), Vector2(-12, 600)]:
		_inst(tl[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), randf() * TAU, root)
	var hyd: Array = templates["hero_fire_hydrant.glb"]
	for p in [Vector2(8, 1100), Vector2(-8, 1300), Vector2(8, 1500), Vector2(-8, 900)]:
		_inst(hyd[0], Vector3(p.x, ground_y(p.x, p.y) - 0.05, p.y), randf() * TAU, root)
	print("PROPS: v070 hero placed")

# v0.9.0 Update 2 (Worker 3): the 6 new trees from sess-3765608656.
# Tri counts probed in Godot (tests/probe_v090_trees.log): palm 571 /
# tropical palm 3460 / willow 6258 / banana plant 4342 / pine v090
# 2173 / cherry blossom 7920. Cheap species carry the counts (palm
# 571, pine 2173); heavy species are clusters / hero spots only
# (willow 6258 river banks, cherry 7920 fixed accents). NO _roof_for
# caps — trees are not houses. banyan_tree.glb is DROPPED (see
# PROP_DEFS): it is a flat taro-leaf patch, not a tree.
func _place_v090_trees(root: Node3D) -> void:
	# --- jungle MUCH denser: new broadleaf + fruit species ---
	# banana_plant (4342) clusters at the herbs clearing + village,
	# plus a map-wide jungle layer; the old 9.4k-tri banana drops
	# 95 -> 70 to pay for it (see _place_realism).
	_place_cluster(root, "banana_plant.glb", 25, Vector2(-2300, -1300), 250.0, 0.8, 1.4, 501)
	_place_cluster(root, "banana_plant.glb", 15, Vector2(-2350, -1250), 220.0, 0.8, 1.4, 502)
	_place_multimesh(root, "banana_plant.glb", 40, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.jungle_mask(x, z) > 0.55 and h > 5.0 and h < 200.0, 503)
	# tropical palms at the jungle lake shore + coast (3460 tris)
	_place_cluster(root, "tropical_palm_tree.glb", 12, Vector2(-2600, -600), 500.0, 0.8, 1.3, 504, 1.0, 60.0)
	_place_multimesh(root, "tropical_palm_tree.glb", 20, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.coast_mask(x, z) > 0.5 and h > 0.5 and h < 8.0, 505)
	# --- willows ON the river banks (6258 tris — clusters only) ---
	# The river winds west of the city; willows make the river + the
	# bridge read from the aerial view, not just a blue line.
	var ri := 0
	for rz in [-800.0, 0.0, 800.0, 1600.0, 2400.0]:
		var rcx := -1900.0 + 500.0 * sin(rz / 1400.0) + 250.0 * sin(rz / 520.0 + 1.7)
		_place_cluster(root, "willow_tree.glb", 4, Vector2(rcx, rz), 120.0, 0.8, 1.3, 511 + ri, 1.0, 20.0)
		ri += 1
	# willows at the jungle lake shore too
	_place_cluster(root, "willow_tree.glb", 6, Vector2(-2600, -600), 500.0, 0.8, 1.3, 516, 1.0, 60.0)
	# --- cheap palms everywhere the old palm_trees.glb already is ---
	# palm_tree_v090 is 571 tris (vs palm_trees ~2k) — it can afford
	# map-wide coast/river coverage the old palm could not.
	_place_multimesh(root, "palm_tree_v090.glb", 60, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.coast_mask(x, z) > 0.5 and h > 0.5 and h < 8.0, 521)
	_place_multimesh(root, "palm_tree_v090.glb", 25, 0.8, 1.4,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.river_mask(x, z) > 0.4 and h > 1.0, 522)
	_place_cluster(root, "palm_tree_v090.glb", 12, Vector2(-1800, 2800), 500.0, 0.8, 1.4, 523, 0.5, 8.0)
	# --- pine_tree_v090 (2173 tris): cheap pine for the mountains ---
	# The old pine_tree.glb is heavier; the v090 pine carries the
	# lower-slope forest + a few city-park pines.
	_place_multimesh(root, "pine_tree_v090.glb", 150, 0.8, 1.5,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.mountain_mask(x, z) > 0.5 and h > 80.0 and h < 380.0, 531)
	_place_cluster(root, "pine_tree_v090.glb", 40, Vector2(800, -2600), 400.0, 0.9, 1.5, 532)
	_place_multimesh(root, "pine_tree_v090.glb", 20, 0.8, 1.3,
		func(x: float, z: float, h: float) -> bool: return ZoneLogic.city_mask(x, z) > 0.6 and not _near_street(x, z) and h > 1.0 and h < 60.0, 533)
	# --- fruit trees near the village: banana plants in the grove ---
	_place_cluster(root, "banana_plant.glb", 8, Vector2(2920, 1150), 220.0, 0.8, 1.4, 541)
	_place_cluster(root, "banana_plant.glb", 6, Vector2(2750, 950), 200.0, 0.8, 1.4, 542)
	# --- cherry blossom (7920 tris): HERO accents only, fixed spots ---
	# Pink crowns at the viewpoints that need a colour accent: the
	# meadow close-up, the village core, the city plaza. Never
	# map-wide — 7.9k tris per tree.
	# v0.9.0 Update 3 Worker 2: the two meadow cherries stood 10-15 m
	# from the meadow beauty camera (-1800,1800) — their crowns were
	# cut off at the top of the frame and the trunks hid behind the
	# (now removed) boulder, so they read as a floating pink blob.
	# Moved 50-100 m east into the vista, where they read as whole
	# trees with visible trunks.
	# v0.9.0 Update 4 Part A: cherry_blossom_tree.glb is NOT a tree —
	# it is a garden DIORAMA (535 nodes: "Tree Base", "Cliff",
	# "Garden Stones", "Lamp", "Leaves on the floor"). Its wide
	# golden-brown faceted "Tree Base" mound (~9 m across) is the
	# "golden bowl" floating on the meadow horizon with the pink
	# crown growing out of it — the bowl survived the big_old_tree
	# removal because it was never a big_old_tree. Swapped to
	# sakura_tree.glb: same 9 m pink tree, clean bark + canopy only,
	# no diorama base. The cherry template stays in the table
	# (old probes reference it); it is just no longer placed.
	var cherry: Array = templates["sakura_tree.glb"]
	for p in [Vector2(-1750, 1830), Vector2(-1700, 1770)]:
		_inst(cherry[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), randf() * TAU, root)
	for p in [Vector2(2900, 1130), Vector2(2960, 1180), Vector2(2860, 1210)]:
		_inst(cherry[0], Vector3(p.x, ground_y(p.x, p.y) - 0.1, p.y), randf() * TAU, root)
	_inst(cherry[0], Vector3(40, ground_y(40, 1400) - 0.1, 1400), 0.0, root) # frontage strip — _block_house_at excludes houses here
	print("PROPS: v090 trees placed")

# v0.9.0 Update 2 (Worker 3): DIRT-ROAD CONNECTORS. The audit found
# the asphalt network itself is one connected component (city grid
# 7 NS x 9 EW + coast highway meets the x=0 NS road at z=2600 — see
# phase notes), but three things stood ISOLATED from it: the river
# bridge (no road reaches it), the village (no roads at all), and the
# jungle dirt path (ends in the jungle, 1.2 km from the grid). These
# terrain-following dirt quads (same "path" material as the jungle
# path) join them to the grid so a player can walk road-to-road
# across the whole map. Mirrored in tests/generate_minimap.gd.
func _dirt_road(points: Array, width: float) -> void:
	var half := width * 0.5
	for pi in points.size() - 1:
		var a: Vector2 = points[pi]
		var b: Vector2 = points[pi + 1]
		var seg := b - a
		var n := maxi(1, int(seg.length() / 12.0))
		var perp := Vector2(-seg.y, seg.x).normalized() * half
		for k in n:
			var t0 := float(k) / float(n)
			var t1 := float(k + 1) / float(n)
			var p0: Vector2 = a.lerp(b, t0)
			var p1: Vector2 = a.lerp(b, t1)
			var h0 := ground_y(p0.x, p0.y)
			var h1 := ground_y(p1.x, p1.y)
			# v0.9.0 Update 3 Worker 2: neutral dirt brown (was
			# red-brown 0.62,0.45,0.28 — the red-orange path).
			var dc := Color(0.58, 0.50, 0.40) if k % 2 == 0 else Color(0.53, 0.46, 0.37)
			var mb := _mesh_builder_for("path", (p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5)
			mb.add_quad(Vector3(p0.x - perp.x, h0 + 0.45, p0.y - perp.y), Vector3(p0.x + perp.x, h0 + 0.45, p0.y + perp.y), Vector3(p1.x + perp.x, h1 + 0.45, p1.y + perp.y), Vector3(p1.x - perp.x, h1 + 0.45, p1.y - perp.y), dc)

func _place_v090_roads(root: Node3D) -> void:
	# City grid (EW road z=1200) -> river bridge east bank (-1650,1200)
	# -> bridge deck -> west bank (-1780,1200) -> clearing (-2100,1200).
	# River centre at z=1200 is x≈-1713 (same formula as
	# ZoneLogic.river_mask); the bridge GLB sits there.
	_dirt_road([Vector2(-900, 1200), Vector2(-1200, 1200), Vector2(-1500, 1200), Vector2(-1650, 1200)], 6.0)
	_dirt_road([Vector2(-1780, 1200), Vector2(-1950, 1200), Vector2(-2100, 1200)], 6.0)
	# City grid (EW road z=1200, x=900) -> village approach (2750,1170).
	# Ends before the market square / well (2900,1200) so the road
	# never paves over them.
	_dirt_road([Vector2(900, 1200), Vector2(1500, 1190), Vector2(2200, 1180), Vector2(2750, 1170)], 6.0)
	# Jungle path east end (-2050,-950) -> city grid NW corner (-900,0).
	# Stays east of the river the whole way (river centre runs
	# x≈-2246 at z=-950 to x≈-1978 at z=-600; the road runs x -2050
	# -> -1500 -> -900), so no second river crossing is needed.
	_dirt_road([Vector2(-2050, -950), Vector2(-1500, -600), Vector2(-900, -150), Vector2(-900, 0)], 5.0)
	print("PROPS: v090 dirt roads placed")

# v0.6.0: like _place_multimesh, but for files with MULTIPLE templates
# (stone_pack: 20 stones) — instances are dealt round-robin across the
# usable templates (tris < 4000, radius < 3.0: skips the 5.8k/6.1k/4.4k
# stones and the 11 m-wide flat slab), one MultiMesh per template.
func _place_mixed_multimesh(root: Node3D, file: String, count: int, smin: float, smax: float, want: Callable, seed: int) -> void:
	var arr: Array = templates[file]
	var usable: Array = []
	for t in arr:
		if int(t["tris"]) < 4000 and float(t["radius"]) < 3.0:
			usable.append(t)
	if usable.is_empty():
		print("PROPS: no usable template for ", file)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var target := maxi(1, int(round(float(count) * prop_scale)))
	var xfs: Array[Transform3D] = []
	var tries := 0
	while xfs.size() < target and tries < target * 40:
		tries += 1
		var x := rng.randf_range(-3900.0, 3900.0)
		var z := rng.randf_range(-3900.0, 3900.0)
		var h := ground_y(x, z)
		if is_nan(h):
			continue
		if not want.call(x, z, h):
			continue
		var sc := rng.randf_range(smin, smax)
		xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, h - 0.1, z)))
	# deal round-robin across templates so every stone shape is used
	# v0.6.0 Phase 6: dealt instances are bucketed per chunk per
	# template (key "file#ti|cx|cz") instead of one MultiMesh each.
	var per: Dictionary = {}
	for i in xfs.size():
		var ti := i % usable.size()
		if not per.has(ti):
			per[ti] = []
		(per[ti] as Array).append(xfs[i])
	for ti in per.keys():
		var mesh: Mesh = usable[ti]["mesh"]
		var tris := int(usable[ti]["tris"])
		var list: Array = per[ti]
		for xf in list:
			_mm_add("%s#%d" % [file, ti], mesh, tris, true, xf)
	print("PROPS: mixed ", file, " instances=", xfs.size(), " templates_used=", usable.size())

# v0.4: street lamps along the city grid, 12 m off the centreline
# (road edge / sidewalk), one side, every ~300 m on High.
func _place_street_lamps(root: Node3D) -> void:
	var arr: Array = templates["street_lights.glb"]
	if arr.is_empty():
		return
	var mesh: Mesh = arr[0]["mesh"]
	var step := int(300.0 / prop_scale)
	var xfs: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		var z := 0.0
		while z <= 2400.0:
			var h := ground_y(sx + 12.0, z)
			if h > 1.0 and h < 60.0:
				xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(sx + 12.0, h - 0.1, z)))
			z += step
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		var x := -900.0
		while x <= 900.0:
			var h := ground_y(x, sz + 12.0)
			if h > 1.0 and h < 60.0:
				xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(x, h - 0.1, sz + 12.0)))
			x += step
	if xfs.is_empty():
		return
	# v0.6.0 Phase 6: bucketed per chunk instead of one global MultiMesh.
	var lt: Dictionary = arr[0]
	for xf in xfs:
		_mm_add("street_lights.glb", lt["mesh"], int(lt["tris"]), true, xf)
	print("PROPS: street_lights instances=", xfs.size())

# v0.4c: dense cluster placement — samples INSIDE a circle (centre,
# radius) instead of the whole map, so a jungle core / village core can
# actually be dense. Counts are High counts (scaled by prop_scale).
func _place_cluster(root: Node3D, file: String, count: int, centre: Vector2, radius: float, smin: float, smax: float, seed: int, hmin: float = 1.0, hmax: float = 380.0, max_drop: float = -1.0) -> void:
	var arr: Array = templates[file]
	if arr.is_empty():
		print("PROPS: no template for ", file)
		return
	var mesh: Mesh = arr[0]["mesh"]
	var tris := int(arr[0]["tris"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var target := maxi(1, int(round(float(count) * prop_scale)))
	var n := 0
	var tries := 0
	while n < target and tries < target * 60:
		tries += 1
		var x := centre.x + rng.randf_range(-radius, radius)
		var z := centre.y + rng.randf_range(-radius, radius)
		if Vector2(x - centre.x, z - centre.y).length() > radius:
			continue
		var h := ground_y(x, z)
		if is_nan(h) or h < hmin or h > hmax:
			continue
		var sc := rng.randf_range(smin, smax)
		var y := h - 0.1
		if max_drop > 0.0:
			# v0.8.0 W3: GROUND the placement — the mission_peak.png
			# boulder cluster floated because the height was sampled
			# at the centre only: on a ridge crest the merged rock
			# (flat base, ~4.2 m wide at scale 1) overhung the
			# downhill drop, so its straight base edge hung in the air.
			# v0.9.0 Update 1: same fix for HOUSES — the footprint
			# radius now comes from the template's real AABB (a
			# houses_free row is ~30 m wide, a farmhouse ~18 m), not
			# a fixed 2.4 m. Sample the terrain around the footprint
			# and sink the base to the LOWEST point, so no edge can
			# overhang. Spots steeper than max_drop are skipped.
			var ab := mesh.get_aabb()
			var fr := maxf(ab.size.x, ab.size.z) * 0.5 * sc * 1.15
			var low := h
			for k in 8:
				var a := TAU * float(k) / 8.0
				var eh := ground_y(x + cos(a) * fr, z + sin(a) * fr)
				if not is_nan(eh):
					low = minf(low, eh)
			if h - low > max_drop:
				continue
			y = low - 0.1
		# v0.6.0 Phase 6: bucketed per chunk instead of one global MultiMesh.
		_mm_add(file, mesh, tris, true, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y, z)))
		n += 1
	if n == 0:
		return
	print("PROPS: cluster ", file, " instances=", n)

func _place_multimesh(root: Node3D, file: String, count: int, smin: float, smax: float, want: Callable, seed: int, max_drop: float = -1.0) -> void:
	var arr: Array = templates[file]
	if arr.is_empty():
		print("PROPS: no template for ", file)
		return
	var mesh: Mesh = arr[0]["mesh"]
	var tris := int(arr[0]["tris"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# v0.4: counts are High counts — scale by quality (Low 0.35 / Med 0.6)
	var target := maxi(1, int(round(float(count) * prop_scale)))
	var n := 0
	var tries := 0
	while n < target and tries < target * 40:
		tries += 1
		var x := rng.randf_range(-3900.0, 3900.0)
		var z := rng.randf_range(-3900.0, 3900.0)
		var h := ground_y(x, z)
		if is_nan(h):
			continue
		if not want.call(x, z, h):
			continue
		var sc := rng.randf_range(smin, smax)
		var y := h - 0.1
		if max_drop > 0.0:
			# v0.8.0 W3: same footprint grounding as _place_cluster —
			# sink the base to the lowest terrain point under the
			# footprint, skip spots steeper than max_drop, so rocks
			# (and v0.9.0: houses) can never overhang a drop
			# (mission_peak.png). Radius from the template's real
			# AABB — a houses_free row is ~30 m wide, not 4.2 m.
			var ab := mesh.get_aabb()
			var fr := maxf(ab.size.x, ab.size.z) * 0.5 * sc * 1.15
			var low := h
			for k in 8:
				var a := TAU * float(k) / 8.0
				var eh := ground_y(x + cos(a) * fr, z + sin(a) * fr)
				if not is_nan(eh):
					low = minf(low, eh)
			if h - low > max_drop:
				continue
			y = low - 0.1
		# v0.6.0 Phase 6: bucketed per chunk instead of one global MultiMesh.
		_mm_add(file, mesh, tris, true, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), Vector3(x, y, z)))
		n += 1
	print("PROPS: ", file, " instances=", n)

func _process(delta: float) -> void:
	# Gentle bob for the sea boats
	# v0.6.0 Phase 6: bobbing nodes live in streamed chunks — a node
	# freed on chunk unload becomes invalid, so prune it here. The
	# validity check must happen BEFORE any typed assignment: assigning
	# a freed instance to a MeshInstance3D var is itself an error.
	var t := Time.get_ticks_msec() / 1000.0
	for i in range(_bobbing.size() - 1, -1, -1):
		var b: Dictionary = _bobbing[i]
		if not is_instance_valid(b["node"]):
			_bobbing.remove_at(i)
			continue
		var mi: MeshInstance3D = b["node"]
		mi.position.y = float(b["base_y"]) + sin(t * 0.8 + float(b["phase"])) * 0.35
		mi.rotation.z = sin(t * 0.6 + float(b["phase"])) * 0.03

# ---------------- GLB merge (adapted from go-dot-game merge_minimal.gd) ----------------
func _merge_glb(path: String, scale_mode: String, target_size: float, group_radius: float, exclude_names: Array) -> Array:
	var glb: PackedScene = load(path)
	if glb == null:
		print("PROPS: FAIL load ", path)
		return []
	var inst: Node = glb.instantiate()
	add_child(inst)
	var items: Array = []
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var skip := false
		for ex in exclude_names:
			if String(mi.name).contains(String(ex)):
				skip = true
				break
		if skip:
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != inst:
			var n3 := n as Node3D
			if n3 != null:
				xf = n3.transform * xf
			n = n.get_parent()
		items.append({"mi": mi, "xf": xf})
	if items.is_empty():
		inst.free()
		return []
	var centres: Array[Vector2] = []
	for it in items:
		var mi2: MeshInstance3D = it["mi"]
		var xf2: Transform3D = it["xf"]
		centres.append(Vector2((xf2 * mi2.mesh.get_aabb().get_center()).x, (xf2 * mi2.mesh.get_aabb().get_center()).z))
	var group_of: Array[int] = []
	for i in items.size():
		group_of.append(-1)
	var ngroups := 0
	if group_radius <= 0.0:
		for i in items.size():
			group_of[i] = 0
		ngroups = 1
	else:
		for i in items.size():
			if group_of[i] >= 0:
				continue
			group_of[i] = ngroups
			var frontier: Array[int] = [i]
			while not frontier.is_empty():
				var a: int = frontier.pop_back()
				for j in items.size():
					if group_of[j] < 0 and centres[a].distance_to(centres[j]) <= group_radius:
						group_of[j] = ngroups
						frontier.append(j)
			ngroups += 1
	var out: Array = []
	for gi in ngroups:
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for i in items.size():
			if group_of[i] != gi:
				continue
			var mi3: MeshInstance3D = items[i]["mi"]
			var xf3: Transform3D = items[i]["xf"]
			var ab := mi3.mesh.get_aabb()
			for corner in [ab.position, ab.position + Vector3(ab.size.x, 0, 0),
					ab.position + Vector3(0, ab.size.y, 0), ab.position + Vector3(0, 0, ab.size.z),
					ab.position + Vector3(ab.size.x, ab.size.y, 0), ab.position + Vector3(ab.size.x, 0, ab.size.z),
					ab.position + Vector3(0, ab.size.y, ab.size.z), ab.position + ab.size]:
				var p: Vector3 = xf3 * corner
				mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
				mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
		# v1.0.0 Update 3 W2: GROUND THE MERGE — mn.y above comes from
		# AABB CORNERS. A rotated sub-mesh's corner dips BELOW its real
		# lowest vertex, so the rebase below lifted the whole template:
		# pine_tree.glb's merged mesh started at y=+1.72 and
		# willow_tree.glb at y=+0.57 (audit probe_v100_u3_w2_veg2:
		# 294/294 pines floating, worst clearance 2.48 m; 9/14 willows
		# floating, worst 0.61 m; tree_unknown.glb +0.27 too). Rebase
		# on the TRUE lowest transformed vertex instead, so every
		# merged template's base sits at y=0. (Corner mn.y is always
		# <= the true vertex min, so this only ever lowers the mesh
		# toward the ground, never raises it. mn.x/mn.z keep the
		# corner values: only the Y rebase affects grounding.)
		var vmin_y := 1e9
		for i in items.size():
			if group_of[i] != gi:
				continue
			var mi5: MeshInstance3D = items[i]["mi"]
			var xf5: Transform3D = items[i]["xf"]
			for s in mi5.mesh.get_surface_count():
				var arr5: Array = mi5.mesh.surface_get_arrays(s)
				if arr5[Mesh.ARRAY_VERTEX] == null:
					continue
				var verts5: PackedVector3Array = arr5[Mesh.ARRAY_VERTEX]
				for v5 in verts5:
					vmin_y = minf(vmin_y, (xf5 * v5).y)
		if vmin_y < 1e8:
			mn.y = vmin_y
		var h_raw: float = mx.y - mn.y
		var span: float = maxf(mx.x - mn.x, mx.z - mn.z)
		if h_raw < 0.01 and span < 0.01:
			continue
		var sc := 1.0
		if target_size > 0.0:
			sc = target_size / (h_raw if scale_mode == "height" else span)
		var cx: float = (mn.x + mx.x) * 0.5
		var cz: float = (mn.z + mx.z) * 0.5
		var by_mat: Dictionary = {}
		for i in items.size():
			if group_of[i] != gi:
				continue
			var mi4: MeshInstance3D = items[i]["mi"]
			var xf4: Transform3D = items[i]["xf"]
			var nb: Basis = xf4.basis.orthonormalized()
			for s in mi4.mesh.get_surface_count():
				var arr: Array = mi4.mesh.surface_get_arrays(s)
				if arr[Mesh.ARRAY_VERTEX] == null:
					continue
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				if verts.is_empty():
					continue
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var mat: Material = mi4.mesh.surface_get_material(s)
				if mat == null:
					mat = mi4.get_active_material(s)
				if mat == null:
					mat = StandardMaterial3D.new()
				if not by_mat.has(mat):
					by_mat[mat] = {"v": [], "n": [], "uv": [], "col": [], "idx": [], "tris": 0}
				var d: Dictionary = by_mat[mat]
				var base: int = (d["v"] as Array).size()
				for vi in verts.size():
					var p: Vector3 = (xf4 * verts[vi] - Vector3(cx, mn.y, cz)) * sc
					(d["v"] as Array).append(p)
					var nrm := Vector3.UP
					if vi < norms.size():
						nrm = (nb * norms[vi]).normalized()
					(d["n"] as Array).append(nrm)
					(d["uv"] as Array).append(uvs[vi] if vi < uvs.size() else Vector2.ZERO)
					(d["col"] as Array).append(cols[vi] if vi < cols.size() else Color.WHITE)
				if idx.is_empty():
					for vi in verts.size():
						(d["idx"] as Array).append(base + vi)
					d["tris"] = int(d["tris"]) + verts.size() / 3
				else:
					for ii in idx:
						(d["idx"] as Array).append(base + ii)
					d["tris"] = int(d["tris"]) + idx.size() / 3
		var mesh := ArrayMesh.new()
		for mat in by_mat.keys():
			var d2: Dictionary = by_mat[mat]
			var a2: Array = []
			a2.resize(Mesh.ARRAY_MAX)
			a2[Mesh.ARRAY_VERTEX] = PackedVector3Array(d2["v"])
			a2[Mesh.ARRAY_NORMAL] = PackedVector3Array(d2["n"])
			a2[Mesh.ARRAY_TEX_UV] = PackedVector2Array(d2["uv"])
			a2[Mesh.ARRAY_COLOR] = PackedColorArray(d2["col"])
			a2[Mesh.ARRAY_INDEX] = PackedInt32Array(d2["idx"])
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		# v0.6.0 Phase 3: brighten dark flat-colour foliage. Several
		# Sketchfab trees ship with near-black leaf albedos (oak
		# Leaves 0.02/0.25/0.01, mango ForestGreen 0.017/0.095/0.022)
		# — on their shadow side they render as black silhouettes
		# (the big near-black tree in jungle.png). Textured materials
		# (albedo white) are untouched; only dark green-dominant flat
		# colours are lifted ~2.2x so foliage reads green, not black.
		for si in mesh.get_surface_count():
			var sm := mesh.surface_get_material(si) as StandardMaterial3D
			if sm == null or _brightened_mats.has(sm.get_instance_id()):
				continue
			var ac := sm.albedo_color
			var acmax := maxf(maxf(ac.r, ac.g), ac.b)
			if acmax < 0.4 and ac.g > ac.r * 1.5 and ac.g > ac.b * 1.5:
				sm.albedo_color = Color(minf(ac.r * 2.2, 1.0), minf(ac.g * 2.2, 1.0), minf(ac.b * 2.2, 1.0), ac.a)
				_brightened_mats[sm.get_instance_id()] = true
		var final_h: float = h_raw * sc
		var radius: float = span * 0.5 * sc
		# v0.9.0 Update 4 Part A: real footprint (x/z span after
		# scaling) so _roof_for can size a roof to the BUILDING, not
		# to the whole pack's AABB radius (see _roof_for).
		var foot_w: float = (mx.x - mn.x) * sc
		var foot_d: float = (mx.z - mn.z) * sc
		var tris := 0
		for mat in by_mat.keys():
			tris += int((by_mat[mat] as Dictionary)["tris"])
		out.append({"mesh": mesh, "height": final_h, "radius": radius, "tris": tris, "foot_w": foot_w, "foot_d": foot_d})
	inst.free()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["height"]) > float(b["height"]))
	return out
