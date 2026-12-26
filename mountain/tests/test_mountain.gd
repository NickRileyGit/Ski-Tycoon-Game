extends SceneTree
## Checks the mountain rules. Run from the project folder:
##   godot --headless --script res://mountain/tests/test_mountain.gd

var _failed := 0


func _initialize() -> void:
	_test_picking_matches_drawing()
	_test_land_is_repeatable()
	_test_slices_join_up()
	_test_clearing()
	await _test_camera()
	print("FAILED: %d" % _failed if _failed else "All mountain checks passed")
	quit(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("FAIL: ", what)


func _test_picking_matches_drawing() -> void:
	for i in 300:
		var world := Vector2(Terrain.chance(i, 0, 9) * 12000 - 6000, 20 + Terrain.chance(i, 1, 9) * 1470)
		if Terrain.is_hidden(world, 0.0):
			continue
		var picked := Terrain.to_world(Terrain.to_picture(world))
		# A spot can hide just behind an edge, so allow the small hidden slack.
		_check(Terrain.to_picture(picked).distance_to(Terrain.to_picture(world)) < 1.0, "pick at %s gave %s" % [world, picked])
	_check(Terrain.to_world(Vector2(1400, 5)) == Vector2.INF, "sky is not ground")


func _test_land_is_repeatable() -> void:
	for x: int in [-9000, -3, 0, 2799, 2801, 40000]:
		var before := Terrain.height_at(Vector2(x, 700))
		Terrain._strips.clear()
		_check(Terrain.height_at(Vector2(x, 700)) == before, "same height twice at %d" % x)
	# No cliffs where one group of peaks meets the next, or one strip the next.
	for x in range(-8400, 8400, 256):
		for y in range(0, Terrain.DEPTH, 100):
			var step := absf(Terrain.height_at(Vector2(x - 2, y)) - Terrain.height_at(Vector2(x + 2, y)))
			_check(step < 12.0, "smooth ground at %d, %d (step %.1f)" % [x, y, step])


func _test_slices_join_up() -> void:
	# A sprite that crosses an edge must be in both slices, at the same height.
	var left := SlicePainter.survey(-1)
	var right := SlicePainter.survey(0)
	var crossing := 0
	for i in left.sprites.size():
		if left.corners[i].x + left.sprites[i].get_width() > SlicePainter.WIDTH and left.corners[i].x < SlicePainter.WIDTH:
			crossing += 1
			var j := right.tiles.find(left.tiles[i])
			_check(j >= 0 and right.corners[j] == left.corners[i] - Vector2i(SlicePainter.WIDTH, 0), "sprite on %s joins up" % left.tiles[i])
	_check(crossing > 0, "some sprites cross the edge")


func _test_clearing() -> void:
	var tree := Vector2i(200, 150)
	while not LandCover.has_trees(tree):
		tree.x += 1
	var boulder := Vector2i(0, 100)
	while LandCover.boulders(boulder) == 0:
		boulder.x += 1
	LandCover.clear([tree] as Array[Vector2i])
	LandCover.clear([boulder] as Array[Vector2i])
	_check(not LandCover.has_trees(tree) and LandCover.is_cleared(tree), "trees cleared")
	_check(LandCover.boulders(boulder) == 0, "boulder cleared")
	LandCover.cleared = {}
	_check(LandCover.has_trees(tree), "trees come back when nothing is cleared")


func _test_camera() -> void:
	# Headless windows start at 64 points, where the menus cover everything.
	await process_frame
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var camera: MapCamera = main.get_node("Camera")
	var mountain: MountainView = main.get_node("Mountain")
	var middle := camera.get_viewport_rect().size / 2

	var point := middle + Vector2(200, 60)
	var under := camera.position + (point - middle) / camera.zoom
	camera.zoom_at(2.0, point)
	_check((camera.position + (point - middle) / camera.zoom).distance_to(under) < 0.5, "zoom keeps the spot under the pointer")

	camera.scroll_by(Vector2(0, 1e6))
	_check(is_zero_approx(camera.view_rect().position.y), "stops at the sky")
	camera.scroll_by(Vector2(0, -1e6))
	_check(is_equal_approx(camera.view_rect().end.y - camera.covered_below / camera.zoom.y, Terrain.PICTURE_HEIGHT), "stops at the valley floor")
	camera.scroll_by(Vector2(-60000, 0))
	_check(camera.position.x > 30000, "no limit sideways")
	camera.position.x = 1400

	# Two fingers moving apart zoom in, through the real input path.
	var before := camera.zoom.x
	for finger in 2:
		var touch := InputEventScreenTouch.new()
		touch.index = finger
		touch.pressed = true
		touch.position = middle + Vector2(-50 + finger * 100, 0)
		root.push_input(touch)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = middle + Vector2(100, 0)
	root.push_input(drag)
	_check(is_equal_approx(camera.zoom.x, before * 1.5), "pinch zooms (%.2f to %.2f)" % [before, camera.zoom.x])
	var x := camera.position.x
	var pan := InputEventPanGesture.new()
	pan.delta = Vector2(5, 0)
	root.push_input(pan)
	_check(camera.position.x > x, "trackpad scrolls")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = middle
	before = camera.zoom.x
	root.push_input(wheel)
	_check(camera.zoom.x < before, "mouse wheel zooms out")

	# Clearing repaints what is on screen.
	while mountain.is_busy() or not mountain._shown.has(5):
		await process_frame
	var old: Texture2D = mountain._shown[5].texture
	mountain.set_cleared([Vector2i(170, 150)] as Array[Vector2i])
	await process_frame
	while mountain.is_busy():
		await process_frame
	_check(mountain._shown[5].texture != old, "cleared slice repainted")
	main.queue_free()
	await process_frame
