class_name ParkArt
extends RefCounted
## Pixel pictures for the inside of a terrain park, drawn in code: the slope and everything that goes on it.
## You look up the hill, so riders come toward you.

const INK := Sprites.INK
const HEAD := 26             ## px a picture may stick up above its place
const DYE := Color("2b6fdb") ## the blue lines painted on snow so riders can see an edge
## Snow from bright to deep shade, and the same shapes under grass.
const SNOW := ["ffffff", "eef4fd", "d6e4f7", "b4cbec", "8fabd4", "6d8bbd"]
const GRASS := ["c6e384", "b0d46c", "97c25a", "7aa94c", "5d8c43", "487237"]
const LETTERS := {"B": ["##.", "#.#", "##.", "#.#", "##."], "I": ["#", "#", "#", "#", "#"], "G": [".##", "#..", "#.#", "#.#", ".##"],
	"A": [".#.", "#.#", "###", "#.#", "#.#"], "R": ["##.", "#.#", "##.", "#.#", "#.#"]}

static var features := {}            ## kind -> its picture. Sprites.dressed has the summer one
static var backdrop: Texture2D
static var summer_backdrop: Texture2D
static var fence: Texture2D
static var lights: Texture2D
static var hut: Texture2D
static var judges: Texture2D

static func load_all() -> void:
	if backdrop:
		return
	VillageArt.load_all()
	for kind: String in Balance.FEATURES:
		features[kind] = _feature(kind, SNOW)
		Sprites._summer[features[kind]] = _feature(kind, GRASS)
	backdrop = _backdrop(true)
	summer_backdrop = _backdrop(false)
	fence = _fence()
	lights = _lights()
	hut = _hut()
	judges = _judges()

static func _feature(kind: String, tones: Array) -> Texture2D:
	var im := Sprites._new(int(ParkView.LANE), Balance.FEATURES[kind].rows * int(ParkView.ROW) + HEAD)
	var c := tones.map(func(hex: String) -> Color: return Color(hex))
	match kind:
		"box": _slide(im, c, 7, [Color("ff7a2f"), Color("ffb02e")], 0.0)
		"rail": _slide(im, c, 3, [Color("e8413a"), Color("ff8a7a")], 0.0)
		"rainbow": _slide(im, c, 5, [Color("e8413a"), Color("ffd23f"), Color("7a4fd0")], ParkRiders.ARCH.rainbow)
		"stairs": _stairs(im, c)
		"kicker": _jump(im, c, 26, 16, 6, 30)
		"table": _jump(im, c, 38, 15, 9, 31)
		"jump": _jump(im, c, 52, 12, 14, 32)
		"halfpipe": _pipe(im, c, 66, 10)
		"superpipe": _pipe(im, c, 88, 16)
		"bigair": _big_air(im, c)
	return Sprites._tex(im)

## A ramp up to a lip, the drop below it, and a landing further down. lip and land are px from the top of the place.
static func _jump(im: Image, c: Array, wide: int, lip: int, drop: int, land: int) -> void:
	var mid := im.get_width() / 2
	for y in lip + 1:
		var w := roundi(lerpf(wide * 0.72, wide, y / float(lip)))
		var tone: Color = c[2] if y < lip * 0.35 else c[1] if y < lip * 0.7 else c[0]
		Sprites._r(im, tone, mid - w / 2, HEAD + y, w, 1)
		Sprites._r(im, c[4], mid + w / 2 - 1, HEAD + y, 2, 1)
		Sprites._r(im, c[3], mid - w / 2 - 1, HEAD + y, 1, 1)
	Sprites._r(im, _dye(c), mid - wide / 2, HEAD + lip, wide, 2)
	for y in drop:
		var w := wide - 2 * (y / 5)
		Sprites._r(im, c[4] if y < drop * 0.6 else c[5], mid - w / 2, HEAD + lip + 2 + y, w, 1)
		for x in range(mid - w / 2 + 3 + (y % 2) * 3, mid + w / 2 - 2, 7):
			Sprites._r(im, c[3], x, HEAD + lip + 2 + y, 2, 1)
	Sprites._r(im, c[3], mid - wide / 2 + 3, HEAD + lip + 2 + drop, wide - 4, 1)
	_landing(im, c, wide + 6, HEAD + land, im.get_height() - HEAD - land)

static func _landing(im: Image, c: Array, wide: int, y0: int, long: int) -> void:
	var mid := im.get_width() / 2
	for y in long:
		var w := wide + y / 2
		Sprites._r(im, c[0] if y < long * 0.45 else c[1], mid - w / 2, y0 + y, w, 1)
		Sprites._r(im, c[3], mid - w / 2 - 1, y0 + y, 2, 1)
		Sprites._r(im, c[4], mid + w / 2 - 1, y0 + y, 2, 1)
		if y % 4 < 2:
			for side: int in [-1, 1]:
				Sprites._r(im, _dye(c), mid + side * (w / 2 - 4), y0 + y, 1, 1)
	Sprites._r(im, c[3], mid - wide / 2 + 1, y0 - 1, wide - 2, 1)
	Sprites._r(im, c[3], mid - wide / 2, y0 + long - 1, wide + long / 2, 1)

## A bar to slide along on two legs. arch lifts its middle and turns it side on.
static func _slide(im: Image, c: Array, thick: int, paint: Array, arch: float) -> void:
	var mid := Vector2(im.get_width() / 2.0, HEAD)
	# An arch is thick from top to bottom, a straight bar from side to side.
	var size := Vector2i(1, thick) if arch else Vector2i(thick, 1)
	for i in 121:
		var ground := ParkRiders.on_slide(i / 120.0, 0.0, arch > 0.0) + mid
		Sprites._r(im, c[3], roundi(ground.x) - size.x / 2 + 3, roundi(ground.y) + 6, size.x + 1, 1 if not arch else 2)
	for u: float in ([0.03, 0.28, 0.72, 0.97] if arch else [0.08, 0.92]):
		var p := ParkRiders.on_slide(u, arch) + mid
		Sprites._r(im, INK, roundi(p.x), roundi(p.y), 1, roundi(ParkRiders.on_slide(u, 0.0, arch > 0.0).y + mid.y - p.y) + 7)
	for pass_ in 2:
		for i in 121:
			var p := ParkRiders.on_slide(i / 120.0, arch) + mid
			var at := Vector2i(roundi(p.x) - size.x / 2, roundi(p.y))
			if pass_ == 0:
				Sprites._r(im, INK, at.x - 1, at.y - 1, size.x + 2, size.y + 2)
				continue
			for k in thick:
				Sprites._r(im, paint[k * paint.size() / thick], at.x + (0 if arch else k), at.y + (k if arch else 0), 1, 1)

static func _stairs(im: Image, c: Array) -> void:
	var mid := im.get_width() / 2
	Sprites._r(im, c[0], mid - 24, HEAD + 1, 48, 6)
	Sprites._r(im, c[3], mid - 24, HEAD + 6, 48, 1)
	for k in 6:
		var y := HEAD + 7 + k * 4
		Sprites._r(im, INK, mid - 21, y, 42, 4)
		Sprites._r(im, Color("c3c8da"), mid - 20, y, 40, 2)
		Sprites._r(im, Color("6d7391"), mid - 20, y + 2, 40, 2)
	Sprites._r(im, c[4], mid - 20, HEAD + 31, 43, 2)
	for x: int in [-20, 0, 19]:
		var paint := Color("e8413a") if x == 0 else Color("3b4164")
		for k in [0, 13, 26]:
			Sprites._r(im, INK, mid + x, HEAD + 1 + k, 1, 7)
		Sprites._r(im, INK, mid + x - 1, HEAD, 3, 28)
		Sprites._r(im, paint, mid + x, HEAD, 1, 28)

## Two curved walls of snow with a flat bottom. The near end is cut off square, so you see how deep it is.
static func _pipe(im: Image, c: Array, wide: int, deep: int) -> void:
	var mid := im.get_width() / 2
	var half := wide / 2
	var deck := 7
	var long := im.get_height() - HEAD - deep - 3
	for y in long:
		for x in range(-half - deck, half + deck + 1):
			var u := absf(x) / half
			var tone := 1.0
			if u > 1.0:
				tone = 0.0
			elif u > 0.42:
				# Light comes from the left, so the left wall is in shade.
				var bend := (u - 0.42) / 0.58
				tone = 1.4 + bend * 3.6 if x < 0 else 1.2 + bend * 1.7
			tone += (_dither(x, y) - 0.5) * 0.8
			im.set_pixel(mid + x, HEAD + y, c[clampi(roundi(tone), 0, 5)])
		for side: int in [-1, 1]:
			Sprites._r(im, _dye(c), mid + side * half, HEAD + y, 1, 1)
			Sprites._r(im, c[3], mid + side * (half + deck), HEAD + y, 1, 1)
	for x in range(-half - deck, half + deck + 1):
		var bend := clampf((absf(x) / half - 0.42) / 0.58, 0.0, 1.0)
		var h := roundi(deep * (1.0 - sqrt(1.0 - bend * bend)))
		if h > 0:
			Sprites._r(im, c[4], mid + x, HEAD + long + (deep - h if absf(x) < half else 0), 1, h if absf(x) < half else deep)
			Sprites._r(im, c[5], mid + x, HEAD + long + deep - 1, 1, 2)
		if absf(x) < half:
			# The floor and walls carry on down to where the cut meets the ground.
			for y in deep - h:
				im.set_pixel(mid + x, HEAD + long + y, c[1] if bend == 0.0 else c[clampi(roundi((1.4 + bend * 3.6) if x < 0 else (1.2 + bend * 1.7)), 0, 5)])
	for side: int in [-1, 1]:
		for y in range(6, long, 26):
			Sprites._r(im, INK, mid + side * (half + deck - 2), HEAD + y - 9, 1, 10)
			Sprites._r(im, Color("ff7a2f") if (y / 26) % 2 else Color("ffd23f"), mid + side * (half + deck - 2) + (1 if side > 0 else -4), HEAD + y - 9, 4, 4)

## Painted lines go with the snow.
static func _dye(c: Array) -> Color:
	return DYE if c[0] == Color.WHITE else c[0]

static func _dither(x: int, y: int) -> float:
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	return BAYER[posmod(y, 4) * 4 + posmod(x, 4)] / 16.0

## A start hut on scaffolding, a steep run-in, a wall with the name on it and a wide landing.
static func _big_air(im: Image, c: Array) -> void:
	var mid := im.get_width() / 2
	var lip := 52
	for y in range(8, lip + 18):
		# Scaffolding fills in both sides of the run-in.
		var out := 14 + (y - 8) / 4
		for side: int in [-1, 1]:
			Sprites._r(im, INK, mid + side * out, HEAD + y, 1, 1)
			if y % 9 == 0:
				Sprites._r(im, INK, mid + (side * out if side < 0 else 11), HEAD + y, out - 10, 1)
			im.set_pixel(mid + side * (11 + (y * 2) % (out - 10)), HEAD + y, Color("50557a"))
	for y in range(4, lip):
		Sprites._r(im, INK, mid - 13, HEAD + y, 27, 1)
		Sprites._r(im, c[1] if y % 6 < 3 else c[0], mid - 12, HEAD + y, 25, 1)
		Sprites._r(im, c[3], mid + 10, HEAD + y, 3, 1)
	Sprites._r(im, _dye(c), mid - 14, HEAD + lip, 29, 2)
	Sprites._r(im, INK, mid - 20, HEAD + lip + 2, 41, 18)
	Sprites._r(im, Color("c8322a"), mid - 19, HEAD + lip + 3, 39, 15)
	Sprites._r(im, Color("ffd23f"), mid - 19, HEAD + lip + 3, 39, 1)
	var x := mid - 13
	for letter in "BIG AIR":
		if letter == " ":
			x += 3
			continue
		var rows: Array = LETTERS[letter]
		for j in 5:
			for i in rows[j].length():
				if rows[j][i] == "#":
					Sprites._r(im, Color.WHITE, x + i, HEAD + lip + 8 + j, 1, 1)
		x += rows[0].length() + 1
	Sprites._r(im, c[4], mid - 19, HEAD + lip + 20, 42, 2)
	# The start hut.
	Sprites._r(im, INK, mid - 17, HEAD - 14, 35, 19)
	Sprites._r(im, Color("27406f"), mid - 16, HEAD - 13, 33, 17)
	Sprites._r(im, INK, mid - 9, HEAD - 6, 19, 11)
	Sprites._r(im, Color("ffe9a8"), mid - 8, HEAD - 5, 17, 5)
	Sprites._r(im, INK, mid - 20, HEAD - 18, 41, 5)
	Sprites._r(im, c[0] if c[0] == Color.WHITE else Color("a9afc8"), mid - 19, HEAD - 18, 39, 3)
	for k: int in [-19, 18]:
		Sprites._r(im, INK, mid + k, HEAD - 25, 1, 8)
		Sprites._r(im, Color("e8413a"), mid + k + 1, HEAD - 25, 5, 3)
	_landing(im, c, 64, HEAD + 92, im.get_height() - HEAD - 93)

## Orange netting along the edge.
static func _fence() -> Texture2D:
	var im := Sprites._new(3, 16)
	Sprites._r(im, INK, 1, 0, 1, 16)
	Sprites._r(im, Color("ff7a2f"), 0, 1, 3, 4)
	return Sprites._tex(im)

static func _lights() -> Texture2D:
	var im := Sprites._new(17, 44)
	Sprites._r(im, INK, 8, 8, 2, 36)
	Sprites._r(im, INK, 0, 0, 17, 9)
	for k in 3:
		Sprites._r(im, Color("fff3c4"), 1 + k * 5, 1, 4, 3)
		Sprites._r(im, Color("ffd76a"), 1 + k * 5, 5, 4, 3)
	return Sprites._tex(im)

## The park crew's hut, with speakers.
static func _hut() -> Texture2D:
	var im := Sprites._new(30, 24)
	Sprites._r(im, INK, 5, 6, 20, 17)
	Sprites._r(im, Color("2b8f88"), 6, 7, 18, 15)
	Sprites._r(im, INK, 8, 9, 14, 7)
	Sprites._r(im, Color("ffe9a8"), 9, 10, 12, 5)
	Sprites._r(im, INK, 3, 2, 24, 5)
	Sprites._r(im, Color("ffd23f"), 4, 3, 22, 3)
	for x: int in [0, 25]:
		Sprites._r(im, INK, x, 12, 5, 11)
		Sprites._r(im, Color("8a90ac"), x + 1, 14, 3, 3)
		Sprites._r(im, Color("8a90ac"), x + 1, 18, 3, 3)
	return Sprites._tex(im)

static func _judges() -> Texture2D:
	var im := Sprites._new(32, 26)
	Sprites._r(im, INK, 2, 8, 28, 17)
	Sprites._r(im, Color("7a4fd0"), 3, 17, 26, 7)
	Sprites._r(im, Color("ffe9a8"), 3, 9, 26, 7)
	for k in 3:
		im.blit_rect(VillageArt.walkers[k * 4 + 2].get_image(), Rect2i(1, 0, 5, 6), Vector2i(5 + k * 8, 10))
	Sprites._r(im, INK, 0, 4, 32, 5)
	Sprites._r(im, Color.WHITE, 1, 4, 30, 3)
	return Sprites._tex(im)

## Sky, far peaks, the groomed slope and the woods either side, in snow or in summer. ParkView.BACK says where it sits.
static func _backdrop(snowy: bool) -> Texture2D:
	var size: Vector2i = ParkView.BACK.size
	var off: Vector2i = ParkView.BACK.position
	var im := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var c := (SNOW if snowy else GRASS).map(func(hex: String) -> Color: return Color(hex))
	const SKY := ["4a90e2", "5b9ce6", "73aeea", "8fc1ef", "b2d7f5"]
	var brow := 24 - off.y     # where the slope comes over the hill
	for i in SKY.size():
		im.fill_rect(Rect2i(0, brow * i / 5, size.x, brow / 5 + 14), Color(SKY[i]))
	const FAR := ["dcebf9", "cfe2f5", "bcd6f0", "a9cdec"]
	for x in size.x:
		var peak := VillageArt._ridge(x + off.x + 90, 0) - 22.0 + 12.0 * sin(x * 0.021)
		var slope := (VillageArt._ridge(x + off.x + 93, 0) - VillageArt._ridge(x + off.x + 87, 0)) / 6.0
		var edge := brow + roundi(5.0 * cos((x + off.x - 220) * 0.006) * -1.0 + 5.0)
		for y in range(maxi(0, int(peak) - off.y), edge):
			im.set_pixel(x, y, Color(FAR[clampi(roundi(1.0 + slope * 2.0 + sin(x * 0.08 + y * 0.06) * 0.7 + _dither(x, y) - 0.5), 0, 3)]))
		for y in range(edge, size.y):
			var out := maxf(-(x + off.x) - 4.0, x + off.x - 444.0)
			var tone := 1.0 + _dither(x, y) - 0.6
			if out > 0.0:
				# Rougher ground off the side of the park.
				tone += 0.5 + sin(x * 0.09 + y * 0.05) * 0.6
			elif (x + off.x) % 4 == 0:
				tone = 1.9 if y % 5 else 1.0     # Lines from the groomer.
			im.set_pixel(x, y, c[clampi(roundi(tone), 0, 3)])
	var pines := CoverSprites.pines if snowy else CoverSprites.summer_pines
	for row in range(0, 90):
		var y := brow + 4 + row * 4
		for k in 22:
			for side: int in [-1, 1]:
				var h := absi(hash(Vector3i(row, k, side)))
				var out := 40 + k * 11 + h % 9 - (26 if row < 3 else 0)
				var x := (0 - out if side < 0 else 440 + out) - off.x
				if h % 100 < 34 and x > 0 and x < size.x - 9:
					var p := CoverSprites.pick(pines, side < 0 and h % 3 == 0, 1 if row < 6 else 0, (h / 100 % 100) / 100.0)
					im.blend_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i(x, y - p.get_height()))
	return Sprites._tex(im)
