extends Node

# Probe the bridge GLB mesh: deck profile along its length.
# The walkway planks run along local Z; at the centreline (|x| small)
# the planks are the highest surface, so max-y per Z bin = deck top.
# Run: godot --headless --path . res://tests/probe_bridge_deck.tscn

func _ready() -> void:
	var ps: PackedScene = load("res://assets/sketchfab/bridge.glb")
	if ps == null:
		print("BRIDGE_DECK: load FAILED")
		get_tree().quit()
		return
	var inst := ps.instantiate() as Node3D
	add_child(inst)
	await get_tree().process_frame
	await get_tree().process_frame
	var bins: Dictionary = {}
	var gmin := 1e9
	var gmax := -1e9
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != inst:
			var p3 := p as Node3D
			if p3 != null:
				xf = p3.transform * xf
			p = p.get_parent()
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			if arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				var w: Vector3 = xf * v
				gmin = minf(gmin, w.y)
				gmax = maxf(gmax, w.y)
				if absf(w.x) < 1.5:
					var b := int(floor((w.z + 27.7) / 5.54))
					if not bins.has(b):
						bins[b] = -1e9
					bins[b] = maxf(float(bins[b]), w.y)
	print("BRIDGE_DECK: local y range ", gmin, " .. ", gmax)
	var keys: Array = bins.keys()
	keys.sort()
	for k in keys:
		var zc := -27.7 + (float(k) + 0.5) * 5.54
		print("BRIDGE_DECK: z=%+.1f deck_top_y=%+.2f" % [zc, float(bins[k])])
	get_tree().quit()
