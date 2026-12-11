# v1.0.0 Update 2 Part B — BEFORE probe (home only, no world build).
# Screenshots the CURRENT centred-panel home and logs the menu card
# rect + button rects, so the fullscreen change has a real before.
# Shot: screenshots/v100_u2_home_before.png
# Log: tests/probe_u2_partb_before.log
# Run: xvfb-run -a -s "-screen 0 1920x1080x24" <godot> --path .
#   --resolution 1920x1080 --rendering-driver opengl3
#   res://tests/probe_u2_partb_before.tscn
extends Node

var _logf: FileAccess

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_u2_partb_before.log", FileAccess.WRITE)
	_log("U2B-BEFORE: probe started")
	var home := Home.new()
	add_child(home)
	await _frames(5)
	home.show_menu(false)
	await _frames(3)
	var vp := get_viewport().get_visible_rect().size
	_log("U2B-BEFORE: viewport=", vp)
	var card := home._menu_card
	_log("U2B-BEFORE: menu_card pos=", card.position, " size=", card.size,
		" global_rect=", card.get_global_rect())
	var cr: Rect2 = card.get_global_rect()
	var covers_w := cr.size.x / vp.x
	var covers_h := cr.size.y / vp.y
	_log("U2B-BEFORE: menu covers width=", snappedf(covers_w, 0.01),
		" height=", snappedf(covers_h, 0.01), " of screen")
	_log("U2B-BEFORE: play_btn rect=", home._play_pic.get_global_rect(),
		" settings=", home._settings_pic.get_global_rect(),
		" garage=", home._garage_pic.get_global_rect(),
		" missions=", home._missions_pic.get_global_rect())
	await _frames(2)
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png("res://screenshots/v100_u2_home_before.png")
	_log("U2B-BEFORE: shot v100_u2_home_before.png err=", err, " size=", img.get_size())
	_log("U2B-BEFORE: DONE covers_w=", snappedf(covers_w, 0.01), " covers_h=", snappedf(covers_h, 0.01))
	_logf.close()
	get_tree().quit()
