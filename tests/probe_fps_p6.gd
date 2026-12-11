# v0.6.0 Phase 6 diagnostic: what does Engine.get_frames_per_second()
# actually return in this VM, and what _delta does _process see?
# No world build — just print for 12 s.
extends Node

var _t := 0.0
var _n := 0

func _process(delta: float) -> void:
	_t += delta
	_n += 1
	if _t >= 2.0:
		print("FPSDIAG: wall_t=", int(_t * 10) / 10.0, " frames=", _n, " engine_fps=", Engine.get_frames_per_second(), " last_delta=", delta, " physics_fps=", Engine.physics_ticks_per_second)
		_t = 0.0
		_n = 0
		if Engine.get_frames_per_second() < 0:
			pass

func _ready() -> void:
	print("FPSDIAG: started")
	await get_tree().create_timer(12.0).timeout
	print("FPSDIAG: DONE")
	get_tree().quit()
