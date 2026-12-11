# v0.6.0 Phase 5b: verify the home/loading gradient fix WITHOUT a
# world build — instantiate Home alone, screenshot the menu, then the
# loading view at 75% with a status + tip. The first probe's shots
# showed the gradient's 1.0 point stuck at default white (pale grey
# ground) because set_color() addresses points by index after
# add_point() shifts them; home.gd now sets offsets/colors as arrays.
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" Godot --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_home_p5.tscn
extends Node

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/v060_phase5_%s.png" % name)
	print("P5H: shot saved res://screenshots/v060_phase5_%s.png" % name)

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://screenshots")
	var home: Home = Home.new()
	add_child(home)
	await get_tree().process_frame
	home.show_menu(false)
	await _shot("home")
	home.show_loading()
	home.set_progress(0.75, "Growing vegetation...")
	await _shot("loading")
	print("P5H: DONE")
	get_tree().quit()
