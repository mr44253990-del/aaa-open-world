# v0.9.0 Update 2 mission runner: validates ALL 300 missions
# statically, plays the original 6 E2E (same teleports as the v0.6.0
# final runner), plays 10 generated missions in sequence (ids 6-15),
# jump-plays one of each NEW template (night / beach / chain / help2 /
# collect2), checks the real-chime + duck wiring, checks the
# SaveSystem round-trip through the REAL save file (incl. a mid-chain
# and a mid-collect2 save), and opens the mission board incl. a
# 299-done stress check. Log: tests/e2e_v090_missions.log (this run only).
extends Node

const ORIG_COUNT := 6
const GEN_COUNT := 94
const NEW_COUNT := 200
const TOTAL_COUNT := 300

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
var sound: SoundSystem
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
		_log("M090: PASS ", tag, info)
	else:
		_fail += 1
		_log("M090: FAIL ", tag, info)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/e2e_v090_missions.log", FileAccess.WRITE)
	_log("M090: runner started (v0.9.0 Update 2 missions)")
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	sound = main.get_node("Sound")
	world.quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("M090: BUILD TIMEOUT after 300s")
			break
	_log("M090: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	world.apply_quality(1)
	hud._highlight_quality(1)
	hud.set_touch_ui(true)
	missions = world.missions
	await _wait_s(2.0)
	_validate_all()
	_check_sound_wiring()
	await _play_original_6()
	await _play_generated_sequence()
	await _play_new_templates()
	await _test_save_load()
	await _test_board()
	_log("M090: SUMMARY pass=", _pass, " fail=", _fail, " gold=", missions.gold, " active_idx=", missions.active_idx)
	_log("M090: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()

# ---- static validation of the whole 300-mission list ----
func _validate_all() -> void:
	var defs: Array = missions.ALL_DEFS
	_check("total missions == 300", defs.size() == TOTAL_COUNT, "got=" + str(defs.size()))
	_check("generated (v0.7.0) == 94", missions.GEN_DEFS.size() == GEN_COUNT, "got=" + str(missions.GEN_DEFS.size()))
	_check("new (v0.9.0 U2) == 200", missions.NEW_DEFS.size() == NEW_COUNT, "got=" + str(missions.NEW_DEFS.size()))
	var orig_ids := ["welcome", "delivery", "herbs", "peak", "lighthouse", "market"]
	var orig_ok := true
	for i in ORIG_COUNT:
		if String(defs[i]["id"]) != orig_ids[i]:
			orig_ok = false
	_check("original 6 ids/order untouched", orig_ok)
	var seen := {}
	var bad := 0
	var per_zone := {"City": 0, "Village": 0, "Jungle": 0, "Mountain": 0, "Coast": 0}
	var per_type := {"talk": 0, "deliver": 0, "collect": 0, "reach": 0, "visit2": 0, "help": 0,
		"night": 0, "beach": 0, "chain": 0, "help2": 0, "collect2": 0}
	for i in range(ORIG_COUNT, defs.size()):
		var d: Dictionary = defs[i]
		var id := String(d["id"])
		if seen.has(id) or int(d["idx"]) != i or id != "gen_%02d" % i:
			bad += 1
			_log("M090: bad id/idx ", id, " idx=", int(d["idx"]), " at ", i)
		seen[id] = true
		if String(d["title"]).is_empty() or String(d["title_bn"]).is_empty() or String(d["desc"]).is_empty() or String(d["desc_bn"]).is_empty():
			bad += 1
			_log("M090: empty text in ", id)
		var t := String(d["type"])
		if not per_type.has(t):
			bad += 1
			_log("M090: bad type ", t, " in ", id)
		else:
			per_type[t] = int(per_type[t]) + 1
		var z := String(d["zone"])
		if not per_zone.has(z):
			bad += 1
			_log("M090: bad zone ", z, " in ", id)
		else:
			per_zone[z] = int(per_zone[z]) + 1
		if int(d["count"]) < 1 or int(d["count"]) > 5 or float(d["radius"]) < 3.0 or float(d["radius"]) > 60.0 or int(d["reward_gold"]) <= 0:
			bad += 1
			_log("M090: bad count/radius/reward in ", id)
		# NPCs must exist (chain has a third stop)
		for key in ["npc", "npc2", "npc3"]:
			if String(d.get(key, "")) != "" and missions.npcs.npc_by_name(String(d[key])).is_empty():
				bad += 1
				_log("M090: unknown ", key, " ", String(d[key]), " in ", id)
		# new-template invariants
		if t == "beach" and z != "Coast":
			bad += 1
			_log("M090: beach mission outside Coast ", id)
		if t == "beach" and int(d["count"]) != 4:
			bad += 1
			_log("M090: beach count != 4 ", id)
		if t == "collect2" and int(d["count"]) != 5:
			bad += 1
			_log("M090: collect2 count != 5 ", id)
		if t == "chain" and (int(d["count"]) != 3 or String(d.get("npc3", "")) == ""):
			bad += 1
			_log("M090: chain not 3 stops ", id)
		if t == "help2" and int(d["count"]) != 3:
			bad += 1
			_log("M090: help2 count != 3 ", id)
		# every target position must be on dry land (ground > 0.5 m)
		var targets: Array[Vector3] = []
		if t in ["reach", "night", "visit2", "help", "help2", "collect", "beach", "collect2"]:
			targets.append(Vector3(d["pos"]))
		if t in ["visit2", "help2"]:
			targets.append(Vector3(d["pos2"]))
		if t in ["collect", "beach", "collect2"]:
			for op in MissionsData.collect_orb_positions(d):
				targets.append(op)
		for tp in targets:
			var gh := world.ground_height(tp.x, tp.z)
			if gh < 0.5:
				bad += 1
				_log("M090: target in water/low ground ", id, " ", t, " pos=", str(tp), " ground=", gh)
		# chain NPCs must be 3 distinct people
		if t == "chain" and (String(d["npc"]) == String(d["npc2"]) or String(d["npc"]) == String(d["npc3"]) or String(d["npc2"]) == String(d["npc3"])):
			bad += 1
			_log("M090: chain stops not distinct ", id)
	_check("all 294 generated defs valid (ids/text/types/zones/npcs/land)", bad == 0, "bad=" + str(bad))
	_log("M090: per-zone ", str(per_zone), " per-type ", str(per_type))
	_check("all 5 zones covered", int(per_zone["City"]) > 0 and int(per_zone["Village"]) > 0 and int(per_zone["Jungle"]) > 0 and int(per_zone["Mountain"]) > 0 and int(per_zone["Coast"]) > 0, str(per_zone))
	_check("all 11 templates used", int(per_type["talk"]) > 0 and int(per_type["deliver"]) > 0 and int(per_type["collect"]) > 0 and int(per_type["reach"]) > 0 and int(per_type["visit2"]) > 0 and int(per_type["help"]) > 0 and int(per_type["night"]) > 0 and int(per_type["beach"]) > 0 and int(per_type["chain"]) > 0 and int(per_type["help2"]) > 0 and int(per_type["collect2"]) > 0, str(per_type))
	_check("new templates: 40 each", int(per_type["night"]) == 40 and int(per_type["beach"]) == 40 and int(per_type["chain"]) == 40 and int(per_type["help2"]) == 40 and int(per_type["collect2"]) == 40, str(per_type))
	# determinism: rebuild and compare ids + titles
	var rebuilt: Array = MissionsData.build_generated()
	rebuilt.append_array(MissionsData.build_new())
	var det_ok := rebuilt.size() == GEN_COUNT + NEW_COUNT
	for i in rebuilt.size():
		var a: Dictionary = rebuilt[i]
		var b: Dictionary = missions.ALL_DEFS[ORIG_COUNT + i]
		if String(a["id"]) != String(b["id"]) or String(a["title"]) != String(b["title"]):
			det_ok = false
			break
	_check("generated data deterministic on rebuild", det_ok)

# ---- real-chime + duck wiring (sound cannot be HEARD on this VM) ----
# v0.9.0 Update 3 (Worker 1): CLEAN chime wiring — the -80 dB mute
# and missions.gd's second chime player are REMOVED. One audio
# source: MissionEffects "MissionChime", playing the REAL
# mission_complete.ogg for accept / progress / complete. The old
# checks below (missions._chime_player, -80 dB silenced) asserted
# the workaround and are replaced by the clean expectations.
func _check_sound_wiring() -> void:
	_check("missions has no second chime player (single source)", missions.get_node_or_null("MissionRealChime") == null)
	var fx: MissionEffects = missions.effects
	_check("effects node exists", fx != null)
	var chime: Node = null
	if fx != null:
		chime = fx.get_node_or_null("MissionChime")
	_check("effects MissionChime player exists", chime != null)
	if chime != null and chime is AudioStreamPlayer:
		_check("MissionChime NOT muted (-80 dB hack gone)", (chime as AudioStreamPlayer).volume_db > -79.0, "vol=" + str((chime as AudioStreamPlayer).volume_db))
	if fx != null:
		var a = fx.get("_sounds")
		var acc = a.get("accept") if a is Dictionary else null
		var pro = a.get("progress") if a is Dictionary else null
		var com = a.get("complete") if a is Dictionary else null
		_check("accept chime is the real OGG (not synth WAV)", acc is AudioStreamOggVorbis)
		_check("progress chime is the real OGG (not synth WAV)", pro is AudioStreamOggVorbis)
		_check("complete chime is the real OGG (not synth WAV)", com is AudioStreamOggVorbis)
		_check("accept/progress/complete share one recording", acc == pro and pro == com)
	# duck_brief(): call the missions path and watch the duck level move.
	# Check SYNCHRONOUSLY: the duck hold is only 1.2 s and VM frames
	# are slow, so awaiting frames first could miss it entirely.
	var before := sound.debug_state()
	missions._duck()
	var ducked := sound.debug_state()
	_log("M090: duck before=", before, " after=", ducked)
	_check("duck_brief() called from missions ducks sound", "duck=1.0" in ducked, ducked)
	# the real chime actually plays (player reports playing) — check
	# synchronously for the same slow-frame reason.
	if fx != null:
		fx.accept_burst(Vector3(0, 50, 1200), "probe")
		var p := fx.get_node_or_null("MissionChime") as AudioStreamPlayer
		_check("real chime plays on accept", p != null and p.playing)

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
	# headless (no rendering): get_image() returns null — skip quietly
	# instead of erroring; screenshots are a bonus, not a check.
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_log("M090: shot skipped (headless, no image) ", name)
		return
	img.save_png("res://screenshots/%s.png" % name)
	_log("M090: shot saved ", name)

func _talk_to(npc_name: String) -> void:
	await _tp(_npc_pos(npc_name) + Vector3(2, 0, 0))
	missions.try_interact()
	await _frames(2)
	hud.hide_dialogue()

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
			await _talk_to(String(d["npc"]))
		"deliver":
			await _talk_to(String(d["npc"]))
			await _talk_to(String(d["npc2"]))
		"chain":
			await _talk_to(String(d["npc"]))
			await _talk_to(String(d["npc2"]))
			await _talk_to(String(d["npc3"]))
		"collect", "beach", "collect2":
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
		"reach", "night":
			await _tp(Vector3(d["pos"]))
			await _frames(2)
		"visit2":
			await _tp(Vector3(d["pos"]))
			await _frames(2)
			await _tp(Vector3(d["pos2"]))
			await _frames(2)
		"help":
			await _talk_to(String(d["npc"]))
			await _tp(Vector3(d["pos"]))
			await _frames(2)
		"help2":
			await _talk_to(String(d["npc"]))
			await _tp(Vector3(d["pos"]))
			await _frames(2)
			await _tp(Vector3(d["pos2"]))
			await _frames(2)
	return bool(missions.completed[start])

# ---- original 6, same teleports as the v0.6.0 final runner ----
func _play_original_6() -> void:
	_check("start: mission 0 is Welcome", missions.active_idx == 0 and String(missions.current_def()["id"]) == "welcome")
	# board renders for an ORIGINAL mission too (fallbacks in _disp)
	missions.board.open_board()
	await _frames(3)
	await _shot("mission_board_start_v090")
	missions.board.close_board()
	await _frames(2)
	_check("board opens/closes on original mission 0", not missions.board.is_open())
	# 0 welcome: talk to Rahim
	await _tp(Vector3(10, 0, 1024), 0.0)
	missions.try_interact()
	await _frames(2)
	_log("M090: dialogue open=", hud.is_dialogue_open(), " active=", missions.active_idx)
	_check("orig 0 welcome (talk Rahim)", missions.active_idx == 1)
	hud.hide_dialogue()
	# 1 delivery: Karim -> Jamal
	await _tp(Vector3(300, 0, 1516), 0.0)
	missions.try_interact()
	await _frames(2)
	_log("M090: delivery parcel=", missions.parcel, " progress=", missions.progress)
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
	_log("M090: herbs collected=", missions.herbs_collected, "/5")
	_check("orig 2 herbs 5/5", missions.active_idx == 3 and missions.herbs_collected == 5)
	await _shot("mission_herbs_v090")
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
			_log("M090: STUCK at gen ", i, " active=", missions.active_idx, " progress=", missions.progress, " target=", str(missions.current_target_pos()))
			break
	_log("M090: sequence done, active_idx=", missions.active_idx, " gold=", missions.gold)

# ---- one jump-played mission per NEW template ----
func _play_new_templates() -> void:
	var wants := [
		["Mountain", "night"],
		["Coast", "beach"],
		["City", "chain"],
		["Village", "help2"],
		["Jungle", "collect2"],
	]
	for w in wants:
		var zone: String = w[0]
		var typ: String = w[1]
		var target := -1
		for i in range(ORIG_COUNT + GEN_COUNT, missions.ALL_DEFS.size()):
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
		# v0.9.0 Update 3 (verifier): night missions now have a
		# daylight gate (W1) — jump-play them at night, else the gate
		# correctly blocks them and this check would fail for the
		# wrong reason. Restore day after.
		var dn: Node = main.get_node_or_null("DayNight")
		if typ == "night" and dn != null:
			dn.set_time(22.0)
		missions._activate(target)
		await _frames(2)
		var ok := await _play_current()
		if typ == "night" and dn != null:
			dn.set_time(10.0)
		_check("jump-play new %03d %s (%s, %s)" % [target, String(d2["title"]), typ, zone], ok and missions.completed[target], "gold=" + str(missions.gold))

# ---- save / load round-trip through the REAL save file ----
func _test_save_load() -> void:
	# mid-chain save: jump to an unplayed chain, do stop 1, save to
	# disk via SaveSystem, reload from disk, verify step survives.
	var chain_target := -1
	for i in range(ORIG_COUNT + GEN_COUNT, missions.ALL_DEFS.size()):
		var d: Dictionary = missions.ALL_DEFS[i]
		if String(d["type"]) == "chain" and not bool(missions.completed[i]):
			chain_target = i
			break
	_check("mid-chain test: chain mission found", chain_target >= 0)
	if chain_target >= 0:
		missions._activate(chain_target)
		await _frames(2)
		var cd: Dictionary = missions.ALL_DEFS[chain_target]
		await _talk_to(String(cd["npc"]))
		_check("mid-chain: stop 1 done (chain_step==1, parcel)", missions.chain_step == 1 and missions.parcel, "step=" + str(missions.chain_step) + " parcel=" + str(missions.parcel))
		var ok_save := SaveSystem.save_game(player.global_position, player.yaw, 0, 1, missions.save_state(), true)
		_check("mid-chain: SaveSystem.save_game ok", ok_save)
		var loaded := SaveSystem.load_game()
		var lm: Dictionary = loaded.get("missions", {})
		_check("mid-chain: save file keeps gold", int(lm.get("gold", -1)) == missions.gold, "file gold=" + str(int(lm.get("gold", -1))))
		_check("mid-chain: save file keeps chain_step==1", int(lm.get("chain_step", -1)) == 1, "file step=" + str(int(lm.get("chain_step", -1))))
		_check("mid-chain: save file keeps parcel", bool(lm.get("parcel", false)))
		missions.load_state(lm)
		_check("mid-chain load: chain_step==1 + parcel", missions.chain_step == 1 and missions.parcel, "step=" + str(missions.chain_step))
		_check("mid-chain load: progress==1", missions.progress == 1, "progress=" + str(missions.progress))
		var ok2 := await _play_current()
		_check("mid-chain mission completes after load", ok2 and missions.completed[chain_target], "")
	# mid-collect2 save: jump to an unplayed collect2, pick 1 orb,
	# save, load, verify 1 orb stays collected, then finish it.
	var c2_target := -1
	for i in range(ORIG_COUNT + GEN_COUNT, missions.ALL_DEFS.size()):
		var d: Dictionary = missions.ALL_DEFS[i]
		if String(d["type"]) == "collect2" and not bool(missions.completed[i]):
			c2_target = i
			break
	_check("mid-collect2 test: collect2 mission found", c2_target >= 0)
	if c2_target >= 0:
		missions._activate(c2_target)
		await _frames(2)
		var orbs: Array = missions._gen_collect.duplicate()
		_check("mid-collect2: 5 orbs built", orbs.size() == 5, "got=" + str(orbs.size()))
		if not orbs.is_empty():
			await _tp(Vector3(orbs[0]["pos"]))
			await _frames(2)
			_check("mid-collect2: 1 orb picked", missions.gen_collected == 1, "got=" + str(missions.gen_collected))
			SaveSystem.save_game(player.global_position, player.yaw, 0, 1, missions.save_state(), true)
			var loaded2 := SaveSystem.load_game()
			var lm2: Dictionary = loaded2.get("missions", {})
			_check("mid-collect2: save file keeps gen_collected==1", int(lm2.get("gen_collected", -1)) == 1, "file=" + str(int(lm2.get("gen_collected", -1))))
			_check("mid-collect2: save file keeps gen_taken (1 taken)", (lm2.get("gen_taken", []) as Array).count(true) == 1, str(lm2.get("gen_taken", [])))
			missions.load_state(lm2)
			_check("mid-collect2 load: gen_collected==1", missions.gen_collected == 1, "got=" + str(missions.gen_collected))
			var taken_n := 0
			for h in missions._gen_collect:
				if bool(h["taken"]):
					taken_n += 1
			_check("mid-collect2 load: 1 orb hidden", taken_n == 1, "got=" + str(taken_n))
			var ok3 := await _play_current()
			_check("mid-collect2 mission completes after load", ok3 and missions.completed[c2_target], "")
	# general round-trip: 300 completed entries + gold
	var s := missions.save_state()
	_check("save has 300 completed entries", (s["completed"] as Array).size() == TOTAL_COUNT, "got=" + str((s["completed"] as Array).size()))
	_check("save has gold > 0", int(s["gold"]) > 0, "gold=" + str(int(s["gold"])))
	var saved_active := missions.active_idx
	var saved_gold := missions.gold
	missions.load_state(s)
	_check("load restores active_idx", missions.active_idx == saved_active, "got=" + str(missions.active_idx))
	_check("load restores gold", missions.gold == saved_gold, "got=" + str(missions.gold))

# ---- board UI: open, geometry, 300-scale stress ----
func _test_board() -> void:
	_check("board exists", missions.board != null)
	if missions.board == null:
		return
	missions.board.open_board()
	await _frames(3)
	missions.board.refresh()
	await _frames(2)
	var panel_rect := missions.board._panel.get_global_rect()
	var map_rect := hud._minimap_rect.get_global_rect()
	_log("M090: board panel rect=", str(panel_rect), " minimap rect=", str(map_rect))
	_check("board panel is exactly 720x640", panel_rect.size == Vector2(720, 640), "size=" + str(panel_rect.size))
	_check("board panel does NOT cover minimap", not panel_rect.intersects(map_rect))
	var btns_ok := true
	for b in hud._touch_buttons:
		var br := (b as Control).get_global_rect()
		if panel_rect.intersects(br):
			btns_ok = false
			_log("M090: panel overlaps touch button ", (b as Button).text, " rect=", str(br))
	_check("board panel does NOT cover INTERACT/JUMP/SPRINT", btns_ok)
	_check("board header shows /300", "/300" in missions.board._header_done.text, missions.board._header_done.text)
	_check("board open button visible", missions.board._open_btn.visible)
	await _shot("mission_board_v090")
	missions.board.close_board()
	await _frames(2)
	_check("board closes cleanly", not missions.board.is_open() and not missions.board._panel.visible)
	# 300-scale stress: mark 299 missions done (test-only mutation),
	# open the board, verify the panel does NOT grow and the done
	# list scrolls instead of clipping.
	var saved_completed: Array = missions.completed.duplicate()
	var saved_active2 := missions.active_idx
	for i in missions.completed.size():
		missions.completed[i] = true
	missions.completed[missions.active_idx] = false
	missions.board.open_board()
	await _frames(3)
	missions.board.refresh()
	await _frames(2)
	var stress_rect := missions.board._panel.get_global_rect()
	_log("M090: board stress panel rect=", str(stress_rect), " done label=", missions.board._done_label.text)
	_check("board panel still 720x640 with 299 done", stress_rect.size == Vector2(720, 640), "size=" + str(stress_rect.size))
	_check("board done label shows 299", "299" in missions.board._done_label.text, missions.board._done_label.text)
	await _shot("mission_board_299done")
	missions.board.close_board()
	await _frames(2)
	missions.completed = saved_completed
	missions.active_idx = saved_active2
	_check("board stress state restored", missions.mission_state(saved_active2) == 1)
	# complete one more mission and catch the "Mission Complete!"
	# banner + effects in frame
	# v0.9.0 Update 3 (verifier): the next mission here (idx 105) is
	# a night mission — play it at night or the daylight gate blocks it.
	var before := missions.active_idx
	var bd: Dictionary = missions.ALL_DEFS[before] if before < missions.ALL_DEFS.size() else {}
	var dn2: Node = main.get_node_or_null("DayNight")
	if String(bd.get("type", "")) == "night" and dn2 != null:
		dn2.set_time(22.0)
	var ok := await _play_current()
	_check("one more mission completes for banner shot", ok, "active was " + str(before))
	await _frames(1)
	await _shot("mission_complete_v090")
