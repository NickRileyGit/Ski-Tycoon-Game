extends Node2D


func _enter_tree() -> void:
	# Keep buttons and text a readable size on Retina Macs and phones.
	get_window().content_scale_factor = maxf(1.0, DisplayServer.screen_get_scale())
