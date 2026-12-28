class_name ParkView
extends Node
## The inside of a terrain park: a screen of its own where jumps, rails and pipes are set, with people riding them.

const LANE := 132.0                          ## art px across one lane
const ROW := 43.0
const WIDTH := 440.0
const TOP := 0.0                             ## the part that always shows, between the menu bars
const BOTTOM := 216.0
const TOP_ROW := 40.0                        ## where the first row starts
const BACK := Rect2i(-280, -130, 1000, 460)

var game: Game
var park := {}               ## the one you are in, or were last
var riders := ParkRiders.new()
var is_open := false
var moving := {}             ## the feature being moved

var _layer := CanvasLayer.new()
var _screen := Control.new()     ## takes every click, so the mountain behind doesn't
var _art := Node2D.new()
var _white := ColorRect.new()
var _button: Button              ## "Show park", over a park
var _over := {}                  ## the park it is over
var _busy := false
var _hover := -1                 ## the place under the pointer
var _from := []                  ## where the camera was, to go back to
var _snowy := true

func setup(g: Game) -> void:
	game = g
	_layer.layer = VillageView.LAYER
	add_child(_layer)
	ParkArt.load_all()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.clip_contents = true
	_screen.visible = false
	_screen.gui_input.connect(_on_input)
	_screen.mouse_exited.connect(func() -> void: _hover = -1)
	_layer.add_child(_screen)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.draw.connect(_draw)
	_screen.add_child(_art)
	_white.color = Color("eef4fd", 0.0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.visible = false
	_layer.add_child(_white)
	_button = game.hud.button("Show park", func() -> void: enter(_over))
	_button.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	_button.visible = false
	game.hud.root.add_child(_button)
	game.hud.root.move_child(_button, 0)     # Cards and bars stay on top.

## The middle of a lane.
static func centre(lane: int) -> float:
	return WIDTH / 2.0 + (lane - 1) * LANE

## The top left corner of a place.
static func corner(spot: int) -> Vector2:
	return Vector2(centre(spot % Balance.PARK_LANES) - LANE / 2.0, TOP_ROW + spot / Balance.PARK_LANES * ROW)

static func spot_at(p: Vector2) -> int:
	var lane := floori((p.x - WIDTH / 2.0) / LANE + 1.5)
	var row := floori((p.y - TOP_ROW) / ROW)
	return row * Balance.PARK_LANES + lane if lane >= 0 and lane < Balance.PARK_LANES and row >= 0 and row < Balance.PARK_ROWS else -1

# ---------------------------------------------------------------- going in and out

func enter(which: Dictionary) -> void:
	if _busy or is_open or not game.resort.runs.has(which) or game.back.turning or game.village.is_open or game.village.is_moving():
		return
	_busy = true
	park = which
	# Each of these draws the whole resort again, which would hold up the zoom.
	if game.tool != "" or game.hud.office.visible:
		game.pick_tool("")
	game.hud.close_card()
	var cam := _camera()
	_from = [cam.position, cam.zoom]
	_freeze(true)
	_white.visible = true
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(cam, "position", Terrain.to_picture(park.at), 0.9).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cam, "zoom", Vector2.ONE * 9.0, 1.0)
	t.tween_property(_white, "color:a", 1.0, 0.35).set_delay(0.65)
	await t.finished
	_show(true)
	riders.enter(game.resort, park)
	_art.set_meta("grow", 1.35)
	t = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_white, "color:a", 0.0, 0.5)
	t.tween_method(func(x: float) -> void: _art.set_meta("grow", x), 1.35, 1.0, 0.8)
	await t.finished
	_white.visible = false
	_busy = false
	if not game.resort.in_season() and park.features.any(func(f: Dictionary) -> bool: return Resort.has_melted(park, f.kind)):
		game.hud.say("Your ramps have melted. They come back, already paid for, once the park has %s of snow." % Balance.feet(park.needs))

func leave() -> void:
	if _busy or not is_open:
		return
	_busy = true
	_white.visible = true
	await create_tween().tween_property(_white, "color:a", 1.0, 0.25).finished
	_show(false)
	# The resort is drawn again here, while everything is still white.
	for i in 2:
		await get_tree().process_frame
	var cam := _camera()
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_white, "color:a", 0.0, 0.4)
	t.tween_property(cam, "position", _from[0], 0.8)
	t.tween_property(cam, "zoom", _from[1], 0.8)
	await t.finished
	_white.visible = false
	_freeze(false)
	_busy = false

func _show(on: bool) -> void:
	is_open = on
	game.pick_tool("")
	game.hud.close_card()
	game.hud.facts.visible = false
	game.hud.inside(on)
	_screen.visible = on
	game.world.visible = not on
	game._refresh_bar()

## Holds the mountain still while you are in here, as VillageView does. A park can be entered from any side.
func _freeze(on: bool) -> void:
	var how := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for n: Node in [_camera(), game.world, game.mountain, game.back_of_mountain, game.mountain_from_above]:
		n.process_mode = how

## True while the zoom plays, when the clock stands still too.
func is_moving() -> bool:
	return _busy

func _camera() -> MapCamera:
	return get_viewport().get_camera_2d() as MapCamera

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	_place_button()
	if not is_open:
		return
	if not game.resort.runs.has(park):
		leave()     # It was just removed.
		return
	if not game.is_busy() and game.pace() > 0:
		riders.step(minf(dt, 0.1) * sqrt(game.pace()))
	# The biggest whole or half step that fits between the bars, so the pixels stay square.
	var top := 62.0
	var room := _screen.size - Vector2(0, top + game.hud.bottom_bar.size.y)
	var k := maxf(0.5, floorf(minf(room.x / WIDTH, room.y / (BOTTOM - TOP)) * 2.0) / 2.0)
	var middle := Vector2(_screen.size.x / 2.0, top + room.y / 2.0)
	k *= _art.get_meta("grow", 1.0)
	_art.scale = Vector2(k, k)
	_art.position = (middle - Vector2(WIDTH / 2.0, (TOP + BOTTOM) / 2.0) * k).round()
	_art.queue_redraw()

## Floats a button over the park the pointer is at.
func _place_button() -> void:
	if is_open or _busy or game.village.is_open or game.village.is_moving() or game.tool != "" or game.hud.office.visible or game.back.turning or not game.resort:
		_button.visible = false
		return
	var pointer := get_viewport().get_mouse_position()
	if not (_button.visible and _button.get_global_rect().grow(14.0).has_point(pointer) and game.resort.runs.has(_over)):
		_over = {}
		for p in game.resort.parks():
			var pic := game.world.path_of(p)
			for i in pic.pic.size():
				if not pic.hid[i] and _on_screen(pic.pic[i]).distance_to(pointer) < 18.0 * game.world.zoom + 6.0:
					_over = p
	_button.visible = _over.size() > 0 and get_viewport().get_visible_rect().grow_individual(0, -60, 0, -game.hud.bottom_bar.size.y).has_point(pointer)
	if _button.visible:
		var above := _on_screen(game.world.path_of(_over).pic[0]).min(_on_screen(game.world.path_of(_over).pic[-1]))
		_button.position = Vector2(_on_screen(Terrain.to_picture(_over.at)).x - _button.size.x / 2.0, maxf(66.0, above.y - _button.size.y - 4.0)).round()

func _on_screen(picture: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * picture

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var c := _art
	_snowy = game.world.is_white(park.at) or park.depth >= park.needs
	c.draw_texture(ParkArt.backdrop if _snowy else ParkArt.summer_backdrop, BACK.position)
	_draw_edges(c)
	var choosing: String = moving.kind if moving else game.tool if Balance.FEATURES.has(game.tool) else ""
	var picked: Dictionary = game.world.picked.get("item", {})
	var there := game.resort.features_in(park)
	var under := game.resort.feature_on(park, _hover)
	var used := {}
	for f: Dictionary in there:
		for s: int in Resort.feature_spots(f.kind, f.spot):
			used[s] = true
	for spot in Balance.PARK_LANES * Balance.PARK_ROWS:
		if not used.has(spot) and (_snowy or choosing or spot == _hover):
			_outline(c, spot, 1, Color(Look.GOLD, 0.9) if choosing else Color("8fabd4" if _snowy else "5d8c43", 0.7), 0.16 if choosing else 0.0)
	there.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.spot < b.spot)
	for f: Dictionary in there:
		if f == picked:
			_outline(c, f.spot, Balance.FEATURES[f.kind].rows, Look.GOLD, 0.3)
		var made: bool = park.features.has(f)
		if not Resort.has_melted(park, f.kind):
			_draw_feature(c, f.kind, f.spot, Color(1, 1, 1, 0.45) if f == moving or not made else Color.WHITE)
		elif choosing or f == picked or f == under:
			# Shows what will stand here in winter.
			_draw_feature(c, f.kind, f.spot, Color(1, 1, 1, 0.4))
		if not made:
			var mid := corner(f.spot) + Vector2(LANE, ROW * Balance.FEATURES[f.kind].rows) / 2.0
			c.draw_texture(Sprites.works, (mid - Vector2(6, 8)).round())
		elif f.kind == "bigair" and riders.target() > 0:
			_draw_crowd(c, f)
	if choosing and _hover >= 0:
		var why := game.resort.can_place(park, choosing, _hover, moving)
		var rows: int = mini(Balance.FEATURES[choosing].rows, Balance.PARK_ROWS - _hover / Balance.PARK_LANES)
		_outline(c, _hover, rows, Look.BAD if why else Look.GOLD, 0.35)
		if not why:
			_draw_feature(c, choosing, _hover, Color(1, 1, 1, 0.65))
	var order := riders.all.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.y < b.y)
	for p: Dictionary in order:
		_draw_rider(c, p)
	_draw_arch(c)
	if _hover >= 0 and choosing == "":
		_draw_name(c)

func _outline(c: Node2D, spot: int, rows: int, col: Color, fill: float) -> void:
	var r := Rect2(corner(spot) + Vector2(5, 2), Vector2(LANE - 10.0, ROW * rows - 4.0))
	if fill > 0.0:
		c.draw_rect(r, Color(col, fill))
	for i in range(0, int(r.size.x), 6):
		c.draw_rect(Rect2(r.position.x + i, r.position.y, 3, 1), col)
		c.draw_rect(Rect2(r.position.x + i, r.end.y - 1.0, 3, 1), col)
	for i in range(0, int(r.size.y), 6):
		c.draw_rect(Rect2(r.position.x, r.position.y + i, 1, 3), col)
		c.draw_rect(Rect2(r.end.x - 1.0, r.position.y + i, 1, 3), col)

func _draw_feature(c: Node2D, kind: String, spot: int, tint: Color) -> void:
	c.draw_texture(Sprites.dressed(ParkArt.features[kind], _snowy), corner(spot) - Vector2(0, ParkArt.HEAD), tint)

## Fences down both sides, and more around the park the better it is. The crew packs it all away for summer.
func _draw_edges(c: Node2D) -> void:
	if not _snowy:
		return
	for y in range(36, 330, 18):
		for x: float in [15.0, 424.0]:
			c.draw_line(Vector2(x + 1.0, y + 3.0), Vector2(x + 1.0, y + 21.0), Color("ff7a2f", 0.45), 1.0)
			c.draw_texture(ParkArt.fence, Vector2(x, y - 10.0))
	if park.level >= 1:
		c.draw_texture(ParkArt.hut, Vector2(-20, 44))
	if park.level >= 2:
		for x: float in [-9.0, 432.0]:
			c.draw_texture(ParkArt.lights, Vector2(x, 78))
	if park.level >= 3 and riders.target() > 0:
		c.draw_texture(ParkArt.judges, Vector2(429, 142))
	if park.level >= 4:
		for x: float in [-9.0, 432.0]:
			c.draw_texture(ParkArt.lights, Vector2(x, 172))

## The start gate with the park's name.
func _draw_arch(c: Node2D) -> void:
	for x: float in [142.0, 295.0]:
		c.draw_rect(Rect2(x, 8, 4, 28), Sprites.INK)
	c.draw_rect(Rect2(138, 4, 165, 14), Sprites.INK)
	c.draw_rect(Rect2(139, 5, 163, 12), Color("ff8a1f"))
	_text(c, Vector2(WIDTH / 2.0, 11), park.name, Color.WHITE)

## People watching the big jump from both sides of its landing.
func _draw_crowd(c: Node2D, f: Dictionary) -> void:
	var middle := centre(f.spot % Balance.PARK_LANES)
	var y := corner(f.spot).y
	for side: float in [-1.0, 1.0]:
		for k in 8:
			var hop := maxf(0.0, sin(riders.clock * 5.0 + k * 1.9 + side)) * 1.5
			var at := Vector2(middle + side * (50.0 + (k % 2) * 7.0) - 3.0, y + 84.0 + k * 4.5 - hop)
			c.draw_texture(VillageArt.walkers[(k * 5 + int(side + 1.0)) % 6 * 2], at.round())
		c.draw_rect(Rect2(middle + side * 45.0, y + 90.0, 1, 36), Color("c8322a"))

func _draw_rider(c: Node2D, p: Dictionary) -> void:
	var pose := riders.pose(p)
	var at: Vector2 = pose.at
	c.draw_rect(Rect2((at - Vector2(3, 0)).round(), Vector2(7, 1)), Color("6d8bbd" if _snowy else "487237", 0.8))
	var t: Texture2D = Sprites.boarders[p.look * 2 + int(p.turn < 0.0)] if p.board else Sprites.skiers[p.look]
	var turn: float = 0.25 if p.down > 0.0 else pose.turn
	var feet := (at - Vector2(0, pose.up)).round()
	c.draw_set_transform(feet - Vector2(0, 4), turn * TAU, Vector2.ONE)
	c.draw_texture(t, Vector2(-4 if p.board else -3, -4))
	c.draw_set_transform(Vector2.ZERO)
	if pose.grind or p.down > 1.0:
		# Sparks off a rail, or snow kicked up by a fall.
		for k in 3:
			var s := fposmod(riders.clock * 4.0 + k * 0.37, 1.0)
			c.draw_rect(Rect2((feet + Vector2(-4.0 + k * 3.0, -s * 5.0)).round(), Vector2.ONE), Color(Look.GOLD if pose.grind else Color.WHITE, 1.0 - s))

func _draw_name(c: Node2D) -> void:
	var f := game.resort.feature_on(park, _hover)
	var text := "Empty spot"
	var at := corner(_hover) + Vector2(LANE / 2.0, ROW - 5.0)
	if f:
		text = f.name
		at = corner(f.spot) + Vector2(LANE / 2.0, ROW * Balance.FEATURES[f.kind].rows - 5.0)
		for p in game.resort.projects:
			if p.item == f:
				text += ", %d days left" % p.days_left if p.started else ", starts tomorrow"
		if park.features.has(f) and Resort.has_melted(park, f.kind):
			text += ", back when there is snow"
	_text(c, at, text, Color.WHITE, true)

## Text at its normal size on screen, whatever the art is scaled to.
func _text(c: Node2D, at: Vector2, text: String, col: Color, boxed := false) -> void:
	var wide := Look.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	c.draw_set_transform(at, 0.0, Vector2.ONE / c.scale.x)
	if boxed:
		c.draw_rect(Rect2(-wide / 2.0 - 10, -17, wide + 20, 30), Sprites.INK)
		c.draw_rect(Rect2(-wide / 2.0 - 8, -15, wide + 16, 26), col)
	else:
		c.draw_string_outline(Look.font, Vector2(-wide / 2.0, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Sprites.INK)
	c.draw_string(Look.font, Vector2(-wide / 2.0, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Sprites.INK if boxed else col)
	c.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------- taps

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hover = spot_at(_spot(e.position))
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not _busy:
		tap(_spot(e.position))

func _spot(p: Vector2) -> Vector2:
	return (p - _art.position) / _art.scale.x

func tap(p: Vector2) -> void:
	if game.hud.build.visible:
		game.hud.build.close()
		return
	var spot := spot_at(p)
	if spot < 0:
		game.hud.close_card()
		return
	if moving:
		var f := moving
		var why := game.resort.move_feature(f, spot)
		if why:
			game.hud.say(why)
			return
		moving = {}
		game._refresh_bar()
		game.show_item(f)
		return
	if Balance.FEATURES.has(game.tool):
		_show_plan(game.resort.plan_feature(park, game.tool, spot))
		return
	var here := game.resort.feature_on(park, spot)
	if here:
		game.show_item(here)
	else:
		game.hud.close_card()
		game.hud.say("An empty spot. Press Build, pick a feature, then tap here.")

func next_step() -> String:
	if moving:
		return "Tap the spot to move it to."
	if Balance.FEATURES.has(game.tool):
		var rows: int = Balance.FEATURES[game.tool].rows
		return "Tap an empty spot to build here." if rows == 1 else "Tap the top spot. It needs %d in a line downhill." % rows
	if game.resort.features_in(park).is_empty():
		return "Your park is empty. Press Build, pick a feature, then tap a spot."
	return "" if game.resort.net.open_runs.has(park) or not game.resort.in_season() else "Closed today: %s" % game.resort.net.problems.get(park.id, "the resort is closed")

# ---------------------------------------------------------------- cards

func show_facts(kind: String) -> void:
	var spec: Dictionary = Balance.FEATURES[kind]
	var rows := [["Price", "%s coins" % Resort.coins(spec.cost)], ["Running cost", "%s a day" % Resort.coins(spec.daily)], ["Takes", "%d days to build" % spec.days]]
	if spec.rows > 1:
		rows.append(["Room", "%d spots in a line" % spec.rows])
	rows.append(["Adds to rating", "+%d" % roundi(_adds(kind))])
	rows.append(spec.about)
	if park.level < spec.level:
		rows.append("Unlocks at: %s. Click the park on the mountain to upgrade it." % Balance.PARK_LEVELS[spec.level].name.to_lower())
	game.hud.show_facts(kind, spec.name, rows)

## Points one more of a kind would add to this park's rating.
func _adds(kind: String) -> float:
	return Resort.park_rating({"features": park.features + [{"kind": kind}]}) - Resort.park_rating(park)

func _show_plan(plan: Dictionary) -> void:
	if not plan.has("item"):
		game.hud.say(plan.why)
		return
	game.plan = plan
	var spec: Dictionary = Balance.FEATURES[plan.item.kind]
	var rows := [spec.about, ["Park rating", "%d, now %d" % [roundi(Resort.park_rating(park) + _adds(plan.item.kind)), roundi(Resort.park_rating(park))]], ["Running cost", "%s a day" % Resort.coins(spec.daily)],
		["Cost", "%s coins" % Resort.coins(plan.cost), Look.INK if plan.ok else Look.BAD], ["Work takes", "%d days, starting tomorrow" % plan.days], "The park stays open during the work."]
	if park.features.any(func(f: Dictionary) -> bool: return f.kind == plan.item.kind):
		rows.append("You have one of these already, so another adds less. Riders like a mix.")
	if Resort.has_melted(park, plan.item.kind):
		rows.append("It is made of snow, so you will see it once the park has %s." % Balance.feet(park.needs))
	if not plan.ok:
		rows.append(plan.why)
	game._refresh_card = Callable()
	game.hud.show_card(spec.name, rows, [["Build", game._build, not plan.ok]])

func show_feature(f: Dictionary) -> void:
	var spec: Dictionary = Balance.FEATURES[f.kind]
	var without := Resort.park_rating({"features": park.features.filter(func(x: Dictionary) -> bool: return x != f)})
	var rows := [spec.about, ["Adds to rating", "+%d" % roundi(Resort.park_rating(park) - without)], ["Park rating", "%d out of 100" % roundi(Resort.park_rating(park))],
		["Running cost", "%s a day" % Resort.coins(spec.daily)]]
	if Resort.has_melted(park, f.kind):
		rows.append("Melted for now. It comes back, already paid for, once the park has %s of snow." % Balance.feet(park.needs))
	game.hud.show_card(f.name, rows, [["Move", func() -> void:
		game.hud.close_card()
		moving = f
		game._refresh_bar()], ["Remove", game.ask_remove.bind(f)]])
	game._refresh_card = game.show_item.bind(f)
