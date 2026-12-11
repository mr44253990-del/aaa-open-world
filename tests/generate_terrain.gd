# RAKIB OPEN WORLD — terrain generator (BUILD-TIME ONLY, run once)
# Run: xvfb-run godot --path . --rendering-driver opengl3 res://tests/generate_terrain.tscn
# Builds: 4096x4096 height (RH, raw metres) + control (RGBA8) maps ->
# Terrain3D import at (-4096,-4096), 4x4 regions of 1024 verts @ 2m spacing
# = 8192m terrain, world playable area 8000x8000m ("8K map", NOT 8000km).
# Also writes: terrain/assets.tres, terrain/material.tres, terrain/textures/*.png,
# terrain/map_topdown.png (minimap), terrain/height_stats.txt
# Prints sampled heights and FAILS loudly if they do not match expectations.
extends Node

const WORLD_HALF := 4096.0
const SIZE := 4096 # pixels per side (vertices per side = 4096, 4 regions x 1024)
const SPACING := 2.0
const DATA_DIR := "res://terrain"

# v1.0.0 Update 3 Worker 1 — CLIMBABLE SNOW MOUNTAIN.
# The old south face was a 65-75% escarpment (mask ramp 0->1 over
# z -1600..-2400 with 600 m of ridged height) plus knife-edge ridge
# cusps (620 m clamp spikes, 40-80 deg faces at 25 m scale). No
# trail can climb that at a sane grade, and the near-vertical faces
# are the pale striped cliff wall in the peak shots. Fix, in order:
#  (a) height_at() stretches the face ramp 1.5x inside the trail
#      band (face ~35% instead of ~65%), feathered at the x edges;
#  (b) _carve_trail() smooths a 200 m band around the trail (box
#      blur of the heights, shifted so the blurred field meets the
#      trail profile at the centreline) and benches the trail
#      itself (5 m full width, feather to 25 m) to a smooth
#      monotonic profile (grade 2-15%, avg ~8%);
#  (c) rock/snow textures lose the banding that reads as stripes
#      on steep faces (see _ground_texture).
# Trail: trailhead (500,-1450) -> 7 switchback legs -> summit
# (500,-3400), ~7.8 km. Viewpoint pads at the two west turns.
const TRAIL_WAYPOINTS: Array[Vector3] = [
	Vector3(500, 0, -1450), # trailhead
	Vector3(-600, 0, -1850), # leg 1 west
	Vector3(600, 0, -2050), # leg 2 east
	Vector3(-600, 0, -2325), # leg 3 west (viewpoint)
	Vector3(-900, 0, -2550), # leg 4 west, up the west flank
	Vector3(-200, 0, -2750), # leg 5 east, along the west ridge
	Vector3(-900, 0, -2950), # leg 6 west (viewpoint)
	Vector3(0, 0, -3200), # leg 7 east, along the ridge crest
	Vector3(500, 0, -3400), # summit
]
const TRAIL_VIEWPOINTS: Array[Vector3] = [
	Vector3(-600, 0, -2325),
	Vector3(-900, 0, -2950),
]
const TRAIL_SUMMIT := Vector3(500, 0, -3400)
const TRAIL_SUMMIT_H := 570.0
# Trail band for the ramp stretch (feathered in x).
const TRAIL_BAND_X0 := 1400.0
const TRAIL_BAND_X1 := 1800.0
const TRAIL_STRETCH := 1.5
# Blur bbox for the trail band (world coords).
const BLUR_X0 := -2000.0
const BLUR_X1 := 2000.0
const BLUR_Z0 := -3600.0
const BLUR_Z1 := -1200.0

var _trail_mask := PackedByteArray() # 1 = trail core (dirt), 2 = dither edge
var _trail_nd := PackedFloat32Array() # nearest-segment distance^2 per pixel (two-pass carve)
var _trail_ns := PackedFloat32Array() # nearest-segment arclength per pixel
var _blur := PackedFloat32Array()
var _blur_w := 0
var _blur_h := 0
var _trail_s := PackedFloat32Array() # arclength samples every 5 m
var _trail_prof := PackedFloat32Array() # profile height at each sample
var _trail_hb := PackedFloat32Array() # blurred height at each sample
var _trail_profw := PackedFloat32Array() # profile height at each waypoint
var _trail_samples: Array[Vector3] = [] # centreline every 10 m (for probes)
var _trail_cut_max := 0.0
var _trail_fill_max := 0.0
var _trail_cut_at := Vector3.ZERO
var _trail_fill_at := Vector3.ZERO
var _trail_cut_sum := 0.0
var _trail_fill_sum := 0.0
var _trail_cut_n := 0
var _trail_fill_n := 0

var _noise1: FastNoiseLite
var _noise2: FastNoiseLite
var _ridge: FastNoiseLite
var _ridge2: FastNoiseLite # v0.5: high-frequency ridge detail (125 m wavelength)
var _noise3: FastNoiseLite # v0.6.0 Phase 3: ~2.8 km peak variation

func _ready() -> void:
	print("GEN: starting terrain generation (4096x4096)...")
	var t0 := Time.get_ticks_msec()
	_noise1 = FastNoiseLite.new()
	_noise1.seed = 1337
	_noise1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise1.frequency = 0.0009
	_noise1.fractal_octaves = 4
	_noise2 = FastNoiseLite.new()
	_noise2.seed = 777
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise2.frequency = 0.004
	_noise2.fractal_octaves = 3
	_ridge = FastNoiseLite.new()
	_ridge.seed = 4242
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 0.0011
	_ridge.fractal_octaves = 5
	# v0.5: ridge detail so mountains are not smooth brown cones
	_ridge2 = FastNoiseLite.new()
	_ridge2.seed = 90210
	_ridge2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge2.frequency = 0.008
	_ridge2.fractal_octaves = 4
	# v0.6.0 Phase 3: very-low-frequency peak variation (~2.8 km
	# wavelength, ±50 m) so the mountain range is not a row of
	# identical cones, + landscape-scale ground patches (see
	# _texture_for, which samples _noise2 at 250 m wavelength).
	_noise3 = FastNoiseLite.new()
	_noise3.seed = 5150
	_noise3.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise3.frequency = 0.00035
	_noise3.fractal_octaves = 3

	# --- Pass 1: heights into a float array ---
	print("GEN: pass 1 heights...")
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)
	for j in SIZE:
		var z := -WORLD_HALF + float(j) * SPACING
		for i in SIZE:
			var x := -WORLD_HALF + float(i) * SPACING
			heights[j * SIZE + i] = height_at(x, z)
		if j % 512 == 0:
			print("GEN: heights row ", j, "/", SIZE, " (", (Time.get_ticks_msec() - t0) / 1000, "s)")
	print("GEN: pass 1 done in ", (Time.get_ticks_msec() - t0) / 1000, "s")

	# v1.0.0 Update 3 W1: carve the climbable summit trail (smooth
	# band + benched profile + viewpoint/summit pads) into the
	# heights BEFORE the height/control images are built, so the
	# baked .res files carry the trail.
	_carve_trail(heights, t0)
	print("GEN: trail carve done in ", (Time.get_ticks_msec() - t0) / 1000, "s")

	# --- Pass 2: height image (RH = raw metres) ---
	print("GEN: pass 2 height image...")
	var himg := Image.create(SIZE, SIZE, false, Image.FORMAT_RH)
	for j in SIZE:
		for i in SIZE:
			himg.set_pixel(i, j, Color(heights[j * SIZE + i], 0, 0, 1))
	print("GEN: pass 2 done in ", (Time.get_ticks_msec() - t0) / 1000, "s")

	# --- Pass 3: control image (FORMAT_RF, packed uint32 per Terrain3D docs) ---
	# The control map is NOT an RGBA8 splat map: each pixel is a uint32 bitfield
	# stored in a 32-bit float (FORMAT_RF) — base texture id in bits 32-28,
	# encode (id & 0x1F) << 27. Writing R=id/255 in RGBA8 decodes as base=7
	# (drygrass) for EVERY nonzero id (float exponent bits), which is why the
	# first build rendered all zones as drygrass. Overlay/blend/angle/scale/
	# hole/nav/auto are all 0 (manual paint, no overlay).
	print("GEN: pass 3 control image (packed FORMAT_RF)...")
	var packed_f: Array[float] = []
	for tex_id in 8:
		var b := PackedByteArray()
		b.resize(4)
		b.encode_u32(0, (tex_id & 0x1F) << 27)
		packed_f.append(b.decode_float(0))
	var cimg := Image.create(SIZE, SIZE, false, Image.FORMAT_RF)
	for j in SIZE:
		var z := -WORLD_HALF + float(j) * SPACING
		for i in SIZE:
			var x := -WORLD_HALF + float(i) * SPACING
			var h := heights[j * SIZE + i]
			var slope := _slope_at(heights, i, j)
			var wslope := _slope_wide_at(heights, i, j)
			var tex := _texture_for(x, z, h, slope, wslope)
			cimg.set_pixel(i, j, Color(packed_f[tex], 0, 0, 0))
		if j % 1024 == 0:
			print("GEN: control row ", j, "/", SIZE)
	print("GEN: pass 3 done in ", (Time.get_ticks_msec() - t0) / 1000, "s")

	# --- Minimap top-down image (1024x1024) ---
	print("GEN: minimap...")
	var mmap := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	for j in 1024:
		for i in 1024:
			var x := -WORLD_HALF + (float(i) + 0.5) * 8.0
			var z := -WORLD_HALF + (float(j) + 0.5) * 8.0
			var h := heights[int(j * 4) * SIZE + int(i * 4)]
			mmap.set_pixel(i, j, _map_color(x, z, h))
	mmap.save_png("res://terrain/map_topdown.png")

	# --- v0.6.0 Phase 3: shoreline foam mask (1024x1024, 8 m/px) ---
	# White where the terrain is within ~1.5 m of sea level: the
	# water shader samples this to draw foam exactly on the shore
	# (coast + river banks + lake edge) instead of a flat pale slab.
	# Soft band + hash breakup so the foam edge is ragged, not a line.
	print("GEN: foam mask...")
	var fimg := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	for j in 1024:
		for i in 1024:
			var fh: float = heights[int(j * 4) * SIZE + int(i * 4)]
			# v1.0.0 Final (cinematic, W3): foam band NARROWED. The
			# old |fh+0.4|/1.6 band is 3.2 m of height — on a gentle
			# beach slope that is >100 m of white. /0.8 halves the
			# height range, and a stronger hash breakup (40% of
			# texels cut to 0.3) raggeds the edge.
			var band := clampf(1.0 - absf(fh + 0.4) / 0.8, 0.0, 1.0)
			if _hash2(float(i), float(j)) < 0.4:
				band *= 0.3
			var fv := band
			fimg.set_pixel(i, j, Color(fv, fv, fv, 1.0))
	fimg.save_png("res://terrain/foam_mask.png")

	# --- Terrain3D import ---
	print("GEN: importing into Terrain3D...")
	DirAccess.make_dir_recursive_absolute(DATA_DIR)
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = SPACING
	t.data_directory = DATA_DIR
	var data: Terrain3DData = t.data
	var imgs: Array[Image] = []
	imgs.resize(Terrain3DRegion.TYPE_MAX)
	imgs[Terrain3DRegion.TYPE_HEIGHT] = himg
	imgs[Terrain3DRegion.TYPE_CONTROL] = cimg
	data.import_images(imgs, Vector3(-WORLD_HALF, 0, -WORLD_HALF), 0.0, 1.0)
	data.calc_height_range(true)
	data.update_maps(Terrain3DRegion.TYPE_MAX, true, true)
	data.save_directory(DATA_DIR)
	print("GEN: import done, regions: ", data.get_regions_active().size(), " range: ", data.get_height_range())

	# --- Verify sampled heights (fail loudly on mismatch) ---
	var checks := [
		[Vector3(0, 0, 1200), 6.0, 20.0, "city plaza"],
		[Vector3(0, 0, 600), 6.0, 20.0, "city"],
		[Vector3(2500, 0, 1000), 8.0, 60.0, "village"],
		[Vector3(-2500, 0, -1000), 10.0, 120.0, "jungle"],
		[Vector3(-2000, 0, -3200), 250.0, 650.0, "mountain"],
		[Vector3(3000, 0, 3600), -12.0, 1.0, "sea south"],
		[Vector3(-3000, 0, 3000), -12.0, 3.0, "coast sw"],
		[Vector3(-1713, 0, 1200), -8.0, 4.0, "river"], # v0.4: was (-1900,1200) — 187 m off the true river centre (cx=-1713 at z=1200), so it sampled the bank (5.2 m) and failed; terrain itself was fine
	]
	var ok := true
	var stats := "RAKIB OPEN WORLD terrain stats\n"
	for c in checks:
		var got: float = data.get_height(c[0])
		var pass_c: bool = got >= c[1] and got <= c[2]
		if not pass_c:
			ok = false
		stats += "%s at %s = %.1f (expect %.0f..%.0f) %s\n" % [c[3], c[0], got, c[1], c[2], "PASS" if pass_c else "FAIL"]
		print("GEN: check ", c[3], " = ", got, " expect ", c[1], "..", c[2], " ", "PASS" if pass_c else "FAIL")
	# v1.0.0 Update 3 W1: TRAIL CHECKS — the baked terrain along the
	# centreline must be walkable: max grade between consecutive
	# 10 m samples <= 20% (2 m per 10 m), no step bigger than that
	# anywhere, summit at the design height, trailhead on the ground.
	var trail_ok := true
	var worst_grade := 0.0
	var worst_at := Vector3.ZERO
	for si in range(_trail_samples.size() - 1):
		var ha: float = data.get_height(_trail_samples[si])
		var hb: float = data.get_height(_trail_samples[si + 1])
		var g := absf(hb - ha) / 10.0
		if g > worst_grade:
			worst_grade = g
			worst_at = _trail_samples[si]
		if g > 0.20:
			trail_ok = false
			print("GEN: trail grade FAIL at ", _trail_samples[si], " grade=", g)
	var sum_h: float = data.get_height(TRAIL_SUMMIT)
	var th_h: float = data.get_height(TRAIL_WAYPOINTS[0])
	if sum_h < 565.0 or sum_h > 575.0:
		trail_ok = false
	if th_h < 8.0 or th_h > 18.0:
		trail_ok = false
	# v1.0.0 U3 W1c: the viewpoints are trail turns (no pad since
	# W1c — a constant-height pad on a rising trail caused the
	# grade spike). Check the trail passes through each viewpoint
	# at its designed profile height (within 2 m): the viewpoint
	# is ON the trail, at the right height, benched flat across
	# the trail width by the carve.
	for vi in TRAIL_VIEWPOINTS.size():
		var vp: Vector3 = TRAIL_VIEWPOINTS[vi]
		var vwi := 3 if vi == 0 else 6
		var vg: float = data.get_height(vp)
		var vp_prof := _trail_profw[vwi] if _trail_profw.size() > vwi else -999.0
		if absf(vg - vp_prof) > 2.0:
			trail_ok = false
			print("GEN: viewpoint NOT on trail at ", vp, " ground=", vg, " profile=", vp_prof)
		stats += "viewpoint %d ground=%.1f profile=%.1f\n" % [vi, vg, vp_prof]
	stats += "trail: samples=%d worst_grade=%.1f%% at %s summit=%.1f trailhead=%.1f cut_max=%.1f at %s fill_max=%.1f at %s %s\n" % [_trail_samples.size(), worst_grade * 100.0, str(worst_at), sum_h, th_h, _trail_cut_max, str(_trail_cut_at), _trail_fill_max, str(_trail_fill_at), "PASS" if trail_ok else "FAIL"]
	print("GEN: trail worst_grade=", worst_grade * 100.0, "% summit=", sum_h, " trailhead=", th_h, " cut_max=", _trail_cut_max, " fill_max=", _trail_fill_max, " ", "PASS" if trail_ok else "FAIL")
	if not trail_ok:
		ok = false
	stats += "regions: %d\nheight range: %s\n" % [data.get_regions_active().size(), str(data.get_height_range())]
	var sf := FileAccess.open("res://terrain/height_stats.txt", FileAccess.WRITE)
	sf.store_string(stats)
	sf.close()

	# --- Texture assets + material ---
	_make_textures_and_material()
	print("GEN: total time ", (Time.get_ticks_msec() - t0) / 1000, "s  OVERALL: ", "PASS" if ok else "FAIL — CHECK HEIGHTS")
	get_tree().quit()

# ---------------- height function ----------------
func height_at(x: float, z: float) -> float:
	var n1 := _noise1.get_noise_2d(x, z) # -1..1 rolling
	var n2 := _noise2.get_noise_2d(x, z) # -1..1 detail
	var h := 10.0 + n1 * 13.0 + n2 * 2.5
	# Mountains (north): ridged, up to ~600m
	var m := ZoneLogic.mountain_mask(x, z)
	# v1.0.0 Update 3 W1: TRAIL BAND — stretch the south-face ramp.
	# The mask ramps 0->1 over z -1600..-2400 while the ridge term
	# adds up to 600 m, so the face climbs ~65-75% (raw probe:
	# 30 m at z=-1700, 150 m at -1900, 340 m at -2100). A trail
	# needs ~1950 m of northward progress up that face; at a 13%
	# trail grade on a 65% face the path would be ~10 km of pure
	# traverse. Inside the band the ramp is stretched 1.5x (the
	# mask is evaluated at a z compressed toward the ramp start,
	# so full mountain height is reached at z=-2800 instead of
	# -2400): face ~30-40%, and a ~7.8 km switchback trail at
	# ~7% avg grade fits. Feathered in x so the band blends into
	# the un-stretched face east/west of it; z range covers the
	# ramp only (the plateau and summit are untouched).
	if z > -2900.0 and z < -1300.0:
		var band := 1.0 - ZoneLogic.smoothstep(TRAIL_BAND_X0, TRAIL_BAND_X1, absf(x))
		if band > 0.0 and z < -1600.0:
			var zs := -1600.0 + (z + 1600.0) / TRAIL_STRETCH
			m = lerpf(m, ZoneLogic.mountain_mask(x, zs), band)
	if m > 0.0:
	# v1.0.0 Final (cinematic, W3): ridge amplitude stays 460.
	# Two cuts were tried and REVERTED: 460 -> 330 (regen_final_cine)
	# dropped the range up to 130 m, mountain check 201.8 FAIL,
	# 226 m trail fill, grade 28.2% FAIL; 460 -> 420 (regen_final_cine2)
	# still failed the mountain check (239.75 vs 250) and pushed the
	# trail grade to 18.4% (limit 20%). The striped-wall fix rests
	# on the snow rock line below (steep faces paint rock, not
	# uniform snow), not on reshaping the range.
		var r := 1.0 - absf(_ridge.get_noise_2d(x, z))
		h += m * (140.0 + r * r * 460.0)
		# v0.5: high-frequency ridge + rocky detail — the v0.4 mountains
		# were smooth brown cones because the height function had no
		# detail below the 900 m ridge wavelength. ±30 m at 125 m
		# wavelength + ±8 m at ~80 m breaks the cone silhouette.
		h += m * _ridge2.get_noise_2d(x, z) * 30.0
		h += m * _noise2.get_noise_2d(x * 3.0 + 700.0, z * 3.0) * 8.0
		# v0.6.0 Phase 3: very-low-frequency peak variation — the
		# range was a row of near-identical cones (same ridge
		# amplitude everywhere). ±50 m at ~2.8 km wavelength makes
		# some peaks higher, some saddles lower, like a real range.
		h += m * _noise3.get_noise_2d(x, z) * 50.0
		# v0.5b: vista corridor south of the peak (500,-3400) — the
		# peak's own south shoulder blocked every vista shot (the
		# mountain_vista / mission_peak frames were wedged between two
		# near black slopes). Carve a valley wedge due south ±28°,
		# 80-900 m from the peak, down to 45% of height above 12 m,
		# so the view from the peak opens onto the forested valley.
		# (Also removes the accidental duplicate detail block that
		# was doubling the ridge amplitude to ±60 m.)
		# v0.5c: widen to ±37° / 60-1000 m / 40% — the v0.5b wedge
		# opened the view from the peak itself but mountain_vista
		# (1200,-3150) still saw un-carved ridge to its south.
		var pdx := x - 500.0
		var pdz := z + 3400.0
		var pdist := Vector2(pdx, pdz).length()
		if pdist > 60.0 and pdist < 1000.0 and pdz > 0.0:
			var ang := absf(atan2(pdx, pdz)) # 0 = due south
			# v1.0.0 Update 3 W1: widen the edge 0.45-0.65 -> 0.40-0.80.
			# The 0.2-rad edge dropped ~60% of the height over ~100 m
			# (grade ~1.7, just under the snow rule's 2.2 rock line), so
			# the wedge sides painted as huge uniform SNOW WALLS with
			# vertical ridge-fin streaks — the striped-cliff-wall
			# defect in the peak compare frame. A 0.4-rad edge spreads
			# the same drop over ~200 m (grade ~0.9): a mountainside,
			# not a wall. The trail stays clear: at z=-2750 the wedge
			# edge reaches x=-121, the trail is at x<=-200 there.
			var wedge := (1.0 - ZoneLogic.smoothstep(0.40, 0.80, ang)) * ZoneLogic.smoothstep(60.0, 250.0, pdist) * (1.0 - ZoneLogic.smoothstep(800.0, 1000.0, pdist))
			if wedge > 0.0:
				h = lerpf(h, 10.0 + (h - 10.0) * 0.40, wedge * m)
	# Jungle hills
	var j := ZoneLogic.jungle_mask(x, z)
	if j > 0.0:
		h += j * (18.0 + _noise2.get_noise_2d(x * 1.7 + 500.0, z * 1.7) * 22.0)
	# Village rolling
	var v := ZoneLogic.village_mask(x, z)
	if v > 0.0:
		h += v * (10.0 + _noise1.get_noise_2d(x + 900.0, z + 300.0) * 14.0)
	# City: flatten to ~12m
	var c := ZoneLogic.city_mask(x, z)
	if c > 0.0:
		h = lerpf(h, 12.0 + _noise2.get_noise_2d(x, z) * 1.2, c * 0.94)
	# City plaza extra flat (spawn)
	var dp := Vector2(x, z).distance_to(Vector2(0, 1200))
	if dp < 220.0:
		h = lerpf(h, 12.0, 1.0 - dp / 220.0)
	# Coast / sea: sink to -8
	var co := ZoneLogic.coast_mask(x, z)
	if co > 0.0:
		h = lerpf(h, -7.0 + _noise2.get_noise_2d(x, z) * 1.5, co)
	# River carve to -5
	var rv := ZoneLogic.river_mask(x, z)
	if rv > 0.0:
		h = lerpf(h, -5.0, rv * 0.9)
	# Lake to -4
	var lk := ZoneLogic.lake_mask(x, z)
	if lk > 0.0:
		h = lerpf(h, -4.0, lk)
	return clampf(h, -12.0, 620.0)

func _slope_at(heights: PackedFloat32Array, i: int, j: int) -> float:
	var i0 := maxi(i - 1, 0)
	var i1 := mini(i + 1, SIZE - 1)
	var j0 := maxi(j - 1, 0)
	var j1 := mini(j + 1, SIZE - 1)
	var dx: float = (heights[j * SIZE + i1] - heights[j * SIZE + i0]) / (float(i1 - i0) * SPACING)
	var dz: float = (heights[j1 * SIZE + i] - heights[j0 * SIZE + i]) / (float(j1 - j0) * SPACING)
	return Vector2(dx, dz).length()

# v0.5: wide-stencil slope (±10 px = 20 m) — the mountain's overall
# shape, not the 2 m ridge-detail bumps. Used for snow/rock decisions.
func _slope_wide_at(heights: PackedFloat32Array, i: int, j: int) -> float:
	var i0 := maxi(i - 10, 0)
	var i1 := mini(i + 10, SIZE - 1)
	var j0 := maxi(j - 10, 0)
	var j1 := mini(j + 10, SIZE - 1)
	var dx: float = (heights[j * SIZE + i1] - heights[j * SIZE + i0]) / (float(i1 - i0) * SPACING)
	var dz: float = (heights[j1 * SIZE + i] - heights[j0 * SIZE + i]) / (float(j1 - j0) * SPACING)
	return Vector2(dx, dz).length()

# City street grid (shared with the minimap painter): NS streets every
# 300 m, EW streets every 300 m, 14 m wide. The v0.1/v0.2 control map
# painted the WHOLE city mask as asphalt — that is why the city read as
# one flat grey slab from above. Now asphalt is painted ONLY on streets;
# city blocks are grass lawns with dirt patches, like a real city.
const NS_STREETS := [-900.0, -600.0, -300.0, 0.0, 300.0, 600.0, 900.0]
const EW_STREETS := [0.0, 300.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0, 2400.0]

# Cheap deterministic hash (0..1) of a cell — per-pixel FastNoiseLite
# over 16.7M pixels is too slow for the generator.
func _hash2(cx: float, cz: float) -> float:
	var v := sin(cx * 12.9898 + cz * 78.233) * 43758.5453
	return v - floor(v)

func _on_city_street(x: float, z: float) -> bool:
	for sx in NS_STREETS:
		if absf(x - sx) < 7.0:
			return true
	for sz in EW_STREETS:
		if absf(z - sz) < 7.0:
			return true
	return false

# Texture ids: 0 grass, 1 dirt, 2 sand, 3 rock, 4 snow, 5 asphalt, 6 jungle, 7 dry grass
# slope = 2 m stencil (local bumps); wslope = 20 m stencil (mountain shape).
func _texture_for(x: float, z: float, h: float, slope: float, wslope: float) -> int:
	# v1.0.0 Update 3 W1: the summit trail paints DIRT (packed
	# earth path) everywhere along its centreline, including the
	# snow zone above the snowline — a visible path the player can
	# follow to the top. Mask is built by _carve_trail (1 = core,
	# 2 = dithered edge); checked FIRST so the trail wins over
	# snow/rock/grass. O(1) lookup — the 16.7M-px pass must not do
	# a polyline distance per pixel.
	if _trail_mask.size() == SIZE * SIZE:
		var ti := clampi(int((x + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var tj := clampi(int((z + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var tm := _trail_mask[tj * SIZE + ti]
		if tm == 1:
			return 1
		if tm == 2 and _hash2(x, z) < 0.5:
			return 1
	# v0.4: wiggle the zone-mask sampling position with 90 m hash noise
	# (±80 m) so zone edges are wavy, not ruler-straight lines on the
	# top-down view. Texture-only wiggle — heights keep the exact masks.
	var jx := x + (_hash2(floor(x / 90.0), floor(z / 90.0)) - 0.5) * 160.0
	var jz := z + (_hash2(floor(z / 90.0), floor(x / 90.0)) - 0.5) * 160.0
	# v0.5: snow/rock is decided by the WIDE slope. The v0.5 ridge detail
	# (±30 m at 125 m) makes the 2 m slope steep almost everywhere above
	# 400 m, so the old rule painted 926/976 mountain samples ROCK and
	# the peaks lost all snow (probe_snow2, 2026-12-09). Wide slope:
	# gentle high ground stays snow, true rock faces stay rock — like the
	# reference (snow with rocky ridges, not uniform white or grey).
	# The mountains ARE steep (wslope 0.6-3.7 at the sampled peaks), so
	# the rock line sits at 2.2, not 0.55 — and the mission peak itself
	# (500,-3400, wslope 3.69) is painted snow within 120 m so the hero
	# spot reads as a snowy summit with boulders, like the reference.
	# v0.5b: 1.5 still left the peaks black — the duplicated ridge
	# detail had made the wide slopes steeper than measured; with the
	# duplicate removed, 2.2 keeps snow on the peaks and rock only on
	# the steepest faces.
	# v0.6.0 Phase 3: snow sits in CREVICES, not as a smooth cap.
	# The snowline itself is noisy (±40 m via _noise1, ~1.1 km
	# wavelength), and inside the snow zone the ridge noise decides:
	# crevices (ridge2 < -0.25) hold snow even on steep ground,
	# crests (ridge2 > 0.45) are bare rock even on gentle ground.
	# The old rule painted a hard white cap with a ruler-straight
	# edge at h=400 — the "snow pyramid" look in mission_peak.png.
	var snowline := 400.0 + _noise1.get_noise_2d(x, z) * 40.0
	if h > snowline:
		if Vector2(x - 500.0, z + 3400.0).length() < 120.0 and h > 480.0:
			return 4
	# v1.0.0 Final (cinematic, W3): snow rock line 2.2 -> 1.6.
	# Faces at wslope ~1.7 (the striped-wall faces) painted uniform
	# snow because they sat just under the 2.2 line. At 1.6 they paint
	# rock, while gentle high ground stays snow and the crevice rule
	# (cr < -0.25, wslope < 3.2) still holds snow in gullies — snow
	# in crevices + rock on crests, like the reference. The 120 m
	# summit disc above stays snow by the hero rule above.
		var cr := _ridge2.get_noise_2d(x, z)
		if cr < -0.25 and wslope < 3.2:
			return 4
		if cr > 0.45 and wslope > 1.2:
			return 3
		return 4 if wslope < 1.6 else 3
	if h > 370.0 and wslope > 1.2:
		return 3
	# Mountain lower slopes: the valley floor is FOREST FLOOR, not
	# dirt. The old rule painted dirt wherever wslope > 0.8, which
	# is most of the valley — the huge flat brown patches in
	# mission_peak.png. Now: grass, with dirt only in small
	# noise-gated gullies, rock only on true ridges.
	if ZoneLogic.mountain_mask(jx, jz) > 0.5:
		# v1.0.0 Final (cinematic, W3): steep-face rock line 2.2 ->
		# 1.6, matching the snow-zone line above — steep lower faces
		# are rock, not grass.
		if wslope > 1.6:
			return 3
		if wslope > 0.8 and _noise2.get_noise_2d(x, z) < -0.15:
			return 1
		return 0
	# v0.4c REALISM: steep slopes were ALL rock (grey) — the jungle
	# hills read as giant dark-grey slabs (herbs.png). In the jungle,
	# steep slopes stay jungle green; rock only outside the jungle.
	if slope > 0.6:
		return 6 if ZoneLogic.jungle_mask(jx, jz) > 0.5 else 3
	# Highway to the coast (x=0, z 2400..3900) — asphalt, even past the city mask
	if absf(x) < 7.0 and z > 2400.0 and z < 3900.0:
		return 5
	# v0.6.0 Phase 3: LANDSCAPE-SCALE patches. The 15-24 m hash
	# cells are invisible at landscape scale, so the ground read as
	# one flat colour from any distance. _noise2 (250 m wavelength)
	# paints organic dry-grass / dirt patches tens of metres across
	# on top of the cell logic, in every zone.
	var n2 := _noise2.get_noise_2d(x, z)
	var cmask := ZoneLogic.city_mask(jx, jz)
	if cmask > 0.5:
		if _on_city_street(x, z):
			return 5
		# City block interior: lawn with dirt / dry-grass patches (24 m cells)
		# v0.5: dirt 0.02 -> 0.01, dry grass 0.97 -> 0.995 — the v0.4
		# aerial still read as confetti squares; lawns should be lawns,
		# the variation now comes from the TEXTURE, not the cell map.
		if n2 > 0.55:
			return 7
		if n2 < -0.60:
			return 1
		var n := _hash2(floor(x / 24.0), floor(z / 24.0))
		if n < 0.01:
			return 1
		if n > 0.995:
			return 7
		return 0
	# v1.0.0 Final (cinematic, W3): the river/lake sand band is
	# NARROWED. The old rule painted sand for ANY h < 2.5 with
	# river/lake mask > 0.3, so the whole river-valley floor read as
	# a wide pale sand band (the jungle grey-white seam). Now: full
	# sand only right at the water (h < 1.0, mask > 0.6); the outer
	# valley floor feathers sand->jungle/grass through a hash dither
	# (same technique Update 4 used for dirt), so the edge breaks
	# into an irregular fringe instead of a straight pale band.
	# Coast keeps the old h < 2.5 rule — a beach IS sand.
	if h < 2.5 and ZoneLogic.coast_mask(x, z) > 0.25:
		return 2
	if h < 1.0 and (ZoneLogic.river_mask(x, z) > 0.6 or ZoneLogic.lake_mask(x, z) > 0.3):
		return 2
	if h < 2.5 and (ZoneLogic.river_mask(x, z) > 0.3 or ZoneLogic.lake_mask(x, z) > 0.3):
		if _hash2(x, z) < 0.35:
			return 2
		# else fall through to the jungle/grass rules below
	if ZoneLogic.jungle_mask(jx, jz) > 0.5:
		# Jungle floor: dense jungle green with grass clearings (20 m cells)
		# v0.5: dirt clearings 5% -> 3% (nj > 0.97) — jungle floor should
		# read as green, not speckled brown.
		# v0.9.0 Update 4 Part A: FEATHERED dirt — the old hard
		# thresholds cut ruler-straight dirt patches into the jungle
		# floor (the big brown rectangle in the Update 3 jungle
		# frame). Both dirt sources now fade through a dithered
		# transition band instead of a hard line: inside the band a
		# per-pixel hash decides dirt vs green, so the edge breaks
		# into an irregular organic fringe instead of a straight cut.
		if n2 > 0.50:
			return 0
		if n2 < -0.70:
			return 1
		if n2 < -0.40:
			if _hash2(x, z) < (-0.40 - n2) / 0.30:
				return 1
			return 6
		var nj := _hash2(floor(x / 20.0), floor(z / 20.0))
		if nj < 0.15:
			return 0
		if nj > 0.97:
			# A "dirt cell" is no longer a solid 20 m square: only
			# the cell's hash-broken core stays dirt, the fringe
			# pixels stay jungle green.
			if _hash2(x * 1.7, z * 1.7) < 0.55:
				return 1
			return 6
		return 6
	if ZoneLogic.village_mask(jx, jz) > 0.5:
		# Village fields: mixed dry grass / grass / dirt plots (15 m cells),
		# NOT one flat dry-grass rectangle. v0.3b: 30 m -> 15 m cells and
		# dirt 0.17 -> 0.15 — 30 m dirt cells read as giant brown slabs
		# at eye level (seen in village.png / field_meadow.png).
		# v0.5: dirt 0.06 -> 0.04, dry grass 25% -> 18% of cells
		# (nv < 0.22) — fields should read as fields, not a quilt.
		if n2 > 0.50:
			return 7
		if n2 < -0.55:
			return 1
		var nv := _hash2(floor(x / 15.0), floor(z / 15.0))
		if nv < 0.04:
			return 1
		if nv < 0.22:
			return 7
		return 0
	if slope > 0.35 and ZoneLogic.jungle_mask(jx, jz) > 0.2:
		# v0.9.0 Update 4 Part A: jungle edge — just outside the
		# jungle mask the hillsides are steep, so the open-ground
		# rule below (slope > 0.35 -> dirt) painted a big dirt field
		# with a ruler-straight mask edge (the brown rectangle in
		# the Update 3 jungle frame). In the transition band the
		# slope stays jungle green with only a dirt speckle.
		return 1 if _hash2(x, z) < 0.25 else 6
	if slope > 0.35:
		# v0.9.0 Update 4 Part A: dithered, not solid — a steep
		# open hillside is dirt-speckled grass, not a flat brown
		# slab with a hard edge.
		return 1 if _hash2(x, z) < 0.6 else 0
	# Open ground: grass with landscape-scale dry-grass / dirt
	# patches (was: 15 m hash cells, 2% dirt — invisible, so the
	# meadow read as one flat saturated green).
	if n2 > 0.45:
		return 7
	if n2 < -0.55:
		return 1
	return 0

func _map_color(x: float, z: float, h: float) -> Color:
	# v1.0.0 Update 3 W1: the trail shows on the minimap as a dirt
	# line, so the player can see the route to the summit.
	if _trail_mask.size() == SIZE * SIZE:
		var ti := clampi(int((x + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var tj := clampi(int((z + WORLD_HALF) / SPACING), 0, SIZE - 1)
		if _trail_mask[tj * SIZE + ti] == 1:
			return Color(0.45, 0.32, 0.20)
	# v0.4: same edge wiggle + softened blocks as _texture_for.
	var jx := x + (_hash2(floor(x / 90.0), floor(z / 90.0)) - 0.5) * 160.0
	var jz := z + (_hash2(floor(z / 90.0), floor(x / 90.0)) - 0.5) * 160.0
	if h < 0.5:
		return Color(0.08, 0.25, 0.55)
	if h > 400.0:
		return Color(0.92, 0.93, 0.95)
	# v0.3: mirror the street-aware control map — the old version painted
	# the whole city mask flat grey and the whole village flat olive,
	# which is exactly the "flat block" look from above.
	if absf(x) < 7.0 and z > 2400.0 and z < 3900.0:
		return Color(0.16, 0.16, 0.18)
	if ZoneLogic.city_mask(jx, jz) > 0.5:
		if _on_city_street(x, z):
			return Color(0.16, 0.16, 0.18)
		var n2c := _noise2.get_noise_2d(x, z)
		if n2c > 0.55:
			return Color(0.45, 0.55, 0.24)
		if n2c < -0.60:
			return Color(0.45, 0.32, 0.20)
		var n := _hash2(floor(x / 24.0), floor(z / 24.0))
		if n < 0.02:
			return Color(0.45, 0.32, 0.20)
		if n > 0.97:
			return Color(0.38, 0.55, 0.22)
		return Color(0.30, 0.50, 0.20)
	if ZoneLogic.coast_mask(x, z) > 0.5:
		return Color(0.85, 0.78, 0.55)
	if ZoneLogic.jungle_mask(jx, jz) > 0.5:
		var n2j := _noise2.get_noise_2d(x, z)
		if n2j > 0.50:
			return Color(0.32, 0.52, 0.20)
		# v0.9.0 Update 4 Part A: same feathered dirt as
		# _texture_for (see there) — hard -0.55 cut a straight
		# dirt rectangle into the jungle on the map too.
		if n2j < -0.70:
			return Color(0.45, 0.32, 0.20)
		if n2j < -0.40:
			if _hash2(x, z) < (-0.40 - n2j) / 0.30:
				return Color(0.45, 0.32, 0.20)
			return Color(0.05, 0.35, 0.12)
		var nj := _hash2(floor(x / 20.0), floor(z / 20.0))
		if nj < 0.15:
			return Color(0.32, 0.52, 0.20)
		if nj > 0.97 and _hash2(x * 1.7, z * 1.7) < 0.55:
			return Color(0.45, 0.32, 0.20)
		return Color(0.05, 0.35, 0.12)
	if ZoneLogic.village_mask(jx, jz) > 0.5:
		# v0.3b: mirror the new 15 m plots (was 30 m, 0.35/0.52)
		var n2v := _noise2.get_noise_2d(x, z)
		if n2v > 0.50:
			return Color(0.55, 0.6, 0.3)
		if n2v < -0.55:
			return Color(0.45, 0.32, 0.20)
		var nv := _hash2(floor(x / 15.0), floor(z / 15.0))
		if nv < 0.06:
			return Color(0.45, 0.32, 0.20)
		if nv < 0.25:
			return Color(0.55, 0.6, 0.3)
		return Color(0.32, 0.52, 0.20)
	if ZoneLogic.mountain_mask(x, z) > 0.5:
		return Color(0.45, 0.4, 0.35)
	# v0.6.0 Phase 3: open ground gets the same landscape-scale
	# dry-grass / dirt patches as the control map.
	var n2o := _noise2.get_noise_2d(x, z)
	if n2o > 0.45:
		return Color(0.45, 0.55, 0.24)
	if n2o < -0.55:
		return Color(0.45, 0.32, 0.20)
	return Color(0.25, 0.5, 0.2)

# ---------------- texture assets + material ----------------
# ---------------- texture assets + material ----------------
# v0.5 REALISM — the v0.4 textures were one smooth noise blob at ±18%
# brightness: from any distance the ground read as one flat colour
# (bright flat green, flat grey roads, smooth brown mountains). The new
# textures are real PBR-style albedo + normal maps: multi-scale blotches
# (±38% brightness), directional streaks (grass straw / sand ripples),
# aggregate speckle (asphalt / dirt pebbles), crack ridges (rock /
# asphalt), leaf litter (jungle), sparkle (snow). The albedo texture
# carries the colour (albedo_color stays the base tint, as before).
func _make_textures_and_material() -> void:
	DirAccess.make_dir_recursive_absolute("res://terrain/textures")
	# name, base colour, uv_scale, roughness, normal_depth
	var defs := [
		["grass", Color(0.30, 0.50, 0.19), 0.10, 0.95, 0.9],
		["dirt", Color(0.42, 0.30, 0.19), 0.12, 1.0, 1.0],
		["sand", Color(0.80, 0.72, 0.50), 0.10, 0.95, 0.7],
		["rock", Color(0.58, 0.56, 0.54), 0.14, 0.95, 1.2],
		["snow", Color(0.90, 0.92, 0.96), 0.08, 0.85, 0.5],
		["asphalt", Color(0.28, 0.28, 0.30), 0.12, 0.95, 0.5],
		["jungle", Color(0.14, 0.40, 0.14), 0.10, 0.95, 1.0],
		["drygrass", Color(0.43, 0.50, 0.24), 0.10, 0.95, 0.9],
	]
	var assets := Terrain3DAssets.new()
	for idx in defs.size():
		var d: Array = defs[idx]
		var pair: Array = _ground_texture(d[0], 512, idx * 991 + 7) # v1.0.0 U3 W1: 512 px base (was 256 — the on-disk PNGs are 512; keep High at 512)
		var tex_img: Image = pair[0]
		var nrm_img: Image = pair[1]
		var path := "res://terrain/textures/%s.png" % d[0]
		tex_img.save_png(path)
		nrm_img.save_png("res://terrain/textures/%s_n.png" % d[0])
		# v1.0.0 FINAL (Worker 6, 2026-12-11): DO NOT wrap the Images in
		# ImageTexture.create_from_image() here. ResourceSaver.save()
		# serialises an inline ImageTexture as an embedded ASCII
		# [sub_resource type="Image"] block — that is how a regen
		# re-bloated terrain/assets.tres to 102 MB (Worker 4, phone
		# evidence: 106,664,457 bytes, 16 embedded 512x512 RGBA8
		# images, ~22M ASCII numbers parsed on every load). Instead
		# load the PNGs just saved: ResourceSaver then writes
		# [ext_resource] refs to terrain/textures/*.png, keeping
		# assets.tres at ~4 KB. The PNGs are the pixel-identical
		# source (Worker 4 verified pixel-identity), and at runtime
		# TextureQuality.apply_to_assets() already converts the refs
		# back to ImageTextures before Terrain3D uses them, so
		# nothing downstream changes. If a load ever returns null
		# (PNG not yet imported), FAIL LOUDLY instead of falling
		# back to an inline ImageTexture — a silent fallback would
		# re-create the 102 MB file on the next regen.
		var img_tex: Texture2D = load(path)
		var nrm_tex: Texture2D = load("res://terrain/textures/%s_n.png" % d[0])
		if img_tex == null or nrm_tex == null:
			push_error("GEN: FAILED to load just-saved terrain PNG(s) for %s — aborting before saving assets.tres (would re-embed 102 MB). Re-run the editor import, then regen again." % d[0])
			get_tree().quit(1)
			return
		var ta := Terrain3DTextureAsset.new()
		ta.set_name(d[0])
		ta.set_id(idx)
		# v0.6.0 Phase 3: albedo_color is WHITE — the texture PNG
		# carries the full colour now. The old code set albedo_color
		# to the base colour AND baked the same colour into the
		# texture, so the ground rendered at base*base (grass
		# 0.30*0.24 = 0.07 red, 0.50*0.40 = 0.20 green) — the flat
		# pure-saturated-green look (measured (0,78,0) in the
		# screenshots). The v0.2 "fix" never reached this function.
		ta.set_albedo_color(Color.WHITE)
		ta.set_albedo_texture(img_tex)
		ta.set_normal_texture(nrm_tex)
		ta.set_normal_depth(float(d[4]))
		ta.set_uv_scale(float(d[2]))
		ta.set_roughness(float(d[3]))
		assets.set_texture(idx, ta)
	ResourceSaver.save(assets, "res://terrain/assets.tres")
	# v1.0.0 FINAL (Worker 6): self-check the regen did NOT re-embed
	# images. If this ever prints FAIL, the file on disk is ~102 MB
	# again — do not ship it; run tests/fix_assets_tres.py --apply.
	var _tres_text := FileAccess.get_file_as_string("res://terrain/assets.tres")
	if _tres_text.contains('type="Image"') or _tres_text.contains('type="ImageTexture"'):
		push_error("GEN: FAIL — assets.tres still embeds Images/ImageTextures (%d bytes). Run tests/fix_assets_tres.py --apply before shipping." % _tres_text.length())
		get_tree().quit(1)
		return
	print("GEN: assets.tres ext-resource check PASS (%d bytes, 0 embedded Images)" % _tres_text.length())
	var mat := Terrain3DMaterial.new()
	mat.set_auto_shader(false)
	mat.set_texture_filtering(0) # Linear
	ResourceSaver.save(mat, "res://terrain/material.tres")
	print("GEN: assets.tres + material.tres saved (8 textures + normal maps)")

func _tex_noise(seed: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	return n

# Deterministic per-pixel hash (0..1) for speckle — cheaper than noise
# for sparse dots.
func _hash_px(x: int, y: int, seed: int) -> float:
	var v := sin(float(x * 127 + y * 311 + seed * 57) * 12.9898) * 43758.5453
	return v - floor(v)

# Returns [albedo Image, normal Image] for one ground texture kind.
# The height array drives both the brightness blotches and the normal
# map, so the bumps you see in the light match the colour variation.
func _ground_texture(kind: String, size: int, seed: int) -> Array:
	var base := Color(0.5, 0.5, 0.5)
	var ndepth := 0.8
	match kind:
		# v0.6.0 Phase 3: these bases ARE the albedo now (albedo_color
		# is white — see _make_textures_and_material). Grass/jungle
		# are more olive (less saturated) than the old pure green;
		# asphalt is darker so the roads stop reading as pale
		# blue-grey gravel.
		"grass": base = Color(0.23, 0.34, 0.15); ndepth = 0.9
		"dirt": base = Color(0.42, 0.30, 0.19); ndepth = 1.0
		"sand": base = Color(0.58, 0.50, 0.34); ndepth = 0.7
		# v0.6.0 Phase 3b: sand was blown white (250,245,235) in
		# coast.png and grass/drygrass too pale yellow — with white
		# albedo the texture base now IS the rendered colour, so
		# bases must be the target rendered colour, not the old
		# pre-multiply values.
		"rock": base = Color(0.58, 0.56, 0.54); ndepth = 1.2
		"snow": base = Color(0.90, 0.92, 0.96); ndepth = 0.5
		# v0.6.0 Phase 3b: asphalt darker + warmer + softer normal.
		# The rendered road was still pale blue-grey (132,158,192)
		# after the first retune — the texture is read brighter than
		# its sRGB values, and the blue sky ambient tints it. A
		# warmer, darker base counters both.
		"asphalt": base = Color(0.17, 0.16, 0.15); ndepth = 0.5
		"jungle": base = Color(0.17, 0.33, 0.13); ndepth = 1.0
		"drygrass": base = Color(0.40, 0.42, 0.20); ndepth = 0.9
	var blotch := _tex_noise(seed + 11, 0.035, 3) # ~30 px soft patches
	var detail := _tex_noise(seed + 23, 0.12, 3) # ~8 px detail
	var fine := _tex_noise(seed + 37, 0.30, 2) # ~3 px grain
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
			# strong multi-scale brightness variation (was ±18%, now ±30%)
			# v0.5b: 0.62+0.76*hv blew the grass out to lime green with
			# harsh black dots at eye level (field_meadow.png).
			# v0.5c: still neon — the sun (1.35) + ambient (1.35)
			# multiply every albedo ~2.7x, so a mid green (0.46)
			# renders as lime (1.0+). Darken the albedo and narrow
			# the range; the lighting is lowered in world.gd too.
			var m := 0.72 + hv * 0.52
			col = Color(col.r * m, col.g * m, col.b * m)
			var hs := _hash_px(x, y, seed)
			match kind:
				"grass":
					# v0.6.0 Phase 3: the old diagonal sin streaks
					# tiled into the visible BANDING across the whole
					# meadow (field_meadow.png). No directional
					# features at all now — hue varies by blotch
					# (yellow-green / dark olive / dry brown), so the
					# ground reads as varied grass, not stripes.
					if d > 0.72:
						col = col.lerp(Color(0.45, 0.48, 0.16), (d - 0.72) * 2.5) # yellow-green patches
					if b < 0.30:
						col = col.lerp(Color(0.20, 0.28, 0.12), (0.30 - b) * 2.0) # dark olive patches
					if hs < 0.03:
						col = col.lerp(Color(0.42, 0.38, 0.20), 0.6) # dry brown patches
					if hs < 0.015:
						col = Color(col.r * 0.7, col.g * 0.7, col.b * 0.7) # faint dark dots
					elif hs > 0.985:
						col = Color(minf(col.r * 1.25, 1.0), minf(col.g * 1.25, 1.0), minf(col.b * 1.25, 1.0))
				"jungle":
					col = Color(col.r * 0.85, col.g * 0.85, col.b * 0.85)
					if hs < 0.05:
						col = col.lerp(Color(0.26, 0.20, 0.11), 0.5) # leaf litter
					elif hs > 0.94:
						col = Color(minf(col.r * 1.4, 1.0), minf(col.g * 1.4, 1.0), minf(col.b * 1.4, 1.0))
					if b < 0.32:
						col = col.lerp(Color(0.10, 0.22, 0.08), (0.32 - b) * 2.0) # dark moss patches
				"dirt":
					if d > 0.70:
						col = Color(col.r * 0.72, col.g * 0.72, col.b * 0.72) # clods
					if hs < 0.05:
						col = col.lerp(Color(0.55, 0.50, 0.44), 0.8) # pebbles
					elif hs > 0.96:
						col = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6)
				"sand":
					# v0.6.0 Phase 3: the old diagonal wind ripples
					# tiled into the banding across the whole beach
					# (coast.png). Soft blotch + fine grain only.
					if hs < 0.04:
						col = Color(col.r * 0.8, col.g * 0.8, col.b * 0.8)
					elif hs > 0.97:
						col = Color(minf(col.r * 1.12, 1.0), minf(col.g * 1.12, 1.0), minf(col.b * 1.12, 1.0))
				"rock":
					# v1.0.0 Update 3 W1: STRIPED CLIFF WALL root cause.
					# The old rock texture had HORIZONTAL strata bands
					# (sin(y) modulation + brown-grey band lerp at
					# b>0.60) baked into the albedo. Terrain3D projects
					# textures in world XZ, so on a near-vertical face
					# one texture row stretches over the whole face
					# height and the bands become huge pale stripes —
					# the "pale striped cliff wall" in every peak shot
					# (the earlier "rock.png regen" never removed the
					# strata code, so the stripes survived it). The
					# bands are gone: only crack ridges + irregular
					# blotch darkening remain, which stretch into
					# nondescript mottling instead of stripes.
					# crack ridges: dark where the ridged detail noise peaks
					var cr := 1.0 - absf(detail.get_noise_2d(float(x), float(y)))
					if cr > 0.90:
						col = Color(col.r * 0.5, col.g * 0.5, col.b * 0.5)
					if b < 0.30:
						col = col.lerp(Color(0.42, 0.40, 0.38), (0.30 - b) * 1.5) # dark blotches
					if b > 0.68:
						col = col.lerp(Color(0.66, 0.64, 0.62), (b - 0.68) * 1.5) # pale blotches
					if hs < 0.04:
						col = Color(minf(col.r * 1.3, 1.0), minf(col.g * 1.3, 1.0), minf(col.b * 1.3, 1.0))
				"snow":
					# v1.0.0 Update 3 W1: the old large blue-shadow
					# tint patches (b<0.35, 35% lerp to pale blue)
					# stretched into pale-blue VERTICAL streaks on
					# steep faces under Terrain3D's XZ projection —
					# the other half of the striped-wall look. The
					# blue patches are gone; shading now comes only
					# from the fine brightness variation + sparkle,
					# which stretch into plain pale snow.
					col = Color(col.r * (0.88 + hv * 0.20), col.g * (0.88 + hv * 0.20), col.b * (0.88 + hv * 0.20))
					col.b = minf(col.b * 1.04, 1.0)
					if hs < 0.02:
						col = Color(1.0, 1.0, 1.0) # sparkle
				"asphalt":
					# v0.6.0 Phase 3: the old speckle (25% of pixels
					# at 0.7-1.3x) read as pale blue-grey GRAVEL, not
					# asphalt (city_spawn.png). Finer, subtler grain
					# on a darker base; hairline cracks rarer.
					if hs < 0.14:
						var am := 0.82 + hs * 0.9 # dense aggregate speckle
						col = Color(col.r * am, col.g * am, col.b * am)
					var cr2 := 1.0 - absf(detail.get_noise_2d(float(x), float(y)))
					if cr2 > 0.95:
						col = Color(col.r * 0.6, col.g * 0.6, col.b * 0.6) # hairline cracks
					var cell := _hash_px(x / 32, y / 32, seed + 5)
					if cell < 0.08:
						col = Color(col.r * 0.88, col.g * 0.88, col.b * 0.88) # patch repairs
				"drygrass":
					# v0.6.0 Phase 3: no diagonal straw streaks (same
					# banding cause as grass). Hue varies by blotch.
					if d > 0.70:
						col = col.lerp(Color(0.65, 0.60, 0.30), 0.5)
					if b < 0.30:
						col = col.lerp(Color(0.35, 0.38, 0.16), (0.30 - b) * 2.0)
					if hs < 0.04:
						col = col.lerp(Color(0.65, 0.60, 0.30), 0.6)
			img.set_pixel(x, y, Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0), 1.0))
	img.generate_mipmaps()
	# Normal map from the same height field (Sobel), so bumps catch the sun.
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

# ---------------- v1.0.0 Update 3 W1: summit trail carve ----------------
# _carve_trail(heights): (1) box-blur the heights in the trail band
# (kills the knife-edge ridge cusps / 620 m spikes near the trail);
# (2) build the trail profile from the blurred heights at the
# waypoints (monotonic, grade 2-15%, smoothed); (3) reshape a band
# around the trail toward the blurred field shifted to meet the
# profile at the centreline, then bench the centreline itself to
# the profile; (4) flatten the viewpoint + summit pads; (5) build
# the dirt-paint mask for _texture_for/_map_color and write the
# 10 m centreline samples for the walk probe.
func _carve_trail(heights: PackedFloat32Array, t0: int) -> void:
	print("GEN: trail carve starting...")
	_blur_bbox(heights)
	# --- waypoint profile from blurred heights ---
	var n := TRAIL_WAYPOINTS.size()
	var cum := PackedFloat32Array()
	cum.resize(n)
	var total := 0.0
	for i in range(1, n):
		total += Vector2(TRAIL_WAYPOINTS[i].x - TRAIL_WAYPOINTS[i - 1].x,
			TRAIL_WAYPOINTS[i].z - TRAIL_WAYPOINTS[i - 1].z).length()
		cum[i] = total
	var hbw := PackedFloat32Array()
	hbw.resize(n)
	for i in n:
		hbw[i] = _blur_at(TRAIL_WAYPOINTS[i].x, TRAIL_WAYPOINTS[i].z)
	var prof := hbw.duplicate()
	prof[0] = heights[_hidx(TRAIL_WAYPOINTS[0].x, TRAIL_WAYPOINTS[0].z)]
	prof[n - 1] = TRAIL_SUMMIT_H
	for i in range(1, n):
		var seg := cum[i] - cum[i - 1]
		prof[i] = clampf(prof[i], prof[i - 1] + 0.02 * seg, prof[i - 1] + 0.15 * seg)
	for i in range(n - 2, -1, -1):
		var seg := cum[i + 1] - cum[i]
		prof[i] = clampf(prof[i], prof[i + 1] - 0.15 * seg, prof[i + 1] - 0.02 * seg)
	for k in 2:
		var s := prof.duplicate()
		for i in range(1, n - 1):
			s[i] = (prof[i - 1] + 2.0 * prof[i] + prof[i + 1]) / 4.0
		prof = s
		prof[0] = heights[_hidx(TRAIL_WAYPOINTS[0].x, TRAIL_WAYPOINTS[0].z)]
		for i in range(1, n):
			var seg2 := cum[i] - cum[i - 1]
			prof[i] = clampf(prof[i], prof[i - 1] + 0.01 * seg2, prof[i - 1] + 0.15 * seg2)
	prof[n - 1] = TRAIL_SUMMIT_H
	for i in range(n - 2, -1, -1):
		var seg3 := cum[i + 1] - cum[i]
		prof[i] = clampf(prof[i], prof[i + 1] - 0.15 * seg3, prof[i + 1] - 0.01 * seg3)
	_trail_profw = prof.duplicate()
	# --- 5 m samples along the polyline (profile + blurred height) ---
	var n_samp := int(total / 5.0) + 1
	_trail_s.resize(n_samp)
	_trail_prof.resize(n_samp)
	_trail_hb.resize(n_samp)
	for k in n_samp:
		var s := minf(float(k) * 5.0, total)
		_trail_s[k] = s
		_trail_prof[k] = _interp_cum(cum, prof, s)
		_trail_hb[k] = _interp_cum(cum, hbw, s)
	# --- 10 m centreline samples (probe + file) ---
	_trail_samples.clear()
	var n10 := int(total / 10.0) + 1
	for k in n10:
		var s10 := minf(float(k) * 10.0, total)
		_trail_samples.append(_pos_at_s(cum, s10))
	# --- reshape + bench, segment by segment ---
	# TWO PASSES, nearest segment wins. The first regen proved the
	# naive per-segment loop FIGHTS itself: where two legs meet at
	# a turn (or run close), the later leg's smooth blend pulled
	# pixels the earlier leg had already benched, toward a
	# different shifted field — 60 grade FAILs up to 195% near
	# waypoint 3. Pass A records, per pixel, the nearest segment
	# (distance^2 + arclength); pass B applies ONLY that segment's
	# transform, so every pixel is reshaped exactly once, by the
	# leg it belongs to. The boundary between two legs' territories
	# is continuous because both legs share the waypoint profile.
	_trail_mask.resize(SIZE * SIZE)
	_trail_mask.fill(0)
	_trail_nd.resize(SIZE * SIZE)
	_trail_nd.fill(1.0e9)
	_trail_ns.resize(SIZE * SIZE)
	_trail_ns.fill(0.0)
	for si in range(n - 1):
		var a := TRAIL_WAYPOINTS[si]
		var b := TRAIL_WAYPOINTS[si + 1]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var seg_len := Vector2(abx, abz).length()
		var inv2 := 1.0 / maxf(abx * abx + abz * abz, 0.001)
		var s0 := cum[si]
		var i0 := clampi(int((minf(a.x, b.x) - 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var i1 := clampi(int((maxf(a.x, b.x) + 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var j0 := clampi(int((minf(a.z, b.z) - 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var j1 := clampi(int((maxf(a.z, b.z) + 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		for j in range(j0, j1 + 1):
			var z := -WORLD_HALF + float(j) * SPACING
			for i in range(i0, i1 + 1):
				var x := -WORLD_HALF + float(i) * SPACING
				var t := clampf(((x - a.x) * abx + (z - a.z) * abz) * inv2, 0.0, 1.0)
				var px := a.x + abx * t
				var pz := a.z + abz * t
				var dx := x - px
				var dz := z - pz
				var d2 := dx * dx + dz * dz
				if d2 > 150.0 * 150.0:
					continue
				var idx := j * SIZE + i
				if d2 < _trail_nd[idx]:
					_trail_nd[idx] = d2
					_trail_ns[idx] = s0 + t * seg_len
	for si in range(n - 1):
		var a := TRAIL_WAYPOINTS[si]
		var b := TRAIL_WAYPOINTS[si + 1]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var inv2 := 1.0 / maxf(abx * abx + abz * abz, 0.001)
		var i0 := clampi(int((minf(a.x, b.x) - 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var i1 := clampi(int((maxf(a.x, b.x) + 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var j0 := clampi(int((minf(a.z, b.z) - 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		var j1 := clampi(int((maxf(a.z, b.z) + 150.0 + WORLD_HALF) / SPACING), 0, SIZE - 1)
		for j in range(j0, j1 + 1):
			var z := -WORLD_HALF + float(j) * SPACING
			for i in range(i0, i1 + 1):
				var x := -WORLD_HALF + float(i) * SPACING
				var t := clampf(((x - a.x) * abx + (z - a.z) * abz) * inv2, 0.0, 1.0)
				var px := a.x + abx * t
				var pz := a.z + abz * t
				var dx := x - px
				var dz := z - pz
				var d2 := dx * dx + dz * dz
				if d2 > 150.0 * 150.0:
					continue
				var idx := j * SIZE + i
				if d2 > _trail_nd[idx] + 0.01:
					continue # another leg is nearer — it owns this pixel
				var d := sqrt(d2)
				var s := _trail_ns[idx]
				var prof_s := _sample_5m(_trail_prof, s)
				var hbc := _sample_5m(_trail_hb, s)
				var h0 := heights[idx]
				var hb := _blur_at(x, z)
				var target := hb + (prof_s - hbc)
				var ws := 0.85 * (1.0 - ZoneLogic.smoothstep(20.0, 150.0, d))
				var h1 := lerpf(h0, target, ws)
				var wc := 1.0 - ZoneLogic.smoothstep(5.0, 25.0, d)
				h1 = lerpf(h1, prof_s, wc)
				heights[idx] = h1
				var dv := h1 - h0
				if dv < 0.0:
					_trail_cut_sum += -dv
					_trail_cut_n += 1
					if -dv > _trail_cut_max:
						_trail_cut_max = -dv
						_trail_cut_at = Vector3(x, 0, z)
				elif dv > 0.0:
					_trail_fill_sum += dv
					_trail_fill_n += 1
					if dv > _trail_fill_max:
						_trail_fill_max = dv
						_trail_fill_at = Vector3(x, 0, z)
				if d <= 6.0:
					_trail_mask[idx] = 1
				elif d <= 9.0 and _trail_mask[idx] == 0:
					_trail_mask[idx] = 2
		if si % 2 == 0:
			print("GEN: trail segment ", si, "/", n - 1, " (", (Time.get_ticks_msec() - t0) / 1000, "s)")
	# --- viewpoint + summit pads (flat standing spots) ---
	# v1.0.0 U3 W1c: the VIEWPOINT pads are REMOVED. The first regen
	# proved a constant-height pad disc on a trail that rises at
	# up to 18% creates a grade spike at the pad's edge (39% at
	# waypoint 3: flat 258 m disc, then the trail resumes at 18%).
	# The trail is already benched flat across its width by the
	# carve, so a viewpoint turn needs no extra flattening. The
	# SUMMIT pad stays: the viewpoint stone circle + flag stand
	# there, and the profile into the summit is only ~5%, so the
	# pad (570 m, r1=12) meets the trail without a kink.
	_flatten_pad(heights, TRAIL_SUMMIT, TRAIL_SUMMIT_H, 12.0, 25.0)
	# --- write the centreline file for the walk probe ---
	var tf := FileAccess.open("res://tests/trail_waypoints.txt", FileAccess.WRITE)
	tf.store_line("# x, z, profile_h — v1.0.0 Update 3 summit trail centreline, every 10 m")
	for k in _trail_samples.size():
		var p: Vector3 = _trail_samples[k]
		tf.store_line("%d, %d, %.1f" % [int(p.x), int(p.z), _sample_5m(_trail_prof, minf(float(k) * 10.0, total))])
	tf.close()
	print("GEN: trail length=%.0f m climb=%.0f m avg_grade=%.1f%%" % [total, prof[n - 1] - prof[0], 100.0 * (prof[n - 1] - prof[0]) / total])
	for i in n:
		print("GEN: trail wp ", i, " ", TRAIL_WAYPOINTS[i], " blur=%.0f prof=%.0f" % [hbw[i], prof[i]])
	print("GEN: trail cut mean=%.1f m max=%.1f at %s fill mean=%.1f m max=%.1f at %s" % [
		_trail_cut_sum / maxf(1.0, float(_trail_cut_n)), _trail_cut_max, str(_trail_cut_at),
		_trail_fill_sum / maxf(1.0, float(_trail_fill_n)), _trail_fill_max, str(_trail_fill_at)])
	print("GEN: trail samples=", _trail_samples.size(), " file=tests/trail_waypoints.txt")

func _flatten_pad(heights: PackedFloat32Array, c: Vector3, pad_h: float, r1: float, r2: float) -> void:
	var i0 := clampi(int((c.x - r2 + WORLD_HALF) / SPACING), 0, SIZE - 1)
	var i1 := clampi(int((c.x + r2 + WORLD_HALF) / SPACING), 0, SIZE - 1)
	var j0 := clampi(int((c.z - r2 + WORLD_HALF) / SPACING), 0, SIZE - 1)
	var j1 := clampi(int((c.z + r2 + WORLD_HALF) / SPACING), 0, SIZE - 1)
	for j in range(j0, j1 + 1):
		var z := -WORLD_HALF + float(j) * SPACING
		for i in range(i0, i1 + 1):
			var x := -WORLD_HALF + float(i) * SPACING
			var d := Vector2(x - c.x, z - c.z).length()
			if d > r2:
				continue
			var w := 1.0 - ZoneLogic.smoothstep(r1, r2, d)
			var idx := j * SIZE + i
			heights[idx] = lerpf(heights[idx], pad_h, w)

func _hidx(x: float, z: float) -> int:
	return clampi(int((z + WORLD_HALF) / SPACING), 0, SIZE - 1) * SIZE \
		+ clampi(int((x + WORLD_HALF) / SPACING), 0, SIZE - 1)

func _interp_cum(cum: PackedFloat32Array, vals: PackedFloat32Array, s: float) -> float:
	var n := cum.size()
	if s <= 0.0:
		return vals[0]
	if s >= cum[n - 1]:
		return vals[n - 1]
	var lo := 0
	var hi := n - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := cum[hi] - cum[lo]
	if seg <= 0.0:
		return vals[lo]
	var t := (s - cum[lo]) / seg
	return lerpf(vals[lo], vals[hi], t)

func _pos_at_s(cum: PackedFloat32Array, s: float) -> Vector3:
	var n := cum.size()
	if s <= 0.0:
		return TRAIL_WAYPOINTS[0]
	if s >= cum[n - 1]:
		return TRAIL_WAYPOINTS[n - 1]
	var lo := 0
	var hi := n - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var seg := cum[hi] - cum[lo]
	var t := 0.0 if seg <= 0.0 else (s - cum[lo]) / seg
	var a := TRAIL_WAYPOINTS[lo]
	var b := TRAIL_WAYPOINTS[hi]
	return Vector3(lerpf(a.x, b.x, t), 0.0, lerpf(a.z, b.z, t))

func _sample_5m(arr: PackedFloat32Array, s: float) -> float:
	var n := arr.size()
	if n == 0:
		return 0.0
	var f := clampf(s / 5.0, 0.0, float(n - 1))
	var k := int(f)
	if k >= n - 1:
		return arr[n - 1]
	return lerpf(arr[k], arr[k + 1], f - float(k))

func _blur_at(x: float, z: float) -> float:
	if _blur.is_empty():
		return 0.0
	var fx := clampf((x - BLUR_X0) / SPACING, 0.0, float(_blur_w - 1))
	var fz := clampf((z - BLUR_Z0) / SPACING, 0.0, float(_blur_h - 1))
	var ix := int(fx)
	var iz := int(fz)
	var ix1 := mini(ix + 1, _blur_w - 1)
	var iz1 := mini(iz + 1, _blur_h - 1)
	var tx := fx - float(ix)
	var tz := fz - float(iz)
	var a := lerpf(_blur[iz * _blur_w + ix], _blur[iz * _blur_w + ix1], tx)
	var b := lerpf(_blur[iz1 * _blur_w + ix], _blur[iz1 * _blur_w + ix1], tx)
	return lerpf(a, b, tz)

func _blur_bbox(heights: PackedFloat32Array) -> void:
	var i0 := int((BLUR_X0 + WORLD_HALF) / SPACING)
	var j0 := int((BLUR_Z0 + WORLD_HALF) / SPACING)
	_blur_w = int((BLUR_X1 - BLUR_X0) / SPACING) + 1
	_blur_h = int((BLUR_Z1 - BLUR_Z0) / SPACING) + 1
	_blur.resize(_blur_w * _blur_h)
	for j in _blur_h:
		for i in _blur_w:
			_blur[j * _blur_w + i] = heights[(j0 + j) * SIZE + (i0 + i)]
	var tmp := PackedFloat32Array()
	tmp.resize(_blur_w * _blur_h)
	# Two iterations of separable box blur, radius 25 px (50 m).
	for it in 2:
		_blur_pass_h(_blur, tmp, _blur_w, _blur_h, 25)
		_blur_pass_v(tmp, _blur, _blur_w, _blur_h, 25)
	print("GEN: blur bbox ", _blur_w, "x", _blur_h, " done")

func _blur_pass_h(src: PackedFloat32Array, dst: PackedFloat32Array, w: int, h: int, r: int) -> void:
	var win := float(2 * r + 1)
	for y in h:
		var row := y * w
		var acc := 0.0
		for k in range(-r, r + 1):
			acc += src[row + clampi(k, 0, w - 1)]
		for x in w:
			dst[row + x] = acc / win
			acc += src[row + clampi(x + r + 1, 0, w - 1)] - src[row + clampi(x - r, 0, w - 1)]

func _blur_pass_v(src: PackedFloat32Array, dst: PackedFloat32Array, w: int, h: int, r: int) -> void:
	var win := float(2 * r + 1)
	for x in w:
		var acc := 0.0
		for k in range(-r, r + 1):
			acc += src[clampi(k, 0, h - 1) * w + x]
		for y in h:
			dst[y * w + x] = acc / win
			acc += src[clampi(y + r + 1, 0, h - 1) * w + x] - src[clampi(y - r, 0, h - 1) * w + x]
