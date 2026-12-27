class_name SlicePainter
## Paints one 256-pixel-wide slice of the mountain: sky, snow, rock and shadows,
## then trees and boulders on top. Made to run on a worker thread.
##
## Every slice is painted twice, deep in snow and in midsummer, with a third picture of
## marks that says how much snow turns each pixel white. snow.gdshader mixes them.
##
## The view from behind is painted by the same code. It gets the ground turned
## half way round, so row 0 is the valley floor and columns run right to left.

const WIDTH := Terrain.STRIP_WIDTH
const HEIGHT := Terrain.PICTURE_HEIGHT
const COLS := Terrain.STRIP_COLS
const ROWS := Terrain.ROWS
const FIRST := COLS * 2      ## Our first column, after two strips of neighbours.
const EDGE := 4              ## Extra columns worked out on each side.

const SNOW := ["#ffffff", "#eef4fd", "#d6e4f7", "#b4cbec", "#8facd8"]
const FOREST_FLOOR := ["#cfe0ef", "#b3cbe3", "#93b1d3", "#7595c0", "#5a79a8"]
const MEADOW := ["#b4d56c", "#98c25a", "#7aa94c", "#5d8c43", "#47703c"]
const SUMMER_FOREST := ["#86b354", "#6d9c48", "#55843f", "#426c38", "#335633"]
const TUNDRA := ["#b3c971", "#98b160", "#7a9752", "#607c48", "#4a613e"]   ## Above the tree line.
const ROCK := ["#a9a3b5", "#8a8399", "#6c667f", "#565069", "#453f57"]
const SKY := ["#4a90e2", "#5b9fe8", "#70b0ee", "#8ac3f3", "#a8d6f7"]
const CLOUD := ["#ffffff", "#f4f9ff", "#e6effa", "#d6e4f7", "#c6d8f0"]
const SKY_ROWS := 640        ## Below this the ground always covers the sky.
const DITHER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const TREE_LINE := 372.0
const ROAD_EDGE := "#f4f7fc"
const ROAD_EDGE_SUMMER := "#b9a878"
const ROAD_TAR := "#5b6080"
const ROAD_LINE := "#ffd23f"
const CONTOUR := 12.0        ## A faint line every this much height.

## Marks: red is the height, up to MARKED_HEIGHT. Green is the cover, 0 to 1, that hides the
## ground there. Below 0 the snow never melts, which happens in hollows near the summits.
const MARKED_HEIGHT := 600.0
const LOWEST_MARK := -0.25
const FLAT_STEPS := 64
const TREE_MARKS := [0.25, 0.4, 0.55, 0.7]
const LASTING := Vector2(385.0, 480.0)   ## Heights where snow starts to last all summer, and lasts most.

static var _snow := _with_haze(SNOW)
static var _forest := _with_haze(FOREST_FLOOR)
static var _rock := _with_haze(ROCK)
static var _meadow := _with_haze(MEADOW)
static var _summer_forest := _with_haze(SUMMER_FOREST)
static var _tundra := _with_haze(TUNDRA)
static var _cloud := CLOUD.map(func(hex: String) -> int: return Color(hex).to_abgr32())
static var _crags := _make_crags()     ## Where bare rock shows through up high.
static var _drifts := _make_drifts()   ## Where snow comes first and goes last.
static var _flats := _make_flats()     ## Size of a tree -> a plain picture of every tree mark, to stamp through its shape.


## A slice's bare ground, and everything that stands on it, back to front.
class Slice:
	var bare: Image
	var summer: Image
	var marks: Image
	var sprites: Array[Image] = []
	var summer_sprites: Array[Image] = []
	var feet := PackedFloat32Array()     ## Height of the ground each one stands on.
	var corners: Array[Vector2i] = []
	var tiles: Array[Vector2i] = []


static func survey(index: int, behind := false, above := false) -> Slice:
	# Light and shadow look past our edges, so start with the neighbours too.
	var ground := PackedFloat32Array()
	if behind:
		ground = _turned_ground(index)
	else:
		for near in range(index - 2, index + 2):
			ground.append_array(Terrain.strip(near))
	var shadow := _cast_shadows(ground)
	var tall := Terrain.BACK_HEIGHT if behind else Terrain.ABOVE_HEIGHT if above else HEIGHT
	var pixels := _paint_sky(index, tall)
	var summer := _paint_sky(index, tall, true)
	var marks := PackedByteArray()
	marks.resize(WIDTH * tall * 2)
	# Sky and the far mountains follow the snow high up.
	var far := _mark(420.0, 0.5)
	for i in WIDTH * mini(SKY_ROWS, tall):
		marks.encode_u16(i * 2, far)
	var tones := _tones(ground, shadow)
	_paint_ground(index, ground, tones, _needs(index, tones, behind), pixels, summer, marks, behind, above)
	var slice := Slice.new()
	slice.bare = Image.create_from_data(WIDTH, tall, false, Image.FORMAT_RGBA8, pixels.to_byte_array())
	slice.summer = Image.create_from_data(WIDTH, tall, false, Image.FORMAT_RGBA8, summer.to_byte_array())
	slice.marks = Image.create_from_data(WIDTH, tall, false, Image.FORMAT_RG8, marks)
	_place_cover(index, ground, shadow, slice, behind, above)
	return slice


## The finished pictures, leaving out whatever stood on cleared tiles: winter, summer and marks.
static func compose(slice: Slice, cleared: Dictionary) -> Array[Image]:
	var out: Array[Image] = [slice.bare.duplicate(), slice.summer.duplicate(), slice.marks.duplicate()]
	for i in slice.sprites.size():
		if not cleared.has(slice.tiles[i]):
			var sprite := slice.sprites[i]
			var box := Rect2i(Vector2i.ZERO, sprite.get_size())
			var corner := slice.corners[i]
			out[0].blend_rect(sprite, box, corner)
			out[1].blend_rect(slice.summer_sprites[i], box, corner)
			var step := clampi(int(slice.feet[i] / MARKED_HEIGHT * FLAT_STEPS), 0, FLAT_STEPS - 1)
			var tile := slice.tiles[i]
			out[2].blit_rect_mask(_flats[sprite.get_size()][step * TREE_MARKS.size() + posmod(tile.x * 7 + tile.y * 5, TREE_MARKS.size())], sprite, box, corner)
	for img in out:
		img.generate_mipmaps()
	return out


## The same strips as survey() uses, turned half way round.
static func _turned_ground(index: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(COLS * 4 * ROWS)
	var at := 0
	for col in range((index - 2) * COLS, (index + 2) * COLS):
		var near := floori(float(-col) / COLS)
		var strip := Terrain.strip(near)
		var c := (-col - near * COLS) * ROWS
		for row in ROWS:
			out[at] = strip[c + maxi(0, Terrain.DEPTH / 4 - row)]
			at += 1
	return out


## The last row of ground to draw in a column, counted from the far side.
static func _nearest_row(picture_x: float, behind: bool) -> int:
	return Terrain.DEPTH - int(BackSide.start_y(-picture_x)) if behind else Terrain.DEPTH - 1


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


## How much cover hides the ground at each spot. Shaded hollows fill first and melt last.
static func _needs(index: int, tones: PackedFloat32Array, behind: bool) -> PackedFloat32Array:
	var out := _blank_grid()
	var at := 0
	for col in range(-EDGE, COLS + EDGE + 1):
		var across := index * WIDTH + col * 4
		for row in ROWS:
			var x := -across if behind else across
			var y := Terrain.DEPTH - row * 4 if behind else row * 4
			out[at] = 0.55 + _drifts.get_noise_2d(x, y) * 0.75 - (tones[at] - 1.0) * 0.16
			at += 1
	return out


static func _mark(height: float, need: float) -> int:
	return clampi(roundi(height / MARKED_HEIGHT * 255.0), 0, 255) \
		| clampi(roundi((need - LOWEST_MARK) / (1.0 - LOWEST_MARK) * 255.0), 0, 255) << 8


static func _paint_sky(index: int, tall: int, summer := false) -> PackedInt32Array:
	var bands := SKY.map(func(hex: String) -> int: return Color(hex).to_abgr32())
	var out := PackedInt32Array()
	out.resize(WIDTH * tall)
	for lx in WIDTH:
		for y in mini(SKY_ROWS, tall):
			out[y * WIDTH + lx] = bands[mini(4, (y + 1 - lx % 2) / 26)]
	_paint_far_range(index, out, 150.0, 0.42, 310.0, Color("#a9cdec"), Color("#eaf4fd"), 0.3 if summer else 0.8)
	_paint_far_range(index, out, 205.0, 0.6, 230.0, Color("#8fb4de"), Color("#f4f9ff"), 0.25 if summer else 0.8)
	return out


static func _paint_far_range(index: int, out: PackedInt32Array, base: float, steep: float, spacing: float, color: Color, snowcap: Color, capped: float) -> void:
	var rock := color.to_abgr32()
	var snow := snowcap.to_abgr32()
	for lx in WIDTH:
		var x := index * WIDTH + lx
		var top := int(base - absf(fposmod(x, spacing) - spacing / 2) * steep * (0.7 + 0.3 * sin(x * 0.004 + spacing))
			- 7.0 * sin(x * 0.05 + spacing) - 3.0 * sin(x * 0.31))
		var cap := top
		if top < base - 30.0:
			cap += roundi((base - 30.0 - top) * capped) + posmod(x, 3)
		for y in range(maxi(0, top), mini(SKY_ROWS, out.size() / WIDTH)):
			out[y * WIDTH + lx] = snow if y < cap else rock


## Walks each column from the valley floor up to the ridge. Ground is only drawn
## where it rises above everything nearer, which hides what is behind a ridge.
static func _paint_ground(index: int, ground: PackedFloat32Array, tone: PackedFloat32Array, needs: PackedFloat32Array, out: PackedInt32Array, summer: PackedInt32Array, marks: PackedByteArray, behind: bool, above: bool) -> void:
	var height := PackedFloat32Array()
	var dark := PackedFloat32Array()
	height.resize(ROWS)
	dark.resize(ROWS)
	var need := PackedFloat32Array()
	need.resize(ROWS)
	var hazes := PackedFloat32Array()
	var horizon := Terrain.BACK_TOP if behind else Terrain.ABOVE_TOP if above else Terrain.PICTURE_TOP
	var tilt := Terrain.ABOVE_TILT if above else Terrain.TILT
	var rise := Terrain.ABOVE_RISE if above else 1.0
	var bottom := out.size() / WIDTH
	for y in Terrain.DEPTH:
		hazes.append(0.0 if above else _haze(y) / 0.08)
	for lx in WIDTH:
		var px := index * WIDTH + lx
		var x := -px if behind else px
		var a := (lx % 4) / 4.0
		var g := (FIRST + lx / 4) * ROWS
		var t := (EDGE + lx / 4) * ROWS
		for row in ROWS:
			height[row] = lerpf(ground[g + row], ground[g + ROWS + row], a)
			dark[row] = lerpf(tone[t + row], tone[t + ROWS + row], a)
			need[row] = lerpf(needs[t + row], needs[t + ROWS + row], a)
		var tree_line := TREE_LINE - 14.0 * sin(x * 0.04)
		var lowest := bottom
		var nearest := _nearest_row(px, behind)
		var nearer := height[nearest / 4 + 1]
		for away in range(nearest, -1, -1):
			var y := Terrain.DEPTH - away if behind else away
			var row := away >> 2
			var b := (away & 3) * 0.25
			var h := height[row] + (height[row + 1] - height[row]) * b
			var top := roundi(horizon + away * tilt - h * rise)
			if top < lowest:
				top = maxi(top, 0)
				var dither: float = DITHER[(away & 3) * 4 + (lx & 3)] / 16.0 - 0.5
				var shade := clampi(roundi(dark[row] + (dark[row + 1] - dark[row]) * b + dither * 0.8), 0, 4)
				var far := clampi(roundi(hazes[away] + dither * 0.9), 0, 4)
				var palette := _forest
				var green := _summer_forest
				var whitens := clampf(need[row] + (need[row + 1] - need[row]) * b + dither * 0.16, 0.04, 0.95)
				if h > 350.0 and h > tree_line - 8.0 * sin(x * 0.013 + y * 0.05):
					palette = _snow
					green = _tundra
					if h > LASTING.x:
						whitens -= 0.42 * smoothstep(LASTING.x, LASTING.y, h)
					if _crags.get_noise_2d(x, y * 0.6) > 0.33:
						palette = _rock
						green = _rock
				else:
					if y > 1400:
						palette = _snow
						green = _meadow
					if floori(h / CONTOUR) != floori(nearer / CONTOUR):
						shade = mini(4, shade + 1)
				var color := palette[far * 5 + shade]
				var grass := green[far * 5 + shade]
				if y >= Terrain.ROAD.x and y <= Terrain.ROAD.y:
					color = _road(x, y, ROAD_EDGE)
					grass = _road(x, y, ROAD_EDGE_SUMMER)
				if lowest == bottom:
					if behind:
						lowest = _paint_cloud(out, lx, px, top)
						_paint_cloud(summer, lx, px, top)
						nearer = h
						continue
					color = _snow[1]     # The strip in front of the last row of ground.
					grass = _meadow[1]
				var mark := _mark(h, whitens)
				for line in range(top, lowest):
					out[line * WIDTH + lx] = color
					summer[line * WIDTH + lx] = grass
					marks.encode_u16((line * WIDTH + lx) * 2, mark)
				lowest = top
			nearer = h


## Cloud along the bottom of the view from behind, where the land in front was
## left out. top is where the ground ends. Returns the top of the cloud.
static func _paint_cloud(out: PackedInt32Array, lx: int, px: int, top: int) -> int:
	var puff := roundi(9.0 * absf(sin(px * 0.045)) + 6.0 * absf(sin(px * 0.021 + 1.0)))
	top -= puff
	for line in range(top, Terrain.BACK_HEIGHT):
		var deep: float = (line - top - puff * 0.5) / 26.0 + DITHER[(line & 3) * 4 + (lx & 3)] / 16.0 - 0.5
		out[line * WIDTH + lx] = _cloud[clampi(roundi(deep), 0, 4)]
	return top


## Tar with a ploughed bank on each side and a dashed line down the middle.
static func _road(x: int, y: int, edge: String) -> int:
	if y < Terrain.ROAD.x + 4 or y > Terrain.ROAD.y - 4:
		return Color(edge).to_abgr32()
	if absf(y - (Terrain.ROAD.x + Terrain.ROAD.y) / 2.0) <= 1.0 and posmod(x, 14) < 8:
		return Color(ROAD_LINE).to_abgr32()
	return Color(ROAD_TAR).to_abgr32()


static func _place_cover(index: int, ground: PackedFloat32Array, shadow: PackedFloat32Array, slice: Slice, behind: bool, above: bool) -> void:
	var horizon := Terrain.BACK_TOP if behind else Terrain.ABOVE_TOP if above else Terrain.PICTURE_TOP
	var tilt := Terrain.ABOVE_TILT if above else Terrain.TILT
	var rise := Terrain.ABOVE_RISE if above else 1.0
	# For every spot, the top edge of whatever ground stands in front of it.
	var in_front := _blank_grid()
	for col in range(-EDGE, COLS + EDGE + 1):
		var g := (FIRST + col) * ROWS
		var c := (EDGE + col) * ROWS
		var top := 1e9
		var nearest := _nearest_row(index * WIDTH + col * 4, behind) / 4
		for row in range(ROWS - 2, -1, -1):
			in_front[c + row] = top
			if row < nearest or not behind:
				top = minf(top, horizon + (row + 1) * 4 * tilt - ground[g + row + 1] * rise)

	var left := index * WIDTH
	var first := (-left - WIDTH if behind else left) / LandCover.TILE
	var rows := Terrain.DEPTH / LandCover.TILE
	# One tile past each side, so sprites that cross an edge line up.
	for i in rows:
		var row := rows - 1 - i if behind else i     # Furthest first.
		for col in range(first - 1, first + WIDTH / LandCover.TILE + 1):
			var tile := Vector2i(col, row)
			var at := LandCover.spot(tile)
			if behind and at.y < BackSide.start_y(at.x) + 2.0:
				continue
			# The same spot as seen on this side: across the picture, and away from the far edge.
			var seen := Vector2(-at.x, Terrain.DEPTH - at.y) if behind else at
			var gx := (seen.x - left) / 4.0
			var gy := seen.y / 4.0
			var c := floori(gx)
			var r := int(gy)
			var g := (FIRST + c) * ROWS + r
			var h := lerpf(
				lerpf(ground[g], ground[g + 1], gy - r),
				lerpf(ground[g + ROWS], ground[g + ROWS + 1], gy - r), gx - c)
			var foot := horizon + seen.y * tilt - h * rise
			var near := (EDGE + c) * ROWS + r
			if in_front[near] < foot - 7.0:
				continue
			var from: Array
			var green: Array
			match LandCover.natural(tile, at, h):
				LandCover.PINE:
					from = CoverSprites.pines
					green = CoverSprites.summer_pines
				LandCover.ASPEN:
					from = CoverSprites.aspens
					green = CoverSprites.summer_aspens
				LandCover.BOULDER:
					from = CoverSprites.boulders
					green = CoverSprites.summer_boulders
				_: continue
			var shaded := shadow[near] > 0.45
			var haze := 0 if above else clampi(roundi(_haze(seen.y) / 0.1), 0, 3)
			var roll := Terrain.chance(col, row, 6)
			var sprite := CoverSprites.pick(from, shaded, haze, roll)
			slice.sprites.append(sprite)
			slice.summer_sprites.append(CoverSprites.pick(green, shaded, haze, roll))
			slice.feet.append(h)
			slice.tiles.append(tile)
			slice.corners.append(Vector2i(
				roundi(seen.x) - left - sprite.get_width() / 2, roundi(foot) - sprite.get_height() + 1))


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


static func _make_drifts() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.022
	noise.fractal_octaves = 3
	return noise


static func _make_flats() -> Dictionary:
	var out := {}
	for from: Array in [CoverSprites.pines[0], CoverSprites.aspens[0], CoverSprites.boulders[0]]:
		for sprite: Image in from:
			var size := sprite.get_size()
			if out.has(size):
				continue
			out[size] = []
			for step in FLAT_STEPS:
				for need: float in TREE_MARKS:
					var mark := _mark((step + 0.5) / FLAT_STEPS * MARKED_HEIGHT, need)
					var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RG8)
					img.fill(Color8(mark & 255, mark >> 8, 0))
					out[size].append(img)
	return out
