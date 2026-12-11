# v0.7.0 mission sample runner: validates ALL 94 generated missions
# statically, plays the original 6 E2E (same teleports as the v0.6.0
# final runner), then plays 10 generated missions in sequence
# (ids 6-15: all 6 templates, City + Village) PLUS 4 jump-played
# missions in Jungle / Mountain / Coast, checks the save/load
# round-trip (incl. a mid-collect save), opens the mission board and
# takes screenshots. Log: tests/e2e_v070_missions.log (this run only).
extends Node

const ORIG_COUNT := 6

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush() # unbuffered: a crash/restart must not lose the log

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("M070: PASS ", tag, info)
	else:
		_fail += 1
		_log("M070: FAIL ", tag, info)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v070_missions.log", FileAccess.WRITE)
	_log("M070: runner started (v0.7.0 missions)")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	world.quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("M070: BUILD TIMEOUT after 300s")
			break
	_log("M070: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	world.apply_quality(1)
	hud._highlight_quality(1)
	hud.set_touch_ui(true)
	missions = world.missions
	await _wait_s(2.0)
	_validate_all()
	await _play_original_6()
	await _play_generated_sequence()
	await _play_generated_jumps()
	await _test_save_load()
	await _test_board()
	_log("M070: SUMMARY pass=", _pass, " fail=", _fail, " gold=", missions.gold, " active_idx=", missions.active_idx)
	_log("M070: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

# ---- static validation of the whole 100-mission list ----
func _validate_all() -> void:
	var defs: Array = missions.ALL_DEFS
	_check("total missions == 100", defs.size() == 100, "got=" + str(defs.size()))
	_check("generated == 94", missions.GEN_DEFS.size() == 94, "got=" + str(missions.GEN_DEFS.size()))
	var orig_ids := ["welcome", "delivery", "herbs", "peak", "lighthouse", "market"]
	var orig_ok := true
	for i in ORIG_COUNT:
		if String(defs[i]["id"]) != orig_ids[i]:
			orig_ok = false
	_check("original 6 ids/order untouched", orig_ok)
	var seen := {}
	var bad := 0
	var per_zone := {"City": 0, "Village": 0, "Jungle": 0, "Mountain": 0, "Coast": 0}
	var per_type := {"talk": 0, "deliver": 0, "collect": 0, "reach": 0, "visit2": 0, "help": 0}
	for i in range(ORIG_COUNT, defs.size()):
		var d: Dictionary = defs[i]
		var id := String(d["id"])
		if seen.has(id) or int(d["idx"]) != i or id != "gen_%02d" % i:
			bad += 1
			_log("M070: bad id/idx ", id, " idx=", int(d["idx"]), " at ", i)
		seen[id] = true
		if String(d["title"]).is_empty() or String(d["title_bn"]).is_empty() or String(d["desc"]).is_empty() or String(d["desc_bn"]).is_empty():
			bad += 1
			_log("M070: empty text in ", id)
		var t := String(d["type"])
		if not per_type.has(t):
			bad += 1
			_log("M070: bad type ", t, " in ", id)
		else:
			per_type[t] = int(per_type[t]) + 1
		var z := String(d["zone"])
		if not per_zone.has(z):
			bad += 1
			_log("M070: bad zone ", z, " in ", id)
		else:
			per_zone[z] = int(per_zone[z]) + 1
		if int(d["count"]) < 1 or int(d["count"]) > 3 or float(d["radius"]) < 3.0 or float(d["radius"]) > 60.0 or int(d["reward_gold"]) <= 0:
			bad += 1
			_log("M070: bad count/radius/reward in ", id)
		# NPCs must exist
		if String(d["npc"]) != "" and missions.npcs.npc_by_name(String(d["npc"])).is_empty():
			bad += 1
			_log("M070: unknown npc ", String(d["npc"]), " in ", id)
		if String(d["npc2"]) != "" and missions.npcs.npc_by_name(String(d["npc2"])).is_empty():
			bad += 1
			_log("M070: unknown npc2 ", String(d["npc2"]), " in ", id)
		# every target position must be on dry land (ground > 0.5 m)
		var targets: Array[Vector3] = []
		if t == "reach" or t == "visit2" or t == "help" or t == "collect":
			targets.append(Vector3(d["pos"]))
		if t == "visit2":
			targets.append(Vector3(d["pos2"]))
		if t == "collect":
			for op in MissionsData.collect_orb_positions(d):
				targets.append(op)
		for tp in targets:
			var gh := world.ground_height(tp.x, tp.z)
			if gh < 0.5:
				bad += 1
				_log("M070: target in water/low ground ", id, " ", t, " pos=", str(tp), " ground=", gh)
	_check("generated defs valid (ids/text/types/zones/npcs/land)", bad == 0, "bad=" + str(bad))
	_log("M070: per-zone ", str(per_zone), " per-type ", str(per_type))
	_check("all 5 zones covered", int(per_zone["City"]) > 0 and int(per_zone["Village"]) > 0 and int(per_zone["Jungle"]) > 0 and int(per_zone["Mountain"]) > 0 and int(per_zone["Coast"]) > 0, str(per_zone))
	_check("all 6 templates used", int(per_type["talk"]) > 0 and int(per_type["deliver"]) > 0 and int(per_type["collect"]) > 0 and int(per_type["reach"]) > 0 and int(per_type["visit2"]) > 0 and int(per_type["help"]) > 0, str(per_type))

# ---- helpers ----
func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _tp(xz: Vector3, yaw: float = 0.0) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, yaw)
	world.streamer.update_streaming()
	await _wait_s(1.5)

func _npc_pos(npc_name: String) -> Vector3:
	var n := missions.npcs.npc_by_name(npc_name)
	if n.is_empty():
		return Vector3.ZERO
	return Vector3(n["pos"])

func _shot(name: String) -> void:
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/%s.png" % name)
	_log("M070: shot saved ", name)

# Play whatever mission is currently active, by its template.
# Returns true if the mission completed (completed[idx] set).
func _play_current() -> bool:
	var start := missions.active_idx
	var d := missions.current_def()
	if d.is_empty():
		return false
	var t := String(d["type"])
	match t:
		"talk":
			await _tp(_npc_pos(String(d["npc"])) + Vector3(2, 0, 0))
			missions.try_interact()
			await _frames(2)
			hud.hide_dialogue()
		"deliver":
			await _tp(_npc_pos(String(d["npc"])) + Vector3(2, 0, 0))
			missions.try_interact()
			await _frames(2)
			hud.hide_dialogue()
			await _tp(_npc_pos(String(d["npc2"])) + Vector3(2, 0, 0))
			missions.try_interact()
			await _frames(2)
			hud.hide_dialogue()
		"collect":
			# orbs are built by _activate; walk over each one
			for h in missions._gen_collect.duplicate():
				if bool(h["taken"]):
					continue
				await _tp(Vector3(h["pos"]))
				await _frames(2)
			# original herbs mission uses the same shape
			if start < ORIG_COUNT:
				for h in missions._herbs:
					if bool(h["taken"]):
						continue
					await _tp(Vector3(h["pos"]))
					await _frames(2)
		"reach":
			await _tp(Vector3(d["pos"]))
			await _frames(2)
		"visit2":
			await _tp(Vector3(d["pos"]))
			await _frames(2)
			await _tp(Vector3(d["pos2"]))
			await _frames(2)
		"help":
			await _tp(_npc_pos(String(d["npc"])) + Vector3(2, 0, 0))
			missions.try_interact()
			await _frames(2)
			hud.hide_dialogue()
			await _tp(Vector3(d["pos"]))
			await _frames(2)
	return bool(missions.completed[start])

# ---- original 6, same teleports as the v0.6.0 final runner ----
func _play_original_6() -> void:
	_check("start: mission 0 is Welcome", missions.active_idx == 0 and String(missions.current_def()["id"]) == "welcome")
	# board renders for an ORIGINAL mission too (fallbacks in _disp)
	missions.board.open_board()
	await _frames(3)
	await _shot("mission_board_start")
	missions.board.close_board()
	await _frames(2)
	_check("board opens/closes on original mission 0", not missions.board.is_open())
	# 0 welcome: talk to Rahim
	await _tp(Vector3(10, 0, 1024), 0.0)
	missions.try_interact()
	await _frames(2)
	_log("M070: dialogue open=", hud.is_dialogue_open(), " active=", missions.active_idx)
	_check("orig 0 welcome (talk Rahim)", missions.active_idx == 1)
	hud.hide_dialogue()
	# 1 delivery: Karim -> Jamal
	await _tp(Vector3(300, 0, 1516), 0.0)
	missions.try_interact()
	await _frames(2)
	_log("M070: delivery parcel=", missions.parcel, " progress=", missions.progress)
	_check("orig 1 delivery parcel picked up", missions.parcel and missions.progress == 1)
	hud.hide_dialogue()
	await _tp(Vector3(2700, 0, 496), 0.0)
	missions.try_interact()
	await _frames(2)
	_check("orig 1 delivery (Karim->Jamal)", missions.active_idx == 2)
	hud.hide_dialogue()
	# 2 herbs: walk over all 5
	for h in missions._herbs:
		await _tp(Vector3(h["pos"]), 0.0)
		await _frames(2)
	_log("M070: herbs collected=", missions.herbs_collected, "/5")
	_check("orig 2 herbs 5/5", missions.active_idx == 3 and missions.herbs_collected == 5)
	await _shot("mission_herbs_v070")
	# 3 peak: outside the radius first (must NOT complete), then on it
	await _tp(Vector3(500, 0, -3360), 3.14)
	await _frames(2)
	_check("orig 3 peak NOT done at 40 m (radius 25)", missions.active_idx == 3)
	await _tp(Vector3(500, 0, -3400), 3.14)
	await _frames(2)
	_check("orig 3 peak", missions.active_idx == 4)
	# 4 lighthouse
	await _tp(Vector3(-1750, 0, 2950), 0.0)
	await _frames(2)
	_check("orig 4 lighthouse", missions.active_idx == 5)
	# 5 market: stall, then well
	await _tp(Vector3(2860, 0, 1140), 0.0)
	await _frames(2)
	_check("orig 5 market stall step", missions.progress == 1 and missions.market_stall_done)
	await _tp(Vector3(2900, 0, 1206), 0.0)
	await _frames(2)
	_check("orig 5 market done, gen 06 active", missions.active_idx == 6 and String(missions.current_def()["id"]) == "gen_06")

# ---- 10 generated missions in sequence (ids 6-15) ----
func _play_generated_sequence() -> void:
	for i in range(ORIG_COUNT, ORIG_COUNT + 10):
		var d: Dictionary = missions.ALL_DEFS[i]
		var ok := await _play_current()
		_check("gen %02d %s (%s, %s)" % [i, String(d["title"]), String(d["type"]), String(d["zone"])], ok and missions.completed[i], "gold=" + str(missions.gold))
		if not ok:
			_log("M070: STUCK at gen ", i, " active=", missions.active_idx, " progress=", missions.progress, " target=", str(missions.current_target_pos()))
			break
	_log("M070: sequence done, active_idx=", missions.active_idx, " gold=", missions.gold)

# ---- 4 jump-played missions in other zones (test-harness jump) ----
func _play_generated_jumps() -> void:
	var wants := [
		["Jungle", "collect"],
		["Mountain", "reach"],
		["Coast", "deliver"],
		["Jungle", "visit2"],
	]
	for w in wants:
		var zone: String = w[0]
		var typ: String = w[1]
		var target := -1
		for i in range(ORIG_COUNT, missions.ALL_DEFS.size()):
			var d: Dictionary = missions.ALL_DEFS[i]
			if String(d["zone"]) == zone and String(d["type"]) == typ and not bool(missions.completed[i]):
				target = i
				break
		if target < 0:
			_check("jump find " + zone + "/" + typ, false, "none left")
			continue
		var d2: Dictionary = missions.ALL_DEFS[target]
		# test-harness jump: _activate directly (normal play unlocks
		# strictly in sequence; the jump only skips ahead for coverage)
		missions._activate(target)
		await _frames(2)
		var ok := await _play_current()
		_check("jump-play gen %02d %s (%s, %s)" % [target, String(d2["title"]), typ, zone], ok and missions.completed[target], "gold=" + str(missions.gold))

# ---- save / load round-trip, incl. a mid-collect save ----
func _test_save_load() -> void:
	var s := missions.save_state()
	_check("save has 100 completed entries", (s["completed"] as Array).size() == 100, "got=" + str((s["completed"] as Array).size()))
	_check("save has gold > 0", int(s["gold"]) > 0, "gold=" + str(int(s["gold"])))
	var saved_active := missions.active_idx
	var saved_gold := missions.gold
	missions.load_state(s)
	_check("load restores active_idx", missions.active_idx == saved_active, "got=" + str(missions.active_idx))
	_check("load restores gold", missions.gold == saved_gold, "got=" + str(missions.gold))
	# mid-collect save: jump to the next unplayed collect mission,
	# pick up ONE orb, save, load, verify 1 orb stays collected,
	# then finish it.
	var target := -1
	for i in range(ORIG_COUNT, missions.ALL_DEFS.size()):
		var d: Dictionary = missions.ALL_DEFS[i]
		if String(d["type"]) == "collect" and not bool(missions.completed[i]):
			target = i
			break
	if target < 0:
		_check("mid-collect test: collect mission found", false)
		return
	missions._activate(target)
	await _frames(2)
	var orbs: Array = missions._gen_collect.duplicate()
	if orbs.is_empty():
		_check("mid-collect test: orbs built", false)
		return
	await _tp(Vector3(orbs[0]["pos"]))
	await _frames(2)
	_check("mid-collect: 1 orb picked", missions.gen_collected == 1, "got=" + str(missions.gen_collected))
	var s2 := missions.save_state()
	missions.load_state(s2)
	_check("mid-collect load: gen_collected==1", missions.gen_collected == 1, "got=" + str(missions.gen_collected))
	var taken_n := 0
	for h in missions._gen_collect:
		if bool(h["taken"]):
			taken_n += 1
	_check("mid-collect load: 1 orb hidden", taken_n == 1, "got=" + str(taken_n))
	# finish it
	var ok := await _play_current()
	_check("mid-collect mission completes after load", ok and missions.completed[target], "")

# ---- board UI: open, geometry, screenshots ----
func _test_board() -> void:
	_check("board exists", missions.board != null)
	if missions.board == null:
		return
	# geometry: the centred panel must NOT overlap the minimap or
	# any touch button (INTERACT / JUMP / SPRINT).
	missions.board.open_board()
	await _frames(3)
	missions.board.refresh()
	await _frames(2)
	var panel_rect := missions.board._panel.get_global_rect()
	var map_rect := hud._minimap_rect.get_global_rect()
	_log("M070: board panel rect=", str(panel_rect), " minimap rect=", str(map_rect))
	_check("board panel does NOT cover minimap", not panel_rect.intersects(map_rect))
	var btns_ok := true
	for b in hud._touch_buttons:
		var br := (b as Control).get_global_rect()
		if panel_rect.intersects(br):
			btns_ok = false
			_log("M070: panel overlaps touch button ", (b as Button).text, " rect=", str(br))
	_check("board panel does NOT cover INTERACT/JUMP/SPRINT", btns_ok)
	_check("board open button visible", missions.board._open_btn.visible)
	await _shot("mission_board")
	missions.board.close_board()
	await _frames(2)
	_check("board closes cleanly", not missions.board.is_open() and not missions.board._panel.visible)
	# complete one more mission and catch the "Mission Complete!"
	# banner + effects in frame
	var before := missions.active_idx
	var ok := await _play_current()
	_check("one more mission completes for banner shot", ok, "active was " + str(before))
	await _frames(1)
	await _shot("mission_complete")
	# board again, now with a longer done list
	missions.board.open_board()
	await _frames(3)
	await _shot("mission_board_done")
	missions.board.close_board()
