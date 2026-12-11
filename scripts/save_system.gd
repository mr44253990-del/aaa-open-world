# RAKIB OPEN WORLD — save system stub (user://save.cfg)
class_name SaveSystem
extends RefCounted

const SAVE_PATH := "user://save.cfg"

static func save_game(player_pos: Vector3, yaw: float, zone: int, quality: int, missions: Dictionary = {}, fps_booster: bool = true, res_scale: float = -1.0, dynamic_res: int = -1, texture_quality: int = -1, time_hour: float = -1.0) -> bool:
	# v0.7.0 W3: settings keys res_scale + dynamic_res. The file is
	# loaded first, and the on-disk settings section is AUTHORITATIVE:
	# Home/HUD write it on every change, so save_game only fills in
	# missing keys (first save) or explicit new values. It must never
	# overwrite them from its args — Main passes world.quality, which
	# World clamps to 0-2, so overwriting would silently downgrade
	# Ultra (3) to High on every save.
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("player", "position", player_pos)
	cfg.set_value("player", "yaw", yaw)
	cfg.set_value("player", "zone", zone)
	if not cfg.has_section_key("settings", "quality"):
		cfg.set_value("settings", "quality", clampi(quality, 0, 3))
	if not cfg.has_section_key("settings", "fps_booster"):
		cfg.set_value("settings", "fps_booster", fps_booster) # v0.6.0 Phase 6
	if res_scale >= 0.0:
		cfg.set_value("settings", "res_scale", clampf(res_scale, RES_FLOOR, 1.0))
	elif not cfg.has_section_key("settings", "res_scale"):
		cfg.set_value("settings", "res_scale", 1.0)
	if dynamic_res >= 0:
		cfg.set_value("settings", "dynamic_res", dynamic_res != 0)
	elif not cfg.has_section_key("settings", "dynamic_res"):
		cfg.set_value("settings", "dynamic_res", true)
	# v0.9.0 Update 3 (W4): texture quality (0 High / 1 Med / 2 Low).
	# Same authoritative-settings rule as the other keys: only fill
	# in a missing key or an explicit new value, never clobber.
	if texture_quality >= 0:
		cfg.set_value("settings", "texture_quality", clampi(texture_quality, 0, 2))
	elif not cfg.has_section_key("settings", "texture_quality"):
		cfg.set_value("settings", "texture_quality", 1)
	cfg.set_value("meta", "version", 3)
	cfg.set_value("meta", "saved_unix", Time.get_unix_time_from_system())
	# v0.9.0 Update 3: time of day. Written only when the caller
	# passes it (>= 0); otherwise the on-disk value is left alone
	# (same pattern as the settings keys above).
	if time_hour >= 0.0:
		cfg.set_value("time", "hour", clampf(time_hour, 0.0, 24.0))
	if not missions.is_empty():
		cfg.set_value("missions", "active_idx", missions.get("active_idx", 0))
		cfg.set_value("missions", "completed", missions.get("completed", []))
		cfg.set_value("missions", "parcel", missions.get("parcel", false))
		cfg.set_value("missions", "herbs_collected", missions.get("herbs_collected", 0))
		cfg.set_value("missions", "market_stall_done", missions.get("market_stall_done", false))
		cfg.set_value("missions", "market_well_done", missions.get("market_well_done", false))
		# v0.9.0 Update 2: these keys were saved by missions.save_state()
		# but NEVER written to disk here, so gold + mid-mission state
		# were lost on every save/load. Now persisted + loaded below.
		cfg.set_value("missions", "gold", missions.get("gold", 0))
		cfg.set_value("missions", "gen_a_done", missions.get("gen_a_done", false))
		cfg.set_value("missions", "gen_b_done", missions.get("gen_b_done", false))
		cfg.set_value("missions", "gen_c_done", missions.get("gen_c_done", false))
		cfg.set_value("missions", "chain_step", missions.get("chain_step", 0))
		cfg.set_value("missions", "gen_collected", missions.get("gen_collected", 0))
		cfg.set_value("missions", "gen_taken", missions.get("gen_taken", []))
		# v1.0.0 Update 2 Part B: activity progress (fish/market/
		# swing/goals/photos) rides in the missions dict.
		cfg.set_value("missions", "activities", missions.get("activities", {}))
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_error("SaveSystem: save failed: " + error_string(err))
		return false
	return true

static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

# v0.7.0 W3: settings-only save (Home/HUD call this the moment the
# user changes a setting, so the choice survives even if the game is
# never saved from the pause menu). Load-modify-save: player and
# mission sections are preserved untouched.
# v1.0.0 Final (Worker 4, phone evidence): RESOLUTION FLOOR 0.7.
# The user proved on his Infinix HOT 40 that the whole frame —
# text, loading backdrop, 3D — goes uniformly soft/pixelated when
# the render scale drops low. scaling_3d_scale is 3D-only (the UI
# CanvasLayer always renders at full viewport res), but the 3D
# fills the frame, the slider + Low preset + Booster floor all
# allowed 0.5-0.6, and the Booster pinned 0.6 on a struggling
# phone (1445x648 upscaled bilinear to 2408x1080). The floor is
# now 0.7 everywhere a scale is stored: 0.7 x 2408 = 1686 px wide,
# still a real perf win over 1.0 but no longer unreadable. A
# pre-existing save at 0.5-0.65 is clamped up to 0.7 on load.
const RES_FLOOR := 0.7

static func save_settings(quality: int, fps_booster: bool, res_scale: float, dynamic_res: bool, texture_quality: int = -1) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("settings", "quality", clampi(quality, 0, 3))
	cfg.set_value("settings", "fps_booster", fps_booster)
	cfg.set_value("settings", "res_scale", clampf(res_scale, RES_FLOOR, 1.0))
	cfg.set_value("settings", "dynamic_res", dynamic_res)
	# v0.9.0 Update 3 (W4): -1 = leave the saved texture quality alone
	# (old callers that do not know about it must not reset it to Med).
	if texture_quality >= 0:
		cfg.set_value("settings", "texture_quality", clampi(texture_quality, 0, 2))
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_error("SaveSystem: save_settings failed: " + error_string(err))
		return false
	return true

# v0.7.0 W3: the four graphics settings with their defaults, used by
# Home and HUD so both screens always start from the same values.
static func load_settings() -> Dictionary:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return {"quality": 1, "fps_booster": true, "res_scale": 1.0, "dynamic_res": true}
	return {
		"quality": clampi(int(cfg.get_value("settings", "quality", 1)), 0, 3),
		"fps_booster": bool(cfg.get_value("settings", "fps_booster", true)),
		"res_scale": clampf(float(cfg.get_value("settings", "res_scale", 1.0)), RES_FLOOR, 1.0),
		"dynamic_res": bool(cfg.get_value("settings", "dynamic_res", true)),
		# v0.9.0 Update 3 (W4): texture quality, default Med (256 px).
		"texture_quality": clampi(int(cfg.get_value("settings", "texture_quality", 1)), 0, 2),
	}

# v1.0.0 Final (Worker 4): EXTRA graphics settings for normal
# phones — shadow quality, cloud density, NPC density, draw
# distance. Each is -1 = Auto (follow the quality preset, exactly
# today's behaviour) or an explicit override. Stored in their own
# "extra" section so old saves (no section) just read Auto.
#   shadow: -1 Auto, 0 Off, 1 Low (300 m, 2 splits), 2 High (600 m, 4 splits)
#   clouds: -1 Auto (all 18), 0 Off, 1 Few (6), 2 Full (18)
#   npc:    -1 Auto (preset PEDESTRIAN_COUNTS), 0 Few (6), 1 Normal (14), 2 Many (28)
#   draw:   -1 Auto (preset radius), 0 Near (3x3), 1 Normal (5x5), 2 Far (7x7)
const EXTRA_DEFAULTS := {"shadow": -1, "clouds": -1, "npc": -1, "draw": -1}

static func save_extra_settings(extra: Dictionary) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	for k in EXTRA_DEFAULTS.keys():
		cfg.set_value("extra", k, clampi(int(extra.get(k, -1)), -1, 2))
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_error("SaveSystem: save_extra_settings failed: " + error_string(err))
		return false
	return true

static func load_extra_settings() -> Dictionary:
	var out := EXTRA_DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return out
	for k in EXTRA_DEFAULTS.keys():
		out[k] = clampi(int(cfg.get_value("extra", k, -1)), -1, 2)
	return out

static func load_game() -> Dictionary:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return {}
	return {
		"position": cfg.get_value("player", "position", ZoneLogic.city_spawn()),
		"yaw": cfg.get_value("player", "yaw", 0.0),
		"zone": cfg.get_value("player", "zone", ZoneLogic.Zone.CITY),
		"quality": cfg.get_value("settings", "quality", 1),
		"fps_booster": cfg.get_value("settings", "fps_booster", true), # v0.6.0 Phase 6
		"res_scale": cfg.get_value("settings", "res_scale", 1.0), # v0.7.0 W3
		"dynamic_res": cfg.get_value("settings", "dynamic_res", true), # v0.7.0 W3
		"texture_quality": cfg.get_value("settings", "texture_quality", 1), # v0.9.0 U3 W4
		"missions": {
			"active_idx": cfg.get_value("missions", "active_idx", 0),
			"completed": cfg.get_value("missions", "completed", []),
			"parcel": cfg.get_value("missions", "parcel", false),
			"herbs_collected": cfg.get_value("missions", "herbs_collected", 0),
			"market_stall_done": cfg.get_value("missions", "market_stall_done", false),
			"market_well_done": cfg.get_value("missions", "market_well_done", false),
			# v0.9.0 Update 2: gold + mid-mission state (were dropped
			# by save_game before this — see the save side above).
			"gold": cfg.get_value("missions", "gold", 0),
			"gen_a_done": cfg.get_value("missions", "gen_a_done", false),
			"gen_b_done": cfg.get_value("missions", "gen_b_done", false),
			"gen_c_done": cfg.get_value("missions", "gen_c_done", false),
			"chain_step": cfg.get_value("missions", "chain_step", 0),
			"gen_collected": cfg.get_value("missions", "gen_collected", 0),
			"gen_taken": cfg.get_value("missions", "gen_taken", []),
			# v1.0.0 Update 2 Part B: activity progress.
			"activities": cfg.get_value("missions", "activities", {}),
		},
		# v0.9.0 Update 3: time of day (default 10:00, the fresh-start time).
		"time_hour": cfg.get_value("time", "hour", 10.0),
	}
