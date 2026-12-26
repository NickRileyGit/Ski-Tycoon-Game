extends CanvasLayer
## The zoom buttons and the loading message.

@export var camera: MapCamera
@export var mountain: MountainView


func _ready() -> void:
	%WholeMountain.pressed.connect(func() -> void: camera.glide_to(camera.min_zoom()))
	%ZoomOut.pressed.connect(func() -> void: camera.glide_to(camera.zoom.x / 1.5))
	%ZoomIn.pressed.connect(func() -> void: camera.glide_to(camera.zoom.x * 1.5))
	mountain.first_view_ready.connect(%Loading.hide)
