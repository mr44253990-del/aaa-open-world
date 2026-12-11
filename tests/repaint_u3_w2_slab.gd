# v0.9.0 Update 3 Worker 2 — narrow the jungle river's sand band.
# The pale "seam slab" in the jungle beauty shot is the river + its
# ~150 m wide sand banks (river 50 m + sand on both sides), with a
# hard straight edge, reading as a flat grey slab. This repaints the
# DRY outer sand (height > 2.5 m, i.e. above the water's edge) back
# to jungle green, feathered 40-60 m from the river centre, so the
# pale band is a thin natural bank instead of a slab. The true
# water's-edge sand (h <= 2.5) is untouched.
# Run ONLY after the jungle top-down confirms the slab is river+sand:
#   godot --headless --path . res://tests/repaint_u3_w2_slab.tscn
# Then re-run the slab probe to verify the repaint persisted.
extends Node

func _hash2(x: float, z: float) -> float:
	var v := sin(x * 12.9898 + z * 78.233) * 43758.5453
	return v - floor(v)

func _ready() -> void:
	var tn := Terrain3D.new()
	tn.region_size = 1024
	tn.vertex_spacing = 2.0
	tn.data_directory = "res://terrain"
	add_child(tn)
	await get_tree().process_frame
	await get_tree().process_frame
	var data: Terrain3DData = tn.data
	var repainted := 0
	var kept := 0
	# River through the jungle: x -2700..-2000, z -1500..-700, 2 m steps.
	for zi in range(-1500, -698, 2):
		var z := float(zi)
		var cx := -1900.0 + 500.0 * sin(z / 1400.0) + 250.0 * sin(z / 520.0 + 1.7)
		for xi in range(-2700, -1998, 2):
			var x := float(xi)
			var p := Vector3(x, 0, z)
			var tid: Vector3 = data.get_texture_id(p)
			if int(tid.x) != 2:
				continue
			var h: float = data.get_height(p)
			if h <= 2.5:
				kept += 1
				continue
			var d := absf(x - cx)
			if d <= 40.0:
				kept += 1
				continue
			# Feather 40-60 m: probabilistic edge so the new bank
			# line is organic, not a ruler-straight cut.
			if d < 60.0 and _hash2(x, z) > (d - 40.0) / 20.0:
				kept += 1
				continue
			data.set_control_base_id(p, 6)
			repainted += 1
	print("U3W2SLAB: repainted ", repainted, " sand->jungle samples, kept ", kept)
	data.save_directory("res://terrain")
	print("U3W2SLAB: saved terrain directory")
	# Verify persistence: re-read a few spots.
	for p in [Vector3(-2500, 0, -1200), Vector3(-2450, 0, -1100), Vector3(-2400, 0, -1000)]:
		var tid2: Vector3 = data.get_texture_id(p)
		print("U3W2SLAB: verify ", p, " tex=", int(tid2.x))
	print("U3W2SLAB: DONE")
	get_tree().quit()
