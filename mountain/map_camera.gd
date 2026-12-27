class_name MapCamera
extends Camera2D
## Scroll and zoom. Mouse: drag, wheel to zoom. Trackpad: two fingers to scroll,
## pinch to zoom. Touch: drag, pinch. Keys: arrows or WASD, + and -.

const MAX_ZOOM := 5.0
const WHOLE_MOUNTAIN_WIDTH := 2800.0
const KEY_SPEED := 900.0     ## Screen points per second.
const WHEEL_STEP := 1.15
const PAN_SPEED := 12.0      ## Screen points per unit of trackpad scroll.

var covered_below := 0.0     ## Screen points at the bottom hidden by menus. The view can scroll that much lower.
var _fingers := {}           ## Finger number -> position.
var _dragging := false
var _glide_target := 0.0     ## Zoom level a button asked for, or 0.


func _ready() -> void:
	get_viewport().size_changed.connect(_fix)
	position = Vector2(WHOLE_MOUNTAIN_WIDTH, Terrain.PICTURE_HEIGHT) / 2
	zoom = Vector2.ONE * min_zoom()
	_fix()


func _process(delta: float) -> void:
	var keys := Vector2(
		_held(KEY_RIGHT, KEY_D) - _held(KEY_LEFT, KEY_A),
		_held(KEY_DOWN, KEY_S) - _held(KEY_UP, KEY_W))
	if keys != Vector2.ZERO:
		scroll_by(-keys * KEY_SPEED * delta)
	if _glide_target > 0.0:
		zoom *= pow(_glide_target / zoom.x, 1.0 - exp(-delta * 7.0))
		if absf(_glide_target / zoom.x - 1.0) < 0.004:
			zoom = Vector2.ONE * _glide_target
			_glide_target = 0.0
		_fix()


func _unhandled_input(event: InputEvent) -> void:
	# Touches also arrive as pretend mouse events, for the buttons. Skip those.
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
			_dragging = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(zoom.x * WHEEL_STEP, event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(zoom.x / WHEEL_STEP, event.position)
	elif event is InputEventMouseMotion and _dragging:
		scroll_by(event.relative)
	elif event is InputEventPanGesture:
		scroll_by(-event.delta * PAN_SPEED)
	elif event is InputEventMagnifyGesture:
		zoom_at(zoom.x * event.factor, event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = event.position
		else:
			_fingers.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		_drag_finger(event.index, event.position)
	elif event is InputEventKey and event.pressed:
		if event.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			zoom_at(zoom.x * 1.3, _screen() / 2)
		elif event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
			zoom_at(zoom.x / 1.3, _screen() / 2)


## The part of the picture on screen.
func view_rect() -> Rect2:
	var size := _screen() / zoom
	return Rect2(position - size / 2, size)


## Real screen pixels per art pixel.
func pixel_scale() -> float:
	return zoom.x * get_window().content_scale_factor


## Far enough out to see a whole mountain, side to side and top to bottom.
func min_zoom() -> float:
	if Terrain.from_behind:
		return _screen().y / Terrain.BACK_HEIGHT
	return maxf(0.12, minf(_screen().x / WHOLE_MOUNTAIN_WIDTH, _screen().y / Terrain.picture_height()))


func scroll_by(points: Vector2) -> void:
	_glide_target = 0.0
	position += -points / zoom
	_fix()


## Zoom while keeping the spot under the pointer still.
func zoom_at(level: float, point: Vector2) -> void:
	_glide_target = 0.0
	var from_middle := point - _screen() / 2
	var spot := position + from_middle / zoom
	zoom = Vector2.ONE * clampf(level, min_zoom(), MAX_ZOOM)
	position = spot - from_middle / zoom
	_fix()


## Move smoothly to a zoom level, keeping the middle of the screen in place.
func glide_to(level: float) -> void:
	_glide_target = clampf(level, min_zoom(), MAX_ZOOM)


## Jump straight to a point in the picture.
func look_at_spot(spot: Vector2, level: float) -> void:
	_glide_target = 0.0
	_dragging = false
	zoom = Vector2.ONE * level
	position = spot
	_fix()


func _held(key: Key, other: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(key) or Input.is_physical_key_pressed(other) else 0.0


func _drag_finger(finger: int, to: Vector2) -> void:
	var before: Vector2 = _fingers[finger]
	_fingers[finger] = to
	scroll_by((to - before) / _fingers.size())
	if _fingers.size() == 2:
		var other: Vector2 = _fingers.values()[1 if _fingers.keys()[0] == finger else 0]
		var old_gap := before.distance_to(other)
		if old_gap > 1.0:
			zoom_at(zoom.x * to.distance_to(other) / old_gap, (to + other) / 2)


## Stop at the valley floor, and at the sky once the peaks are halfway down the
## screen. Zoomed right out, the whole mountain fits, so there is no extra sky.
## Left and right have no limit.
func _fix() -> void:
	zoom = Vector2.ONE * clampf(zoom.x, min_zoom(), MAX_ZOOM)
	var half := _screen().y / zoom.y / 2
	var lowest := Terrain.picture_height() - half + covered_below / zoom.y
	var closeness := clampf((zoom.x / min_zoom() - 1.0) / 0.5, 0.0, 1.0)
	var highest := lerpf(half, minf(half, Terrain.summit_line()), closeness)
	position.y = clampf(position.y, minf(highest, lowest), lowest)


func _screen() -> Vector2:
	return get_viewport_rect().size
