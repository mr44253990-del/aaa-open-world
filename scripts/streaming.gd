# RAKIB OPEN WORLD — chunk streaming: 8x8 chunks of 1000m.
# Loads the 3x3 chunks around the player (5x5 on High), unloads the rest.
# Each chunk: merged vegetation mesh + city roads (if overlapping the city).
# Props (GLBs) are global and always loaded — they are few.
class_name ChunkStreamer
extends Node3D

const CHUNK_SIZE := 1000.0
const CHUNKS := 8 # 8x8 = 8000m world

var terrain: Terrain3DData
var radius: int = 1 # 1 = 3x3, 2 = 5x5
var density_scale: float = 1.0
# v0.7.0 W3 — ULTRA: full density + longest stream radius. The base
# `radius` stays owned by World.apply_quality (1 Low/Med, 2 High);
# ultra_mode only widens the EFFECTIVE radius to 3 (7x7), so turning
# Ultra off restores the base radius with no extra bookkeeping.
var ultra_mode: bool = false
# v0.7.0 W3 — WALK-FORWARD streaming: as the player walks, the wanted
# square shifts one chunk AHEAD of the movement direction, so chunks
# in front load early and chunks behind unload. Velocity is smoothed
# from the player's movement; a >150 m jump in one update is a
# teleport, not a walk, and resets the tracker (no bogus shift).
var walk_ahead_enabled: bool = true
var _vel := Vector3.ZERO # smoothed planar velocity (m/s)
var _ahead := Vector2i.ZERO # chunk offset of the shift (0 when still)
var _last_pos := Vector3.INF
var _last_ms := 0
var _pred_loads := 0 # chunks loaded ahead of the player chunk
var _behind_unloads := 0 # chunks unloaded from behind the player chunk
# v0.6.0 Phase 6: props stream through the SAME chunks as the
# vegetation — build_prop_chunk() materialises a chunk's props and
# they are freed with the chunk on unload. Null until World wires it.
var props: PropsBuilder = null
# v0.9.0 Update 3 (W4): NPCs + sounds stream too. NPCs are NOT
# freed/rebuilt per chunk (their quest state, daily-life mode and
# pedestrian waypoints must survive) — instead the streamer hides
# far NPCs and NPCBuilder stops walking them (see
# NPCBuilder.apply_chunk_visibility). Sounds stream inside
# SoundSystem (lazy per-zone track loading). Null until World wires it.
var npcs: NPCBuilder = null
var _chunks_loaded_total := 0 # chunk loads since setup (walk-test proof)
var _chunks_unloaded_total := 0 # chunk unloads since setup
var _npc_visible := 0 # NPCs visible after the last streaming pass
var _npc_hidden := 0 # NPCs hidden after the last streaming pass
var _npc_stream_dirty := true # first pass always applies NPC visibility
var _loaded: Dictionary = {} # Vector2i -> Node3D
var _player: Node3D
var _road_mat: StandardMaterial3D
var _road_line_mat: StandardMaterial3D
var _walk_mat: StandardMaterial3D
var _park_mat: StandardMaterial3D
var _mark_white_mat: StandardMaterial3D

func setup(p_terrain: Terrain3DData, p_player: Node3D) -> void:
	terrain = p_terrain
	_player = p_player
	_road_mat = StandardMaterial3D.new()
	# v0.5 REALISM: real asphalt texture (aggregate + cracks) instead of
	# a flat grey. The MeshBuilder now writes planar UVs, so the texture
	# tiles every 10 m along the road. Vertex colours tint per segment.
	_road_mat.albedo_texture = load("res://terrain/textures/asphalt.png")
	_road_mat.albedo_color = Color(0.92, 0.92, 0.95)
	_road_mat.vertex_color_use_as_albedo = true
	_road_mat.roughness = 0.95
	_road_line_mat = StandardMaterial3D.new()
	# v0.4: saturated bright yellow — the pale (0.85,0.8,0.4) dashes
	# were invisible at eye level.
	_road_line_mat.albedo_color = Color(1.0, 0.78, 0.05)
	_road_line_mat.roughness = 0.9
	_walk_mat = StandardMaterial3D.new()
	# v0.5: real sand/concrete texture (tinted light grey) instead of flat
	# v0.6.0 Phase 3: (0.72,0.72,0.70) halved the new sand texture's
	# brightness — sidewalks went muddy. The texture carries the
	# colour now; keep the tint near-white.
	_walk_mat.albedo_texture = load("res://terrain/textures/sand.png")
	_walk_mat.albedo_color = Color(0.88, 0.88, 0.86)
	_walk_mat.vertex_color_use_as_albedo = true
	_walk_mat.roughness = 0.95
	_park_mat = StandardMaterial3D.new()
	# v0.5: real grass texture — the old flat (0.30,0.50,0.20) quads were
	# the pale lime rectangles in the v0.4 aerial. Now parks blend with
	# the terrain grass, with per-tile colour variation below.
	# v0.6.0 Phase 3: the terrain grass tint is WHITE now (the
	# texture carries the colour — see generate_terrain.gd), so the
	# park's old (0.30,0.50,0.19) tint would re-darken parks to pure
	# green. Near-white tint keeps park and lawn the same colour.
	_park_mat.albedo_texture = load("res://terrain/textures/grass.png")
	_park_mat.albedo_color = Color(0.85, 0.85, 0.85)
	_park_mat.vertex_color_use_as_albedo = true
	_park_mat.roughness = 1.0
	_mark_white_mat = StandardMaterial3D.new()
	_mark_white_mat.albedo_color = Color(0.92, 0.92, 0.90)
	_mark_white_mat.roughness = 0.9

func chunk_of(pos: Vector3) -> Vector2i:
	return Vector2i(
		clampi(int(floor((pos.x + 4000.0) / CHUNK_SIZE)), 0, CHUNKS - 1),
		clampi(int(floor((pos.z + 4000.0) / CHUNK_SIZE)), 0, CHUNKS - 1))

# v0.7.0 W3: effective stream radius — 3 (7x7) on Ultra, else the
# base radius World set (1 Low/Med, 2 High).
func eff_radius() -> int:
	return 3 if ultra_mode else radius

# v0.7.0 W3: turn Ultra streaming on/off. Rebuilds the loaded chunks
# only when the effective radius actually changes.
func set_ultra(on: bool) -> void:
	if on == ultra_mode:
		return
	ultra_mode = on
	if _loaded.is_empty():
		return
	print("STREAM: ultra_mode=", ultra_mode, " eff_radius=", eff_radius())
	rebuild()

# v0.7.0 W3: the chunk offset the wanted square shifts by while the
# player walks (0,0 when standing still). One chunk ahead in the
# movement direction — diagonal movement shifts both axes.
func ahead_offset() -> Vector2i:
	return _ahead

# v0.7.0 W3: walk stats for the probe log.
func walk_stats() -> Dictionary:
	return {"pred_loads": _pred_loads, "behind_unloads": _behind_unloads,
		"vel_mps": Vector2(_vel.x, _vel.z).length(), "ahead": _ahead}

# v0.9.0 Update 3 (W4): full streaming stats — chunk load/unload
# totals, NPC visibility, walk-ahead counters. The probe logs this
# after a walk to prove load/unload balance and 0 leaks.
func stream_stats() -> Dictionary:
	return {"loaded_chunks": _loaded.size(),
		"chunks_loaded_total": _chunks_loaded_total,
		"chunks_unloaded_total": _chunks_unloaded_total,
		"pred_loads": _pred_loads, "behind_unloads": _behind_unloads,
		"npc_visible": _npc_visible, "npc_hidden": _npc_hidden,
		"leaks": verify_want().size()}

# v0.9.0 Update 3 (W4): swap the road materials' albedo textures to
# the texture-quality variant (asphalt / sand / grass). The terrain
# textures themselves are swapped by TextureQuality.apply_to_assets
# (World.apply_texture_quality calls both).
func apply_texture_quality(level: int) -> void:
	if _road_mat != null:
		TextureQuality.apply_to_material(level, _road_mat, "asphalt")
	if _walk_mat != null:
		TextureQuality.apply_to_material(level, _walk_mat, "sand")
	if _park_mat != null:
		TextureQuality.apply_to_material(level, _park_mat, "grass")

# v0.7.0 W3: leak check — every loaded chunk must be inside the
# current want-set (shifted square). Returns the leaked chunk keys
# (empty = 0 leaks).
func verify_want() -> Array:
	var want := _want_set()
	var leaked: Array = []
	for c in _loaded.keys():
		if not want.has(c):
			leaked.append(c)
	return leaked

func _want_set() -> Dictionary:
	var pc := chunk_of(_player.global_position)
	var centre := pc + _ahead
	var r := eff_radius()
	var want: Dictionary = {}
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var c := centre + Vector2i(dx, dz)
			if c.x < 0 or c.y < 0 or c.x >= CHUNKS or c.y >= CHUNKS:
				continue
			want[c] = true
	return want

func _update_velocity(p_vel: Vector3) -> void:
	# Explicit velocity (probes drive the walk in big steps per frame,
	# so wall-clock velocity would be meaningless there).
	if p_vel.x != INF:
		_vel = Vector3(p_vel.x, 0, p_vel.z)
	else:
		var now := Time.get_ticks_msec()
		var pos := _player.global_position
		if _last_pos.x == INF or _last_ms == 0:
			_last_pos = pos
			_last_ms = now
			_vel = Vector3.ZERO
			return
		var dt := float(now - _last_ms) / 1000.0
		var jump: Vector3 = pos - _last_pos
		_last_pos = pos
		_last_ms = now
		if dt <= 0.001:
			return
		# Teleport guard: a >150 m jump in one update is spawn_at /
		# fast travel — kill the velocity so no chunk shift is faked.
		if Vector2(jump.x, jump.z).length() > 150.0:
			_vel = Vector3.ZERO
			return
		var raw := Vector3(jump.x / dt, 0, jump.z / dt)
		_vel = _vel.lerp(raw, 0.4)
	# Direction from smoothed velocity: only axes moving faster than
	# a slow stroll count, so standing / shuffling never shifts.
	var sp := Vector2(_vel.x, _vel.z).length()
	if not walk_ahead_enabled or sp < 1.5:
		_ahead = Vector2i.ZERO
		return
	var ax := 0
	var az := 0
	if absf(_vel.x) > 1.0:
		ax = 1 if _vel.x > 0.0 else -1
	if absf(_vel.z) > 1.0:
		az = 1 if _vel.z > 0.0 else -1
	_ahead = Vector2i(ax, az)

func update_streaming(p_vel: Vector3 = Vector3.INF) -> void:
	if _player == null or terrain == null:
		return
	_update_velocity(p_vel)
	var pc := chunk_of(_player.global_position)
	var want := _want_set()
	var n_loaded := 0
	var n_freed := 0
	for c in want.keys():
		if not _loaded.has(c):
			_load_chunk(c)
			_chunks_loaded_total += 1
			n_loaded += 1
			# Predictive load: this chunk is ahead of the player
			# chunk in the walking direction.
			if _ahead != Vector2i.ZERO:
				var rel: Vector2i = c - pc
				if rel.x * _ahead.x + rel.y * _ahead.y > 0:
					_pred_loads += 1
	for c in _loaded.keys():
		if not want.has(c):
			# Behind-unload: this chunk sits behind the player chunk
			# relative to the walking direction.
			if _ahead != Vector2i.ZERO:
				var rel2: Vector2i = c - pc
				if rel2.x * _ahead.x + rel2.y * _ahead.y < 0:
					_behind_unloads += 1
			var n: Node3D = _loaded[c]
			_loaded.erase(c)
			_chunks_unloaded_total += 1
			n.queue_free()
			n_freed += 1
	if n_loaded > 0 or n_freed > 0:
		print("STREAM: chunks=", _loaded.size(), " +", n_loaded, " -", n_freed, " player_chunk=", pc, " ahead=", _ahead, " r=", eff_radius())
		_npc_stream_dirty = true
	# v0.9.0 Update 3 (W4): NPC visibility follows the loaded set —
	# only when the set changed (or the first pass), so a standing
	# player costs no per-frame NPC bookkeeping.
	if _npc_stream_dirty and npcs != null:
		_npc_stream_dirty = false
		_apply_npc_visibility()

# v0.9.0 Update 3 (W4): re-apply NPC visibility on demand (HUD calls
# this after a quality change alters the pedestrian count — without
# it the visible/hidden stats lag one preset behind, because the
# loaded chunk set does not change when only the count changes).
func refresh_npc_visibility() -> void:
	if npcs == null:
		return
	_apply_npc_visibility()

func _apply_npc_visibility() -> void:
	var vis: Dictionary = npcs.apply_chunk_visibility(_loaded)
	_npc_visible = int(vis.get("visible", 0))
	_npc_hidden = int(vis.get("hidden", 0))

func loaded_count() -> int:
	return _loaded.size()

# v0.6.0 Phase 6: the loaded chunk keys, sorted — the measurement
# probe uses this to prove unload (a teleport must drop far chunks).
func loaded_chunks() -> Array:
	var out := _loaded.keys()
	out.sort()
	return out

# Rebuild every loaded chunk (used when the quality toggle changes the
# vegetation density — without this, Low/Med/High only changed chunk radius).
func rebuild() -> void:
	# v0.7.0 W3: free() (immediate), NOT queue_free() — the old
	# chunks must be GONE before the new ones are built, or a
	# quality change holds old+new chunks at once in RAM. The v0.7.0
	# settings probe was OOM-killed (exit 137) on the Ultra rebuild
	# (25 queued High chunks + 49 new Ultra chunks at once in a 6 GB
	# VM). queue_free only frees at end of frame — too late.
	for c in _loaded.keys():
		var n: Node3D = _loaded[c]
		_loaded.erase(c)
		_chunks_unloaded_total += 1
		n.free()
	_npc_stream_dirty = true
	update_streaming()
	print("STREAM: rebuilt chunks at density=", density_scale, " radius=", radius, " eff_radius=", eff_radius(), " ultra=", ultra_mode)

func _load_chunk(c: Vector2i) -> void:
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [c.x, c.y]
	add_child(root)
	_loaded[c] = root
	var veg := VegetationBuilder.build_chunk(c.x, c.y, terrain, density_scale)
	if veg != null:
		root.add_child(veg)
	_build_roads(c, root)
	# v0.6.0 Phase 6: this chunk's props (GLB MultiMeshes, fixed
	# landmarks, city blocks, roofs, canopy) — freed with the chunk.
	if props != null:
		var pr := props.build_prop_chunk(c.x, c.y)
		if pr != null:
			root.add_child(pr)

func _build_roads(c: Vector2i, root: Node3D) -> void:
	# City grid roads + highway to the coast.
	# v0.2: roads FOLLOW the terrain (40 m segments, ground + 0.18) instead of
	# one flat quad at y=12.35 that the terrain bumps buried — plus centre
	# dashed lines, crosswalks at intersections, sidewalks, and green park
	# squares so the city is not one huge black asphalt sheet.
	var x0 := float(c.x * 1000 - 4000)
	var z0 := float(c.y * 1000 - 4000)
	var x1 := x0 + 1000.0
	var z1 := z0 + 1000.0
	var city_x0 := -1500.0
	var city_x1 := 1500.0
	var city_z0 := 0.0
	var city_z1 := 2600.0
	if x1 < city_x0 or x0 > city_x1 or z1 < city_z0 or z0 > city_z1:
		# No city overlap — but the highway may still cross (x ~0, z 2600..3900)
		if x0 <= 8.0 and x1 >= -8.0 and z1 >= 2600.0 and z0 <= 3900.0:
			_build_highway_segment(x0, z0, x1, z1, root)
		return
	var road_mb := VegetationBuilder.MeshBuilder.new()
	var mark_mb := VegetationBuilder.MeshBuilder.new()
	var walk_mb := VegetationBuilder.MeshBuilder.new()
	var park_mb := VegetationBuilder.MeshBuilder.new()
	# North-south roads every 300 m (v0.3c: was 240 m — did NOT match the
	# terrain control map's 300 m street grid, so the minimap (300 m) and
	# the drivable roads (240 m) disagreed and road meshes sat on grass).
	var gx := -900.0
	while gx <= 900.0:
		if gx + 6.0 >= x0 and gx - 6.0 <= x1:
			var za := maxf(city_z0, z0)
			# v0.9.0 Update 3: NS roads end at the last EW road
			# (z=2400). The old 2400..2600 run was a dead-end stub —
			# a cul-de-sac at the city edge with nowhere to go.
			# Only x=0 continues to z=2600, where it meets the
			# highway to the coast.
			var ns_end := 2400.0 if gx != 0.0 else city_z1
			var zb := minf(ns_end, z1)
			_strip(road_mb, true, gx, za, zb, -6.0, 6.0, 0.18)
			_strip(walk_mb, true, gx, za, zb, -10.0, -6.0, 0.22)
			_strip(walk_mb, true, gx, za, zb, 6.0, 10.0, 0.22)
			_dashes(mark_mb, true, gx, za, zb, 0.38)
			# v0.4: solid white edge lines — they read at eye level AND
			# from above, where the old road was just a black strip.
			_edge_lines(mark_mb, true, gx, za, zb, 0.34)
		gx += 300.0
	# East-west roads every 300 m (v0.3c: was 240 m, same reason)
	var gz := 0.0
	while gz <= 2400.0:
		if gz + 6.0 >= z0 and gz - 6.0 <= z1:
			# v0.9.0 Update 3: EW roads end at the last NS road
			# (x=±900). The old ±900..±1500 run was a dead-end stub.
			# No connection is lost: the dirt-road connectors in
			# props.gd (_place_v090_roads) start at (±900, 1200) —
			# bridge west, village approach east — so every road
			# now ends at a cross street or a real connector.
			var xa := maxf(-900.0, x0)
			var xb := minf(900.0, x1)
			_strip(road_mb, false, gz, xa, xb, -6.0, 6.0, 0.18)
			_strip(walk_mb, false, gz, xa, xb, -10.0, -6.0, 0.22)
			_strip(walk_mb, false, gz, xa, xb, 6.0, 10.0, 0.22)
			_dashes(mark_mb, false, gz, xa, xb, 0.38)
			_edge_lines(mark_mb, false, gz, xa, xb, 0.34)
		gz += 300.0
	# Crosswalks at every grid intersection inside this chunk (300 m grid)
	var ix := -900.0
	while ix <= 900.0:
		var iz := 0.0
		while iz <= 2400.0:
			if ix >= x0 and ix <= x1 and iz >= z0 and iz <= z1:
				_crosswalk(mark_mb, ix, iz)
			iz += 300.0
		ix += 300.0
	# Park squares: every 4th city block is green, not asphalt (300 m grid)
	var bx := -900.0
	var bi := 0
	while bx < 900.0:
		var bz := 0.0
		var bj := 0
		while bz < 2400.0:
			if (bi + bj) % 4 == 0:
				var px0 := maxf(bx + 15.0, x0)
				var px1 := minf(bx + 285.0, x1)
				var pz0 := maxf(bz + 15.0, z0)
				var pz1 := minf(bz + 285.0, z1)
				if px1 > px0 and pz1 > pz0:
					_block(park_mb, px0, pz0, px1, pz1, 0.14)
			bj += 1
			bz += 300.0
		bi += 1
		bx += 300.0
	_add_mesh(road_mb, _road_mat, root)
	_add_mesh(walk_mb, _walk_mat, root)
	_add_mesh(park_mb, _park_mat, root)
	_add_mesh(mark_mb, _mark_white_mat, root)
	# Yellow centre dashes need their own material — rebuild dashes in yellow
	# (mark_mb above holds the white crosswalks; yellow dashes are added by
	# _dashes into a second builder kept in _yellow_mb during this call).
	_add_mesh(_yellow_mb, _road_line_mat, root)
	_yellow_mb = VegetationBuilder.MeshBuilder.new()
	_build_highway_segment(x0, z0, x1, z1, root)

var _yellow_mb := VegetationBuilder.MeshBuilder.new()

func _add_mesh(mb: VegetationBuilder.MeshBuilder, mat: Material, root: Node3D) -> void:
	var mesh := mb.build()
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# Terrain-following strip along one axis: axis_ns=true means the strip runs
# north-south at fixed x, from a to b (z), spanning fixed+w0..fixed+w1.
# v0.5: each 40 m segment gets a slight shade variation (hash) so the
# road is not one perfectly uniform ribbon.
func _strip(mb: VegetationBuilder.MeshBuilder, axis_ns: bool, fixed: float, a: float, b: float, w0: float, w1: float, lift: float) -> void:
	var s := a
	while s < b:
		var sn := minf(s + 40.0, b)
		var h1 := _ground_at(fixed, s, axis_ns)
		var h2 := _ground_at(fixed, sn, axis_ns)
		var sh := 0.88 + _hash1(fixed * 0.37 + s * 0.11) * 0.24
		var col := Color(sh, sh, sh)
		if axis_ns:
			_add_road_quad(mb, Vector3(fixed + w0, h1 + lift, s), Vector3(fixed + w1, h1 + lift, s), Vector3(fixed + w1, h2 + lift, sn), Vector3(fixed + w0, h2 + lift, sn), col)
		else:
			_add_road_quad(mb, Vector3(s, h1 + lift, fixed + w0), Vector3(sn, h1 + lift, fixed + w0), Vector3(sn, h2 + lift, fixed + w1), Vector3(s, h2 + lift, fixed + w1), col)
		s = sn

func _hash1(v: float) -> float:
	var h := sin(v * 12.9898) * 43758.5453
	return h - floor(h)

func _ground_at(fixed: float, along: float, axis_ns: bool) -> float:
	var h := _ground(fixed, along) if axis_ns else _ground(along, fixed)
	return 12.0 if is_nan(h) else h

# Dashed centre line (yellow builder) along a road.
# v0.4: was 0.36 m wide / 5 m long / lift 0.26 — sub-pixel at eye level
# and invisible. Now 0.9 m wide, 6 m long, lift 0.38, saturated yellow.
func _dashes(mb: VegetationBuilder.MeshBuilder, axis_ns: bool, fixed: float, a: float, b: float, lift: float) -> void:
	var s := a + 4.0
	while s < b:
		var sn := minf(s + 6.0, b)
		var h := _ground_at(fixed, (s + sn) * 0.5, axis_ns)
		if axis_ns:
			_add_road_quad(_yellow_mb, Vector3(fixed - 0.45, h + lift, s), Vector3(fixed + 0.45, h + lift, s), Vector3(fixed + 0.45, h + lift, sn), Vector3(fixed - 0.45, h + lift, sn))
		else:
			_add_road_quad(_yellow_mb, Vector3(s, h + lift, fixed - 0.45), Vector3(sn, h + lift, fixed - 0.45), Vector3(sn, h + lift, fixed + 0.45), Vector3(s, h + lift, fixed + 0.45))
		s += 12.0

# Solid white edge lines along both sides of a road (into the white
# mark builder `mb`). Reads at eye level and from 400 m up.
func _edge_lines(mb: VegetationBuilder.MeshBuilder, axis_ns: bool, fixed: float, a: float, b: float, lift: float) -> void:
	var s := a
	while s < b:
		var sn := minf(s + 40.0, b)
		var h1 := _ground_at(fixed, s, axis_ns)
		var h2 := _ground_at(fixed, sn, axis_ns)
		for edge: float in [-5.6, 5.6]:
			var w0: float = edge - 0.18
			var w1: float = edge + 0.18
			if axis_ns:
				_add_road_quad(mb, Vector3(fixed + w0, h1 + lift, s), Vector3(fixed + w1, h1 + lift, s), Vector3(fixed + w1, h2 + lift, sn), Vector3(fixed + w0, h2 + lift, sn))
			else:
				_add_road_quad(mb, Vector3(s, h1 + lift, fixed + w0), Vector3(sn, h1 + lift, fixed + w0), Vector3(sn, h2 + lift, fixed + w1), Vector3(s, h2 + lift, fixed + w1))
		s = sn

# White zebra stripes across both roads at an intersection.
func _crosswalk(mb: VegetationBuilder.MeshBuilder, cx: float, cz: float) -> void:
	var h := _ground(cx, cz)
	if is_nan(h):
		h = 12.0
	for k in 6:
		var off := -5.0 + float(k) * 2.0
		# stripes across the NS road (running east-west)
		_add_road_quad(mb, Vector3(cx - 5.5, h + 0.28, cz + off), Vector3(cx + 5.5, h + 0.28, cz + off), Vector3(cx + 5.5, h + 0.28, cz + off + 0.9), Vector3(cx - 5.5, h + 0.28, cz + off + 0.9))
		# stripes across the EW road (running north-south)
		_add_road_quad(mb, Vector3(cx + off, h + 0.28, cz - 5.5), Vector3(cx + off + 0.9, h + 0.28, cz - 5.5), Vector3(cx + off + 0.9, h + 0.28, cz + 5.5), Vector3(cx + off, h + 0.28, cz + 5.5))

# Flat block quad following terrain in 40 m tiles (parks).
# v0.5: per-tile green variation (hash) so a park reads as lawn, not a
# single flat lime rectangle (the v0.4 aerial's pale blocks).
func _block(mb: VegetationBuilder.MeshBuilder, x0: float, z0: float, x1: float, z1: float, lift: float) -> void:
	var x := x0
	while x < x1:
		var xn := minf(x + 40.0, x1)
		var z := z0
		while z < z1:
			var zn := minf(z + 40.0, z1)
			var h := _ground((x + xn) * 0.5, (z + zn) * 0.5)
			if is_nan(h):
				h = 12.0
			var g := 0.80 + _hash1(x * 0.13 + z * 0.29) * 0.40
			var col := Color(0.85 * g, 1.0 * g, 0.85 * g)
			_add_road_quad(mb, Vector3(x, h + lift, z), Vector3(xn, h + lift, z), Vector3(xn, h + lift, zn), Vector3(x, h + lift, zn), col)
			z = zn
		x = xn

func _build_highway_segment(x0: float, z0: float, x1: float, z1: float, root: Node3D) -> void:
	# Highway x in [-8, 8], z 2600..3900, follows terrain + 0.25
	if x0 > 8.0 or x1 < -8.0 or z1 < 2600.0 or z0 > 3900.0:
		return
	var mb := VegetationBuilder.MeshBuilder.new()
	var za := maxf(2600.0, z0)
	var zb := minf(3900.0, z1)
	var z := za
	while z < zb:
		var zn := minf(z + 50.0, zb)
		var h1 := _ground(0.0, z)
		var h2 := _ground(0.0, zn)
		if is_nan(h1):
			h1 = 12.0
		if is_nan(h2):
			h2 = 12.0
		_add_road_quad(mb, Vector3(-8, h1 + 0.25, z), Vector3(8, h1 + 0.25, z), Vector3(8, h2 + 0.25, zn), Vector3(-8, h2 + 0.25, zn))
		z = zn
	var mesh := mb.build()
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _road_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

func _ground(x: float, z: float) -> float:
	return terrain.get_height(Vector3(x, 0, z))

func _add_road_quad(mb: VegetationBuilder.MeshBuilder, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color = Color.WHITE) -> void:
	# Road quads face up; MeshBuilder.add_quad computes its own normal.
	mb.add_quad(a, b, c, d, col)
