class_name Land
extends RefCounted
## Splits the mountain into plots and prices them. Plot (0, 3) is a column and a band;
## columns run forever left and right, bands stop at the summit and the valley road.

const HARDER := {"blue": 0.25, "black": 0.4}   ## the slope each rating starts at
const COLS := 40
const ROWS := 42
const TOP_ROW := 0
const BANDS := 4             ## band 3 touches the valley road

static func rect(plot: Vector2i) -> Rect2i:
	return Rect2i(plot.x * COLS, TOP_ROW + plot.y * ROWS, COLS, ROWS)

static func at_tile(tile: Vector2i) -> Vector2i:
	return Vector2i(floori(tile.x / float(COLS)), floori((tile.y - TOP_ROW) / float(ROWS)))

static func at_world(p: Vector2) -> Vector2i:
	return at_tile(tile_of(p))

static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / Balance.TILE), floori(p.y / Balance.TILE))

static func exists(plot: Vector2i) -> bool:
	return plot.y >= 0 and plot.y < BANDS

static func neighbours(plot: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if exists(plot + d):
			out.append(plot + d)
	return out

static func slope(terrain: Object, p: Vector2) -> float:
	var dx: float = terrain.height_at(p + Vector2(4, 0)) - terrain.height_at(p - Vector2(4, 0))
	var dy: float = terrain.height_at(p + Vector2(0, 4)) - terrain.height_at(p - Vector2(0, 4))
	return Balance.SLOPE_SCALE * Vector2(dx, dy).length() / 8.0

## What the land is like and what the ground alone is worth. Resort.land_price adds height and demand.
static func survey(terrain: Object, plot: Vector2i) -> Dictionary:
	var r := rect(plot)
	var kinds := {"green": 0, "blue": 0, "black": 0}
	var n := 0
	var lo := INF
	var hi := -INF
	var boulders := 0
	for y in range(r.position.y, r.end.y, 2):
		for x in range(r.position.x, r.end.x, 2):
			var p := Vector2(x + 0.5, y + 0.5) * Balance.TILE
			var h: float = terrain.height_at(p)
			lo = minf(lo, h)
			hi = maxf(hi, h)
			var s := slope(terrain, p)
			n += 1
			if s > 0.06:
				kinds[rating(s)] += 1
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if terrain.boulders(Vector2i(x, y)):
				boulders += 1
	var gentle: float = kinds.green / float(n)
	var steady: float = kinds.blue / float(n)
	var steep: float = kinds.black / float(n)
	# The best land has room for every kind of skier.
	var terrain_score := clampf(0.25 + gentle * 0.7 + steady * 0.9 + steep * 0.35, 0.0, 1.0)
	var drop := (hi - lo) * Balance.SLOPE_SCALE * Balance.FT_PER_PX
	var drop_score := clampf(drop / 700.0, 0.2, 1.4)
	var rocky: float = boulders / float(COLS * ROWS)
	var price := Balance.LAND_BASE * (0.35 + 0.4 * terrain_score + 0.35 * drop_score)
	price *= 1.0 - clampf(rocky * 4.0, 0.0, 0.45)
	return {
		"ground": int(roundf(price / 1000.0) * 1000), "drop_ft": int(drop), "gentle": gentle, "steady": steady,
		"steep": steep, "boulders": boulders, "rocky": rocky, "height": Balance.LAND_HEIGHT[plot.y],
	}

static func rating(s: float) -> String:
	return "green" if s < HARDER.blue else "blue" if s < HARDER.black else "black"
