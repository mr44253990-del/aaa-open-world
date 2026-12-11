# v0.6.0 Phase 6 diagnostic: REAL in-game frame rate with the world
# loaded — city at High, 25 chunks. Counts _process frames + engine
# fps over 10 s. (Settles whether the VM is really 1 fps or ~44.)
extends Node

var main: Node
var world: World
var player: Player
var _t := 0.0
var _n := 0
var _phase := 0
var _prints := 0

func _ready() -> void:
	print("FPSGAME: started")
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	world = main.get_node("World")
	player = main.get_node("Player")
	world.quality = 2
	world.fps_booster = false
	main.get_node("Home").quality = 2
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
	print("FPSGAME: built, starting 10 s count")
	_phase = 1

func _process(delta: float) -> void:
	if _phase != 1:
		return
	_t += delta
	_n += 1
	if _t >= 2.0:
		print("FPSGAME: wall=", int(_t * 10) / 10.0, " frames=", _n, " -> fps=", int(_n / _t), " engine_fps=", Engine.get_frames_per_second(), " chunks=", world.streamer.loaded_count() if world.streamer else -1)
		_t = 0.0
		_n = 0
		_prints += 1
		if _prints >= 5:
			print("FPSGAME: DONE")
			get_tree().quit()

func _notification(what: int) -> void:
	pass
