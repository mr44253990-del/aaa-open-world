# v0.5 probe: which rendering driver is actually active, and does the
# viewport have a texture? (The v0.5 runner got null viewport textures.)
extends Node

func _ready() -> void:
	print("DRIVER: rendering_driver=", RenderingServer.get_current_rendering_driver_name())
	print("DRIVER: rendering_method=", RenderingServer.get_current_rendering_method())
	print("DRIVER: video_adapter=", RenderingServer.get_video_adapter_name())
	await get_tree().process_frame
	await get_tree().process_frame
	var tex := get_viewport().get_texture()
	print("DRIVER: viewport texture=", tex)
	if tex != null:
		var img := tex.get_image()
		print("DRIVER: viewport image=", img, " size=", img.get_size() if img != null else "null")
	print("DRIVER: DONE")
	get_tree().quit()
