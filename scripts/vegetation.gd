# RAKIB OPEN WORLD — placeholder vegetation (merged ArrayMesh, proven pattern)
# One merged mesh per chunk: low-poly trees, boulders, grass tufts, bushes.
# Deterministic per chunk (seeded) so rebuilds look identical.
# Real GLB trees (pine/palm) are placed by props.gd via MultiMesh on top.
class_name VegetationBuilder
extends RefCounted

class MeshBuilder:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	func add_tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var base := verts.size()
		var n := (b - a).cross(c - a).normalized()
		verts.append_array([a, b, c])
		normals.append_array([n, n, n])
		colors.append_array([col, col, col])
		# v0.5: planar world-XZ UVs (1 unit = 0.1 UV = texture tile every
		# 10 m) so road/park/path meshes can carry REAL albedo textures
		# instead of flat colours. Vertical faces get stretched UVs, but
		# those meshes use vertex-colour materials (UVs ignored there).
		uvs.append_array([Vector2(a.x, a.z) * 0.1, Vector2(b.x, b.z) * 0.1, Vector2(c.x, c.z) * 0.1])
		# v0.4 REALISM FIX — the winding bug: Godot 4 front faces are
		# CLOCKWISE as seen from the front (opposite to the OpenGL CCW
		# assumption this file was written with). The old [base, +1, +2]
		# order put every face's front on the OPPOSITE side from its
		# stored normal, so roads/dashes/walkways/roofs/flowers/cones
		# rendered inside-out (dark or invisible). Probe-verified in
		# tests/probe_quads.gd (v0.4b): red add_quad invisible from
		# above, add_box top face BLACK, add_tri bowtie showed only the
		# down-normal half. Flipping to [base, +2, +1] fixes all of them.
		indices.append_array([base, base + 2, base + 1])

	func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
		# Winding: callers pass corners clockwise viewed from the
		# OUTSIDE (Godot front-face convention). add_tri flips the
		# order internally, so the emitted (a,b,c)+(a,c,d) match.
		add_tri(a, c, b, col)
		add_tri(a, d, c, col)

	func add_box(center: Vector3, size: Vector3, col: Color, rot_y: float = 0.0) -> void:
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		var hz := size.z * 0.5
		var c := cos(rot_y)
		var s := sin(rot_y)
		var pts: Array[Vector3] = []
		for p in [Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz),
				Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)]:
			pts.append(center + Vector3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c))
		# top, bottom, 4 sides
		add_quad(pts[4], pts[5], pts[6], pts[7], col)
		add_quad(pts[3], pts[2], pts[1], pts[0], col)
		add_quad(pts[0], pts[1], pts[5], pts[4], col)
		add_quad(pts[1], pts[2], pts[6], pts[5], col)
		add_quad(pts[2], pts[3], pts[7], pts[6], col)
		add_quad(pts[3], pts[0], pts[4], pts[7], col)

	func add_cone(center: Vector3, radius: float, height: float, col: Color, segments: int = 6, rot_y: float = 0.0) -> void:
		var top := center + Vector3(0, height * 0.5, 0)
		var base_y := center.y - height * 0.5
		var prev := Vector3.ZERO
		for i in segments + 1:
			var a := rot_y + TAU * float(i % segments) / float(segments)
			var p := Vector3(center.x + cos(a) * radius, base_y, center.z + sin(a) * radius)
			if i > 0:
				add_tri(top, p, prev, col)
			prev = p

	# v0.9.0 Update 3 Worker 2: GABLE roof (triangular prism) — the
	# old 4-seg pyramid cone read as a flat coloured diamond from
	# above, so the town aerial looked like flat slabs. Two sloped
	# quads (sun side full colour, shade side darkened so the ridge
	# reads) + triangular gable ends in the wall colour. Ridge runs
	# along the LONGER footprint axis. Corner order follows add_box's
	# proven side faces (clockwise viewed from outside; add_tri's
	# index flip makes the stored normal the front face).
	func add_gable_roof(base_center: Vector3, w: float, d: float, h: float, col: Color, wall_col: Color, rot_y: float = 0.0) -> void:
		var ww := w
		var dd := d
		var r := rot_y
		if dd > ww:
			var tmp := ww
			ww = dd
			dd = tmp
			r += PI * 0.5
		var c := cos(r)
		var s := sin(r)
		var rot := func(p: Vector3) -> Vector3:
			return base_center + Vector3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c)
		var hx := ww * 0.5 + 0.6 # small eave overhang past the walls
		var hz := dd * 0.5 + 0.6
		var dark := Color(col.r * 0.78, col.g * 0.78, col.b * 0.78)
		# South slope (+Z side, sun side): eave edge -> ridge.
		add_quad(rot.call(Vector3(hx, 0, hz)), rot.call(Vector3(-hx, 0, hz)),
			rot.call(Vector3(-hx, h, 0)), rot.call(Vector3(hx, h, 0)), col)
		# North slope (-Z side, shade side): eave edge -> ridge.
		add_quad(rot.call(Vector3(-hx, 0, -hz)), rot.call(Vector3(hx, 0, -hz)),
			rot.call(Vector3(hx, h, 0)), rot.call(Vector3(-hx, h, 0)), dark)
		# Gable ends (triangles, wall colour): +X end normal +X,
		# -X end normal -X (winding chosen so add_tri's computed
		# normal points outward).
		add_tri(rot.call(Vector3(hx, 0, -hz)), rot.call(Vector3(hx, h, 0)),
			rot.call(Vector3(hx, 0, hz)), wall_col)
		add_tri(rot.call(Vector3(-hx, 0, hz)), rot.call(Vector3(-hx, h, 0)),
			rot.call(Vector3(-hx, 0, -hz)), wall_col)

	func add_boulder(center: Vector3, r: float, col: Color, rng: RandomNumberGenerator) -> void:
		var top := center + Vector3(0, r * 0.7, 0)
		var bot := center + Vector3(0, -r * 0.5, 0)
		var ring: Array[Vector3] = []
		for i in 5:
			var a := TAU * float(i) / 5.0 + rng.randf() * 0.6
			ring.append(center + Vector3(cos(a) * r, (rng.randf() - 0.5) * r * 0.4, sin(a) * r))
		for i in 5:
			add_tri(top, ring[(i + 1) % 5], ring[i], col)
			add_tri(bot, ring[i], ring[(i + 1) % 5], col)

	# v0.4 REALISM: thin vertical blade triangles (double-sided) instead
	# of the old fat diamond — the old tuft read as a flat dark-green
	# triangle / cone from the side. 3 blades at 60 deg, varied heights
	# and leans, so a tuft reads as grass, not a cone. Cost: 6 tris/tuft.
	func add_grass_tuft(center: Vector3, size: float, col: Color, rng: RandomNumberGenerator) -> void:
		var rot := rng.randf() * PI
		for k in 3:
			var a := rot + float(k) * PI / 3.0
			# v0.5b: was size*(1.1..1.8) — up to 1.8 m blades that read
			# as green spikes, not grass (meadow_flowers.png). Now
			# 0.25-0.9 m, a lawn, not a pin field.
			var h := size * (0.5 + rng.randf() * 0.4)
			var w := size * 0.14
			var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)) * h * 0.4
			var dx := Vector3(cos(a) * w, 0, sin(a) * w)
			var p1 := center - dx
			var p2 := center + dx
			var tip := center + lean + Vector3(0, h, 0)
			add_tri(p1, p2, tip, col)
			add_tri(p2, p1, tip, col) # double-sided

	# v0.5 REALISM: real petal heads, not flat boxes. Six petals, each a
	# small triangle tilted up ~30 deg and fanning out from the centre
	# (added twice, opposite winding, so the petal is double-sided),
	# plus a yellow centre and two leaves on the stem. A close-up now
	# reads as a daisy, not a toy box on a stick. Correct winding is
	# kept: every petal triangle goes through add_tri (the v0.4 fix).
	func add_flower(center: Vector3, size: float, petal: Color, rng: RandomNumberGenerator) -> void:
		# v0.5b: the v0.5 flower was a tall bright-green pole (0.7 m
		# stem, 0.06 thick) with a tiny head — it read as a stick, not
		# a flower (meadow_flowers.png). Now: shorter, thinner, darker
		# stem and a much bigger head so the petals read at 1-2 m.
		var stem_h := size * 0.45
		add_box(center + Vector3(0, stem_h * 0.5, 0), Vector3(0.04, stem_h, 0.04), Color(0.14, 0.38, 0.14))
		# two small leaves halfway up the stem
		var la := rng.randf() * TAU
		var ldir := Vector3(cos(la), 0, sin(la))
		var lperp := Vector3(-ldir.z, 0, ldir.x)
		var lbase := center + Vector3(0, stem_h * 0.45, 0)
		add_tri(lbase - lperp * 0.10, lbase + lperp * 0.10, lbase + ldir * 0.30 + Vector3(0, 0.12, 0), Color(0.25, 0.5, 0.2))
		add_tri(lbase + lperp * 0.10, lbase - lperp * 0.10, lbase + ldir * 0.30 + Vector3(0, 0.12, 0), Color(0.25, 0.5, 0.2))
		var head_y := stem_h + 0.05
		var head_r := size * 0.28
		var c0 := center + Vector3(0, head_y, 0)
		var shade := 0.9 + rng.randf() * 0.2
		var pcol := Color(minf(petal.r * shade, 1.0), minf(petal.g * shade, 1.0), minf(petal.b * shade, 1.0))
		for k in 6:
			var a := TAU * float(k) / 6.0 + rng.randf() * 0.4
			var dir := Vector3(cos(a), 0, sin(a))
			var perp := Vector3(-dir.z, 0, dir.x)
			var inner1 := c0 + perp * 0.035
			var inner2 := c0 - perp * 0.035
			var tip := c0 + dir * head_r + Vector3(0, 0.055, 0)
			add_tri(inner1, inner2, tip, pcol)
			add_tri(inner1, tip, inner2, pcol)
		# yellow centre disc (small box, reads as the flower heart)
		add_box(c0 + Vector3(0, 0.02, 0), Vector3(0.07, 0.05, 0.07), Color(0.95, 0.85, 0.25))

	func build() -> ArrayMesh:
		if verts.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

static func _shade(base: Color, rng: RandomNumberGenerator, amount: float = 0.15) -> Color:
	var f := 1.0 + (rng.randf() * 2.0 - 1.0) * amount
	return Color(base.r * f, base.g * f, base.b * f)

# v0.9.0 Update 2: LOW-FREQUENCY patch hash (~50 m patches). The
# per-sample random colours in build_chunk have no large-scale
# structure, so the meadow reads as one flat green from 20-400 m.
# Sampling the sin-hash at 0.02 scale correlates neighbouring
# samples into dry / dark / mid-green PATCHES 50-100 m across.
static func _patch_hash(x: float, z: float) -> float:
	var v := sin(x * 0.021 + z * 0.017) * 43758.5453
	return v - floor(v)

# v0.6.0 Phase 2: viewpoints where REAL GLB flowers (props.gd
# _place_v060_meadow) replace the procedural star-flowers. The
# procedural flowers read as giant stars on thick poles in the
# meadow close-up (v060_meadow.png) — they are suppressed within
# these radii so the GLB flowers own the frame.
static func _near_viewpoint(x: float, z: float) -> bool:
	for vp in [[-1800.0, 1800.0, 150.0], [2920.0, 1150.0, 180.0], [-2350.0, -1250.0, 180.0], [0.0, 1050.0, 120.0], [-1800.0, 2800.0, 120.0]]:
		if Vector2(x - vp[0], z - vp[1]).length() < vp[2]:
			return true
	return false

# v0.7.0 W1: roadside verge — true when (x,z) sits in the
# [dmin, dmax) band beside a city street centreline, or beside the
# coast highway (x=0, z 2400..3900). Grass grows in the verge so
# streets read as grass-edged, not bare slabs.
static func _near_street_band(x: float, z: float, dmin: float, dmax: float) -> bool:
	if z > 2400.0 and z < 3900.0 and absf(x) > dmin and absf(x) < dmax:
		return true # coast highway verge
	var d := 1e9
	for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
		d = minf(d, absf(x - sx))
	for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
		d = minf(d, absf(z - sz))
	return d > dmin and d < dmax

# v0.4 clustered flower patches. Each patch is a dense 5x5 grid at 1.8 m
# spacing (~9x9 m) with jitter — ~25 big flowers per patch, unmistakable
# at 2-5 m and visible as colour from 20 m. One patch is guaranteed at
# the meadow close-up spot (-1790,1790); the rest are seeded per chunk
# in open meadow / village fields (never in city streets, jungle deep,
# mountains or water). Patch count scales with density_scale.
static func _add_flower_clusters(mb: MeshBuilder, x0: float, z0: float, terrain: Terrain3DData, density_scale: float, rng: RandomNumberGenerator) -> void:
	var centres: Array[Vector2] = []
	# v0.6.0 Phase 2: the guaranteed "garden" patches at the meadow
	# close-up spot (-1790,1790) are DELETED — those star-flowers ARE
	# the things dominating the meadow foreground in v060_meadow.png.
	# Real GLB flowers now fill that frame (props.gd _place_v060_meadow).
	var n_cl := int(6.0 * density_scale)
	for k in n_cl:
		var cx := x0 + rng.randf() * 1000.0
		var cz := z0 + rng.randf() * 1000.0
		if _near_viewpoint(cx, cz):
			continue # a GLB flower cluster owns this viewpoint
		var h := terrain.get_height(Vector3(cx, 0, cz))
		if is_nan(h) or h < 1.0 or h > 380.0:
			continue
		var j := ZoneLogic.jungle_mask(cx, cz)
		var v := ZoneLogic.village_mask(cx, cz)
		var m := ZoneLogic.mountain_mask(cx, cz)
		var c := ZoneLogic.city_mask(cx, cz)
		var co := ZoneLogic.coast_mask(cx, cz)
		var open_field := 1.0 - maxf(maxf(maxf(j, v), m), maxf(c, co))
		if open_field < 0.5 and v < 0.5:
			continue
		centres.append(Vector2(cx, cz))
	# v0.5c: petal colours darkened ~15% — the sun (1.25) + ambient
	# (1.15) multiply albedo ~2.3x, so the v0.5 petals (R 0.95) all
	# clipped to white and every flower read as a daisy.
	var petal_cols := [Color(0.85, 0.35, 0.55), Color(0.85, 0.70, 0.15), Color(0.88, 0.88, 0.82), Color(0.62, 0.32, 0.82)]
	for cen in centres:
		for gy in 5:
			for gx in 5:
				var fx := cen.x + (float(gx) - 2.0) * 1.8 + rng.randf_range(-0.6, 0.6)
				var fz := cen.y + (float(gy) - 2.0) * 1.8 + rng.randf_range(-0.6, 0.6)
				var fh := terrain.get_height(Vector3(fx, 0, fz))
				if is_nan(fh) or fh < 1.0 or fh > 380.0:
					continue
				var fcol: Color = petal_cols[rng.randi() % 4]
				# v0.4c: 1.1-1.5 m flowers were giant tables up close.
				# 0.75-1.0 m tall, ~0.3 m heads — a real wildflower.
				mb.add_flower(Vector3(fx, fh, fz), 0.75 + rng.randf() * 0.25, fcol, rng)
				# a grass tuft under each flower so the patch reads as a
				# meadow clump, not flowers floating on bare ground
				mb.add_grass_tuft(Vector3(fx + 0.4, fh, fz + 0.3), 0.7, Color(0.30, 0.45, 0.18), rng)

# Build one chunk's vegetation. chunk origin = (cx*1000-4000, cz*1000-4000).
# terrain: Terrain3DData (get_height). density_scale: 1.0 High, 0.6 Med, 0.35 Low.
static func build_chunk(cx: int, cz: int, terrain: Terrain3DData, density_scale: float) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cx * 73856093) ^ int(cz * 19349663) ^ 1337
	var mb := MeshBuilder.new()
	var x0 := float(cx * 1000 - 4000)
	var z0 := float(cz * 1000 - 4000)
	var tree_col := Color(0.12, 0.38, 0.12) # kept: shade reference for bushes
	var grass_col := Color(0.35, 0.55, 0.22)
	var rock_col := Color(0.45, 0.43, 0.4)
	var bush_col := Color(0.16, 0.42, 0.16)
	# Sample points on a jittered grid (step 20m -> 50x50 = 2500 samples/chunk)
	var step := 20.0
	var xi := 0
	while xi < 50:
		var zi := 0
		while zi < 50:
			var x := x0 + xi * step + rng.randf() * step
			var z := z0 + zi * step + rng.randf() * step
			var h := terrain.get_height(Vector3(x, 0, z))
			if is_nan(h):
				zi += 1
				continue
			var j := ZoneLogic.jungle_mask(x, z)
			var v := ZoneLogic.village_mask(x, z)
			var m := ZoneLogic.mountain_mask(x, z)
			var c := ZoneLogic.city_mask(x, z)
			var co := ZoneLogic.coast_mask(x, z)
			var me := ZoneLogic.meadow_mask(x, z) # v0.9.0 Update 2
			var r := rng.randf()
			# v0.4 REALISM: NO cone trees. The old trunk-box + 2-cone
			# "trees" are exactly the tiny spikes the user called
			# unrealistic — real GLB trees (pine/birch/oak/cypress/
			# sakura/maple) are placed by props.gd MultiMeshes instead.
			# Chunk samples that would have been cones now fall through
			# to bushes / rocks / grass below, so the ground stays lush.
			# bushes (land, h 0.5-380 only — never in water or snow)
			# v0.7.0 W1: jungle undergrowth denser (bush_p 0.10 -> 0.18
			# where jungle_mask is high) — the jungle floor was bare.
			var bush_p := 0.10 + j * 0.08
			if h > 0.5 and h < 380.0 and r < bush_p * density_scale:
				mb.add_boulder(Vector3(x, h + 0.4, z), 0.7 + rng.randf() * 0.6, _shade(bush_col, rng), rng)
				zi += 1
				continue
			# rocks (any zone, more on mountains)
			var rock_p := 0.02 + m * 0.10 + (0.03 if h < 0.5 else 0.0)
			if r < rock_p * density_scale + 0.02:
				mb.add_boulder(Vector3(x, h + 0.2, z), 0.5 + rng.randf() * 1.4, _shade(rock_col, rng, 0.1), rng)
				zi += 1
				continue
			# grass tufts (not under water, not snow).
			# v0.2: much denser — open fields get a meadow boost so the big
			# field west of the city reads as lush green, not bare ground.
			# v0.4: city block interiors get tufts too (never on a street):
			# the v0.3 city ground beside the road was flat bright green
			# because tufts were excluded wherever city_mask > 0.4.
			var on_street := false
			if c > 0.4:
				for sx in [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]:
					if absf(x - sx) < 14.0:
						on_street = true
				for sz in [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]:
					if absf(z - sz) < 14.0:
						on_street = true
			# v0.7.0 W1: ROADSIDE GRASS — the 14-24 m verge on BOTH
			# sides of every city street + the coast highway gets a
			# dense grass strip, so roads are grass-edged.
			var roadside := false
			if c > 0.4 and not on_street:
				roadside = _near_street_band(x, z, 14.0, 24.0)
			if h > 1.0 and h < 380.0 and (c < 0.4 or not on_street):
				var open_field := 1.0 - maxf(maxf(maxf(j, v), m), co)
				# v0.9.0 Update 2 MEADOW PATCHES: the meadow ground
				# read as one flat saturated green because every tuft
				# was a random pick from the same 3 greens — no
				# large-scale structure. The low-frequency patch hash
				# now paints the meadow in dry-straw, dark-green and
				# mid-green PATCHES, so the ground has 50-100 m colour
				# structure from 20-400 m. (The terrain grass texture
				# itself is already the AmbientCG Grass005 photo set —
				# uniform at distance — so the patchiness has to come
				# from the vegetation; see phase notes.)
				var gcol: Color = grass_col
				var gv := rng.randf()
				if me > 0.4:
					var patch := _patch_hash(x, z)
					if patch < 0.30:
						gcol = Color(0.42, 0.44, 0.18) # dry straw
					elif patch < 0.55:
						gcol = Color(0.16, 0.34, 0.12) # deep dark green
					elif gv < 0.5:
						gcol = Color(0.25, 0.48, 0.18)
					else:
						gcol = Color(0.34, 0.48, 0.16)
				elif gv < 0.25:
					gcol = Color(0.34, 0.48, 0.16) # v0.5c: 0.45/0.62 clipped to lime
				elif gv < 0.5:
					gcol = Color(0.25, 0.48, 0.18)
				elif gv < 0.65:
					gcol = Color(0.30, 0.45, 0.20) # v0.5c: 0.38/0.58 clipped to lime
				# v0.9.0 Update 2: meadow grass denser (open_field
				# 0.65 -> 0.90 on High) + more second-tuft clumps, so
				# the meadow reads as lush, not sparse spikes on bare
				# green. Meadow tufts are bigger too (0.8-1.5 m, was
				# 0.6-1.1) so clumps read at 20 m.
				var grass_p := (j * 0.9 + v * 0.6 + 0.35 + open_field * 0.30 + me * 0.25) * density_scale
				if roadside:
					grass_p = maxf(grass_p, 0.75 * density_scale)
				var tuft_size := 0.6 + rng.randf() * 0.5
				if me > 0.4:
					tuft_size = 0.8 + rng.randf() * 0.7
				if r < grass_p:
					mb.add_grass_tuft(Vector3(x, h, z), tuft_size, _shade(gcol, rng, 0.25), rng)
				elif r < grass_p + (0.30 + j * 0.15 + me * 0.25) * density_scale:
					# second tuft nearby — dense meadow clumps
					# (v0.7.0 W1: jungle gets more second tufts)
					mb.add_grass_tuft(Vector3(x + rng.randf_range(-3.0, 3.0), h, z + rng.randf_range(-3.0, 3.0)), 0.5 + rng.randf() * 0.4, _shade(gcol, rng, 0.25), rng)
				# wildflowers in meadows / village fields (pink, yellow, white)
				# v0.3: real flowers (stem + head), probability 0.07 -> 0.12
				# v0.3c: the 0.55 m flowers existed (~100/chunk, probe-verified)
				# but were too small/sparse to SEE — bigger (0.95-1.2 m) and
				# more common (0.20) so they read at 10-20 m.
				# v0.4: sparse singles stay (0.10) — the VISIBLE flowers are
				# the clustered patches added by _add_flower_clusters below.
				# v0.6.0 Phase 2: singles 0.10 -> 0.06 and NONE near any
				# viewpoint — the procedural star-flowers dominated the
				# meadow foreground; real GLB flowers own those frames now.
				var fr := rng.randf()
				if fr < 0.06 * density_scale and not _near_viewpoint(x, z):
					# v0.5c: same darkened palette as the clusters — the
					# bright v0.5 colours clipped to white under the sun.
					var fcol: Color = [Color(0.85, 0.35, 0.55), Color(0.85, 0.70, 0.15), Color(0.88, 0.88, 0.82), Color(0.62, 0.32, 0.82)][rng.randi() % 4]
					# v0.4c: singles were 1.0-1.4 m (table-sized heads).
					mb.add_flower(Vector3(x, h, z), 0.8 + rng.randf() * 0.25, fcol, rng)
			zi += 1
		xi += 1
	# v0.4: CLUSTERED flower patches — the v0.3 flowers existed in the
	# mesh (~100/chunk on a 20 m grid, ~1 per 45 m) but were invisible:
	# 0 pink/purple pixels in the close-up. A meadow needs dense patches.
	# One guaranteed "garden" patch sits at the meadow close-up spot
	# (-1790,1790) so the meadow_flowers shot can actually show flowers,
	# plus seeded random clusters in open meadow / village fields.
	_add_flower_clusters(mb, x0, z0, terrain, density_scale, rng)
	var mesh := mb.build()
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
