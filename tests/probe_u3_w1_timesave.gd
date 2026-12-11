# v0.9.0 Update 3 Worker 1 — time-of-day save/load probe.
# Full world build at Low, one uninterrupted run. Sets the time,
# saves through Main._save_now() (the real save path), then resumes
# through Main._on_play_requested(true) (the real load path) and
# checks the restored hour. Log: tests/probe_u3_time_save.log
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD
var day_night: Node
var _logf: FileAccess
var _pass := 0
var _fail := 0

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null, i = null, j = null, k = null, l = null, m = null, n = null, o = null, p = null) -> void:
	var txt := ""
	for q in [a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p]:
		if q != null:
			txt += str(q) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _check(tag: String, ok: bool, info: String = "") -> void:
	if ok:
		_pass += 1
		_log("U3W1-TIME: PASS ", tag, info)
	else:
		_fail += 1
		_log("U3W1-TIME: FAIL ", tag, info)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _saved_hour() -> float:
	var cfg := ConfigFile.new()
	var err := cfg.load("user://save.cfg")
	if err != OK:
		return -99.0
	return float(cfg.get_value("time", "hour", -99.0))

# Set time -> save -> disturb the live clock -> resume from the save
# -> check the restored hour. No awaits between the resume call and
# the check (the load path runs synchronously when built).
func _round_trip(hour: float, label: String) -> void:
	day_night.set_time(hour)
	await _frames(2)
	# The live clock drifts ~0.02 h per VM frame (cycle runs in
	# _process), so capture the hour AT save time — that is the
	# value the save must carry, not the hour set above.
	var want: float = day_night.hour()
	_log("U3W1-TIME: [", label, "] live hour at save=", want, " (set ", hour, ")")
	main._save_now()
	var on_disk := _saved_hour()
	_check(label + " saved hour on disk == live hour at save", absf(on_disk - want) < 0.01, "disk=" + str(on_disk) + " want=" + str(want))
	day_night.set_time(10.0) # disturb: pretend a fresh 10:00 start
	main._on_play_requested(true)
	var restored: float = day_night.hour()
	_check(label + " resumed hour == saved hour", absf(restored - want) < 0.05, "restored=" + str(restored) + " saved=" + str(want))
	_log("U3W1-TIME: [", label, "] restored clock=", day_night.clock_string())

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_time_save.log", FileAccess.WRITE)
	_log("U3W1-TIME: probe started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	hud = main.get_node("HUD")
	day_night = main.get_node("DayNight")
	var home = main.get_node("Home")
	home.quality = 0
	home.fps_booster = false
	world.quality = 0
	world.fps_booster = false
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_log("U3W1-TIME: BUILD TIMEOUT after 300s FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("U3W1-TIME: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	_check("fresh start is 10:00", absf(day_night.hour() - 10.0) < 0.1, "hour=" + str(day_night.hour()))
	await _round_trip(22.0, "night 22:00")
	await _round_trip(3.5, "early morning 03:30")
	_log("U3W1-TIME: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_log("U3W1-TIME: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()
