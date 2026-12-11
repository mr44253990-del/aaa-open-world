# v0.7.0 W1 probe: merged-template tri counts + material/texture health
# for the 18 hero GLBs (sess-2986115311). Same _merge_glb the game uses,
# so the numbers are the real in-game costs. Prints TRIS070 + MAT070
# lines; missing albedo textures are flagged (flowers_pack2 / traffic
# sign are suspect per the download report).
extends Node

func _ready() -> void:
	var pb := PropsBuilder.new()
	add_child(pb)
	var files := [
		["hero_house_1.glb", "height", 8.0, 0.0], ["hero_house_2.glb", "height", 9.0, 0.0],
		["hero_house_forest.glb", "height", 8.0, 0.0], ["hero_house_3.glb", "height", 8.0, 0.0],
		["hero_house_4.glb", "height", 8.0, 0.0], ["hero_house_5.glb", "height", 8.0, 0.0],
		["hero_house_sweet.glb", "height", 9.0, 0.0], ["hero_house_small.glb", "height", 7.0, 0.0],
		["apple_tree.glb", "height", 8.0, 0.0], ["orange_tree.glb", "height", 7.0, 0.0],
		["lemon_tree.glb", "height", 8.0, 0.0], ["papaya_tree.glb", "height", 9.0, 0.0],
		["hero_flowers_pack.glb", "height", 0.9, 0.0],
		["hero_flowers_pack2.glb", "height", 0.7, 0.0],
		["hero_street_lamp.glb", "height", 6.0, 0.0],
		["hero_traffic_light.glb", "height", 5.0, 0.0],
		["hero_traffic_sign.glb", "height", 3.0, 0.0],
		["hero_fire_hydrant.glb", "height", 1.0, 0.0],
	]
	for f in files:
		var arr: Array = pb._merge_glb("res://assets/sketchfab/" + f[0], f[1], float(f[2]), float(f[3]), [])
		var total := 0
		for t in arr:
			total += int(t["tris"])
		var h0 := -1.0
		var r0 := -1.0
		if not arr.is_empty():
			h0 = float(arr[0]["height"])
			r0 = float(arr[0]["radius"])
		print("TRIS070: %s templates=%d tris_total=%d h0=%.1f r0=%.1f" % [f[0], arr.size(), total, h0, r0])
		# material health: surfaces without any albedo texture AND with
		# a near-white albedo usually mean a missing/broken texture.
		if not arr.is_empty():
			var mesh: Mesh = arr[0]["mesh"]
			var no_tex := 0
			var with_tex := 0
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s) as StandardMaterial3D
				if m == null:
					continue
				if m.albedo_texture != null:
					with_tex += 1
				else:
					no_tex += 1
			print("MAT070: %s surfaces_with_tex=%d surfaces_flat=%d" % [f[0], with_tex, no_tex])
	print("TRIS070: DONE")
	get_tree().quit()
