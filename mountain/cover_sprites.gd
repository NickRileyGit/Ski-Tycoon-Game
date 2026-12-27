class_name CoverSprites
## Small pixel pictures, drawn in code: pines, aspens and boulders. Each comes
## in sunlit and shaded versions, and four steps of distance haze. The summer ones have
## the same sizes in the same order, without the snow.

const HAZE := Color("#b9d8f2")
const HAZE_STEPS := 4

const BOULDERS := [
	["..ww...", ".wwwl..", "wllmmd.", "lmmmddk", ".kkkkk."],
	["...www....", "..wwwwl...", ".wwllmmd..", "wllmmmmdd.", "lmmmmdmddk", "lmmddmmddk", ".kkkkkkkk."],
	["....wwww......", "...wwwwwwl....", "..wwwlllmmd...", ".wwllmmmmmdd..", "wllmmmmdmmmdd.", "lmmmmmddmmmddk", "lmmmdmmmmddddk", "lmmddmmmdddddk", ".kkkkkkkkkkkk."],
]
const BOULDER_COLORS := {"w": "#f4f9ff", "l": "#c3bdcc", "m": "#948da3", "d": "#6c667f", "k": "#453f57"}

const SUMMER_BOULDER_COLORS := {"w": "#dcd6e0", "l": "#b9b2c2", "m": "#948da3", "d": "#6c667f", "k": "#3f4a3c"}

static var pines := _make_set(_draw_pines.bind(["#14524a", "#23806a", "#f4f9ff", "#5b3a29"]))
static var aspens := _make_set(_draw_aspens.bind(["#8a7566", "#b8a99c", "#e4dcd4"]))
static var boulders := _make_set(_draw_boulders.bind(BOULDER_COLORS))
static var summer_pines := _make_set(_draw_pines.bind(["#1a5638", "#2c7d47", "#43995a", "#5b3a29"]))
static var summer_aspens := _make_set(_draw_leafy_aspens)
static var summer_boulders := _make_set(_draw_boulders.bind(SUMMER_BOULDER_COLORS))


## Pick from one of the sets above. roll is 0 to 1.
static func pick(from: Array, shaded: bool, haze: int, roll: float) -> Image:
	var choices: Array = from[(HAZE_STEPS if shaded else 0) + haze]
	return choices[int(roll * choices.size())]


static func _make_set(draw: Callable) -> Array:
	var out := []
	for shaded: bool in [false, true]:
		for haze in HAZE_STEPS:
			out.append(draw.call(shaded, haze))
	return out


static func _tint(hex: String, shaded: bool, haze: int) -> Color:
	var c := Color(hex)
	if shaded:
		c = Color(c.r * 0.62, c.g * 0.72, c.b * 0.9)
	return c.lerp(HAZE, haze * 0.13)


static func _draw_pines(shaded: bool, haze: int, colors: Array) -> Array:
	var c := colors.map(_tint.bind(shaded, haze))
	return [_pine(7, 10, c), _pine(7, 12, c), _pine(9, 14, c)]


static func _draw_aspens(shaded: bool, haze: int, colors: Array) -> Array:
	var c := colors.map(_tint.bind(shaded, haze))
	return [_aspen(10, c), _aspen(12, c)]


static func _draw_leafy_aspens(shaded: bool, haze: int) -> Array:
	var c := ["#d9d2bd", "#5f9e35", "#8cc64a", "#467c2c"].map(_tint.bind(shaded, haze))
	return [_leafy_aspen(10, c), _leafy_aspen(12, c)]


static func _draw_boulders(shaded: bool, haze: int, colors: Dictionary) -> Array:
	var out := []
	for rows: Array in BOULDERS:
		var img := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] != ".":
					img.set_pixel(x, y, _tint(colors[rows[y][x]], shaded, haze))
		out.append(img)
	return out


static func _pine(width: int, height: int, c: Array) -> Image:
	var img := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var middle := width / 2
	var tiers := 3 if height > 11 else 2
	var tier_height := float(height - 2) / tiers
	img.fill_rect(Rect2i(middle, height - 2, 1, 2), c[3])
	for tier in tiers:
		for y in ceili(tier_height):
			var r := mini(middle, roundi((tier * 0.55 + y / tier_height * 1.1 + 0.2) * middle / (tiers * 0.55 + 0.5)))
			var top := floori(tier * tier_height + y)
			img.fill_rect(Rect2i(middle - r, top, r * 2 + 1, 1), c[0])
			if r > 0:
				img.fill_rect(Rect2i(middle - r, top, r, 1), c[1])
			if y < tier_height * 0.35:
				img.fill_rect(Rect2i(middle - r, top, maxi(1, r), 1), c[2])
	return img


static func _aspen(height: int, c: Array) -> Image:
	var img := Image.create_empty(7, height, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(1, 1, 5, height - 6), c[1])
	for y in height - 4:
		for x in range(y % 2, 7, 2):
			img.set_pixel(x, y, c[1] if y % 3 else c[2])
	img.fill_rect(Rect2i(3, 2, 1, height - 2), c[0])
	return img


## A round crown, lit from the left, on a pale trunk.
static func _leafy_aspen(height: int, c: Array) -> Image:
	var img := Image.create_empty(7, height, false, Image.FORMAT_RGBA8)
	var crown := height - 3
	img.fill_rect(Rect2i(3, crown, 1, 3), c[0])
	for y in crown:
		var half := 1 if y == 0 or y == crown - 1 else 2 if y == 1 or y == crown - 2 else 3
		img.fill_rect(Rect2i(3 - half, y, half * 2 + 1, 1), c[1])
		img.fill_rect(Rect2i(4, y, half, 1), c[3])
		for x in range(3 - half + y % 2, 4, 2):
			img.set_pixel(x, y, c[2])
	return img
