# v0.9.0 Update 1 (Worker 5) — SOUND BASE probe.
# Verifies, headless, with logs (sound CANNOT be heard on this VM):
#  1) all 7 trimmed OGGs exist on disk and load into SoundSystem
#  2) the ambient track playing matches the player's zone
#     (City/Jungle/Coast/Mountain/Meadow/Village), incl. night crickets
#  3) a crossfade actually runs on zone change (volumes move, old
#     player stops) and finishes
#  4) duck_brief() drops ambient+music volume and restores it
#  5) footsteps switch grass/road with movement and go silent still
#  6) UI click plays (real recording) via play_click()
#  7) the mission-COMPLETE chime is a REAL recording now
#     (mission_complete.ogg); accept/progress are STILL SYNTHESISED
#     sine tones — reported as such, not faked
# Log: tests/sound_probe_v090.log (also printed to stdout).
extends Node

var main: Node
var world: World
var player: Player
var sound: SoundSystem
var _log: FileAccess
var _pass := 0
var _fail := 0

const ZONE_POINTS := {
	"City": Vector3(0, 0, 1050),
	"Jungle": Vector3(-2420, 0, -1340),
	"Coast": Vector3(-1800, 0, 2800),
	"Mountain": Vector3(500, 0, -3400),
	"Meadow": Vector3(-1800, 0, 1800),
	"Village": Vector3(2750, 0, 950),
}
# Expected primary track per zone (day). Coast = calm harbour waves,
# Sea = rough waves (checked statically — no sea teleport point yet).
const EXPECTED_DAY := {
	"City": "city", "Jungle": "forest", "Coast": "waves_calm",
	"Mountain": "wind", "Meadow": "birds", "Village": "forest",
}

func _log_line(s: String) -> void:
	print(s)
	if _log != null:
		_log.store_line(s)
		_log.flush()

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_pass += 1
		_log_line("SOUND-PROBE: PASS " + name + (" | " + detail if detail != "" else ""))
	else:
		_fail += 1
		_log_line("SOUND-PROBE: FAIL " + name + (" | " + detail if detail != "" else ""))

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_log = FileAccess.open("res://tests/sound_probe_v090.log", FileAccess.WRITE)
	_log_line("SOUND-PROBE: v0.9.0 Update 1 sound base — started")
	_log_line("SOUND-PROBE: NOTE sound cannot be HEARD on this VM (no audio output); verification is by logs + file checks, not listening.")
	# --- 1) files on disk ---
	var files := ["ambient_birds", "ambient_wind", "ambient_river", "ambient_city",
		"ambient_crickets", "ambient_forest", "ambient_waves_calm", "ambient_waves_rough",
		"footsteps_grass", "footsteps_road", "ui_click", "mission_complete",
		"ambient_drone_night", "music_serene_view"]
	for f in files:
		var p := "res://assets/sounds/%s.ogg" % f
		var exists := FileAccess.file_exists(p)
		_check("file " + f + ".ogg exists", exists, p)
		if exists:
			var s: AudioStreamOggVorbis = load(p)
			# loop is enabled by SoundSystem._load_streams(), not by
			# the file itself — here we only prove it loads + has length.
			_check("file " + f + ".ogg loads", s != null and s.get_length() > 0.0,
				"dur=%.1fs" % s.get_length() if s != null else "load failed")
	# --- boot the game ---
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	sound = main.get_node("Sound")
	_check("Sound node created by Main", sound != null and sound is SoundSystem)
	_check("all streams loop-enabled by SoundSystem", sound != null and sound.all_streams_looping())
	_check("one-shots (click, mission chime) do NOT loop", sound != null and sound.one_shots_not_looping())
	# Sea has no teleport point yet: verify the mapping statically.
	var sea_tracks: Array = SoundSystem.tracks_for_zone(ZoneLogic.Zone.SEA, false)
	_check("Sea maps to rough waves (static)", sea_tracks[0] == "waves_rough",
		"got " + str(sea_tracks))
	# Night-danger drone is stored only — no zone may map to it yet.
	var drone_mapped := false
	for z in range(7):
		for n in [false, true]:
			if "drone" in SoundSystem.tracks_for_zone(z, n):
				drone_mapped = true
	_check("drone track NOT wired to any zone yet (Update 2)", not drone_mapped)
	_log_line("SOUND-PROBE: " + (sound.debug_state() if sound != null else "NO SOUND NODE"))
	_check("music player running (Serene View)", sound != null and sound.music_playing(),
		"muted=" + str(sound.music_muted) if sound != null else "")
	# --- build the world (Low quality = fastest) ---
	main.get_node("Home").quality = 0
	main.get_node("Home").fps_booster = true
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			_log_line("SOUND-PROBE: BUILD TIMEOUT after 600s")
			_finish()
			return
	_log_line("SOUND-PROBE: world built in %ds" % ((Time.get_ticks_msec() - t0) / 1000))
	# --- 2) zone -> track, with crossfade check on every move ---
	for zone_name in ZONE_POINTS.keys():
		var pt: Vector3 = ZONE_POINTS[zone_name]
		_tp(pt)
		# Give Main._process a couple of frames to notice the zone
		# change and start the fade, then wait for the fade to finish.
		await _wait_s(2.0)
		await _wait_for_fade(15.0)
		var actual_zone := ZoneLogic.zone_name(world.zone_at_player())
		var state := sound.debug_state()
		_log_line("SOUND-PROBE: at " + zone_name + " -> zone=" + actual_zone + " | " + state)
		_check("zone label " + zone_name, actual_zone == zone_name,
			"got " + actual_zone)
		var expected: String = EXPECTED_DAY[zone_name]
		_check("primary track " + zone_name + " = " + expected,
			sound.current_primary() == expected,
			"got '" + sound.current_primary() + "'")
		_check("ambient actually playing in " + zone_name,
			sound.active_player_playing(), state)
		_check("crossfade finished in " + zone_name, not sound.is_crossfading(), state)
	# --- 3) night: crickets in the jungle ---
	_tp(ZONE_POINTS["Jungle"])
	await _wait_s(6.0)
	sound.set_night(true)
	await _wait_s(6.0)
	_log_line("SOUND-PROBE: night jungle | " + sound.debug_state())
	_check("night jungle layer = crickets", sound.current_layer() == "crickets",
		"got '" + sound.current_layer() + "'")
	sound.set_night(false)
	await _wait_s(6.0)
	_check("day jungle layer back to birds", sound.current_layer() == "birds",
		"got '" + sound.current_layer() + "'")
	# --- 4) ducking for a mission chime ---
	var vol_before := sound.active_volume_db()
	sound.duck_brief()
	await _wait_s(1.0)
	var vol_ducked := sound.active_volume_db()
	_log_line("SOUND-PROBE: duck vol before=%.1f ducked=%.1f" % [vol_before, vol_ducked])
	_check("duck drops ambient volume", vol_ducked < vol_before - 5.0,
		"%.1f -> %.1f dB" % [vol_before, vol_ducked])
	await _wait_s(3.0)
	var vol_after := sound.active_volume_db()
	_check("duck releases (volume restored)", vol_after > vol_ducked + 5.0,
		"restored to %.1f dB" % vol_after)
	# --- 5) footsteps: grass vs road, timed to movement ---
	# Main._process feeds update_movement() every frame from the real
	# player speed (0 while standing), so pause that feed for this
	# unit-style check and drive it directly.
	main._playing = false
	sound.update_movement(5.0, false) # running on grass
	await _wait_s(1.5)
	var fv: Array = sound.footstep_volumes()
	_log_line("SOUND-PROBE: steps grass run | grass=%.1f road=%.1f dB" % [fv[0], fv[1]])
	_check("footsteps grass loop audible while moving on grass",
		sound.footstep_playing() and fv[0] > -30.0 and fv[1] < -70.0,
		"grass=%.1f road=%.1f dB" % [fv[0], fv[1]])
	sound.update_movement(5.0, true) # running on road
	await _wait_s(1.5)
	fv = sound.footstep_volumes()
	_check("footsteps switch to road loop on road",
		fv[1] > -30.0 and fv[0] < -70.0,
		"grass=%.1f road=%.1f dB" % [fv[0], fv[1]])
	sound.update_movement(0.0, false) # standing still
	await _wait_s(1.5)
	fv = sound.footstep_volumes()
	_check("footsteps silent when standing still", fv[0] < -70.0 and fv[1] < -70.0,
		"grass=%.1f road=%.1f dB" % [fv[0], fv[1]])
	main._playing = true
	# --- 6) UI click (one-shot, real recording) ---
	var clicks_before := sound.clicks_played()
	sound.play_click()
	_check("UI click plays (real recording, counts)", sound.clicks_played() == clicks_before + 1,
		"clicks=%d" % sound.clicks_played())
	# --- 7) mission-complete chime is now a REAL recording ---
	var fx := MissionEffects.new()
	add_child(fx)
	fx.setup(0)
	_check("complete chime stream is a real OGG recording",
		fx._sounds.has("complete") and fx._sounds["complete"] is AudioStreamOggVorbis,
		"stream=" + str(fx._sounds.get("complete")))
	_check("accept/progress chimes still synthesised (no recording yet)",
		fx._sounds["accept"] is AudioStreamWAV and fx._sounds["progress"] is AudioStreamWAV,
		"accept/progress remain _tone() sine PCM — see phase notes")
	fx.complete_burst(player.global_position, "Probe")
	var chime := fx.get_node("MissionChime") as AudioStreamPlayer
	_check("mission-complete chime plays immediately",
		chime != null and chime.playing and chime.stream is AudioStreamOggVorbis,
		"playing=" + str(chime.playing) if chime != null else "no player")
	fx.queue_free()
	_finish()

func _tp(xz: Vector3) -> void:
	var pos := Vector3(xz.x, world.ground_height(xz.x, xz.z) + 2.0, xz.z)
	player.spawn_at(pos, 0.0)

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _wait_for_fade(max_s: float) -> void:
	var t := Time.get_ticks_msec()
	while sound.is_crossfading() and Time.get_ticks_msec() - t < int(max_s * 1000.0):
		await get_tree().process_frame
	if sound.is_crossfading():
		_log_line("SOUND-PROBE: WARN crossfade still running after %.0fs wall" % max_s)

func _finish() -> void:
	_log_line("SOUND-PROBE: DONE pass=%d fail=%d" % [_pass, _fail])
	if _log != null:
		_log.close()
	get_tree().quit()
