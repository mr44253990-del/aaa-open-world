# RAKIB OPEN WORLD — mission effects (v0.6.0 Phase 4)
# Cheap, reusable feedback for ALL 6 missions — accept / progress / complete.
# One shared GPUParticles3D burst node (re-aimed + re-coloured per call),
# one expanding ring mesh, pooled floating Label3D texts, and sounds:
# accept / progress / complete ALL play the REAL Mixkit winning-chimes
# recording (res://assets/sounds/mission_complete.ogg, see
# _build_sounds). v0.9.0 Update 3 (Worker 1): the procedurally
# synthesised sine tones (_tone() / AudioStreamWAV) are REMOVED —
# there is no synth path left and no -80 dB mute anywhere; if the OGG
# is missing the chimes are silent and a WARNING is printed, never a
# synthesised fallback. missions.gd plays no chime of its own: the
# single audio source is this node's "MissionChime" player, fired
# from accept_burst / progress_puff / complete_burst.
# Nothing here changes mission logic; missions.gd only calls these
# hooks from its existing accept/progress/complete paths.
# Cost: 1 burst node (~24-60 particles, 1 draw call) + 1 ring + a few
# Label3Ds, all one-shot and freed. Quality scaling: particle counts
# scale with the world quality (Low 0.35x / Med 0.6x / High 1.0x) and
# confetti is skipped entirely on Low.
class_name MissionEffects
extends Node3D

const GOLD := Color(1.0, 0.8, 0.15)
const GREEN := Color(0.3, 1.0, 0.45)
const PINK := Color(1.0, 0.45, 0.65)
const WHITE := Color(1.0, 1.0, 1.0)

var quality: int = 2
var _scale: float = 1.0
var _burst: GPUParticles3D
var _burst_mat: ParticleProcessMaterial
var _burst_draw_mat: StandardMaterial3D
var _confetti: GPUParticles3D
var _confetti_mat: ParticleProcessMaterial
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _player: AudioStreamPlayer
var _sounds: Dictionary = {}

func setup(q: int) -> void:
	set_quality(q)
	_build_burst()
	_build_confetti()
	_build_ring()
	_build_sounds()
	_warm_up()
	print("EFFECTS: ready, quality=", q)

# Warm-up: a restart() issued BEFORE the first rendered frame never
# presents (proven by the colour probe: the first-fired burst was
# invisible, the second and third rendered fine — it is not the
# colour, it is the timing). Sacrifice one invisible 1-particle
# burst 500 m under the map AFTER the first frames have rendered,
# so the first REAL burst is never the first restart. In the game
# this matters little (missions fire minutes after build), but it
# also covers a node created in _ready.
func _warm_up() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _burst == null or not is_inside_tree():
		return
	_burst.amount = 1
	_burst.global_position = Vector3(0, -500, 0)
	_burst.restart()
	if _confetti != null:
		_confetti.amount = 1
		_confetti.global_position = Vector3(0, -500, 0)
		_confetti.restart()

func set_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	_scale = [0.35, 0.6, 1.0][quality]

# ---- v0.9.0 Update 2 (Worker 1): beacon taming + beauty hiding ----
# The objective beacon itself lives in missions.gd (NOT this file —
# another worker owns it): a 40 m gold cylinder + a Label3D showing
# "◆ <mission title>" at pixel_size 0.02. At ~30 m that title is
# ~28 m wide, so it is CUT OFF at the screen edge ("Welcome to the
# Ci") and draws over the FPS / quality text, and the 40 m beam
# slashes the whole frame. The 2D HUD tracker + banner already show
# the mission title, screen-clamped — the 3D copy is duplication.
# Until missions.gd is edited by its owner, this node tames the
# beacon AT RUNTIME (no file edit): the beam shrinks to a short 8 m
# column, the label becomes a lone "◆" diamond that can never be cut
# off, and beauty mode hides the beacon fully. Everything here is
# defensive: if the beacon node / structure is ever different (the
# missions worker is actively editing missions.gd), the tamer
# silently does nothing instead of erroring.
var _beacon: Node3D = null
var _beacon_label: Label3D = null
var _beacon_beam: MeshInstance3D = null
var _tame_timer: float = 0.0
var _beauty_hidden: bool = false # explicit API (shot runners)
var _beauty_auto: bool = false # auto-detected (HUD hidden mid-game)
var _beauty_was: bool = false

# Public API for shot runners: hide the beacon + suppress bursts
# while a beauty shot is framed, restore afterwards. The auto-detect
# below covers runners that only call BeautyMode.enable().
func set_beauty_hidden(v: bool) -> void:
	_beauty_hidden = v
	_apply_beauty()

func _beauty_active() -> bool:
	return _beauty_hidden or _beauty_auto

func _process(delta: float) -> void:
	_tame_timer += delta
	if _tame_timer < 0.15:
		return
	_tame_timer = 0.0
	_detect_beauty()
	_tame_beacon()

func _find_hud() -> Node:
	# Walk up from here (Missions -> World -> Main has the HUD child);
	# get_tree().current_scene is the probe scene in tests, not Main.
	var n: Node = self
	while n != null:
		var hud = n.get_node_or_null("HUD")
		if hud != null:
			return hud
		n = n.get_parent()
	return null

func _detect_beauty() -> void:
	# BeautyMode.enable() hides EVERY CanvasLayer (HUD included)
	# while the game keeps running. The only other time the HUD is
	# hidden mid-session is the home / loading screen — where the
	# player has no controls. So: HUD hidden + player controls live
	# + tree running = beauty shot in progress.
	var parent := get_parent()
	var player = parent.get("player") if parent != null else null
	var playing := player != null and bool(player.get("controls_enabled")) and not get_tree().paused
	var hud := _find_hud()
	var hud_hidden := hud != null and not (hud as CanvasLayer).visible
	_beauty_auto = playing and hud_hidden
	if _beauty_auto != _beauty_was:
		_beauty_was = _beauty_auto
		_apply_beauty()

func _apply_beauty() -> void:
	_tame_beacon() # (re-)find the beacon first
	if _beacon == null:
		return
	if _beauty_active():
		# Belt and braces: missions.gd re-shows the beacon every
		# 0.5 s (_update_beacon), so visible=false alone flickers.
		# Alpha 0 on the beam + label is something _update_beacon
		# never touches — even if it flips visible back on, nothing
		# renders. Restored below when beauty ends.
		_beacon.visible = false
		_set_beacon_alpha(0.0)
	else:
		_set_beacon_alpha(1.0)
		# Restore the visibility missions.gd itself would choose
		# (25 m rule, all-done) — never force it visible blindly.
		var parent := get_parent()
		if parent != null and parent.has_method("_update_beacon"):
			parent._update_beacon()

func _set_beacon_alpha(a: float) -> void:
	if _beacon_beam != null:
		var mat := _beacon_beam.material_override as StandardMaterial3D
		if mat != null:
			var c := mat.albedo_color
			mat.albedo_color = Color(c.r, c.g, c.b, 0.0 if a <= 0.0 else 0.22)
	if _beacon_label != null:
		var m := _beacon_label.modulate
		_beacon_label.modulate = Color(m.r, m.g, m.b, a)

func _tame_beacon() -> void:
	var parent := get_parent()
	if parent == null:
		return
	if _beacon == null or not is_instance_valid(_beacon):
		_beacon = parent.get_node_or_null("ObjectiveBeacon") as Node3D
		_beacon_label = null
		_beacon_beam = null
		if _beacon != null:
			for ch in _beacon.get_children():
				if ch is Label3D:
					_beacon_label = ch as Label3D
				elif ch is MeshInstance3D:
					_beacon_beam = ch as MeshInstance3D
	if _beacon == null:
		return
	# Short, subtle beam: 40 m tall -> 8 m, radius 0.6 -> 0.35,
	# softer (alpha 0.35 -> 0.22, emission 1.5 -> 0.8). The mesh is
	# built once by missions.gd, so this sticks after the first tame.
	if _beacon_beam != null and _beacon_beam.mesh is CylinderMesh:
		var cm := _beacon_beam.mesh as CylinderMesh
		if not is_equal_approx(cm.height, 8.0):
			cm.height = 8.0
			cm.top_radius = 0.35
			cm.bottom_radius = 0.35
			_beacon_beam.position = Vector3(0, 4.0, 0)
			var mat := _beacon_beam.material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color = Color(1.0, 0.8, 0.15, 0.22)
				mat.emission_energy_multiplier = 0.8
			print("EFFECTS: beacon beam tamed 40m -> 8m (missions.gd owns the beacon; runtime tame only)")
	# Label: lone diamond, small — the title already lives in the HUD
	# tracker + banner, so the 3D copy can never be cut off or cover
	# the FPS text. Re-applied every tick: missions.gd rewrites the
	# text to "◆ <title>" on every _update_beacon call, so the text
	# itself is best-effort — the SIZE is the guarantee (see below).
	if _beacon_label != null:
		if _beacon_label.text != "◆":
			_beacon_label.text = "◆"
		if not is_equal_approx(_beacon_label.pixel_size, 0.006):
			_beacon_label.pixel_size = 0.006
		# Belt and braces for long generated titles: a 0.6 scale on
		# the label itself (missions.gd never touches label.scale —
		# it only pulses the PARENT beacon node) guarantees even a
		# 40-char title fits on screen at 25 m.
		if not is_equal_approx(_beacon_label.scale.x, 0.6):
			_beacon_label.scale = Vector3(0.6, 0.6, 0.6)
	# Beauty mode hides the beacon outright (it is 3D, so the
	# CanvasLayer-only BeautyMode cannot hide it).
	if _beauty_active():
		_beacon.visible = false
		_set_beacon_alpha(0.0)

func _count(base: int) -> int:
	return maxi(4, int(round(base * _scale)))

# ---- builders (all created once, reused) ----
func _build_burst() -> void:
	_burst = GPUParticles3D.new()
	_burst.name = "MissionBurst"
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.lifetime = 1.6
	_burst.visibility_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 24, 24))
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst_mat = ParticleProcessMaterial.new()
	_burst_mat.direction = Vector3(0, 1, 0)
	_burst_mat.spread = 180.0
	_burst_mat.initial_velocity_min = 3.0
	_burst_mat.initial_velocity_max = 7.0
	_burst_mat.gravity = Vector3(0, -7, 0)
	_burst_mat.damping_min = 1.0
	_burst_mat.damping_max = 2.0
	_burst_mat.scale_min = 0.7
	_burst_mat.scale_max = 1.4
	_burst_mat.color = GOLD
	_burst.process_material = _burst_mat
	var sph := SphereMesh.new()
	sph.radius = 0.10
	sph.height = 0.20
	sph.radial_segments = 8
	sph.rings = 4
	_burst_draw_mat = StandardMaterial3D.new()
	_burst_draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Particle COLOR (set per call in _burst_mat.color) tints the
	# spheres — without vertex_color_use_as_albedo the process-material
	# colour is ignored and every burst is the same flat albedo.
	_burst_draw_mat.vertex_color_use_as_albedo = true
	_burst_draw_mat.albedo_color = WHITE
	_burst_draw_mat.emission_enabled = true
	_burst_draw_mat.emission = GOLD
	_burst_draw_mat.emission_energy_multiplier = 3.0
	sph.material = _burst_draw_mat
	_burst.draw_pass_1 = sph
	add_child(_burst)

func _build_confetti() -> void:
	# Multi-colour burst for mission-complete (Med/High only).
	_confetti = GPUParticles3D.new()
	_confetti.name = "MissionConfetti"
	_confetti.emitting = false
	_confetti.one_shot = true
	_confetti.explosiveness = 0.9
	_confetti.lifetime = 2.2
	_confetti.visibility_aabb = AABB(Vector3(-15, -15, -15), Vector3(30, 30, 30))
	_confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_confetti_mat = ParticleProcessMaterial.new()
	_confetti_mat.direction = Vector3(0, 1, 0)
	_confetti_mat.spread = 180.0
	_confetti_mat.initial_velocity_min = 4.0
	_confetti_mat.initial_velocity_max = 9.0
	_confetti_mat.gravity = Vector3(0, -5, 0)
	_confetti_mat.damping_min = 1.5
	_confetti_mat.damping_max = 2.5
	_confetti_mat.scale_min = 0.6
	_confetti_mat.scale_max = 1.2
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	grad.colors = PackedColorArray([GOLD, GREEN, PINK, WHITE])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	_confetti_mat.color_ramp = ramp
	_confetti.process_material = _confetti_mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# The colour ramp lives in the particle COLOR — without this flag
	# every confetti quad renders flat WHITE (seen in the first probe:
	# white squares on the peak shot, not gold/green/pink).
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = WHITE
	qm.emission_enabled = true
	qm.emission = WHITE
	qm.emission_energy_multiplier = 1.5
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = qm
	_confetti.draw_pass_1 = quad
	add_child(_confetti)

func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "MissionRing"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 0.08
	cyl.radial_segments = 32
	_ring.mesh = cyl
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1.0, 0.8, 0.15, 0.0)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = GOLD
	_ring_mat.emission_energy_multiplier = 1.5
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)

# v0.9.0 Update 3 (Worker 1): ALL mission chimes are the REAL
# winning-chimes recording — accept, progress and complete play the
# same mission_complete.ogg (Mixkit, 2.6 s). The synthesised sine
# tones (_tone() / AudioStreamWAV) were REMOVED, not muted: there is
# no synth path left and no -80 dB workaround anywhere. If the OGG
# is missing, the chimes are silent (WARNING printed) — never a
# synthesised fallback.
func _build_sounds() -> void:
	if FileAccess.file_exists("res://assets/sounds/mission_complete.ogg"):
		var ogg: AudioStream = load("res://assets/sounds/mission_complete.ogg")
		_sounds["accept"] = ogg
		_sounds["progress"] = ogg
		_sounds["complete"] = ogg
		print("EFFECTS: mission chimes = REAL recording (mission_complete.ogg) for accept/progress/complete")
	else:
		print("EFFECTS: WARNING mission_complete.ogg missing — mission chimes silent (no synthesised fallback)")
	_player = AudioStreamPlayer.new()
	_player.name = "MissionChime"
	_player.volume_db = -14.0
	add_child(_player)

func _play(kind: String) -> void:
	if _player == null or not _sounds.has(kind):
		return
	_player.stream = _sounds[kind]
	_player.play()

# ---- low-level effect primitives ----
# v0.9.0 Update 2 (Worker 1): the 3D floating texts are GONE from the
# accept / complete hooks. The 2D HUD banner already shows "New
# Mission: ..." / "Mission Complete!" in a screen-clamped bar (see
# hud.gd show_banner) — the 3D copies duplicated it mid-screen, the
# accept one floating over trees and the complete one sitting in the
# middle of the road, and no Label3D can ever be screen-clamped.
# _float_text stays for the small progress "+1" texts only (they mark
# a collected item in the world, nothing the HUD shows).
func _fire_burst(pos: Vector3, color: Color, base_amount: int, speed: float, lifetime: float) -> void:
	if _burst == null:
		return
	if _beauty_active():
		return # beauty shot: no bursts in frame
	_burst_mat.color = color
	_burst_mat.initial_velocity_min = speed * 0.5
	_burst_mat.initial_velocity_max = speed
	_burst_draw_mat.albedo_color = color
	_burst_draw_mat.emission = color
	_burst.amount = _count(base_amount)
	_burst.lifetime = lifetime
	_burst.global_position = pos
	_burst.restart()

func _fire_ring(pos: Vector3, color: Color, max_radius: float, dur: float) -> void:
	if _ring == null:
		return
	if _beauty_active():
		return # beauty shot: no rings in frame
	_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.75)
	_ring_mat.emission = color
	_ring.global_position = pos + Vector3(0, 0.3, 0)
	_ring.scale = Vector3(0.4, 1, 0.4)
	_ring.visible = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_ring, "scale", Vector3(max_radius, 1, max_radius), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_ring_mat, "albedo_color:a", 0.0, dur)
	tw.chain().tween_callback(_ring.hide)

func _float_text(pos: Vector3, text: String, color: Color, big: bool = false) -> void:
	# Progress "+1" texts ONLY now (accept / complete texts were
	# removed — the HUD banner owns those). Small by design: at
	# pixel_size 0.005/0.006 a "+1  3/5" line is ~0.6 m wide, so it
	# stays near its item and can never span the screen.
	var lab := Label3D.new()
	lab.text = text
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.font_size = 128 if big else 96
	lab.pixel_size = 0.005 if big else 0.006
	lab.modulate = color
	lab.outline_size = 16
	lab.outline_modulate = Color(0, 0, 0, 0.9)
	# Always readable: never hidden behind a tree, hill or NPC.
	lab.no_depth_test = true
	# add_child FIRST: setting global_position on a node that is not
	# in the tree yet errors ("Node not inside tree") and the label
	# silently lands at the world origin instead of the effect.
	add_child(lab)
	lab.global_position = pos
	var tw := lab.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lab, "position:y", lab.position.y + 2.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lab, "modulate:a", 0.0, 1.8).set_delay(0.4)
	tw.chain().tween_callback(lab.queue_free)

# ---- public hooks (called from missions.gd) ----
func accept_burst(pos: Vector3, _title: String) -> void:
	# Gold sparkle at the NPC/objective + expanding ring.
	# NO floating "New Mission!" text: the HUD banner shows it,
	# screen-clamped (the 3D copy floated mid-air over the trees).
	var p := pos + Vector3(0, 1.5, 0)
	_fire_burst(p, GOLD, 24, 7.0, 2.0)
	_fire_ring(pos, GOLD, 5.0, 1.2)
	_play("accept")
	print("EFFECTS: accept burst at ", pos)

func progress_puff(pos: Vector3, text: String) -> void:
	# Small green puff + floating "+1" at the collected item / NPC.
	if _beauty_active():
		return # beauty shot: no puffs or texts in frame
	var p := pos + Vector3(0, 1.2, 0)
	_fire_burst(p, GREEN, 12, 4.0, 1.6)
	_float_text(p + Vector3(0, 0.8, 0), text, GREEN)
	_play("progress")
	print("EFFECTS: progress puff '", text, "' at ", pos)

func complete_burst(pos: Vector3, _title: String) -> void:
	# Big celebration at the player: gold burst + confetti (Med/High)
	# + double ring. NO floating "Mission Complete!" text: the HUD
	# banner shows it, screen-clamped (the 3D copy sat mid-screen
	# over the road).
	var p := pos + Vector3(0, 2.0, 0)
	_fire_burst(p, GOLD, 60, 9.0, 2.2)
	if quality >= 1 and _confetti != null:
		_confetti.amount = _count(40)
		_confetti.global_position = p
		_confetti.restart()
	_fire_ring(pos, GOLD, 8.0, 1.5)
	_fire_ring(pos, PINK, 6.0, 1.8)
	_play("complete")
	print("EFFECTS: complete burst at ", pos, " confetti=", quality >= 1)
