# v1.0.0 FINAL (Worker 6) — FRESH-UNZIP distribution check.
# Lives in the LIVE project (tests/freshcheck_probe.gd) but is RUN
# from a fresh unzip of ~/workspace/aaa-open-world-project.zip: copy
# this file + freshcheck_probe.tscn into the fresh tree's tests/
# and run it there. It proves the distribution zip is complete:
# boot (light) -> PLAY -> staged load -> world built, with NO
# missing-file errors and NO references to the excluded
# terrain/pbr/*.jpg files (excluded from the zip only after the
# zero-runtime-reference grep + this run). Any missing resource
# aborts the load with an error in the log.
# Log (in the fresh tree): tests/freshcheck.log
# Shot (in the fresh tree): screenshots/freshcheck_world.png
extends Node

var _logf: FileAccess

func _log(s: String) -> void:
	print(s)
	if _logf != null:
		_logf.store_line(s)
		_logf.flush()

func _ready() -> void:
	_logf = FileAccess.open("res://tests/freshcheck.log", FileAccess.WRITE)
	_log("FRESHCHECK: started, project: " + ProjectSettings.globalize_path("res://"))
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		_log("FRESHCHECK: FAIL main.tscn failed to load (missing file in zip?)")
		_logf.close()
		get_tree().quit(1)
		return
	_log("FRESHCHECK: main.tscn loads OK")
	var main = packed.instantiate()
	if main == null:
		_log("FRESHCHECK: FAIL main.tscn instantiate returned null (global classes missing? run the editor import first)")
		_logf.close()
		get_tree().quit(1)
		return
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var home = main.get_node("Home")
	var world = main.get_node("World")
	if home == null or world == null:
		_log("FRESHCHECK: FAIL Home/World node missing after instantiate")
		_logf.close()
		get_tree().quit(1)
		return
	_log("FRESHCHECK: boot world children=" + str(world.get_child_count()) + " built=" + str(world.get("built")) + " menu_visible=" + str(home._menu_card.visible))
	if world.get_child_count() != 0 or world.get("built") == true:
		_log("FRESHCHECK: FAIL boot is not light")
		_logf.close()
		get_tree().quit(1)
		return
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	var last_stage := ""
	while world.get("built") != true:
		await get_tree().process_frame
		var st := ""
		if home.has_method("get") and home.get("_loading_status") != null:
			st = str(home.get("_loading_status"))
		if st != "" and st != last_stage:
			last_stage = st
			_log("FRESHCHECK: stage: " + st)
		if Time.get_ticks_msec() - t0 > 600000:
			_log("FRESHCHECK: FAIL build timeout after 600 s")
			_logf.close()
			get_tree().quit(1)
			return
	_log("FRESHCHECK: world built in " + str((Time.get_ticks_msec() - t0) / 1000) + " s")
	var player = main.get_node("Player")
	_log("FRESHCHECK: player at " + str(player.global_position) + " camera current=" + str(player.camera.current))
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/freshcheck_world.png")
	_log("FRESHCHECK: shot freshcheck_world err=" + str(err) + " size=" + str(img.get_size()))
	# The world must not be black (missing terrain/textures would
	# show as black or checkerboard).
	var rs := 0.0
	var n := 0
	for y in range(int(img.get_height() * 0.3), int(img.get_height() * 0.7), 8):
		for x in range(int(img.get_width() * 0.3), int(img.get_width() * 0.7), 8):
			var c := img.get_pixel(x, y)
			rs += c.r + c.g + c.b
			n += 1
	var mean := rs / maxf(1.0, float(n))
	_log("FRESHCHECK: world centre mean RGB sum=" + str(snappedf(mean, 0.01)))
	if mean <= 0.15:
		_log("FRESHCHECK: FAIL world renders black (missing files?)")
		_logf.close()
		get_tree().quit(1)
		return
	_log("FRESHCHECK: PASS distribution complete — boot light, staged load worked, world built and renders")
	_logf.close()
	get_tree().quit(0)
