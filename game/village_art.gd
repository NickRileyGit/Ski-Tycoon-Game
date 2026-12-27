class_name VillageArt
extends RefCounted
## Pixel pictures for the village, drawn in code to match the mountain: shops, people on foot and the backdrop.

const INK := Sprites.INK
const WINDOW := Color("ffd76a")
const SNOW := Color("ffffff")
const SHADE := Color("8fabd4")
const GRASS_SHADE := Color("5d8c43")
const FLOOR := 10            ## px each level adds

## wall, darker wall, roof, darker roof, awning
const PAINT := {
	"rental": ["3f78c9", "2f5da3", "27406f", "1d3157", "ffd23f"],
	"help": ["c9d3e8", "a9b6d3", "c8322a", "9c231d", "c8322a"],
	"school": ["e8a13a", "c5832a", "2b8f88", "1f6d68", "2b8f88"],
	"coffee": ["8a5533", "6d4127", "4a2c1c", "38200f", "35b35a"],
	"gift": ["d9679c", "b84c80", "7a4fd0", "5d39a6", "ffffff"],
	"hotel": ["f2e3c2", "dcc89c", "2f6b4f", "24543e", "c8322a"],
	"housing": ["b87343", "96592f", "4d6a86", "39506a", "f2b71f"],
	"pools": ["9a93a8", "7d768c", "5a5470", "474259", "4fd3e8"],
}
## The board above each door.
const SIGNS := {
	"rental": ["#.....#", ".#...#.", "..#.#..", "...#...", "..#.#..", ".#...#.", "#.....#"],
	"help": ["..###..", ".#...#.", ".....#.", "....#..", "...#...", ".......", "...#..."],
	"school": ["...#...", "..###..", ".#####.", "#######", ".#...#.", ".#...#.", ".#...#."],
	"coffee": ["..#.#..", ".#.#...", ".......", "#####..", "#####.#", "######.", ".###..."],
	"gift": [".##.##.", "...#...", "#######", "#..#..#", "#######", "#..#..#", "#######"],
	"pools": [".#..#..", "..#..#.", ".#..#..", "..#..#.", ".......", "#.##.##", ".#..#.."],
}

static var shops := {}                     ## kind -> [a picture for each level]
static var walkers: Array[Texture2D] = []  ## two for each outfit: one foot forward, then the other
static var backdrop: Texture2D
static var summer_backdrop: Texture2D
static var tree: Texture2D
static var pine: Texture2D
static var frame: Texture2D
static var bench: Texture2D
static var lamp: Texture2D

static func load_all() -> void:
	if backdrop:
		return
	Sprites.load_all()
	for kind: String in PAINT:
		shops[kind] = range(3).map(func(level: int) -> Texture2D: return _both(_pools.bind(level)) if kind == "pools" else _both(_hotel.bind(level)) if kind == "hotel" else _both(_housing.bind(level)) if kind == "housing" else _both(_shop.bind(kind, level)))
	for p: Array in Sprites.OUTFITS:
		for step in 2:
			walkers.append(_walker(p, step))
	backdrop = _backdrop(true)
	summer_backdrop = _backdrop(false)
	tree = _both(_tree)
	pine = Sprites._tex(CoverSprites.pines[0][2])
	Sprites._summer[pine] = Sprites._tex(CoverSprites.summer_pines[0][2])
	frame = _frame()
	bench = _bench()
	lamp = _both(_lamp)

## Draws a picture twice, with snow and without. Sprites.dressed picks between them.
static func _both(draw: Callable) -> Texture2D:
	var t: Texture2D = draw.call(SNOW, SHADE)
	Sprites._summer[t] = draw.call(Color.TRANSPARENT, GRASS_SHADE)
	return t

## The same people as on the slopes, without their skis.
static func _walker(p: Array, step: int) -> Texture2D:
	var im := Sprites._new(7, 9)
	var rows := [".HHH.", "HHHHH", "HGGGH", ".JJJ.", "JJJJj", ".JJj.", ".PPP."]
	for y in rows.size():
		for x in 5:
			var i := "HGJjP".find(rows[y][x])
			if i >= 0:
				im.set_pixel(x + 1, y, Color(p[i]))
	Sprites._r(im, Color(p[4]), 2 - step + 0, 7, 1, 1)
	Sprites._r(im, Color(p[4]), 4 + step, 7, 1, 1)
	Sprites._r(im, INK, 2 - step, 8, 1, 1)
	Sprites._r(im, INK, 4 + step, 8, 1, 1)
	return Sprites._tex(im)

## A shop front, 54 px wide. Better ones are a floor taller.
static func _shop(snow: Color, shade: Color, kind: String, level: int) -> Texture2D:
	var c: Array = PAINT[kind].map(func(hex: String) -> Color: return Color(hex))
	var w := 48 + level * 3
	var wall := 21 + level * FLOOR
	var roof := 10
	var im := Sprites._new(w + 6, wall + roof + 5)
	var x0 := 3
	var top := roof + 3
	var base := top + wall
	Sprites._r(im, shade, x0 - 2, base, w + 5, 2)
	Sprites._r(im, INK, x0, top, w, wall)
	for i in range(0, wall - 1):
		Sprites._r(im, c[0] if i % 4 else c[1], x0 + 1, top + i, w - 2, 1)
	# A pitched roof seen from the front, deep in snow.
	for i in roof:
		var inset := i / 2
		Sprites._r(im, INK, x0 - 3 + inset, top - 1 - i, w + 6 - inset * 2, 1)
		Sprites._r(im, c[2] if i % 3 else c[3], x0 - 2 + inset, top - 1 - i, w + 4 - inset * 2, 1)
	if snow.a:
		Sprites._r(im, snow, x0 + 1, top - roof - 1, w - 2, 5)
		for x in range(x0 + 1, x0 + w - 3, 3):
			Sprites._r(im, snow, x, top - roof + 4, 2, 1 + hash(Vector2i(x, level)) % 3)
		Sprites._r(im, Color("d6e4f7"), x0 - 2, top - 1, w + 4, 1)
	# A chimney.
	Sprites._r(im, INK, x0 + w - 12, top - roof - 3, 6, 6)
	Sprites._r(im, Color("9a5a48"), x0 + w - 11, top - roof - 2, 4, 5)
	if snow.a:
		Sprites._r(im, snow, x0 + w - 12, top - roof - 3, 6, 1)
	for f in level:
		var y := top + 3 + f * FLOOR
		for k in 5:
			Sprites._r(im, INK, x0 + 4 + k * (w - 8) / 5, y, 7, 6)
			Sprites._r(im, WINDOW, x0 + 5 + k * (w - 8) / 5, y + 1, 5, 4)
			Sprites._r(im, INK, x0 + 7 + k * (w - 8) / 5, y + 1, 1, 4)
		Sprites._r(im, Color("e9eef8"), x0 + 1, y + 7, w - 2, 1)
	# Shop windows either side of the door, under a striped awning.
	var mid := x0 + w / 2
	for side: int in [x0 + 3, mid + 7]:
		var ww := mid - 7 - x0 - 3
		Sprites._r(im, INK, side, base - 12, ww, 10)
		Sprites._r(im, WINDOW, side + 1, base - 11, ww - 2, 8)
		_goods(im, kind, side + 2, base - 4, ww - 4)
		for x in ww:
			Sprites._r(im, c[4] if (x / 3) % 2 == 0 else SNOW, side + x, base - 14, 1, 3)
	Sprites._r(im, INK, mid - 4, base - 10, 8, 10)
	Sprites._r(im, c[2], mid - 3, base - 9, 6, 9)
	Sprites._r(im, WINDOW, mid - 2, base - 8, 4, 3)
	_sign(im, kind, mid, base - 21)
	return Sprites._tex(im)

static func _sign(im: Image, kind: String, mid: int, y: int) -> void:
	Sprites._r(im, INK, mid - 6, y, 12, 11)
	Sprites._r(im, SNOW, mid - 5, y + 1, 10, 9)
	var rows: Array = SIGNS[kind]
	for j in 7:
		for i in 7:
			if rows[j][i] == "#":
				im.set_pixel(mid - 4 + i, y + 2 + j, Color("c8322a") if kind != "pools" else Color("2b6fdb"))

## What stands in the window, up from its bottom edge.
static func _goods(im: Image, kind: String, x0: int, y: int, wide: int) -> void:
	const BRIGHT := ["e8413a", "2b6fdb", "35b35a", "7a4fd0", "ff7a2f"]
	for x in range(0, wide - 1, 3):
		var c := Color(BRIGHT[(x / 3 + kind.length()) % 5])
		match kind:
			"rental": Sprites._r(im, c, x0 + x, y - 6, 1, 7)
			"coffee": Sprites._r(im, SNOW if x % 2 else Color("6d4127"), x0 + x, y - 1, 2, 2)
			"gift": Sprites._r(im, c, x0 + x, y - 1 - (x / 3) % 2, 2, 2 + (x / 3) % 2)
			"school": Sprites._r(im, Color("ff7a2f"), x0 + x, y - 2 + (x / 3) % 2, 1, 3)
			"help": Sprites._r(im, Color("a9b6d3"), x0 + x, y - 1, 3, 2)

## Three floors of rooms or more, with balconies, a steep green roof and HOTEL over the door.
static func _hotel(snow: Color, shade: Color, level: int) -> Texture2D:
	var c: Array = PAINT.hotel.map(func(hex: String) -> Color: return Color(hex))
	const TALL := 9
	var floors := 2 + level
	var w := 50 + level * 3
	var wall := 17 + floors * TALL
	var roof := 9
	var im := Sprites._new(w + 6, wall + roof + 11)
	var x0 := 3
	var top := roof + 9
	var base := top + wall
	var mid := x0 + w / 2
	Sprites._r(im, shade, x0 - 2, base, w + 5, 2)
	Sprites._r(im, INK, x0, top, w, wall)
	Sprites._r(im, c[0], x0 + 1, top, w - 2, wall - 1)
	for i in roof:
		Sprites._r(im, INK, x0 - 3 + i, top - 1 - i, w + 6 - i * 2, 1)
		Sprites._r(im, c[2] if i % 3 else c[3], x0 - 2 + i, top - 1 - i, w + 4 - i * 2, 1)
	if snow.a:
		Sprites._r(im, snow, x0 + 5, top - roof - 1, w - 10, 3)
		for x in range(x0 + 4, x0 + w - 5, 3):
			Sprites._r(im, snow, x, top - roof + 2, 2, hash(Vector2i(x, level)) % 3)
	# Gable windows in the roof, one more on the bigger hotels.
	for k in 2 + level:
		var x := x0 + (k + 1) * w / (3 + level)
		Sprites._r(im, INK, x - 3, top - 7, 7, 7)
		Sprites._r(im, WINDOW, x - 2, top - 5, 5, 4)
		Sprites._r(im, snow if snow.a else c[3], x - 3, top - 7, 7, 1)
	for f in floors:
		var y := top + 2 + f * TALL
		for k in 7:
			var x := x0 + 3 + k * (w - 6) / 7
			Sprites._r(im, INK, x, y, 5, 6)
			Sprites._r(im, WINDOW if hash(Vector2i(k, f + level * 5)) % 4 else Color("8fb4de"), x + 1, y + 1, 3, 4)
		# Balcony rails.
		Sprites._r(im, c[3], x0 + 1, y + 6, w - 2, 1)
		if snow.a:
			Sprites._r(im, snow, x0 + 1, y + 5, 2, 1)
			Sprites._r(im, snow, x0 + w - 3, y + 5, 2, 1)
	# The lobby.
	Sprites._r(im, c[1], x0 + 1, base - 14, w - 2, 13)
	for side: int in [x0 + 4, mid + 9]:
		Sprites._r(im, INK, side, base - 10, mid - 13 - x0, 8)
		Sprites._r(im, WINDOW, side + 1, base - 9, mid - 15 - x0, 6)
	Sprites._r(im, INK, mid - 4, base - 10, 8, 10)
	Sprites._r(im, c[4], mid - 3, base - 9, 6, 9)
	Sprites._r(im, WINDOW, mid - 2, base - 8, 4, 4)
	const WORD := ["#.#.###.###.###.#..", "#.#.#.#..#..#...#..", "###.#.#..#..##..#..", "#.#.#.#..#..#...#..", "#.#.###..#..###.###"]
	Sprites._r(im, INK, mid - 12, base - 18, 23, 9)
	Sprites._r(im, c[4], mid - 11, base - 17, 21, 7)
	for j in 5:
		for i in 19:
			if WORD[j][i] == "#":
				im.set_pixel(mid - 10 + i, base - 16 + j, SNOW)
	if level == 2:
		for x: int in [x0 + 9, x0 + w - 10]:
			Sprites._r(im, INK, x, top - roof - 8, 1, 8)
			Sprites._r(im, c[4], x + 1, top - roof - 8, 4, 3)
	return Sprites._tex(im)

## A plain timber block with a door for every few rooms, washing on the line and skis by the wall.
static func _housing(snow: Color, shade: Color, level: int) -> Texture2D:
	var c: Array = PAINT.housing.map(func(hex: String) -> Color: return Color(hex))
	const TALL := 10
	var floors := 2 + level
	var w := 50 + level * 2
	var wall := floors * TALL + 1
	var im := Sprites._new(w + 6, wall + 12)
	var x0 := 3
	var top := 10
	var base := top + wall
	Sprites._r(im, shade, x0 - 2, base, w + 5, 2)
	Sprites._r(im, INK, x0, top, w, wall)
	for i in wall - 1:
		Sprites._r(im, c[0] if i % 3 else c[1], x0 + 1, top + i, w - 2, 1)
	# A low roof that leans one way, unlike the shops.
	for i in 6:
		Sprites._r(im, INK, x0 - 3, top - 1 - i, w + 6 - i * 4, 1)
		Sprites._r(im, c[2] if i % 2 else c[3], x0 - 2, top - 1 - i, w + 4 - i * 4, 1)
	if snow.a:
		Sprites._r(im, snow, x0 - 2, top - 7, w - 18, 3)
		for i in 4:
			Sprites._r(im, snow, x0 - 2, top - 5 + i, w - 14 + i * 4, 1)
	Sprites._r(im, INK, x0 + 6, top - 10, 5, 5)
	Sprites._r(im, Color("8a91b0"), x0 + 7, top - 9, 3, 4)
	const CURTAINS := ["e8413a", "2b6fdb", "35b35a", "f2b71f"]
	for f in floors:
		var y := top + 2 + f * TALL
		var ground := f == floors - 1
		for k in 6:
			var x := x0 + 3 + k * (w - 7) / 6
			if ground and k % 3 == 1:
				Sprites._r(im, INK, x, y, 6, 9)
				Sprites._r(im, c[2], x + 1, y + 1, 4, 8)
				Sprites._r(im, c[4], x + 4, y + 5, 1, 1)
				continue
			Sprites._r(im, INK, x, y, 6, 6)
			Sprites._r(im, WINDOW if hash(Vector2i(k * 3, f + level)) % 3 else Color("8fb4de"), x + 1, y + 1, 4, 4)
			Sprites._r(im, Color(CURTAINS[(k + f) % 4]), x + 1, y + 1, 1, 4)
		if not ground:
			# A walkway along each floor.
			Sprites._r(im, INK, x0 + 1, y + 7, w - 2, 1)
			Sprites._r(im, snow if snow.a else c[1], x0 + 1, y + 6, w - 2, 1)
	for k in 3:
		Sprites._r(im, Color(CURTAINS[k]), x0 + w - 8 + k * 2, base - 9, 1, 9)
	return Sprites._tex(im)

## Rock pools of warm water in front of a bath house.
static func _pools(snow: Color, _shade: Color, level: int) -> Texture2D:
	var c: Array = PAINT.pools.map(func(hex: String) -> Color: return Color(hex))
	var wall := 9 + level * FLOOR
	var im := Sprites._new(56, wall + 32)
	var base := wall + 9
	Sprites._r(im, INK, 10, 8, 36, wall + 1)
	for i in wall:
		Sprites._r(im, c[0] if i % 3 else c[1], 11, 8 + i, 34, 1)
	for i in 6:
		Sprites._r(im, INK, 7 + i / 2, 7 - i, 42 - i / 2 * 2, 1)
		Sprites._r(im, snow if i > 1 and snow.a else c[2], 8 + i / 2, 7 - i, 40 - i / 2 * 2, 1)
	for f in level + 1:
		for x: int in ([14, 21, 30, 37] if f == level else [14, 21, 26, 31, 37]):
			Sprites._r(im, WINDOW, x, 10 + f * FLOOR, 4, 4)
	Sprites._r(im, INK, 26, base - 8, 5, 8)
	Sprites._r(im, c[4], 27, base - 7, 3, 7)
	# The pool, an oval ringed with stones and snow.
	for y in 22:
		for x in 56:
			var d := Vector2((x - 27.5) / 27.5, (y - 10.5) / 10.5).length()
			if d > 1.0:
				continue
			var stone := hash(Vector2i(x / 4, y / 3)) % 3
			var col: Color = Color("4fd3e8") if d < 0.62 else Color("35b4d1") if d < 0.76 else Color("2286a8") if d < 0.82 else [Color("948da3"), Color("6c667f"), Color("c3bdcc")][stone]
			if d > 0.95:
				col = Color("453f57") if y > 10 or not snow.a else snow
			im.set_pixel(x, base + y, col)
	return Sprites._tex(im)

## The tree in the square, with lights and a star.
static func _tree(snow: Color, shade: Color) -> Texture2D:
	var im := Sprites._new(31, 48)
	Sprites._r(im, shade, 4, 46, 24, 2)
	Sprites._r(im, Color("5b3a29"), 13, 40, 5, 7)
	for tier in 4:
		var top := 5 + tier * 8
		for i in 13:
			var half := mini(i / 2 + 1 + tier * 2, 14)
			Sprites._r(im, Color("14524a"), 15 - half, top + i, half * 2 + 1, 1)
			Sprites._r(im, Color("23806a"), 15 - half, top + i, half, 1)
			if i > 9 and snow.a:
				Sprites._r(im, snow, 15 - half, top + i, 3, 1)
				Sprites._r(im, Color("d6e4f7"), 15 + half - 3, top + i, 3, 1)
	Sprites._r(im, Color("ffd23f"), 14, 1, 3, 5)
	Sprites._r(im, Color("ffd23f"), 13, 2, 5, 2)
	return Sprites._tex(im)

## Where the lights hang on the tree, from its top left corner.
static func lights() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in 16:
		var y := 11 + k * 2
		var half := 1.0 + (y - 8) * 0.32
		out.append(Vector2(roundf(15 + sin(k * 2.4) * half), y))
	return out

## Timber up, no walls yet.
static func _frame() -> Texture2D:
	var im := Sprites._new(54, 36)
	var wood := Color("c98a4b")
	Sprites._r(im, Color("a08a5a"), 0, 32, 54, 4)
	for x: int in [3, 15, 27, 39, 49]:
		Sprites._r(im, INK, x - 1, 10, 4, 24)
		Sprites._r(im, wood, x, 10, 2, 24)
	for y: int in [9, 21]:
		Sprites._r(im, INK, 1, y - 1, 52, 4)
		Sprites._r(im, wood, 2, y, 50, 2)
	for i in 8:
		Sprites._r(im, wood, 4 + i * 3, 8 - i, 3, 1)
		Sprites._r(im, wood, 48 - i * 3, 8 - i, 3, 1)
	return Sprites._tex(im)

static func _bench() -> Texture2D:
	var im := Sprites._new(14, 6)
	Sprites._r(im, INK, 0, 0, 14, 5)
	Sprites._r(im, Color("b87343"), 1, 1, 12, 1)
	Sprites._r(im, Color("8a4f2d"), 1, 3, 12, 1)
	Sprites._r(im, INK, 1, 5, 1, 1)
	Sprites._r(im, INK, 12, 5, 1, 1)
	return Sprites._tex(im)

static func _lamp(snow: Color, _shade: Color) -> Texture2D:
	var im := Sprites._new(7, 22)
	Sprites._r(im, INK, 3, 5, 1, 16)
	Sprites._r(im, INK, 2, 20, 3, 2)
	Sprites._r(im, INK, 1, 0, 5, 6)
	Sprites._r(im, WINDOW, 2, 1, 3, 4)
	if snow.a:
		Sprites._r(im, snow, 1, 0, 5, 1)
	return Sprites._tex(im)

## Sky, far peaks, your mountain and the ground, in snow or in summer. VillageView.BACK says where it sits.
static func _backdrop(snowy: bool) -> Texture2D:
	var size: Vector2i = VillageView.BACK.size
	var off: Vector2i = VillageView.BACK.position
	var im := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var ground := 72 - off.y
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	const SKY := ["4a90e2", "5b9ce6", "73aeea", "8fc1ef", "b2d7f5"]
	for i in SKY.size():
		im.fill_rect(Rect2i(0, ground * i / 5, size.x, ground / 5 + 2), Color(SKY[i]))
	# Two ranges, far then near. Lit from the left, in the mountain's own snow tones.
	for range_ in 2:
		var tones: Array = [["dcebf9", "cfe2f5", "bcd6f0", "a9cdec"], ["ffffff", "eef4fd", "d6e4f7", "b4cbec"] if snowy else ["b4d56c", "98c25a", "7aa94c", "5d8c43"]][range_].map(func(hex: String) -> Color: return Color(hex))
		for x in size.x:
			var top := _ridge(x + off.x, range_)
			var slope := (_ridge(x + off.x + 3, range_) - _ridge(x + off.x - 3, range_)) / 6.0
			for y in range(maxi(0, int(top) - off.y), ground):
				var fold := sin((x + off.x) * 0.07 + (y - top) * 0.05 + range_ * 2.0) * 0.7
				var dark: float = 0.8 + slope * 1.6 + fold + (BAYER[(y % 4) * 4 + x % 4] / 16.0 - 0.5)
				var tone: Color = tones[clampi(roundi(dark), 0, 3)]
				if range_ and not snowy and y + off.y < -14.0 + fold * 9.0:
					# A few drifts last all summer near the top.
					tone = Color("ffffff" if dark < 1.0 else "d6e4f7") if fold > 0.25 else tone.lerp(Color("a2ae69"), 0.6)
				im.set_pixel(x, y, tone)
	var pines := CoverSprites.pines if snowy else CoverSprites.summer_pines
	# Woods on the lower slopes, thicker toward the bottom.
	for row in 9:
		for k in size.x / 7:
			var roll := absi(hash(Vector2i(k, row * 31))) % 100
			var x := k * 7 + absi(hash(Vector2i(row, k))) % 6
			if roll < 14 + row * 8 and absf(x + off.x - _piste(row)) > 15.0:
				var p := CoverSprites.pick(pines, roll % 3 == 0, maxi(0, 2 - row / 3), roll / 100.0)
				im.blend_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i(x, ground - 46 + row * 5 - p.get_height()))
	im.fill_rect(Rect2i(0, ground, size.x, size.y - ground), Color("f4f8fe" if snowy else "98c25a"))
	for x in size.x:
		if (x / 2) % 2 == 0:
			im.set_pixel(x, ground, Color("d6e4f7" if snowy else "7aa94c"))
	for k in 900:
		var h := absi(hash(k * 7919))
		im.fill_rect(Rect2i(h % size.x, ground + 3 + (h / size.x) % (size.y - ground - 4), 2 + k % 3, 1), Color("dfeaf8" if snowy else "86b354"))
	# Trodden streets, and the way between them.
	for s: float in VillageView.STREETS:
		_path(im, Rect2i(0, int(s) - off.y - 3, size.x, 14), snowy)
	_path(im, Rect2i(188 - off.x, int(VillageView.STREETS[0]) - off.y, 64, int(VillageView.STREETS[1] - VillageView.STREETS[0]) + 4), snowy)
	# A few pines in front, below the last street.
	for k in 46:
		var h := absi(hash(k * 6151))
		var p := CoverSprites.pick(pines, false, 0, (h % 100) / 100.0)
		im.blend_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i(h % size.x, 226 - off.y + k * 2 - p.get_height()))
	return Sprites._tex(im)

static func _path(im: Image, r: Rect2i, snowy: bool) -> void:
	im.fill_rect(r, Color("dde8f6" if snowy else "d9c79a"))
	for k in r.size.x * r.size.y / 26:
		var h := absi(hash(Vector2i(k, r.position.y)))
		im.fill_rect(Rect2i(r.position.x + h % r.size.x, r.position.y + (h / 1000) % r.size.y, 2, 1), Color("c5d6ec" if snowy else "bda877") if k % 3 else Color.WHITE if snowy else Color("ebdcb4"))

static func _ridge(x: float, range_: int) -> float:
	if range_ == 0:
		return 4.0 + sin(x * 0.013 + 1.0) * 16.0 + absf(sin(x * 0.031)) * -14.0 + sin(x * 0.11) * 2.0
	return 22.0 - 62.0 * exp(-pow((x - 300.0) / 95.0, 2.0)) - 30.0 * exp(-pow((x - 80.0) / 70.0, 2.0)) + sin(x * 0.06) * 5.0 + sin(x * 0.17) * 1.6

## The middle of the open run on the slope behind, by row of trees.
static func _piste(row: int) -> float:
	return 268.0 - row * 5.0 + sin(row * 0.9) * 8.0
