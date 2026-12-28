class_name BackSide
## Finds the ground that ridges hide from the front, so the mountain can also be
## looked at from behind.
##
## From behind, everything nearer than the valley at the foot of the back slopes
## would be in the way. The view starts just past that valley instead, at
## start_y, and a bank of cloud covers the edge. Safe to call from any thread.

const COLUMN := 32           ## Ground is searched every this many pixels.
const NEAREST := 200         ## Nothing further up the mountain counts, so the summit is left out.
const FURTHEST := 1300
const ROOM := 50.0           ## Ground shown on the near side of the valley.
const USUAL := 560.0         ## Where the view starts if there is no valley around.
const WORTH_SEEING := 45.0   ## A back slope at least this tall gets a button.

static var _lock := Mutex.new()
static var _folds := {}
static var _starts := {}


## For when the land itself changes.
static func forget() -> void:
	_lock.lock()
	_folds.clear()
	_starts.clear()
	_lock.unlock()


## The tallest back slope in one column: x is the valley, y the ridge, z how far
## the ground climbs between them.
static func fold(column: int) -> Vector3:
	_lock.lock()
	var found: Variant = _folds.get(column)
	_lock.unlock()
	if found != null:
		return found
	var out := Vector3.ZERO
	var low := INF
	var valley := 0
	for y in range(NEAREST, FURTHEST, 8):
		var h := Terrain.height_at(Vector2(column * COLUMN, y))
		if h < low:
			low = h
			valley = y
		if h - low > out.z:
			out = Vector3(valley, y, h - low)
	if out.x < NEAREST + 60:
		out = Vector3.ZERO     # Its valley is up by the summit, too far back to show.
	_lock.lock()
	_folds[column] = out
	_lock.unlock()
	return out


## The first ground you see from behind. It follows the big valleys and drifts
## smoothly between them.
static func start_y(x: float) -> float:
	var at := x / COLUMN
	var column := floori(at)
	return lerpf(_start(column), _start(column + 1), at - column)


## Ridge tops with a back slope worth building on, between two x positions.
static func peaks(from: float, to: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for column in range(ceili(from / COLUMN), floori(to / COLUMN) + 1):
		var here := fold(column)
		if here.z < WORTH_SEEING:
			continue
		var top := true
		for near in range(column - 6, column + 7):
			# On a tie, the one on the left wins.
			if fold(near).z > here.z or near < column and fold(near).z == here.z:
				top = false
				break
		if top:
			out.append(Vector2(column * COLUMN, here.y))
	return out


static func _start(column: int) -> float:
	_lock.lock()
	var found: Variant = _starts.get(column)
	_lock.unlock()
	if found != null:
		return found
	var weights := 20.0
	var sum := USUAL * weights
	for near in range(column - 8, column + 9):
		var f := fold(near)
		var weight := pow(maxf(0.0, f.z - 15.0), 2.0) * exp(-pow((near - column) / 2.5, 2.0))
		weights += weight
		sum += f.x * weight
	var out := sum / weights - ROOM
	_lock.lock()
	_starts[column] = out
	_lock.unlock()
	return out
