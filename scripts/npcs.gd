# RAKIB OPEN WORLD — NPCs from REAL Sketchfab character models (v0.2)
# 10 downloaded GLBs in res://assets/npcs/ (see CREDITS.md for authors).
# Each model is scaled to a human height (~1.8 m, child 1.25 m, granny 1.6 m),
# recentred so its feet sit at y=0, snapped to terrain height, with a name
# Label3D above the head and a gold "!" quest mark when it is the current
# mission target. NPCs idle-bob gently and turn to face the player when near.
# Honest caveats (do not hide): the fisherman is only 344 tris — very
# blocky, used as-is as a simple placeholder; the village woman model has
# minimal clothing, so a Godot-made sari overlay (torso + long skirt, no
# headscarf so her hair shows) is added over her before she is shown;
# the hiker's T-pose is fixed by lowering his shoulders (Mixamo rig);
# the guard's T-pose was fixed in v0.3 by re-weighting his GLB directly
# in Python (low_poly_queenskings_guard_fixed.glb: 5,206 verts re-weighted
# so the body's arms follow the shoulder bones; see TEST_REPORT §v0.3.0)
# and lowering his shoulders at runtime; the granny plays her one animation.
class_name NPCBuilder
extends Node3D

const NPC_DIR := "res://assets/npcs/"

# name, role, file, pos, target height (m), extras, lines (BN + EN)
const NPC_DEFS := [
	["Rahim", "City Guard", "low_poly_queenskings_guard_fixed.glb", Vector3(10, 0, 1020), 1.8, "",
		["আসসালামু আলাইকুম! আমি রহিম, শহরের প্রহরী। Welcome to the City!",
		"শহরের রাস্তা ধরে সোজা যান — দোকান, মসজিদ আর স্কুল সব এখানেই। The market, mosque and school are all down this road.",
		"মিশন: আমার সঙ্গে কথা বললেই প্রথম মিশন শেষ হবে! Talk to me to finish the first mission."]],
	["Karim", "Shopkeeper", "the_noble_craftsman.glb", Vector3(300, 0, 1520), 1.8, "",
		["স্বাগতম! আমি করিম, বাজারের দোকানদার। Welcome to my shop!",
		"এই পার্সেলটা গ্রামের জামাল কৃষককে পৌঁছে দিন। Please take this parcel to Jamal the farmer in the Village.",
		"জামাল থাকে গ্রামের মাঠের ধারে, খড়ের গাদার কাছে। Jamal is by the village fields, near the hay bales."]],
	["Amina", "Village Woman", "simple_low-poly_woman_villager.glb", Vector3(2880, 0, 1180), 1.7, "sari",
		["আমি আমিনা। গ্রামে স্বাগতম! I'm Amina — welcome to the Village!",
		"কূয়োর পাশে বাজার বসে, আর জঙ্গলে ভেষজ পাওয়া যায়। The market is by the well, and herbs grow in the Jungle.",
		"পাহাড়ের চূড়া থেকে পুরো মানচিত্র দেখা যায়! From the mountain peak you can see the whole map!"]],
	["Sakib", "Village Man", "desi_villager.glb", Vector3(2600, 0, 800), 1.8, "",
		["আমি সাকিব। Hello, traveller!",
		"নদীর উপর সেতু দিয়ে গেলে সমুদ্রের ধারে বাতিঘর পাবেন। Cross the bridge to reach the lighthouse on the coast.",
		"জঙ্গলের অভিযাত্রী আরিফ ভেষজ চেনে — ওকে খুঁজুন। Arif the jungle explorer knows the herbs — find him."]],
	["Jamal", "Farmer", "low_poly_farmer_man.glb", Vector3(2700, 0, 500), 1.8, "",
		["আমি জামাল, এই মাঠের কৃষক। I'm Jamal, the farmer of these fields.",
		"পার্সেল এনেছেন? ধন্যবাদ! Did you bring the parcel? Thank you!",
		"ফসল ভালো হলে বাজারে বিক্রি করি। A good harvest goes to the market."]],
	["Rafiq", "Fisherman", "fisherman_low_poly.glb", Vector3(-1800, 0, 2850), 1.8, "rod",
		["আমি রফিক, মাছ ধরি এই সাগরে। I'm Rafiq, I fish this sea.",
		"বাতিঘরটা ওই দিকে — সন্ধ্যায় আলো জ্বলে। The lighthouse is that way — its light shines at dusk.",
		"নৌকা ভেসে যায়, মাছ আসে — এটাই জীবন! Boats drift, fish come — that's life!"]],
	["Tenzing", "Mountaineer", "hiker.glb", Vector3(0, 0, -1750), 1.8, "",
		["আমি তেনজিং। পাহাড়ের পাদদেশে স্বাগতম! I'm Tenzing — welcome to the mountain base!",
		"চূড়া ওই উপরে — (500, -3400) দিকে উঠলেই পুরো দুনিয়া দেখা যায়! The peak is up there — climb towards it and you see everything!",
		"সাবধানে উঠবেন, বরফ পিছল! Careful climbing, the snow is slippery!"]],
	["Arif", "Jungle Explorer", "the_adventurer.glb", Vector3(-2500, 0, -1000), 1.8, "",
		["আমি আরিফ, জঙ্গলের অভিযাত্রী। I'm Arif, the jungle explorer.",
		"এই জঙ্গলে ৫টি ভেষজ লুকিয়ে আছে — সবুজ আলো দেখলেই বুঝবেন। Five herbs hide in this jungle — look for the green glow.",
		"বাঁশ আর কলাগাছের মাঝে খুঁজুন। Search between the bamboo and banana trees."]],
	["Rafi", "Village Child", "low-poly_cartoon_boy_character.glb", Vector3(2750, 0, 900), 1.25, "",
		["আমি রাফি! আমি গ্রামের ছেলে! I'm Rafi, the village boy!",
		"বাজারে অনেক মজার জিনিস আছে — কূয়োর পাশে যান! The market has fun things — go by the well!",
		"পাহাড়ে উঠতে চাইলে তেনজিং চাচাকে জিজ্ঞেস করুন। Ask uncle Tenzing if you want to climb the mountain!"]],
	["Dadi", "Village Elder", "old_village_granny.glb", Vector3(2930, 0, 1240), 1.6, "",
		["আমি দাদি, গ্রামের বড়ো। I'm Dadi, the village elder — the granny of this village.",
		"বাজারের দিনে সবাই কূয়োর পাশে জড়ো হয়। On market day everyone gathers by the well.",
		"বাতিঘরের আলো নাবিকদের পথ দেখায় — যুবকালে আমিও দেখেছি। The lighthouse light guides sailors — I watched it in my youth too."]],
]

var terrain: Terrain3DData
var player: Player
var npcs: Array[Dictionary] = []
var _mats: Dictionary = {}
var _time := 0.0

# v0.7.0 W3 — CITY LIFE: generic pedestrians walking the city
# sidewalks. They reuse 3 of the existing NPC GLB bodies (no new
# downloads); they are ADDITIONAL people — the 10 named quest NPCs
# above are untouched (positions, dialogue, missions).
# Bodies chosen deliberately: the village-woman file is NOT reused
# (it needs the sari overlay) and the fisherman is too blocky.
# v0.7.0 FINAL VERIFIER: the_adventurer.glb and
# the_noble_craftsman.glb were REMOVED from this list — both are
# DIORAMAS (the craftsman is a blacksmith scene: man + anvil +
# hammers + a second figure), and as pedestrians they walk the
# streets as a floating anvil + overlapping figures (caught in
# screenshots/pedestrians.png, run 3). Only single-person bodies
# may be pedestrians.
const PEDESTRIAN_FILES := [
	["desi_villager.glb", 1.78],
	["low_poly_farmer_man.glb", 1.8],
	["low-poly_cartoon_boy_character.glb", 1.25],
]
# Walkers per quality preset (Low/Med/High/Ultra), set by the HUD.
const PEDESTRIAN_COUNTS := [8, 14, 20, 28]
# v0.8.0 W1 — respawn-storm fix. The old code spawned a walker on a
# RANDOM corner of a RANDOM block near the player, then respawned it
# whenever it was >420 m from the player. A block corner can be ~950 m
# from the player, so a fresh spawn often respawned on the very next
# frame, and the re-pick could fail again: 36 respawns at build and
# 32 in the first 2 frames after one teleport (probe v0.8.0, pre-fix).
# The guarantee now: every (re)spawn lands on the loop corner NEAREST
# the player (<=300 m), and the respawn distance (800 m) exceeds the
# farthest a walker can ever get while walking its own loop
# (300 + 284*sqrt(2) ~= 702 m), so a fresh spawn can NEVER re-trigger.
# A per-walker 5 s respawn cooldown makes a storm structurally
# impossible even if the player teleports repeatedly.
const PED_RESPAWN_DIST := 800.0 # farther than this from the player: respawn near the city
const PED_SPAWN_MAX_DIST := 300.0 # (re)spawn corner must be within this of the player
const PED_RESPAWN_COOLDOWN := 5.0 # sim-seconds between respawns of the same walker
var pedestrians: Array[Dictionary] = []
var _ped_root: Node3D = null
var _ped_target_count := 20
var _ped_respawns := 0
var _ped_repaths := 0 # stuck walkers re-pathed to the next waypoint (not respawned)

# v0.9.0 Update 2 — BEACH LIFE: 6 real Sketchfab people from
# sess-3765608656 (see CREDITS.md), copied to res://assets/npcs/.
# They live on the beach around ZoneLogic.beach_point() (-1800, 2800):
# walkers stroll the sand, the boy runs, one man sits facing the sea,
# and two volleyball players play ball over a net. At night the beach
# empties (people go home — see set_time_of_day).
# name, role, file, pos, target height (m), behaviour
const BEACH_DEFS := [
	# v0.9.0 Update 4 Part A: the group is TIGHT around the
	# volleyball court (-1750,2880) instead of spread over 580 m
	# (Maya was at (-2050,2720), Arman at (-1500,2900) — from any
	# one viewpoint the others were distant dots, and the Update 3
	# verifier's beach frames showed an empty beach). Now all five
	# are within ~150 m of the court, so one frame from the shore
	# shows several people at readable size. Walkers still roam
	# their loops (r=130 m walk / 90 m run) — the group stays
	# near the shore, it does not stand still in a row.
	["Maya", "Beach Walker", "woman_walking.glb", Vector3(-1860, 0, 2830), 1.7, "walk"],
	["Arman", "Beach Stroller", "male_character_ps1.glb", Vector3(-1680, 0, 2920), 1.8, "walk"],
	["Nusrat", "Beach Girl", "low_poly_african_girl.glb", Vector3(-1850, 0, 2950), 1.65, "walk"],
	["Tanvir", "Beach Boy", "child_base_model.glb", Vector3(-1650, 0, 2820), 1.25, "run"],
	["Kalam", "Beach Sitter", "man_sitting.glb", Vector3(-1900, 0, 2980), 1.8, "sit"],
]
const VOLLEYBALL_FILE := "volleyball_player.glb"
const VOLLEYBALL_COURT := Vector3(-1750, 0, 2880)
var beach: Array[Dictionary] = []
var _beach_root: Node3D = null
var _volley_a: Node3D = null
var _volley_b: Node3D = null
var _volley_ball: MeshInstance3D = null
var _volley_t := 0.0

# v0.9.0 Update 2 — DAILY LIFE: where each named NPC goes at night.
# Quest-critical NPCs (Karim/Arif/Rahim) stay at their posts 24 h so
# missions always work; Rafiq stays fishing at the coast at night
# (someone is always doing something). Everyone else walks home at
# dusk and back at dawn. Offsets are from their day post.
const HOME_OFFSETS := {
	"Amina": Vector3(45, 0, 55), "Sakib": Vector3(-50, 0, 40),
	"Jamal": Vector3(60, 0, -30), "Tenzing": Vector3(-40, 0, 60),
	"Rafi": Vector3(30, 0, -45), "Dadi": Vector3(-35, 0, 50),
}
var _is_night := false

# v0.9.0 Update 2 — NIGHT DANGER: wild stalkers that approach the
# player after dark. Darkened pedestrian bodies + glowing red eyes.
# They keep ~7 m and circle; a flashlight drives them back; if one
# reaches 4 m it attacks (player loses 10 health, stalker is knocked
# back to 16 m). They vanish at dawn (clear_night_stalkers).
const STALKER_FILES := [
	["desi_villager.glb", 1.78],
	["low_poly_farmer_man.glb", 1.8],
	["low-poly_cartoon_boy_character.glb", 1.25],
]
const STALKER_APPROACH_SPEED := 2.3
const STALKER_FLEE_SPEED := 3.5
const STALKER_ATTACK_DIST := 4.0
var stalkers: Array[Dictionary] = []
var _stalker_root: Node3D = null

func build(p_terrain: Terrain3DData, p_player: Player) -> Node3D:
	terrain = p_terrain
	player = p_player
	var root := Node3D.new()
	root.name = "NPCs"
	for d in NPC_DEFS:
		var pos: Vector3 = d[3]
		var h := terrain.get_height(Vector3(pos.x, 0, pos.z))
		if is_nan(h):
			h = 12.0
		pos.y = h
		var npc := _build_npc(d, pos)
		if npc == null:
			print("NPC: FAILED to load ", d[2], " for ", d[0])
			continue
		root.add_child(npc)
		# v0.9.0 Update 2 — daily life: each named NPC gets a home
		# position (post + HOME_OFFSETS, terrain-snapped) and a daily
		# mode ("post" / "to_home" / "home" / "to_post"). Quest NPCs
		# and the night fisherman have no home entry (stay at post).
		var home_pos := pos
		if HOME_OFFSETS.has(String(d[0])):
			var off: Vector3 = HOME_OFFSETS[String(d[0])]
			home_pos = pos + off
			var hh := terrain.get_height(Vector3(home_pos.x, 0, home_pos.z))
			home_pos.y = 12.0 if is_nan(hh) else hh
		npcs.append({"node": npc, "holder": npc.get_meta("holder"), "name": String(d[0]), "role": String(d[1]), "pos": pos, "lines": d[6], "base_y": pos.y, "phase": randf() * TAU, "home": home_pos, "mode": "post", "daily_target": pos})
		print("NPC: ", d[0], " (", d[1], ", ", d[2], ") at ", pos, " zone=", ZoneLogic.zone_name(ZoneLogic.zone_at(pos.x, pos.z, h)))
	# v0.7.0 W3: city pedestrians (additional people, not quest NPCs).
	_ped_root = Node3D.new()
	_ped_root.name = "Pedestrians"
	root.add_child(_ped_root)
	_spawn_pedestrians(_ped_target_count)
	print("NPC: pedestrians spawned=", pedestrians.size())
	# v0.9.0 Update 2: beach life (6 real Sketchfab people).
	_beach_root = Node3D.new()
	_beach_root.name = "BeachPeople"
	root.add_child(_beach_root)
	_spawn_beach()
	print("NPC: beach people spawned=", beach.size())
	return root

func npc_by_name(n: String) -> Dictionary:
	for npc in npcs:
		if String(npc["name"]) == n:
			return npc
	return {}

# v0.9.0 Update 3 (W4): chunk streaming for NPCs. The ChunkStreamer
# calls this whenever the loaded chunk set changes. NPCs are NOT
# freed per chunk (quest state, daily-life mode and pedestrian
# waypoints must survive) — far NPCs are hidden instead, which also
# stops their walking: _update_pedestrians skips invisible walkers
# and the named-NPC bob/turn below skips hidden ones. Daily-life
# walking (to_home / to_post) still runs while hidden, so NPCs reach
# home / post on time. The night rule composes with streaming:
# pedestrians stay hidden at night except the first 3, beach people
# are gated by _beach_root (see set_time_of_day). Returns
# {"visible": n, "hidden": n} for the probe log.
const STREAM_CHUNK := 1000.0

static func _chunk_of(pos: Vector3) -> Vector2i:
	return Vector2i(
		clampi(int(floor((pos.x + 4000.0) / STREAM_CHUNK)), 0, 7),
		clampi(int(floor((pos.z + 4000.0) / STREAM_CHUNK)), 0, 7))

func apply_chunk_visibility(loaded: Dictionary) -> Dictionary:
	var visible := 0
	var hidden := 0
	for npc in npcs:
		var node: Node3D = npc["node"]
		if not is_instance_valid(node):
			continue
		var sv: bool = loaded.has(_chunk_of(node.global_position))
		npc["stream_visible"] = sv
		node.visible = sv
		if sv:
			visible += 1
		else:
			hidden += 1
	for i in pedestrians.size():
		var ped: Dictionary = pedestrians[i]
		var pnode: Node3D = ped["node"]
		if not is_instance_valid(pnode):
			continue
		var psv: bool = loaded.has(_chunk_of(pnode.global_position))
		ped["stream_visible"] = psv
		pnode.visible = psv and (not _is_night or i < 3)
		if pnode.visible:
			visible += 1
		else:
			hidden += 1
	for b in beach:
		var bnode: Node3D = b["node"]
		if not is_instance_valid(bnode):
			continue
		var bsv: bool = loaded.has(_chunk_of(bnode.global_position))
		b["stream_visible"] = bsv
		bnode.visible = bsv # _beach_root.visible gates night for the whole group
		if bsv:
			visible += 1
		else:
			hidden += 1
	return {"visible": visible, "hidden": hidden}

func _mat(col: Color) -> StandardMaterial3D:
	var key := str(col)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.9
	_mats[key] = m
	return m

# Load a GLB, scale it to target_h metres tall, recentre XZ + feet at y=0.
# Returns the holder Node3D (scaled), or null on failure.
# Centring uses the AVERAGE of per-mesh AABB centres (robust: the min/max
# box is inflated by rotated long parts and far-flung diorama props).
# The two diorama files exclude their environment meshes so the PERSON
# (not the set) defines the fit. The boy file has a 0.01-scale FBX
# ancestor that shrinks the rendered figure to 3.5 cm — reset it and retry.
func _load_model(file: String, target_h: float) -> Node3D:
	var packed: PackedScene = load(NPC_DIR + file)
	if packed == null:
		return null
	var inst: Node = packed.instantiate()
	var holder := Node3D.new()
	holder.add_child(inst)
	var excl: Array[String] = []
	if file == "the_noble_craftsman.glb" or file == "the_adventurer.glb":
		excl = ["Plane"]
	if file == "the_adventurer.glb":
		excl.append("Cylinder009")
	var fit := _fit(inst, holder, excl)
	if fit.size.y < 0.2:
		print("NPC: ", file, " degenerate h=", fit.size.y, " — resetting 0.01 ancestor scale")
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			for ch in cur.get_children():
				stack.append(ch)
			var n3 := cur as Node3D
			if n3 != null and n3.scale.is_equal_approx(Vector3(0.01, 0.01, 0.01)):
				n3.scale = Vector3.ONE
				print("NPC: reset scale on ", cur.name)
		fit = _fit(inst, holder, excl)
	if fit.size.y < 0.05:
		print("NPC: degenerate height in ", file)
		holder.queue_free()
		return null
	var sc: float = target_h / fit.size.y
	inst.position = Vector3(-fit.position.x, -fit.position.y, -fit.position.z)
	holder.scale = Vector3.ONE * sc
	print("NPC: model ", file, " raw_h=", snappedf(fit.size.y, 0.01), " scale=", snappedf(sc, 0.01), " centre=", fit.position)
	return holder

# AABB whose position = (avg mesh-centre x, min-y feet, avg mesh-centre z)
# and size.y = full vertical extent, computed from LOCAL transforms
# (composing the chain from the holder down — no scene-tree frames needed).
# Environment meshes are excluded by name prefix.
func _fit(inst: Node, holder: Node3D, excl: Array[String]) -> AABB:
	var mn := Vector3(1e9, 1e9, 1e9)
	var mx := Vector3(-1e9, -1e9, -1e9)
	var cx := 0.0
	var cz := 0.0
	var n := 0
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var skip := false
		for p in excl:
			if String(mi.name).begins_with(p):
				skip = true
				break
		if skip:
			continue
		# compose the local transform chain from the holder to this mesh
		var xf := Transform3D.IDENTITY
		var node: Node = mi
		while node != holder and node != null:
			var n3 := node as Node3D
			if n3 != null:
				xf = n3.transform * xf
			node = node.get_parent()
		var ab := mi.mesh.get_aabb()
		var lmn := Vector3(1e9, 1e9, 1e9)
		var lmx := Vector3(-1e9, -1e9, -1e9)
		for corner in [ab.position, ab.position + Vector3(ab.size.x, 0, 0),
				ab.position + Vector3(0, ab.size.y, 0), ab.position + Vector3(0, 0, ab.size.z),
				ab.position + Vector3(ab.size.x, ab.size.y, 0), ab.position + Vector3(ab.size.x, 0, ab.size.z),
				ab.position + Vector3(0, ab.size.y, ab.size.z), ab.position + ab.size]:
			var p: Vector3 = xf * corner
			lmn = Vector3(minf(lmn.x, p.x), minf(lmn.y, p.y), minf(lmn.z, p.z))
			lmx = Vector3(maxf(lmx.x, p.x), maxf(lmx.y, p.y), maxf(lmx.z, p.z))
		mn = Vector3(minf(mn.x, lmn.x), minf(mn.y, lmn.y), minf(mn.z, lmn.z))
		mx = Vector3(maxf(mx.x, lmx.x), maxf(mx.y, lmx.y), maxf(mx.z, lmx.z))
		cx += (lmn.x + lmx.x) * 0.5
		cz += (lmn.z + lmx.z) * 0.5
		n += 1
	if n == 0:
		return AABB(Vector3.ZERO, Vector3.ZERO)
	return AABB(Vector3(cx / n, mn.y, cz / n), Vector3(0, mx.y - mn.y, 0))

# T-pose fix for the Mixamo hiker: lower his shoulders so his arms hang
# at his sides. The pose must be COMPOSED (pose = rest * R — setting the
# rotation alone replaces the rest orientation) and set while the
# skeleton is inside the scene tree (the rendering server only picks up
# in-tree poses), so this runs on the first _process frame, not at build.
func _fix_tpose(holder: Node3D) -> void:
	var sk := holder.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	for bi in sk.get_bone_count():
		var bn := sk.get_bone_name(bi)
		var rest: Transform3D = sk.get_bone_rest(bi)
		if bn.contains("mixamorig_LeftShoulder") or bn.contains("mixamorig_RightShoulder"):
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(1, 0, 0), 1.35), rest.origin))
			print("NPC: lowered shoulder ", bn, " on ", holder.get_parent().name if holder.get_parent() != null else "?")
		# v0.3: Queen's Guard — lower his shoulders so his arms hang at his
		# sides (RotZ, because his rig's arm axis is Z). Works only because
		# the fixed GLB re-weighted the body mesh to the arm bones.
		elif bn == "Shoulder.l_17":
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), -1.35), rest.origin))
			print("NPC: lowered guard shoulder ", bn)
		elif bn == "Shoulder.r_29":
			sk.set_bone_pose(bi, Transform3D(rest.basis * Basis(Vector3(0, 0, 1), 1.35), rest.origin))
			print("NPC: lowered guard shoulder ", bn)

func _build_npc(d: Array, pos: Vector3) -> Node3D:
	var holder := _load_model(String(d[2]), float(d[4]))
	if holder == null:
		return null
	var root := Node3D.new()
	root.name = "NPC_" + String(d[0])
	root.position = pos
	root.rotation.y = randf() * TAU
	root.add_child(holder)
	root.set_meta("holder", holder)
	var target_h: float = d[4]
	# Extras
	if String(d[5]) == "sari":
		# Modesty overlay for the village woman model (minimal clothing in
		# the source file): a slim sari-coloured torso + long skirt, made in
		# Godot. No headscarf — her pink hair stays visible. This is a
		# simple cover, not a retexture of the model.
		var torso := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.45, 0.6, 0.3)
		torso.mesh = tb
		torso.position = Vector3(0, target_h * 0.66, 0)
		torso.material_override = _mat(Color(0.75, 0.2, 0.35))
		root.add_child(torso)
		var skirt := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.34
		cm.height = target_h * 0.45
		skirt.mesh = cm
		skirt.position = Vector3(0, target_h * 0.26, 0)
		skirt.material_override = _mat(Color(0.85, 0.3, 0.45))
		root.add_child(skirt)
	elif String(d[5]) == "rod":
		# Simple fishing rod for the blocky fisherman (344 tris, placeholder).
		var rod := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.02
		rc.bottom_radius = 0.035
		rc.height = 2.2
		rod.mesh = rc
		rod.position = Vector3(0.45, 1.3, 0.15)
		rod.rotation = Vector3(0.6, 0, -0.5)
		rod.material_override = _mat(Color(0.35, 0.22, 0.12))
		root.add_child(rod)
	# name label above the head (billboard)
	# v0.4: smaller (was font 96 / pixel 0.0035 — "Rahim • City Guard"
	# spanned ~3 m and got cut by the lamp post) and higher, so it reads
	# as a name tag, not a banner.
	var label := Label3D.new()
	label.name = "NameLabel"
	label.text = String(d[0]) + " • " + String(d[1])
	label.position = Vector3(0, target_h + 0.75, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 80
	label.pixel_size = 0.0026
	label.modulate = Color(1.0, 0.9, 0.5)
	label.outline_size = 12
	label.outline_modulate = Color(0, 0, 0, 0.9)
	root.add_child(label)
	# gold "!" quest mark (hidden unless this NPC is the current target)
	var qm := Label3D.new()
	qm.name = "QuestMark"
	qm.text = "!"
	qm.position = Vector3(0, target_h + 1.05, 0)
	qm.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	qm.font_size = 128
	qm.pixel_size = 0.004
	qm.modulate = Color(1.0, 0.8, 0.15)
	qm.outline_size = 16
	qm.outline_modulate = Color(0, 0, 0, 0.9)
	qm.visible = false
	root.add_child(qm)
	# v0.9.0 Update 2 — Karim's shop sign: OPEN by day, CLOSED at
	# night (toggled by set_time_of_day). Karim himself stays at his
	# post 24 h so his quest dialogue always works.
	if String(d[0]) == "Karim":
		var sign := Label3D.new()
		sign.name = "ShopSign"
		sign.text = "OPEN"
		sign.position = Vector3(0, target_h + 1.55, 0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.font_size = 64
		sign.pixel_size = 0.0026
		sign.modulate = Color(0.4, 1.0, 0.5)
		sign.outline_size = 10
		sign.outline_modulate = Color(0, 0, 0, 0.9)
		root.add_child(sign)
	return root

func set_quest_target(npc_name: String) -> void:
	for npc in npcs:
		var qm: Label3D = (npc["node"] as Node3D).get_node("QuestMark")
		qm.visible = String(npc["name"]) == npc_name

var _poses_applied := false

# ---------------- v0.7.0 W3: pedestrians ----------------
# A walker loops the sidewalk perimeter of one city block (roads are
# on the 300 m grid: NS roads x=-900..900, EW roads z=0..2400; the
# loop runs 8 m inside the block edge, i.e. on the sidewalk). At a
# corner it sometimes waits 1-3 s, like a person pausing. Walkers
# that end up far from the player respawn on a block near the player
# (clamped inside the city), so the streets around the player always
# have people and the city never pays for walkers nobody can see.
# v0.8.0 W1: the returned loop is ROTATED so loop[0] is the corner
# NEAREST `near`, and the block is chosen so that corner is within
# PED_SPAWN_MAX_DIST of `near` (retries, best-of-N fallback). Callers
# spawn/respawn at loop[0], which is what makes the no-storm
# guarantee hold: a fresh spawn is never beyond PED_RESPAWN_DIST.
func _random_block_loop(near: Vector2) -> Array:
	var best_loop: Array = []
	var best_d := 1e9
	for attempt in 8:
		var bx := -900.0 + float(randi() % 7) * 300.0
		var bz := float(randi() % 8) * 300.0
		# Bias the block toward `near` (the player-clamped city point):
		# pick from the 3x3 blocks around it when it is inside the city.
		if near.x >= -900.0 and near.x <= 900.0 and near.y >= 0.0 and near.y <= 2400.0:
			var gx := clampf(floor((near.x + 900.0) / 300.0), 0.0, 6.0) * 300.0 - 900.0
			var gz := clampf(floor(near.y / 300.0), 0.0, 7.0) * 300.0
			bx = clampf(gx + float(randi() % 3 - 1) * 300.0, -900.0, 600.0)
			bz = clampf(gz + float(randi() % 3 - 1) * 300.0, 0.0, 2100.0)
		var loop: Array = []
		for corner in [Vector2(bx + 8, bz + 8), Vector2(bx + 292, bz + 8),
				Vector2(bx + 292, bz + 292), Vector2(bx + 8, bz + 292)]:
			var h := terrain.get_height(Vector3(corner.x, 0, corner.y))
			if is_nan(h):
				h = 12.0
			loop.append(Vector3(corner.x, h, corner.y))
		# nearest corner of this block to `near`
		var ni := 0
		var nd := 1e9
		for i in loop.size():
			var c: Vector3 = loop[i]
			var d := Vector2(c.x - near.x, c.z - near.y).length()
			if d < nd:
				nd = d
				ni = i
		if nd < best_d:
			best_d = nd
			# rotate so loop[0] is the nearest corner
			best_loop = []
			for k in loop.size():
				best_loop.append(loop[(ni + k) % loop.size()])
		if best_d <= PED_SPAWN_MAX_DIST:
			break
	return best_loop

func _near_city_point() -> Vector2:
	if player == null:
		return Vector2(0, 1200)
	return Vector2(clampf(player.global_position.x, -900.0, 900.0),
		clampf(player.global_position.z, 0.0, 2400.0))

func _spawn_one_pedestrian() -> void:
	if _ped_root == null or terrain == null:
		return
	var f: Array = PEDESTRIAN_FILES[randi() % PEDESTRIAN_FILES.size()]
	var height: float = float(f[1]) * randf_range(0.92, 1.03)
	var holder := _load_model(String(f[0]), height)
	if holder == null:
		return
	var loop := _random_block_loop(_near_city_point())
	# v0.8.0 W1: loop[0] is the corner nearest the player (guaranteed
	# within PED_SPAWN_MAX_DIST), so the walker starts walking from
	# there instead of a random corner that could be ~950 m away.
	var start: Vector3 = loop[0]
	var root := Node3D.new()
	root.name = "Pedestrian_%d" % pedestrians.size()
	root.position = start
	root.rotation.y = randf() * TAU
	root.add_child(holder)
	_ped_root.add_child(root)
	pedestrians.append({"node": root, "holder": holder, "file": String(f[0]),
		"waypoints": loop, "wp_idx": 0,
		"speed": randf_range(1.0, 2.0), "wait_t": 0.0, "bob": randf() * TAU,
		"respawn_t": -100.0, "stuck_t": 0.0, "stuck_anchor": Vector2(start.x, start.z)})

func _spawn_pedestrians(n: int) -> void:
	for i in n:
		_spawn_one_pedestrian()

# HUD calls this when the quality preset changes (Low 8 / Med 14 /
# High 20 / Ultra 28 walkers). Spawning more reuses the same bodies;
# removing frees from the end of the list.
func set_pedestrian_count(n: int) -> void:
	_ped_target_count = clampi(n, 0, 40)
	if _ped_root == null:
		return
	while pedestrians.size() < _ped_target_count:
		_spawn_one_pedestrian()
	while pedestrians.size() > _ped_target_count:
		var ped: Dictionary = pedestrians.pop_back()
		(ped["node"] as Node3D).queue_free()
	print("NPC: pedestrians=", pedestrians.size(), " (target ", _ped_target_count, ")")

func pedestrian_count() -> int:
	return pedestrians.size()

func pedestrian_respawns() -> int:
	return _ped_respawns

func pedestrian_repaths() -> int:
	return _ped_repaths

# Probe/screenshot helper: positions + speeds of the walkers.
func pedestrian_debug() -> Array:
	var out: Array = []
	for ped in pedestrians:
		var node: Node3D = ped["node"]
		out.append({"pos": node.global_position, "speed": float(ped["speed"]),
			"wp": int(ped["wp_idx"]), "wait": float(ped["wait_t"]),
			"file": String(ped["file"]), "respawns": _ped_respawns, "repaths": _ped_repaths})
	return out

# ---------------- v0.9.0 Update 2: beach life ----------------
# A beach point is usable when the terrain is above the water (h >=
# 1.0 m). Points that fall in the sea are nudged toward the beach
# centre (-1800, 2700) until they are on sand (max 6 tries).
func _beach_point(x: float, z: float) -> Vector3:
	var p := Vector3(x, 0, z)
	for i in 6:
		var h := terrain.get_height(p)
		if not is_nan(h) and h >= 1.0:
			p.y = h
			return p
		p = p.lerp(Vector3(-1800, 0, 2700), 0.4)
	var h := terrain.get_height(p)
	p.y = 12.0 if is_nan(h) else h
	return p

func _spawn_beach() -> void:
	if _beach_root == null or terrain == null:
		return
	for d in BEACH_DEFS:
		var holder := _load_model(String(d[2]), float(d[4]))
		if holder == null:
			print("NPC: BEACH FAILED to load ", d[2], " for ", d[0])
			continue
		var start_pos: Vector3 = d[3]
		var start: Vector3 = _beach_point(start_pos.x, start_pos.z)
		var root := Node3D.new()
		root.name = "Beach_" + String(d[0])
		root.position = start
		# sitter faces the sea (south-west); walkers face along the shore
		root.rotation.y = 2.36 if String(d[5]) == "sit" else randf() * TAU
		root.add_child(holder)
		_beach_root.add_child(root)
		# name label (same style as quest NPCs, smaller)
		var label := Label3D.new()
		label.text = String(d[0]) + " • " + String(d[1])
		label.position = Vector3(0, float(d[4]) + 0.6, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 64
		label.pixel_size = 0.0026
		label.modulate = Color(1.0, 0.9, 0.5)
		label.outline_size = 10
		label.outline_modulate = Color(0, 0, 0, 0.9)
		root.add_child(label)
		# walkers loop the sand around their start point; the sitter stays
		var loop: Array = []
		if String(d[5]) != "sit":
			var r := 130.0 if String(d[5]) == "walk" else 90.0
			for off in [Vector3(-r, 0, -60), Vector3(r, 0, -40),
					Vector3(r * 0.7, 0, 80), Vector3(-r * 0.8, 0, 60)]:
				loop.append(_beach_point(start.x + off.x, start.z + off.z))
		beach.append({"node": root, "holder": holder, "name": String(d[0]),
			"role": String(d[1]), "behaviour": String(d[5]), "pos": start,
			"waypoints": loop, "wp_idx": 0,
			"speed": 3.5 if String(d[5]) == "run" else randf_range(1.1, 1.7),
			"wait_t": 0.0, "bob": randf() * TAU, "base_y": start.y})
		print("NPC: beach ", d[0], " (", d[1], ", ", d[2], ") at ", start)
	# volleyball court: two players + net + ball
	var court := _beach_point(VOLLEYBALL_COURT.x, VOLLEYBALL_COURT.z)
	for side in [-1, 1]:
		var holder := _load_model(VOLLEYBALL_FILE, 1.8)
		if holder == null:
			print("NPC: BEACH FAILED to load volleyball player")
			continue
		var root := Node3D.new()
		root.name = "Beach_Volley_%d" % side
		var vp := court + Vector3(5.0 * float(side), 0, 0)
		var hh := terrain.get_height(vp)
		vp.y = 12.0 if is_nan(hh) else hh
		root.position = vp
		root.rotation.y = PI * 0.5 * float(-side) # face each other across the net
		root.add_child(holder)
		_beach_root.add_child(root)
		if side < 0:
			_volley_a = root
		else:
			_volley_b = root
		beach.append({"node": root, "holder": holder, "name": "Volley_%d" % side,
			"role": "Volleyball Player", "behaviour": "volley", "pos": vp,
			"waypoints": [], "wp_idx": 0, "speed": 0.0,
			"wait_t": 0.0, "bob": 0.0, "base_y": vp.y})
	# net: two poles + a thin top band across the court (along Z)
	for side in [-1, 1]:
		var pole := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.06
		pc.bottom_radius = 0.06
		pc.height = 2.4
		pole.mesh = pc
		pole.position = court + Vector3(0, 1.2, 3.0 * float(side))
		pole.material_override = _mat(Color(0.9, 0.9, 0.9))
		_beach_root.add_child(pole)
	var band := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.06, 0.9, 6.0)
	band.mesh = bb
	band.position = court + Vector3(0, 2.0, 0)
	band.material_override = _mat(Color(0.95, 0.95, 0.95))
	_beach_root.add_child(band)
	# the ball: white sphere, arcs between the two players
	_volley_ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	_volley_ball.mesh = sm
	_volley_ball.material_override = _mat(Color(1.0, 1.0, 1.0))
	_volley_ball.position = court + Vector3(0, 2.0, 0)
	_beach_root.add_child(_volley_ball)
	print("NPC: volleyball court at ", court)

func beach_count() -> int:
	return beach.size()

func beach_debug() -> Array:
	var out: Array = []
	for b in beach:
		var node: Node3D = b["node"]
		out.append({"name": String(b["name"]), "behaviour": String(b["behaviour"]),
			"pos": node.global_position})
	return out

func _update_beach(delta: float) -> void:
	if _beach_root == null or not _beach_root.visible or terrain == null:
		return
	for b in beach:
		var node: Node3D = b["node"]
		if not is_instance_valid(node):
			continue
		# v0.9.0 Update 3 (W4): stream-hidden beach people do not bob
		# or walk — they are kilometres away.
		if not node.visible:
			continue
		var behaviour := String(b["behaviour"])
		if behaviour == "sit" or behaviour == "volley":
			# sitter: gentle bob, facing the sea. Players: hop when the
			# ball is on their side (see ball update below).
			b["bob"] = float(b["bob"]) + delta * 1.2
			node.position.y = float(b["base_y"]) + sin(float(b["bob"])) * 0.02
			continue
		if float(b["wait_t"]) > 0.0:
			b["wait_t"] = float(b["wait_t"]) - delta
			continue
		var wps: Array = b["waypoints"]
		if wps.is_empty():
			continue
		var target: Vector3 = wps[int(b["wp_idx"])]
		var d := Vector2(target.x - node.position.x, target.z - node.position.z)
		var dist := d.length()
		if dist < 2.0:
			b["wp_idx"] = (int(b["wp_idx"]) + 1) % wps.size()
			if randf() < 0.3:
				b["wait_t"] = randf_range(1.0, 4.0)
			continue
		var dir := d / dist
		var step: float = float(b["speed"]) * delta
		node.position.x += dir.x * step
		node.position.z += dir.y * step
		var h := terrain.get_height(node.position)
		var base_y := 12.0 if is_nan(h) else h
		b["base_y"] = base_y
		b["bob"] = float(b["bob"]) + delta * float(b["speed"]) * 3.0
		node.position.y = base_y + absf(sin(float(b["bob"]))) * 0.06
		var target_yaw := atan2(-dir.x, -dir.y)
		node.rotation.y = lerp_angle(node.rotation.y, target_yaw, delta * 6.0)
	# volleyball: the ball arcs between the two players (0 -> 1 -> 0),
	# the player on the receiving side hops as it arrives.
	if _volley_a != null and _volley_b != null and _volley_ball != null:
		_volley_t += delta * 0.55
		var t := absf(fposmod(_volley_t, 2.0) - 1.0)
		var a: Vector3 = _volley_a.position
		var c: Vector3 = _volley_b.position
		var bp: Vector3 = a.lerp(c, t)
		bp.y = lerpf(a.y, c.y, t) + 1.2 + sin(t * PI) * 2.2
		_volley_ball.position = bp
		if t < 0.25:
			_volley_a.position.y = a.y + absf(sin(_time * 6.0)) * 0.25
		if t > 0.75:
			_volley_b.position.y = c.y + absf(sin(_time * 6.0)) * 0.25

# ---------------- v0.9.0 Update 2: daily life ----------------
# Called by DayNight when the night state flips. Named NPCs walk
# home at dusk and back at dawn (quest NPCs Karim/Arif/Rahim stay at
# their posts so missions always work; Rafiq keeps fishing at night).
# Karim's shop sign flips OPEN/CLOSED; city pedestrians thin out to
# 3 night walkers; the beach empties for the night.
func set_time_of_day(hour: float, p_is_night: bool) -> void:
	_is_night = p_is_night
	for npc in npcs:
		var n: String = npc["name"]
		if n in ["Karim", "Arif", "Rahim", "Rafiq"]:
			continue
		if p_is_night and String(npc["mode"]) == "post":
			npc["mode"] = "to_home"
			npc["daily_target"] = npc["home"]
		elif not p_is_night and String(npc["mode"]) == "home":
			npc["mode"] = "to_post"
			npc["daily_target"] = npc["pos"]
	var karim := npc_by_name("Karim")
	if not karim.is_empty():
		var sign := (karim["node"] as Node3D).get_node_or_null("ShopSign") as Label3D
		if sign != null:
			sign.text = "CLOSED" if p_is_night else "OPEN"
			sign.modulate = Color(1.0, 0.35, 0.3) if p_is_night else Color(0.4, 1.0, 0.5)
	for i in pedestrians.size():
		var ped: Dictionary = pedestrians[i]
		# v0.9.0 Update 3 (W4): compose the night rule with chunk
		# streaming — a walker is visible only if its chunk is
		# loaded AND (it is day, or it is one of the first 3).
		(ped["node"] as Node3D).visible = bool(ped.get("stream_visible", true)) and ((not p_is_night) or i < 3)
	if _beach_root != null:
		_beach_root.visible = not p_is_night
	print("NPC: time_of_day hour=", snappedf(hour, 0.1), " night=", p_is_night)

func is_night() -> bool:
	return _is_night

# ---------------- v0.9.0 Update 2: night stalkers ----------------
func _darken(holder: Node3D) -> void:
	var dark := _mat(Color(0.06, 0.06, 0.09))
	var stack: Array[Node] = [holder]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		var mi := cur as MeshInstance3D
		if mi != null:
			mi.material_override = dark

func _add_eyes(root: Node3D, height: float) -> void:
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.1, 0.05)
	for side in [-1, 1]:
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		eye.mesh = sm
		eye.material_override = eye_mat
		eye.position = Vector3(0.07 * float(side), height * 0.93, -0.16)
		root.add_child(eye)

func spawn_night_stalkers() -> void:
	if player == null or terrain == null:
		return
	if not stalkers.is_empty():
		return
	if _stalker_root == null:
		_stalker_root = Node3D.new()
		_stalker_root.name = "NightStalkers"
		add_child(_stalker_root)
	var pp := player.global_position
	for i in 3:
		var f: Array = STALKER_FILES[i % STALKER_FILES.size()]
		var holder := _load_model(String(f[0]), float(f[1]))
		if holder == null:
			continue
		var pos := Vector3.ZERO
		var ok := false
		for attempt in 6:
			var ang := randf() * TAU
			var dist := randf_range(60.0, 90.0)
			pos = Vector3(pp.x + cos(ang) * dist, 0, pp.z + sin(ang) * dist)
			var h := terrain.get_height(pos)
			if not is_nan(h) and h >= 0.5:
				pos.y = h
				ok = true
				break
		if not ok:
			holder.queue_free()
			continue
		_darken(holder)
		var root := Node3D.new()
		root.name = "Stalker_%d" % i
		root.position = pos
		root.add_child(holder)
		_add_eyes(root, float(f[1]))
		_stalker_root.add_child(root)
		stalkers.append({"node": root, "holder": holder, "attack_t": 0.0, "fleeing": false, "base_y": pos.y})
		print("NPC: night stalker spawned at ", pos)
	print("NPC: night stalkers active=", stalkers.size())

func clear_night_stalkers() -> void:
	for s in stalkers:
		var node: Node3D = s["node"]
		if is_instance_valid(node):
			node.queue_free()
	stalkers.clear()
	print("NPC: night stalkers cleared")

func stalker_count() -> int:
	return stalkers.size()

func stalkers_active() -> bool:
	return not stalkers.is_empty()

func nearest_stalker_dist() -> float:
	if stalkers.is_empty() or player == null:
		return -1.0
	var best := 1e9
	for s in stalkers:
		var node: Node3D = s["node"]
		if not is_instance_valid(node):
			continue
		best = minf(best, Vector2(node.position.x - player.global_position.x,
			node.position.z - player.global_position.z).length())
	return best if best < 1e8 else -1.0

func _update_stalkers(delta: float) -> void:
	if stalkers.is_empty() or player == null or terrain == null:
		return
	var pp := player.global_position
	var flashlight := false
	if player != null:
		flashlight = bool(player.get("flashlight_on"))
	for s in stalkers:
		var node: Node3D = s["node"]
		if not is_instance_valid(node):
			continue
		var d := Vector2(pp.x - node.position.x, pp.z - node.position.z)
		var dist := d.length()
		if dist < 0.1:
			continue
		var dir := d / dist
		var yaw := atan2(-dir.x, -dir.y)
		# Flashlight scares a stalker into a real retreat: once it is
		# lit within 45 m it flees until it is 70 m away (a plain
		# radius check made it hover exactly on the boundary instead
		# of retreating — caught by the probe, 2026-12-10).
		var fleeing := bool(s.get("fleeing", false))
		if flashlight and dist < 45.0:
			fleeing = true
		if fleeing:
			node.position.x -= dir.x * STALKER_FLEE_SPEED * delta
			node.position.z -= dir.y * STALKER_FLEE_SPEED * delta
			node.rotation.y = lerp_angle(node.rotation.y, yaw + PI, delta * 6.0)
			s["attack_t"] = 0.0
			if dist > 70.0:
				fleeing = false
			s["fleeing"] = fleeing
		elif dist > 7.5:
			node.position.x += dir.x * STALKER_APPROACH_SPEED * delta
			node.position.z += dir.y * STALKER_APPROACH_SPEED * delta
			node.rotation.y = lerp_angle(node.rotation.y, yaw, delta * 6.0)
			s["attack_t"] = 0.0
		else:
			# circle the player at ~7 m, menacing
			var perp := Vector2(-dir.y, dir.x)
			node.position.x += perp.x * 1.2 * delta
			node.position.z += perp.y * 1.2 * delta
			node.rotation.y = lerp_angle(node.rotation.y, yaw, delta * 6.0)
		if dist < STALKER_ATTACK_DIST:
			s["attack_t"] = float(s["attack_t"]) + delta
			if float(s["attack_t"]) > 2.0:
				s["attack_t"] = 0.0
				player.health = maxf(0.0, player.health - 10.0)
				# knocked back to 16 m
				node.position.x = pp.x - dir.x * 16.0
				node.position.z = pp.z - dir.y * 16.0
				print("NPC: stalker attacked! player health=", player.health)
		var h := terrain.get_height(node.position)
		node.position.y = 12.0 if is_nan(h) else h

func _update_pedestrians(delta: float) -> void:
	if _ped_root == null or terrain == null:
		return
	var pp := Vector2.ZERO
	if player != null:
		pp = Vector2(player.global_position.x, player.global_position.z)
	for ped in pedestrians:
		var node: Node3D = ped["node"]
		if not is_instance_valid(node):
			continue
		# v0.9.0 Update 2: night walkers hidden by set_time_of_day
		# ("gone home") do not walk or respawn while invisible.
		if not node.visible:
			continue
		# Respawn if the player has walked far away from this walker.
		# v0.8.0 W1: cooldown + guaranteed-near placement (see
		# _random_block_loop) make a respawn storm impossible: a fresh
		# spawn is never beyond PED_RESPAWN_DIST, and a walker can
		# respawn at most once per PED_RESPAWN_COOLDOWN sim-seconds.
		if player != null:
			var dd := Vector2(node.position.x - pp.x, node.position.z - pp.y).length()
			if dd > PED_RESPAWN_DIST and _time - float(ped["respawn_t"]) >= PED_RESPAWN_COOLDOWN:
				var loop := _random_block_loop(_near_city_point())
				ped["waypoints"] = loop
				ped["wp_idx"] = 0
				ped["stuck_t"] = 0.0
				ped["stuck_anchor"] = Vector2(loop[0].x, loop[0].z)
				ped["respawn_t"] = _time
				node.position = loop[0]
				_ped_respawns += 1
				continue
		if float(ped["wait_t"]) > 0.0:
			ped["wait_t"] = float(ped["wait_t"]) - delta
			ped["stuck_t"] = 0.0
			ped["stuck_anchor"] = Vector2(node.position.x, node.position.z)
			continue
		var wps: Array = ped["waypoints"]
		var target: Vector3 = wps[int(ped["wp_idx"])]
		var d := Vector2(target.x - node.position.x, target.z - node.position.z)
		var dist := d.length()
		if dist < 1.5:
			ped["wp_idx"] = (int(ped["wp_idx"]) + 1) % wps.size()
			ped["stuck_t"] = 0.0
			ped["stuck_anchor"] = Vector2(node.position.x, node.position.z)
			if randf() < 0.25:
				ped["wait_t"] = randf_range(1.0, 3.0)
			continue
		# v0.8.0 W1 — stuck detection: if the walker has barely moved
		# (<0.5 m) in 5 sim-seconds while it has a target and is not
		# waiting, skip that waypoint (re-path) instead of standing
		# there forever or respawning. The check compares against a
		# position snapshot from 5 s ago, NOT per-frame progress, so
		# tiny headless deltas can never false-trigger it. Walkers
		# have no physics bodies so true stuck should not happen;
		# this is the safety net, and it counts repaths so a probe
		# can see it fire.
		ped["stuck_t"] = float(ped["stuck_t"]) + delta
		if float(ped["stuck_t"]) >= 5.0:
			var anchor: Vector2 = ped["stuck_anchor"]
			var moved := Vector2(node.position.x - anchor.x, node.position.z - anchor.y).length()
			ped["stuck_t"] = 0.0
			ped["stuck_anchor"] = Vector2(node.position.x, node.position.z)
			if moved < 0.5:
				ped["wp_idx"] = (int(ped["wp_idx"]) + 1) % wps.size()
				_ped_repaths += 1
				continue
		var dir := d / dist
		var step: float = float(ped["speed"]) * delta
		node.position.x += dir.x * step
		node.position.z += dir.y * step
		var h := terrain.get_height(node.position)
		var base_y := 12.0 if is_nan(h) else h
		ped["bob"] = float(ped["bob"]) + delta * float(ped["speed"]) * 3.0
		node.position.y = base_y + sin(float(ped["bob"])) * 0.03
		var target_yaw := atan2(-dir.x, -dir.y)
		node.rotation.y = lerp_angle(node.rotation.y, target_yaw, delta * 6.0)

func _process(delta: float) -> void:
	_time += delta
	# First frame in the tree: apply the T-pose fix and start any model
	# animation (granny). Poses only reach the renderer when set in-tree.
	if not _poses_applied:
		_poses_applied = true
		for npc in npcs:
			var holder: Node3D = npc.get("holder")
			if holder == null:
				continue
			_fix_tpose(holder)
			var ap := holder.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap != null and not ap.get_animation_list().is_empty():
				ap.play(ap.get_animation_list()[0])
				print("NPC: ", npc["name"], " playing anim ", ap.get_animation_list()[0])
	if player == null:
		return
	_update_pedestrians(delta)
	_update_beach(delta)
	_update_stalkers(delta)
	var pp := player.global_position
	for npc in npcs:
		var node: Node3D = npc["node"]
		# v0.9.0 Update 2 — daily life: walk home at dusk, back at dawn.
		var mode := String(npc.get("mode", "post"))
		if mode == "to_home" or mode == "to_post":
			var target: Vector3 = npc["daily_target"]
			var d2 := Vector2(target.x - node.position.x, target.z - node.position.z)
			var dist2 := d2.length()
			if dist2 < 1.0:
				npc["mode"] = "home" if mode == "to_home" else "post"
				var hy := terrain.get_height(node.position)
				npc["base_y"] = 12.0 if is_nan(hy) else hy
			else:
				var dir2 := d2 / dist2
				node.position.x += dir2.x * 2.5 * delta
				node.position.z += dir2.y * 2.5 * delta
				var h2 := terrain.get_height(node.position)
				node.position.y = 12.0 if is_nan(h2) else h2
				node.rotation.y = lerp_angle(node.rotation.y, atan2(-dir2.x, -dir2.y), delta * 6.0)
				continue
		# v0.9.0 Update 3 (W4): stream-hidden NPCs do not bob or turn
		# to face the player — they are far away. Daily-life walking
		# above still runs while hidden, so they reach home on time.
		if not bool(npc.get("stream_visible", true)):
			continue
		# gentle idle bob
		node.position.y = float(npc["base_y"]) + sin(_time * 1.4 + float(npc["phase"])) * 0.03
		# face the player when near
		var d := Vector2(pp.x - node.position.x, pp.z - node.position.z)
		if d.length() < 14.0 and d.length() > 0.1:
			var target_yaw := atan2(-d.x, -d.y)
			node.rotation.y = lerp_angle(node.rotation.y, target_yaw, delta * 4.0)
