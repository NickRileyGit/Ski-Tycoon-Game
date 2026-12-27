class_name ParkRiders
extends RefCounted
## People riding the terrain park on screen. They pick a lane, hit whatever stands in it, and leave at the bottom.
## The rules decide how many riders came; this only shows some of them.

const SPEED := 34.0          ## px a second down the hill
const ACROSS := 60.0         ## px a second when changing lanes
const MOST := 18
const FALLS := 0.05          ## of landings
## Jumps: where the lip and the landing are, as parts of the feature's length, and px of height in between.
const JUMPS := {"kicker": [0.36, 0.76, 8.0, 0], "table": [0.34, 0.8, 14.0, 1], "jump": [0.27, 0.82, 22.0, 2], "bigair": [0.40, 0.8, 34.0, 3]}   ## the last number is turns in the air
const ARCH := {"box": 0.0, "rail": 0.0, "rainbow": 17.0}
const PIPES := {"halfpipe": [33.0, 7.0, 1.5], "superpipe": [44.0, 15.0, 2.0]}   ## px from middle to wall, px above it, times across and back

var resort: Resort
var park := {}
var all: Array[Dictionary] = []
var clock := 0.0
var _next := 0.0

func enter(r: Resort, p: Dictionary) -> void:
	resort = r
	park = p
	all.clear()
	# Spread down the hill, so it isn't empty when you walk in.
	while all.size() < target() * 0.8:
		var one := _arrive()
		var row := randi() % Balance.PARK_ROWS
		var free := range(Balance.PARK_LANES).filter(func(lane: int) -> bool: return _can_start(lane, row))
		if free:
			one.lane = free.pick_random()
			one.x = ParkView.centre(one.lane)
			one.y = ParkView.TOP_ROW + row * ParkView.ROW
			one.row = row
		all.append(one)

func target() -> int:
	if not resort.net.open_runs.has(park) or not resort.today.get("open", false):
		return 0
	return mini(MOST, mini(3 + roundi(Resort.park_rating(park) * 0.15), resort.today.items[park.id].skiers))

func step(dt: float) -> void:
	clock += dt
	_next -= dt
	if _next <= 0.0 and all.size() < target():
		_next = 8.0 / target()
		all.append(_arrive())
	all = all.filter(func(p: Dictionary) -> bool: return _step(p, dt))

func _arrive() -> Dictionary:
	var p := {"look": randi() % 6, "board": randf() < 0.6, "pace": randf_range(0.85, 1.2), "y": ParkView.TOP_ROW - 22.0, "row": -1, "down": 0.0, "wob": randf() * TAU, "turn": 1.0 if randf() < 0.5 else -1.0}
	p.lane = _pick_lane(1, 0, true)
	p.x = ParkView.centre(1) + randf_range(-30.0, 30.0)
	return p

func _can_start(lane: int, row: int) -> bool:
	var f := feature_at(lane, row)
	return f.is_empty() or f.spot / Balance.PARK_LANES == row

## The finished feature on a place, or empty.
func feature_at(lane: int, row: int) -> Dictionary:
	var spot := row * Balance.PARK_LANES + lane
	for f: Dictionary in park.features:
		if (spot - f.spot) % Balance.PARK_LANES == 0 and spot >= f.spot and spot < f.spot + Balance.FEATURES[f.kind].rows * Balance.PARK_LANES:
			return f
	return {}

## Mostly straight on, but good features pull people over from the next lane.
func _pick_lane(from: int, row: int, any := false) -> int:
	var sum := 0.0
	var picks := []
	for lane in Balance.PARK_LANES:
		if not _can_start(lane, row) or not any and absi(lane - from) > 1:
			continue
		var f := feature_at(lane, row)
		var like := 0.3 + (sqrt(Balance.FEATURES[f.kind].thrill) if f else 0.0)
		if lane == from and not any:
			like *= 4.0
		picks.append([lane, like])
		sum += like
	var x := randf() * sum
	for p: Array in picks:
		x -= p[1]
		if x <= 0.0:
			return p[0]
	return from

## False once somebody has left.
func _step(p: Dictionary, dt: float) -> bool:
	if p.down > 0.0:
		p.down -= dt
		return true
	var there := ParkView.centre(p.lane)
	var fast: float = SPEED * p.pace
	if absf(p.x - there) > 1.0:
		p.x = move_toward(p.x, there, ACROSS * p.pace * dt)
		fast *= 0.12     # Riding across the hill hardly takes them down it.
	var before := pose(p)
	p.y += fast * dt
	var row := floori((p.y - ParkView.TOP_ROW) / ParkView.ROW)
	# Look ahead just before the next row, once clear of anything here.
	if row > p.row and row < Balance.PARK_ROWS:
		p.row = row
	var ahead: float = (p.y - ParkView.TOP_ROW) / ParkView.ROW - row
	if ahead > 0.88 and row >= 0 and row + 1 < Balance.PARK_ROWS and p.get("chose", -1) != row:
		p.chose = row
		if _can_start(p.lane, row + 1):
			p.lane = _pick_lane(p.lane, row + 1)
	if before.up > 0.0 and pose(p).up <= 0.0 and before.air and randf() < FALLS:
		p.down = 1.4
	return p.y < ParkView.BOTTOM + 60.0

## A point on a rail or box, from the middle top of its place. u goes from 0 to 1. One with an arch goes across the hill.
static func on_slide(u: float, arch: float, across := arch > 0.0) -> Vector2:
	if across:
		return Vector2(-24.0 + 48.0 * u, 25.0 + 5.0 * u - arch * sin(u * PI))
	return Vector2(-9.0 + 18.0 * u, 6.0 + 28.0 * u)

## Where somebody is drawn: at their feet, how far that is above their shadow, and how far they have turned.
func pose(p: Dictionary) -> Dictionary:
	var out := {"at": Vector2(p.x + sin(clock * 2.4 + p.wob) * 3.0, p.y), "up": 0.0, "turn": 0.0, "air": false, "grind": false}
	var row := floori((p.y - ParkView.TOP_ROW) / ParkView.ROW)
	if row < 0 or row >= Balance.PARK_ROWS or absf(p.x - ParkView.centre(p.lane)) > 1.0:
		return out
	var f := feature_at(p.lane, row)
	if f.is_empty():
		return out
	var y0: float = ParkView.TOP_ROW + f.spot / Balance.PARK_LANES * ParkView.ROW
	var u: float = (p.y - y0) / (Balance.FEATURES[f.kind].rows * ParkView.ROW)
	var middle := ParkView.centre(p.lane)
	if JUMPS.has(f.kind):
		var j: Array = JUMPS[f.kind]
		out.at.x = middle
		var t := inverse_lerp(j[0], j[1], u)
		if t > 0.0 and t < 1.0:
			out.up = sin(t * PI) * j[2]
			out.turn = roundf(t * 4.0 * j[3]) / 4.0 * p.turn
			out.air = true
	elif PIPES.has(f.kind):
		var j: Array = PIPES[f.kind]
		var swing: float = sin(u * TAU * j[2]) * p.turn
		out.at.x = middle + clampf(swing * 1.25, -1.0, 1.0) * j[0]
		var over := (absf(swing) - 0.8) / 0.2
		if over > 0.0:
			out.up = over * j[1]
			out.turn = 0.5 * p.turn if over > 0.6 else 0.0
	elif f.kind == "stairs":
		out.at.x = middle
		out.up = 6.0 if u > 0.05 and u < 0.7 else 0.0
		out.grind = out.up > 0.0
	else:
		# Onto one end, along the bar, and back to the middle of the lane.
		var t := inverse_lerp(0.2, 0.8, u)
		var arch: float = ARCH[f.kind]
		var along := on_slide(clampf(t, 0.0, 1.0), 0.0, arch > 0.0)
		if t < 0.0:
			along = along * (u / 0.2)
		elif t > 1.0:
			along = along.lerp(Vector2(0, ParkView.ROW), (u - 0.8) / 0.2)
		else:
			out.up = arch * sin(t * PI) + 1.0
			out.grind = true
		out.at = Vector2(middle, y0) + along
	return out
