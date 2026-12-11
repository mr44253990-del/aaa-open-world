extends Node
func _ready() -> void:
	var s: Script = load("res://scripts/home.gd")
	print("PROBE: home.gd loads: ", s != null, " class: ", s.get_class() if s != null else "null")
	var h = s.new()
	print("PROBE: home instantiate ok: ", h != null)
	print("PROBE: CINE_SHOTS=", h.get("CINE_SHOTS") if h != null else "n/a")
	get_tree().quit()
