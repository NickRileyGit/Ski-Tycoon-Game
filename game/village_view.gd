class_name VillageView
extends Node
## The village beside your chalet: a screen of its own where shops are built, with people walking about.
## A resort has one village, however many chalets it has.

const WIDTH := 440.0                         ## art px, from the first lot to the last
const TOP := 22.0                            ## the part that always shows, between the menu bars
const BOTTOM := 216.0
const BACK := Rect2i(-280, -130, 1000, 460)  ## the backdrop, which is wider for wide screens
const STREETS := [104.0, 196.0]              ## where people walk, one in front of each row of lots
const CROSSINGS := [-6.0, 200.0, 242.0, 446.0]   ## ways between the streets
const ROWS := [94.0, 186.0]                  ## the ground line of each row
const LOT := 62.0
const LAYER := 4

var game: Game
var people := Villagers.new()
var is_open := false
var moving := {}             ## the shop being moved to another lot

var _layer := CanvasLayer.new()
var _screen := Control.new()     ## takes every click, so the mountain behind doesn't
var _art := Node2D.new()
var _white := ColorRect.new()
var _button: Button              ## "Show Village", over a chalet
var _over := {}                  ## the chalet it is over
var _busy := false
var _hover := -1                 ## the lot under the pointer
var _hover_sign := ""            ## or the event whose sign it is
var _from := []                  ## where the camera was, to go back to
var _lights := VillageArt.lights()
var _snowy := true               ## snow lies on the village

func setup(g: Game) -> void:
	game = g
	_layer.layer = LAYER     # Over the mountain, under the menus.
	add_child(_layer)
	VillageArt.load_all()
	EventDressing.load_all()
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.clip_contents = true
	_screen.visible = false
	_screen.gui_input.connect(_on_input)
	_screen.mouse_exited.connect(func() -> void:
		_hover = -1
		_hover_sign = "")
	_layer.add_child(_screen)
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.draw.connect(_draw)
	_screen.add_child(_art)
	_white.color = Color("eef4fd", 0.0)
	_white.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white.visible = false
	_layer.add_child(_white)
	_button = game.hud.button("Show Village", func() -> void: enter(_over))
	_button.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	_button.visible = false
	game.hud.root.add_child(_button)
	game.hud.root.move_child(_button, 0)     # Cards and bars stay on top.

## Where a lot's building stands: the middle of its front wall. -1 is the chalet.
static func base(lot: int) -> Vector2:
	if lot < 0:
		return Vector2(WIDTH / 2.0, ROWS[0])
	var col := lot % 6
	return Vector2(col * LOT + LOT / 2.0 + (WIDTH - LOT * 6.0 if col > 2 else 0.0), ROWS[lot / 6])

static func door(lot: int) -> Vector2:
	return base(lot) + Vector2(0, 1)

static func lot_at(p: Vector2) -> int:
	for i in Balance.LOTS:
		var b := base(i)
		if absf(p.x - b.x) <= LOT / 2.0 and p.y > b.y - 48.0 and p.y < b.y + 8.0:
			return i
	return -1

## The biggest finished chalet, which is the one the village belongs to.
func main_chalet() -> Dictionary:
	var out := {}
	for b in game.resort.buildings:
		if b.kind == "chalet" and (out.is_empty() or b.level > out.level):
			out = b
	return out

# ---------------------------------------------------------------- going in and out

func toggle() -> void:
	if is_open:
		leave()
	else:
		enter(main_chalet())

func enter(chalet: Dictionary) -> void:
	if _busy or is_open or chalet.is_empty() or game.back.turning or game.park.is_moving():
		return
	_busy = true
	# Each of these draws the whole resort again, which would hold up the zoom.
	if game.tool != "" or game.hud.office.visible:
		game.pick_tool("")
	game.hud.close_card()
	if Terrain.from_behind or Terrain.from_above:
		await game.back.turn(Vector2.INF)
	var cam := _camera()
	_from = [cam.position, cam.zoom]
	_freeze(true)
	_white.visible = true
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_property(cam, "position", Terrain.to_picture(chalet.at) - Vector2(0, 14), 0.9).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cam, "zoom", Vector2.ONE * 9.0, 1.0)
	t.tween_property(_white, "color:a", 1.0, 0.35).set_delay(0.65)
	await t.finished
	_show(true)
	people.resort = game.resort
	people.clear()     # Whoever was here last time may have come in another season.
	people.fill()
	_art.set_meta("grow", 1.35)
	t = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_white, "color:a", 0.0, 0.5)
	t.tween_method(func(x: float) -> void: _art.set_meta("grow", x), 1.35, 1.0, 0.8)
	await t.finished
	_white.visible = false
	_busy = false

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

## Holds the mountain still from the moment the zoom starts until you are back. The picture that is
## already there only gets bigger, which any computer can do smoothly, and nothing needs painting again after.
func _freeze(on: bool) -> void:
	var how := Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	for n: Node in [_camera(), game.world, game.mountain]:
		n.process_mode = how
	if on:
		game.mountain.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		game.mountain._show_snow()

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
	if not game.is_busy() and game.pace() > 0:
		people.step(minf(dt, 0.1) * sqrt(game.pace()))
	# The biggest whole or half step that fits between the bars, so the pixels stay square.
	var top := 62.0
	var room := _screen.size - Vector2(0, top + game.hud.bottom_bar.size.y)
	var k := maxf(0.5, floorf(minf(room.x / WIDTH, room.y / (BOTTOM - TOP)) * 2.0) / 2.0)
	var middle := Vector2(_screen.size.x / 2.0, top + room.y / 2.0)
	k *= _art.get_meta("grow", 1.0)
	_art.scale = Vector2(k, k)
	_art.position = (middle - Vector2(WIDTH / 2.0, (TOP + BOTTOM) / 2.0) * k).round()
	_art.queue_redraw()

## Floats a button over the chalet the pointer is at.
func _place_button() -> void:
	if is_open or _busy or game.park.is_open or game.park.is_moving() or game.tool != "" or game.hud.office.visible or game.back.turning or not game.resort:
		_button.visible = false
		return
	var pointer := get_viewport().get_mouse_position()
	var zoom := game.world.zoom
	var to_screen := get_viewport().get_canvas_transform()
	if _button.visible and _button.get_global_rect().grow(14.0).has_point(pointer) and game.resort.buildings.has(_over):
		pass
	else:
		_over = {}
		for b in game.resort.buildings:
			if b.kind == "chalet" and not game.world._out_of_sight("building", b.at):
				var at: Vector2 = to_screen * Terrain.to_picture(b.at)
				if Rect2(at - Vector2(24, 30 + b.level * 9) * zoom, Vector2(48, 40 + b.level * 9) * zoom).grow(12.0).has_point(pointer):
					_over = b
	_button.visible = _over.size() > 0 and get_viewport().get_visible_rect().grow_individual(0, -60, 0, -game.hud.bottom_bar.size.y).has_point(pointer)
	if _button.visible:
		var roof: Vector2 = to_screen * (Terrain.to_picture(_over.at) - Vector2(0, 24 + _over.level * 9))
		_button.position = (roof - Vector2(_button.size.x / 2.0, _button.size.y + 4.0)).round()

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	var c := _art
	_snowy = main_chalet().is_empty() or game.world.is_white(main_chalet().at)
	c.draw_texture(VillageArt.backdrop if _snowy else VillageArt.summer_backdrop, BACK.position)
	_draw_slope(c)
	var things := []     ## [y, what, thing]
	var picked: Dictionary = game.world.picked.get("item", {})
	var choosing: bool = Balance.SHOPS.has(game.tool) or moving.size() > 0
	for lot in Balance.LOTS:
		var s := game.resort.shop_on(lot)
		if s.is_empty() or moving:
			_draw_lot(c, lot, choosing)
		if s:
			things.append([base(lot).y, "shop", s])
		elif not choosing:
			for k in 2:
				things.append([base(lot).y - 6.0 + k * 3.0, "pine", base(lot) + Vector2(-14.0 + k * 25.0 + (lot * 7) % 5, -5.0 + k * 3.0)])
	things.append([ROWS[0], "chalet", main_chalet()])
	things.append([176.0, "tree", null])
	for x: float in [186.0, 254.0]:
		things.append([150.0, "bench", Vector2(x - 7.0 + (12.0 if x < 220.0 else -12.0), 144.0)])
		for y: float in [118.0, 190.0]:
			things.append([y, "lamp", Vector2(x - 3.0, y - 21.0)])
	for key: String in EventDressing.SIGNS:
		if game.resort.events[key].has_hosted():
			things.append([EventDressing.SIGNS[key].y - 1.0, "sign", key])
	var event := game.resort.event_on()
	if event:
		for at: Vector2 in EventDressing.village_flags(event.key):
			things.append([at.y, "flag", at])
	for p in people.all:
		if p.inside <= 0.0:
			things.append([p.at.y, "person", p])
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for t: Array in things:
		match t[1]:
			"shop": _draw_shop(c, t[2], picked == t[2])
			"pine": c.draw_texture(Sprites.dressed(VillageArt.pine, _snowy), (t[2] - Vector2(4, 13)).round())
			"bench": c.draw_texture(VillageArt.bench, t[2])
			"lamp": c.draw_texture(Sprites.dressed(VillageArt.lamp, _snowy), t[2])
			"person": _draw_person(c, t[2])
			"tree": _draw_tree(c)
			"sign": EventDressing.draw_sign(c, t[2], people.clock, t[2] == _hover_sign)
			"flag": EventDressing.flag(c, t[2], 24.0, 11, int(t[2].x) / 20, people.clock)
			"chalet":
				if t[2]:
					var pic := Sprites.dressed(Sprites.chalets[t[2].level], _snowy)
					c.draw_texture(pic, Vector2(roundf(WIDTH / 2.0 - pic.get_width() / 2.0), ROWS[0] - pic.get_height() + 2.0))
	if event:
		EventDressing.string_village(c, event.key, people.clock)
	for s in people.sales:
		_text(c, s.at - Vector2(0, s.t * 9.0), s.text, Look.GOLD, minf(1.0, (1.3 - s.t) * 3.0))
	if _hover_sign:
		_text(c, EventDressing.SIGNS[_hover_sign] + Vector2(0, 12), Balance.EVENTS[_hover_sign].name, Color.WHITE, 1.0, true)
	elif _hover >= 0:
		_draw_name(c)

## Where light comes from at night, on the screen.
func lamps() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var spots := [base(-1) - Vector2(0, 8), Vector2(WIDTH / 2.0, 155.0)]
	for x: float in [186.0, 254.0]:
		for y: float in [100.0, 172.0]:
			spots.append(Vector2(x, y))
	for s in game.resort.shops:
		spots.append(base(s.lot) - Vector2(0, 10))
	for key: String in EventDressing.SIGNS:
		if game.resort.events[key].has_hosted():
			spots.append(EventDressing.sign_rect(key).get_center())
	for p: Vector2 in spots:
		out.append(_art.position + p * _art.scale.x)
	return out

func _draw_lot(c: Node2D, lot: int, choosing: bool) -> void:
	var b := base(lot)
	var on := choosing and lot == _hover
	var col := Look.GOLD if choosing else Color("b4cbec" if _snowy else "5d8c43")
	var r := Rect2(b.x - 27.0, b.y - 17.0, 54.0, 18.0)
	if choosing:
		c.draw_rect(r, Color(Look.GOLD, 0.55 if on else 0.22))
	for i in range(0, 54, 6):
		c.draw_rect(Rect2(r.position.x + i, r.position.y, 3, 1), col)
		c.draw_rect(Rect2(r.position.x + i, r.end.y - 1.0, 3, 1), col)
	for i in range(0, 18, 6):
		c.draw_rect(Rect2(r.position.x, r.position.y + i, 1, 3), col)
		c.draw_rect(Rect2(r.end.x - 1.0, r.position.y + i, 1, 3), col)
	if choosing:
		c.draw_rect(Rect2(b.x - 1.0, b.y - 12.0, 3, 9), Sprites.INK)
		c.draw_rect(Rect2(b.x - 4.0, b.y - 9.0, 9, 3), Sprites.INK)

func _draw_shop(c: Node2D, s: Dictionary, picked: bool) -> void:
	var b := base(s.lot)
	var made := not game.resort.find(s.id).is_empty()
	var working: bool = game.resort.projects.any(func(p: Dictionary) -> bool: return p.item == s)
	var faint := Color(1, 1, 1, 0.45) if s == moving else Color.WHITE
	if picked:
		c.draw_rect(Rect2(b.x - 29.0, b.y - 3.0, 58.0, 7.0), Look.GOLD)
	if made:
		var pic := Sprites.dressed(VillageArt.shops[s.kind][s.level], _snowy)
		var pool: bool = s.kind == "pools"
		c.draw_texture(pic, Vector2(roundf(b.x - pic.get_width() / 2.0), b.y - pic.get_height() + (3.0 if pool else 2.0)), faint)
		if pool:
			_draw_bathers(c, s, b)
		elif people.doors.has(s.id):
			c.draw_rect(Rect2(b.x - 3.0, b.y - 9.0, 6, 9), Color("fff3c4"))
		if not pool and not working:
			_puff(c, b + Vector2(16.0, -pic.get_height() + 2.0), s.id)
	if working:
		c.draw_texture(VillageArt.frame, Vector2(b.x - 27.0, b.y - 34.0), Color(1, 1, 1, 0.8) if made else Color.WHITE)
		c.draw_texture(Sprites.works, Vector2(b.x - 6.0, b.y - 11.0))

## Heads in the water, and steam over it.
func _draw_bathers(c: Node2D, s: Dictionary, b: Vector2) -> void:
	var n := 0
	for p in people.all:
		if p.inside > 0.0 and p.goal == s.id and n < 8:
			var at := b + Vector2(-13.0 + (n * 11) % 27, -14.0 + (n % 3) * 3.0 + roundf(sin(people.clock * 1.5 + n) * 0.6))
			c.draw_texture_rect_region(VillageArt.walkers[p.look * 2], Rect2(at.round(), Vector2(7, 4)), Rect2(0, 0, 7, 4))
			c.draw_rect(Rect2(at.round() + Vector2(0, 4), Vector2(7, 1)), Color("bdf1fa"))
			n += 1
	for k in 7:
		var t := fposmod(people.clock * 0.35 + k * 0.31, 1.0)
		c.draw_rect(Rect2((b + Vector2(-17.0 + k * 5.5 + sin(people.clock + k) * 2.0, -9.0 - t * 16.0)).round(), Vector2(3, 2)), Color(1, 1, 1, 0.75 * (1.0 - t)))

func _puff(c: Node2D, at: Vector2, seed_value: int) -> void:
	for k in 3:
		var t := fposmod(people.clock * 0.3 + k / 3.0 + seed_value * 0.37, 1.0)
		c.draw_rect(Rect2((at + Vector2(t * 6.0, -t * 11.0)).round(), Vector2.ONE * (2.0 + roundf(t * 2.0))), Color(1, 1, 1, 0.8 * (1.0 - t)))

func _draw_person(c: Node2D, p: Dictionary) -> void:
	var walking: bool = p.still <= 0.0
	var step := int(people.clock * 6.0 * p.pace + p.seat * 9.0) % 2 if walking else 0
	var at: Vector2 = (p.at - Vector2(3, 8 + (step if walking else 0))).round()
	c.draw_rect(Rect2((p.at - Vector2(2, 0)).round(), Vector2(5, 1)), Color("b4cbec" if _snowy else "a08a5a"))
	c.draw_texture(VillageArt.walkers[p.look * 2 + step], at)
	match p.carry:
		"bag":
			c.draw_rect(Rect2(at + Vector2(6, 5), Vector2(4, 3)), Color("8a4f2d"))
			c.draw_rect(Rect2(at + Vector2(7, 4), Vector2(2, 1)), Sprites.INK)
		"rental":
			# Skis over a shoulder.
			c.draw_line(at + Vector2(7.5, -2), at + Vector2(5.5, 6), Color("e8413a"), 1.0)
			c.draw_line(at + Vector2(8.5, -2), at + Vector2(6.5, 6), Sprites.INK, 1.0)
		"coffee":
			c.draw_rect(Rect2(at + Vector2(6, 3), Vector2(2, 3)), Color.WHITE)
			c.draw_rect(Rect2(at + Vector2(6, 4), Vector2(2, 1)), Color("8a5533"))
		"gift":
			c.draw_rect(Rect2(at + Vector2(6, 4), Vector2(3, 4)), Color("d9679c"))
			c.draw_rect(Rect2(at + Vector2(7, 3), Vector2(1, 1)), Sprites.INK)

func _draw_tree(c: Node2D) -> void:
	var at := Vector2(WIDTH / 2.0 - 15.0, 129.0)
	c.draw_texture(Sprites.dressed(VillageArt.tree, _snowy), at)
	const COLORS := ["ffd23f", "e8413a", "4fd3e8", "ff7a2f"]
	for i in _lights.size():
		if (int(people.clock * 1.6) + i) % 3:
			c.draw_rect(Rect2(at + _lights[i], Vector2(2, 2)), Color(COLORS[i % 4]))

## The slope behind the village: a chairlift that turns while the resort is open, and dots of skiers.
func _draw_slope(c: Node2D) -> void:
	var low := Vector2(330, 66)
	var high := Vector2(302, -34)
	c.draw_line(low, high, Color(Sprites.INK, 0.7), 1.0)
	c.draw_line(low + Vector2(4, 0), high + Vector2(4, 0), Color(Sprites.INK, 0.7), 1.0)
	for t: float in [0.0, 0.3, 0.6, 1.0]:
		c.draw_rect(Rect2((low.lerp(high, t) + Vector2(1, 0)).round(), Vector2(2, 6)), Sprites.INK)
	var going: bool = game.resort.in_season() and game.resort.today.get("open", false)
	for k in 9:
		var f := fposmod((people.clock * 0.05 if going else 0.0) + k / 9.0, 1.0)
		c.draw_rect(Rect2((low.lerp(high, f) + Vector2(-1, 1)).round(), Vector2(3, 3)), Color("c8322a"))
	if not going:
		return
	for k in 14:
		var f := fposmod(people.clock * (0.05 + (k % 4) * 0.008) + k * 0.271, 1.0)
		var row := f * 9.0 - 1.0
		var at := Vector2(VillageArt._piste(int(row)) + (VillageArt._piste(int(row) + 1) - VillageArt._piste(int(row))) * fposmod(row, 1.0) + sin(people.clock * 2.0 + k) * 7.0, -8.0 + f * 76.0)
		c.draw_rect(Rect2(at.round(), Vector2(2, 3)), Color(Sprites.OUTFITS[k % 6][2]))

## Says what is on the lot under the pointer.
func _draw_name(c: Node2D) -> void:
	var s := game.resort.shop_on(_hover)
	var text := "Empty lot"
	if s:
		text = s.name
		for p in game.resort.projects:
			if p.item == s:
				text += ", %d days left" % p.days_left if p.started else ", starts tomorrow"
		var t: Dictionary = game.resort.today.get("items", {}).get(s.id, {}) if game.resort.in_season() else {}
		if t.has("sales"):
			text += "   +%s today" % Resort.coins(t.sales)
	_text(c, base(_hover) + Vector2(0, 14), text, Color.WHITE, 1.0, true)

## Text at its normal size on screen, whatever the art is scaled to.
func _text(c: Node2D, at: Vector2, text: String, col: Color, alpha := 1.0, boxed := false) -> void:
	var wide := Look.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	c.draw_set_transform(at, 0.0, Vector2.ONE / c.scale.x)
	if boxed:
		c.draw_rect(Rect2(-wide / 2.0 - 10, -17, wide + 20, 30), Sprites.INK)
		c.draw_rect(Rect2(-wide / 2.0 - 8, -15, wide + 16, 26), col)
		c.draw_string(Look.font, Vector2(-wide / 2.0, 5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Sprites.INK)
	else:
		c.draw_string_outline(Look.font, Vector2(-wide / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(Sprites.INK, alpha))
		c.draw_string(Look.font, Vector2(-wide / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(col, alpha))
	c.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------------- taps

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hover = lot_at(_spot(e.position))
		_hover_sign = _sign_at(_spot(e.position))
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and not _busy:
		tap(_spot(e.position))

func _spot(p: Vector2) -> Vector2:
	return (p - _art.position) / _art.scale.x

func tap(p: Vector2) -> void:
	if game.hud.build.visible:
		game.hud.build.close()
		return
	var lot := lot_at(p)
	var here := game.resort.shop_on(lot) if lot >= 0 else {}
	if moving:
		if lot >= 0:
			var shop := moving
			moving = {}
			game.resort.move_shop(shop, lot)
			game.show_item(shop)
		return
	if Balance.SHOPS.has(game.tool):
		if lot >= 0:
			_show_plan(game.resort.plan_shop(game.tool, lot))
		return
	if _sign_at(p):
		show_sign(_sign_at(p))
	elif here:
		game.show_item(here)
	elif absf(p.x - WIDTH / 2.0) < 26.0 and p.y > ROWS[0] - 62.0 and p.y < ROWS[0] + 4.0 and main_chalet():
		game.show_item(main_chalet())
	else:
		game.hud.close_card()
		if lot >= 0:
			game.hud.say("An empty lot. Press Build, pick a shop, then tap here.")

## The event whose sign is here, or "". Lots come first while you choose one.
func _sign_at(p: Vector2) -> String:
	if moving or Balance.SHOPS.has(game.tool):
		return ""
	for key: String in EventDressing.SIGNS:
		if game.resort.events[key].has_hosted() and EventDressing.sign_rect(key).grow(2.0).has_point(p):
			return key
	return ""

func next_step() -> String:
	if moving:
		return "Tap the lot to move it to. Two shops will swap places."
	if Balance.SHOPS.has(game.tool):
		return "Tap a gold lot to build here."
	if game.resort.all_of("shop").is_empty():
		return "Your village. Press Build, pick a shop, then tap an empty lot."
	return ""

# ---------------------------------------------------------------- cards

func show_facts(kind: String) -> void:
	var item := {"kind": kind, "level": 0}
	var spec := Balance.shop(item)
	var room := game.resort.shop_room(kind)
	game.hud.show_facts(kind, spec.name, [["Price", "%s coins" % Resort.coins(spec.cost)], _size_row(spec),
		["Running cost", "%s a day" % Resort.coins(spec.daily)], ["Takes", "%d days to build" % spec.days],
		["Your crews need", "%s beds, have %s" % [Resort.coins(game.resort.staff.beds_needed()), Resort.coins(game.resort.staff.beds())]] if kind == "housing" else ["You have", "None" if not room else "%s rooms" % Resort.coins(game.resort.hotel_rooms()) if kind == "hotel" else "enough for %s a day" % Resort.coins(room)], spec.about])

func _size_row(spec: Dictionary) -> Array:
	if spec.has("beds"):
		return ["Beds", Resort.coins(spec.beds)]
	return ["Rooms", Resort.coins(spec.rooms)] if spec.has("rooms") else ["Looks after", "%s skiers a day" % Resort.coins(spec.enough)]

func _show_plan(plan: Dictionary) -> void:
	if not plan.has("item"):
		game.hud.say(plan.why)
		return
	game.plan = plan
	var spec := Balance.shop(plan.item)
	var rows := [spec.about, _size_row(spec), ["Running cost", "%s a day" % Resort.coins(spec.daily)],
		["Cost", "%s coins" % Resort.coins(plan.cost), Look.INK if plan.ok else Look.BAD], ["Work takes", "%d days, starting tomorrow" % plan.days]]
	if not plan.ok:
		rows.append(plan.why)
	game._refresh_card = Callable()
	game.hud.show_card(spec.name, rows, [["Build", game._build, not plan.ok]])

func show_shop(s: Dictionary) -> void:
	var r := game.resort
	var spec := Balance.shop(s)
	if spec.has("beds"):
		_show_housing(s, spec)
		return
	var price: int = r.shop_prices[s.kind]
	var open: bool = r.in_season() and r.today.get("open", false)
	var t: Dictionary = r.today.items.get(s.id, {}) if open else {}
	var past: Dictionary = (r.season if r.season.days_open or not r.last_season else r.last_season).items.get(s.id, {})
	var rows := []
	if t:
		var profit: int = t.sales - t.cost
		if spec.has("rooms"):
			rows.append(["Rooms filled tonight", "%s of %s" % [Resort.coins(t.customers), Resort.coins(spec.rooms)]])
			rows.append(["Guests on the slopes", Resort.coins(t.customers * Balance.PER_ROOM)])
		else:
			rows.append(["Customers today", Resort.coins(t.customers)])
		rows.append(["Sales today", game._signed(t.sales), Look.GOOD])
		rows.append(["Staff and supplies", game._signed(-t.cost), Look.BAD])
		rows.append(["Profit today", game._signed(profit), Look.GOOD if profit >= 0 else Look.BAD])
	else:
		rows.append("Sales show here once the resort is open.")
	rows.append(game._stepper(spec.sells + " price", price, func(by: int) -> void:
		r.set_shop_price(s.kind, r.shop_prices[s.kind] + by)
		game.show_item(s)))
	rows.append("Skiers say it's %s." % Office.verdict(price / float(spec.fair)))
	if not t or not spec.has("rooms"):
		rows.append(_size_row(spec))
	if t and spec.has("rooms"):
		if r.today.rooms_filled >= r.open_rooms():
			rows.append("Fully booked. A bigger hotel, or another one, would fill up too.")
		elif r.today.rooms_filled < r.open_rooms() * 0.6:
			rows.append("Lots of empty beds. More skiers, or a lower price, would fill them.")
	elif open:
		var served: float = r.today.shops[s.kind].served
		rows.append(["Skiers looked after today", "%d%%" % floori(served * 100.0), Look.GOOD if served >= 1.0 else Look.BAD])
		if served < 1.0:
			rows.append("Too small for today's crowd. Upgrade it, or build another.")
	rows.append(spec.about)
	var details := [["Nights sold this winter" if spec.has("rooms") else "Customers this winter", Resort.coins(past.get("customers", 0))], ["Sales this winter", game._signed(past.get("sales", 0))],
		["Costs this winter", game._signed(-past.get("cost", 0))], ["Running cost", "%s a day" % Resort.coins(spec.daily)]]
	var buttons := []
	if r.plan_upgrade(s):
		buttons.append(["Upgrade", game.show_upgrade.bind(s)])
	buttons.append(["Move", func() -> void:
		game.hud.close_card()
		moving = s
		game._refresh_bar()])
	buttons.append(["Remove", game.ask_remove.bind(s)])
	game.hud.show_card(s.name, rows, buttons, details)

## Every year you hosted an event, with who won it, and its scenes to watch again.
func show_sign(key: String) -> void:
	const SHOWN := 6
	var years: Array = game.resort.events[key].years_hosted()
	var n := years.size()
	var rows := [["Hosted", "Once" if n == 1 else "%d times" % n]]
	var show_ := Show.make(key)
	var lines := []
	for year: int in years.slice(-SHOWN):
		show_.about(key, year)
		lines.push_front(["Year %d" % year, show_.winner])
	rows.append({"heads": ["Hosted in", "Winner"], "lines": lines})
	if n > SHOWN:
		rows.append("Also in years %s." % ", ".join(years.slice(0, -SHOWN).map(func(y: int) -> String: return str(y))))
	game._refresh_card = Callable()
	game.hud.show_card(Balance.EVENTS[key].name, rows, [
		["Watch the opening", game.shows.play.bind(key, 0, years[-1], true)],
		["Watch the final", game.shows.play.bind(key, 1, years[-1], true)]])

func _show_housing(s: Dictionary, spec: Dictionary) -> void:
	var staff := game.resort.staff
	var need := staff.beds_needed()
	var rows := [_size_row(spec), ["All your crews need", "%s beds" % Resort.coins(need)], ["You have", "%s beds" % Resort.coins(staff.beds()), Look.GOOD if staff.beds() >= need else Look.BAD],
		["Running cost", "%s a day" % Resort.coins(spec.daily)], "Everyone has a home, and it shows in their mood." if staff.beds() >= need else "Not enough yet, so crews are less happy than they could be.", spec.about]
	var buttons := [["See the crews", game.open_office.bind("Crews")]]
	if game.resort.plan_upgrade(s):
		buttons.append(["Upgrade", game.show_upgrade.bind(s)])
	buttons.append(["Move", func() -> void:
		game.hud.close_card()
		moving = s
		game._refresh_bar()])
	buttons.append(["Remove", game.ask_remove.bind(s)])
	game.hud.show_card(s.name, rows, buttons)

## What the village does to your reputation, for the Reputation card.
func fame_rows() -> Array:
	var r := game.resort
	if r.village_expected() < 0.15 or not r.in_season() or not r.today.get("open", false):
		return []
	var short := Balance.SHOPS.keys().filter(func(k: String) -> bool: return r.today.losses[k] >= 0.5)
	if short.is_empty():
		return [["Village", "Has all skiers want", Look.GOOD]]
	return [["Village", "Holding you back", Look.BAD], "Missing or too small: %s." % ", ".join(short.map(func(k: String) -> String: return Balance.SHOPS[k].name.to_lower()))]
