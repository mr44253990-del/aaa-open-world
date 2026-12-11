extends Node
func _ready() -> void:
	var paths := ["res://assets/ui/backdrop_town.png", "res://assets/ui/backdrop_jungle.png", "res://assets/ui/backdrop_meadow.png", "res://assets/ui/backdrop_peak.png", "res://assets/ui/backdrop_beach.png"]
	var ok := true
	for p in paths:
		var tex: Texture2D = load(p)
		if tex == null:
			print("PROBE: FAIL ", p, " is null")
			ok = false
		else:
			print("PROBE: ok ", p, " ", tex.get_width(), "x", tex.get_height(), " ", tex.get_class())
	print("PROBE: RESULT BACKDROP_OK" if ok else "PROBE: RESULT BACKDROP_BAD")
	get_tree().quit()
