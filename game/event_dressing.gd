class_name EventDressing
extends RefCounted
## What an event puts up around the resort: a gate, flags and strings of pennants while it is on, and a sign
## in the village that stays for good. Each step up the ladder gets more.

## Where each event's sign stands in the village: the middle of its foot.
const SIGNS := {"xgames": Vector2(161, 127), "olympics": Vector2(220, 128), "regional": Vector2(208, 191), "national": Vector2(232, 191)}
const COLORS := {"regional": ["e8413a", "ffffff"], "national": ["2b6fdb", "ffd23f", "ffffff"], "xgames": ["ff4f9a", "4fd3e8", "a6ff3f"],
	"olympics": ["2b6fdb", "ffd23f", "35b35a", "e8413a", "ffffff"]}
const INK := Sprites.INK
const GOLD := Color("ffd23f")

static var signs := {}      ## event -> picture
static var gates := {}

## How far up the ladder an event is, from 0 to 3.
static func step(key: String) -> int:
	return Balance.EVENTS.keys().find(key)

static func load_all() -> void:
	if signs:
		return
	signs = {"regional": _plaque(), "national": _trophy(), "xgames": _big_x(), "olympics": _rings()}
	gates = {"regional": _gate(Color("a3643a"), Color("7d4526"), Color("e8413a"), 44, 26), "national": _gate(Color("b9b4c8"), Color("8d86a3"), Color("23306b"), 54, 32),
		"xgames": signs.xgames, "olympics": _gate(Color("ffffff"), Color("b4cbec"), Color("2b6fdb"), 64, 38)}

# ---------------------------------------------------------------- drawing

static func sign_rect(key: String) -> Rect2:
	var size: Vector2 = signs[key].get_size()
	return Rect2(SIGNS[key] - Vector2(floorf(size.x / 2.0), size.y), size)

static func draw_sign(c: CanvasItem, key: String, clock: float, lit := false) -> void:
	var r := sign_rect(key)
	if lit:
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			c.draw_texture(signs[key], r.position + d, Color(9, 9, 9))     # A white edge.
	c.draw_texture(signs[key], r.position)
	if key == "xgames":
		_bulbs(c, r, clock)
	elif fposmod(clock + SIGNS[key].x, 4.0) < 0.5:
		# The metal catches the light now and then.
		var at := r.position + Vector2(r.size.x * 0.7, 4)
		c.draw_rect(Rect2(at - Vector2(2, 0), Vector2(5, 1)), Color.WHITE)
		c.draw_rect(Rect2(at - Vector2(0, 2), Vector2(1, 5)), Color.WHITE)

static func _bulbs(c: CanvasItem, r: Rect2, clock: float) -> void:
	for k in 10:
		var f := (k % 5 + 0.5) / 5.0
		var x := lerpf(4.0, r.size.x - 5.0, f if k < 5 else 1.0 - f)
		if (int(clock * 3.0) + k) % 3:
			c.draw_rect(Rect2(r.position + Vector2(x, 2.0 + f * (r.size.y - 9.0)).round(), Vector2.ONE), Color.WHITE)

## A flag on a pole. at is its foot.
static func flag(c: CanvasItem, at: Vector2, tall: float, wide: int, cloth: int, clock: float) -> void:
	at = at.round()
	c.draw_rect(Rect2(at.x, at.y - tall, 1, tall), INK)
	c.draw_rect(Rect2(at.x - 1, at.y - tall - 1, 2, 1), GOLD)
	var cols: Array = Stage.CLOTH[posmod(cloth, Stage.CLOTH.size())]
	for x in wide:
		var wave := roundf(sin(clock * 6.0 - x * 0.6 + at.x) * minf(1.2, x * 0.2))
		for k in 3:
			c.draw_rect(Rect2(at.x + 1 + x, at.y - tall + wave + k * 2, 1, 2), Color(cols[k]).darkened(0.12 if wave > 0.0 else 0.0))

## Pennants on a string between two points.
static func pennants(c: CanvasItem, a: Vector2, b: Vector2, sag: float, cols: Array, clock: float) -> void:
	var n := maxi(2, int(a.distance_to(b) / 5.0))
	var last := a
	for i in range(1, n + 1):
		var f := i / float(n)
		var p := (a.lerp(b, f) + Vector2(0, sin(f * PI) * sag + sin(clock * 2.0 + f * 5.0) * 0.6)).round()
		c.draw_line(last, p, INK, 1.0)
		var col := Color(cols[i % cols.size()])
		c.draw_rect(Rect2(last.x + 1, last.y + 1, 3, 2), col)
		c.draw_rect(Rect2(last.x + 2, last.y + 3, 1, 1), col)
		last = p

## The way in to the event, on the mountain. at is the ground in front of the chalet, which stays in sight above it.
static func draw_gate(c: CanvasItem, key: String, at: Vector2, clock: float) -> void:
	load_all()
	var pic: Texture2D = gates[key]
	at = (at + Vector2(0, pic.get_height() + (26 if key == "olympics" else 0))).round()
	var half := pic.get_width() / 2.0
	var many := step(key) + 2
	for side: int in [-1, 1]:
		for k in many:
			flag(c, at + Vector2(side * (half + 7.0 + k * 13.0) - 4.0, 3.0 + k), 22.0 + step(key) * 2.0, 9, k * 2 + int(side > 0), clock)
		var last := at + Vector2(side * (half + 7.0 + (many - 1) * 13.0) - 4.0, -14.0 - step(key) * 2.0)
		pennants(c, at + Vector2(side * half, 6.0 - pic.get_height()), last, 5.0, COLORS[key], clock)
	c.draw_texture(pic, at - Vector2(half, pic.get_height()))
	if key == "xgames":
		_bulbs(c, Rect2(at - Vector2(half, pic.get_height()), pic.get_size()), clock)
	elif key != "regional":
		for side: int in [-1, 1]:
			_torch(c, at + Vector2(side * (half - 4.0) - 0.5, -pic.get_height()), clock + side)
	if key == "olympics":
		var rings: Texture2D = signs.olympics
		c.draw_texture_rect_region(rings, Rect2(at + Vector2(-rings.get_width() / 2.0, -pic.get_height() - 25.0), Vector2(rings.get_width(), 24)), Rect2(0, 0, rings.get_width(), 24))

static func _torch(c: CanvasItem, at: Vector2, clock: float) -> void:
	const HEAT := ["c8322a", "ff7a2f", "ffd23f"]
	for k in 3:
		for y in 7 - k * 2:
			var wide := maxf(1.0, 5.0 - k - y * 0.7)
			c.draw_rect(Rect2((at + Vector2(sin(clock * 10.0 + y) * y * 0.25 - wide / 2.0, -y - 1.0)).round(), Vector2(roundf(wide), 1)), Color(HEAT[k]))

## Where flags stand in the village during an event. They keep clear of the signs and the square.
static func village_flags(key: String) -> Array:
	var out := []
	for k in [2, 3, 5, 7][step(key)]:
		out.append(Vector2(130.0 - k * 20.0, 122.0))
		out.append(Vector2(300.0 + k * 20.0, 122.0))
	return out

## Pennants over the village streets, on more of them for a bigger event.
static func string_village(c: CanvasItem, key: String, clock: float) -> void:
	var cols: Array = COLORS[key]
	pennants(c, Vector2(186, 170), Vector2(254, 170), 5.0, cols, clock)
	pennants(c, Vector2(186, 98), Vector2(254, 98), 4.0, cols, clock)
	if step(key) >= 1:
		pennants(c, Vector2(130, 99), Vector2(186, 98), 6.0, cols, clock)
		pennants(c, Vector2(254, 98), Vector2(301, 99), 6.0, cols, clock)
	if step(key) >= 2:
		for x: float in [0.0, 62.0, 124.0, 254.0, 316.0, 378.0]:
			pennants(c, Vector2(x, 170), Vector2(x + 62.0, 170), 6.0, cols, clock)

# ---------------------------------------------------------------- painting

static func _r(im: Image, c: Color, x: int, y: int, w: int, h: int) -> void:
	im.fill_rect(Rect2i(x, y, w, h), c)

## Two posts and a banner with a stripe of gold.
static func _gate(post: Color, dark: Color, banner: Color, w: int, h: int) -> Texture2D:
	var im := Sprites._new(w, h)
	for x: int in [0, w - 8]:
		_r(im, INK, x, 0, 8, h)
		_r(im, post, x + 1, 1, 6, h - 2)
		_r(im, dark, x + 5, 1, 2, h - 2)
		for y in range(5, h - 2, 5):
			_r(im, dark, x + 1, y, 6, 1)
	_r(im, INK, 6, 3, w - 12, 12)
	_r(im, banner, 7, 4, w - 14, 10)
	_r(im, GOLD, 7, 4, w - 14, 1)
	_r(im, GOLD, 7, 13, w - 14, 1)
	# A line of letters too small to read.
	for x in range(11, w - 12, 4):
		_r(im, Color.WHITE, x, 7, 3 if x % 3 else 2, 4)
	return Sprites._tex(im)

## Regionals: a wooden sign with a brass plate.
static func _plaque() -> Texture2D:
	var im := Sprites._new(20, 19)
	for x: int in [3, 14]:
		_r(im, INK, x, 8, 3, 11)
		_r(im, Color("a3643a"), x + 1, 8, 1, 10)
	_r(im, INK, 0, 1, 20, 12)
	_r(im, Color("a3643a"), 1, 2, 18, 10)
	_r(im, Color("7d4526"), 1, 11, 18, 1)
	_r(im, Color("c8862a"), 3, 4, 14, 7)
	_r(im, GOLD, 3, 4, 13, 6)
	_r(im, Color("fff3c4"), 4, 4, 5, 1)
	_r(im, Color("7d4526"), 5, 6, 10, 1)
	_r(im, Color("7d4526"), 6, 8, 7, 1)
	return Sprites._tex(im)

## Nationals: a gold cup on a stone block.
static func _trophy() -> Texture2D:
	var im := Sprites._new(18, 27)
	var stone := Color("b9b4c8")
	_r(im, INK, 2, 18, 14, 9)
	_r(im, stone, 3, 19, 12, 7)
	_r(im, Color("8d86a3"), 3, 24, 12, 2)
	_r(im, Color("2b6fdb"), 5, 20, 8, 3)
	_r(im, GOLD, 6, 21, 6, 1)
	_r(im, INK, 5, 14, 8, 4)
	_r(im, GOLD, 6, 15, 6, 2)
	_r(im, INK, 0, 2, 18, 7)      # The handles.
	im.fill_rect(Rect2i(1, 3, 16, 5), Color.TRANSPARENT)
	_r(im, GOLD, 1, 3, 16, 1)
	_r(im, GOLD, 1, 7, 16, 1)
	_r(im, GOLD, 1, 3, 1, 5)
	_r(im, GOLD, 16, 3, 1, 5)
	for y in 13:
		var half := 6 if y < 7 else maxi(2, 6 - (y - 6))
		_r(im, INK, 9 - half, 1 + y, half * 2, 1)
		if y:
			_r(im, GOLD, 10 - half, 1 + y, half * 2 - 2, 1)
			_r(im, Color("fff3c4"), 10 - half, 1 + y, 1, 1)
			_r(im, Color("c8862a"), 7 + half, 1 + y, 1, 1)
	return Sprites._tex(im)

## X Games: a big X. It stands for the event here and on the mountain, so a made-up emblem only has to replace this.
static func _big_x() -> Texture2D:
	const W := 32
	const H := 38
	var im := Sprites._new(W, H)
	_r(im, INK, 1, H - 4, W - 2, 4)
	_r(im, Color("3b2a6e"), 2, H - 3, W - 4, 2)
	for stroke in 2:
		var cols: Array = [["4fd3e8", "b5f3ff"], ["ff4f9a", "ffb0d2"]][stroke]
		for pass_ in 2:
			for y in range(1, H - 3):
				var f := y / float(H - 4)
				var x := roundi(lerpf(5.0, W - 6.0, f if stroke else 1.0 - f))
				if pass_ == 0:
					_r(im, INK, x - 5, y - 1, 11, 3)
				elif y < H - 4:
					_r(im, Color(cols[0]), x - 4, y, 9, 1)
					_r(im, Color(cols[1]), x - 4, y, 2, 1)
	return Sprites._tex(im)

## Olympics: the rings on a stone foot.
static func _rings() -> Texture2D:
	var rings := Scenery.rings(6.0, 2.0, INK)
	var w := rings[0].get_width()
	var h := rings[0].get_height()
	var im := Sprites._new(w, h + 4)
	for x: int in [w / 2 - 9, w / 2 + 7]:
		_r(im, INK, x, h - 4, 3, 5)
	for ring in rings:
		im.blend_rect(ring, Rect2i(0, 0, w, h), Vector2i.ZERO)
	_r(im, INK, 5, h, w - 10, 4)
	_r(im, Color("eef4fd"), 6, h + 1, w - 12, 2)
	return Sprites._tex(im)
