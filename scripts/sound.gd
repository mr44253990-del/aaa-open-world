# RAKIB OPEN WORLD — sound system (v0.9.0 Update 1, Worker 5: SOUND BASE)
# REAL recordings only — all streams are trimmed Mixkit loops in
# res://assets/sounds/ (see tests/phase_notes_v090_sound.md for sources).
# Nothing here is synthesised: if a track file is missing the player
# stays silent and logs SOUND: MISSING, it never falls back to a beep.
#
# Structure: two ambient players (A/B) so zone changes crossfade,
# one secondary-layer player (birds over forest, crickets at night),
# one music player (Serene View loop). Main calls update_zone() once
# per frame; the node only acts when the zone / night state changes.
# Ducking: duck_brief() lowers ambient+music for a mission chime.
# The call site in missions.gd is NOT wired yet (missions.gd is owned
# by another worker) — the API is ready and the probe exercises it.
#
# NOTE: sound cannot be HEARD on this VM (no audio output) — the
# headless probe verifies by logs + file checks: which track is
# assigned per zone, that the player is playing, and that the
# crossfade volumes move. On the phone, listen for real.
class_name SoundSystem
extends Node

const CROSSFADE_S := 2.5
const AMBIENT_DB := -12.0
const LAYER_DB := -18.0
const MUSIC_DB := -18.0
const FOOTSTEP_DB := -16.0
const DUCK_DB := -10.0
const DUCK_HOLD_S := 1.2
const SETTINGS_PATH := "user://sound_settings.cfg"
# Footsteps: the player has no road query, so the surface is a
# heuristic — City/Village streets read as road, everywhere else as
# grass. Documented as approximate in the phase notes.
const ROAD_ZONES := [ZoneLogic.Zone.CITY, ZoneLogic.Zone.VILLAGE]

const TRACK_PATHS := {
	"birds": "res://assets/sounds/ambient_birds.ogg",
	"wind": "res://assets/sounds/ambient_wind.ogg",
	"river": "res://assets/sounds/ambient_river.ogg",
	"city": "res://assets/sounds/ambient_city.ogg",
	"crickets": "res://assets/sounds/ambient_crickets.ogg",
	"forest": "res://assets/sounds/ambient_forest.ogg",
	"waves_calm": "res://assets/sounds/ambient_waves_calm.ogg",
	"waves_rough": "res://assets/sounds/ambient_waves_rough.ogg",
	"music": "res://assets/sounds/music_serene_view.ogg",
	"footsteps_grass": "res://assets/sounds/footsteps_grass.ogg",
	"footsteps_road": "res://assets/sounds/footsteps_road.ogg",
	"click": "res://assets/sounds/ui_click.ogg",
	"mission_complete": "res://assets/sounds/mission_complete.ogg",
	# Stored for Update 2 (night danger); NOT wired to any gameplay
	# yet — see tests/phase_notes_v090_sound.md.
	"drone": "res://assets/sounds/ambient_drone_night.ogg",
}

# Zone -> [primary track, secondary layer track] (day).
# Night overrides: crickets replace the bird layer / become primary
# in jungle, meadow and village. Coast = calm harbour waves,
# Sea = rough waves (further out). The river recording stays in
# TRACK_PATHS but has no zone of its own yet — no zone means "on the
# river", it is kept for a future river-proximity layer.
static func tracks_for_zone(zone: int, is_night: bool) -> Array:
	match zone:
		ZoneLogic.Zone.CITY:
			return ["city", ""]
		ZoneLogic.Zone.VILLAGE:
			return ["crickets", ""] if is_night else ["forest", "birds"]
		ZoneLogic.Zone.JUNGLE:
			return ["forest", "crickets"] if is_night else ["forest", "birds"]
		ZoneLogic.Zone.MOUNTAIN:
			return ["wind", ""]
		ZoneLogic.Zone.COAST:
			return ["waves_calm", ""]
		ZoneLogic.Zone.SEA:
			return ["waves_rough", ""]
		ZoneLogic.Zone.MEADOW:
			return ["crickets", "forest"] if is_night else ["birds", "forest"]
	return ["forest", ""]

# v0.9.0 Update 3 (W4): lazy sound streaming. The old _load_streams
# loaded ALL 15 tracks (2.56 MB of OGG) at boot and kept them
# forever. Now only the always-needed tracks load at boot; zone
# tracks load when the player enters their zone and unload when they
# leave it (update_zone streams them, see _stream_zone_tracks).
# Always loaded: UI click, both footstep loops, music, mission chime.
const ALWAYS_LOADED := ["click", "footsteps_grass", "footsteps_road", "music", "mission_complete"]
var streaming_enabled: bool = true # probe can turn it off to compare
var _file_bytes: Dictionary = {} # track key -> OGG file bytes on disk

var music_muted: bool = false
var music_volume: float = 0.8 # 0..1 multiplier on MUSIC_DB
var ambient_volume: float = 1.0 # 0..1 multiplier on AMBIENT_DB / LAYER_DB

var _streams: Dictionary = {}
var _amb_a: AudioStreamPlayer
var _amb_b: AudioStreamPlayer
var _layer: AudioStreamPlayer
var _music: AudioStreamPlayer
var _steps_grass: AudioStreamPlayer
var _steps_road: AudioStreamPlayer
var _click: AudioStreamPlayer
var _active: AudioStreamPlayer # the ambient player currently audible
var _idle: AudioStreamPlayer # the ambient player used for the next fade-in
var _current_zone: int = -1
var _current_night: bool = false
var _night: bool = false # stored night flag — update_zone() (called
	# every frame by Main) must NOT reset it; only set_night() changes it.
var _current_primary: String = ""
var _current_layer: String = ""
var _crossfading: bool = false
var _duck_tween: Tween = null
var _duck_level: float = 0.0 # 0 = no duck, 1 = fully ducked
var _move_speed: float = 0.0 # m/s, fed by Main from player.speed_now
var _move_on_road: bool = false
var _clicks_played: int = 0
# v0.9.0 Update 2 — wave proximity: Main feeds the distance to the
# nearest water once per second; the waves track (Coast/Sea primary)
# is attenuated with distance so waves are heard near water and fade
# inland. -45 dB at 350 m+, full volume within 50 m / in the water.
var _water_dist: float = 1e9
var _in_water: bool = false
# v0.9.0 Update 2 — night danger drone: a dedicated looping player
# for ambient_drone_night.ogg, faded in only while a night danger
# event is active (DayNight triggers it via set_danger).
var _drone: AudioStreamPlayer
var _danger_active: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_settings()
	_load_streams()
	_amb_a = _make_player("AmbientA")
	_amb_b = _make_player("AmbientB")
	_layer = _make_player("AmbientLayer")
	_music = _make_player("Music")
	_steps_grass = _make_player("FootstepsGrass")
	_steps_road = _make_player("FootstepsRoad")
	_click = _make_player("UIClick")
	_drone = _make_player("NightDrone")
	if _streams.has("drone"):
		_drone.stream = _streams["drone"]
		_drone.volume_db = -80.0
		_drone.play()
	if _streams.has("footsteps_grass"):
		_steps_grass.stream = _streams["footsteps_grass"]
		_steps_grass.play()
	if _streams.has("footsteps_road"):
		_steps_road.stream = _streams["footsteps_road"]
		_steps_road.play()
	if _streams.has("click"):
		_click.stream = _streams["click"]
	_active = _amb_a
	_idle = _amb_b
	if _streams.has("music"):
		_music.stream = _streams["music"]
		_apply_music_volume()
		if not music_muted:
			_music.play()
	var loaded := _streams.keys()
	print("SOUND: ready tracks=", loaded, " missing=",
		TRACK_PATHS.keys().filter(func(k: String) -> bool: return not _streams.has(k)),
		" music_muted=", music_muted)

func _load_streams() -> void:
	# v0.9.0 Update 3 (W4): boot loads ONLY the always-needed tracks
	# (click, footsteps, music, mission chime). Zone ambience loads
	# lazily in _stream_zone_tracks when the player enters the zone.
	for key in ALWAYS_LOADED:
		_load_stream(key)

# Load one track on demand (idempotent). Returns false when the file
# is missing — the player stays silent, never synthesised.
func _load_stream(key: String) -> bool:
	if _streams.has(key):
		return true
	if not TRACK_PATHS.has(key):
		return false
	var path: String = TRACK_PATHS[key]
	if not FileAccess.file_exists(path):
		print("SOUND: MISSING file ", path, " (track '", key, "' will stay silent)")
		return false
	var s: AudioStream = load(path)
	if s == null:
		print("SOUND: FAILED to load ", path)
		return false
	# File size (for the streaming stats): FileAccess.get_length is
	# an instance method, not static — open the file to measure it.
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa != null:
		_file_bytes[key] = fa.get_length()
		fa.close()
	if s is AudioStreamOggVorbis:
		# One-shots (UI click, mission chime) must NOT loop; every
		# ambient / footstep / music track loops seamlessly.
		(s as AudioStreamOggVorbis).loop = key != "click" and key != "mission_complete"
	_streams[key] = s
	return true

# v0.9.0 Update 3 (W4): keep only the tracks the current zone needs
# (always-set + primary + layer + night drone). Anything else is
# unloaded: its player is stopped first, then the stream reference
# is dropped so the audio data can be freed. Called from
# update_zone, which only acts when the zone/night actually changes.
func _stream_zone_tracks(primary: String, layer: String) -> void:
	if not streaming_enabled:
		for key in TRACK_PATHS.keys():
			_load_stream(key)
		return
	var keep: Dictionary = {}
	for key in ALWAYS_LOADED:
		keep[key] = true
	if primary != "":
		keep[primary] = true
	if layer != "":
		keep[layer] = true
	if _night:
		keep["drone"] = true
	for key in _streams.keys():
		if keep.has(key):
			continue
		# Stop any player still holding this stream before dropping it.
		for p in [_active, _idle, _layer, _drone]:
			if p != null and p.stream == _streams[key]:
				p.stop()
				p.stream = null
		_streams.erase(key)
		_file_bytes.erase(key)
		print("SOUND: unloaded track '", key, "' (not needed in this zone)")
	if primary != "":
		_load_stream(primary)
	if layer != "":
		_load_stream(layer)
	if _night:
		if _load_stream("drone") and _drone != null and _drone.stream == null:
			_drone.stream = _streams["drone"]
			_drone.volume_db = -80.0
			_drone.play()
	elif _drone != null and _drone.stream != null:
		_drone.stop()
		_drone.stream = null

func loaded_track_count() -> int:
	return _streams.size()

func loaded_track_bytes() -> int:
	var total := 0
	for key in _file_bytes.keys():
		total += int(_file_bytes[key])
	return total

func stream_stats() -> Dictionary:
	return {"loaded_tracks": _streams.keys(), "loaded_count": _streams.size(),
		"loaded_bytes": loaded_track_bytes(), "primary": _current_primary,
		"layer": _current_layer}

func _make_player(pname: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = pname
	p.volume_db = -80.0
	add_child(p)
	return p

# ---- settings (persisted; UI hookup is a later worker's job) ----
func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	music_muted = bool(cfg.get_value("sound", "music_muted", false))
	music_volume = clampf(float(cfg.get_value("sound", "music_volume", 0.8)), 0.0, 1.0)
	ambient_volume = clampf(float(cfg.get_value("sound", "ambient_volume", 1.0)), 0.0, 1.0)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "music_muted", music_muted)
	cfg.set_value("sound", "music_volume", music_volume)
	cfg.set_value("sound", "ambient_volume", ambient_volume)
	cfg.save(SETTINGS_PATH)

func set_music_muted(muted: bool) -> void:
	music_muted = muted
	if _music != null:
		if muted:
			_music.stop()
		else:
			_apply_music_volume()
			if _music.stream != null:
				_music.play()
	save_settings()
	print("SOUND: music_muted=", muted)

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_music_volume()
	save_settings()

func set_ambient_volume(v: float) -> void:
	ambient_volume = clampf(v, 0.0, 1.0)
	_apply_ambient_volumes()
	save_settings()

func _apply_music_volume() -> void:
	if _music == null:
		return
	_music.volume_db = MUSIC_DB + linear_to_db(maxf(music_volume, 0.001)) + _duck_level * DUCK_DB

func _apply_ambient_volumes() -> void:
	# Wave attenuation applies ONLY to the waves primaries — every
	# other zone track plays at full ambient volume.
	var att := waves_attenuation_db() if _current_primary in ["waves_calm", "waves_rough"] else 0.0
	if _active != null and _active.stream != null:
		_active.volume_db = AMBIENT_DB + linear_to_db(maxf(ambient_volume, 0.001)) + _duck_level * DUCK_DB + att
	if _layer != null and _layer.stream != null and _layer.playing:
		_layer.volume_db = LAYER_DB + linear_to_db(maxf(ambient_volume, 0.001)) + _duck_level * DUCK_DB

# ---- v0.9.0 Update 2: wave proximity + night danger ----
# Main calls this ~once per second with the distance to the nearest
# water (sampled from the terrain). The waves primary is attenuated
# so surf fades with distance from the shore instead of playing at
# full volume anywhere in the Coast zone.
func update_water_proximity(dist_m: float, in_water: bool) -> void:
	_water_dist = dist_m
	_in_water = in_water

func waves_attenuation_db() -> float:
	if _in_water:
		return 0.0
	# 0 dB within 50 m of the water, -45 dB at 350 m and beyond.
	return -45.0 * clampf((_water_dist - 50.0) / 300.0, 0.0, 1.0)

func water_distance() -> float:
	return _water_dist

# Night danger drone (DayNight calls this when a danger event starts
# / ends). The drone loop runs constantly at -80 dB; _process fades
# it to -14 dB while danger is active, so the sound is real and
# tied to the event, never synthesised.
func set_danger(active: bool) -> void:
	_danger_active = active
	print("SOUND: night danger drone ", "ON" if active else "OFF")

func danger_active() -> bool:
	return _danger_active

func drone_volume_db() -> float:
	return _drone.volume_db if _drone != null else -80.0

func drone_playing() -> bool:
	return _drone != null and _drone.playing and _drone.stream != null

static func is_road_zone(zone: int) -> bool:
	return zone in ROAD_ZONES

# ---- zone switching (called once per frame from Main) ----
# The night flag is stored state: Main's per-frame call must never
# reset it (v0.9.0 probe bug: update_zone(zone, false) clobbered
# set_night(true) on the next frame). Only set_night() changes it.
func update_zone(zone: int) -> void:
	if zone == _current_zone and _night == _current_night:
		return
	_current_zone = zone
	_current_night = _night
	var tracks: Array = tracks_for_zone(zone, _night)
	# v0.9.0 Update 3 (W4): stream the zone's tracks BEFORE the
	# crossfade picks them up — _switch_tracks reads _streams.
	_stream_zone_tracks(String(tracks[0]), String(tracks[1]))
	_switch_tracks(String(tracks[0]), String(tracks[1]))
	print("SOUND: zone=", ZoneLogic.zone_name(zone), " night=", _night,
		" primary=", tracks[0], " layer=", tracks[1])

func set_night(is_night: bool) -> void:
	# Day/night cycle itself lands in Update 2; this is the hook it
	# will call. Re-runs the zone mapping with the night flag.
	_night = is_night
	if _current_zone >= 0:
		update_zone(_current_zone)

# ---- footsteps + UI click ----
# Called once per frame from Main with the player's planar speed.
# Footstep loops run constantly at -80 dB; _process fades the right
# surface's loop up while moving and both down when still / paused.
func update_movement(speed: float, on_road: bool) -> void:
	_move_speed = maxf(speed, 0.0)
	_move_on_road = on_road

func _process(delta: float) -> void:
	var moving := _move_speed > 0.4 and not get_tree().paused
	var rate := 1.0 - exp(-delta * 6.0) # ~0.25 s smoothing
	var grass_target := FOOTSTEP_DB if moving and not _move_on_road else -80.0
	var road_target := FOOTSTEP_DB if moving and _move_on_road else -80.0
	if _steps_grass != null and _steps_grass.stream != null:
		_steps_grass.volume_db = lerpf(_steps_grass.volume_db, grass_target, rate)
	if _steps_road != null and _steps_road.stream != null:
		_steps_road.volume_db = lerpf(_steps_road.volume_db, road_target, rate)
	# v0.9.0 Update 2: waves fade with distance from the shore.
	# Only when the waves track is the primary and no crossfade is
	# running (the crossfade tween owns the volume while it runs).
	if not _crossfading and _active != null and _active.stream != null \
			and _current_primary in ["waves_calm", "waves_rough"]:
		var waves_target := AMBIENT_DB + linear_to_db(maxf(ambient_volume, 0.001)) \
			+ _duck_level * DUCK_DB + waves_attenuation_db()
		_active.volume_db = lerpf(_active.volume_db, waves_target, rate)
	# Night danger drone: fade in while danger is active, out after.
	if _drone != null and _drone.stream != null:
		var drone_target := -14.0 if _danger_active else -80.0
		_drone.volume_db = lerpf(_drone.volume_db, drone_target, rate)

# One UI click. HUD/Home button wiring is NOT in this file (hud.gd is
# owned by another worker) — the call site is a one-line
# `Main.sound.play_click()` from each button handler; the probe calls
# this directly. Never synthesised: silent if the file is missing.
func play_click() -> void:
	if _click == null or _click.stream == null:
		return
	_click.play()
	_clicks_played += 1

func clicks_played() -> int:
	return _clicks_played

func footstep_volumes() -> Array:
	return [_steps_grass.volume_db if _steps_grass != null else -80.0,
		_steps_road.volume_db if _steps_road != null else -80.0]

func footstep_playing() -> bool:
	return (_steps_grass != null and _steps_grass.playing) or (_steps_road != null and _steps_road.playing)

func _switch_tracks(primary: String, layer: String) -> void:
	# Secondary layer: swap instantly (it sits 6 dB under the primary
	# and a hard cut is inaudible under the crossfade).
	if layer != _current_layer:
		_current_layer = layer
		if layer == "" or not _streams.has(layer):
			_layer.stop()
			_layer.stream = null
		else:
			_layer.stream = _streams[layer]
			_layer.volume_db = LAYER_DB + linear_to_db(maxf(ambient_volume, 0.001)) + _duck_level * DUCK_DB
			_layer.play()
	if primary == _current_primary:
		return
	_current_primary = primary
	if primary == "" or not _streams.has(primary):
		# No recording for this zone: fade the old track out, stay silent.
		_fade_out_active()
		return
	# Crossfade: new track on the idle player, old one fades out.
	var incoming := _idle
	var outgoing := _active
	incoming.stream = _streams[primary]
	incoming.volume_db = -80.0
	incoming.play()
	_active = incoming
	_idle = outgoing
	_crossfading = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(incoming, "volume_db",
		AMBIENT_DB + linear_to_db(maxf(ambient_volume, 0.001)) + _duck_level * DUCK_DB
			+ (waves_attenuation_db() if primary in ["waves_calm", "waves_rough"] else 0.0),
		CROSSFADE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(outgoing, "volume_db", -80.0, CROSSFADE_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(_on_crossfade_done.bind(outgoing))
	print("SOUND: crossfade -> '", primary, "' (", CROSSFADE_S, "s)")

func _on_crossfade_done(outgoing: AudioStreamPlayer) -> void:
	_crossfading = false
	if outgoing != _active:
		outgoing.stop()
	print("SOUND: crossfade done, now playing '", _current_primary, "'")

func _fade_out_active() -> void:
	if _active == null or _active.stream == null:
		return
	var outgoing := _active
	var tw := create_tween()
	tw.tween_property(outgoing, "volume_db", -80.0, CROSSFADE_S)
	tw.chain().tween_callback(func() -> void:
		if outgoing != _active:
			outgoing.stop()
	)

# ---- ducking (mission chime) ----
# Lowers ambient + music by DUCK_DB while a mission chime plays, then
# restores. Call site in missions.gd / mission_effects.gd is pending
# (another worker owns those files); the probe calls this directly.
func duck_brief() -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_level = 1.0
	_apply_music_volume()
	_apply_ambient_volumes()
	_duck_tween = create_tween()
	_duck_tween.tween_interval(DUCK_HOLD_S)
	_duck_tween.tween_callback(_end_duck)
	print("SOUND: ducking -", DUCK_DB, " dB for chime")

func _end_duck() -> void:
	_duck_level = 0.0
	_apply_music_volume()
	_apply_ambient_volumes()
	print("SOUND: duck released")

# ---- probe / debug ----
func all_streams_looping() -> bool:
	# Only the looping tracks must loop — click + mission chime are
	# one-shots and are checked separately by the probe.
	for key in _streams.keys():
		if key == "click" or key == "mission_complete":
			continue
		var s: AudioStream = _streams[key]
		if s is AudioStreamOggVorbis and not (s as AudioStreamOggVorbis).loop:
			return false
	return true

func one_shots_not_looping() -> bool:
	for key in ["click", "mission_complete"]:
		if not _streams.has(key):
			return false
		var s: AudioStream = _streams[key]
		if s is AudioStreamOggVorbis and (s as AudioStreamOggVorbis).loop:
			return false
	return true

func current_primary() -> String:
	return _current_primary

func current_layer() -> String:
	return _current_layer

func is_crossfading() -> bool:
	return _crossfading

func active_player_playing() -> bool:
	return _active != null and _active.playing and _active.stream != null

func active_volume_db() -> float:
	return _active.volume_db if _active != null else -80.0

func music_playing() -> bool:
	return _music != null and _music.playing

func debug_state() -> String:
	var fv := footstep_volumes()
	return "zone=%s night=%s primary='%s' playing=%s vol=%.1f dB layer='%s' layer_playing=%s crossfading=%s music_playing=%s muted=%s duck=%.1f steps grass=%.1f/road=%.1f dB clicks=%d water_dist=%.0fm waves_att=%.1fdB danger=%s drone=%.1fdB" % [
		ZoneLogic.zone_name(_current_zone) if _current_zone >= 0 else "?",
		_current_night, _current_primary, active_player_playing(), active_volume_db(),
		_current_layer, _layer.playing if _layer != null else false,
		_crossfading, music_playing(), music_muted, _duck_level,
		fv[0], fv[1], _clicks_played, _water_dist, waves_attenuation_db(),
		_danger_active, drone_volume_db()]
