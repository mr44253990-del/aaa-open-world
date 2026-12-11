extends Node

# Banner diagnostic v2 (fast, no world build): the banner is now
# driven by HUD._process delta timers (see hud.gd note — tween time
# runs ~30x slower than wall time in this VM, so the old tween
# queue backed up to 11 stale banners). Verify: immediate banner
# shows, holds, fades; a delayed banner waits its delay, then shows.
# Run: xvfb-run ... Godot --path . --resolution 1920x1080
#   --rendering-driver opengl3 res://tests/probe_banner.tscn

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _state(tag: String, hud: HUD) -> void:
	print("BANNERPROBE: ", tag, " hold=", snappedf(hud._banner_hold, 0.01),
		" pending_t=", snappedf(hud._banner_pending_t, 0.01),
		" text='", hud._banner_label.text, "' alpha=", snappedf(hud._banner_label.modulate.a, 0.01))

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var hud: HUD = main.get_node("HUD")
	hud.visible = true
	hud.show_banner("Complete Banner")
	_state("after Complete", hud)
	hud.show_banner("Next Mission Banner", Color(1.0, 0.84, 0.3), 1.0)
	_state("after Next queued (delay 1.0)", hud)
	await _wait_s(2.0)
	_state("after 2.0s (Next should be showing)", hud)
	await _wait_s(3.0)
	_state("after 3.0s more (should be fading/gone)", hud)
	hud.show_banner("Third Banner")
	_state("after Third", hud)
	await _wait_s(4.0)
	_state("after 4.0s more (should be gone)", hud)
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/v060_phase4_banner.png")
	print("BANNERPROBE: DONE")
	get_tree().quit()
