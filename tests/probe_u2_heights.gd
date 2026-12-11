# v1.0.0 Update 2 Part B — HEIGHT probe (no world build).
# Loads ONLY the Terrain3D data and prints ground heights along
# two lines the activities need:
#   1. the coast pier line x=-1760, z=2800..3300 (where is the
#      waterline? the pier must reach the sea, not end on sand)
#   2. the peak ridge x=500, z=-3400..-2600 (find a viewpoint
#      BELOW the cloud band, whose billboards sit at 380-560 m —
#      the summit spot at 548 m is inside the clouds)
# Log: tests/probe_u2_heights.log
extends Node

func _ready() -> void:
	var logf := FileAccess.open("res://tests/probe_u2_heights.log", FileAccess.WRITE)
	var t := Terrain3D.new()
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	add_child(t)
	await get_tree().process_frame
	await get_tree().process_frame
	var data: Terrain3DData = t.data
	var out := func(s: String) -> void:
		print(s)
		logf.store_line(s)
		logf.flush()
	out.call("U2H: terrain regions=" + str(data.get_regions_active().size()) + " range=" + str(data.get_height_range()))
	out.call("U2H: --- pier line x=-1760 (sea level 0) ---")
	for z in range(2800, 3301, 50):
		var h := data.get_height(Vector3(-1760, 0, z))
		out.call("U2H: pier (-1760,%d) h=%.2f %s" % [z, h, "SEA" if h < 0.5 else "DRY"])
	out.call("U2H: --- peak ridge x=500 ---")
	for z in range(-3400, -2599, 100):
		var h := data.get_height(Vector3(500, 0, z))
		out.call("U2H: ridge (500,%d) h=%.1f %s" % [z, h, "BELOW-CLOUDS" if h < 370.0 else "IN-CLOUDS"])
	out.call("U2H: --- peak ridge x=300 and x=700 at z=-3100 ---")
	for x in [300.0, 700.0]:
		var h := data.get_height(Vector3(x, 0, -3100))
		out.call("U2H: ridge (%d,-3100) h=%.1f" % [int(x), h])
	out.call("U2H: --- summit fine grid x=500, z=-3420..-3260 ---")
	for z in range(-3420, -3259, 20):
		var h := data.get_height(Vector3(500, 0, z))
		out.call("U2H: summit (500,%d) h=%.1f" % [z, h])
	out.call("U2H: --- summit cross-section z=-3360/-3380, x=460..540 ---")
	for z in [-3360.0, -3380.0]:
		for x in [460.0, 480.0, 500.0, 520.0, 540.0]:
			var h := data.get_height(Vector3(x, 0, z))
			out.call("U2H: summit (%.0f,%.0f) h=%.1f" % [x, z, h])
	out.call("U2H: --- north edge x=500, z=-3420..-3600 ---")
	for z in range(-3420, -3601, -20):
		var h := data.get_height(Vector3(500, 0, z))
		out.call("U2H: north (500,%d) h=%s" % [z, str(h)])
	out.call("U2H: DONE")
	logf.close()
	get_tree().quit()
