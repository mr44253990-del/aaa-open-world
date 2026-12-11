# v0.9.0 Update 4 Part A — meadow bowl identifier.
# The U4 meadow beauty shot STILL shows a golden bowl with a pink
# crown at the horizon, even though the meadow big_old_tree cluster
# was removed (diag probe: only the village big_old_tree remains).
# This probe dumps EVERY MultiMesh instance within 400 m of the
# meadow camera (-1800,1800), grouped by template, so the bowl
# (golden, ~10-30 m wide) and the pink tree behind it can be
# identified by position instead of guessed.
# Run (xvfb): Godot --path . --resolution 1280x720
#   --rendering-driver opengl3 res://tests/probe_u4_meadow.tscn
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var world: World = main.get_node("World")
	world.quality = 1
	world.fps_booster = false
	main.get_node("Home").quality = 1
	var t0 := Time.get_ticks_msec()
	main._on_play_requested(false)
	while not world.built:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 600000:
			print("U4MEAD: BUILD TIMEOUT")
			get_tree().quit()
			return
	print("U4MEAD: world built in ", (Time.get_ticks_msec() - t0) / 1000, "s")
	var props = world.props
	var centre := Vector2(-1800, 1800)
	for key in props._mm_buckets.keys():
		var b: Dictionary = props._mm_buckets[key]
		var n := 0
		for xf in (b["xfs"] as Array):
			var tr: Transform3D = xf
			var p := Vector2(tr.origin.x, tr.origin.z)
			if p.distance_to(centre) < 400.0:
				n += 1
				print("U4MEAD: ", key, " at ", tr.origin, " scale=", tr.basis.get_scale(),
					" dist=", snappedf(p.distance_to(centre), 1.0))
		if n > 0:
			print("U4MEAD: total ", key, " within 400 m: ", n)
	print("U4MEAD: DONE")
	get_tree().quit()
