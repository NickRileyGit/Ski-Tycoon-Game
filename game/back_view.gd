class_name BackView
extends Node
## The "Show back runs" buttons on ridges, and the trip round to the other side.
## It is one mountain and one resort: only where you look from changes.

const NEAR := 120.0          ## Screen points from a ridge top that count as pointing at it.
const HEIGHT := 46.0         ## The button floats this far above the ridge.
const LONGEST_WAIT := 6000   ## ms to wait for the other side to be painted.

var game: Game
var hidden_edge := Vector2.INF   ## Where a line being drawn ran out of sight.
var turning := false

var _buttons: Array[Button] = []
var _back: Button
var _up: Button
var _row := HBoxContainer.new()
var _cloud := ColorRect.new()
var _tops: Array[Vector2] = []
var _tops_for := []          ## The view and land that _tops was worked out for.

func setup(g: Game) -> void:
	game = g
	Terrain.from_behind = false
	Terrain.from_above = false
	g.back_of_mountain.show_side(false)
	g.mountain_from_above.show_side(false)
	var layer := CanvasLayer.new()
	layer.layer = 5              # Over the mountain, under the menus.
	add_child(layer)
	_cloud.color = Color("eef4fd")
	_cloud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cloud.visible = false
	layer.add_child(_cloud)
	_back = game.hud.button("Back to front view", turn.bind(Vector2.INF))
	_back.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	_back.visible = false
	_up = game.hud.button("View from above", rise)
	var row := _row
	row.add_theme_constant_override("separation", 8)
	row.add_child(_up)
	row.add_child(_back)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -12
	row.offset_top = 66
	game.hud.root.add_child(row)
	game.hud.root.move_child(row, 0)     # The Office, cards and bars stay on top.

func _process(_dt: float) -> void:
	var spots: Array[Vector2] = []
	_row.visible = not game.is_inside()
	# A long hint pushes the buttons down a line.
	var hint := game.hud.hint_box
	var clash := hint.visible and hint.position.x + hint.size.x + 8 > game.hud.root.size.x - 12 - _row.size.x
	_row.position.y = hint.position.y + hint.size.y + 8 if clash else 66.0
	if not (game.is_inside() or game.village.is_moving() or game.park.is_moving() or Terrain.from_behind or Terrain.from_above or turning or game.is_drawing() or game.hud.office.visible or game.resort.plots.is_empty()):
		spots = _spots()
	while _buttons.size() < spots.size():
		var b := game.hud.button("Show back runs", func() -> void: pass)
		b.pressed.connect(func() -> void: turn(b.get_meta("spot")))
		game.hud.root.add_child(b)
		game.hud.root.move_child(b, 0)     # Cards and bars stay on top.
		_buttons.append(b)
	for i in _buttons.size():
		_buttons[i].visible = i < spots.size()
		if i < spots.size():
			_buttons[i].set_meta("spot", spots[i])
			_buttons[i].position = (_on_screen(spots[i]) - Vector2(_buttons[i].size.x / 2, HEIGHT + _buttons[i].size.y)).round()

## Where the space under the view buttons starts.
func below() -> float:
	return _row.position.y + _row.size.y + 8.0 if _row.visible else 66.0

## Ridge tops that should have a button now. They all show while a build tool is
## picked, since a touch screen has no pointer to hover with.
func _spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if hidden_edge != Vector2.INF:
		out.append(hidden_edge)
	var pointer := get_viewport().get_mouse_position()
	var screen := get_viewport().get_visible_rect().grow_individual(-90, -170, -90, -80)
	for top in _ridge_tops():
		var at := _on_screen(top)
		if not screen.has_point(at) or out.any(func(o: Vector2) -> bool: return _on_screen(o).distance_to(at) < 190.0):
			continue
		if game.tool in ["run", "tow", "double", "snowmaker"] or pointer.distance_to(at - Vector2(0, HEIGHT / 2)) < NEAR:
			out.append(top)
	return out

func _ridge_tops() -> Array[Vector2]:
	var view := _camera().view_rect()
	var key := [floori(view.position.x / 64.0), ceili(view.end.x / 64.0), game.resort.plots.keys()]
	if key != _tops_for:
		_tops_for = key
		_tops = BackSide.peaks(key[0] * 64.0, key[1] * 64.0).filter(func(p: Vector2) -> bool:
			return game.resort.owns(p) or game.resort.owns(Vector2(p.x, BackSide.start_y(p.x) + BackSide.ROOM)))
	return _tops

## Swings round behind a ridge, or back to the front for Vector2.INF.
func turn(ridge: Vector2) -> void:
	if ridge != Vector2.INF or Terrain.from_behind or Terrain.from_above:
		await _look("behind" if ridge != Vector2.INF else "front", ridge)

## Up to where both sides of every ridge show at once.
func rise() -> void:
	if not Terrain.from_above:
		await _look("above", game.world.centre())

func _look(from: String, spot: Vector2) -> void:
	if turning:
		return
	turning = true
	hidden_edge = Vector2.INF
	_cloud.color.a = 0.0
	_cloud.visible = true
	await create_tween().tween_property(_cloud, "color:a", 1.0, 0.22).finished
	var cam := _camera()
	# What you were working on stays in view, so the other end is easy to find.
	var started := game.loose_end()
	if spot == Vector2.INF:
		spot = game.world.centre()
	if started != Vector2.INF and from != "above":
		spot = started
	var level := cam.zoom.x
	Terrain.from_behind = from == "behind"
	Terrain.from_above = from == "above"
	match from:
		"behind":
			var valley := Vector2(spot.x, BackSide.start_y(spot.x) + BackSide.ROOM)
			cam.look_at_spot((Terrain.to_picture(Vector2(spot.x, BackSide.fold(roundi(spot.x / BackSide.COLUMN)).y)) + Terrain.to_picture(valley)) / 2.0, cam.min_zoom() * 1.1)
		"above":
			cam.look_at_spot(Terrain.to_picture(spot), clampf(level, cam.min_zoom(), 1.3))
		"front":
			# A start behind a ridge usually ends further up, so leave room above it.
			var up := 180.0 if started != Vector2.INF and Terrain.is_hidden(spot) else 0.0
			cam.look_at_spot(Terrain.to_picture(spot) - Vector2(0, up), clampf(level, 0.9, 1.3))
	var sides := {"front": game.mountain, "behind": game.back_of_mountain, "above": game.mountain_from_above}
	for side: String in sides:
		sides[side].show_side(side == from)
	_back.visible = from != "front"
	_up.visible = from != "above"
	game.view_turned()
	var since := Time.get_ticks_msec()
	while not sides[from].is_painted() and Time.get_ticks_msec() - since < LONGEST_WAIT:
		await get_tree().process_frame
	await create_tween().tween_property(_cloud, "color:a", 0.0, 0.3).finished
	_cloud.visible = false
	turning = false

func _on_screen(world: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * Terrain.to_picture(world)

func _camera() -> MapCamera:
	return get_viewport().get_camera_2d() as MapCamera
