extends SceneTree
## Checks the mountain rules. Run from the project folder:
##   godot --headless --script res://mountain/tests/test_mountain.gd

const FIRST_MOUNTAIN := "ede2d6c793c7b208568a805a9a7d4bd8" ## What its heights add up to.

var _failed := 0


func _initialize() -> void:
	_test_picking_matches_drawing()
	_test_land_is_repeatable()
	_test_slices_join_up()
	_test_clearing()
	_test_snow_marks()
	_test_from_behind()
	_test_from_above()
	_test_slope_view()
	_test_new_mountains()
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


func _test_snow_marks() -> void:
	# Snow lasts all summer near the summits and nowhere else, and deep snow hides everything.
	var slice := SlicePainter.survey(5)
	var marks := SlicePainter.compose(slice, {})[2]
	var lasting := 0
	for x in range(0, marks.get_width(), 2):
		for y in range(0, marks.get_height(), 2):
			var mark := marks.get_pixel(x, y)
			var need := mark.g * (1.0 - SlicePainter.LOWEST_MARK) + SlicePainter.LOWEST_MARK
			_check(need < 1.0, "full cover is white everywhere")
			if need <= 0.0:
				lasting += 1
				_check(mark.r * SlicePainter.MARKED_HEIGHT > SlicePainter.LASTING.x - 3.0, "no summer snow low down")
	_check(lasting > 50, "patches of snow stay by the summit (%d)" % lasting)
	_check(slice.sprites.size() == slice.summer_sprites.size(), "every tree has a summer look")
	for i in slice.sprites.size():
		_check(slice.sprites[i].get_size() == slice.summer_sprites[i].get_size(), "of the same size")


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


func _test_from_behind() -> void:
	Terrain.from_behind = true
	var seen := 0
	for i in 300:
		var world := Vector2(Terrain.chance(i, 0, 9) * 12000 - 6000, 300 + Terrain.chance(i, 1, 9) * 900)
		# The first few pixels are under the edge of the cloud.
		if Terrain.is_hidden(world) or world.y < BackSide.start_y(world.x) + 15.0:
			continue
		seen += 1
		var picked := Terrain.to_world(Terrain.to_picture(world))
		_check(Terrain.to_picture(picked).distance_to(Terrain.to_picture(world)) < 1.0, "from behind, pick at %s gave %s" % [world, picked])
	_check(seen > 100, "plenty of ground shows from behind (%d of 300)" % seen)
	_check(Terrain.to_world(Vector2(0, Terrain.BACK_HEIGHT - 1)) == Vector2.INF, "cloud is not ground")

	# The point of the view: back slopes hidden from the front show here, foot to ridge.
	var tops := BackSide.peaks(-8000, 8000)
	var shown := 0
	var hidden_in_front := 0
	var total := 0
	for top in tops:
		var valley := BackSide.fold(int(top.x) / BackSide.COLUMN).x
		for y in range(int(valley), int(top.y), 10):
			total += 1
			Terrain.from_behind = true
			shown += int(not Terrain.is_hidden(Vector2(top.x, y)))
			Terrain.from_behind = false
			hidden_in_front += int(Terrain.is_hidden(Vector2(top.x, y)))
	print("%d ridges: back slopes %d%% hidden from the front, %d%% shown from behind" % [tops.size(), 100 * hidden_in_front / total, 100 * shown / total])
	_check(tops.size() > 10 and shown > total * 0.95, "back slopes show from behind")

	# The painted trees stand where the rules say they do.
	Terrain.from_behind = true
	var slice := SlicePainter.survey(-5, true)
	_check(slice.sprites.size() > 100, "trees are painted from behind")
	for i in slice.sprites.size():
		var foot := Terrain.to_picture(LandCover.spot(slice.tiles[i])) + Vector2(5 * SlicePainter.WIDTH, 0)
		var drawn := Vector2(slice.corners[i]) + Vector2(slice.sprites[i].get_width() / 2, slice.sprites[i].get_height() - 1)
		_check(foot.distance_to(drawn) < 2.5, "tree on %s at %s, painted at %s" % [slice.tiles[i], foot, drawn])
	Terrain.from_behind = false


func _test_from_above() -> void:
	Terrain.from_above = true
	var hidden := 0
	for i in 600:
		var world := Vector2(Terrain.chance(i, 0, 9) * 12000 - 6000, 40 + Terrain.chance(i, 1, 9) * 1440)
		hidden += int(Terrain.is_hidden(world))
		_check(Terrain.to_world(Terrain.to_picture(world)).distance_to(world) < 3.0, "from above, pick at %s" % world)
	_check(hidden == 0, "no ridge hides anything from above (%d of 600 hidden)" % hidden)
	var slice := SlicePainter.survey(4, false, true)
	for i in slice.sprites.size():
		var foot := Terrain.to_picture(LandCover.spot(slice.tiles[i])) - Vector2(4 * SlicePainter.WIDTH, 0)
		var drawn := Vector2(slice.corners[i]) + Vector2(slice.sprites[i].get_width() / 2, slice.sprites[i].get_height() - 1)
		_check(foot.distance_to(drawn) < 2.5, "from above, tree on %s stands on its spot" % slice.tiles[i])
	Terrain.from_above = false


func _test_slope_view() -> void:
	for side: String in ["front", "behind", "above"]:
		Terrain.from_behind = side == "behind"
		Terrain.from_above = side == "above"
		var index := -5 if Terrain.from_behind else 4
		var lay := SlopePainter.survey(index, Terrain.from_behind, Terrain.from_above)
		var seen := 0
		for i in 300:
			var at := Vector2i(i * 53 % SlicePainter.WIDTH, 60 + i * 97 % (lay.image.get_height() - 80))
			var c := lay.image.get_pixelv(at)
			var world := Terrain.to_world(Vector2(at) + Vector2(index * SlicePainter.WIDTH, 0.5))
			if c.a8 == 0 or world == Vector2.INF or world.y > Terrain.DEPTH - 12 or world.y < 12:
				continue
			seen += 1
			var height := (c.g8 * 256 + c.b8) / 65535.0 * SlicePainter.MARKED_HEIGHT
			_check(absf(height - Terrain.height_at(world)) < 5.0, "%s, height at %s" % [side, world])
			_check(absf(c.r - Terrain.slope_pct_at(world) / 100.0) < 0.06, "%s, slope at %s" % [side, world])
		_check(seen > 100, "%s, ground in the slope difficulty view (%d spots)" % [side, seen])
		_check(not lay.labels.is_empty(), "%s, heights are written on the lines" % side)
	Terrain.from_behind = false
	Terrain.from_above = false
	for slope: float in [0.1, 0.249, 0.25, 0.399, 0.4, 0.59]:
		_check(["green", "blue", "black"][SlopePainter.kind(slope)] == Land.rating(slope), "%s is colored like a run that steep" % slope)


func _test_new_mountains() -> void:
	# Resorts have been built on the first mountain, so not one spot of it may ever move.
	var first := HashingContext.new()
	first.start(HashingContext.HASH_MD5)
	for strip in range(-12, 24, 2):
		for h in Terrain.strip(strip):
			first.update(var_to_bytes(roundi(h * 100.0)))
	var mark := first.finish().hex_encode()
	_check(mark == FIRST_MOUNTAIN, "the first mountain is as it always was (%s)" % mark)
	var spot := Vector2(1234, 567)
	var before := Terrain.height_at(spot)

	for number: int in [1, 2, 3]:
		Terrain.use(number)
		for side: int in [-1, 1]:
			for deal in 3:
				var kinds := range(1, 6).map(func(i: int) -> String: return Regions.kind(number, side * (deal * 5 + i)))
				kinds.sort()
				var all := Regions.KINDS.keys()
				all.sort()
				_check(kinds == all, "mountain %d has one of every kind in five areas" % number)
		_check(Regions.kind(number, 0) == "mixed", "a resort starts with a bit of everything")
		var near := [Regions.kind(number, -1), Regions.kind(number, 0), Regions.kind(number, 1)]
		_check(near[0] != near[1] and near[1] != near[2] and near[0] != near[2], "and three different areas to choose from")
		_check(not BackSide.peaks(Regions.START, Regions.START + Regions.WIDTH).is_empty(), "mountain %d has a back run to build close by" % number)
		var steep := {}
		for area in range(-5, 6):
			for x in range(Regions.left_of(area), Regions.left_of(area) + Regions.WIDTH, 40):
				for y in range(60, 1340, 40):
					var at := Vector2(x, y)
					_check(Terrain.height_at(at) < Terrain.MAX_HEIGHT, "nothing is too tall")
					var look: Vector2i = steep.get_or_add(Regions.kind(number, area), Vector2i.ZERO)
					steep[Regions.kind(number, area)] = look + Vector2i(int(Terrain.slope_pct_at(at) >= 40.0), 1)
			for y in range(0, Terrain.DEPTH, 50):
				var edge := Regions.left_of(area)
				_check(absf(Terrain.height_at(Vector2(edge - 2, y)) - Terrain.height_at(Vector2(edge + 2, y))) < 12.0, "areas join up")
		var share := func(kind: String) -> float: return float(steep[kind].x) / steep[kind].y
		_check(share.call("easy") < 0.05 and share.call("easy") < share.call("mixed") and share.call("mixed") < share.call("hard") and share.call("hard") < share.call("extreme"),
			"mountain %d gets steeper from kind to kind" % number)
		_check(share.call("extreme") > 0.25, "extreme areas are really steep")
		_check(Terrain.height_at(spot) != before, "mountain %d is another one" % number)
		var here := Terrain.height_at(spot)
		Terrain.use(0)
		_check(Terrain.height_at(spot) == before, "the first mountain comes back")
		Terrain.use(number)
		_check(Terrain.height_at(spot) == here, "and so does mountain %d" % number)
	Terrain.use(0)


## The Office is wide enough to reach the view buttons, and has to cover them.
func _test_office(hud: GameHud) -> void:
	var office := hud.office
	office.open("Goals")
	for i in 3:
		await process_frame
	var x: Button = office.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "X")[0]
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = x.get_global_rect().get_center()
		root.push_input(click)
	_check(not office.visible, "the X closes the Office with the view buttons behind it")

	office.open("Goals")
	office.close_soon(3.0)
	office._process(2.9)
	_check(office.visible, "the Office stays up for a moment after you pick a goal")
	office._process(0.2)
	_check(not office.visible, "and then closes by itself")
	office.open("Goals")
	office.close_soon(3.0)
	office.open("Crews")
	office._process(4.0)
	_check(office.visible, "but not if you went on to another page")
	office.close()

func _test_camera() -> void:
	# Headless windows start at 64 points, where the menus cover everything.
	await process_frame
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	# A new game asks for a country first, and the mountain can't be moved until then.
	var picker: CountryPicker = main.get_node("Game").hud.country_picker
	_check(picker.visible, "a new game asks for a country")
	picker._choose("Canada")
	picker._go.pressed.emit()
	_check(not picker.visible, "and starts once you have picked")
	var tutorial: Tutorial = main.get_node("Game").hud.tutorial
	_check(tutorial.visible, "with the tutorial")
	tutorial._skip.pressed.emit()
	_check(not tutorial.visible, "which can be skipped")
	var camera: MapCamera = main.get_node("Camera")
	var mountain: MountainView = main.get_node("Mountain")
	var middle := camera.get_viewport_rect().size / 2

	var point := middle + Vector2(200, 60)
	var under := camera.position + (point - middle) / camera.zoom
	camera.zoom_at(2.0, point)
	_check((camera.position + (point - middle) / camera.zoom).distance_to(under) < 0.5, "zoom keeps the spot under the pointer")

	camera.scroll_by(Vector2(0, 1e6))
	_check(is_equal_approx(camera.position.y, Terrain.summit_line()), "stops with the peaks halfway down the screen")
	camera.zoom_at(camera.MAX_ZOOM, middle)
	_check(is_equal_approx(camera.position.y, Terrain.summit_line()), "zooms in close on a peak")
	camera.zoom_at(0.01, middle)
	_check(camera.view_rect().position.y > -camera.covered_below / camera.zoom.y - 1.0 or camera.view_rect().end.y >= Terrain.PICTURE_HEIGHT, "zoomed right out, the whole mountain shows")
	camera.zoom_at(2.0, middle)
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

	var slopes: SlopeView = main.get_node("Game").slopes
	slopes.button.pressed.emit()
	while not mountain.is_painted() or mountain.is_busy():
		await process_frame
	_check(slopes.on and not mountain.height_labels().is_empty(), "slope difficulty comes on")
	await _test_office(main.get_node("Game").hud)
	slopes.button.pressed.emit()
	_check(not slopes.on and not main.get_node("Game").world.labels.is_valid(), "and goes off again")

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
