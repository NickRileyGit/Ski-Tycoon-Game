class_name Terrain
## The shape of the land: one height for every spot on the ground.
##
## World units are art pixels, about 10 feet each. x runs left to right with no
## limit. y runs from the summit ridge (0) down to the valley floor (DEPTH).
## Heights are worked out in strips and cached. Safe to call from any thread.
##
## Every resort has a mountain number, which decides its land. Regions invents them all but
## number 0, the first mountain, which every resort had before they each got their own.

const DEPTH := 1500          ## Summit ridge to valley floor.
const PICTURE_TOP := 560     ## Where height 0 at y 0 lands in the picture.
const PICTURE_HEIGHT := 1312
const TILT := 0.5            ## How much the angled view squashes y.
const ROAD := Vector2(1444, 1476) ## The valley road runs between these two y values.
const MAX_HEIGHT := 600.0    ## Nothing is taller than this.

## Heights are exaggerated for looks. This turns them back into real slopes.
const SLOPE_PCT := 37.0

const CELL := 4              ## One height sample every 4 pixels.
const STRIP_WIDTH := 256     ## World width of one cached strip.
const STRIP_COLS := STRIP_WIDTH / CELL
const ROWS := DEPTH / CELL + 3
const MAX_CACHED_STRIPS := 96

const MASSIF_WIDTH := 2800   ## Each group of peaks on the first mountain spans this much land.

## The approved first mountain, at x 0 to 2800. Each ridge is [spread, points], and
## each point is x, y, height.
const HOME_RIDGES := [
	[230.0, [[-60, 480, 100], [250, 300, 170], [560, 205, 235], [760, 185, 255], [1040, 225, 215], [1290, 130, 280], [1450, 120, 285], [1720, 200, 225], [1960, 150, 268], [2140, 155, 272], [2420, 270, 220], [2860, 470, 120]]],
	[140.0, [[725, 190, 250], [600, 340, 215], [490, 470, 190], [310, 690, 150], [200, 900, 75]]],
	[115.0, [[1377, 125, 280], [1445, 300, 205], [1330, 470, 125]]],
	[165.0, [[1200, 705, 205], [1290, 715, 208], [1110, 830, 175], [960, 960, 140], [780, 1130, 75]]],
	[150.0, [[1290, 715, 208], [1400, 850, 175], [1580, 960, 155], [1760, 1120, 85]]],
	[95.0, [[1240, 715, 205], [1270, 930, 150], [1330, 1120, 75]]],
	[130.0, [[2053, 150, 270], [2090, 360, 200], [2210, 560, 180], [2310, 710, 185], [2430, 930, 125], [2520, 1130, 60]]],
	[105.0, [[2053, 150, 270], [1890, 350, 180], [1800, 520, 105]]],
	[125.0, [[2420, 270, 220], [2620, 520, 150], [2700, 760, 95]]],
]

const BACK_TOP := 225        ## Where height 0 at y DEPTH lands when seen from behind.
const BACK_HEIGHT := 610     ## The picture from behind is shorter.

## Which side the player is looking from. Changes where the ground lands in the
## picture, never the ground itself. The painters are told separately.
static var from_behind := false

## The view from above tips the land toward you and flattens it, so no ridge hides
## anything and both sides show at once.
const ABOVE_TOP := 250
const ABOVE_HEIGHT := 1750
const ABOVE_TILT := 1.0
const ABOVE_RISE := 0.5      ## How much of its height the land keeps.
static var from_above := false

## The mountain being played. Change it with use().
static var mountain := 0

static var _lock := Mutex.new()
static var _strips := {}


## Switches to another mountain. Nothing may be painting while it changes.
static func use(number: int) -> void:
	if number == mountain:
		return
	mountain = number
	_lock.lock()
	_strips.clear()
	_lock.unlock()
	BackSide.forget()
	LandCover.use(number)


## A number for a new resort's mountain.
static func new_mountain() -> int:
	return randi_range(1, 0x7fffffff)


## Height of the ground at a spot, in art pixels.
static func height_at(world: Vector2) -> float:
	var gx := world.x / CELL
	var gy := clampf(world.y / CELL, 0.0, ROWS - 1.01)
	var col := floori(gx)
	var row := int(gy)
	var a := gx - col
	var b := gy - row
	return lerpf(
		lerpf(_sample(col, row), _sample(col + 1, row), a),
		lerpf(_sample(col, row + 1), _sample(col + 1, row + 1), a), b)


## How steep the ground is at a spot, straight downhill. 25 means 25%.
static func slope_pct_at(world: Vector2) -> float:
	var dx := height_at(world + Vector2(4, 0)) - height_at(world - Vector2(4, 0))
	var dy := height_at(world + Vector2(0, 4)) - height_at(world - Vector2(0, 4))
	return SLOPE_PCT * Vector2(dx, dy).length() / 8.0


## Where a spot on the ground lands in the flat picture. The picture is the
## space that Node2Ds live in, so the camera scrolls and zooms it.
static func to_picture(world: Vector2, lift_px := 0.0) -> Vector2:
	if from_behind:
		return Vector2(-world.x, BACK_TOP + (DEPTH - world.y) * TILT - height_at(world) - lift_px)
	if from_above:
		return Vector2(world.x, ABOVE_TOP + world.y * ABOVE_TILT - height_at(world) * ABOVE_RISE - lift_px)
	return Vector2(world.x, PICTURE_TOP + world.y * TILT - height_at(world) - lift_px)


static func picture_height() -> float:
	return BACK_HEIGHT if from_behind else ABOVE_HEIGHT if from_above else PICTURE_HEIGHT


## About where the highest peaks reach in the picture.
static func summit_line() -> float:
	return BACK_TOP if from_behind else 75.0


## 1 when a bigger world x is further right on screen, -1 from behind.
static func rightward() -> float:
	return -1.0 if from_behind else 1.0


## The ground you see at a point in the picture. Vector2.INF if it is sky.
static func to_world(picture: Vector2) -> Vector2:
	if from_behind:
		return _to_world_from_behind(picture)
	var y := float(DEPTH)
	var line := to_picture(Vector2(picture.x, y)).y
	if picture.y >= line:
		return Vector2(picture.x, y)
	while y > 0.0:
		var next_y := maxf(0.0, y - 2.0)
		var next_line := to_picture(Vector2(picture.x, next_y)).y
		if next_line <= picture.y:
			return Vector2(picture.x, lerpf(y, next_y, inverse_lerp(line, next_line, picture.y)))
		y = next_y
		line = next_line
	return Vector2.INF


## True if nearer ground covers this spot. lift_px is how far above the ground
## to look, for example a chair on a lift.
static func is_hidden(world: Vector2, lift_px := 0.0) -> bool:
	var line := to_picture(world, lift_px).y - 2.0
	if from_behind:
		var first := BackSide.start_y(world.x)
		if world.y < first:
			return true
		var near := world.y - 5.0
		while near >= first and BACK_TOP + (DEPTH - near) * TILT - MAX_HEIGHT < line:
			if to_picture(Vector2(world.x, near)).y < line:
				return true
			near -= 5.0
		return to_picture(Vector2(world.x, first)).y < line
	var y := world.y + 5.0
	var top := ABOVE_TOP if from_above else PICTURE_TOP
	var tilt := ABOVE_TILT if from_above else TILT
	var rise := ABOVE_RISE if from_above else 1.0
	# Ground this far forward would need to be taller than MAX_HEIGHT.
	while y < DEPTH and top + y * tilt - MAX_HEIGHT * rise < line:
		if to_picture(Vector2(world.x, y)).y < line:
			return true
		y += 5.0
	return false


## How much of a straight line over the ground is out of sight, in art pixels.
static func hidden_between(a: Vector2, b: Vector2) -> float:
	var steps := ceili(a.distance_to(b) / 5.0)
	var hidden := 0
	for i in range(1, steps):
		hidden += int(is_hidden(a.lerp(b, float(i) / steps)))
	return hidden * 5.0


static func _to_world_from_behind(picture: Vector2) -> Vector2:
	var x := -picture.x
	var y := BackSide.start_y(x)
	var line := to_picture(Vector2(x, y)).y
	if picture.y > line + 2.0:     # is_hidden allows the same 2 pixels.
		return Vector2.INF         # In the clouds at the bottom.
	if picture.y >= line:
		return Vector2(x, y)
	while y < DEPTH:
		var next_y := minf(DEPTH, y + 2.0)
		var next_line := to_picture(Vector2(x, next_y)).y
		if next_line <= picture.y:
			return Vector2(x, lerpf(y, next_y, inverse_lerp(line, next_line, picture.y)))
		y = next_y
		line = next_line
	return Vector2.INF


## Heights for one strip, stored column by column (ROWS values per column).
static func strip(index: int) -> PackedFloat32Array:
	_lock.lock()
	var found: Variant = _strips.get(index)
	_lock.unlock()
	if found != null:
		return found
	var made := _make_strip(index)
	_lock.lock()
	if _strips.size() >= MAX_CACHED_STRIPS:
		_strips.erase(_strips.keys()[0])
	_strips[index] = made
	_lock.unlock()
	return made


## A repeatable random number from 0 to 1 for a pair of whole numbers.
static func chance(x: int, y: int, salt: int) -> float:
	var n := x * 374761393 + y * 668265263 + salt * 974634777
	n = ((n ^ (n >> 13)) & 0xffffffff) * 1274126177
	n = ((n ^ (n >> 16)) & 0xffffffff) * 1911520717
	return ((n ^ (n >> 15)) & 0xffffff) / 16777216.0


static func _sample(col: int, row: int) -> float:
	var index := floori(float(col) / STRIP_COLS)
	return strip(index)[(col - index * STRIP_COLS) * ROWS + row]


static func _make_strip(index: int) -> PackedFloat32Array:
	var left := index * STRIP_WIDTH
	var segments := _segments_near(left, left + STRIP_WIDTH)
	var out := PackedFloat32Array()
	out.resize(STRIP_COLS * ROWS)
	var at := 0
	for col in STRIP_COLS:
		var x := float(left + col * CELL)
		var rough := Regions.ground(mountain, x).x if mountain else 1.0
		for row in ROWS:
			out[at] = _raw_height(x, float(row * CELL), segments, rough)
			at += 1
	return out


static func _raw_height(x: float, y: float, segments: PackedFloat64Array, rough: float) -> float:
	# Bend the ridges a little so none of them look ruler-straight.
	var wx := x + 16.0 * sin(y * 0.021) + 9.0 * sin(y * 0.047 + x * 0.01)
	var wy := y + 14.0 * sin(x * 0.019) + 8.0 * sin(x * 0.051)
	var sum := 0.0
	for i in range(0, segments.size(), 8):
		var ox := wx - segments[i]
		var oy := wy - segments[i + 1]
		var dx := segments[i + 3]
		var dy := segments[i + 4]
		var t := clampf((ox * dx + oy * dy) / segments[i + 6], 0.0, 1.0)
		ox -= t * dx
		oy -= t * dy
		var spread := segments[i + 7]
		var d2 := (ox * ox + oy * oy) / (spread * spread)
		if d2 < 16.0:
			var c := (segments[i + 2] + t * segments[i + 5]) * exp(-0.8 * pow(d2, 0.875))
			c *= c
			sum += c * c
	var apron := maxf(0.0, 1.0 - y / 1400.0)
	var bumps := rough * clampf((1420.0 - y) / 250.0, 0.0, 1.0)
	return pow(sum, 0.25) + 165.0 * pow(apron, 1.15) + bumps * (
		5.0 * sin(x * 0.037 + y * 0.013)
		+ 4.0 * sin(y * 0.041 - x * 0.015)
		+ 3.0 * sin(x * 0.083 + y * 0.06))


## Ridge pieces close enough to matter, as x, y, height, then the change in
## each to the far end, length squared, and spread.
static func _segments_near(left: float, right: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var middle := Regions.at(left) if mountain else floori(left / MASSIF_WIDTH)
	for group in range(middle - 1, middle + 2):
		for ridge: Array in Regions.ridges(mountain, group) if mountain else _ridges(group):
			var spread: float = ridge[0]
			var points: Array = ridge[1]
			var reach := spread * 4.0 + 30.0
			for i in points.size() - 1:
				var a: Array = points[i]
				var b: Array = points[i + 1]
				if maxf(a[0], b[0]) < left - reach or minf(a[0], b[0]) > right + reach:
					continue
				var dx: float = b[0] - a[0]
				var dy: float = b[1] - a[1]
				out.append_array(PackedFloat64Array([a[0], a[1], a[2], dx, dy, b[2] - a[2], dx * dx + dy * dy, spread]))
	return out


## The first mountain. Massif 0 is the approved one, and the rest are invented from their
## number. Resorts have been built on this land, so it must never change.
static func _ridges(massif: int) -> Array:
	if massif == 0:
		return HOME_RIDGES
	var rng := RandomNumberGenerator.new()
	rng.seed = massif * 7919 + 17
	var left := massif * MASSIF_WIDTH
	var ridges := []
	var crest := [_pass_between(massif)]
	var peaks := []
	var count := rng.randi_range(2, 4)
	var gap := float(MASSIF_WIDTH) / count
	for i in count:
		var px := left + gap * (i + rng.randf_range(0.35, 0.65))
		var py := rng.randf_range(120, 210)
		var height := rng.randf_range(228, 288)
		if i > 0:
			var before: Array = crest[-1]
			crest.append([(before[0] + px) / 2 + rng.randf_range(-60, 60), rng.randf_range(200, 310), rng.randf_range(185, 225)])
		crest.append([px - 65, py + 12, height - 6])
		crest.append([px + 65, py, height])
		peaks.append([px, py, height])
	crest.append(_pass_between(massif + 1))
	ridges.append([230.0, crest])
	for peak: Array in peaks:
		var lean := rng.randf_range(-0.75, 0.75)
		_add_spur(ridges, rng, peak, lean, rng.randf_range(115, 145), rng.randi_range(3, 5))
		if rng.randf() < 0.6:
			_add_spur(ridges, rng, peak, -signf(lean) * rng.randf_range(0.5, 1.0), 105.0, 2)
	# A lower mountain standing in front, with its own ridges fanning out.
	var hub := [left + rng.randf_range(0.25, 0.75) * MASSIF_WIDTH, rng.randf_range(640, 760), rng.randf_range(170, 212)]
	for lean: float in [rng.randf_range(-1.3, -0.7), rng.randf_range(-0.2, 0.3), rng.randf_range(0.7, 1.3)]:
		_add_spur(ridges, rng, hub, lean, rng.randf_range(100, 165), 3)
	return ridges


## The low point where two massifs meet, named by the one on its right.
static func _pass_between(massif: int) -> Array:
	if massif == 0:
		return HOME_RIDGES[0][1][0]
	if massif == 1:
		return HOME_RIDGES[0][1][-1]
	return [massif * MASSIF_WIDTH + chance(massif, 1, 5) * 200 - 100,
		260 + chance(massif, 2, 5) * 200, 120 + chance(massif, 3, 5) * 80]


static func _add_spur(ridges: Array, rng: RandomNumberGenerator, from: Array, lean: float, spread: float, steps: int) -> void:
	var points := [from]
	var at := from
	for i in steps:
		var drop := rng.randf_range(150, 215)
		at = [at[0] + drop * (lean + rng.randf_range(-0.4, 0.4)), at[1] + drop, from[2] * lerpf(0.86, 0.34, float(i + 1) / steps)]
		points.append(at)
	ridges.append([spread, points])
