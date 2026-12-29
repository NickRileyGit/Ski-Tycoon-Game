extends SceneTree
## Films the clips in the tutorial by playing the real game with a pretend pointer.
## Run it again whenever a menu in a clip has changed. It needs ffmpeg and a screen (on a server, use xvfb-run):
##
##     godot --path . --resolution 1280x800 --fixed-fps 30 --script res://tests/record_tutorial.gd
##
## To film only some clips, name them after two dashes: ... record_tutorial.gd -- run land
## Add "stills" to save a picture every second in that same cache folder instead of a video.

const FPS := 30
const OUT := "res://tutorial/%s.ogv"
const QUALITY := {"move": 3}        ## for ffmpeg, 4 when not listed. Scrolling over a whole forest makes a huge file
const START := Vector2i(4, 3)       ## the plot the first clips are about

var work := OS.get_cache_dir().path_join("ski_tutorial/%d" % OS.get_process_id())   ## its own, so several can film at once
var stills := false
var game: Game
var hud: GameHud
var at := Vector2(640, 420)         ## the pretend pointer
var held := false
var frame := Vector2(0, 130)        ## the corner of the part of the screen that is filmed
var _filming := false
var _shots := 0
var _raw: FileAccess
var _pointer := Node2D.new()
var _rings: Array[Array] = []       ## clicks that still show: [spot, age]

func _init() -> void:
	_film.call_deferred()

func _film() -> void:
	DirAccess.make_dir_recursive_absolute(work)
	SaveSlots.folder = work
	var clips := {"move": _move, "land": _land, "lift": _lift, "run": _run, "buildings": _buildings, "difficulty": _difficulty, "behind": _behind,
		"time": _time, "bar": _bar, "click": _click, "village": _village, "park": _park, "office": _office, "crews": _crews, "storm": _storm, "goals": _goals}
	var wanted := Array(OS.get_cmdline_user_args())
	stills = wanted.has("stills")
	wanted.erase("stills")
	var top := CanvasLayer.new()
	top.layer = 100
	root.add_child(top)
	top.add_child(_pointer)
	_pointer.draw.connect(_draw_pointer)
	# Only the frames that are filmed get drawn. Everything else runs without waiting for the picture.
	RenderingServer.render_loop_enabled = false
	for name_: String in clips:
		if wanted.is_empty() or wanted.has(name_):
			await _clip(name_, clips[name_])
	quit()

func _clip(name_: String, act: Callable) -> void:
	_shots = 0
	_rings.clear()
	at = Vector2(640, 420)
	frame = Vector2(136, 120)
	_raw = null if stills else FileAccess.open(work.path_join("raw"), FileAccess.WRITE)
	set_meta("clip", name_)
	await act.call()
	_filming = false
	print("%s: %.1f seconds" % [name_, _shots / float(FPS)])
	if _raw:
		_raw.close()
		var out := []
		var size := Tutorial.CLIP
		if OS.execute("ffmpeg", ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % [size.x, size.y], "-r", str(FPS), "-i", work.path_join("raw"),
				"-c:v", "libtheora", "-q:v", str(QUALITY.get(name_, 4)), "-g", "300", "-pix_fmt", "yuv420p", ProjectSettings.globalize_path(OUT % name_)], out, true) != 0:
			printerr("ffmpeg: ", out)
		DirAccess.remove_absolute(work.path_join("raw"))
	game.get_parent().queue_free()
	await process_frame

# ---------------------------------------------------------------- the camera and the pretend pointer

func _shoot() -> void:
	# While the view turns, the screen is white for as long as painting takes. That isn't worth filming.
	if not _filming or game.back.turning and game.back._cloud.color.a >= 1.0:
		return
	_shots += 1
	if stills and _shots % FPS != 1:
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var img := root.get_texture().get_image().get_region(Rect2i(Vector2i(frame.min(root.get_visible_rect().size - Vector2(Tutorial.CLIP))), Tutorial.CLIP))
	img.convert(Image.FORMAT_RGB8)
	if stills:
		img.save_png(work.get_base_dir().path_join("%s_%02d.png" % [get_meta("clip"), _shots / FPS]))
	else:
		_raw.store_buffer(img.get_data())

## Opens the game on a resort and waits until the mountain is drawn.
func _open(r: Resort, look_at := Vector2.INF, zoom := 1.8) -> void:
	SaveSlots.set_current(1)
	SaveSlots.write(1, r.save())
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main.get_node("Game")
	hud = game.hud
	await process_frame
	game.speed = 0
	hud.tutorial.close()
	hud.close_card()
	if look_at != Vector2.INF:
		_camera().look_at_spot(Terrain.to_picture(look_at), zoom)
	await _painted()
	# People come out while nobody is looking, and the last pictures of the land get painted.
	game.speed = 1 if r.in_season() else 0
	await _wait(5.0)
	game.speed = 0
	hud.toast_box.visible = false
	_filming = true

func _painted() -> void:
	await process_frame
	await process_frame
	var side: MountainView = game.back_of_mountain if Terrain.from_behind else game.mountain_from_above if Terrain.from_above else game.mountain
	while not side.is_painted():
		OS.delay_msec(5)
		await process_frame

func _camera() -> MapCamera:
	return root.get_camera_2d() as MapCamera

func _wait(seconds: float) -> void:
	for i in roundi(seconds * FPS):
		await _tick()

func _tick() -> void:
	for r in _rings:
		r[1] += 1.0 / FPS
	_rings = _rings.filter(func(r: Array) -> bool: return r[1] < 0.35)
	_pointer.queue_redraw()
	await _shoot()
	await process_frame

func _put(to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = to
	e.global_position = to
	e.relative = to - at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	at = to
	Input.warp_mouse(to)
	Input.parse_input_event(e)

func _go(to: Vector2, seconds := 0.55) -> void:
	var from := at
	var n := maxi(1, roundi(seconds * FPS))
	for i in n:
		_put(from.lerp(to, smoothstep(0.0, 1.0, (i + 1.0) / n)))
		await _tick()

func _press(down: bool) -> void:
	held = down
	if down:
		_rings.append([at, 0.0])
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	await _tick()

func _tap(to: Vector2, seconds := 0.55, rest := 0.35) -> void:
	await _go(to, seconds)
	await _wait(0.12)
	await _press(true)
	await _wait(0.07)
	await _press(false)
	await _wait(rest)

func _tap_on(c: Control, seconds := 0.55, rest := 0.35) -> void:
	await _tap(c.get_global_rect().get_center(), seconds, rest)

## The button with this text, somewhere under a menu.
func _button(under: Node, text: String) -> Button:
	for b: Button in under.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text):
			return b
	printerr("No button: ", text)
	return Button.new()

## Presses at the first spot on the ground, follows the others and lets go.
func _draw_line(spots: PackedVector2Array, seconds: float) -> void:
	await _go(_on_screen(spots[0]), 0.5)
	await _wait(0.15)
	await _press(true)
	var n := roundi(seconds * FPS)
	for i in n:
		var k := smoothstep(0.0, 1.0, (i + 1.0) / n) * (spots.size() - 1)
		_put(_on_screen(spots[int(k)].lerp(spots[mini(int(k) + 1, spots.size() - 1)], k - int(k))))
		await _tick()
	await _wait(0.2)
	await _press(false)

func _on_screen(world: Vector2) -> Vector2:
	return root.get_canvas_transform() * Terrain.to_picture(world)

func _pan(to: Vector2, seconds := 0.6) -> void:
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(self, "frame", to, seconds)

## The office is taller on some pages, so its top moves.
func _show_office(seconds: float) -> void:
	_pan(Vector2(136, maxf(60.0, hud.office.global_position.y - 14.0)), 0.3)
	await _wait(seconds)

func _draw_pointer() -> void:
	for r in _rings:
		_pointer.draw_arc(r[0], 8.0 + r[1] * 70.0, 0, TAU, 32, Color(Look.GOLD, 1.0 - r[1] / 0.35), 5.0)
	var shape := PackedVector2Array([Vector2(0, 0), Vector2(0, 26), Vector2(6, 20), Vector2(11, 30), Vector2(16, 28), Vector2(11, 18), Vector2(19, 18)])
	for i in shape.size():
		shape[i] += at
	_pointer.draw_colored_polygon(shape, Look.GOLD if held else Color.WHITE)
	shape.append(shape[0])
	_pointer.draw_polyline(shape, Look.INK, 2.5)

# ---------------------------------------------------------------- the resorts in the clips

func _new_resort() -> Resort:
	Terrain.use(0)
	LandCover.cleared = {}
	var r := Resort.new(LandSource.new(), 7)
	r.settle("Switzerland")
	return r

## The first hill, finished up to a point: 1 is the land, 2 a rope tow, 3 a run.
func _first_hill(steps: int) -> Resort:
	var r := _new_resort()
	r.buy_plot(START)
	var tow := Autopilot.best_lift(r, START, "tow")
	set_meta("tow", [tow.item.bottom, tow.item.top])
	if steps > 1:
		r.build(tow)
	if steps > 2:
		r.build(Autopilot.draw_run(r, tow.item.top, tow.item.bottom, "gentle"))
	return r

## Eleven chairlifts and about sixty runs, on a day in January of the second year.
func _big_resort() -> Resort:
	var r := _new_resort()
	r.cash = 90_000_000
	Autopilot.open_first_hill(r, START, "double")
	for y: int in [3, 2, 1, 0]:
		for x: int in [4, 3, 5, 2, 6]:
			r.buy_plot(Vector2i(x, y))
	for x in range(700, 2200, 260):
		var base := Vector2(x, 1330)
		for hop in 2:
			var best := {}
			for dx: int in [-120, -60, 0, 60, 120]:
				for long: int in [420, 500, 580]:
					var plan := r.plan_lift("double", base, base + Vector2(dx, -long))
					if plan.ok and (best.is_empty() or plan.item.drop_ft > best.item.drop_ft):
						best = plan
			if best.is_empty():
				break
			r.build(best)
			var a: Vector2 = best.item.bottom
			var b: Vector2 = best.item.top
			for style: String in ["gentle", "steady", "steep"]:
				for side: float in [0.0, 90.0, -90.0]:
					var upper := Autopilot.draw_run(r, b, b.lerp(a, 0.5) + Vector2(side, 0), style)
					if not upper.ok:
						continue
					var lower := Autopilot.draw_run(r, upper.item.path[-1], a, style)
					if lower.ok:
						r.build(upper)
						r.build(lower)
						break
			base = b + Vector2(10, -14)
	for x: int in [900, 1100, 1500, 1900]:
		Autopilot.place(r, "parking", Vector2(x, 1380))
	for l in r.all_of("lift"):
		if l.bottom.y > 1200:
			Autopilot.place(r, "chalet", l.bottom)
	r.tokens = 100_000
	_finish(r)
	for lot in 7:
		r.build(r.plan_shop(["rental", "help", "coffee", "school", "gift", "hotel", "housing"][lot], [0, 1, 2, 3, 4, 7, 10][lot]))
	for b in r.buildings:
		for i in 2 if b == r.buildings[0] or b.kind == "parking" else 1:
			r.upgrade(b)
			_finish(r)
	_finish(r)
	return r

## Where a building fits near a spot.
func _room_for(r: Resort, kind: String, near: Vector2) -> Vector2:
	for ring in range(3, 12):
		for k in 16:
			var p := near + Vector2.from_angle(k * TAU / 16.0) * ring * 8.0
			var plan := r.plan_building(kind, p)
			if plan.ok and plan.closes.is_empty():
				return p
	return near

func _finish(r: Resort) -> void:
	while r.projects:
		r.rush(r.projects[0])

func _until(r: Resort, day_of_year: int) -> void:
	r.next_day()
	while r.day_of_year() != day_of_year:
		Autopilot.run_days(r, 1)

# ---------------------------------------------------------------- the clips

## Looking around: drag, zoom in on the skiers, and see it all again.
func _move() -> void:
	var r := _big_resort()
	_until(r, 225)
	await _open(r, Vector2(1750, 1000), 0.62)
	frame = Vector2(320, 130)
	game.speed = 1
	await _go(Vector2(560, 480), 0.4)
	await _press(true)
	await _go(Vector2(900, 360), 1.2)
	await _press(false)
	await _go((_on_screen(r.lifts[0].bottom) - Vector2(30, 30)).min(Vector2(900, 620)), 0.6)
	for i in 36:
		_camera().zoom_at(_camera().zoom.x * 1.036, at)
		await _tick()
	await _wait(1.6)
	await _tap_on(game.get_parent().get_node("%WholeMountain"), 0.6, 1.2)

func _land() -> void:
	await _open(_new_resort())
	frame = Vector2(272, 200)
	var spot := func(plot: Vector2i) -> Vector2: return _on_screen(Vector2(Land.rect(plot).get_center()) * 8.0)
	await _go(spot.call(START + Vector2i(-1, 0)), 0.6)
	await _wait(0.4)
	await _go(spot.call(START + Vector2i(1, 0)), 0.6)
	await _wait(0.4)
	await _tap(spot.call(START), 0.5, 1.6)
	await _tap_on(_button(hud.card, "Buy"), 0.6, 1.8)

func _lift() -> void:
	var r := _first_hill(1)
	var ends: Array = get_meta("tow")
	await _open(r, ends[0].lerp(ends[1], 0.5), 2.0)
	frame = Vector2(0, 260)
	await _tap_on(hud.build_button, 0.6, 0.4)
	await _tap_on(hud.build.tiles.tow, 0.6, 0.3)
	_pan(Vector2(160, 160))
	await _draw_line(PackedVector2Array(ends), 1.8)
	_pan(Vector2(320, 130))
	await _wait(0.9)
	await _tap_on(_button(hud.card, "Build"), 0.6, 1.6)

func _run() -> void:
	var r := _first_hill(2)
	var ends: Array = get_meta("tow")
	var path: PackedVector2Array = Autopilot.draw_run(r, ends[1], ends[0], "gentle").item.path
	await _open(r, ends[0].lerp(ends[1], 0.5), 2.0)
	frame = Vector2(0, 260)
	await _tap_on(hud.build_button, 0.5, 0.35)
	await _tap_on(hud.build.tiles.run, 0.5, 0.25)
	_pan(Vector2(136, 120))
	await _draw_line(path, 3.4)
	_pan(Vector2(320, 130))
	await _wait(1.0)
	await _tap_on(_button(hud.card, "Build"), 0.6, 1.4)

func _buildings() -> void:
	var r := _first_hill(3)
	var ends: Array = get_meta("tow")
	var chalet := _room_for(r, "chalet", ends[0])
	await _open(r, ends[0], 2.0)
	frame = Vector2(0, 260)
	for kind: String in ["chalet", "parking"]:
		await _tap_on(hud.build_button, 0.5, 0.25)
		if kind == "parking":
			await _go(hud.build.tiles.hut.get_global_rect().get_center(), 0.4)
			await _wait(0.6)
		await _tap_on(hud.build.tiles[kind], 0.45, 0.1)
		_pan(Vector2(320, 200))
		var spot := chalet if kind == "chalet" else _room_for(game.resort, "parking", ends[0])
		await _tap(_on_screen(spot), 0.6, 0.5)
		await _tap_on(_button(hud.card, "Build"), 0.5, 0.5)
		if kind == "chalet":
			_pan(Vector2(0, 260))
	await _wait(0.7)

func _difficulty() -> void:
	var r := _big_resort()
	_until(r, 225)
	await _open(r, Vector2(1450, 900), 0.75)
	frame = Vector2(320, 260)
	await _tap_on(hud.ratings, 0.5, 2.0)
	await _tap_on(hud.ratings, 0.1, 0.2)
	await _go(hud.slopes.get_global_rect().get_center(), 0.3)
	await _press(true)
	await _press(false)
	_filming = false
	await _painted()
	_filming = true
	_pan(Vector2(0, 60), 0.7)
	await _go(Vector2(700, 300), 0.9)
	await _go(Vector2(560, 420), 1.2)
	await _wait(1.0)

func _behind() -> void:
	var r := _big_resort()
	_until(r, 225)
	await _open(r, Vector2(1450, 600), 0.7)
	frame = Vector2(272, 62)
	await _tap_on(game.back._up, 0.7, 0.3)
	while game.back.turning:
		await _tick()
	await _wait(1.8)
	await _tap_on(game.back._back, 0.5, 0.3)
	while game.back.turning:
		await _tick()
	var near := Vector2(700, 330)
	var top := Vector2.INF
	for p: Vector2 in game.back._ridge_tops():
		if top == Vector2.INF or _on_screen(p).distance_to(near) < _on_screen(top).distance_to(near):
			top = p
	await _go(_on_screen(top), 0.6)
	await _wait(0.3)
	await _tap_on(game.back._buttons.filter(func(b: Button) -> bool: return b.visible)[0], 0.4, 0.3)
	while game.back.turning:
		await _tick()
	await _wait(2.0)

func _time() -> void:
	var r := _new_resort()
	Autopilot.open_first_hill(r, START)
	_until(r, 104)
	r.winter_goals.pick(0)
	await _open(r, r.lifts[0].bottom.lerp(r.lifts[0].top, 0.4), 2.2)
	frame = Vector2(0, 0)
	await _tap_on(hud.skip, 0.6, 0.1)
	while game.skipping:
		await _tick()
	_pan(Vector2(320, 0))
	await _wait(1.2)
	await _tap_on(hud.speeds[4], 0.5, 1.6)
	await _tap_on(hud.speeds[0], 0.4, 0.8)

func _bar() -> void:
	var r := _big_resort()
	_until(r, 225)
	r.cash = 1_250_000
	await _open(r, Vector2(1400, 1100), 0.9)
	frame = Vector2(272, 0)
	await _tap_on(hud.sky, 0.5, 1.4)
	await _tap_on(hud.snow, 0.5, 1.6)
	await _tap_on(hud.fame, 0.5, 2.0)

func _click() -> void:
	var r := _big_resort()
	_until(r, 225)
	r.cash = 1_250_000
	r.tokens = 60
	var lift: Dictionary = r.lifts[0]
	await _open(r, lift.bottom.lerp(lift.top, 0.6), 1.5)
	frame = Vector2(320, 130)
	game.speed = 1
	await _tap(_on_screen(lift.top) + Vector2(0, -8), 0.6, 1.0)
	await _tap_on(_button(hud.card, "Fast"), 0.6, 0.8)
	await _tap_on(_button(hud.card, "Upgrade"), 0.6, 1.0)
	await _tap_on(_button(hud.card, "Upgrade"), 0.4, 1.1)
	await _tap_on(_button(hud.card, "Finish now"), 0.5, 1.4)

func _village() -> void:
	var r := _big_resort()
	_until(r, 225)
	r.cash = 1_250_000
	await _open(r, Vector2(1300, 1200), 1.2)
	frame = Vector2(0, 260)
	game.speed = 1
	await _tap_on(hud.village, 0.6, 0.1)
	_pan(Vector2(136, 120))
	while game.village.is_moving():
		await _tick()
	await _wait(1.3)
	_pan(Vector2(0, 260))
	await _tap_on(hud.build_button, 0.5, 0.4)
	await _tap_on(hud.build.tiles.pools, 0.5, 0.2)
	_pan(Vector2(320, 130))
	var free := range(Balance.LOTS).filter(func(i: int) -> bool: return game.resort.shop_on(i).is_empty())
	var art: Node2D = game.village._art
	await _tap(art.position + (VillageView.base(free[0]) - Vector2(0, 16)) * art.scale, 0.6, 0.9)
	await _tap_on(_button(hud.card, "Build"), 0.5, 1.2)

func _park() -> void:
	var r := _big_resort()
	_add_park(r)
	_until(r, 225)
	r.cash = 1_250_000
	var park: Dictionary = r.parks()[0]
	await _open(r, park.at, 2.0)
	frame = Vector2(136, 120)
	game.speed = 1
	await _go(_on_screen(park.at), 0.5)
	await _wait(0.3)
	await _tap_on(game.park._button, 0.3, 0.1)
	while game.park.is_moving():
		await _tick()
	await _wait(1.6)
	_pan(Vector2(0, 260))
	await _tap_on(hud.build_button, 0.5, 0.4)
	await _tap_on(hud.build.tiles["stairs"], 0.5, 0.2)
	_pan(Vector2(320, 130))
	var free := range(Balance.PARK_LANES * Balance.PARK_ROWS).filter(func(i: int) -> bool: return game.resort.can_place(game.park.park, "stairs", i) == "")
	var art: Node2D = game.park._art
	await _tap(art.position + (ParkView.corner(free[0]) + Vector2(ParkView.LANE, ParkView.ROW) / 2.0) * art.scale, 0.6, 0.8)
	await _tap_on(_button(hud.card, "Build"), 0.5, 1.2)

func _add_park(r: Resort) -> void:
	for l in r.lifts:
		for k: float in [0.2, 0.35, 0.5]:
			for dx in range(-160, 161, 20):
				var plan := r.plan_park(l.top.lerp(l.bottom, k) + Vector2(dx, 0))
				if not plan.ok:
					continue
				var up := Autopilot.draw_run(r, l.top, plan.item.path[0], "steady")
				var down := Autopilot.draw_run(r, plan.item.path[-1], l.bottom, "steady")
				if not (up.ok and down.ok):
					continue
				for p: Dictionary in [plan, up, down]:
					r.build(p)
				_finish(r)
				var park := r.parks()[0]
				for i in 2:
					r.upgrade(park)
					_finish(r)
				for i in 6:
					for kind: String in Balance.FEATURES.keys().slice(i % 5) + Balance.FEATURES.keys():
						if r.can_place(park, kind, i * 2) == "":
							r.build(r.plan_feature(park, kind, i * 2))
							break
				_finish(r)
				return
	printerr("No room for a park")

func _office() -> void:
	var r := _big_resort()
	_until(r, 225)
	r.cash = 1_250_000
	await _open(r, Vector2(1400, 1100), 0.8)
	frame = Vector2(320, 260)
	await _tap_on(hud.office_button, 0.5, 0.1)
	_pan(Vector2(136, 120))
	await _wait(1.6)
	for tab: String in ["Skiers", "Money", "Tickets"]:
		await _tap_on(hud.office._tabs[tab], 0.45, 0.1)
		await _show_office(1.1)
	await _tap_on(_button(hud.office, "+1"), 0.5, 0.2)
	await _tap_on(_button(hud.office, "+1"), 0.05, 0.9)

func _crews() -> void:
	var r := _big_resort()
	_until(r, 225)
	_until(r, 60)
	r.cash = 1_250_000
	await _open(r, Vector2(1400, 1100), 0.8)
	frame = Vector2(136, 120)
	_filming = false
	hud.office.open("Overview")
	await _wait(0.2)
	_filming = true
	await _tap_on(hud.office._tabs.Crews, 0.5, 0.1)
	await _show_office(1.3)
	await _tap_on(hud.office._body.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "+")[-1], 0.6, 1.3)
	await _tap_on(hud.office._tabs.Lifts, 0.6, 0.1)
	await _show_office(1.1)
	await _tap_on(hud.office._body.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("To ") and not b.disabled)[0], 0.6, 1.4)

func _storm() -> void:
	var r := _big_resort()
	_until(r, 225)
	r.avalanches.gentle_until = 0
	await _open(r, Vector2(1400, 700), 0.8)
	frame = Vector2(136, 120)
	var a := game.resort.avalanches
	for run in game.resort.runs:
		a.loose[run.id] = 20.0
	for d in game.resort.weather.days:
		d.merge({"snow": 0.0, "rain": 0.0, "wind": 8, "temp": 20}, true)
	game.resort.weather.days[1].snow = 9.0
	game.resort.next_day()
	await _wait(1.6)
	var risky := a.at_risk()
	await _tap_on(hud.storm._rows[risky[2].id].open, 0.6, 1.2)
	await _tap_on(_button(hud.storm, "Patrol's advice"), 0.5, 1.0)
	await _tap_on(_button(hud.storm, "Open for the day"), 0.5, 1.0)

func _goals() -> void:
	var r := _big_resort()
	_until(r, 225)
	_until(r, 95)
	await _open(r, Vector2(1400, 1100), 0.8)
	frame = Vector2(136, 120)
	_filming = false
	hud.office.open("Overview")
	await _wait(0.2)
	_filming = true
	await _tap_on(hud.office._tabs.Goals, 0.5, 0.1)
	await _show_office(1.2)
	await _tap_on(_button(hud.office, "Pick this one"), 0.5, 0.9)
	await _tap_on(hud.office._tabs.Events, 0.5, 0.1)
	await _show_office(1.4)
	await _tap_on(_button(hud.office, "4."), 0.5, 0.1)
	await _show_office(1.6)
