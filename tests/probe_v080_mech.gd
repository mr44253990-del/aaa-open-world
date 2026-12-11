# v0.8.0 W2 — FAST mechanics probe (NO world build): ground truth for the
# HUD banner + mission board fixes.
# 1) Prints the real rects of every HUD element (banner, compass, zone,
#    minimap, tracker, buttons, toast, talk) in design coords.
# 2) Fires a LONG banner and prints its rect / min size (does the text
#    overflow the 800px box?).
# 3) Builds the REAL MissionBoard, populates it with realistic long
#    content (long current title, 3 next rows, 16 done rows) WITHOUT
#    missions, and prints the panel rect + combined minimum size of the
#    panel and each section — to find what forces the panel taller/wider
#    than its designed 720x640.
# Log: tests/probe_v080_mech.log. Shots: screenshots/v080_mech_*.png
# Run: xvfb-run Godot --path . --resolution 1920x1080
#   --rendering-driver opengl3 res://tests/probe_v080_mech.tscn
extends Node

var _logf: FileAccess

func _log(a, b = null, c = null, d = null, e = null, f = null, g = null, h = null, i = null, j = null, k = null, l = null) -> void:
	var txt := ""
	for p in [a, b, c, d, e, f, g, h, i, j, k, l]:
		if p != null:
			txt += str(p) + " "
	txt = txt.strip_edges()
	print(txt)
	if _logf != null:
		_logf.store_line(txt)
		_logf.flush()

func _wait_s(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame

func _rect(tag: String, c: Control) -> void:
	if c == null:
		_log("MECH: ", tag, " = null")
		return
	_log("MECH: ", tag, " rect=", c.get_rect(), " size=", c.size,
		" min=", c.get_combined_minimum_size(), " visible=", c.visible)

func _ready() -> void:
	_logf = FileAccess.open("res://tests/probe_v080_mech.log", FileAccess.WRITE)
	_log("MECH: started, viewport=", get_viewport().get_visible_rect().size)
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var home = main.get_node("Home")
	home.hide_all() # HUD-only shot: the home panel covers the HUD
	var hud: HUD = main.get_node("HUD")
	hud.visible = true
	# --- 1) HUD rects (design coords 1280x720) ---
	_rect("banner", hud._banner_label)
	_rect("compass", hud._compass_label)
	_rect("zone_label", hud._zone_label)
	_rect("zone_sub", hud._zone_sub)
	_rect("minimap", hud._minimap_rect)
	_rect("fps_label", hud._fps_label)
	_rect("mission_title", hud._mission_title)
	_rect("toast", hud._toast_label)
	_rect("talk", hud._talk_label)
	# touch buttons (may be hidden on PC, rects still valid)
	for i in hud._touch_buttons.size():
		_rect("touch_btn_%d" % i, hud._touch_buttons[i])
	# v0.8.0 W2 new: minimap clip + content + mask
	_log("MECH: minimap_rect rect=", hud._minimap_rect.get_rect(), " size=", hud._minimap_rect.size,
		" min=", hud._minimap_rect.get_combined_minimum_size())
	var _clip := hud._minimap_rect.get_parent()
	_log("MECH: minimap_clip=", _clip.get_class(), " rect=", (_clip as Control).get_rect(),
		" clip=", (_clip as Control).clip_contents, " children=", _clip.get_child_count())
	_log("MECH: minimap markers: back=", hud._minimap_marker_back.position,
		" dot=", hud._minimap_marker.position, " arrow=", hud._minimap_arrow.position)
	# --- 2) LONG banner ---
	var long_title := "✦ New Mission: Tour: Mountain Peak & Mountain Base — A Very Long Generated Mission Title That Keeps Going"
	hud.show_banner(long_title, Color(1.0, 0.84, 0.3))
	await _wait_s(1.0)
	_rect("banner_long", hud._banner_label)
	_log("MECH: banner_long text_len=", long_title.length(),
		" font=", hud._banner_label.get_theme_font_size("font_size"))
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://screenshots/v080_mech_banner_long.png")
	_log("MECH: saved v080_mech_banner_long.png size=", img.get_size())
	# --- 3) MissionBoard mechanics with realistic content ---
	var board := MissionBoard.new()
	hud.add_child(board)
	board._build_panel()
	# REAL header strings (long gold/done) — the v0.7.0 header that
	# may have forced the panel wide.
	board._header_gold.text = "★ 250 gold • সোনা"
	board._header_done.text = "16/100 • সম্পন্ন"
	# current card: long title + bn + desc + desc_bn + meta + target
	board._current_box.add_child(board._mk_label("▶ CURRENT • বর্তমান মিশন", 14, Color(1.0, 0.84, 0.3)))
	board._current_box.add_child(board._mk_label("Tour: Mountain Peak & Mountain Base", 21, Color.WHITE))
	board._current_box.add_child(board._mk_label("পাহাড় ভ্রমণ: পাহাড়ের চূড়া ও পাহাড়ের পাদদেশ", 16, Color(1.0, 0.9, 0.6)))
	var desc := board._mk_label("Visit Mountain Peak and then Mountain Base in the Mountain.", 14, Color(1, 1, 1, 0.8))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board._current_box.add_child(desc)
	var desc_bn := board._mk_label("পাহাড়-এর পাহাড়ের চূড়া এবং তারপর পাহাড়ের পাদদেশ ঘুরে আসুন।", 14, Color(1, 1, 1, 0.65))
	desc_bn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board._current_box.add_child(desc_bn)
	var meta := HBoxContainer.new()
	meta.add_theme_constant_override("separation", 14)
	meta.add_child(board._dot(Color(0.6, 0.4, 1.0)))
	meta.add_child(board._mk_label("Tour • ভ্রমণ", 14, Color(0.6, 0.4, 1.0)))
	meta.add_child(board._mk_label("◆ Mountain • পাহাড়", 14, Color(0.6, 0.9, 1.0)))
	meta.add_child(board._mk_label("0/2", 15, Color(1.0, 0.84, 0.3)))
	meta.add_child(board._mk_label("+25 gold • সোনা", 14, Color(1.0, 0.84, 0.3)))
	board._current_box.add_child(meta)
	board._current_box.add_child(board._mk_label("Target: Mountain Peak → Mountain Base", 14, Color(1.0, 0.9, 0.5)))
	# next 3 long rows
	for t in [
		"Help Sakib: check the old path • Sakib-কে সাহায্য করুন: পুরনো পথটি দেখে আসুন   —   Help • সাহায্য • Jungle • +10 gold • সোনা",
		"Hear Arif's Story • Arif-এর গল্প শুনুন   —   Talk • কথা • Jungle • +10 gold • সোনা",
		"Parcel: Arif → Tenzing • পার্সেল: Arif → Tenzing   —   Deliver • পার্সেল • Jungle • +40 gold • সোনা"]:
		board._next_box.add_child(board._chip_row(Color(1.0, 0.4, 0.6), t))
	# done: 16 long rows
	for i in 16:
		board._done_box.add_child(board._chip_row(Color(0.4, 1.0, 0.55),
			"✓  Help Karim: find the lost basket • Karim-কে সাহায্য করুন: হারানো ঝুড়ি খুঁজুন   —   +35 gold • সোনা"))
	await get_tree().process_frame
	await get_tree().process_frame
	board._place_panel()
	await get_tree().process_frame
	_rect("board_panel", board._panel)
	_log("MECH: board panel min=", board._panel.get_combined_minimum_size())
	var vbox: VBoxContainer = board._panel.get_child(0)
	_log("MECH: board vbox min=", vbox.get_combined_minimum_size(), " size=", vbox.size)
	for i in vbox.get_child_count():
		var ch: Control = vbox.get_child(i)
		_log("MECH: board section ", i, " ", ch.get_class(), " min=", ch.get_combined_minimum_size(), " size=", ch.size)
	_log("MECH: board current_box min=", board._current_box.get_combined_minimum_size())
	_log("MECH: board next_box min=", board._next_box.get_combined_minimum_size())
	_log("MECH: board done_box min=", board._done_box.get_combined_minimum_size())
	# header row min width specifically
	var header: HBoxContainer = vbox.get_child(0)
	_log("MECH: board header min=", header.get_combined_minimum_size())
	for i in header.get_child_count():
		var ch: Control = header.get_child(i)
		_log("MECH: header child ", i, " ", ch.get_class(), " text='", ch.get("text") if ch.has_method("get_text") else ch.get("text"), "' min=", ch.get_combined_minimum_size())
	# Label mechanics: autowrap min height, clip min width
	var wl := Label.new()
	wl.text = "Visit Mountain Peak and then Mountain Base in the Mountain."
	wl.add_theme_font_size_override("font_size", 14)
	wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log("MECH: autowrap desc label min=", wl.get_combined_minimum_size())
	var cl := Label.new()
	cl.text = "Help Sakib: check the old path • Sakib-কে সাহায্য করুন: পুরনো পথটি দেখে আসুন"
	cl.add_theme_font_size_override("font_size", 15)
	cl.clip_text = true
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log("MECH: clip+expand label min=", cl.get_combined_minimum_size())
	# (clamp test removed — set_size clamps to min size, already proven:
	# a PanelContainer set to (100,50) with a 2491 px-wide child stayed
	# 2491 wide. The test panel used to pollute the HUD screenshot.)
	# --- 4) RATCHET TEST: simulate refresh() churn (queue_free + re-add,
	# as missions.gd does every frame while the board is open) ---
	# First churn ONLY the done box (inside the ScrollContainer).
	_log("MECH: ratchet test: panel size before churn=", board._panel.size)
	for cycle in 3:
		# mimic _clear (queue_free) + re-add same content
		for ch in board._done_box.get_children():
			ch.queue_free()
		for i in 4:
			board._done_box.add_child(board._chip_row(Color(0.4, 1.0, 0.55),
				"✓  Help Karim: find the lost basket • Karim-কে সাহায্য করুন: হারানো ঝুড়ি খুঁজুন   —   +35 gold • সোনা"))
		await get_tree().process_frame
		await get_tree().process_frame
		_log("MECH: ratchet done-only cycle ", cycle, " panel size=", board._panel.size,
			" min=", board._panel.get_combined_minimum_size())
	# Now churn the CURRENT card + NEXT box too (the full refresh()).
	# Re-add the FULL original content so the transient frame holds
	# old (queued) + new children = ~2x min size, like the real game.
	for cycle in 3:
		for ch in board._current_box.get_children():
			ch.queue_free()
		for ch in board._next_box.get_children():
			ch.queue_free()
		board._current_box.add_child(board._mk_label("▶ CURRENT • বর্তমান মিশন", 14, Color(1.0, 0.84, 0.3)))
		board._current_box.add_child(board._mk_label("Tour: Mountain Peak & Mountain Base", 21, Color.WHITE))
		board._current_box.add_child(board._mk_label("পাহাড় ভ্রমণ: পাহাড়ের চূড়া ও পাহাড়ের পাদদেশ", 16, Color(1.0, 0.9, 0.6)))
		var d2 := board._mk_label("Visit Mountain Peak and then Mountain Base in the Mountain.", 14, Color(1, 1, 1, 0.8))
		d2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		board._current_box.add_child(d2)
		var d3 := board._mk_label("পাহাড়-এর পাহাড়ের চূড়া এবং তারপর পাহাড়ের পাদদেশ ঘুরে আসুন।", 14, Color(1, 1, 1, 0.65))
		d3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		board._current_box.add_child(d3)
		var m2 := HBoxContainer.new()
		m2.add_theme_constant_override("separation", 14)
		m2.add_child(board._dot(Color(0.6, 0.4, 1.0)))
		m2.add_child(board._mk_label("Tour • ভ্রমণ", 14, Color(0.6, 0.4, 1.0)))
		m2.add_child(board._mk_label("◆ Mountain • পাহাড়", 14, Color(0.6, 0.9, 1.0)))
		m2.add_child(board._mk_label("0/2", 15, Color(1.0, 0.84, 0.3)))
		m2.add_child(board._mk_label("+25 gold • সোনা", 14, Color(1.0, 0.84, 0.3)))
		board._current_box.add_child(m2)
		board._current_box.add_child(board._mk_label("Target: Mountain Peak → Mountain Base", 14, Color(1.0, 0.9, 0.5)))
		for t in [
			"Help Sakib: check the old path • Sakib-কে সাহায্য করুন: পুরনো পথটি দেখে আসুন   —   Help • সাহায্য • Jungle • +10 gold • সোনা",
			"Hear Arif's Story • Arif-এর গল্প শুনুন   —   Talk • কথা • Jungle • +10 gold • সোনা",
			"Parcel: Arif → Tenzing • পার্সেল: Arif → Tenzing   —   Deliver • পার্সেল • Jungle • +40 gold • সোনা"]:
			board._next_box.add_child(board._chip_row(Color(1.0, 0.4, 0.6), t))
		_log("MECH: ratchet full cycle ", cycle, " SAME-FRAME panel size=", board._panel.size,
			" min=", board._panel.get_combined_minimum_size())
		await get_tree().process_frame
		_log("MECH: ratchet full cycle ", cycle, " +1 frame panel size=", board._panel.size,
			" min=", board._panel.get_combined_minimum_size())
		await get_tree().process_frame
		_log("MECH: ratchet full cycle ", cycle, " +2 frames panel size=", board._panel.size,
			" min=", board._panel.get_combined_minimum_size())
	# --- 5) DEFERRED-PLACEMENT experiment (the board-height root cause):
	# fresh board, populate like refresh() does, then place SYNCHRONOUSLY
	# (old path) vs DEFERRED (new path), printing size+min at each step.
	var board2 := MissionBoard.new()
	hud.add_child(board2)
	board2._build_panel()
	board2._header_gold.text = "★ 0 gold • সোনা"
	board2._header_done.text = "0/100 • সম্পন্ন"
	board2._current_box.add_child(board2._mk_label("▶ CURRENT • বর্তমান মিশন", 14, Color(1.0, 0.84, 0.3)))
	var bt := board2._mk_label("Welcome to the City", 21, Color.WHITE)
	bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board2._current_box.add_child(bt)
	var btb := board2._mk_label("শহরে স্বাগতম", 16, Color(1.0, 0.9, 0.6))
	btb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board2._current_box.add_child(btb)
	var bd := board2._mk_label("Talk to Rahim, the City Guard.", 14, Color(1, 1, 1, 0.8))
	bd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board2._current_box.add_child(bd)
	var bdb := board2._mk_label("শহরের প্রহরী রহিমের সঙ্গে কথা বলুন।", 14, Color(1, 1, 1, 0.65))
	bdb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board2._current_box.add_child(bdb)
	board2._current_box.add_child(board2._mk_label("Target: Talk to Rahim", 14, Color(1.0, 0.9, 0.5)))
	for t in ["Village Delivery • গ্রামে পার্সেল   —   Deliver • পার্সেল • Village • HP/ST refill",
		"Jungle Herbs • জঙ্গলের ভেষজ   —   Collect • সংগ্রহ • Jungle • HP/ST refill",
		"Mountain Peak • পাহাড়ের চূড়া   —   Visit • ঘুরুন • Mountain • HP/ST refill"]:
		board2._next_box.add_child(board2._chip_row(Color(1.0, 0.8, 0.15), t))
	board2._done_box.add_child(board2._chip_row(Color(0.5, 0.5, 0.5), "No missions done yet — good luck! • এখনও কোনো মিশন শেষ হয়নি", true))
	_log("MECH: board2 min right after populate (no layout yet)=", board2._panel.get_combined_minimum_size())
	board2._place_panel()
	_log("MECH: board2 SYNC place -> size=", board2._panel.size, " min=", board2._panel.get_combined_minimum_size())
	await get_tree().process_frame
	_log("MECH: board2 +1 frame size=", board2._panel.size, " min=", board2._panel.get_combined_minimum_size())
	await get_tree().process_frame
	_log("MECH: board2 +2 frames size=", board2._panel.size, " min=", board2._panel.get_combined_minimum_size())
	# retrying deferred place+show (the real open_board path) on the
	# stuck board2 — must land on exactly 720x640 within a few frames
	board2._open = true
	board2._place_tries = 0
	board2._place_and_show.call_deferred()
	await get_tree().process_frame
	_log("MECH: board2 RETRY +1 frame size=", board2._panel.size, " min=", board2._panel.get_combined_minimum_size(), " visible=", board2._panel.visible)
	await get_tree().process_frame
	_log("MECH: board2 RETRY +2 frames size=", board2._panel.size, " min=", board2._panel.get_combined_minimum_size(), " visible=", board2._panel.visible)
	await get_tree().process_frame
	_log("MECH: board2 RETRY +3 frames size=", board2._panel.size, " min=", board2._panel.get_combined_minimum_size(), " visible=", board2._panel.visible)
	# fresh board 3: deferred placement only
	var board3 := MissionBoard.new()
	hud.add_child(board3)
	board3._build_panel()
	board3._header_gold.text = "★ 0 gold • সোনা"
	board3._header_done.text = "0/100 • সম্পন্ন"
	board3._current_box.add_child(board3._mk_label("▶ CURRENT • বর্তমান মিশন", 14, Color(1.0, 0.84, 0.3)))
	var ct := board3._mk_label("Welcome to the City", 21, Color.WHITE)
	ct.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board3._current_box.add_child(ct)
	var cd := board3._mk_label("Talk to Rahim, the City Guard.", 14, Color(1, 1, 1, 0.8))
	cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board3._current_box.add_child(cd)
	board3._next_box.add_child(board3._chip_row(Color(1.0, 0.8, 0.15), "Village Delivery • গ্রামে পার্সেল   —   Deliver • পার্সেল • Village • HP/ST refill"))
	board3._done_box.add_child(board3._chip_row(Color(0.5, 0.5, 0.5), "No missions done yet — good luck! • এখনও কোনো মিশন শেষ হয়নি", true))
	_log("MECH: board3 min right after populate=", board3._panel.get_combined_minimum_size())
	board3._place_panel.call_deferred()
	await get_tree().process_frame
	_log("MECH: board3 DEFERRED +1 frame size=", board3._panel.size, " min=", board3._panel.get_combined_minimum_size())
	await get_tree().process_frame
	_log("MECH: board3 DEFERRED +2 frames size=", board3._panel.size, " min=", board3._panel.get_combined_minimum_size())
	await get_tree().process_frame
	_log("MECH: board3 DEFERRED +3 frames size=", board3._panel.size, " min=", board3._panel.get_combined_minimum_size())
	# hide the experiment boards so the final HUD shot stays clean
	board2._panel.visible = false
	board3._panel.visible = false
	# --- 6) ROOT-CAUSE test: autowrap labels with a fixed min WIDTH.
	# The min-height explosion comes from autowrap labels wrapping at
	# ~zero width before layout. If custom_minimum_size.x pins their
	# wrap width, the min height should be sane IMMEDIATELY (no layout
	# pass needed) and a SYNCHRONOUS _place_panel must land on 640.
	var board4 := MissionBoard.new()
	hud.add_child(board4)
	board4._build_panel()
	board4._header_gold.text = "★ 0 gold • সোনা"
	board4._header_done.text = "0/100 • সম্পন্ন"
	board4._current_box.add_child(board4._mk_label("▶ CURRENT • বর্তমান মিশন", 14, Color(1.0, 0.84, 0.3)))
	var dt := board4._mk_label("Welcome to the City", 21, Color.WHITE)
	dt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dt.custom_minimum_size = Vector2(600, 0)
	board4._current_box.add_child(dt)
	var dtb := board4._mk_label("শহরে স্বাগতম", 16, Color(1.0, 0.9, 0.6))
	dtb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dtb.custom_minimum_size = Vector2(600, 0)
	board4._current_box.add_child(dtb)
	var dd := board4._mk_label("Talk to Rahim, the City Guard.", 14, Color(1, 1, 1, 0.8))
	dd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dd.custom_minimum_size = Vector2(600, 0)
	board4._current_box.add_child(dd)
	var ddb := board4._mk_label("শহরের প্রহরী রহিমের সঙ্গে কথা বলুন।", 14, Color(1, 1, 1, 0.65))
	ddb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ddb.custom_minimum_size = Vector2(600, 0)
	board4._current_box.add_child(ddb)
	board4._current_box.add_child(board4._mk_label("Target: Talk to Rahim", 14, Color(1.0, 0.9, 0.5)))
	for t in ["Village Delivery • গ্রামে পার্সেল   —   Deliver • পার্সেল • Village • HP/ST refill",
		"Jungle Herbs • জঙ্গলের ভেষজ   —   Collect • সংগ্রহ • Jungle • HP/ST refill",
		"Mountain Peak • পাহাড়ের চূড়া   —   Visit • ঘুরুন • Mountain • HP/ST refill"]:
		board4._next_box.add_child(board4._chip_row(Color(1.0, 0.8, 0.15), t))
	board4._done_box.add_child(board4._chip_row(Color(0.5, 0.5, 0.5), "No missions done yet — good luck! • এখনও কোনো মিশন শেষ হয়নি", true))
	_log("MECH: board4 (min-width pinned) min right after populate=", board4._panel.get_combined_minimum_size())
	board4._place_panel()
	_log("MECH: board4 SYNC place -> size=", board4._panel.size, " min=", board4._panel.get_combined_minimum_size())
	board4._panel.visible = false
	# --- 7) Final HUD shot: touch UI on + long banner showing ---
	hud.set_touch_ui(true)
	hud.show_banner("✦ New Mission: Tour: Mountain Peak & Mountain Base — A Very Long Generated Mission Title That Keeps Going", Color(1.0, 0.84, 0.3))
	await _wait_s(1.0)
	_log("MECH: final banner rect=", hud._banner_label.get_rect(), " alpha=", hud._banner_label.modulate.a)
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png("res://screenshots/v080_mech_hud.png")
	_log("MECH: saved v080_mech_hud.png size=", img2.get_size())
	_log("MECH: DONE")
	_logf.close()
	get_tree().quit()
