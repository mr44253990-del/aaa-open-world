# RAKIB OPEN WORLD — activities (v1.0.0 Update 2, Part B).
# Four real, playable activities built from procedural meshes only
# (no new downloads, no new textures):
#   1. FISHING — wooden pier at the coast (-1760, ~2825): press E to
#      cast, wait for the bite (!), press E again to reel in a fish.
#      Each catch is +5 gold. A rod leans on the pier rail; the
#      bobber bobs in the water and a splash ring marks the bite.
#   2. BAZAAR — three buyable stalls in the village market square
#      (fruit / fish / flowers, beside the existing stall GLBs):
#      press E to buy with mission gold; prices on the signs.
#   3. PLAYGROUND — meadow (-1800, 1800): a working swing (E pushes
#      it higher) and a football (E kicks it toward the goal; a goal
#      is +1 and +3 gold, then the ball resets).
#   4. VIEWPOINT — mountain peak (500, -3400): a stone photo circle;
#      press E to take a photo (saved to screenshots/) for +2 gold.
# Wired in through Missions.try_interact() (NPCs keep priority: the
# activities are only tried when no NPC is within 4.5 m) and built by
# World.build() after missions. Gold lives on Missions.gold, so it
# saves/loads with the rest of the mission state. State also saves
# via save_state()/load_state() (called from Missions).
# Timers use WALL time (Time.get_ticks_msec), like the FPS Booster:
# the VM clock runs ~60x slow, so delta-based waits would never fire
# in a probe window.
class_name Activities
extends Node3D

const FISH_SPOT := Vector3(-1760, 0, 3064)
const FISH_BOBBER := Vector3(-1760, 0, 3080)
const MARKET_STALLS := [
	{"id": "mango", "name": "Mango", "name_bn": "আম", "price": 10,
		"pos": Vector3(2860, 0, 1140), "color": Color(1.0, 0.55, 0.1)},
	{"id": "fish", "name": "Fresh Fish", "name_bn": "মাছ", "price": 15,
		"pos": Vector3(2940, 0, 1140), "color": Color(0.6, 0.75, 0.85)},
	{"id": "flower", "name": "Flower", "name_bn": "ফুল", "price": 8,
		"pos": Vector3(2860, 0, 1260), "color": Color(1.0, 0.45, 0.65)},
]
const SWING_POS := Vector3(-1800, 0, 1800)
const BALL_START := Vector3(-1788, 0, 1792)
const GOAL_POS := Vector3(-1768, 0, 1792)
const VIEW_POS := Vector3(500, 0, -3400)
const FISH_TYPES := [
	["Rohu", "রুই", 1.2], ["Catla", "কাতলা", 2.4], ["Hilsa", "ইলিশ", 0.9],
	["Tilapia", "তেলাপিয়া", 0.6], ["Pabda", "পাবদা", 0.4],
]
const FISH_WAIT_MIN_MS := 3000
const FISH_WAIT_MAX_MS := 6000
const FISH_BITE_WINDOW_MS := 5000

var world: Node = null
var player: Player = null
var hud: HUD = null
var missions: Missions = null
var terrain: Terrain3DData = null

# --- activity state (saved) ---
var fish_caught := 0
var fish_total_kg := 0.0
var last_catch := ""
var market_bought := {"mango": 0, "fish": 0, "flower": 0}
var swing_pushes := 0
var goals_scored := 0
var kicks_taken := 0
var photos_taken := 0

# --- runtime state (not saved) ---
var _fish_state := "idle" # idle / waiting / bite
var _fish_bite_at_ms := 0
var _fish_wait_until_ms := 0
var _bobber: MeshInstance3D = null
var _bobber2: MeshInstance3D = null
var _rod_line: MeshInstance3D = null
var _splash: MeshInstance3D = null
var _splash_t := 0.0
var _swing_amp := 0.0
var _swing_phase := 0.0
var _swing_seat: Node3D = null
var _swing_pivot: Node3D = null
var _ball: MeshInstance3D = null
var _ball_flying := false
var _ball_t := 0.0
var _ball_from := Vector3.ZERO
var _ball_to := Vector3.ZERO
var _ball_y0 := 0.0
var _photo_pending := false
var _photo_frames := 0
var _clouds_hidden: Node3D = null
var _rng := RandomNumberGenerator.new()

func setup(p_world: Node, p_player: Player, p_hud: HUD, p_missions: Missions, p_terrain: Terrain3DData) -> void:
	world = p_world
	player = p_player
	hud = p_hud
	missions = p_missions
	terrain = p_terrain
	_rng.seed = 20261211
	_build_all()
	print("ACTIVITIES: built — fishing, bazaar x3, playground, viewpoint")

func _gy(x: float, z: float) -> float:
	if world != null and world.has_method("ground_height"):
		return world.ground_height(x, z)
	return 0.0

func _mat(color: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func _box(size: Vector3, pos: Vector3, color: Color, parent: Node3D, rough: float = 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(color, rough)
	mi.position = pos
	parent.add_child(mi)
	return mi

func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	mi.mesh = cm
	mi.material_override = _mat(color)
	mi.position = pos
	parent.add_child(mi)
	return mi

func _sphere(r: float, pos: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = _mat(color, 0.6)
	mi.position = pos
	parent.add_child(mi)
	return mi

# Gold disc on the ground marking an interactable spot.
func _ring(pos: Vector3, radius: float, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.08
	mi.mesh = cm
	var m := _mat(Color(1.0, 0.84, 0.3), 0.4)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.84, 0.3)
	m.emission_energy_multiplier = 0.6
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.1, 0)
	parent.add_child(mi)

func _sign(text: String, pos: Vector3, parent: Node3D, size: int = 48) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	# v1.0.0 Update 2 Part B: signs were 96 px / 0.02 (≈1.9 m
	# tall text) and two-label pairs overlapped into an unreadable
	# jumble from the approach (fishing + playground shots). One
	# label per spot now (use "\n" for the second line), ~0.5 m
	# tall letters. The 64 px / 0.015 round was still too wide —
	# the one-line market sign spanned ~28 m (v100_u2b_bazaar.png)
	# — so market signs are two lines now as well.
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.outline_size = 12
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.position = pos
	parent.add_child(l)
	return l

func _build_all() -> void:
	_build_fishing()
	_build_market()
	_build_playground()
	_build_viewpoint()

# Deck height along the pier: gentle slope 1.95 m at the beach
# end (z=2900) to 2.55 m at the sea end (z=3070), so the player
# walks up the entry ramp onto it instead of facing a step.
func _pier_deck_y(z: float) -> float:
	return 1.95 + (z - 2900.0) * (0.6 / 170.0)

# --- 1. FISHING -------------------------------------------------------
func _build_fishing() -> void:
	var root := Node3D.new()
	root.name = "FishingPier"
	add_child(root)
	# Pier: 170 m from the beach (z 2900, ground 1.73) out past the
	# sandbar (z 3050, ground 1.10) to deep water (z 3070, ground
	# about -0.5; waterline is z ~2990, measured by probe_u2_heights).
	# The FIRST pier ended at z 2832 on dry sand (ground 1.98) —
	# the bobber floated over sand, not sea (v100_u2_fishing.png).
	# Deck slopes gently (see _pier_deck_y); cross-slats read as
	# planks; an entry ramp lets the player walk on without jumping.
	var px := FISH_SPOT.x
	var z0 := 2900.0
	var z1 := 3070.0
	var zc := (z0 + z1) * 0.5
	var deck_rot := Vector3(deg_to_rad(-0.2), 0, 0)
	var deck := _box(Vector3(2.4, 0.25, z1 - z0), Vector3(px, 2.25, zc), Color(0.55, 0.38, 0.2), root)
	deck.rotation = deck_rot
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(px, 2.25, zc)
	body.rotation = deck_rot
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 0.25, z1 - z0)
	shape.shape = bs
	body.add_child(shape)
	root.add_child(body)
	# Entry ramp: sand (z 2893, y ~1.7) up to the deck start.
	var ramp := _box(Vector3(2.4, 0.12, 8), Vector3(px, 1.85, 2896.5), Color(0.5, 0.34, 0.18), root)
	ramp.rotation_degrees = Vector3(-2.0, 0, 0)
	var rbody := StaticBody3D.new()
	rbody.collision_layer = 1
	rbody.collision_mask = 0
	rbody.position = Vector3(px, 1.85, 2896.5)
	rbody.rotation_degrees = Vector3(-2.0, 0, 0)
	var rshape := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(2.4, 0.12, 8)
	rshape.shape = rbs
	rbody.add_child(rshape)
	root.add_child(rbody)
	# Cross-slats (planks) every 4 m along the deck.
	var z := z0 + 2.0
	while z < z1:
		var slat := _box(Vector3(2.4, 0.05, 0.5), Vector3(px, _pier_deck_y(z) + 0.15, z), Color(0.48, 0.32, 0.17), root)
		slat.rotation = deck_rot
		z += 4.0
	# Rail posts + rails along both sides (gap at the fishing end).
	for side in [-1.0, 1.0]:
		var rz := z0 + 4.0
		while rz < z1 - 6.0:
			_box(Vector3(0.12, 1.0, 0.12), Vector3(px + side * 1.1, _pier_deck_y(rz) + 0.6, rz), Color(0.45, 0.3, 0.16), root)
			rz += 12.0
		var rail := _box(Vector3(0.1, 0.08, z1 - z0 - 12.0), Vector3(px + side * 1.1, _pier_deck_y(zc) + 1.1, zc), Color(0.45, 0.3, 0.16), root)
		rail.rotation = deck_rot
	# Support posts into the water / sand.
	var pz := z0 + 6.0
	while pz <= z1:
		for side in [-1.0, 1.0]:
			var gy: float = _gy(px + side * 1.0, pz)
			var h: float = _pier_deck_y(pz) - gy + 0.5
			_cyl(0.12, 0.12, h, Vector3(px + side * 1.0, gy + h * 0.5, pz), Color(0.4, 0.27, 0.14), root)
		pz += 12.0
	# Fishing rod leaning on the end rail.
	var rod := _cyl(0.03, 0.05, 3.2, Vector3(px + 0.9, _pier_deck_y(FISH_SPOT.z) + 1.4, FISH_SPOT.z + 0.5), Color(0.35, 0.2, 0.1), root)
	rod.rotation_degrees = Vector3(28, 0, -18)
	# Bobber (hidden until cast) + splash disc (hidden until bite).
	_bobber = _sphere(0.18, Vector3(FISH_BOBBER.x, 0.35, FISH_BOBBER.z), Color(1.0, 0.2, 0.2), root)
	_bobber.visible = false
	_bobber2 = _sphere(0.13, Vector3(FISH_BOBBER.x, 0.18, FISH_BOBBER.z), Color(1, 1, 1), root)
	_bobber2.visible = false
	_splash = MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 0.55
	scm.bottom_radius = 0.55
	scm.height = 0.06
	_splash.mesh = scm
	_splash.material_override = _mat(Color(0.8, 0.95, 1.0), 0.3)
	_splash.position = Vector3(FISH_BOBBER.x, 0.25, FISH_BOBBER.z)
	_splash.visible = false
	root.add_child(_splash)
	_ring(Vector3(px, _pier_deck_y(FISH_SPOT.z) + 0.2, FISH_SPOT.z), 1.2, root)
	_sign("🎣 FISHING — press E to cast\nমাছ ধরা • +5 gold per catch", Vector3(px, _pier_deck_y(FISH_SPOT.z) + 2.8, FISH_SPOT.z), root)

# --- 2. BAZAAR --------------------------------------------------------
func _build_market() -> void:
	var root := Node3D.new()
	root.name = "Bazaar"
	add_child(root)
	for stall in MARKET_STALLS:
		var pos: Vector3 = stall["pos"]
		var gy: float = _gy(pos.x, pos.z)
		var col: Color = stall["color"]
		# Goods table in front of the existing stall GLB.
		_box(Vector3(2.2, 0.12, 1.1), Vector3(pos.x, gy + 0.95, pos.z + 2.2), Color(0.5, 0.34, 0.18), root)
		for side in [-1.0, 1.0]:
			_box(Vector3(0.12, 0.95, 0.12), Vector3(pos.x + side * 1.0, gy + 0.48, pos.z + 2.2), Color(0.4, 0.27, 0.14), root)
		# Goods on the table: 6 pieces in a row.
		for i in 6:
			var gx: float = pos.x - 0.8 + float(i) * 0.32
			if String(stall["id"]) == "fish":
				_box(Vector3(0.28, 0.12, 0.5), Vector3(gx, gy + 1.08, pos.z + 2.2), col, root)
			else:
				_sphere(0.16, Vector3(gx, gy + 1.15, pos.z + 2.2), col, root)
		# Price board on a post.
		_box(Vector3(0.1, 1.6, 0.1), Vector3(pos.x + 1.6, gy + 0.8, pos.z + 2.2), Color(0.4, 0.27, 0.14), root)
		_ring(Vector3(pos.x, gy + 0.2, pos.z + 2.2), 1.4, root)
		_sign("%s • %s — %d gold\npress E to buy" % [String(stall["name"]), String(stall["name_bn"]), int(stall["price"])],
			Vector3(pos.x, gy + 2.6, pos.z + 2.2), root)

# --- 3. PLAYGROUND ----------------------------------------------------
func _build_playground() -> void:
	var root := Node3D.new()
	root.name = "Playground"
	add_child(root)
	var gy: float = _gy(SWING_POS.x, SWING_POS.z)
	# Swing set: A-frame posts + top bar, seat hangs from a pivot so
	# _process can swing it by rotating the pivot.
	for side in [-1.0, 1.0]:
		var leg1 := _box(Vector3(0.14, 3.4, 0.14), Vector3(SWING_POS.x + side * 1.1, gy + 1.7, SWING_POS.z - 0.7), Color(0.7, 0.2, 0.2), root)
		leg1.rotation_degrees = Vector3(12, 0, 0)
		var leg2 := _box(Vector3(0.14, 3.4, 0.14), Vector3(SWING_POS.x + side * 1.1, gy + 1.7, SWING_POS.z + 0.7), Color(0.7, 0.2, 0.2), root)
		leg2.rotation_degrees = Vector3(-12, 0, 0)
	_box(Vector3(2.6, 0.14, 0.14), Vector3(SWING_POS.x, gy + 3.1, SWING_POS.z), Color(0.75, 0.25, 0.25), root)
	_swing_pivot = Node3D.new()
	_swing_pivot.position = Vector3(SWING_POS.x, gy + 3.05, SWING_POS.z)
	root.add_child(_swing_pivot)
	for side in [-1.0, 1.0]:
		_cyl(0.02, 0.02, 1.9, Vector3(side * 0.45, -0.95, 0), Color(0.15, 0.15, 0.15), _swing_pivot)
	_swing_seat = _box(Vector3(1.0, 0.08, 0.45), Vector3(0, -1.9, 0), Color(0.2, 0.45, 0.9), _swing_pivot)
	_ring(Vector3(SWING_POS.x, gy + 0.2, SWING_POS.z + 2.6), 1.3, root)
	_sign("🛝 SWING — press E to push!", Vector3(SWING_POS.x, gy + 4.0, SWING_POS.z), root)
	# Football + goal: white posts + crossbar, net implied by the
	# back frame. Ball is scripted (no physics body) so a kick is
	# deterministic even at VM frame rates.
	var ggy: float = _gy(GOAL_POS.x, GOAL_POS.z)
	for side in [-1.0, 1.0]:
		_cyl(0.09, 0.09, 2.4, Vector3(GOAL_POS.x, ggy + 1.2, GOAL_POS.z + side * 2.0), Color(1, 1, 1), root)
	_cyl(0.09, 0.09, 4.2, Vector3(GOAL_POS.x, ggy + 2.4, GOAL_POS.z), Color(1, 1, 1), root).rotation_degrees = Vector3(90, 0, 0)
	var bgy: float = _gy(BALL_START.x, BALL_START.z)
	_ball = _sphere(0.35, Vector3(BALL_START.x, bgy + 0.35, BALL_START.z), Color(1, 1, 1), root)
	# Black patches ON the ball (children of the ball, so they fly
	# with it when it is kicked — siblings would stay floating at
	# the kick spot).
	for off in [Vector3(0.3, 0.1, 0.1), Vector3(-0.2, 0.25, -0.2), Vector3(0.0, -0.1, 0.32)]:
		var patch := MeshInstance3D.new()
		var psm := SphereMesh.new()
		psm.radius = 0.12
		psm.height = 0.24
		patch.mesh = psm
		patch.material_override = _mat(Color(0.1, 0.1, 0.1), 0.6)
		patch.position = off
		_ball.add_child(patch)
	_ring(Vector3(BALL_START.x, bgy + 0.2, BALL_START.z), 1.0, root)
	# One label, two lines: the old separate "Goal = +3 gold" sign
	# at the goal overlapped the football sign from the approach
	# (v100_u2_playground.png).
	_sign("⚽ FOOTBALL — press E to kick!\nGoal = +3 gold • গোল!", Vector3(BALL_START.x, bgy + 2.8, BALL_START.z - 1.5), root)

# --- 4. VIEWPOINT -----------------------------------------------------
func _build_viewpoint() -> void:
	var root := Node3D.new()
	root.name = "Viewpoint"
	add_child(root)
	var gy: float = _gy(VIEW_POS.x, VIEW_POS.z)
	# Stone circle: 8 low stones around a gold ring.
	for i in 8:
		var a := float(i) * TAU / 8.0
		var sx := VIEW_POS.x + cos(a) * 3.0
		var sz := VIEW_POS.z + sin(a) * 3.0
		var sy: float = _gy(sx, sz)
		_box(Vector3(0.7, 0.5, 0.7), Vector3(sx, sy + 0.25, sz), Color(0.55, 0.55, 0.58), root)
	_ring(Vector3(VIEW_POS.x, gy + 0.2, VIEW_POS.z), 2.0, root)
	_sign("📷 VIEWPOINT — press E for a photo\nপুরো দুনিয়া দেখা যায়! • +2 gold", Vector3(VIEW_POS.x, gy + 3.0, VIEW_POS.z), root)

# --- INTERACTION ------------------------------------------------------
func _toast(msg: String) -> void:
	if hud != null:
		hud.show_toast(msg)
	print("ACTIVITIES: ", msg)

func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Called from Missions.try_interact() when no NPC is in range.
# Returns true when an activity handled the press.
func try_interact() -> bool:
	if player == null:
		return false
	var pp := player.global_position
	# Fishing (pier end).
	if _xz_dist(pp, FISH_SPOT) < 5.0:
		_fish_interact()
		return true
	# Market stalls.
	for stall in MARKET_STALLS:
		if _xz_dist(pp, Vector3(stall["pos"])) < 4.0 or _xz_dist(pp, Vector3(stall["pos"]) + Vector3(0, 0, 2.2)) < 3.5:
			_buy(stall)
			return true
	# Swing (push spot in front of the frame).
	if _xz_dist(pp, SWING_POS + Vector3(0, 0, 2.6)) < 4.0:
		_push_swing()
		return true
	# Football.
	if _xz_dist(pp, _ball.global_position) < 3.5 and not _ball_flying:
		_kick_ball()
		return true
	# Viewpoint.
	if _xz_dist(pp, VIEW_POS) < 5.0:
		_take_photo()
		return true
	return false

func _fish_interact() -> void:
	match _fish_state:
		"idle":
			_fish_state = "waiting"
			var wait_ms := _rng.randi_range(FISH_WAIT_MIN_MS, FISH_WAIT_MAX_MS)
			_fish_wait_until_ms = Time.get_ticks_msec() + wait_ms
			_bobber.visible = true
			_bobber2.visible = true
			_toast("🎣 Cast! Wait for the bite… (watch the red bobber)")
		"waiting":
			# Too eager — scared the fish away.
			_fish_state = "idle"
			_bobber.visible = false
			_bobber2.visible = false
			_toast("Too soon! The fish got away — cast again.")
		"bite":
			var f: Array = FISH_TYPES[_rng.randi_range(0, FISH_TYPES.size() - 1)]
			var kg := float(f[2]) * _rng.randf_range(0.8, 1.6)
			fish_caught += 1
			fish_total_kg += kg
			last_catch = "%s %.1f kg" % [String(f[0]), kg]
			if missions != null:
				missions.gold += 5
			_fish_state = "idle"
			_bobber.visible = false
			_bobber2.visible = false
			_splash.visible = false
			_toast("🐟 Caught %s (%.1f kg)! +5 gold • মাছ ধরলে!" % [String(f[0]), kg])

func _buy(stall: Dictionary) -> void:
	var price := int(stall["price"])
	var id := String(stall["id"])
	if missions == null:
		_toast("Shop is closed (no mission state).")
		return
	if missions.gold < price:
		_toast("Need %d gold for %s — you have %d. Finish missions to earn gold!" % [price, String(stall["name"]), missions.gold])
		return
	missions.gold -= price
	market_bought[id] = int(market_bought[id]) + 1
	_toast("🛍️ Bought %s (−%d gold). You own %d • %s" % [String(stall["name"]), price, int(market_bought[id]), String(stall["name_bn"])])

func _push_swing() -> void:
	swing_pushes += 1
	_swing_amp = minf(_swing_amp + 0.18, 0.85)
	if _swing_amp > 0.6:
		_toast("🛝 Wheee! The swing is flying high! (push %d)" % swing_pushes)
	else:
		_toast("🛝 Push! The swing goes higher… (push %d)" % swing_pushes)

func _kick_ball() -> void:
	kicks_taken += 1
	_ball_flying = true
	_ball_t = 0.0
	_ball_from = _ball.global_position
	# Aim at the goal mouth with a little spread; the probe kicks
	# from straight in front, so it scores.
	var spread := _rng.randf_range(-1.2, 1.2)
	_ball_to = Vector3(GOAL_POS.x + 0.5, _gy(GOAL_POS.x, GOAL_POS.z) + 0.35, GOAL_POS.z + spread)
	_ball_y0 = _ball_from.y
	_toast("⚽ Kicked! Watch the ball…")

func _take_photo() -> void:
	# Aim the player SOUTH (yaw PI) at the valley vista before the
	# capture. The first photos faced north (yaw 0) into the snow
	# slope behind the summit and came out as a pale blur
	# (v100_u2_photo_1.png, both takes) even after the cloud fix —
	# the summit's north side is a rising snow wall, not a view.
	# ROOT CAUSE (found by the photo-lag experiment): setting
	# player.yaw does NOT turn the camera — Player applies yaw to
	# rotation.y only in spawn_at() and _apply_look() (player.gd).
	# The compass read the yaw var (S 180°) while the camera kept
	# facing north (yaw 0), up the 70-degree ridge — the ridge
	# passes through the frame within 1-2 m of the camera, so the
	# frame was ~100% sky. _apply_look() is the fix.
	if player != null:
		player.yaw = PI
		player.pitch = -0.15
		player._apply_look()
	# Hide the drifting cloud billboards for the snapshot. The
	# clouds are BILLBOARDS (world.gd: billboard_mode ENABLED,
	# 500-950 m wide, 170-320 m tall, alpha 0.85) — any cloud within
	# a few hundred metres of the 569 m summit turns to face the
	# camera and whites the frame out (the south-facing photo was
	# STILL a blur, stddev 0.16). The vista photo is the activity's
	# postcard, so the capture hides them for its 2 frames and
	# restores them right after. Normal play still has clouds.
	if world != null:
		_clouds_hidden = world.get_node_or_null("Clouds") as Node3D
		if _clouds_hidden != null:
			_clouds_hidden.visible = false
	_photo_pending = true
	_photo_frames = 0
	_toast("📷 Say cheese! Taking your photo…")

func _do_photo_capture() -> void:
	photos_taken += 1
	var img := get_viewport().get_texture().get_image()
	var path := "res://screenshots/v100_u2_photo_%d.png" % photos_taken
	var err := img.save_png(path)
	if _clouds_hidden != null:
		_clouds_hidden.visible = true
		_clouds_hidden = null
	if missions != null:
		missions.gold += 2
	_toast("📷 Photo saved! +2 gold (photo %d)" % photos_taken)
	print("ACTIVITIES: photo saved ", path, " err=", err, " size=", img.get_size())

# Test hook: force the bite immediately (probe use).
func debug_force_bite() -> void:
	if _fish_state == "waiting":
		_fish_state = "bite"
		_fish_bite_at_ms = Time.get_ticks_msec()
		_splash.visible = true
		_splash_t = 0.0

func _process(delta: float) -> void:
	# Fishing: waiting -> bite on wall time; bite window expires.
	var now := Time.get_ticks_msec()
	if _fish_state == "waiting" and now >= _fish_wait_until_ms:
		_fish_state = "bite"
		_fish_bite_at_ms = now
		_splash.visible = true
		_splash_t = 0.0
		_toast("❗ BITE! Press E NOW to reel it in!")
	if _fish_state == "bite" and now - _fish_bite_at_ms > FISH_BITE_WINDOW_MS:
		_fish_state = "idle"
		_bobber.visible = false
		_bobber2.visible = false
		_splash.visible = false
		_toast("The fish got away… cast again!")
	# Bobber bobs on the waves while waiting.
	if _bobber != null and _bobber.visible:
		_bobber.position.y = 0.35 + 0.08 * sin(Time.get_ticks_msec() / 350.0)
		_bobber2.position.y = 0.18 + 0.08 * sin(Time.get_ticks_msec() / 350.0)
	# Splash ring expands + fades on a bite.
	if _splash != null and _splash.visible:
		_splash_t += delta
		var k := clampf(_splash_t / 0.9, 0.0, 1.0)
		_splash.scale = Vector3(1.0 + k * 2.2, 1.0, 1.0 + k * 2.2)
		if k >= 1.0:
			_splash.visible = false
	# Swing: gentle decay, driven by push amplitude.
	if _swing_pivot != null:
		_swing_phase += delta * 2.2
		_swing_amp = maxf(_swing_amp * (1.0 - delta * 0.05), 0.03 if swing_pushes > 0 else 0.0)
		_swing_pivot.rotation.x = sin(_swing_phase) * _swing_amp
	# Ball flight: 1.2 s parabola, then goal check + reset.
	if _ball_flying and _ball != null:
		_ball_t += delta
		var k := clampf(_ball_t / 1.2, 0.0, 1.0)
		var pos: Vector3 = _ball_from.lerp(_ball_to, k)
		pos.y = lerpf(_ball_y0, _ball_to.y, k) + 4.0 * k * (1.0 - k) * 2.0
		_ball.position = pos
		if k >= 1.0:
			_ball_flying = false
			var scored := absf(_ball_to.z - GOAL_POS.z) < 2.0
			if scored:
				goals_scored += 1
				if missions != null:
					missions.gold += 3
				_toast("⚽ GOAL! +3 gold • গোল! (goals: %d)" % goals_scored)
			else:
				_toast("So close — the ball missed the goal!")
			# Ball back to the kick spot for the next try.
			_ball.position = Vector3(BALL_START.x, _gy(BALL_START.x, BALL_START.z) + 0.35, BALL_START.z)
	# Photo: wait 2 frames after the press so the flash toast is
	# gone and the frame is clean, then capture.
	if _photo_pending:
		_photo_frames += 1
		if _photo_frames >= 2:
			_photo_pending = false
			_do_photo_capture()

func save_state() -> Dictionary:
	return {
		"fish_caught": fish_caught,
		"fish_total_kg": fish_total_kg,
		"last_catch": last_catch,
		"market_bought": market_bought,
		"swing_pushes": swing_pushes,
		"goals_scored": goals_scored,
		"kicks_taken": kicks_taken,
		"photos_taken": photos_taken,
	}

func load_state(s: Dictionary) -> void:
	if s.is_empty():
		return
	fish_caught = int(s.get("fish_caught", 0))
	fish_total_kg = float(s.get("fish_total_kg", 0.0))
	last_catch = String(s.get("last_catch", ""))
	var mb: Dictionary = s.get("market_bought", {})
	for k in mb:
		market_bought[k] = int(mb[k])
	swing_pushes = int(s.get("swing_pushes", 0))
	goals_scored = int(s.get("goals_scored", 0))
	kicks_taken = int(s.get("kicks_taken", 0))
	photos_taken = int(s.get("photos_taken", 0))
