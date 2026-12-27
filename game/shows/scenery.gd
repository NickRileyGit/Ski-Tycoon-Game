class_name Scenery
extends RefCounted
## Paints the still parts of the event shows: skies, ranges, woods and grandstands. It takes a moment,
## so it runs away from the main thread and hands back images, not textures.

const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const DAY := ["4a90e2", "73aeea", "9cc9f1", "cfe6f8"]
const SUNSET := ["3b3a78", "7a4a94", "c8627f", "f29a5c", "ffd08a"]
const DUSK := ["141735", "232a5e", "3c4f94", "6a78b8", "b08ab4"]
const NIGHT := ["0b0d24", "10132e", "171b42", "232a5e", "34407e"]
const NEON := ["0d0820", "1a0f38", "321655", "5a1f74", "8c2f86"]

## A sky from top to bottom, dithered between its colours. stars is how many.
static func sky(cols: Array, wide := 520, tall := 220, stars := 0) -> Image:
	var im := Sprites._new(wide, tall)
	var c := cols.map(func(hex: String) -> Color: return Color(hex))
	for y in tall:
		var at := y / float(tall) * (c.size() - 1)
		var i := int(at)
		im.fill_rect(Rect2i(0, y, wide, 1), c[i])
		var next: Color = c[mini(i + 1, c.size() - 1)]
		for x in range(wide):
			if (at - i) * 16.0 > BAYER[(y % 4) * 4 + x % 4] + 0.5:
				im.set_pixel(x, y, next)
	for i in stars:
		var x := int(Stage.dice(i, 61) * wide)
		var y := int(pow(Stage.dice(i, 62), 1.4) * tall * 0.7)
		im.set_pixel(x, y, Color(1, 1, 1).lerp(c[1], Stage.dice(i, 63) * 0.7))
		if i % 11 == 0:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var p := Vector2i(x, y) + d
				if p.x >= 0 and p.x < wide and p.y >= 0 and p.y < tall:
					im.set_pixelv(p, Color("8fa4d8"))
	return im

## A range of mountains, lit from the left. tones run from bright to dark. Its two ends meet, so it can repeat.
static func range_of(wide: int, tall: int, rough: float, tones: Array, seed_value: int, sharp := 1.0) -> Image:
	var im := Sprites._new(wide, tall)
	var c := tones.map(func(hex: String) -> Color: return Color(hex))
	var line := PackedFloat32Array()
	for x in wide:
		var a := x / float(wide) * TAU
		var h := 0.0
		for k in 5:
			var n := [2, 3, 5, 9, 17][k] as int
			h += pow(absf(sin(a * n / 2.0 + Stage.dice(k, seed_value) * TAU)), sharp) * [1.0, 0.7, 0.4, 0.2, 0.1][k] if n % 2 == 0 else (0.5 + 0.5 * sin(a * n + Stage.dice(k, seed_value) * TAU)) * [1.0, 0.7, 0.4, 0.2, 0.1][k]
		line.append(tall - 4 - h / 2.4 * rough * (tall - 6))
	for x in wide:
		var slope := (line[(x + 3) % wide] - line[posmod(x - 3, wide)]) / 6.0
		for y in range(maxi(0, int(line[x])), tall):
			var deep := y - line[x]
			var a := x / float(wide) * TAU
			var fold := sin(a * 11.0 + deep * 0.09 + seed_value) * 0.7 + sin(a * 29.0 - deep * 0.13) * 0.4
			var dark: float = 1.1 + slope * 1.3 + fold + deep / tall * 0.6 + (BAYER[(y % 4) * 4 + x % 4] / 16.0 - 0.5)
			im.set_pixel(x, y, c[clampi(roundi(dark), 0, c.size() - 1)])
	return im

## A row of pines that can repeat. tones: bright side, dark side, snow, trunk.
static func pines(wide: int, tall: int, tones: Array, seed_value: int, gap := 11) -> Image:
	var im := Sprites._new(wide, tall)
	var c := tones.map(func(hex: String) -> Color: return Color(hex))
	for pass_ in 2:
		for i in wide / gap:
			if i % 2 == pass_:
				continue
			var h := int(tall * (0.55 + 0.42 * Stage.dice(i, seed_value)))
			var mid := i * gap + int(Stage.dice(i, seed_value + 1) * gap)
			var half_at := func(y: int) -> int: return 1 + int((y % 9) * 0.55 + y * 0.17)
			for y in h:
				var half: int = half_at.call(y)
				for x in range(-half, half + 1):
					var col: Color = c[0] if x < 0 else c[1]
					if y % 9 < 3 and x < half - 2 and (x + y) % 5 != 0:
						col = c[2] if x < 0 else c[2].lerp(c[1], 0.45)
					im.set_pixel(posmod(mid + x, wide), tall - h - 2 + y, col)
			for x in [0, 1]:
				im.set_pixel(posmod(mid + x, wide), tall - 1, c[3])
				im.set_pixel(posmod(mid + x, wide), tall - 2, c[3])
	return im

## Rows of tiny people, packed. Two of these with different numbers make the crowd move.
static func stand(wide: int, rows: int, seat: String, dim: float, seed_value: int, move: int) -> Image:
	const HATS := ["e8413a", "ffd23f", "2b6fdb", "ffffff", "35b35a", "ff7a2f", "7a4fd0", "4fd3e8", "e86fa8"]
	var im := Sprites._new(wide, rows * 7 + 6)
	var ink := Sprites.INK
	for r in rows:
		var y := 5 + r * 7
		im.fill_rect(Rect2i(0, y + 1, wide, 7), Color(seat).darkened(0.12 * (r % 2)))
		for i in wide / 5:
			var d := Stage.dice(i, seed_value + r)
			if d < 0.05:
				continue
			var hop := int(Stage.dice(i, seed_value + r + 100 + move * 31) * 2.4)
			var x := i * 5 + (r % 2) * 2
			var col := Color(HATS[int(d * 97.0) % 9]).darkened(dim)
			var coat := Color(HATS[int(d * 991.0) % 9]).darkened(dim + 0.15)
			var skin := Figure.SKIN.darkened(dim)
			for part: Array in [[0, 3, 4, 4, coat], [1, 0, 2, 1, col], [1, 1, 2, 2, skin]]:
				im.fill_rect(Rect2i(posmod(x + part[0], wide - 4), y - 2 - hop + part[1], part[2], part[3]), part[4])
			if hop == 2 and d > 0.4:
				im.fill_rect(Rect2i(posmod(x - 1, wide - 4), y - 5, 1, 4), coat)
				im.fill_rect(Rect2i(posmod(x + 4, wide - 4), y - 5, 1, 4), coat)
	im.fill_rect(Rect2i(0, rows * 7 + 5, wide, 1), ink)
	return im

## The five rings, one image each and all the same size, linked through one another.
## The middle one is black, which needs a lighter color against a night sky.
## They stand for the Olympics here and in the village, so a made-up emblem only has to replace this.
static func rings(r: float, thick: float, edge: Color, middle := "3a3f5e") -> Array[Image]:
	var cols := ["2b6fdb", middle, "e8413a", "ffd23f", "35b35a"]
	var gap := r * 1.12 + thick * 0.4
	var pad := r + thick / 2.0 + 2.0
	var mids: Array[Vector2] = [Vector2(pad, pad), Vector2(pad + gap * 2.0, pad), Vector2(pad + gap * 4.0, pad), Vector2(pad + gap, pad + r), Vector2(pad + gap * 3.0, pad + r)]
	var out: Array[Image] = []
	for i in 5:
		out.append(Sprites._new(ceili(pad * 2.0 + gap * 4.0), ceili(pad * 2.0 + r)))
	for y in out[0].get_height():
		for x in out[0].get_width():
			var p := Vector2(x + 0.5, y + 0.5)
			for i in 5:
				var d := absf(p.distance_to(mids[i]) - r)
				if d > thick / 2.0 + 1.0:
					continue
				# Where two cross, the upper ring is in front at one place and behind at the other.
				var under := false
				for j in 5:
					if (i < 3) != (j < 3) and absf(p.distance_to(mids[j]) - r) <= thick / 2.0 + 1.0:
						var high := p.y < pad + r * 0.5
						under = high if i < 3 else not high
				if not under:
					out[i].set_pixel(x, y, Color(cols[i]) if d <= thick / 2.0 else edge)
	return out
