class_name SlicePainter
## Paints one 256-pixel-wide slice of the mountain: sky, snow, rock and shadows,
## then trees and boulders on top. Made to run on a worker thread.

const WIDTH := Terrain.STRIP_WIDTH
const HEIGHT := Terrain.PICTURE_HEIGHT
const COLS := Terrain.STRIP_COLS
const ROWS := Terrain.ROWS
const FIRST := COLS * 2      ## Our first column, after two strips of neighbours.
const EDGE := 4              ## Extra columns worked out on each side.

const SNOW := ["#ffffff", "#eef4fd", "#d6e4f7", "#b4cbec", "#8facd8"]
const FOREST_FLOOR := ["#cfe0ef", "#b3cbe3", "#93b1d3", "#7595c0", "#5a79a8"]
const ROCK := ["#a9a3b5", "#8a8399", "#6c667f", "#565069", "#453f57"]
const SKY := ["#4a90e2", "#5b9fe8", "#70b0ee", "#8ac3f3", "#a8d6f7"]
const SKY_ROWS := 640        ## Below this the ground always covers the sky.
const DITHER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const TREE_LINE := 372.0
const ROAD_EDGE := "#f4f7fc"
const ROAD_TAR := "#5b6080"
const ROAD_LINE := "#ffd23f"
const CONTOUR := 12.0        ## A faint line every this much height.

static var _snow := _with_haze(SNOW)
static var _forest := _with_haze(FOREST_FLOOR)
static var _rock := _with_haze(ROCK)
static var _crags := _make_crags()     ## Where bare rock shows through up high.


## A slice's bare ground, and everything that stands on it, back to front.
class Slice:
	var bare: Image
	var sprites: Array[Image] = []
	var corners: Array[Vector2i] = []
	var tiles: Array[Vector2i] = []


static func survey(index: int) -> Slice:
	# Light and shadow look past our edges, so start with the neighbours too.
	var ground := PackedFloat32Array()
	for near in range(index - 2, index + 2):
		ground.append_array(Terrain.strip(near))
	var shadow := _cast_shadows(ground)
	var pixels := _paint_sky(index)
	_paint_ground(index, ground, _tones(ground, shadow), pixels)
	var slice := Slice.new()
	slice.bare = Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8, pixels.to_byte_array())
	_place_cover(index, ground, shadow, slice)
	return slice


## The finished picture, leaving out whatever stood on cleared tiles.
static func compose(slice: Slice, cleared: Dictionary) -> Image:
	var img: Image = slice.bare.duplicate()
	for i in slice.sprites.size():
		if not cleared.has(slice.tiles[i]):
			var sprite := slice.sprites[i]
			img.blend_rect(sprite, Rect2i(Vector2i.ZERO, sprite.get_size()), slice.corners[i])
	img.generate_mipmaps()
	return img


static func _haze(y: float) -> float:
	return clampf((620.0 - y) / 620.0, 0.0, 1.0) * 0.30


## The sun sits low on the left, so ridges throw shadows to the right. 0 is lit,
## 1 is full shade. Covers columns -EDGE to COLS + EDGE.
static func _cast_shadows(ground: PackedFloat32Array) -> PackedFloat32Array:
	var out := _blank_grid()
	for col in range(-EDGE, COLS + EDGE + 1, 2):
		for row in range(0, ROWS, 2):
			var here := ground[(FIRST + col) * ROWS + row]
			var most := 0.0
			for step in range(2, 75, 2):
				var y := row - roundi(step * 0.28)
				if y < 0 or Terrain.MAX_HEIGHT - here - step * 1.6 < most:
					break
				most = maxf(most, ground[(FIRST + col - step) * ROWS + y] - here - step * 1.6)
			out[(EDGE + col) * ROWS + row] = minf(1.0, most / 9.0)
	_fill_between(out)
	return out


## How dark each spot is before dithering, from slope, shadow and hollows.
static func _tones(ground: PackedFloat32Array, shadow: PackedFloat32Array) -> PackedFloat32Array:
	var around: Array[Vector2i] = []
	for radius: int in [8, 16, 24]:
		for i in 8:
			around.append(Vector2i(roundi(radius * cos(i * PI / 4)), roundi(radius * sin(i * PI / 4))))
	var hollow := _blank_grid()
	for col in range(-EDGE, COLS + EDGE + 1, 2):
		for row in range(0, ROWS, 2):
			var sum := 0.0
			for o in around:
				sum += ground[(FIRST + col + o.x) * ROWS + clampi(row + o.y, 0, ROWS - 1)]
			hollow[(EDGE + col) * ROWS + row] = clampf(
				(sum / around.size() - ground[(FIRST + col) * ROWS + row]) / 22.0, 0.0, 1.0)
	_fill_between(hollow)
	var out := _blank_grid()
	var at := 0
	for col in range(-EDGE, COLS + EDGE + 1):
		var g := (FIRST + col) * ROWS
		for row in ROWS:
			var dx := (ground[g + ROWS + row] - ground[g - ROWS + row]) / 8.0
			var dy := (ground[g + mini(row + 1, ROWS - 1)] - ground[g + maxi(row - 1, 0)]) / 8.0
			out[at] = 1.0 - dx * 2.2 - dy * 0.4 + shadow[at] * 1.2 + hollow[at] * 0.6
			at += 1
	return out


static func _blank_grid() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize((COLS + EDGE * 2 + 1) * ROWS)
	return out


## Shadows and hollows change slowly, so they are only worked out at every
## second spot. This blends the spots between.
static func _fill_between(grid: PackedFloat32Array) -> void:
	var cols := COLS + EDGE * 2 + 1
	for col in range(0, cols, 2):
		var c := col * ROWS
		for row in range(1, ROWS, 2):
			grid[c + row] = (grid[c + row - 1] + grid[c + (row + 1 if row + 1 < ROWS else row - 1)]) / 2.0
	for col in range(1, cols, 2):
		var c := col * ROWS
		for row in ROWS:
			grid[c + row] = (grid[c - ROWS + row] + grid[c + ROWS + row]) / 2.0


static func _paint_sky(index: int) -> PackedInt32Array:
	var bands := SKY.map(func(hex: String) -> int: return Color(hex).to_abgr32())
	var out := PackedInt32Array()
	out.resize(WIDTH * HEIGHT)
	for lx in WIDTH:
		for y in SKY_ROWS:
			out[y * WIDTH + lx] = bands[mini(4, (y + 1 - lx % 2) / 26)]
	_paint_far_range(index, out, 150.0, 0.42, 310.0, Color("#a9cdec"), Color("#eaf4fd"))
	_paint_far_range(index, out, 205.0, 0.6, 230.0, Color("#8fb4de"), Color("#f4f9ff"))
	return out


static func _paint_far_range(index: int, out: PackedInt32Array, base: float, steep: float, spacing: float, color: Color, snowcap: Color) -> void:
	var rock := color.to_abgr32()
	var snow := snowcap.to_abgr32()
	for lx in WIDTH:
		var x := index * WIDTH + lx
		var top := int(base - absf(fposmod(x, spacing) - spacing / 2) * steep * (0.7 + 0.3 * sin(x * 0.004 + spacing))
			- 7.0 * sin(x * 0.05 + spacing) - 3.0 * sin(x * 0.31))
		var cap := top
		if top < base - 30.0:
			cap += roundi((base - 30.0 - top) * 0.8) + posmod(x, 3)
		for y in range(maxi(0, top), SKY_ROWS):
			out[y * WIDTH + lx] = snow if y < cap else rock


## Walks each column from the valley floor up to the ridge. Ground is only drawn
## where it rises above everything nearer, which hides what is behind a ridge.
static func _paint_ground(index: int, ground: PackedFloat32Array, tone: PackedFloat32Array, out: PackedInt32Array) -> void:
	var height := PackedFloat32Array()
	var dark := PackedFloat32Array()
	height.resize(ROWS)
	dark.resize(ROWS)
	var hazes := PackedFloat32Array()
	for y in Terrain.DEPTH:
		hazes.append(_haze(y) / 0.08)
	for lx in WIDTH:
		var x := index * WIDTH + lx
		var a := (lx % 4) / 4.0
		var g := (FIRST + lx / 4) * ROWS
		var t := (EDGE + lx / 4) * ROWS
		for row in ROWS:
			height[row] = lerpf(ground[g + row], ground[g + ROWS + row], a)
			dark[row] = lerpf(tone[t + row], tone[t + ROWS + row], a)
		var tree_line := TREE_LINE - 14.0 * sin(x * 0.04)
		var lowest := HEIGHT
		var nearer := height[Terrain.DEPTH / 4]
		for y in range(Terrain.DEPTH - 1, -1, -1):
			var row := y >> 2
			var b := (y & 3) * 0.25
			var h := height[row] + (height[row + 1] - height[row]) * b
			var top := roundi(Terrain.PICTURE_TOP + y * Terrain.TILT - h)
			if top < lowest:
				top = maxi(top, 0)
				var dither: float = DITHER[(y & 3) * 4 + (lx & 3)] / 16.0 - 0.5
				var shade := clampi(roundi(dark[row] + (dark[row + 1] - dark[row]) * b + dither * 0.8), 0, 4)
				var far := clampi(roundi(hazes[y] + dither * 0.9), 0, 4)
				var palette := _forest
				if h > 350.0 and h > tree_line - 8.0 * sin(x * 0.013 + y * 0.05):
					palette = _snow
					if _crags.get_noise_2d(x, y * 0.6) > 0.33:
						palette = _rock
				else:
					if y > 1400:
						palette = _snow
					if floori(h / CONTOUR) != floori(nearer / CONTOUR):
						shade = mini(4, shade + 1)
				var color := palette[far * 5 + shade]
				if y >= Terrain.ROAD.x and y <= Terrain.ROAD.y:
					color = _road(x, y)
				if lowest == HEIGHT:
					color = _snow[1]     # The strip in front of the last row of ground.
				for line in range(top, lowest):
					out[line * WIDTH + lx] = color
				lowest = top
			nearer = h


## Tar with a ploughed bank on each side and a dashed line down the middle.
static func _road(x: int, y: int) -> int:
	if y < Terrain.ROAD.x + 4 or y > Terrain.ROAD.y - 4:
		return Color(ROAD_EDGE).to_abgr32()
	if absf(y - (Terrain.ROAD.x + Terrain.ROAD.y) / 2.0) <= 1.0 and posmod(x, 14) < 8:
		return Color(ROAD_LINE).to_abgr32()
	return Color(ROAD_TAR).to_abgr32()


static func _place_cover(index: int, ground: PackedFloat32Array, shadow: PackedFloat32Array, slice: Slice) -> void:
	# For every spot, the top edge of whatever ground stands in front of it.
	var in_front := _blank_grid()
	for col in range(-EDGE, COLS + EDGE + 1):
		var g := (FIRST + col) * ROWS
		var c := (EDGE + col) * ROWS
		var top := 1e9
		for row in range(ROWS - 2, -1, -1):
			in_front[c + row] = top
			top = minf(top, Terrain.PICTURE_TOP + (row + 1) * 4 * Terrain.TILT - ground[g + row + 1])

	var left := index * WIDTH
	var first := left / LandCover.TILE
	# One tile past each side, so sprites that cross an edge line up.
	for row in Terrain.DEPTH / LandCover.TILE:
		for col in range(first - 1, first + WIDTH / LandCover.TILE + 1):
			var tile := Vector2i(col, row)
			var at := LandCover.spot(tile)
			var gx := (at.x - left) / 4.0
			var gy := at.y / 4.0
			var c := floori(gx)
			var r := int(gy)
			var g := (FIRST + c) * ROWS + r
			var h := lerpf(
				lerpf(ground[g], ground[g + 1], gy - r),
				lerpf(ground[g + ROWS], ground[g + ROWS + 1], gy - r), gx - c)
			var foot := Terrain.PICTURE_TOP + at.y * Terrain.TILT - h
			var near := (EDGE + c) * ROWS + r
			if in_front[near] < foot - 7.0:
				continue
			var from: Array
			match LandCover.natural(tile, at, h):
				LandCover.PINE: from = CoverSprites.pines
				LandCover.ASPEN: from = CoverSprites.aspens
				LandCover.BOULDER: from = CoverSprites.boulders
				_: continue
			var sprite := CoverSprites.pick(from, shadow[near] > 0.45,
				clampi(roundi(_haze(at.y) / 0.1), 0, 3), Terrain.chance(col, row, 6))
			slice.sprites.append(sprite)
			slice.tiles.append(tile)
			slice.corners.append(Vector2i(
				roundi(at.x) - left - sprite.get_width() / 2, roundi(foot) - sprite.get_height() + 1))


## Five tones at each of five haze levels, ready to write into an image.
static func _with_haze(tones: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for step in 5:
		for hex: String in tones:
			out.append(Color(hex).lerp(CoverSprites.HAZE, step * 0.08).to_abgr32())
	return out


static func _make_crags() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.028
	noise.fractal_octaves = 3
	return noise
