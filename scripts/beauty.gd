# RAKIB OPEN WORLD — beauty-shot mode (v0.8.0 W3).
# Hides EVERY CanvasLayer under the scene root (HUD, Home, mission
# board, dialogue, touch buttons, pause panel, compass, zone label,
# mission tracker, banners, minimap, quality label, toasts...) for
# clean screenshots, then restores exactly the layers that were
# visible before. Implemented WITHOUT touching hud.gd: it only flips
# CanvasLayer.visible on the layers it found, and puts them back.
# The 3D world is untouched — CanvasLayers only carry UI.
#
# Usage (one flag away in the shot runner):
#   var hidden := BeautyMode.enable(main)
#   await _shot("v080_town_beauty")
#   BeautyMode.disable(hidden)
class_name BeautyMode
extends RefCounted

# Hide all visible CanvasLayers under root. Returns the list that was
# hidden, so disable() can restore exactly those (layers already
# hidden — e.g. Home during gameplay — stay hidden).
static func enable(root: Node) -> Array:
	var hidden: Array = []
	for cl in _canvas_layers(root):
		if cl.visible:
			hidden.append(cl)
			cl.visible = false
	print("BEAUTY: hid ", hidden.size(), " CanvasLayer(s)")
	return hidden

# Restore the layers enable() hid. Safe to call with an empty list,
# and skips layers freed since (chunk unload never frees UI, but be
# safe anyway).
static func disable(hidden: Array) -> void:
	var n := 0
	for cl in hidden:
		if is_instance_valid(cl):
			(cl as CanvasLayer).visible = true
			n += 1
	print("BEAUTY: restored ", n, " CanvasLayer(s)")

static func _canvas_layers(root: Node) -> Array:
	var out: Array = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasLayer:
			out.append(n)
		for ch in n.get_children():
			stack.append(ch)
	return out
