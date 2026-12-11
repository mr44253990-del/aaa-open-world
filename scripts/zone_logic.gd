# RAKIB OPEN WORLD — zone logic (shared by terrain generator + runtime)
# World: x in [-4000, 4000], z in [-4000, 4000] (Terrain3D covers [-4096, 4096]).
# North = -Z, South = +Z. Sea level = 0.
class_name ZoneLogic
extends RefCounted

enum Zone { CITY, VILLAGE, JUNGLE, MOUNTAIN, COAST, SEA, MEADOW }

const SEA_LEVEL := 0.0
const WORLD_HALF := 4000.0

static func clamp01(v: float) -> float:
	return clampf(v, 0.0, 1.0)

static func smoothstep(a: float, b: float, x: float) -> float:
	var t := clamp01((x - a) / (b - a))
	return t * t * (3.0 - 2.0 * t)

# --- Zone masks (0..1, analytic, no noise) ---
# MOUNTAIN: far north band
static func mountain_mask(x: float, z: float) -> float:
	var m := smoothstep(-1600.0, -2400.0, z) # 0 south of -1600, 1 north of -2400
	# mountains fade out at the far east/west edges a little
	m *= 1.0 - 0.25 * smoothstep(3200.0, 4000.0, absf(x))
	return m

# JUNGLE: north-west quadrant
static func jungle_mask(x: float, z: float) -> float:
	var mx := smoothstep(-800.0, -1800.0, x)
	var mz := smoothstep(200.0, -800.0, z) * (1.0 - smoothstep(-2000.0, -2800.0, z))
	return clamp01(mx * mz)

# CITY: centre-south flat
static func city_mask(x: float, z: float) -> float:
	var mx := 1.0 - smoothstep(1200.0, 2000.0, absf(x))
	var mz := smoothstep(-200.0, 400.0, z) * (1.0 - smoothstep(2200.0, 3000.0, z))
	return clamp01(mx * mz)

# VILLAGE: east rolling
static func village_mask(x: float, z: float) -> float:
	var mx := smoothstep(1400.0, 2200.0, x)
	var mz := smoothstep(-1400.0, -600.0, z) * (1.0 - smoothstep(2400.0, 3200.0, z))
	return clamp01(mx * mz)

# COAST / SEA: south-west corner + south strip
static func coast_mask(x: float, z: float) -> float:
	var sw := smoothstep(-1200.0, -2200.0, x) * smoothstep(1600.0, 2400.0, z)
	var south := smoothstep(2600.0, 3400.0, z)
	return clamp01(maxf(sw, south))

# Winding river: runs north -> south, west of the city, into the sea.
# Returns 0..1 depth factor (1 = river centre).
static func river_mask(x: float, z: float) -> float:
	var cx := -1900.0 + 500.0 * sin(z / 1400.0) + 250.0 * sin(z / 520.0 + 1.7)
	var d := absf(x - cx)
	return 1.0 - smoothstep(18.0, 60.0, d)

# v0.8.0 W3: MEADOW — the open wildflower field west of the city,
# centred on the meadow viewpoint (-1900, 1500). The v0.7.0 meadow
# shot at (-1800, 1800) reported "City": the city mask's falloff
# (0.16 there) was the strongest mask, so the zone label lied. The
# meadow is real open country, not streets: it wins where the city
# mask has faded (x < ~-1200) and the coast has not yet begun
# (z < ~2100), and loses to the coast at the SW corner / south strip
# and to the city inside the blocks. MEADOW is appended AFTER SEA so
# the stored zone ints 0..5 never change.
static func meadow_mask(x: float, z: float) -> float:
	var mx := 1.0 - smoothstep(900.0, 1600.0, absf(x + 1900.0))
	var mz := smoothstep(300.0, 900.0, z) * (1.0 - smoothstep(2100.0, 2600.0, z))
	return clamp01(mx * mz)

# One jungle lake (ellipse around (-2600, -600), radii 700x450)
static func lake_mask(x: float, z: float) -> float:
	var dx := (x + 2600.0) / 700.0
	var dz := (z + 600.0) / 450.0
	return 1.0 - smoothstep(0.7, 1.0, sqrt(dx * dx + dz * dz))

static func zone_at(x: float, z: float, height: float) -> int:
	if height < 0.5:
		return Zone.SEA
	var m := mountain_mask(x, z)
	var j := jungle_mask(x, z)
	var c := city_mask(x, z)
	var v := village_mask(x, z)
	var co := coast_mask(x, z)
	var me := meadow_mask(x, z)
	var best := Zone.CITY
	var best_v := c
	if v > best_v:
		best_v = v
		best = Zone.VILLAGE
	if j > best_v:
		best_v = j
		best = Zone.JUNGLE
	if m > best_v:
		best_v = m
		best = Zone.MOUNTAIN
	if co > best_v:
		best_v = co
		best = Zone.COAST
	if me > best_v:
		best_v = me
		best = Zone.MEADOW
	return best

static func zone_name(zone: int) -> String:
	match zone:
		Zone.CITY:
			return "City"
		Zone.VILLAGE:
			return "Village"
		Zone.JUNGLE:
			return "Jungle"
		Zone.MOUNTAIN:
			return "Mountain"
		Zone.COAST:
			return "Coast"
		Zone.SEA:
			return "Sea"
		Zone.MEADOW:
			return "Meadow"
	return "Wilderness"

# v0.6.0 Phase 5: short welcome line shown under the big zone name in
# the HUD (and used by the zone toast). One line per zone, so the label
# can never show the wrong zone's text — it is derived from the same
# zone id as the name above it.
static func zone_welcome(zone: int) -> String:
	match zone:
		Zone.CITY:
			return "The heart of Rakib's world — shops, streets & friends"
		Zone.VILLAGE:
			return "Fields, market stalls & the old well"
		Zone.JUNGLE:
			return "Dense green — glowing herbs hide here"
		Zone.MOUNTAIN:
			return "Snow peaks & thin air — the summit waits"
		Zone.COAST:
			return "Sand, sea & the lighthouse"
		Zone.SEA:
			return "Deep water — swim back to shore!"
		Zone.MEADOW:
			return "Wildflower meadow — flowers everywhere"
	return "Open country — keep exploring"

# Spawn point: city main street (NS road x=0), shops + street-front
# buildings close on both sides — NOT the empty plaza.
static func city_spawn() -> Vector3:
	return Vector3(0.0, 0.0, 1050.0)

# v0.2 verified viewpoints (ground heights probed 2026-12-09):
# beach (ground 1.8 m, Coast), mountain ridge edge looking south down the
# valley (ground 548 m, snow), open meadow west of the city (grass tex 0).
static func beach_point() -> Vector3:
	return Vector3(-1800.0, 0.0, 2800.0)

static func mountain_viewpoint() -> Vector3:
	return Vector3(500.0, 0.0, -3400.0)

static func meadow_point() -> Vector3:
	return Vector3(-1800.0, 0.0, 1800.0)
