# v1.0.0 FINAL (Worker 6) — FOLLOW-UP probe for the 2 E2E FAILs.
# The final E2E (tests/e2e_v100_final.log, one uninterrupted run,
# 130 PASS / 2 FAIL) failed exactly two checks, both with the
# signature of VM frame-time artefacts, not game defects:
#  1) "pedestrians walk (moved in 5 s)" — 0/14 moved in 5 s wall.
#     At full-build VM frame times (~5-8 s/frame) 5 s wall can pass
#     ZERO process frames (documented in e2e_v090_final.gd
#     _check_pedestrians_long; the v090 final needed the same
#     re-probe). Correct check: 30 s wall, moved >= 3.
#  2) "beacon returns after beauty ends (alpha 1)" — alpha 0.22
#     after only 3 frames. 0.22 is mid-fade, not stuck: the beacon
#     alpha restores over game time, and 3 VM frames is ~0.4 s of
#     game time. Correct check: wait 3 real seconds, then alpha > 0.9.
# This probe runs both corrected checks in one world build.
# Run (xvfb, WITH tests/godot.lock held):
#   xvfb-run -a -s "-screen 0 1920x1080x24" ~/.local/bin/godot471 \
#     --path . --resolution 1920x1080 --rendering-driver opengl3 \
#     res://tests/probe_v100_final_followup.tscn
# Log: tests/probe_v100_final_followup.log
extends Node

const Beauty = preload("res://scripts/beauty.gd")

var main: Node
var world: World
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
		_logf.flush()

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("FOLLOWUP: PASS ", tag, " ", info)
	else:
		_fail += 1
		_log("FOLLOWUP: FAIL ", tag, " ", info)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _beacon_alpha() -> float:
	var beacon: Node3D = missions._beacon
	if beacon == null:
		return -1.0
	for ch in beacon.get_children():
		if ch is MeshInstance3D:
			var m = (ch as MeshInstance3D).material_override as StandardMaterial3D
			if m != null:
				return m.albedo_color.a
	return -1.0

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_v100_final_followup.log", FileAccess.WRITE)
	_log("FOLLOWUP: started (pedestrians-long + beacon-restore)")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await _frames(2)
	world = main.get_node("World")
	var home = main.get_node("Home")
	home.quality = 1
	world.quality = 1
	home.fps_booster = false
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log("FOLLOWUP: BUILD TIMEOUT FAIL")
			_logf.close()
			get_tree().quit(1)
			return
	_log("FOLLOWUP: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	missions = world.missions
	# --- 1) Pedestrians, 30 s wall (the corrected check) ---
	var npcs = world.npcs
	var before: Array = npcs.pedestrian_debug()
	_log("FOLLOWUP: pedestrians count=", npcs.pedestrian_count())
	await _wait_s(30.0)
	var after: Array = npcs.pedestrian_debug()
	var moved := 0
	var total := 0
	for i in mini(before.size(), after.size()):
		var p0: Vector3 = before[i]["pos"]
		var p1: Vector3 = after[i]["pos"]
		total += 1
		if p0.distance_to(p1) > 0.5:
			moved += 1
	_log("FOLLOWUP: pedestrians moved ", moved, "/", total, " in 30 s wall")
	_check("pedestrians walk (moved in 30 s wall)", moved >= 3, "moved=" + str(moved) + "/" + str(total))
	# --- 2) Beacon hide/restore with a real wait ---
	var hidden: Array = Beauty.enable(main)
	var effects: Node = missions.get("effects")
	_check("beauty effects node found", effects != null and effects.has_method("set_beauty_hidden"))
	if effects != null and effects.has_method("set_beauty_hidden"):
		effects.set_beauty_hidden(true)
		await _frames(4)
		var a0 := _beacon_alpha()
		_log("FOLLOWUP: beacon alpha hidden=", a0)
		_check("beauty hides beacon (beam alpha 0)", is_equal_approx(a0, 0.0), "alpha=" + str(a0))
		effects.set_beauty_hidden(false)
		# CORRECTION (run 2): the run-1 FAIL (alpha 0.0 after a 3 s
		# wait) was MY probe's error, not a game bug. Two things:
		#  (a) The beam's CORRECT restored alpha is 0.22, not 1.0:
		#      _set_beacon_alpha() maps any a>0 to the tamed 0.22
		#      (mission_effects.gd), and _tame_beacon() sets the
		#      beam to Color(1.0, 0.8, 0.15, 0.22). The E2E's
		#      "> 0.9" expectation is stale (pre-tame) — its sampled
		#      0.22 WAS the correct restore.
		#  (b) Beauty.enable() hides the HUD, so the effects
		#      auto-detect (_beauty_auto = playing + HUD hidden)
		#      keeps the beacon hidden until the HUD comes back.
		#      Run 1 sampled BEFORE Beauty.disable(), while the
		#      auto-hide was still legitimately active. Restore
		#      the HUD FIRST, then sample.
		Beauty.disable(hidden)
		await _wait_s(3.0)
		await _frames(4)
		var a1 := _beacon_alpha()
		_log("FOLLOWUP: beacon alpha after HUD restore + 3 s=", a1)
		_check("beacon returns after beauty ends (alpha 0.22 tamed)", absf(a1 - 0.22) < 0.05, "alpha=" + str(a1))
	Beauty.disable(hidden)
	await _frames(4)
	_log("FOLLOWUP: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_logf.close()
	get_tree().quit(0 if _fail == 0 else 1)
