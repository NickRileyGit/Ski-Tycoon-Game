class_name Stage
extends Control
## Where the event shows are drawn. The picture is 200 art px tall, with 0, 0 in the middle, and is drawn again
## from scratch every frame. Everything moves by fractions of an art pixel, so it glides, but keeps its big square pixels.
## Nothing here remembers anything: what you see depends only on the time, so a show always plays the same way.

const TALL := 200.0          ## of a show. The evening sky over the resort has smaller pixels
const CELL := 96             ## px for each figure
const CELLS := 8             ## figures in a row of the hidden sheet they are drawn on
enum { FAR, SHINE, NEAR, GLARE, WORDS }   ## from back to front. SHINE and GLARE add light

const CLOTH := [["e8413a", "ffffff", "2b6fdb"], ["ffd23f", "35b35a", "e8413a"], ["2b6fdb", "ffd23f", "2b6fdb"], ["ffffff", "e8413a", "ffffff"],
	["35b35a", "ffffff", "ff7a2f"], ["1b1f3a", "e8413a", "ffd23f"], ["4fd3e8", "ffffff", "4fd3e8"], ["7a4fd0", "ffffff", "ffd23f"], ["ffffff", "2b6fdb", "e8413a"]]
const SPARKS := ["ffd23f", "ff5a4f", "4fd3e8", "a6ff3f", "ff7ac0", "ffffff", "ff9d2e", "8c9bff"]

static var fans: Array[Texture2D] = []      ## for each outfit: arms down, then arms up
static var heads: Array[Texture2D] = []     ## dark ones right in front of us, the same way
static var _halo: Texture2D

var cam := Vector2.ZERO
var zoom := 1.0
var tall := TALL
var scale_by := 4.0          ## screen points for each art px
var c: RID                   ## what is being drawn on
var left := 0.0              ## what shows at the depth being drawn
var right := 0.0
var top := 0.0
var bottom := 0.0
var _layers: Array[Node2D] = []
var _sheet := SubViewport.new()
var _people := Node2D.new()
var _used := 0

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.size = Vector2i(CELL * CELLS, CELL * 5)
	_sheet.transparent_bg = true
	_sheet.disable_3d = true
	_sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sheet)
	_sheet.add_child(_people)
	for i in 5:
		var n := Node2D.new()
		n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if i in [SHINE, GLARE]:
			n.material = CanvasItemMaterial.new()
			n.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_layers.append(n)
		add_child(n)
	if fans.is_empty():
		for p: Array in Sprites.OUTFITS:
			for up in 2:
				fans.append(_fan(p, up == 1))
				heads.append(_head(up == 1, fans.size()))
		_halo = _make_halo()

## For a sky with nobody in it: the hidden sheet needn't be drawn.
func hide_people() -> void:
	_sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED

func begin() -> void:
	scale_by = maxf(0.5, floorf(size.y / tall * 2.0) / 2.0)
	for n in _layers:
		n.position = (size / 2.0).round()
		n.scale = Vector2.ONE * scale_by
		RenderingServer.canvas_item_clear(n.get_canvas_item())
	RenderingServer.canvas_item_clear(_people.get_canvas_item())
	_used = 0

## Everything after this goes on that layer. depth 1 moves with the camera, 0 stays put like the sky.
func on(layer: int, depth := 1.0) -> void:
	c = _layers[layer].get_canvas_item()
	var z := lerpf(1.0, zoom, minf(depth, 1.0)) if depth <= 1.0 else zoom * lerpf(1.0, depth, 0.3)
	var at := cam * depth
	RenderingServer.canvas_item_add_set_transform(c, Transform2D(0.0, Vector2.ONE * z, 0.0, -at * z))
	var half := size / scale_by / 2.0 / z
	left = at.x - half.x - 1.0
	right = at.x + half.x + 1.0
	top = at.y - half.y - 1.0
	bottom = at.y + half.y + 1.0

# ---------------------------------------------------------------- shapes

func rect(x: float, y: float, w: float, h: float, col: Color) -> void:
	RenderingServer.canvas_item_add_rect(c, Rect2(x, y, w, h), col)

## A block with an ink outline.
func block(x: float, y: float, w: float, h: float, col: Color) -> void:
	rect(x - 1, y - 1, w + 2, h + 2, Sprites.INK)
	rect(x, y, w, h, col)

func line(a: Vector2, b: Vector2, col: Color, wide := 1.0) -> void:
	RenderingServer.canvas_item_add_line(c, a, b, col, wide)

func poly(pts: Array, col: Color) -> void:
	RenderingServer.canvas_item_add_polygon(c, PackedVector2Array(pts), PackedColorArray([col]))

## Four corners in order, which may fold over each other as cloth does.
func cloth(p: Vector2, q: Vector2, r: Vector2, s: Vector2, col: Color) -> void:
	RenderingServer.canvas_item_add_triangle_array(c, PackedInt32Array([0, 1, 2, 0, 2, 3]), PackedVector2Array([p, q, r, s]), PackedColorArray([col, col, col, col]))

func pic(t: Texture2D, at: Vector2, tint := Color.WHITE) -> void:
	RenderingServer.canvas_item_add_texture_rect(c, Rect2(at, t.get_size()), t.get_rid(), false, tint)

## The same picture side by side for as far as you can see.
func strip(t: Texture2D, y: float, tint := Color.WHITE) -> void:
	var w := t.get_width()
	for i in range(floori(left / w), ceili(right / w)):
		pic(t, Vector2(i * w, y), tint)

## at is the middle of the words. size is in art px.
func words(text: String, at: Vector2, tall: float, col: Color, edge := Color.TRANSPARENT) -> void:
	var px := maxi(8, roundi(tall * scale_by))
	var wide := Look.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var t := Transform2D(0.0, Vector2.ONE / scale_by, 0.0, at)
	var before := _now()
	RenderingServer.canvas_item_add_set_transform(c, before * t)
	var from := Vector2(-wide / 2.0, px * 0.31)
	if edge.a > 0.0:
		Look.font.draw_string_outline(c, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(scale_by * 2.0), edge)
	Look.font.draw_string(c, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	RenderingServer.canvas_item_add_set_transform(c, before)

func _now() -> Transform2D:
	var z := (size.x / scale_by) / (right - left - 2.0)
	var middle := Vector2((left + right) / 2.0, (top + bottom) / 2.0)
	return Transform2D(0.0, Vector2.ONE * z, 0.0, -middle * z)

## Somebody big. turn is in whole turns, clockwise. Their feet are at `at`, and they turn about their middle.
func figure(at: Vector2, pose: PackedVector2Array, look: String, gear := "", turn := 0.0, flip := false, front := false, big := 1.0) -> void:
	_cell(at, turn, flip, big, func(p: RID) -> void: Figure.draw(p, pose, Figure.LOOKS[look], gear, front))

func sled(at: Vector2, look: String, turn := 0.0) -> void:
	_cell(at, turn, false, 1.0, func(p: RID) -> void: Figure.draw_sled(p, Figure.LOOKS[look]))

func _cell(at: Vector2, turn: float, flip: bool, big: float, paint: Callable) -> void:
	if _used >= CELLS * 5 or at.x < left - 50.0 or at.x > right + 50.0:
		return
	var spot := Vector2(_used % CELLS, _used / CELLS) * CELL
	_used += 1
	var p := _people.get_canvas_item()
	var middle := Vector2(0, -14)
	var t := Transform2D(0.0, spot + Vector2.ONE * CELL / 2.0) * Transform2D(turn * TAU, Vector2.ZERO) * Transform2D(0.0, Vector2(-1.0 if flip else 1.0, 1.0), 0.0, Vector2.ZERO) * Transform2D(0.0, -middle)
	RenderingServer.canvas_item_add_set_transform(p, t)
	paint.call(p)
	RenderingServer.canvas_item_add_texture_rect_region(c, Rect2(at + (middle - Vector2.ONE * CELL / 2.0) * big, Vector2.ONE * CELL * big), _sheet.get_texture().get_rid(), Rect2(spot, Vector2.ONE * CELL))

# ---------------------------------------------------------------- crowds and cloth

## A repeatable number from 0 to 1.
static func dice(a: int, b := 0) -> float:
	return (absi(hash(Vector2i(a, b * 7919 + 13))) % 10007) / 10007.0

## People behind a fence, jumping and waving. joy goes from 0 to 1.
func crowd(x0: float, x1: float, y: float, t: float, joy: float, seed_value := 0, tint := Color.WHITE) -> void:
	const GAP := 9.0
	for i in range(maxi(0, floori((left - x0) / GAP) - 1), mini(int((x1 - x0) / GAP), ceili((right - x0) / GAP) + 1)):
		var d := dice(i, seed_value)
		var beat := sin(t * (6.0 + d * 4.0) + d * 40.0)
		var up := beat > 1.0 - joy * 1.6
		pic(fans[int(d * 100.0) % 6 * 2 + int(up)], Vector2(x0 + i * GAP + d * 4.0, y - 17.0 - maxf(0.0, beat) * joy * 4.0 - dice(i, seed_value + 1) * 3.0), tint)

## Backs of heads right in front of the camera.
func front_row(y: float, t: float, joy: float, seed_value := 0, tint := Color.WHITE) -> void:
	const GAP := 25.0
	for i in range(floori(left / GAP) - 1, ceili(right / GAP) + 1):
		var d := dice(i, seed_value + 50)
		var beat := sin(t * (5.0 + d * 3.0) + d * 40.0)
		pic(heads[int(d * 100.0) % 6 * 2 + int(beat > 1.0 - joy * 1.5)], Vector2(i * GAP + d * 9.0, y - 22.0 - maxf(0.0, beat) * joy * 5.0 - d * 5.0), tint)

## A flag on a pole. at is the foot of the pole.
func flag(at: Vector2, tall: float, wide: int, high: int, cloth: int, t: float, upright := false) -> void:
	rect(at.x, at.y - tall, 1, tall, Color("e9eef8"))
	rect(at.x + 1, at.y - tall, 1, tall, Sprites.INK)
	rect(at.x - 1, at.y - tall - 2, 3, 2, Color("ffd23f"))
	var cols: Array = CLOTH[posmod(cloth, CLOTH.size())]
	for x in range(0, wide, 2):
		var wave := sin(t * 7.0 - x * 0.45 + at.x) * minf(2.0, x * 0.18)
		var light := 0.12 * cos(t * 7.0 - x * 0.45 + at.x)
		for k in 3:
			var col := Color(cols[k if not upright else x * 3 / wide])
			rect(at.x + 2 + x, at.y - tall + wave + k * high / 3.0, 2, high / 3.0 + 0.2, col.lightened(light) if light > 0.0 else col.darkened(-light))

## Little flags on a string between two points.
func bunting(a: Vector2, b: Vector2, sag: float, t: float, cols: Array) -> void:
	var n := int(a.distance_to(b) / 7.0)
	var last := a
	for i in range(1, n + 1):
		var x := i / float(n)
		var p := a.lerp(b, x) + Vector2(0, sin(x * PI) * sag + sin(t * 2.0 + x * 5.0) * 0.8)
		line(last, p, Sprites.INK, 1.0)
		var col := Color(cols[i % cols.size()])
		var swing := sin(t * 6.0 + i) * 0.8
		poly([last + Vector2(1, 0.5), p + Vector2(-1, 0.5), (last + p) / 2.0 + Vector2(swing, 6)], col)
		last = p

func confetti(t: float, from: float, n: int, area: Rect2) -> void:
	if t < from:
		return
	var age := t - from
	for i in n:
		var d := dice(i, 3)
		var y := area.position.y - d * 60.0 + age * (26.0 + dice(i, 4) * 22.0)
		if y > area.end.y or y < top:
			continue
		var x := area.position.x + dice(i, 5) * area.size.x + sin(age * 2.0 + d * 30.0) * 7.0
		var turn := absf(sin(age * 7.0 + d * 50.0))
		rect(x, y, 1.0 + turn * 2.0, 2.0, Color(SPARKS[i % SPARKS.size()]))

# ---------------------------------------------------------------- light

## A soft round light, for SHINE and GLARE.
func glow(at: Vector2, r: float, col: Color) -> void:
	RenderingServer.canvas_item_add_texture_rect(c, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), _halo.get_rid(), false, col)

## A searchlight. angle 0 points straight up, and it is in turns.
func beam(at: Vector2, angle: float, long: float, wide: float, col: Color) -> void:
	var d := Vector2.UP.rotated(angle * TAU)
	for k in 3:
		var w := wide * (1.0 - k * 0.3)
		var far := at + d * long * (1.0 - k * 0.12)
		RenderingServer.canvas_item_add_polygon(c, PackedVector2Array([at - d.orthogonal(), at + d.orthogonal(), far + d.orthogonal() * w, far - d.orthogonal() * w]),
			PackedColorArray([col, col, Color(col, 0.0), Color(col, 0.0)]))

## One firework. born is when it bursts; it climbs from `ground` in the second before.
## kind: "ball", "ring", "willow" (hangs and falls) or "crackle". It is drawn in two goes: the light it gives, then its sparks.
## Returns how much light it gives right now.
func burst(sparks: bool, t: float, born: float, at: Vector2, r: float, col: Color, kind := "ball", ground := 60.0) -> float:
	var age := t - born
	if age < -0.8 or age > (3.0 if kind == "willow" else 2.1):
		return 0.0
	if age < 0.0:
		var up := 1.0 - pow(-age / 0.8, 1.6)
		for k in 7 if sparks else 0:
			var y := lerpf(ground, at.y, maxf(0.0, up - k * 0.035))
			rect(at.x + sin(y * 0.2) * 0.8, y, 1, 2, Color(1.0, 0.85, 0.5, 0.9 - k * 0.13))
		return 0.0
	var long := 2.9 if kind == "willow" else 1.9
	var fade := clampf(1.0 - age / long, 0.0, 1.0)
	var light := fade * fade * r / 50.0
	if not sparks:
		if age < 0.14:
			glow(at, r * 1.2, Color(1, 1, 1, 0.6))
		glow(at, r * (1.3 + age), Color(col, 0.3 * fade * fade))
		return light
	var n := 20 if kind == "ring" else 38 if r < 30.0 else 56
	for i in n:
		var a := i * (TAU / n if kind == "ring" else 2.39996)
		var out := 1.0 if kind == "ring" else sqrt(1.0 - pow(1.0 - (i + 0.5) / n, 2.0))
		var d := Vector2(cos(a), sin(a) * (0.35 if kind == "ring" else 1.0)) * out * r
		var pull := 26.0 if kind == "willow" else 12.0
		var weak := 1.0
		if kind == "crackle" and age > 0.7:
			weak = float(dice(i, int(t * 22.0)) > 0.5)
		elif age > long * 0.6 and dice(i, int(t * 16.0)) > 0.6:
			weak = 0.25
		for k in range(3, -1, -1):
			var s := age - k * (0.11 if kind == "willow" else 0.055)
			if s <= 0.0:
				continue
			var p := at + d * (1.0 - exp(-3.4 * s)) + Vector2(0, pull * s * s)
			var tone := Color.WHITE if age < 0.18 else col.lightened(0.45) if k == 0 else col
			var big := 2.0 if k == 0 or r > 30.0 and k == 1 else 1.0
			rect(p.x, p.y, big, big, Color(tone, minf(1.0, fade * (1.0 - k * 0.22) * weak * 1.8)))
	return light

## Many of them. list: [time, x, y, size, colour number, kind]. The next thing drawn needs on() again.
func fireworks(t: float, list: Array, ground := 60.0) -> float:
	var light := 0.0
	for sparks in [false, true]:
		on(FAR if sparks else SHINE)
		for f: Array in list:
			var got := burst(sparks, t, f[0], Vector2(f[1], f[2]), f[3], Color(SPARKS[f[4] % SPARKS.size()]), f[5] if f.size() > 5 else "ball", ground)
			if sparks:
				light += got
	return light

## A jet of fire out of the ground, or a torch when it is small. power goes from 0 to 1.
func flame(at: Vector2, tall: float, wide: float, t: float, power := 1.0) -> void:
	if power <= 0.0:
		return
	const HEAT := ["c8322a", "ff7a2f", "ffd23f", "fff3c4"]
	for k in 4:
		var h := tall * power * (1.0 - k * 0.2)
		var w := wide * (1.0 - k * 0.24)
		var n := maxi(3, int(h / 2.0))
		for i in n:
			var y := i / float(n)
			var sway := sin(t * 11.0 - y * 5.0 + at.x) * y * wide * 0.28 + sin(t * 17.0 + y * 9.0 + k) * y * wide * 0.12
			var lick := 1.0 - 0.25 * absf(sin(t * 13.0 + k * 2.0 + at.x))
			var half := w * 0.5 * sin(minf(1.0, y * 0.75 + 0.3) * PI) * lerpf(1.0, lick, y)
			rect(at.x + sway - half, at.y - y * h * lick - 2.0, half * 2.0, 2.4, Color(HEAT[k]))

## Snow thrown up by skis. way is where it flies.
func spray(at: Vector2, t: float, way: Vector2, n: int, power: float, seed_value := 0) -> void:
	if power <= 0.0:
		return
	for i in n:
		var d := dice(i, seed_value + 11)
		var life := 0.35 + 0.35 * dice(i, seed_value + 12)
		var age := fposmod(t + d * 3.0, life)
		var v := way.rotated((dice(i, seed_value + 13) - 0.5) * 0.9) * (0.5 + d) * power
		var p := at + v * age + Vector2(0, 90.0 * age * age)
		var big := 1.0 + float(i % 3 == 0) + float(age < life * 0.4 and i % 2 == 0)
		rect(p.x, p.y, big, big, Color(Color.WHITE if i % 3 else Color("b4cbec"), 1.0 - age / life * 0.6))

## Snowflakes in the air. fast is how far they blow in a second.
func flakes(t: float, n: int, fast: Vector2, tint := Color.WHITE) -> void:
	var w := right - left
	var h := bottom - top
	for i in n:
		var d := 0.5 + dice(i, 21)
		var x := left + fposmod(dice(i, 22) * w + fast.x * d * t - left, w)
		var y := top + fposmod(dice(i, 23) * h + fast.y * d * t - top, h)
		rect(x + sin(t * 1.5 + i) * 2.0, y, 2.0 if d > 1.2 else 1.0, 2.0 if d > 1.2 else 1.0, tint)

## Cameras going off in a crowd.
func flashes(t: float, x0: float, x1: float, y0: float, y1: float, share: float) -> void:
	for i in 26:
		var tick := int(t * 9.0 + dice(i, 31) * 9.0)
		if dice(i + tick * 40, 32) < share:
			var at := Vector2(lerpf(x0, x1, dice(i + tick * 40, 33)), lerpf(y0, y1, dice(i + tick * 40, 34)))
			glow(at, 7.0, Color(1, 1, 1, 0.8))
			rect(at.x - 2, at.y, 5, 1, Color.WHITE)
			rect(at.x, at.y - 2, 1, 5, Color.WHITE)

# ---------------------------------------------------------------- pictures

static func _fan(p: Array, up: bool) -> Texture2D:
	var im := Sprites._new(14, 24)
	var ink := Sprites.INK
	var suit := Color(p[2])
	if up:
		for x: int in [0, 10]:
			Sprites._r(im, ink, x, 0, 4, 13)
			Sprites._r(im, suit, x + 1, 3, 2, 9)
			Sprites._r(im, Color(p[1]), x + 1, 1, 2, 2)
	else:
		for x: int in [0, 10]:
			Sprites._r(im, ink, x, 11, 4, 9)
			Sprites._r(im, suit, x + 1, 12, 2, 5)
			Sprites._r(im, Color(p[1]), x + 1, 17, 2, 2)
	Sprites._r(im, ink, 2, 10, 10, 14)
	Sprites._r(im, suit, 3, 11, 8, 13)
	Sprites._r(im, Color(p[3]), 9, 11, 2, 13)
	Sprites._r(im, Color(p[1]), 4, 10, 6, 2)
	Sprites._r(im, ink, 3, 2, 8, 9)
	Sprites._r(im, Color(p[0]), 4, 2, 6, 4)
	Sprites._r(im, Color(p[1]), 6, 0, 2, 2)
	Sprites._r(im, Figure.SKIN, 4, 6, 6, 4)
	Sprites._r(im, ink, 5, 7, 1, 1)
	Sprites._r(im, ink, 8, 7, 1, 1)
	Sprites._r(im, Color("a83a3a") if up else Color("c98a6a"), 6, 9, 2, 1)
	return Sprites._tex(im)

static func _head(up: bool, n: int) -> Texture2D:
	var im := Sprites._new(24, 40)
	var dark := Color("12142c")
	var rim := Color("3c4f94")
	Sprites._r(im, dark, 2, 24, 20, 16)
	Sprites._r(im, dark, 4, 22, 16, 2)
	Sprites._r(im, rim, 4, 22, 5, 1)
	Sprites._r(im, dark, 7, 10, 10, 13)
	Sprites._r(im, dark, 6, 12, 12, 8)
	Sprites._r(im, rim, 8, 10, 8, 1)
	Sprites._r(im, rim, 6, 12, 1, 5)
	if n % 4 < 2:
		Sprites._r(im, dark, 10, 7, 4, 3)
		Sprites._r(im, rim, 10, 7, 4, 1)
	if up:
		Sprites._r(im, dark, 0, 4, 4, 22)
		Sprites._r(im, dark, 0, 1, 5, 5)
		Sprites._r(im, rim, 0, 1, 1, 14)
		if n % 3:
			Sprites._r(im, dark, 20, 5, 4, 22)
			Sprites._r(im, dark, 19, 2, 5, 5)
			Sprites._r(im, rim, 19, 2, 4, 1)
	return Sprites._tex(im)

## Light in four flat steps with a rough edge, so it doesn't look airbrushed.
static func _make_halo() -> Texture2D:
	const SIZE := 48
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var im := Sprites._new(SIZE, SIZE)
	for y in SIZE:
		for x in SIZE:
			var d := clampf(1.0 - Vector2(x - SIZE / 2.0 + 0.5, y - SIZE / 2.0 + 0.5).length() / (SIZE / 2.0), 0.0, 1.0)
			var step := floorf(d * d * 6.0 + BAYER[(y % 4) * 4 + x % 4] / 16.0) / 6.0
			im.set_pixel(x, y, Color(1, 1, 1, minf(1.0, step)))
	return Sprites._tex(im)
