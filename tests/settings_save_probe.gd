# v0.7.0 W3 — SAVE/LOAD micro-probe (no world build, no rendering).
# Verifies SaveSystem.save_settings / load_settings round-trip and
# that save_game (6-arg call, as Main makes it) preserves settings
# keys it does not know about. Log: tests/e2e_v070_save.log
extends Node

func _ready() -> void:
	var logf := FileAccess.open("res://tests/e2e_v070_save.log", FileAccess.WRITE)
	var fails := 0
	# 1) settings round-trip, incl. Ultra + custom res + dynamic off
	SaveSystem.save_settings(3, true, 0.75, false)
	var s := SaveSystem.load_settings()
	var ok1 := int(s["quality"]) == 3 and bool(s["fps_booster"]) and is_equal_approx(float(s["res_scale"]), 0.75) and not bool(s["dynamic_res"])
	print("W3-SAVE: roundtrip quality=", s["quality"], " booster=", s["fps_booster"], " res=", s["res_scale"], " dyn=", s["dynamic_res"], " ", "PASS" if ok1 else "FAIL")
	logf.store_line("W3-SAVE: roundtrip quality=%s booster=%s res=%s dyn=%s %s" % [str(s["quality"]), str(s["fps_booster"]), str(s["res_scale"]), str(s["dynamic_res"]), "PASS" if ok1 else "FAIL"])
	if not ok1:
		fails += 1
	# 2) save_game with the OLD 6-arg call must NOT wipe the settings
	SaveSystem.save_game(Vector3(10, 12, 1020), 0.5, 0, 2, {}, true)
	s = SaveSystem.load_settings()
	var ok2 := int(s["quality"]) == 3 and is_equal_approx(float(s["res_scale"]), 0.75) and not bool(s["dynamic_res"])
	print("W3-SAVE: save_game preserves settings quality=", s["quality"], " res=", s["res_scale"], " dyn=", s["dynamic_res"], " ", "PASS" if ok2 else "FAIL")
	logf.store_line("W3-SAVE: save_game preserves settings quality=%s res=%s dyn=%s %s" % [str(s["quality"]), str(s["res_scale"]), str(s["dynamic_res"]), "PASS" if ok2 else "FAIL"])
	if not ok2:
		fails += 1
	# 3) save_game WITH the new params stores them
	SaveSystem.save_game(Vector3(10, 12, 1020), 0.5, 0, 3, {}, false, 0.6, 1)
	var g := SaveSystem.load_game()
	# Note: fps_booster is NOT a new param — the on-disk value (true,
	# from test 1) is authoritative and preserved, even though this
	# call passed false. Only res_scale / dynamic_res are explicit
	# overrides here.
	var ok3 := int(g["quality"]) == 3 and is_equal_approx(float(g["res_scale"]), 0.6) and bool(g["dynamic_res"]) and bool(g["fps_booster"])
	print("W3-SAVE: save_game new params quality=", g["quality"], " res=", g["res_scale"], " dyn=", g["dynamic_res"], " booster=", g["fps_booster"], " ", "PASS" if ok3 else "FAIL")
	logf.store_line("W3-SAVE: save_game new params quality=%s res=%s dyn=%s booster=%s %s" % [str(g["quality"]), str(g["res_scale"]), str(g["dynamic_res"]), str(g["fps_booster"]), "PASS" if ok3 else "FAIL"])
	if not ok3:
		fails += 1
	# Restore sane defaults for the user.
	SaveSystem.save_settings(1, true, 1.0, true)
	print("W3-SAVE: DONE fails=", fails, " ", "PASS" if fails == 0 else "FAIL")
	logf.store_line("W3-SAVE: DONE fails=%d %s" % [fails, "PASS" if fails == 0 else "FAIL"])
	logf.flush()
	logf.close()
	get_tree().quit()
