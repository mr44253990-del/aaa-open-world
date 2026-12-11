# RAKIB OPEN WORLD — missions + objective system (v0.9.0 Update 2)
# 300 missions, sequential (locked / active / done). HUD tracker shows the
# current mission + progress; a gold beacon + Label3D marks the objective in
# the world and a gold dot marks it on the minimap. Rewards refill HP/ST.
# Progress saves into user://save.cfg via SaveSystem.
class_name Missions
extends Node3D

const HERB_SPOTS := [
	Vector3(-2700, 0, -1200), Vector3(-2400, 0, -1400), Vector3(-2100, 0, -1100),
	Vector3(-2900, 0, -1500), Vector3(-1900, 0, -1500), Vector3(-2600, 0, -1700),
	Vector3(-2200, 0, -900),
]
const PEAK_POS := Vector3(500, 0, -3400)
const LIGHTHOUSE_POS := Vector3(-1750, 0, 2950)
const STALL_POS := Vector3(2860, 0, 1140)
const WELL_POS := Vector3(2900, 0, 1200)

# id, title, title_bn, type, target npc / pos, count, radius
const DEFS := [
	{"id": "welcome", "title": "Welcome to the City", "title_bn": "শহরে স্বাগতম", "type": "talk", "npc": "Rahim", "count": 1},
	{"id": "delivery", "title": "Village Delivery", "title_bn": "গ্রামে পার্সেল", "type": "deliver", "npc": "Karim", "npc2": "Jamal", "count": 2},
	{"id": "herbs", "title": "Jungle Herbs", "title_bn": "জঙ্গলের ভেষজ", "type": "collect", "count": 5},
	{"id": "peak", "title": "Mountain Peak", "title_bn": "পাহাড়ের চূড়া", "type": "reach", "pos": PEAK_POS, "count": 1, "radius": 25.0},
	{"id": "lighthouse", "title": "Lighthouse Light", "title_bn": "বাতিঘরের আলো", "type": "reach", "pos": LIGHTHOUSE_POS, "count": 1, "radius": 60.0},
	{"id": "market", "title": "Market Day", "title_bn": "বাজারের দিন", "type": "visit2", "count": 2},
]

var player: Player
var world: Node
var hud: HUD
var npcs: NPCBuilder
var terrain: Terrain3DData

var active_idx := 0
var completed: Array[bool] = [false, false, false, false, false, false]
var progress := 0 # steps done in the active mission
var parcel := false
var market_stall_done := false
var market_well_done := false
var herbs_collected := 0
# v0.7.0: 94 generated missions (ids 6-99) appended AFTER the 6
# originals. DEFS above is untouched (same ids, order, flow);
# ALL_DEFS = DEFS + GEN_DEFS is the full 300-mission list.
# v0.9.0 Update 2: +200 NEW missions (ids 100-299) from
# build_new() — total 300. ALL_DEFS = DEFS + GEN_DEFS (94) +
# NEW_DEFS (200).
var GEN_DEFS: Array = []
var NEW_DEFS: Array = []
var ALL_DEFS: Array = []
var gold := 0 # v0.7.0: gold earned from generated missions
var gen_a_done := false # v0.7.0: step 1 of a generated 2-step mission
var gen_b_done := false # v0.7.0: step 2 of a generated 2-step mission
var gen_c_done := false # v0.9.0 Update 2: step 3 of a help2 mission
var chain_step := 0 # v0.9.0 Update 2: next stop of a chain mission (0-2)
var gen_collected := 0 # v0.7.0: orbs picked in a generated collect
var board: MissionBoard # v0.7.0: mission board UI (child of the HUD)
var cinematic: Node = null # v0.9.0 U3 (Worker 3): CinematicCamera,
	# set by Main after the world builds. Null until then (and in
	# probes that never build a world) — every use is guarded.
var _gen_collect: Array[Dictionary] = [] # orbs of the active gen collect
var _herbs: Array[Dictionary] = []
var _beacon: Node3D
var _beacon_label: Label3D
var effects: MissionEffects # v0.6.0 Phase 4: accept/progress/complete FX
var _time := 0.0
var _dist_timer := 0.0
# v0.9.0 Update 3 (Worker 1): the synthesised accept/progress tones
# are GONE from mission_effects.gd — it now plays the REAL
# mission_complete.ogg recording for accept / progress / complete,
# so missions.gd no longer needs its own chime player or the -80 dB
# mute of the effects player's "MissionChime". One audio source:
# MissionEffects._play(), fired from accept_burst / progress_puff /
# complete_burst. _duck() stays: the brief still ducks ambience.
var _sound_node: Node = null # SoundSystem, or null (probe/no audio)
var _sound_looked_up := false
# v0.9.0 Update 3 (Worker 1): DayNight lookup for the night-mission
# gate (same lazy tree-wide pattern as _sound() — setup() keeps its
# signature, world.gd is owned by another worker).
var _day_night_node: Node = null # DayNight, or null (probe/no cycle)
var _day_night_looked_up := false
var _night_gate_toast_cd := 0.0 # cooldown so the gate toast is not spammed every frame

# Find the Sound node once (Main creates it as a child named "Sound").
# Tree-wide search, not current_scene: in the real game current_scene
# IS Main, but test probes instantiate Main as a CHILD of their own
# scene — current_scene.get_node_or_null("Sound") returned null there
# and duck_brief() was never called (proven by the first v090 run:
# 0 "SOUND: ducking" prints, duck stayed 0.0).
func _sound() -> Node:
	if _sound_looked_up:
		return _sound_node
	_sound_looked_up = true
	if get_tree() != null and get_tree().root != null:
		_sound_node = get_tree().root.find_child("Sound", true, false)
	return _sound_node

# Find the DayNight node once (Main creates it as a child named
# "DayNight"). Same lazy tree-wide pattern as _sound().
func _day_night() -> Node:
	if _day_night_looked_up:
		return _day_night_node
	_day_night_looked_up = true
	if get_tree() != null and get_tree().root != null:
		_day_night_node = get_tree().root.find_child("DayNight", true, false)
	return _day_night_node

# True when it is actually night (19:30–05:30). True when there is
# no DayNight node to ask (a probe without Main): a mission must
# never soft-lock just because the cycle is absent.
func _is_night_now() -> bool:
	var dn := _day_night()
	if dn != null and dn.has_method("is_night"):
		return bool(dn.is_night())
	return true

# v0.9.0 Update 3 (Worker 1): ground a mission-def position on the
# terrain. Defs carry y=0 (PEAK_POS, landmark pos, STALL/WELL_POS)
# while the terrain is 12 m (city) to ~569 m (peak) — the beacon,
# accept bursts and progress puffs all used the raw y=0 and sat
# buried. World.ground_height() is the same Terrain3D sampling the
# world itself uses (terrain.get_height, 12.0 fallback); terrain is
# the raw data. Idempotent: grounding an already-grounded pos is a
# no-op, so _update_beacon can re-ground defensively.
func _grounded(pos: Vector3) -> Vector3:
	if world != null:
		return Vector3(pos.x, world.ground_height(pos.x, pos.z), pos.z)
	if terrain != null:
		var h := terrain.get_height(Vector3(pos.x, 0, pos.z))
		if is_nan(h):
			h = 12.0
		return Vector3(pos.x, h, pos.z)
	return pos

# Duck ambient + music while a mission chime/brief plays.
# duck_brief() exists in sound.gd but was NEVER called before this.
func _duck() -> void:
	var s := _sound()
	if s != null and s.has_method("duck_brief"):
		s.duck_brief()

func setup(p_player: Player, p_world: Node, p_hud: HUD, p_npcs: NPCBuilder, p_terrain: Terrain3DData) -> void:
	player = p_player
	world = p_world
	hud = p_hud
	npcs = p_npcs
	terrain = p_terrain
	_build_herbs()
	_build_beacon()
	# v0.7.0: 94 generated missions (ids 6-99) appended AFTER the 6
	# originals — DEFS above is untouched, same order, same flow.
	# v0.9.0 Update 2: +200 NEW missions (ids 100-299), total 300.
	GEN_DEFS = MissionsData.build_generated()
	NEW_DEFS = MissionsData.build_new()
	ALL_DEFS = DEFS.duplicate()
	ALL_DEFS.append_array(GEN_DEFS)
	ALL_DEFS.append_array(NEW_DEFS)
	while completed.size() < ALL_DEFS.size():
		completed.append(false)
	# v0.7.0: mission board UI — created here, added to the HUD layer
	# (hud.gd / home.gd / main.gd are NOT touched).
	board = MissionBoard.new()
	hud.add_child(board)
	board.setup(self, hud)
	# v0.6.0 Phase 4: effects node created BEFORE _activate, so the
	# first mission's accept burst can fire during setup.
	effects = MissionEffects.new()
	add_child(effects)
	effects.setup(int(world.get("quality")) if world != null else 2)
	# v0.9.0 Update 3: the real winning-chimes recording now plays
	# from MissionEffects itself (accept_burst / progress_puff /
	# complete_burst) — no second player, no -80 dB mute anywhere.
	_activate(active_idx)
	print("MISSIONS: 300 missions ready (6 original + 94 generated + 200 new), active=", ALL_DEFS[active_idx]["title"])

# Horizontal (XZ) distance — the player origin sits ~1-2 m above the
# ground, so 3D distance overstates how far an NPC/objective really is
# (mission 1 failed at 4.69 m 3D while the player stood right next to
# Rahim). All talk/collect/reach ranges use XZ.
func _xz_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# v0.4c: force an immediate HUD distance refresh. The runner's
# screenshots at 1 fps sometimes caught the 0.5 s timer mid-cycle and
# showed the PREVIOUS position's distance (mountain.png showed the
# jungle's 3210 m; mission_peak showed 3061 m from the herbs area).
func refresh_hud_distance() -> void:
	if player == null or hud == null:
		return
	var tp := current_target_pos()
	if tp == Vector3.ZERO:
		return
	hud.set_mission_distance("Objective: %d m" % int(_xz_dist(player.global_position, tp)))

func current_def() -> Dictionary:
	if active_idx >= ALL_DEFS.size():
		return {}
	return ALL_DEFS[active_idx]

func is_all_done() -> bool:
	return active_idx >= ALL_DEFS.size()

# v0.7.0: board helpers — the full 300-mission list, one def per idx,
# state (0 locked / 1 active / 2 done) and the active mission's
# "n/count" progress text.
func mission_count() -> int:
	return ALL_DEFS.size()

func mission_def_at(i: int) -> Dictionary:
	if i < 0 or i >= ALL_DEFS.size():
		return {}
	return ALL_DEFS[i]

func mission_state(i: int) -> int:
	if i < 0 or i >= ALL_DEFS.size():
		return 0
	if bool(completed[i]):
		return 2
	return 1 if i == active_idx else 0

func mission_progress_text(i: int) -> String:
	if i != active_idx:
		return ""
	var d := mission_def_at(i)
	return "%d/%d" % [progress, int(d.get("count", 1))]

func current_target_pos() -> Vector3:
	var d := current_def()
	if d.is_empty():
		return Vector3.ZERO
	match String(d["type"]):
		"talk":
			var n := npcs.npc_by_name(String(d["npc"]))
			return Vector3(n["pos"]) if not n.is_empty() else Vector3.ZERO
		"deliver":
			if parcel:
				var n2 := npcs.npc_by_name(String(d["npc2"]))
				return Vector3(n2["pos"]) if not n2.is_empty() else Vector3.ZERO
			var n := npcs.npc_by_name(String(d["npc"]))
			return Vector3(n["pos"]) if not n.is_empty() else Vector3.ZERO
		"chain":
			# v0.9.0 Update 2: 3-stop parcel chain — the target is the
			# NPC of the current stop (chain_step 0/1/2).
			var step_npc := String(d["npc"])
			if chain_step == 1:
				step_npc = String(d["npc2"])
			elif chain_step >= 2:
				step_npc = String(d["npc3"])
			var nc := npcs.npc_by_name(step_npc)
			return Vector3(nc["pos"]) if not nc.is_empty() else Vector3.ZERO
		"collect", "beach", "collect2":
			# v0.9.0 Update 2: beach + collect2 use the same orb set
			# machinery as generated collect missions (_gen_collect).
			# v0.7.0: original 6 use the jungle herbs; generated
			# collect missions use their own orb set (_gen_collect).
			if active_idx < DEFS.size():
				for h in _herbs:
					if not bool(h["taken"]):
						return Vector3(h["pos"])
				return _grounded(Vector3(-2500, 0, -1000))
			for h in _gen_collect:
				if not bool(h["taken"]):
					return Vector3(h["pos"])
			# v0.9.0 Update 3: the fallback def pos is y=0 — ground it.
			return _grounded(Vector3(d["pos"]))
		"reach", "night":
			# v0.9.0 Update 2: night missions are reach mechanics.
			# v0.9.0 Update 3: ground the def pos (was raw y=0).
			return _grounded(Vector3(d["pos"]))
		"visit2":
			if active_idx < DEFS.size():
				if not market_stall_done:
					return _grounded(STALL_POS)
				return _grounded(WELL_POS)
			# v0.7.0: generated tour — first landmark, then the second.
			if not gen_a_done:
				return _grounded(Vector3(d["pos"]))
			return _grounded(Vector3(d["pos2"]))
		"help":
			# v0.7.0: step 1 is the NPC, step 2 is the landmark.
			if not gen_a_done:
				var n := npcs.npc_by_name(String(d["npc"]))
				return Vector3(n["pos"]) if not n.is_empty() else Vector3.ZERO
			return _grounded(Vector3(d["pos"]))
		"help2":
			# v0.9.0 Update 2: NPC, then landmark 1, then landmark 2.
			if not gen_a_done:
				var n3 := npcs.npc_by_name(String(d["npc"]))
				return Vector3(n3["pos"]) if not n3.is_empty() else Vector3.ZERO
			if not gen_b_done:
				return _grounded(Vector3(d["pos"]))
			return _grounded(Vector3(d["pos2"]))
	return Vector3.ZERO

func current_target_npc() -> String:
	var d := current_def()
	if d.is_empty():
		return ""
	match String(d["type"]):
		"talk":
			return String(d["npc"])
		"deliver":
			return String(d["npc2"]) if parcel else String(d["npc"])
		"chain":
			# v0.9.0 Update 2: the "!" mark sits on the current stop.
			if chain_step == 0:
				return String(d["npc"])
			if chain_step == 1:
				return String(d["npc2"])
			return String(d["npc3"])
		"help":
			# v0.7.0: the "!" mark sits on the NPC until spoken to.
			return "" if gen_a_done else String(d["npc"])
		"help2":
			# v0.9.0 Update 2: same — NPC until spoken to.
			return "" if gen_a_done else String(d["npc"])
	return ""

func _build_herbs() -> void:
	var placed := 0
	for sp in HERB_SPOTS:
		if placed >= 5:
			break
		var h := terrain.get_height(Vector3(sp.x, 0, sp.z))
		if is_nan(h) or h < 2.0:
			continue
		var pos := Vector3(sp.x, h, sp.z)
		var node := Node3D.new()
		node.name = "Herb_%d" % placed
		node.position = pos
		var stem := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.7, 0.12)
		stem.mesh = bm
		stem.position = Vector3(0, 0.35, 0)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.2, 0.6, 0.2)
		stem.material_override = sm
		node.add_child(stem)
		var glow := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.35
		sph.height = 0.7
		glow.mesh = sph
		glow.position = Vector3(0, 0.85, 0)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.3, 1.0, 0.4)
		gm.emission_enabled = true
		gm.emission = Color(0.2, 0.9, 0.3)
		gm.emission_energy_multiplier = 2.0
		glow.material_override = gm
		node.add_child(glow)
		var lab := Label3D.new()
		lab.text = "Herb • ভেষজ"
		lab.position = Vector3(0, 1.4, 0)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 64
		lab.pixel_size = 0.008
		lab.modulate = Color(0.6, 1.0, 0.6)
		lab.outline_size = 10
		lab.outline_modulate = Color(0, 0, 0, 0.9)
		node.add_child(lab)
		add_child(node)
		_herbs.append({"node": node, "pos": pos, "taken": false, "phase": randf() * TAU})
		placed += 1
	print("MISSIONS: herbs placed=", placed)

func _free_gen_collectibles() -> void:
	for h in _gen_collect:
		var node: Node3D = h["node"]
		if is_instance_valid(node):
			node.queue_free()
	_gen_collect.clear()

# v0.7.0: glowing orbs for a generated collect mission — the same
# visual language as the jungle herbs (stem + glowing sphere + label),
# tinted per zone item (gold coin, yellow wheat, green herb, white
# crystal, pink shell). Orbs scatter around the mission anchor;
# terrain height puts them on the ground.
func _build_gen_collectibles(d: Dictionary) -> void:
	_free_gen_collectibles()
	var col: Color = MissionsData.collect_color(d)
	var spots := MissionsData.collect_orb_positions(d)
	var placed := 0
	for sp in spots:
		if placed >= int(d["count"]):
			break
		var h := terrain.get_height(Vector3(sp.x, 0, sp.z)) if terrain != null else 12.0
		if is_nan(h):
			h = 12.0
		var pos := Vector3(sp.x, h, sp.z)
		var node := Node3D.new()
		node.name = "GenOrb_%d" % placed
		node.position = pos
		var stem := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.7, 0.12)
		stem.mesh = bm
		stem.position = Vector3(0, 0.35, 0)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.2, 0.6, 0.2)
		stem.material_override = sm
		node.add_child(stem)
		var glow := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.35
		sph.height = 0.7
		glow.mesh = sph
		glow.position = Vector3(0, 0.85, 0)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = col
		gm.emission_enabled = true
		gm.emission = col
		gm.emission_energy_multiplier = 2.0
		glow.material_override = gm
		node.add_child(glow)
		var lab := Label3D.new()
		lab.text = String(d.get("item", "Item")) + " • " + String(d.get("item_bn", ""))
		lab.position = Vector3(0, 1.4, 0)
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 64
		lab.pixel_size = 0.008
		lab.modulate = Color(1.0, 1.0, 1.0)
		lab.outline_size = 10
		lab.outline_modulate = Color(0, 0, 0, 0.9)
		node.add_child(lab)
		add_child(node)
		_gen_collect.append({"node": node, "pos": pos, "taken": false, "phase": randf() * TAU})
		placed += 1
	print("MISSIONS: gen collectibles placed=", placed, " for ", d["id"])

func _build_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.name = "ObjectiveBeacon"
	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.6
	cm.height = 40.0
	cyl.mesh = cm
	cyl.position = Vector3(0, 20, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.15, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(1.0, 0.75, 0.1)
	m.emission_energy_multiplier = 1.5
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyl.material_override = m
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(cyl)
	_beacon_label = Label3D.new()
	_beacon_label.text = "◆"
	_beacon_label.position = Vector3(0, 8, 0)
	_beacon_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_label.font_size = 128
	_beacon_label.pixel_size = 0.02
	_beacon_label.modulate = Color(1.0, 0.8, 0.15)
	_beacon_label.outline_size = 16
	_beacon_label.outline_modulate = Color(0, 0, 0, 0.9)
	_beacon.add_child(_beacon_label)
	add_child(_beacon)

func _activate(idx: int, silent: bool = false, banner_delay: float = 0.0) -> void:
	active_idx = idx
	progress = 0
	# v0.7.0: fresh per-mission generated state. Silent activations
	# (save-load) skip the reset — load_state restores the saved
	# flags itself after this call.
	if not silent:
		gen_a_done = false
		gen_b_done = false
		gen_c_done = false
		chain_step = 0
		gen_collected = 0
		_free_gen_collectibles()
		if idx < ALL_DEFS.size() and idx >= DEFS.size() and String(ALL_DEFS[idx]["type"]) in ["collect", "beach", "collect2"]:
			_build_gen_collectibles(ALL_DEFS[idx])
	if idx >= ALL_DEFS.size():
		_beacon.visible = false
		if hud:
			hud.set_mission("All missions complete! • সব মিশন শেষ!", "%d/%d" % [ALL_DEFS.size(), ALL_DEFS.size()], "")
			hud.set_objective_uv(Vector2(-1, -1))
		if npcs:
			npcs.set_quest_target("")
		if board != null:
			board.refresh()
		return
	var d: Dictionary = ALL_DEFS[idx]
	if hud:
		hud.set_mission(String(d["title"]) + " • " + String(d["title_bn"]), "0/%d" % int(d["count"]), "")
		hud.show_toast("New mission: " + String(d["title"]))
	# v0.6.0 Phase 4: accept effect — sparkle burst + beacon ring at the
	# objective, banner + tracker pulse on the HUD. Silent on save-load
	# (no burst/banner for a mission the player already accepted).
	# banner_delay > 0 (set by _complete_active): the new-mission
	# banner waits so "Mission Complete!" gets its time on screen.
	if not silent:
		var tp := current_target_pos()
		if effects != null and tp != Vector3.ZERO:
			effects.accept_burst(tp, String(d["title"]))
		# v0.9.0 U3: cinematic sweep on mission accept — a slow orbit
		# around the objective. Only while actually playing (not on
		# save-load, and not when this activation follows a completion:
		# banner_delay > 0 there, and the complete sweep owns the moment).
		if cinematic != null and banner_delay == 0.0 and tp != Vector3.ZERO \
				and player != null and bool(player.get("controls_enabled")):
			cinematic.play_mission_sweep(tp, 3.0)
		# v0.9.0 Update 2: the mission brief plays now — duck the
		# ambience/music. The REAL winning-chimes recording plays
		# from MissionEffects.accept_burst above (Update 3: single
		# audio source, no -80 dB mute).
		_duck()
		if hud:
			hud.show_banner("✦ New Mission: " + String(d["title"]), Color(1.0, 0.84, 0.3), banner_delay)
			hud.pulse_mission_tracker()
	if npcs:
		npcs.set_quest_target(current_target_npc())
	_update_beacon()
	if board != null:
		board.refresh()

func _update_beacon() -> void:
	var tp := current_target_pos()
	if tp == Vector3.ZERO or is_all_done():
		_beacon.visible = false
		return
	# hide the beacon column when the player is right at the target —
	# it used to surround talk-target NPCs and block the view of them
	if player != null and _xz_dist(player.global_position, tp) < 25.0:
		_beacon.visible = false
		return
	_beacon.visible = true
	# v0.9.0 Update 3: the beacon sits ON the terrain. current_target_pos
	# already grounds def positions, but re-ground here defensively so
	# no future target path can ever bury the beacon again (the old
	# code placed the raw def y=0 under 12–569 m of terrain).
	_beacon.position = _grounded(tp)
	var d := current_def()
	_beacon_label.text = "◆ " + String(d["title"])

func _complete_active() -> void:
	var d := current_def()
	completed[active_idx] = true
	if player:
		player.health = 100.0
		player.stamina = 100.0
	# v0.7.0: gold reward (generated missions carry reward_gold;
	# the original 6 have none, so they still pay 0 — same as before).
	# A finished deliver mission drops the parcel, so the NEXT
	# deliver mission starts empty-handed.
	var reward := int(d.get("reward_gold", 0))
	if reward > 0:
		gold += reward
	if String(d["type"]) in ["deliver", "chain"]:
		parcel = false
		chain_step = 0
	_free_gen_collectibles()
	if hud:
		var toast := "Mission Complete: " + String(d["title"]) + "  •  HP/ST refilled!"
		if reward > 0:
			toast = "Mission Complete: " + String(d["title"]) + "  •  +%d gold • HP/ST refilled!" % reward
		hud.show_toast(toast)
		hud.set_mission(String(d["title"]) + " — DONE ✓", "%d/%d" % [int(d["count"]), int(d["count"])], "")
	# v0.6.0 Phase 4: celebration — big burst + confetti IN FRONT of the
	# player (6 m ahead, 2 m up), "Mission Complete!" banner, tracker
	# pulse. (The first probe fired it AT the player position, so the
	# gold spheres filled the whole screen as giant yellow blobs;
	# 3 m ahead still put the "Mission Complete!" text across the
	# whole width — 6 m is the distance that fits it in frame.)
	# The next mission's banner waits 2.5 s (pending in the HUD) so
	# "Mission Complete!" is not replaced in the same frame.
	if effects != null and player != null:
		var fwd := -player.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3(0, 0, -1)
		effects.complete_burst(player.global_position + fwd * 6.0, String(d["title"]))
		# v0.9.0 U3: cinematic sweep on mission complete — a slow
		# orbit around the player (the celebration burst is 6 m ahead).
		if cinematic != null and bool(player.get("controls_enabled")):
			cinematic.play_mission_sweep(player.global_position + fwd * 6.0, 3.0)
	# v0.9.0 Update 2: duck the ambience/music for the completion.
	# The REAL winning-chimes recording plays from
	# MissionEffects.complete_burst above (Update 3: single source).
	_duck()
	if hud:
		hud.show_banner("★ Mission Complete!", Color(1.0, 0.8, 0.15))
		hud.pulse_mission_tracker()
	print("MISSIONS: completed ", d["id"], " (", active_idx + 1, "/", ALL_DEFS.size(), ") gold=", gold)
	# The next mission's banner waits 2.5 s (pending in the HUD) so
	# "Mission Complete!" is not replaced in the same frame.
	_activate(active_idx + 1, false, 2.5)

func _set_progress(p: int) -> void:
	progress = p
	var d := current_def()
	if d.is_empty() or hud == null:
		return
	hud.set_mission(String(d["title"]) + " • " + String(d["title_bn"]), "%d/%d" % [p, int(d["count"])], "")
	# v0.7.0: keep the board's current card in step while it is open.
	if board != null and board.is_open():
		board.refresh()

# Called by the HUD INTERACT button / E key.
func try_interact() -> void:
	if player == null or npcs == null:
		return
	# v1.0.0 Update 2 Part B: activities FIRST. Their spots are
	# small gold-marked discs; beach walkers roam the whole shore
	# (r=130 m loops), so NPC-first would let a passing walker steal
	# the fishing press half the time. No mission NPC stands within
	# an activity radius (nearest: Amina 43 m from the fruit stall,
	# Rafiq 45 m from the pier), so this breaks no mission.
	if world != null and world.get("activities") != null and world.activities.try_interact():
		return
	# nearest NPC within 4.5 m (horizontal)?
	var best: Dictionary = {}
	var best_d := 4.5
	for npc in npcs.npcs:
		var dd := _xz_dist(player.global_position, Vector3(npc["pos"]))
		if dd < best_d:
			best_d = dd
			best = npc
	if best.is_empty():
		if hud:
			hud.show_toast("No one nearby to talk to")
		return
	# open dialogue
	if hud:
		hud.show_dialogue(String(best["name"]) + " • " + String(best["role"]), best["lines"])
	# v0.9.0 Update 2: mission dialogue/brief plays now — duck the
	# ambience/music so the voice of the brief (and the chime) is clear.
	_duck()
	# mission logic for talking
	var d := current_def()
	if d.is_empty():
		return
	match String(d["type"]):
		"talk":
			if String(best["name"]) == String(d["npc"]):
				_set_progress(1)
				_complete_active()
		"deliver":
			if not parcel and String(best["name"]) == String(d["npc"]):
				parcel = true
				_set_progress(1)
				if hud:
					hud.show_toast("Parcel received! Take it to " + String(d["npc2"]) + ".")
					hud.pulse_mission_tracker()
				# v0.6.0 Phase 4: progress puff at Karim.
				if effects != null:
					effects.progress_puff(Vector3(best["pos"]), "Parcel +1")
				# v0.9.0 Update 3: the real chime plays from
				# MissionEffects.progress_puff above (single source).
				_duck()
				_update_beacon()
				if npcs:
					npcs.set_quest_target(current_target_npc())
			elif parcel and String(best["name"]) == String(d["npc2"]):
				_set_progress(2)
				_complete_active()
		"chain":
			# v0.9.0 Update 2: 3-stop parcel chain.
			if chain_step == 0 and String(best["name"]) == String(d["npc"]):
				parcel = true
				chain_step = 1
				_set_progress(1)
				if hud:
					hud.show_toast("Parcel received! Take it to " + String(d["npc2"]) + ".")
					hud.pulse_mission_tracker()
				if effects != null:
					effects.progress_puff(Vector3(best["pos"]), "Parcel +1  1/3")
				_duck()
				_update_beacon()
				if npcs:
					npcs.set_quest_target(current_target_npc())
			elif chain_step == 1 and String(best["name"]) == String(d["npc2"]):
				chain_step = 2
				_set_progress(2)
				if hud:
					hud.show_toast("Parcel received! Now take it to " + String(d["npc3"]) + ".")
					hud.pulse_mission_tracker()
				if effects != null:
					effects.progress_puff(Vector3(best["pos"]), "Parcel +1  2/3")
				_duck()
				_update_beacon()
				if npcs:
					npcs.set_quest_target(current_target_npc())
			elif chain_step == 2 and String(best["name"]) == String(d["npc3"]):
				_set_progress(3)
				_complete_active()
		"help", "help2":
			# v0.7.0: step 1 — talk to the NPC, then follow the beacon.
			# v0.9.0 Update 2: help2 shares step 1 (2 landmarks follow).
			if not gen_a_done and String(best["name"]) == String(d["npc"]):
				gen_a_done = true
				_set_progress(1)
				if hud:
					hud.show_toast("Thanks! Now follow the gold beacon!")
					hud.pulse_mission_tracker()
				# v0.6.0 Phase 4: progress puff at the NPC.
				if effects != null:
					effects.progress_puff(Vector3(best["pos"]), "Step +1  1/2")
				_duck()
				_update_beacon()
				if npcs:
					npcs.set_quest_target(current_target_npc())

func _process(delta: float) -> void:
	_time += delta
	_night_gate_toast_cd = maxf(0.0, _night_gate_toast_cd - delta)
	if player == null or is_all_done():
		return
	var pp := player.global_position
	var d := current_def()
	# herb bob + collect (v0.3: XZ distance — the player origin sits 1-2 m
	# above the ground and the peak is ~600 m up, so 3D distance made the
	# peak mission impossible and the well marginal; see the _xz_dist note)
	if String(d["type"]) in ["collect", "beach", "collect2"]:
		# v0.9.0 Update 2: beach + collect2 share the collect
		# machinery (orb set _gen_collect, XZ pickup < 3 m).
		# v0.7.0: original 6 collect the jungle herbs; generated
		# collect missions collect their own orb set (_gen_collect).
		# Same pickup rule both ways: XZ distance < 3 m.
		var src: Array = _herbs if active_idx < DEFS.size() else _gen_collect
		var total: int = int(d["count"])
		for h in src:
			if bool(h["taken"]):
				continue
			var node: Node3D = h["node"]
			node.position.y = float(Vector3(h["pos"]).y) + sin(_time * 2.0 + float(h["phase"])) * 0.15
			if _xz_dist(pp, Vector3(h["pos"])) < 3.0:
				h["taken"] = true
				node.visible = false
				var got := 0
				if active_idx < DEFS.size():
					herbs_collected += 1
					got = herbs_collected
					_set_progress(herbs_collected)
				else:
					gen_collected += 1
					got = gen_collected
					_set_progress(gen_collected)
				if hud:
					if active_idx < DEFS.size():
						hud.show_toast("Herb collected! %d/5" % herbs_collected)
					else:
						hud.show_toast("%s collected! %d/%d" % [String(d.get("item", "Item")), gen_collected, total])
					hud.pulse_mission_tracker()
				# v0.6.0 Phase 4: "+1" puff at the item just picked.
				if effects != null:
					if active_idx < DEFS.size():
						effects.progress_puff(Vector3(h["pos"]), "Herb +1  %d/5" % herbs_collected)
					else:
						effects.progress_puff(Vector3(h["pos"]), "+1  %d/%d" % [gen_collected, total])
				# v0.9.0 Update 3: the real chime plays from
				# MissionEffects.progress_puff above (single source).
				_duck()
				if got >= total:
					_complete_active()
				else:
					_update_beacon()
	# reach / visit checks (v0.3: XZ distance, same reason as herbs)
	elif String(d["type"]) in ["reach", "night"]:
		# v0.9.0 Update 2: night missions are reach mechanics.
		if _xz_dist(pp, Vector3(d["pos"])) < float(d["radius"]):
			# v0.9.0 Update 3: NIGHT GATE — a night mission cannot
			# be completed in daylight. Standing on the landmark by
			# day is rejected with a clear message and no progress;
			# at night it completes normally (the next _process
			# frame completes it if the player is still there).
			if String(d["type"]) == "night" and not _is_night_now():
				if _night_gate_toast_cd <= 0.0 and hud != null:
					hud.show_toast("Too early — this mission can only be completed at night. Come back after dark (19:30–05:30)!", 4.0)
					_night_gate_toast_cd = 5.0
				print("MISSIONS: night mission '", d["id"], "' BLOCKED in daylight (time_hour=", _day_night().get("time_hour") if _day_night() != null else -1.0, ")")
			else:
				_set_progress(1)
				_complete_active()
	elif String(d["type"]) == "visit2":
		if active_idx < DEFS.size():
			if not market_stall_done and _xz_dist(pp, STALL_POS) < 15.0:
				market_stall_done = true
				_set_progress(1)
				if hud:
					hud.show_toast("Market stall visited! Now visit the old well.")
					hud.pulse_mission_tracker()
				# v0.6.0 Phase 4: progress puff at the stall.
				if effects != null:
					effects.progress_puff(_grounded(STALL_POS), "Stall +1  1/2")
				_duck()
				_update_beacon()
			elif market_stall_done and not market_well_done and _xz_dist(pp, WELL_POS) < 12.0:
				market_well_done = true
				_set_progress(2)
				_complete_active()
		else:
			# v0.7.0: generated tour — first landmark, then the second.
			if not gen_a_done and _xz_dist(pp, Vector3(d["pos"])) < 15.0:
				gen_a_done = true
				_set_progress(1)
				if hud:
					hud.show_toast("First stop visited! Now the second one.")
					hud.pulse_mission_tracker()
				if effects != null:
					effects.progress_puff(_grounded(Vector3(d["pos"])), "Stop +1  1/2")
				_duck()
				_update_beacon()
			elif gen_a_done and not gen_b_done and _xz_dist(pp, Vector3(d["pos2"])) < 15.0:
				gen_b_done = true
				_set_progress(2)
				_complete_active()
	elif String(d["type"]) == "help":
		# v0.7.0: step 2 — reach the landmark after talking to the NPC.
		if gen_a_done and _xz_dist(pp, Vector3(d["pos"])) < float(d["radius"]):
			_set_progress(2)
			_complete_active()
	elif String(d["type"]) == "help2":
		# v0.9.0 Update 2: step 2 — first landmark, step 3 — second.
		if gen_a_done and not gen_b_done and _xz_dist(pp, Vector3(d["pos"])) < float(d["radius"]):
			gen_b_done = true
			_set_progress(2)
			if hud:
				hud.show_toast("First stop done! Now the second one.")
				hud.pulse_mission_tracker()
			if effects != null:
				effects.progress_puff(_grounded(Vector3(d["pos"])), "Stop +1  2/3")
			_duck()
			_update_beacon()
		elif gen_a_done and gen_b_done and not gen_c_done and _xz_dist(pp, Vector3(d["pos2"])) < float(d["radius"]):
			gen_c_done = true
			_set_progress(3)
			_complete_active()
	# beacon pulse + HUD distance (2x per second)
	_dist_timer += delta
	if _dist_timer > 0.5:
		_dist_timer = 0.0
		_update_beacon()
		if _beacon.visible:
			var s := 1.0 + sin(_time * 3.0) * 0.12
			_beacon.scale = Vector3(s, 1.0, s)
		if hud:
			var tp := current_target_pos()
			if tp != Vector3.ZERO:
				var dist := int(_xz_dist(pp, tp))
				hud.set_mission_distance("Objective: %d m" % dist)
				var uv := (Vector2(tp.x, tp.z) + Vector2(4096, 4096)) / 8192.0
				hud.set_objective_uv(uv)
			# talk prompt: nearest NPC within 4.5 m
			var best_name := ""
			var best_d := 4.5
			for npc in npcs.npcs:
				var dd := _xz_dist(pp, Vector3(npc["pos"]))
				if dd < best_d:
					best_d = dd
					best_name = String(npc["name"])
			hud.set_talk_prompt(best_name)

func _gen_taken_flags() -> Array:
	var out: Array = []
	for h in _gen_collect:
		out.append(bool(h["taken"]))
	return out

func save_state() -> Dictionary:
	return {
		"active_idx": active_idx,
		"completed": completed,
		"parcel": parcel,
		"herbs_collected": herbs_collected,
		"market_stall_done": market_stall_done,
		"market_well_done": market_well_done,
		# v0.7.0: gold + generated-mission progress (300-mission list).
		# v0.9.0 Update 2: gen_c_done + chain_step (300-mission list).
		"gold": gold,
		"gen_a_done": gen_a_done,
		"gen_b_done": gen_b_done,
		"gen_c_done": gen_c_done,
		"chain_step": chain_step,
		"gen_collected": gen_collected,
		"gen_taken": _gen_taken_flags(),
		# v1.0.0 Update 2 Part B: activity progress rides along.
		"activities": world.activities.save_state() if world != null and world.get("activities") != null else {},
	}

func load_state(s: Dictionary) -> void:
	if s.is_empty():
		return
	active_idx = int(s.get("active_idx", 0))
	# v0.7.0: completed may hold 300 entries now; grow if needed.
	while completed.size() < ALL_DEFS.size():
		completed.append(false)
	var comp: Array = s.get("completed", [])
	for i in mini(comp.size(), completed.size()):
		completed[i] = bool(comp[i])
	parcel = bool(s.get("parcel", false))
	herbs_collected = int(s.get("herbs_collected", 0))
	market_stall_done = bool(s.get("market_stall_done", false))
	market_well_done = bool(s.get("market_well_done", false))
	# v0.7.0: gold + generated-mission flags (restored BEFORE the
	# silent _activate, which skips its own reset on the load path).
	gold = int(s.get("gold", 0))
	gen_a_done = bool(s.get("gen_a_done", false))
	gen_b_done = bool(s.get("gen_b_done", false))
	gen_c_done = bool(s.get("gen_c_done", false))
	chain_step = int(s.get("chain_step", 0))
	gen_collected = int(s.get("gen_collected", 0))
	# hide already-collected herbs
	for i in mini(herbs_collected, _herbs.size()):
		_herbs[i]["taken"] = true
		(_herbs[i]["node"] as Node3D).visible = false
	progress = herbs_collected if active_idx == 2 else (1 if parcel and active_idx == 1 else (1 if market_stall_done and active_idx == 5 else 0))
	# v0.7.0: progress for a generated mission restores from its own
	# flags (the originals keep the exact expression above).
	if active_idx >= DEFS.size() and active_idx < ALL_DEFS.size():
		var gd: Dictionary = ALL_DEFS[active_idx]
		match String(gd["type"]):
			"collect", "beach", "collect2":
				progress = gen_collected
			"deliver":
				progress = 1 if parcel else 0
			"chain":
				progress = chain_step
			"visit2":
				progress = (1 if gen_a_done else 0) + (1 if gen_b_done else 0)
			"help":
				progress = 1 if gen_a_done else 0
			"help2":
				progress = (1 if gen_a_done else 0) + (1 if gen_b_done else 0) + (1 if gen_c_done else 0)
			_:
				progress = 0
	var p := progress
	_activate(active_idx, true) # silent: no accept burst/banner on load
	# v0.7.0: a generated collect mission reloads its orbs with the
	# saved taken flags (silent _activate does not build them).
	# v0.9.0 Update 2: same for beach / collect2.
	if active_idx >= DEFS.size() and active_idx < ALL_DEFS.size():
		var gd2: Dictionary = ALL_DEFS[active_idx]
		if String(gd2["type"]) in ["collect", "beach", "collect2"]:
			_build_gen_collectibles(gd2)
			var taken: Array = s.get("gen_taken", [])
			for i in mini(taken.size(), _gen_collect.size()):
				if bool(taken[i]):
					_gen_collect[i]["taken"] = true
					(_gen_collect[i]["node"] as Node3D).visible = false
			gen_collected = int(s.get("gen_collected", 0))
	# v1.0.0 Update 2 Part B: restore activity progress.
	if world != null and world.get("activities") != null:
		world.activities.load_state(s.get("activities", {}))
	_set_progress(p)
	print("MISSIONS: loaded state, active=", active_idx, " herbs=", herbs_collected, " gold=", gold)
