# v0.2: regenerate terrain/map_topdown.png as a TEXTURED aerial map.
# Old map was flat zone-colour blocks (grey city, olive village). New map:
# per-pixel terrain colour from the real height + texture zone, with noise
# variation, hill shading, water depth gradient, sand fringe, real roads
# (city grid + highway + river), and building dots at the real prop spots.
# The HUD minimap reads this same file, so it is fixed too.
extends Node

const N := 1024
const HALF := 4096.0
const STEP := 8.0 # metres per pixel

func _hash(i: int, j: int) -> float:
	var v := sin(float(i * 127 + j * 311) * 12.9898) * 43758.5453
	return v - floor(v)

func _hash2(cx: float, cz: float) -> float:
	var v := sin(cx * 12.9898 + cz * 78.233) * 43758.5453
	return v - floor(v)

# Same street grid as generate_terrain.gd (NS every 300 m, EW every 300 m)
func _on_street(x: float, z: float) -> bool:
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		if absf(x - sx) < 7.0:
			return true
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		if absf(z - sz) < 7.0:
			return true
	return false

func _ready() -> void:
	print("MINIMAP: loading terrain data...")
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	# Pass 1: heights
	var heights := PackedFloat32Array()
	heights.resize(N * N)
	for j in N:
		var z := -HALF + (float(j) + 0.5) * STEP
		for i in N:
			var x := -HALF + (float(i) + 0.5) * STEP
			heights[j * N + i] = data.get_height(Vector3(x, 0, z))
		if j % 256 == 0:
			print("MINIMAP: heights row ", j, "/", N)
	# Pass 2: colours
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for j in N:
		var z := -HALF + (float(j) + 0.5) * STEP
		for i in N:
			var x := -HALF + (float(i) + 0.5) * STEP
			var h := heights[j * N + i]
			var hx0 := heights[j * N + maxi(i - 1, 0)]
			var hx1 := heights[j * N + mini(i + 1, N - 1)]
			var hz0 := heights[maxi(j - 1, 0) * N + i]
			var hz1 := heights[mini(j + 1, N - 1) * N + i]
			var gx := (hx1 - hx0) / (2.0 * STEP)
			var gz := (hz1 - hz0) / (2.0 * STEP)
			var slope := Vector2(gx, gz).length()
			var n := _hash(i, j)
			var v := 0.86 + n * 0.28 # per-pixel variation
			# v0.5: same 90 m edge wiggle as the terrain control map, so
			# zone edges are wavy, not ruler-straight (the jungle bottom
			# and village left edges were straight lines on the map).
			var jx := x + (_hash2(floor(x / 90.0), floor(z / 90.0)) - 0.5) * 160.0
			var jz := z + (_hash2(floor(z / 90.0), floor(x / 90.0)) - 0.5) * 160.0
			var col := Color(0.3, 0.5, 0.2)
			if h < 0.0:
				var d := clampf(-h / 8.0, 0.0, 1.0)
				col = Color(0.16, 0.45, 0.62).lerp(Color(0.02, 0.12, 0.38), d)
				v = 0.9 + n * 0.2
			elif h < 2.5 and (ZoneLogic.coast_mask(x, z) > 0.25 or ZoneLogic.river_mask(x, z) > 0.3 or ZoneLogic.lake_mask(x, z) > 0.3):
				col = Color(0.85, 0.78, 0.55)
				# v0.6.0 Phase 5: palm dots along the dry beach (coast
				# only, h 1-2.5 m) — the coast reads as a palm fringe,
				# not an empty sand band.
				if ZoneLogic.coast_mask(x, z) > 0.5 and h > 1.0 and _hash2(floor(x / 40.0), floor(z / 40.0)) < 0.22:
					col = Color(0.10, 0.42, 0.14)
			elif h > 400.0:
				col = Color(0.93, 0.94, 0.97)
				v = 0.88 + n * 0.24
			elif slope > 0.6 or (h > 370.0 and slope > 0.35):
				col = Color(0.42, 0.40, 0.38)
			elif absf(x) < 7.0 and z > 2400.0 and z < 3900.0:
				col = Color(0.16, 0.16, 0.18) # highway to the coast
			elif ZoneLogic.city_mask(jx, jz) > 0.5:
				# v0.3: streets dark, blocks green/dirt — NOT one flat grey slab
				# v0.4: dirt 0.10 -> 0.04, dry grass -> lawn green (the v0.3
				# aerial still read as a green/yellow/brown checkerboard).
				if _on_street(x, z):
					col = Color(0.16, 0.16, 0.18)
					v = 0.9 + n * 0.2
				else:
					var nb := _hash2(floor(x / 24.0), floor(z / 24.0))
					if nb < 0.04:
						col = Color(0.45, 0.32, 0.20)
					elif nb > 0.93:
						col = Color(0.38, 0.55, 0.22)
					else:
						col = Color(0.30, 0.50, 0.20)
					v = 0.85 + n * 0.3
			elif ZoneLogic.jungle_mask(jx, jz) > 0.5:
				col = Color(0.14, 0.40, 0.14)
				if n > 0.72:
					col = Color(0.10, 0.32, 0.10) # tree speckle
				# v0.6.0 Phase 5: canopy clusters — 12 m cells read as
				# tree clumps on the map instead of one flat jungle green.
				var tc2 := _hash2(floor(x / 12.0), floor(z / 12.0))
				if tc2 < 0.12:
					col = Color(0.08, 0.30, 0.08)
				elif tc2 > 0.92:
					col = Color(0.18, 0.48, 0.16)
			elif ZoneLogic.village_mask(jx, jz) > 0.5:
				# v0.3: village fields are mixed plots, not one olive rectangle
				# v0.3b: 15 m cells, dirt 0.15 (was 30 m, 0.35/0.52)
				# v0.5: match the generator (dirt 0.04, drygrass 0.18)
				var nv := _hash2(floor(x / 15.0), floor(z / 15.0))
				if nv < 0.04:
					col = Color(0.45, 0.32, 0.20)
				elif nv < 0.22:
					col = Color(0.55, 0.56, 0.28)
				else:
					col = Color(0.30, 0.45, 0.18)
				if n > 0.8:
					col = Color(0.30, 0.45, 0.18) # field trees/hedges
				# v0.6.0 Phase 5: village grove dots (20 m cells).
				if _hash2(floor(x / 20.0), floor(z / 20.0)) < 0.08:
					col = Color(0.12, 0.38, 0.14)
			elif slope > 0.35:
				# v0.9.0 Update 4 Part A: same feather as the terrain
				# control map (see generate_terrain.gd): jungle-edge
				# slopes stay green with a dirt speckle, and open
				# steep ground is dithered dirt/grass — never a solid
				# brown slab with a straight mask edge.
				if ZoneLogic.jungle_mask(jx, jz) > 0.2:
					col = Color(0.45, 0.32, 0.20) if _hash2(x, z) < 0.25 else Color(0.14, 0.40, 0.14)
				else:
					col = Color(0.45, 0.32, 0.20) if _hash2(x, z) < 0.6 else Color(0.30, 0.50, 0.20)
			else:
				col = Color(0.32, 0.52, 0.20)
				if n > 0.85:
					col = Color(0.45, 0.60, 0.25) # meadow light patch
				elif n < 0.08:
					col = Color(0.85, 0.75, 0.45) # wildflower patch
				# v0.6.0 Phase 5: scattered tree dots on open ground.
				if _hash2(floor(x / 24.0), floor(z / 24.0)) < 0.05:
					col = Color(0.12, 0.40, 0.14)
			# Hill shading: light from the north-west
			var shade := clampf(1.0 - (gx * 0.55 + gz * 0.85) * 0.55, 0.72, 1.18)
			if h >= 0.0:
				col = Color(col.r * v * shade, col.g * v * shade, col.b * v * shade)
			else:
				col = Color(col.r * v, col.g * v, col.b * v)
			img.set_pixel(i, j, col)
		if j % 256 == 0:
			print("MINIMAP: colour row ", j, "/", N)
	# Pass 3: roads + river + buildings (drawn on top, in pixel space)
	# px = (world + 4096) / 8
	# v0.3: road grid matches the terrain control map (NS every 300 m,
	# EW every 300 m) — the old 240 m grid did not match the streets.
	# v0.4: yellow centre line on every road (reads as a real road, not a
	# black wireframe) + buildings as ROOF-coloured rects (varied colours
	# + sizes by building type, same palette as props.gd roof caps).
	var road := Color(0.16, 0.16, 0.18)
	var road2 := Color(0.45, 0.44, 0.40) # dirt highway / paths
	var yellow := Color(0.95, 0.75, 0.05)
	var white := Color(0.85, 0.85, 0.82) # v0.6.0 Phase 5: street edge lines
	var roof_cols := [Color(0.72, 0.30, 0.20), Color(0.32, 0.35, 0.40),
		Color(0.48, 0.32, 0.20), Color(0.22, 0.38, 0.24),
		Color(0.62, 0.22, 0.18), Color(0.45, 0.45, 0.47)]
	# v0.6.0 Phase 5: streets now have white edge lines flanking the
	# yellow centre line (asphalt | white | asphalt | yellow |
	# asphalt | white) — they read as real streets, not black wires.
	# NOTE: base asphalt is painted for ALL roads FIRST, then the
	# markings in separate loops — the old code painted the yellow
	# centre inside the asphalt loop, and the next 8 m step's 3 px
	# asphalt band overwrote it (verified: the v0.4 map's streets
	# were 2 px of plain asphalt, the yellow never rendered).
	# v0.9.0 Update 3: mirrors streaming.gd — NS roads end at the last
	# EW road (z=2400) except x=0 (highway connector to z=2600); EW
	# roads end at the last NS road (x=±900). The old stubs (NS to
	# 2600, EW to ±1500) were dead-end cul-de-sacs.
	for gx2 in [-900, -600, -300, 0, 300, 600, 900]: # NS city roads
		var ns_end := 2601 if gx2 == 0 else 2401
		for gz2 in range(0, ns_end, 8):
			_paint(img, gx2, gz2, 1, road)
	for gz2 in [0, 300, 600, 900, 1200, 1500, 1800, 2100, 2400]: # EW city roads
		for gx2 in range(-900, 901, 8):
			_paint(img, gx2, gz2, 1, road)
	for gz2 in range(2600, 3901, 8): # highway to the coast
		_paint(img, 0, gz2, 1, road)
	# Markings (after ALL asphalt, so nothing overwrites them).
	for gx2 in [-900, -600, -300, 0, 300, 600, 900]: # NS centre + edges
		var ns_end2 := 2601 if gx2 == 0 else 2401
		for gz2 in range(0, ns_end2, 8):
			_paint(img, gx2, gz2, 0, yellow) # centre line
			_paint(img, gx2 - 8, gz2, 0, white) # edge lines
			_paint(img, gx2 + 8, gz2, 0, white)
	for gz2 in [0, 300, 600, 900, 1200, 1500, 1800, 2100, 2400]: # EW centre + edges
		for gx2 in range(-900, 901, 8):
			_paint(img, gx2, gz2, 0, yellow) # centre line
			_paint(img, gx2, gz2 - 8, 0, white) # edge lines
			_paint(img, gx2, gz2 + 8, 0, white)
	for gz2 in range(2600, 3901, 8): # highway centre + edges
		_paint(img, 0, gz2, 0, yellow)
		_paint(img, -8, gz2, 0, white)
		_paint(img, 8, gz2, 0, white)
	# River centre curve (blue, 7px wide with a lighter centre channel —
	# base first, channel after, same overwrite reason as the roads).
	for gz2 in range(-3900, 3901, 8):
		var cx := -1900.0 + 500.0 * sin(float(gz2) / 1400.0) + 250.0 * sin(float(gz2) / 520.0 + 1.7)
		for dx in range(-3, 4):
			_paint(img, int(cx) + dx * 8, gz2, 1, Color(0.10, 0.35, 0.60))
	for gz2 in range(-3900, 3901, 8):
		var cx2 := -1900.0 + 500.0 * sin(float(gz2) / 1400.0) + 250.0 * sin(float(gz2) / 520.0 + 1.7)
		for dx in range(-1, 2):
			_paint(img, int(cx2) + dx * 8, gz2, 0, Color(0.30, 0.55, 0.85))
	# v0.6.0 Phase 5: street trees as green dots — same deterministic
	# rule as props.gd _place_city_street_trees (13.5 m off the
	# centreline, every 150 m, hash < 0.5), so the map matches the 3D view.
	var tree_col := Color(0.10, 0.38, 0.12)
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		var tz := 75.0
		while tz <= 2325.0:
			if _hash2(sx, tz) < 0.5:
				for side in [-13.5, 13.5]:
					_paint(img, int(sx + side), int(tz), 0, tree_col)
			tz += 150.0
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		var tx := -825.0
		while tx <= 825.0:
			if _hash2(tx, sz) < 0.5:
				for side in [-13.5, 13.5]:
					_paint(img, int(tx), int(sz + side), 0, tree_col)
			tx += 150.0
	# v0.9.0 Update 2: palm street row (17.5 m off the centreline,
	# same gate as props.gd _place_city_street_trees).
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		var tz := 75.0
		while tz <= 2325.0:
			if _hash2(sx, tz) < 0.5:
				for side in [-13.5, 13.5]:
					if _hash2((sx + side) * 1.7, tz * 1.3) < 0.35:
						var poff: float = -17.5 if side < 0.0 else 17.5
						_paint(img, int(sx + poff), int(tz), 0, tree_col)
			tz += 150.0
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		var tx := -825.0
		while tx <= 825.0:
			if _hash2(tx, sz) < 0.5:
				for side in [-13.5, 13.5]:
					if _hash2(tx * 1.3, (sz + side) * 1.7) < 0.35:
						var poff2: float = -17.5 if side < 0.0 else 17.5
						_paint(img, int(tx), int(sz + poff2), 0, tree_col)
			tx += 150.0
	# v0.6.0 Phase 5: landmarks — windmill, Aztec temple, river bridge.
	_paint(img, -2600, 2200, 2, Color(0.95, 0.95, 0.95)) # windmill
	_paint(img, 2500, 1500, 3, Color(0.80, 0.78, 0.70)) # temple
	var bcx := -1900.0 + 500.0 * sin(1240.0 / 1400.0) + 250.0 * sin(1240.0 / 520.0 + 1.7)
	for dx in range(-5, 6): # bridge deck across the river at z=1240
		_paint(img, int(bcx) + dx * 8, 1240, 0, Color(0.55, 0.40, 0.25))
	# Buildings: roof-coloured rects at the real prop spots.
	# Each entry: [pos, radius_px] — apartments/skyline bigger.
	var spots: Array = []
	for p in [Vector2(-800, 700), Vector2(-400, 700), Vector2(400, 700), Vector2(800, 700), Vector2(-800, 1700), Vector2(800, 1700)]:
		spots.append([p, 3])
	for k in 6:
		spots.append([Vector2(-360.0 + float(k) * 144.0, 900.0), 2])
	for p in [Vector2(-600, 1800), Vector2(700, 1900)]:
		spots.append([p, 3])
	for p in [Vector2(-1000, 250), Vector2(0, 150), Vector2(1000, 250)]:
		spots.append([p, 4])
	for p in [Vector2(2400, 200), Vector2(2700, 600), Vector2(3000, 1000), Vector2(2500, 1400), Vector2(2900, 1800), Vector2(3300, 400), Vector2(3400, 1200), Vector2(2600, -200), Vector2(3100, 2100), Vector2(3500, 1800), Vector2(2300, 900), Vector2(3200, -500)]:
		spots.append([p, 2])
	for p in [Vector2(2450, 500), Vector2(2750, 900), Vector2(3050, 1500), Vector2(3350, 800), Vector2(2550, 1900), Vector2(3150, 300), Vector2(3450, 1600), Vector2(2800, 2200)]:
		spots.append([p, 2])
	# v0.3: street-front buildings north of spawn + cross-street + extra apartments
	for p in [Vector2(-34, 300), Vector2(34, 300), Vector2(-34, 60), Vector2(34, 60), Vector2(-34, -180), Vector2(34, -180), Vector2(-34, -420), Vector2(34, -420), Vector2(-180, 966), Vector2(180, 966), Vector2(-180, 1134), Vector2(180, 1134)]:
		spots.append([p, 2])
	for p in [Vector2(-400, 300), Vector2(400, 300), Vector2(-800, 300), Vector2(800, 300), Vector2(-400, 1500), Vector2(400, 1500), Vector2(-800, 1500), Vector2(800, 1500)]:
		spots.append([p, 3])
	for s in spots:
		var p: Vector2 = s[0]
		var rc: Color = roof_cols[int(absf(p.x * 13.7 + p.y * 7.3)) % roof_cols.size()]
		_paint(img, int(p.x), int(p.y), int(s[1]), rc)
	# v0.5: procedural city-block houses — SAME deterministic grid as
	# props.gd _place_city_blocks (30 m step, hash jitter, 15% yards).
	# Without these the minimap would show empty blocks while the 3D
	# view shows a dense town.
	# v0.7.0 W1: 30 m grid (was 42), yards 15% (was 30%), and the
	# real-GLB-house cells (_city_glb_at, same rule as props.gd —
	# inner core 65% / outer core 25%) paint as 2 px warm-brown dots
	# so the real houses read on the map.
	var bgx := -900.0
	while bgx <= 900.0:
		var bgz := 0.0
		while bgz <= 2400.0:
			var bjx := bgx + (_hash2(bgx, bgz) - 0.5) * 14.0
			var bjz := bgz + (_hash2(bgz, bgx) - 0.5) * 14.0
			if _city_glb_at(bjx, bjz):
				_paint(img, int(bjx), int(bjz), 2, Color(0.55, 0.30, 0.15))
			elif _block_house_at(bjx, bjz):
				# v0.9.0 Update 2: roof colour is coherent per 300 m
				# block now (same rule as props.gd _block_roof_col).
				var rc2: Color = _block_roof_col(bjx, bjz)
				_paint(img, int(bjx), int(bjz), 1, rc2)
			bgz += 30.0
		bgx += 30.0
	# v0.5: jungle dirt path + jungle village roofs (same polyline/spots
	# as props.gd _place_jungle_village)
	# v0.9.0 Update 2: path extended (-2050,-950) -> (-1500,-600) ->
	# (-900,-150) -> (-900,0), same extension as props.gd
	# _place_v090_roads — the jungle path now joins the city grid.
	# v0.9.0 Update 3 Worker 2: first two points moved east (path
	# rerouted off the river edge — see props.gd _place_jungle_village).
	var jpath := [Vector2(-2540, -1650), Vector2(-2470, -1450), Vector2(-2350, -1250), Vector2(-2200, -1080), Vector2(-2050, -950), Vector2(-1500, -600), Vector2(-900, -150), Vector2(-900, 0)]
	for pi in jpath.size() - 1:
		var a: Vector2 = jpath[pi]
		var b: Vector2 = jpath[pi + 1]
		var steps := int(a.distance_to(b) / 8.0)
		for k in steps + 1:
			var p: Vector2 = a.lerp(b, float(k) / float(maxi(steps, 1)))
			_paint(img, int(p.x), int(p.y), 0, Color(0.45, 0.32, 0.20))
	# v0.9.0 Update 2: dirt-road connectors (same polylines as
	# props.gd _place_v090_roads) — city grid to the river bridge
	# (both banks), and city grid to the village approach.
	var dirt_roads := [
		[Vector2(-900, 1200), Vector2(-1200, 1200), Vector2(-1500, 1200), Vector2(-1650, 1200)],
		[Vector2(-1780, 1200), Vector2(-1950, 1200), Vector2(-2100, 1200)],
		[Vector2(900, 1200), Vector2(1500, 1190), Vector2(2200, 1180), Vector2(2750, 1170)],
	]
	for road_pts in dirt_roads:
		for pi2 in road_pts.size() - 1:
			var a2: Vector2 = road_pts[pi2]
			var b2: Vector2 = road_pts[pi2 + 1]
			var steps2 := int(a2.distance_to(b2) / 8.0)
			for k2 in steps2 + 1:
				var p2: Vector2 = a2.lerp(b2, float(k2) / float(maxi(steps2, 1)))
				_paint(img, int(p2.x), int(p2.y), 0, Color(0.45, 0.32, 0.20))
	for p in [Vector2(-2430, -1330), Vector2(-2280, -1180), Vector2(-2520, -1480), Vector2(-2380, -1220), Vector2(-2320, -1290), Vector2(-2460, -1410), Vector2(-2400, -1260), Vector2(-2340, -1190)]:
		var rc3: Color = roof_cols[int(absf(p.x * 13.7 + p.y * 7.3)) % roof_cols.size()]
		_paint(img, int(p.x), int(p.y), 1, rc3)
	# Lighthouse gold dot, well + market
	_paint(img, -1750, 2950, 3, Color(0.95, 0.75, 0.2))
	_paint(img, 2900, 1200, 2, Color(0.12, 0.12, 0.14))
	img.save_png("res://terrain/map_topdown.png")
	print("MINIMAP: saved res://terrain/map_topdown.png")
	get_tree().quit()

# v0.9.0 Update 2: mirror of props.gd _block_roof_col — one roof
# palette (main + accent, 75/25) per 300 m city block, so the map
# shows the same district colours as the 3D aerial view. Keep the
# rule in sync with props.gd or the map will lie.
func _block_roof_col(x: float, z: float) -> Color:
	var roof_cols := [Color(0.72, 0.30, 0.20), Color(0.32, 0.35, 0.40),
		Color(0.48, 0.32, 0.20), Color(0.22, 0.38, 0.24),
		Color(0.62, 0.22, 0.18), Color(0.45, 0.45, 0.47)]
	var bi := int(floor((x + 900.0) / 300.0))
	var bj := int(floor(z / 300.0))
	var main_i := int(_hash2(float(bi) * 3.1, float(bj) * 7.7) * float(roof_cols.size())) % roof_cols.size()
	var acc_i := (main_i + 1 + int(_hash2(float(bi) * 5.3, float(bj) * 2.9) * 5.0)) % roof_cols.size()
	if _hash2(x * 1.3, z * 1.7) < 0.75:
		return roof_cols[main_i]
	return roof_cols[acc_i]

# v0.5: mirror of props.gd _block_house_at (same grid rule, same hash)
# v0.6.0 Phase 2: 30 m grid, yards 15% (was 42 m / 30%).
func _block_house_at(x: float, z: float) -> bool:
	if ZoneLogic.city_mask(x, z) < 0.55:
		return false
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		if absf(x - sx) < 20.0:
			return false
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		if absf(z - sz) < 20.0:
			return false
	if absf(x) < 50.0 and z > 0.0 and z < 1800.0:
		return false
	if absf(x) < 100.0 and absf(z - 1200.0) < 150.0:
		return false
	if _hash2(x, z) < 0.15:
		return false
	return true

# v0.7.0 W1: mirror of props.gd _city_glb_at — a house cell that is
# a REAL GLB house in the 3D view. Tiered: inner core 65%, outer core
# 25% (was flat 12%). Keep the thresholds in sync with props.gd.
func _city_glb_at(x: float, z: float) -> bool:
	if absf(x) > 630.0 or z < 210.0 or z > 2100.0:
		return false
	if not _block_house_at(x, z):
		return false
	var inner := absf(x) <= 300.0 and z >= 600.0 and z <= 1800.0
	var th := 0.65 if inner else 0.25
	return _hash2(x * 7.0, z * 7.0) < th

func _paint(img: Image, wx: int, wz: int, r: int, col: Color) -> void:
	var px := int((float(wx) + HALF) / STEP)
	var py := int((float(wz) + HALF) / STEP)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var x := px + dx
			var y := py + dy
			if x >= 0 and y >= 0 and x < N and y < N:
				img.set_pixel(x, y, col)
