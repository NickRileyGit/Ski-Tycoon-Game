class_name LandCover
## What grows or sits on the land. Every tile (8 by 8 world pixels) holds at
## most one thing, and always the same thing, so a saved game only needs the
## list of tiles the player has cleared.

enum { NOTHING, PINE, ASPEN, BOULDER }

const TILE := 8
const ROCK_SEED := 2026
const ASPEN_SEED := 77

## Tiles the player has cleared, as a set. Replaced rather than changed, so a
## painter on another thread can keep reading the one it was given.
## Go through MountainView.set_cleared, which also repaints.
static var cleared := {}

static var _rock_fields := _make_noise(ROCK_SEED, 0.0022)
static var _aspen_groves := _make_noise(ASPEN_SEED, 0.006)


## Moves the boulder fields and groves for another mountain. Terrain.use calls it.
static func use(mountain: int) -> void:
	_rock_fields.seed = ROCK_SEED + mountain
	_aspen_groves.seed = ASPEN_SEED + mountain


static func has_trees(tile: Vector2i) -> bool:
	return _standing(tile) in [PINE, ASPEN]


## How many boulders are on a tile: 0 or 1.
static func boulders(tile: Vector2i) -> int:
	return 1 if _standing(tile) == BOULDER else 0


static func is_cleared(tile: Vector2i) -> bool:
	return cleared.has(tile)


static func clear(tiles: Array[Vector2i]) -> void:
	var next := cleared.duplicate()
	for tile in tiles:
		next[tile] = true
	cleared = next


## Where inside its tile the thing stands.
static func spot(tile: Vector2i) -> Vector2:
	return Vector2(
		tile.x * TILE + Terrain.chance(tile.x, tile.y, 1) * 7.0,
		tile.y * TILE + Terrain.chance(tile.x, tile.y, 2) * 7.0)


## What nature put on a tile, given its spot and the height of the ground there.
static func natural(tile: Vector2i, at: Vector2, height: float) -> int:
	var x := at.x
	var y := at.y
	if y < 12.0 or y > Terrain.ROAD.x - 6.0:   # Nothing on the road or in front of it.
		return NOTHING
	var roll := Terrain.chance(tile.x, tile.y, 3)
	var rockiness := rock_amount(at)
	if rockiness > 0.0 and height < 385.0 and y < 1430.0:
		if Terrain.chance(tile.x, tile.y, 4) < rockiness * 0.4:
			return BOULDER
		if roll < 0.3 + rockiness * 0.55:
			return NOTHING
	# Trees thin out near the tree line and stop at the top.
	if height > 376.0 - 14.0 * sin(x * 0.04) or (height > 335.0 and roll < 0.5) or roll < 0.08:
		return NOTHING
	if roll < 0.55 and sin(x * 0.011 + y * 0.006) + sin(y * 0.017 - x * 0.004) > 1.1:
		return NOTHING
	if roll < 0.6 and y > 1425.0:
		return NOTHING
	if height < 330.0 and Terrain.chance(tile.x, tile.y, 5) < 0.67 and _aspen_groves.get_noise_2d(x, y) > 0.27:
		return ASPEN
	return PINE


## 0 on clean ground, up to 1 in the middle of a boulder field.
static func rock_amount(world: Vector2) -> float:
	var more := Regions.ground(Terrain.mountain, world.x).y if Terrain.mountain else 0.0
	return clampf((_rock_fields.get_noise_2d(world.x, world.y) - 0.32 + more) * 4.0, 0.0, 1.0)


static func _standing(tile: Vector2i) -> int:
	if cleared.has(tile):
		return NOTHING
	var at := spot(tile)
	return natural(tile, at, Terrain.height_at(at))


static func _make_noise(noise_seed: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_octaves = 3
	return noise
