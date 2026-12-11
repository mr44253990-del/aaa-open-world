# v0.7.0 W3 — PAUSE LAYOUT micro-probe (no world build, no rendering
# of the 3D world). Opens the pause panel over the empty viewport and
# screenshots it, to verify the graphics block fits on a 1080p
# screen after the CenterContainer fix. Shot: v070_pause_settings.png
extends Node

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var hud: HUD = main.get_node("HUD")
	# The home screen (layer 10) sits above the HUD — hide it first,
	# or the menu card covers the pause panel in the shot.
	main.get_node("Home").hide_all()
	hud.visible = true
	# Pretend the player picked Ultra + 85% on the home screen.
	hud.set_graphics(3, 0.85, false, false)
	hud.set_pause_visible(true)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/v070_pause_settings.png")
	print("W3-PAUSE: saved v070_pause_settings.png err=", err, " size=", img.get_size())
	# Restore the saved defaults — do not leave Ultra in save.cfg for
	# the next probe/run to inherit.
	SaveSystem.save_settings(1, true, 1.0, true)
	get_tree().quit()
