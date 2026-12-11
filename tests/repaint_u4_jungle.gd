# v0.9.0 Update 4 Part A — feather the jungle dirt clearing.
# The Update 3 jungle frame shows a big brown dirt rectangle with
# razor-straight edges (control-map dirt: hard n2 threshold +
# solid 20 m hash cells + the open-ground slope rule painting every
# steep hillside dirt just outside the jungle mask). The generator
# rules in tests/generate_terrain.gd _texture_for are now feathered
# (dithered transition bands); this script applies the NEW rules to
# the shipped terrain WITHOUT a full regen: it re-evaluates every
# DIRT sample in the target box and repaints it to jungle/grass
# where the new rule says so. New rules only ever REMOVE dirt, so
# non-dirt samples are untouched and no other zone can change.
# Run (headless, no world build — Terrain3D data only):
#   Godot --headless --path . res://tests/repaint_u4_jungle.tscn
# Then re-run the slab probe / jungle shots to verify.
extends Node

# Target box: the jungle mask + its SE falloff, as seen from the
# jungle beauty camera (-2420,-1340) looking SE. Set from the U4
# diagnostic probe's dirt bbox (x -2580..-1400, z -1400..-400,
# touching all edges of the probe map): widened east/south because
# that is where the camera looks, and north/west by a margin.
# Dirt outside this box is outside the beauty frame; the feathered
# generator rules (tests/generate_terrain.gd) govern any regen.
const X0 := -2700.0
const X1 := -1200.0
const Z0 := -1500.0
const Z1 := -300.0
const STEP := 2.0

var _noise2: FastNoiseLite

func _hash2(cx: float, cz: float) -> float:
	var v := sin(cx * 12.9898 + cz * 78.233) * 43758.5453
	return v - floor(v)

func _slope_at(data: Terrain3DData, x: float, z: float) -> float:
	var dx := (data.get_height(Vector3(x + 2.0, 0, z)) - data.get_height(Vector3(x - 2.0, 0, z))) / 4.0
	var dz := (data.get_height(Vector3(x, 0, z + 2.0)) - data.get_height(Vector3(x, 0, z - 2.0))) / 4.0
	return Vector2(dx, dz).length()

# New texture id for a sample that is DIRT today, under the feathered
# rules (mirrors tests/generate_terrain.gd _texture_for, only the
# branches that can produce dirt in/near the jungle). Returns -1
# when the sample is not governed by a changed rule (keep as-is).
func _new_id_for_dirt(data: Terrain3DData, x: float, z: float, h: float, slope: float) -> int:
	var jx := x + (_hash2(floor(x / 90.0), floor(z / 90.0)) - 0.5) * 160.0
	var jz := z + (_hash2(floor(z / 90.0), floor(x / 90.0)) - 0.5) * 160.0
	var n2 := _noise2.get_noise_2d(x, z)
	# Unchanged branches that could own this dirt pixel — keep it.
	# (Mountain: dirt only in noise-gated gullies; city: n2/cell
	# dirt; village: cell dirt; open-ground landscape n2 dirt.)
	# Mountain branch (unchanged): slopes/rock/snow return first.
	if ZoneLogic.mountain_mask(jx, jz) > 0.5:
		return -1
	if slope > 0.6:
		return -1 # rock outside jungle / jungle green inside — unchanged
	if absf(x) < 7.0 and z > 2400.0 and z < 3900.0:
		return -1 # highway asphalt, not dirt
	var cmask := ZoneLogic.city_mask(jx, jz)
	if cmask > 0.5:
		return -1 # city block dirt (n2/cell) — unchanged
	if h < 2.5 and (ZoneLogic.coast_mask(x, z) > 0.25 or ZoneLogic.river_mask(x, z) > 0.3 or ZoneLogic.lake_mask(x, z) > 0.3):
		return -1 # sand, not dirt
	if ZoneLogic.jungle_mask(jx, jz) > 0.5:
		# CHANGED: feathered jungle dirt.
		if n2 > 0.50:
			return 0
		if n2 < -0.70:
			return 1
		if n2 < -0.40:
			return 1 if _hash2(x, z) < (-0.40 - n2) / 0.30 else 6
		var nj := _hash2(floor(x / 20.0), floor(z / 20.0))
		if nj < 0.15:
			return 0
		if nj > 0.97:
			return 1 if _hash2(x * 1.7, z * 1.7) < 0.55 else 6
		return 6
	if ZoneLogic.village_mask(jx, jz) > 0.5:
		return -1 # village field dirt — unchanged
	# CHANGED: jungle-edge transition band.
	if slope > 0.35 and ZoneLogic.jungle_mask(jx, jz) > 0.2:
		return 1 if _hash2(x, z) < 0.25 else 6
	# CHANGED: open-ground steep-slope dirt, dithered.
	if slope > 0.35:
		return 1 if _hash2(x, z) < 0.6 else 0
	return -1 # open-ground landscape n2 dirt — unchanged

func _ready() -> void:
	_noise2 = FastNoiseLite.new()
	_noise2.seed = 777
	_noise2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise2.frequency = 0.004
	_noise2.fractal_octaves = 3
	var tn := Terrain3D.new()
	tn.region_size = 1024
	tn.vertex_spacing = 2.0
	tn.data_directory = "res://terrain"
	add_child(tn)
	await get_tree().process_frame
	await get_tree().process_frame
	var data: Terrain3DData = tn.data
	var dirt_before := 0
	var repainted := 0
	var kept := 0
	var t0 := Time.get_ticks_msec()
	var z := Z0
	while z <= Z1:
		var x := X0
		while x <= X1:
			var p := Vector3(x, 0, z)
			var tid: Vector3 = data.get_texture_id(p)
			if int(tid.x) == 1:
				dirt_before += 1
				var h: float = data.get_height(p)
				var slope := _slope_at(data, x, z)
				var nid := _new_id_for_dirt(data, x, z, h, slope)
				if nid >= 0 and nid != 1:
					data.set_control_base_id(p, nid)
					repainted += 1
				else:
					kept += 1
			x += STEP
		z += STEP
	print("U4JUNGLE: dirt_before=", dirt_before, " repainted=", repainted, " kept=", kept,
		" in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	data.save_directory("res://terrain")
	print("U4JUNGLE: saved terrain directory")
	# Verify persistence: dirt count in the same box after save.
	var dirt_after := 0
	z = Z0
	while z <= Z1:
		var x := X0
		while x <= X1:
			var tid2: Vector3 = data.get_texture_id(Vector3(x, 0, z))
			if int(tid2.x) == 1:
				dirt_after += 1
			x += STEP
		z += STEP
	print("U4JUNGLE: dirt_after=", dirt_after, " DONE")
	get_tree().quit()
