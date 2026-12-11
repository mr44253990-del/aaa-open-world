# v1.0.0 Update 1 (W2) — probe: rewritten terrain/assets.tres (external refs)
# loads the .tres, checks 8 slots / names / albedo+normal present / 512x512,
# then runs TextureQuality.apply_to_assets(0..2) to prove the runtime swap
# still works after the rewrite.
# Usage: /tmp/godot471 --headless --path . res://tests/u1_probe_assets.tscn
# Log: tests/u1_probe_assets.log
extends Node

func _ready() -> void:
	var logf := FileAccess.open("res://tests/u1_probe_assets.log", FileAccess.WRITE)
	var lines: Array[String] = []
	var assets: Resource = load("res://terrain/assets.tres")
	if assets == null:
		lines.append("PROBE: FAIL assets.tres is null")
	else:
		lines.append("PROBE: assets.tres loaded: " + str(assets))
		var n: int = assets.get_texture_count()
		lines.append("PROBE: texture_count=" + str(n))
		var names: Array[String] = []
		var ok := true
		for i in n:
			var ta = assets.get_texture(i)
			if ta == null:
				lines.append("PROBE: FAIL slot %d null" % i)
				ok = false
				continue
			var nm := String(ta.get_name())
			names.append(nm)
			var alb: Texture2D = ta.get_albedo_texture()
			var nor: Texture2D = ta.get_normal_texture()
			var ainfo := "null" if alb == null else "%s %dx%d" % [alb.get_class(), alb.get_width(), alb.get_height()]
			var ninfo := "null" if nor == null else "%s %dx%d" % [nor.get_class(), nor.get_width(), nor.get_height()]
			lines.append("PROBE: slot %d name=%s albedo=%s normal=%s uv_scale=%s roughness=%s" % [i, nm, ainfo, ninfo, str(ta.uv_scale), str(ta.roughness)])
			if alb == null or nor == null:
				ok = false
			if alb != null and (alb.get_width() != 512 or alb.get_height() != 512):
				ok = false
		lines.append("PROBE: names=" + str(names))
		for level in [0, 1, 2]:
			var stats: Dictionary = TextureQuality.apply_to_assets(level, assets)
			var ta0 = assets.get_texture(0)
			var alb0: Texture2D = ta0.get_albedo_texture() if ta0 != null else null
			var nor0: Texture2D = ta0.get_normal_texture() if ta0 != null else null
			lines.append("PROBE: texq level=%d stats=%s alb0=%s nor0=%s" % [level, str(stats), "null" if alb0 == null else "%s %dx%d" % [alb0.get_class(), alb0.get_width(), alb0.get_height()], "null" if nor0 == null else nor0.get_class()])
		if n == 8 and ok:
			lines.append("PROBE: RESULT ASSETS_OK")
		else:
			lines.append("PROBE: RESULT ASSETS_BAD")
	for l in lines:
		print(l)
		logf.store_line(l)
	logf.close()
	get_tree().quit()
