# Height probe (v0.7.0): evaluates the terrain generator's OWN
# height_at() function (copied verbatim from tests/generate_terrain.gd,
# same FastNoiseLite seeds/frequencies/octaves, same ZoneLogic masks)
# for every generated mission target — no Terrain3D, no world build,
# no rendering, ~100 MB. Used to validate landmark dry-land AFTER the
# full runner was OOM-killed twice by parallel workers. The analytic
# height is the exact value the 4096x4096 heightmap was sampled from
# (2 m grid + bilinear in-game), so it is calibrated against the
# in-game ground_height() values measured in runs 1-2 (see the
# CAL points below) before trusting it.
extends SceneTree

var _noise1: FastNoiseLite
var _noise2: FastNoiseLite
var _ridge: FastNoiseLite
var _ridge2: FastNoiseLite
var _noise3: FastNoiseLite

func _initialize() -> void:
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
	_ridge2 = FastNoiseLite.new()
	_ridge2.seed = 90210
	_ridge2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge2.frequency = 0.008
	_ridge2.fractal_octaves = 4
	_noise3 = FastNoiseLite.new()
	_noise3.seed = 5150
	_noise3.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise3.frequency = 0.00035
	_noise3.fractal_octaves = 3
	# Calibration: [x, z, in-game measured ground_height, label]
	var cal := [
		[0.0, 1200.0, 12.0, "city plaza"],
		[2500.0, 1000.0, 14.0, "village"],
		[-2500.0, -1000.0, 24.3, "jungle"],
		[-1800.0, 2800.0, 1.8, "beach"],
		[-1750.0, 2950.0, 1.0, "lighthouse (dry, mission 4)"],
		[-1900.0, 2950.0, -3.125, "old West Beach (run 2)"],
		[-1500.0, 3200.0, -4.434, "old South Pier (run 1)"],
		[-2200.0, -900.0, -2.344, "old Banana Grove (run 1)"],
		[-1900.0, 2700.0, -1.865, "old Fishing Spot (run 1)"],
	]
	for c in cal:
		var h := height_at(float(c[0]), float(c[1]))
		print("HPROBE: CAL ", String(c[3]), " analytic=", snappedf(h, 0.01), " measured=", float(c[2]), " diff=", snappedf(h - float(c[2]), 0.01))
	# The moved West Beach + all generated targets
	var wb := height_at(-1650.0, 2950.0)
	print("HPROBE: West Beach (-1650,2950) analytic=", snappedf(wb, 0.01), " dry=", wb > 0.5)
	var defs := MissionsData.build_generated()
	var bad := 0
	var checked := 0
	var worst := 999.0
	var worst_id := ""
	for d in defs:
		var t := String(d["type"])
		var targets: Array[Vector3] = []
		if t == "reach" or t == "visit2" or t == "help" or t == "collect":
			targets.append(Vector3(d["pos"]))
		if t == "visit2":
			targets.append(Vector3(d["pos2"]))
		if t == "collect":
			for op in MissionsData.collect_orb_positions(d):
				targets.append(op)
		for tp in targets:
			checked += 1
			var gh := height_at(tp.x, tp.z)
			if gh < worst:
				worst = gh
				worst_id = String(d["id"])
			if gh < 0.5:
				bad += 1
				print("HPROBE: WATER ", String(d["id"]), " ", t, " pos=", str(tp), " h=", snappedf(gh, 0.01))
	print("HPROBE: checked=", checked, " bad=", bad, " worst=", snappedf(worst, 0.01), " at ", worst_id)
	print("HPROBE: ", "PASS all targets on dry land" if bad == 0 and wb > 0.5 else "FAIL")
	quit()

# Verbatim copy of generate_terrain.gd height_at() (only the height math).
func height_at(x: float, z: float) -> float:
	var n1 := _noise1.get_noise_2d(x, z)
	var n2 := _noise2.get_noise_2d(x, z)
	var h := 10.0 + n1 * 13.0 + n2 * 2.5
	var m := ZoneLogic.mountain_mask(x, z)
	if m > 0.0:
		var r := 1.0 - absf(_ridge.get_noise_2d(x, z))
		h += m * (140.0 + r * r * 460.0)
		h += m * _ridge2.get_noise_2d(x, z) * 30.0
		h += m * _noise2.get_noise_2d(x * 3.0 + 700.0, z * 3.0) * 8.0
		h += m * _noise3.get_noise_2d(x, z) * 50.0
		var pdx := x - 500.0
		var pdz := z + 3400.0
		var pdist := Vector2(pdx, pdz).length()
		if pdist > 60.0 and pdist < 1000.0 and pdz > 0.0:
			var ang := absf(atan2(pdx, pdz))
			var wedge := (1.0 - ZoneLogic.smoothstep(0.45, 0.65, ang)) * ZoneLogic.smoothstep(60.0, 250.0, pdist) * (1.0 - ZoneLogic.smoothstep(800.0, 1000.0, pdist))
			if wedge > 0.0:
				h = lerpf(h, 10.0 + (h - 10.0) * 0.40, wedge * m)
	var j := ZoneLogic.jungle_mask(x, z)
	if j > 0.0:
		h += j * (18.0 + _noise2.get_noise_2d(x * 1.7 + 500.0, z * 1.7) * 22.0)
	var v := ZoneLogic.village_mask(x, z)
	if v > 0.0:
		h += v * (10.0 + _noise1.get_noise_2d(x + 900.0, z + 300.0) * 14.0)
	var c := ZoneLogic.city_mask(x, z)
	if c > 0.0:
		h = lerpf(h, 12.0 + _noise2.get_noise_2d(x, z) * 1.2, c * 0.94)
	var dp := Vector2(x, z).distance_to(Vector2(0, 1200))
	if dp < 220.0:
		h = lerpf(h, 12.0, 1.0 - dp / 220.0)
	var co := ZoneLogic.coast_mask(x, z)
	if co > 0.0:
		h = lerpf(h, -7.0 + _noise2.get_noise_2d(x, z) * 1.5, co)
	var rv := ZoneLogic.river_mask(x, z)
	if rv > 0.0:
		h = lerpf(h, -5.0, rv * 0.9)
	var lk := ZoneLogic.lake_mask(x, z)
	if lk > 0.0:
		h = lerpf(h, -4.0, lk)
	return clampf(h, -12.0, 620.0)
