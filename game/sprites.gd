class_name Sprites
extends RefCounted
## Little pixel pictures, drawn in code from the approved mockup.

const INK := Color("1b1f3a")
const RATING := {"green": Color("2fa84f"), "blue": Color("2b6fdb"), "black": Color("1b1f3a"), "park": Color("ff8a1f")}
const OUTFITS := [
	["e8413a", "ffd23f", "2b6fdb", "1c479c", "30344f"], ["ffffff", "ff7a2f", "f2b71f", "bd7f12", "1f7a74"],
	["2f3a66", "4fd3e8", "e2453d", "a22b30", "e9eef8"], ["22a08f", "ffd23f", "e86fa8", "ad4279", "3b3f66"],
	["ffb02e", "4fd3e8", "7a4fd0", "533294", "26304f"], ["3a3d52", "ff5a4f", "35b35a", "1f7d3e", "8a5a34"]]

const BOARDS := ["ffb02e", "e8413a", "35b35a", "7a4fd0", "2b6fdb", "ff5a4f"]
static var skiers: Array[Texture2D] = []
static var boarders: Array[Texture2D] = []  ## two for each outfit: carving left, carving right
static var snowmaker: Texture2D
static var chairs: Array[Texture2D] = []   ## 0 empty, 1 one rider, 2 two riders
static var sixes: Array[Texture2D] = []    ## by riders, 0 to 6
static var fast_hut: Texture2D
static var quads: Array[Texture2D] = []    ## by riders, 0 to 4
static var chalets: Array[Texture2D] = []  ## by level
static var cars: Array[Texture2D] = []
static var hut: Texture2D
static var tow_shed: Texture2D
static var warming_huts: Array[Texture2D] = []  ## by level
static var parkings: Array[Texture2D] = []  ## by level
static var big_hut: Texture2D
static var works: Texture2D
static var _summer := {}                    ## a picture with snow on it -> the same one without

static func load_all() -> void:
	if not skiers.is_empty():
		return
	for p: Array in OUTFITS:
		var im := _new(7, 9)
		var rows := [".HHH.", "HHHHH", "HGGGH", ".JJJ.", "JJJJj", ".JJj.", ".P.P."]
		for y in rows.size():
			for x in 5:
				var i := "HGJjP".find(rows[y][x])
				if i >= 0:
					im.set_pixel(x + 1, y, Color(p[i]))
		_r(im, INK, 0, 7, 3, 1)
		_r(im, INK, 4, 7, 3, 1)
		skiers.append(_tex(im))
		boarders.append_array(_boarder(p, Color(BOARDS[boarders.size() / 2])))
	for n in 3:
		chairs.append(_chair(n, 2))
	for n in 5:
		quads.append(_chair(n, 4))
	for n in 7:
		sixes.append(_chair(n, 6))
	for paint: String in ["e8413a", "2b6fdb", "f2b71f", "ffffff", "35b35a", "7a4fd0"]:
		var im := _new(9, 6)
		_r(im, INK, 0, 1, 9, 5)
		_r(im, INK, 2, 0, 5, 1)
		_r(im, Color(paint), 1, 2, 7, 2)
		_r(im, Color("bfe6f7"), 3, 1, 3, 1)
		_r(im, Color("8a90ac"), 1, 5, 2, 1)
		_r(im, Color("8a90ac"), 6, 5, 2, 1)
		cars.append(_tex(im))
	for level in 4:
		chalets.append(_chalet(level))
	for level in 3:
		warming_huts.append(_warming_hut(level))
	hut = _hut(16, 11, Color("c8322a"))
	big_hut = _hut(20, 12, Color("2b6fdb"))
	fast_hut = _hut(26, 14, Color("7a4fd0"))
	tow_shed = _hut(12, 9, Color("2b8f88"))
	parkings = [_parking(), _deck(1), _deck(2), _terminal()]
	works = _works()
	snowmaker = _snowmaker()
	const GRASS := {"8fabd4": "5d8c43"}
	for t in chalets + warming_huts:
		_thaw(t, GRASS.merged({"ffffff": "8a4f2d"}))
	for t: Texture2D in [hut, big_hut, fast_hut, tow_shed]:
		_thaw(t, GRASS.merged({"ffffff": "a9afc8"}))
	_thaw(parkings[3], {"ffffff": "c3c8da"})
	_thaw(snowmaker, GRASS)

## A picture as it looks with or without snow on the ground.
static func dressed(t: Texture2D, white: bool) -> Texture2D:
	return t if white else _summer.get(t, t)

## Makes the summer version of a picture by swapping colors.
static func _thaw(t: Texture2D, swaps: Dictionary) -> void:
	var im := t.get_image()
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y)
			if c.a > 0.0 and swaps.has(c.to_html(false)):
				im.set_pixel(x, y, Color(swaps[c.to_html(false)]))
	_summer[t] = _tex(im)

static func _chair(n: int, seats: int) -> Texture2D:
	var w := seats * 5 + 1
	var im := _new(w, 11)
	var c := INK if n else Color("50557a")
	_r(im, c, w / 2, 0, 1, 4)
	_r(im, c, 0, 3, w, 1)
	_r(im, c, 0, 3, 1, 6)
	_r(im, c, w - 1, 3, 1, 6)
	for k in n:
		var p: Array = OUTFITS[(k * 2) % 5]
		var x := 1 + k * 5
		_r(im, Color(p[0]), x, 3, 4, 3)
		_r(im, Color(p[2]), x, 6, 4, 2)
		_r(im, Color(p[4]), x + 1, 9, 1, 2)
		_r(im, Color(p[4]), x + 3, 9, 1, 2)
	_r(im, Color("c8322a") if n else c, 0, 8, w, 1)
	return _tex(im)

## Sideways on, arms out, on one tilted board.
static func _boarder(p: Array, board: Color) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var im := _new(9, 9)
	var rows := ["..HHH..", ".HHHHH.", ".HGGGH.", "J.JJJ.J", ".JJJJJ.", "..JJj..", ".PP.PP."]
	for y in rows.size():
		for x in 7:
			var i := "HGJjP".find(rows[y][x])
			if i >= 0:
				im.set_pixel(x + 1, y, Color(p[i]))
	_r(im, INK, 0, 7, 5, 1)
	_r(im, INK, 4, 8, 5, 1)
	_r(im, board, 1, 7, 3, 1)
	_r(im, board, 5, 8, 3, 1)
	for k in 2:
		out.append(_tex(im))
		im = im.duplicate()
		im.flip_x()
	return out

## A fan gun on a stand, pointing left.
static func _snowmaker() -> Texture2D:
	var im := _new(12, 13)
	_r(im, Color("8fabd4"), 2, 12, 9, 1)
	_r(im, INK, 6, 7, 2, 5)
	_r(im, INK, 3, 11, 8, 1)
	_r(im, INK, 0, 1, 11, 7)
	_r(im, Color("ffb02e"), 2, 2, 8, 5)
	_r(im, Color("ffd76a"), 2, 2, 8, 1)
	_r(im, Color("d9e6f7"), 1, 2, 1, 5)
	return _tex(im)

## Each level is a floor taller. The best one has stone at the bottom and flags on the roof.
static func _chalet(level: int) -> Texture2D:
	var w := 38 + level * 2
	var h := 27 + level * 9
	var im := _new(w + 10, h + 5)
	var ox := 4
	var base := h + 3
	var wall := 12 + level * 9
	var mid := ox + w / 2
	_r(im, Color("8fabd4"), ox - 2, base, w + 8, 2)
	_r(im, INK, ox, base - wall, w, wall)
	for i in range(1, wall):
		_r(im, Color("a4633a") if i % 3 else Color("7c4527"), ox + 1, base - wall + i, w - 2, 1)
	var roof := h - wall
	for i in roof:
		var half := roundi((roof - i) / float(roof) * (w / 2.0 + 2))
		_r(im, Color("b87343") if i % 3 else Color("8a4f2d"), mid - half, base - wall - i, half * 2, 1)
		# Snow along both sides of the roof.
		_r(im, Color.WHITE, mid - half - 1, base - wall - i - 1, 4, 2)
		_r(im, Color.WHITE, mid + half - 3, base - wall - i - 1, 4, 2)
	_r(im, Color("ffd76a"), mid - 4, base - wall - 5, 8, 5)
	_r(im, INK, mid, base - wall - 5, 1, 5)
	for floor_ in level + 1:
		for f: float in ([0.08, 0.26, 0.64, 0.82] if floor_ == level else [0.08, 0.26, 0.45, 0.64, 0.82]):
			_r(im, Color("ffd76a"), ox + int(w * f), base - wall + 4 + floor_ * 9, 5, 4)
	if level:
		for i in level:
			_r(im, Color("e9eef8"), ox + 1, base - 10 - i * 9, w - 2, 1)
	if level >= 2:
		_r(im, Color("8a8399"), ox + 1, base - 3, w - 2, 3)
		for x: int in [ox + 7, ox + w - 8]:
			_r(im, INK, x, base - wall - 13, 1, 9)
			_r(im, Color("e8413a"), x + 1, base - wall - 13, 4, 3)
	_r(im, Color("c8322a"), mid - 2, base - 6, 4, 6)
	return _tex(im)

## A log cabin with a fire going. Each level is wider, with more windows.
static func _warming_hut(level: int) -> Texture2D:
	var w := 16 + level * 6
	var wall := 7 + level
	var roof := 6 + level
	var im := _new(w + 6, wall + roof + 8)
	var ox := 3
	var base := wall + roof + 5
	var mid := ox + w / 2
	_r(im, Color("8fabd4"), ox - 1, base, w + 4, 1)
	# The chimney, with smoke.
	_r(im, INK, ox + w - 6, base - wall - roof + 1, 4, roof)
	_r(im, Color("8a8399"), ox + w - 5, base - wall - roof + 2, 2, roof)
	_r(im, Color("c3c8da"), ox + w - 5, base - wall - roof - 2, 2, 2)
	_r(im, Color("c3c8da"), ox + w - 3, base - wall - roof - 4, 3, 2)
	_r(im, INK, ox, base - wall, w, wall)
	for i in range(1, wall):
		_r(im, Color("a4633a") if i % 3 else Color("7c4527"), ox + 1, base - wall + i, w - 2, 1)
	for i in roof:
		var half := roundi((roof - i) / float(roof) * (w / 2.0 + 2))
		_r(im, Color("b87343") if i % 3 else Color("8a4f2d"), mid - half, base - wall - i, half * 2, 1)
		_r(im, Color.WHITE, mid - half, base - wall - i - 1, 3, 2)
		_r(im, Color.WHITE, mid + half - 3, base - wall - i - 1, 3, 2)
	# Firelight in the windows, and the door.
	for k in level + 1:
		_r(im, Color("ffb02e"), ox + 2 + k * 5, base - wall + 2, 3, 3)
		_r(im, Color("ffb02e"), ox + w - 5 - k * 5, base - wall + 2, 3, 3)
	_r(im, Color("c8322a"), mid - 1, base - 5, 3, 5)
	return _tex(im)

static func _hut(w: int, h: int, c: Color) -> Texture2D:
	var im := _new(w + 4, h + 5)
	_r(im, Color("8fabd4"), 2, h + 4, w + 2, 1)
	_r(im, INK, 2, 4, w, h)
	_r(im, c, 3, 5, w - 2, h - 2)
	_r(im, Color("ffe9a8"), 5, 7, w - 6, maxi(2, h - 8))
	_r(im, INK, 1, 1, w + 2, 4)
	_r(im, Color.WHITE, 2, 1, w, 3)
	return _tex(im)

static func _parking() -> Texture2D:
	var im := _new(72, 22)
	_r(im, Color("6d7391"), 0, 0, 72, 22)
	var paint := ["e8413a", "2b6fdb", "f2b71f", "ffffff", "35b35a", "7a4fd0"]
	for row in 2:
		for i in 10:
			if (i * 7 + row * 3) % 5 == 0:
				continue
			var x := 2 + i * 7
			var y := 2 + row * 11
			_r(im, INK, x, y, 5, 7)
			_r(im, Color(paint[(i * 5 + row) % 6]), x + 1, y, 3, 6)
			_r(im, Color("bfe6f7"), x + 1, y + 2, 3, 1)
	return _tex(im)

## Parking with covered floors below the open one.
static func _deck(floors: int) -> Texture2D:
	var im := _new(72, 22 + floors * 10)
	im.blit_rect(_parking().get_image(), Rect2i(0, 0, 72, 22), Vector2i.ZERO)
	for f in floors:
		var y := 21 + f * 10
		_r(im, INK, 0, y, 72, 11)
		_r(im, Color("a9afc8"), 0, y, 72, 2)
		for x in range(2, 70, 10):
			_r(im, Color("3b4164"), x, y + 3, 8, 7)
			_r(im, Color(["e8413a", "2b6fdb", "f2b71f", "ffffff"][(x / 10 + f) % 4]), x + 2, y + 6, 4, 3)
	return _tex(im)

## A long roof with buses pulled up in front.
static func _terminal() -> Texture2D:
	var im := _new(72, 36)
	_r(im, Color("6d7391"), 0, 14, 72, 22)
	_r(im, INK, 2, 4, 68, 14)
	_r(im, Color("2b8f88"), 3, 9, 66, 8)
	_r(im, Color.WHITE, 1, 2, 70, 4)
	for x in range(6, 66, 9):
		_r(im, Color("ffd76a"), x, 11, 5, 4)
	for k in 3:
		var x := 4 + k * 23
		_r(im, INK, x, 22, 19, 10)
		_r(im, Color(["f2b71f", "e8413a", "2b6fdb"][k]), x + 1, 23, 17, 7)
		_r(im, Color("bfe6f7"), x + 2, 24, 15, 2)
		_r(im, Color("50557a"), x + 3, 31, 3, 2)
		_r(im, Color("50557a"), x + 13, 31, 3, 2)
	return _tex(im)

static func _works() -> Texture2D:
	var im := _new(13, 13)
	for y in 6:
		for x in 13:
			im.set_pixel(x, y + 2, Color("ffb02e") if (x + y) % 6 < 3 else Color.WHITE)
	_r(im, INK, 1, 8, 1, 5)
	_r(im, INK, 11, 8, 1, 5)
	return _tex(im)

static func _new(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)

static func _r(im: Image, c: Color, x: int, y: int, w: int, h: int) -> void:
	im.fill_rect(Rect2i(x, y, w, h), c)

static func _tex(im: Image) -> Texture2D:
	return ImageTexture.create_from_image(im)
