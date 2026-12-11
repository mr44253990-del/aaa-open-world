extends Node

# Verify the packed control map: get_texture_id() must return the intended
# base texture id at each zone point. (get_pixel returns the raw packed float,
# which is meaningless as a number — do NOT check it.)
# Expected ids: 0 grass, 1 dirt, 2 sand, 3 rock, 4 snow, 5 asphalt, 6 jungle, 7 dry grass
const CHECKS := [
	[Vector3(0, 0, 1200), 5, "city plaza asphalt"],
	[Vector3(0, 0, 600), 5, "city asphalt"],
	[Vector3(2430, 0, 810), 7, "village drygrass"], # v0.5: (2400,840) is grass under the new 0.22 drygrass threshold — (2430,810) is a real drygrass cell (probe_snow2)
	[Vector3(-2500, 0, -1000), 6, "jungle"],
	[Vector3(-2000, 0, -3200), 3, "mountain rock"],
	[Vector3(0, 0, -3900), 4, "mountain peak snow"],
	[Vector3(-3000, 0, 3300), 2, "coast sand"],
	[Vector3(-1712, 0, 1200), 2, "river sand"],
	[Vector3(-2600, 0, -600), 2, "lake sand"],
	[Vector3(-1000, 0, 500), 0, "plain grass"],
]

func _ready() -> void:
	var t := Terrain3D.new()
	add_child(t)
	await get_tree().process_frame
	t.region_size = 1024
	t.vertex_spacing = 2.0
	t.data_directory = "res://terrain"
	var data: Terrain3DData = t.data
	var fails := 0
	for c in CHECKS:
		var tid: Vector3 = data.get_texture_id(c[0])
		var got: int = int(tid.x)
		var ok: bool = got == c[1]
		if not ok:
			fails += 1
		print("VERIFY: ", c[2], " at ", c[0], " base=", got, " expect=", c[1], " ", "PASS" if ok else "FAIL")
	print("VERIFY: ", "ALL PASS" if fails == 0 else str(fails) + " FAILURES")
	get_tree().quit()
