class_name Regions
## Invents a different mountain for every resort, out of areas that each ski their own way.
##
## The land is split into areas of WIDTH, forever left and right, and every edge falls between
## two plots. The first area always has a bit of everything. On each side of it the kinds are
## dealt like cards: every five areas hold one of each, in an order that depends on the resort.
## Inside an area the peaks and ridges are random, within what its kind allows.
## Safe to call from any thread.

const WIDTH := 1600          ## Five plots.
const START := 640           ## Where the first area begins, so that it is in view when a game opens.
const STRAY := 200.0         ## How far a ridge may reach into the area next door.
const MIX := 240.0           ## Bumps and boulders change over this much land around an edge.

## peaks: how many summits, least and most. tall: their height. crest: how wide the summit
## ridge is. Wide is gentle and narrow is steep, for every ridge.
## spurs: ridges running down from each peak. spread: how wide those are. steps: how far they run.
## front: the height of the mountain in front of the summits, and hub: how wide its ridges are.
## fan: how many ridges it has.
## bowl: how likely the mountain in front is a bowl that opens to the back. rough: bumps in the
## ground, where 1 is the first mountain's. rocks: more or fewer boulder fields than there.
const KINDS := {
	"easy": {"name": "Gentle slopes", "peaks": [1, 2], "tall": [200, 228], "crest": 265.0, "spurs": [1, 2], "spread": [170, 230], "steps": [2, 3],
		"front": [135, 165], "hub": [155, 210], "fan": 2, "bowl": 0.0, "rough": 0.6, "rocks": -0.1},
	"mixed": {"name": "A bit of everything", "peaks": [2, 2], "tall": [240, 285], "crest": 215.0, "spurs": [1, 2], "spread": [95, 200], "steps": [3, 4],
		"front": [175, 210], "hub": [105, 185], "fan": 3, "bowl": 0.35, "rough": 0.9, "rocks": 0.0},
	"hard": {"name": "Steep ridges", "peaks": [2, 3], "tall": [240, 280], "crest": 165.0, "spurs": [2, 2], "spread": [90, 125], "steps": [4, 5],
		"front": [185, 215], "hub": [95, 125], "fan": 3, "bowl": 0.2, "rough": 1.0, "rocks": 0.0},
	"extreme": {"name": "Extreme peaks", "peaks": [2, 3], "tall": [262, 285], "crest": 125.0, "spurs": [2, 3], "spread": [68, 92], "steps": [4, 5],
		"front": [205, 235], "hub": [75, 100], "fan": 4, "bowl": 0.2, "rough": 1.25, "rocks": 0.06},
	"bowls": {"name": "Big back bowls", "peaks": [1, 2], "tall": [230, 265], "crest": 185.0, "spurs": [0, 1], "spread": [120, 170], "steps": [2, 2],
		"front": [205, 235], "hub": [130, 160], "fan": 0, "bowl": 1.0, "rough": 0.9, "rocks": -0.04},
}


## Which area a spot is in. The first is 0.
static func at(x: float) -> int:
	return floori((x - START) / WIDTH)


static func left_of(area: int) -> int:
	return START + area * WIDTH


## The kind of an area, a key of KINDS.
static func kind(mountain: int, area: int) -> String:
	if area == 0:
		return "mixed"
	var place := absi(area) - 1
	var deal := place / KINDS.size()
	var rng := _dice(mountain, deal * 2 + int(area > 0), 1)
	var cards := KINDS.keys()
	for i in range(cards.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var card: String = cards[i]
		cards[i] = cards[j]
		cards[j] = card
	# The areas next to the first differ from it and from each other, so there is a choice early on.
	if deal == 0:
		while cards[0] == "mixed" or area > 0 and cards[0] == kind(mountain, -1):
			cards.push_back(cards.pop_front())
	return cards[place % cards.size()]


## What to call the area a spot is in.
static func name_at(mountain: int, x: float) -> String:
	return KINDS[kind(mountain, at(x))].name


## How bumpy (x) and how rocky (y) the land is. Changes gradually from one area to the next.
static func ground(mountain: int, x: float) -> Vector2:
	var area := at(x)
	var here: Dictionary = KINDS[kind(mountain, area)]
	var out := Vector2(here.rough, here.rocks)
	var along := x - left_of(area)
	var side := -1 if along < WIDTH / 2.0 else 1
	var to_edge := along if side < 0 else WIDTH - along
	if to_edge < MIX / 2.0:
		var next: Dictionary = KINDS[kind(mountain, area + side)]
		out = out.lerp(Vector2(next.rough, next.rocks), 0.5 - to_edge / MIX)
	return out


## The ridges of one area, each [spread, points], and each point x, y, height.
static func ridges(mountain: int, area: int) -> Array:
	var k: Dictionary = KINDS[kind(mountain, area)]
	var rng := _dice(mountain, area, 2)
	var left := left_of(area)
	var out := []
	var crest := [_pass(mountain, area)]
	var peaks := []
	var count := rng.randi_range(k.peaks[0], k.peaks[1])
	var gap := float(WIDTH) / count
	var tallest := rng.randi_range(0, count - 1)
	for i in count:
		var x := left + gap * (i + rng.randf_range(0.32, 0.68))
		var y := rng.randf_range(120, 210)
		# One peak of each area is as tall as its kind gets.
		var height := lerpf(k.tall[0], k.tall[1], rng.randf_range(0.8, 1.0) if i == tallest else rng.randf_range(0.0, 0.8))
		if i > 0:
			var before: Array = crest[-1]
			crest.append([(before[0] + x) / 2 + rng.randf_range(-50, 50), rng.randf_range(200, 310), minf(before[2], height) * rng.randf_range(0.76, 0.86)])
		crest.append([x - 55, y + 12, height - 6])
		crest.append([x + 55, y, height])
		peaks.append([x, y, height])
	crest.append(_pass(mountain, area + 1))
	out.append([k.crest, crest])
	for peak: Array in peaks:
		var spurs := rng.randi_range(k.spurs[0], k.spurs[1])
		var turn := 1.0 if rng.randf() < 0.5 else -1.0
		for i in spurs:
			# Several ridges fan out from one peak, so they don't run into each other.
			var lean := rng.randf_range(-0.6, 0.6) if spurs == 1 else turn * lerpf(-0.8, 0.8, float(i) / (spurs - 1)) + rng.randf_range(-0.2, 0.2)
			_run_down(out, rng, peak, lean, _wide(rng, k.spread, i), rng.randi_range(k.steps[0], k.steps[1]), left)
	if rng.randf() < k.bowl:
		_add_bowl(out, rng, k, left)
	else:
		_add_front(out, rng, k, left)
	return out


## A lower mountain in front of the summits, with ridges fanning out toward the road. The ground
## climbs from the valley behind it, so it has a back side too.
static func _add_front(out: Array, rng: RandomNumberGenerator, k: Dictionary, left: float) -> void:
	var hub := [left + rng.randf_range(0.32, 0.68) * WIDTH, rng.randf_range(660, 750), rng.randf_range(k.front[0], k.front[1])]
	for i: int in k.fan:
		_run_down(out, rng, hub, lerpf(-1.05, 1.05, float(i) / (k.fan - 1)) + rng.randf_range(-0.25, 0.25), _wide(rng, k.hub, i), 3, left)


## A horseshoe of a ridge, open toward the summits. Its inside is a wide bowl that skis away
## from the road, and shows from behind.
static func _add_bowl(out: Array, rng: RandomNumberGenerator, k: Dictionary, left: float) -> void:
	var middle := left + rng.randf_range(0.42, 0.58) * WIDTH
	var y := rng.randf_range(770, 840)
	var height := rng.randf_range(k.front[0], k.front[1])
	var half := rng.randf_range(430, 560)
	var spread: float = _wide(rng, k.hub, 0)
	var rim := []
	for i in 7:
		var side := i / 3.0 - 1.0
		rim.append([middle + side * half + rng.randf_range(-25, 25), y - 290.0 * side * side + rng.randf_range(-20, 20),
			height * (1.0 - 0.3 * side * side) * rng.randf_range(0.93, 1.0)])
	out.append([spread, rim])
	# Short ridges down the front, so that side isn't one flat wall.
	for i: int in [1, 3, 5]:
		_run_down(out, rng, rim[i], (i - 3) * 0.3 + rng.randf_range(-0.2, 0.2), spread * rng.randf_range(0.75, 1.1), 2, left)


static func _run_down(out: Array, rng: RandomNumberGenerator, from: Array, lean: float, spread: float, steps: int, left: float) -> void:
	var points := [from]
	var here := from
	for i in steps:
		var drop := rng.randf_range(140, 200)
		here = [clampf(here[0] + drop * (lean + rng.randf_range(-0.35, 0.35)), left - STRAY, left + WIDTH + STRAY),
			here[1] + drop, from[2] * lerpf(0.86, 0.34, float(i + 1) / steps)]
		points.append(here)
	out.append([spread, points])


## How wide the ridge with this number is. They take turns, so an area with a big range really has both.
static func _wide(rng: RandomNumberGenerator, spread: Array, number: int) -> float:
	var middle: float = (spread[0] + spread[1]) / 2.0
	return rng.randf_range(spread[0], middle) if number % 2 == 0 else rng.randf_range(middle, spread[1])


## The low point between an area and the one on its left.
static func _pass(mountain: int, area: int) -> Array:
	var rng := _dice(mountain, area, 3)
	return [left_of(area) + rng.randf_range(-60, 60), rng.randf_range(250, 380), rng.randf_range(135, 180)]


## The same numbers every time for the same resort, area and use.
static func _dice(mountain: int, area: int, use: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([mountain, area, use])
	return rng
