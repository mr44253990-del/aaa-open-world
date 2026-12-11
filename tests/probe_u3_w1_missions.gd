# v0.9.0 Update 3 Worker 1 — beacon grounding + night gate + clean chime probe.
# Full world build at Low, one uninterrupted run.
# Log: tests/probe_u3_beacon.log
extends Node

var main: Node
var world: World
var player: Player
var hud: HUD
var missions: Missions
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
		_log("U3W1-BEACON: PASS ", tag, info)
	else:
		_fail += 1
		_log("U3W1-BEACON: FAIL ", tag, info)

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
	if world.streamer != null:
		world.streamer.update_streaming(Vector3.ZERO)
	await _wait_s(1.5)

func _night_idx(zone: String) -> int:
	for i in range(100, missions.ALL_DEFS.size()):
		var d: Dictionary = missions.ALL_DEFS[i]
		if String(d["type"]) == "night" and String(d.get("zone", "")) == zone:
			return i
	return -1

# Activate mission idx with the player parked far from its target,
# wait for the beacon refresh, then compare beacon y vs terrain y.
func _check_beacon(idx: int, label: String) -> void:
	var d: Dictionary = missions.ALL_DEFS[idx]
	var tp := Vector3(d["pos"])
	var ground := world.ground_height(tp.x, tp.z)
	missions._activate(idx)
	await _tp(Vector3(-3500, 0, -3500)) # far from every target (>25 m hide rule)
	await _frames(3)
	var b := missions.get("_beacon") as Node3D
	var by := -9999.0
	var vis := false
	if b != null:
		by = b.position.y
		vis = b.visible
	_log("U3W1-BEACON: [", label, "] idx=", idx, " target=(", tp.x, ",", tp.z, ") ground=", ground, " beacon_y=", by, " visible=", vis)
	_check(label + " beacon sits on terrain (|beacon_y - ground| < 1.0)", absf(by - ground) < 1.0, "beacon_y=" + str(by) + " ground=" + str(ground))
	_check(label + " beacon visible (player far away)", vis)
	_check(label + " beacon NOT at the def's raw y=0", by != 0.0, "beacon_y=" + str(by) + " ground=" + str(ground))

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u3_beacon.log", FileAccess.WRITE)
	_log("U3W1-BEACON: probe started")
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
			_log("U3W1-BEACON: BUILD TIMEOUT after 300s FAIL")
			_logf.close()
			get_tree().quit()
			return
	_log("U3W1-BEACON: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	missions = world.missions
	# --- beacon: original reach missions (peak ~569 m, lighthouse ~1 m) ---
	await _check_beacon(3, "peak (500,-3400)")
	await _check_beacon(4, "lighthouse (-1750,2950)")
	# --- beacon: generated night missions, city (~12 m) + jungle ---
	var city_night := _night_idx("City")
	var jungle_night := _night_idx("Jungle")
	_check("city night mission found", city_night >= 100, "idx=" + str(city_night))
	_check("jungle night mission found", jungle_night >= 100, "idx=" + str(jungle_night))
	if city_night >= 0:
		await _check_beacon(city_night, "night/City")
	if jungle_night >= 0:
		await _check_beacon(jungle_night, "night/Jungle")
	# --- night gate: day blocks, night completes ---
	if city_night >= 0:
		missions._activate(city_night)
		var nd: Dictionary = missions.ALL_DEFS[city_night]
		var ntp := Vector3(nd["pos"])
		day_night.set_time(12.0)
		await _frames(2)
		_check("daytime: is_night() == false", not day_night.is_night(), "hour=" + str(day_night.hour()))
		await _tp(ntp) # stand ON the landmark at noon
		await _frames(3)
		_check("night mission NOT completed in daylight", not bool(missions.completed[city_night]) and missions.active_idx == city_night,
			"active_idx=" + str(missions.active_idx) + " completed=" + str(missions.completed[city_night]))
		day_night.set_time(22.0)
		await _frames(3)
		_check("night: is_night() == true", day_night.is_night(), "hour=" + str(day_night.hour()))
		_check("night mission completes at night (player still on landmark)", bool(missions.completed[city_night]) and missions.active_idx == city_night + 1,
			"active_idx=" + str(missions.active_idx) + " completed=" + str(missions.completed[city_night]))
	# --- clean chime: one real OGG source, no synth, no -80 dB mute ---
	var fx: MissionEffects = missions.effects
	_check("effects node exists", fx != null)
	_check("missions has no second chime player (MissionRealChime gone)", missions.get_node_or_null("MissionRealChime") == null)
	var chime := fx.get_node_or_null("MissionChime") as AudioStreamPlayer if fx != null else null
	_check("effects MissionChime player exists", chime != null)
	if chime != null:
		_check("MissionChime NOT muted (vol > -79 dB)", chime.volume_db > -79.0, "vol=" + str(chime.volume_db))
	if fx != null:
		var snds: Dictionary = fx.get("_sounds")
		var acc = snds.get("accept")
		var pro = snds.get("progress")
		var com = snds.get("complete")
		_check("accept chime is real OGG (not synth WAV)", acc is AudioStreamOggVorbis)
		_check("progress chime is real OGG (not synth WAV)", pro is AudioStreamOggVorbis)
		_check("complete chime is real OGG (not synth WAV)", com is AudioStreamOggVorbis)
		_check("accept/progress/complete share one recording", acc == pro and pro == com)
		fx.accept_burst(Vector3(0, 50, 1200), "probe")
		var p := fx.get_node_or_null("MissionChime") as AudioStreamPlayer
		_check("real chime plays on accept", p != null and p.playing)
	_log("U3W1-BEACON: SUMMARY pass=", _pass, " fail=", _fail, " ", "PASS" if _fail == 0 else "FAIL")
	_log("U3W1-BEACON: DONE")
	if _logf != null:
		_logf.close()
	get_tree().quit()
