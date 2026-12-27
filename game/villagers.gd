class_name Villagers
extends RefCounted
## People on foot in the village. The rules decide how many skiers came; this walks some of them
## from door to door along the streets, at a speed that is nice to watch.

const SPEED := 15.0          ## px a second
const MOST := 70
const LOCALS := 6            ## people about besides the skiers
const QUIET := 2             ## people about while the lifts are closed

var resort: Resort
var all: Array[Dictionary] = []
var sales: Array[Dictionary] = []   ## {at, text, t}: coins that float up when somebody buys
var doors := {}              ## shop id -> seconds its door stays open
var clock := 0.0
var _next := 0.0

func clear() -> void:
	all.clear()
	sales.clear()
	doors.clear()

func target() -> int:
	if not resort.in_season() or not resort.today.get("open", false):
		return QUIET
	return mini(MOST, LOCALS + roundi(sqrt(resort.today.visitors) * 1.2))

func step(dt: float) -> void:
	clock += dt
	_send_home()
	_next -= dt
	if _next <= 0.0 and all.size() < target():
		_next = 6.0 / target()
		all.append(_arrive(-1.0 if randf() < 0.5 else 1.0))
	for id: int in doors.keys():
		doors[id] -= dt
		if doors[id] <= 0.0:
			doors.erase(id)
	for s in sales:
		s.t += dt
	sales = sales.filter(func(s: Dictionary) -> bool: return s.t < 1.3)
	all = all.filter(func(p: Dictionary) -> bool: return _step(p, dt))

## Puts people everywhere at once, so the village isn't empty when you walk in.
func fill() -> void:
	while all.size() < target() * 0.8:
		var p := _arrive(1.0)
		p.at = Vector2(randf_range(0.0, VillageView.WIDTH), VillageView.STREETS.pick_random() + p.lane)
		_choose(p)
		all.append(p)

## When the lifts close, or the crowd shrinks, the people left over walk off at a brisk pace.
func _send_home() -> void:
	var extra := all.size() - target()
	for p in all:
		if extra <= 0:
			return
		extra -= 1
		p.pace = 3.0
		if p.goal != -1:
			p.stops = 0
			if p.inside > 0.0:
				_come_out(p, false)
			else:
				_choose(p)

func _arrive(side: float) -> Dictionary:
	var p := {"look": randi() % 6, "lane": randf_range(-1.0, 8.0), "pace": randf_range(0.8, 1.25), "stops": randi_range(1, 4),
		"path": [], "goal": 0, "inside": 0.0, "carry": "", "still": 0.0, "seat": randf()}
	p.at = Vector2(-150.0 if side < 0.0 else VillageView.WIDTH + 150.0, VillageView.STREETS.pick_random() + p.lane)
	_choose(p)
	var first := resort.find(p.goal)
	if first and first.get("kind", "") == "hotel":
		p.carry = "bag"     # Checking in.
	return p

## Where to next: a shop, the chalet, a rest by the tree, or home. Busy kinds of shop draw more people.
func _choose(p: Dictionary) -> void:
	p.inside = 0.0
	p.still = 0.0
	if p.stops <= 0:
		p.goal = -1
		p.path = way(p.at, Vector2(-150.0 if randf() < 0.5 else VillageView.WIDTH + 150.0, VillageView.STREETS.pick_random() + p.lane), p.lane)
		return
	p.stops -= 1
	var picks := [[-2, 0.25], [-3, 0.2]]
	for s in resort.open_shops():
		if s.id != p.goal:
			picks.append([s.id, 0.1 + SkiDay.buyers(s.kind, resort.shop_prices[s.kind]) * (1.0 + s.level * 0.5)])
	var x: float = randf() * picks.reduce(func(n: float, k: Array) -> float: return n + k[1], 0.0)
	for k: Array in picks:
		x -= k[1]
		if x <= 0.0:
			p.goal = k[0]
			break
	p.path = way(p.at, _spot(p), p.lane)

## Where somebody's goal is right now, or Vector2.INF if it is gone.
func _spot(p: Dictionary) -> Vector2:
	match p.goal:
		-2: return VillageView.door(-1)
		-3: return Vector2(VillageView.WIDTH / 2.0 + (-1.0 if p.seat < 0.5 else 1.0) * (20.0 + p.seat * 9.0), 162.0 + fmod(p.seat * 7.0, 1.0) * 16.0)
	var s := resort.find(p.goal)
	return VillageView.door(s.lot) if s and not resort.net.shut.has(s.id) else Vector2.INF

## The corners of a walk along the streets, never through a building.
static func way(from: Vector2, to: Vector2, lane: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a := _street(from.y) + lane
	var b := _street(to.y) + lane
	out.append(Vector2(from.x, a))
	if a != b:
		var best := INF
		var across := 0.0
		for x: float in VillageView.CROSSINGS:
			var far := absf(from.x - x) + absf(to.x - x)
			if far < best:
				best = far
				across = x + lane - 4.0
		out.append(Vector2(across, a))
		out.append(Vector2(across, b))
	out.append(Vector2(to.x, b))
	out.append(to)
	return out

static func _street(y: float) -> float:
	return VillageView.STREETS[0] if y < 140.0 else VillageView.STREETS[1]

## False when somebody has gone home.
func _step(p: Dictionary, dt: float) -> bool:
	if p.inside > 0.0:
		p.inside -= dt
		if p.inside <= 0.0:
			_come_out(p)
		return true
	if p.still > 0.0:
		p.still -= dt
		if p.still <= 0.0:
			_choose(p)
		return true
	var go: float = SPEED * p.pace * dt
	while go > 0.0 and p.path:
		var to: Vector2 = p.path[0]
		var far: float = p.at.distance_to(to)
		if far > go:
			p.at += (to - p.at) / far * go
			return true
		p.at = to
		go -= far
		p.path.pop_front()
	if p.path:
		return true
	if p.goal == -1:
		return false
	if p.goal == -3:
		p.still = randf_range(3.0, 8.0)
		return true
	var spot := _spot(p)
	if spot == Vector2.INF or spot.distance_to(p.at) > 2.0:
		_choose(p)     # It was moved or shut on the way.
		return true
	p.inside = randf_range(2.0, 5.0)
	if p.goal > 0:
		doors[p.goal] = 0.6
		if resort.find(p.goal).kind == "pools":
			p.inside = randf_range(7.0, 14.0)
	return true

func _come_out(p: Dictionary, paid := true) -> void:
	p.inside = 0.0
	var s := resort.find(p.goal)
	if s and s.type == "shop":
		p.at = VillageView.door(s.lot)
		doors[s.id] = 0.6
		if s.kind in ["rental", "coffee", "gift"]:
			p.carry = s.kind
		elif s.kind == "hotel":
			p.carry = ""
		if paid and resort.today.get("open", false) and resort.in_season():
			sales.append({"at": p.at - Vector2(0, 14), "text": "+%d" % resort.shop_prices[s.kind], "t": 0.0})
	_choose(p)
