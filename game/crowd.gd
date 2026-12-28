class_name Crowd
extends RefCounted
## The skiers you can see. The rules decide how many are here and how long lines are;
## this moves them around at a speed that is nice to watch.

const LIFT_SPEED := {"tow": 22.0, "double": 26.0, "quad": 26.0, "six": 40.0}      ## px a second
const SKI_SPEED := {"green": 22.0, "blue": 30.0, "black": 38.0, "park": 24.0}
const GAP := {"tow": 9.0, "double": 30.0, "quad": 34.0, "six": 48.0}              ## px between riders or chairs
const MOST := 500
const SEATS := {"tow": 1, "double": 2, "quad": 4, "six": 6}
const CAR_SPEED := 60.0
const MOST_CARS := 14

var resort: Resort
var skiers: Array[Dictionary] = []
var slots := {}    ## lift id -> [{f, riders}]   f runs 0..1 up, 1..2 back down
var lines := {}    ## lift id -> [skier]
var cars: Array[Dictionary] = []   ## {x, y, lot, way, look}: way is 1 to the right, -1 to the left
var clock := 0.0
var _part := 0.0   ## of the day, because patrol opens some runs late
var _car_in := 0.0
var _arrive := 0.0

func _init(r: Resort) -> void:
	resort = r

func rebuild() -> void:
	var keep := {}
	for l in resort.lifts:
		keep[l.id] = true
		if not slots.has(l.id) or slots[l.id][0].kind != l.kind:
			for s: Dictionary in slots.get(l.id, []):
				for rider: Dictionary in s.riders:
					skiers.erase(rider)
			var n := maxi(4, roundi(l.bottom.distance_to(l.top) * 2.0 / GAP[l.kind]))
			var s := []
			for i in n:
				s.append({"f": i * 2.0 / n, "riders": [], "kind": l.kind})
			slots[l.id] = s
			lines.get_or_add(l.id, [])
	for id: int in slots.keys():
		if not keep.has(id):
			slots.erase(id)
			lines.erase(id)
	skiers = skiers.filter(func(s: Dictionary) -> bool:
		return (s.on != "run" or resort.find(s.id)) and (s.on == "run" or keep.has(s.id)))

## Sends everyone home at once.
func clear() -> void:
	skiers.clear()
	for id: int in slots:
		lines[id].clear()
		for s: Dictionary in slots[id]:
			s.riders = []

func target(day_part: float) -> int:
	if not resort.in_season() or not resort.today.get("open", false):
		return 0
	return mini(MOST, ceili(resort.today.visitors * 0.62 * SkiDay.fill(day_part)))

func step(dt: float, day_part: float) -> void:
	clock += dt
	_part = day_part
	_step_cars(dt, day_part)
	var want := target(day_part)
	_arrive += dt * maxf(2.0, want * 0.12)
	while _arrive > 1.0:
		_arrive -= 1.0
		if skiers.size() < want:
			_welcome()
	for l in resort.lifts:
		_step_lift(l, dt, want)
	var gone := {}
	for i in skiers.size():
		var s := skiers[i]
		if s.on == "run" and not _step_run(s, dt, want):
			gone[i] = true
	if gone:
		var stay: Array[Dictionary] = []
		for i in skiers.size():
			if not gone.has(i):
				stay.append(skiers[i])
		skiers = stay

func _welcome() -> void:
	var id := _pick_lift()
	if id < 0:
		return
	if lines[id].size() > _hoped(id, target(0.5)) + 5.0:
		return
	var r := randf()
	var level := "beginner" if r < 0.3 else "intermediate" if r < 0.8 else "expert"
	var s := {"look": randi() % 6, "board": randf() < 0.35, "level": level, "on": "line", "id": id, "i": 0.0, "wob": randf() * TAU, "pace": randf_range(0.8, 1.2)}
	skiers.append(s)
	lines[id].append(s)

## New arrivals start at a lift they can walk to. They ski or ride to the others.
func _pick_lift() -> int:
	var share: Dictionary = resort.today.get("lift_share", {})
	var near := share.keys().filter(func(id: int) -> bool: return resort.net.walk_lifts.has(id))
	var x: float = randf() * near.reduce(func(n: float, id: int) -> float: return n + share[id], 0.0)
	for id: int in near:
		x -= share[id]
		if x <= 0.0 and lines.has(id):
			return id
	return -1

func _step_lift(l: Dictionary, dt: float, want: int) -> void:
	var open := resort.net.open_lifts.has(l)
	var line: Array = lines[l.id]
	var busy: bool = slots[l.id].any(func(s: Dictionary) -> bool: return not s.riders.is_empty())
	if not open:
		for s: Dictionary in line:
			skiers.erase(s)
		line.clear()
		if not busy:
			return
		if resort.lift_care.is_broken(l.id):
			# The chairs hang still, and patrol gets people down one chair after another.
			if randf() < dt * 1.5:
				var full: Array = slots[l.id].filter(func(s: Dictionary) -> bool: return not s.riders.is_empty())
				for s: Dictionary in full[0].riders:
					skiers.erase(s)
				full[0].riders = []
			return
	# A lift stands still at night and moves while anyone is around.
	if want == 0 and not busy and line.is_empty():
		return
	while line.size() > 0 and skiers.size() > want + 4:
		skiers.erase(line.pop_back())
	var length: float = l.bottom.distance_to(l.top)
	var hoped := _hoped(l.id, want)
	var moving := open and resort.net.is_open_at(l.id, _part)     # Or the line waits for patrol.
	var seats: int = SEATS[l.kind]
	for slot: Dictionary in slots[l.id]:
		var was: float = slot.f
		slot.f += dt * LIFT_SPEED[l.kind] / length
		if was < 1.0 and slot.f >= 1.0:
			for s: Dictionary in slot.riders:
				if not _send_down(s, l):
					skiers.erase(s)
			slot.riders = []
		if slot.f >= 2.0:
			slot.f -= 2.0
			while moving and line.size() > 0 and slot.riders.size() < seats and (line.size() > hoped or randf() < 0.45):
				var s: Dictionary = line.pop_front()
				s.on = "lift"
				slot.riders.append(s)

## How long the line should look, from the wait the rules worked out.
func _hoped(id: int, want: int) -> float:
	var wait: float = resort.today.get("waits", {}).get(id, 0.0)
	return want * resort.today.get("lift_share", {}).get(id, 1.0) * wait / (wait + 7.0)

func _send_down(s: Dictionary, l: Dictionary) -> bool:
	var total := 0.0
	var picks := []
	for e: Dictionary in resort.net.from_lift[l.id]:
		if resort.net.is_open_at(e.run, _part):
			var like: float = 0.05 + Balance.SUITS[s.level][resort.find(e.run).rating]
			picks.append([e, like])
			total += like
	# Some step straight onto the next lift up. Everyone does when no run starts here.
	var next: Array = resort.net.onto[l.id].filter(func(id: int) -> bool: return lines.has(id) and resort.net.is_open_at(id, _part))
	if next and (picks.is_empty() or randf() < 0.35):
		s.on = "line"
		s.id = next.pick_random()
		lines[s.id].append(s)
		return true
	var x := randf() * total
	for p: Array in picks:
		x -= p[1]
		if x <= 0.0:
			s.on = "run"
			s.id = p[0].run
			s.i = float(p[0].idx)
			return true
	return false

## Cars drive along the valley road. In the morning they turn up to a parking lot, and later they leave.
func _step_cars(dt: float, day_part: float) -> void:
	var lots := resort.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "parking")
	if resort.plots.is_empty():
		return
	var open: bool = resort.in_season() and resort.today.get("open", false)
	_car_in -= dt
	if _car_in <= 0.0 and cars.size() < MOST_CARS:
		_car_in = randf_range(0.5, 1.6) if open else randf_range(3.0, 7.0)
		var way := 1.0 if randf() < 0.5 else -1.0
		var middle: float = lots.pick_random().at.x if lots else Land.rect(resort.plots.keys()[0]).get_center().x * 8.0
		var lot: Dictionary = lots.pick_random() if lots and open and randf() < 0.75 else {}
		var car := {"x": middle - way * 520.0, "y": lane(way), "way": way, "look": randi() % 6, "lot": lot, "out": false}
		if lot and day_part > 0.6:
			car.merge({"x": lot.at.x, "y": lot.at.y + 14.0, "out": true}, true)
		car.end = middle + way * 520.0
		cars.append(car)
	for car in cars:
		if car.out and car.y < lane(car.way):
			car.y = minf(lane(car.way), car.y + dt * CAR_SPEED * 0.6)
		elif car.lot and not car.out and absf(car.x - car.lot.at.x) < 2.0:
			car.y -= dt * CAR_SPEED * 0.6
		else:
			car.x += dt * CAR_SPEED * car.way
	cars = cars.filter(func(car: Dictionary) -> bool:
		return (car.end - car.x) * car.way > 0.0 and (car.lot.is_empty() or car.out or car.y > car.lot.at.y + 12.0))

static func lane(way: float) -> float:
	return (Terrain.ROAD.x + Terrain.ROAD.y) / 2.0 + way * 6.0

## False when the skier leaves.
func _step_run(s: Dictionary, dt: float, want: int) -> bool:
	var run := resort.find(s.id)
	if run.is_empty():
		return false
	var before: float = s.i
	s.i += dt * SKI_SPEED[run.rating] * s.pace / 4.0
	for k: Dictionary in resort.net.links[run.id]:
		if before < k.at and s.i >= k.at and resort.net.is_open_at(k.run, _part) and (k.at >= run.path.size() - 2 or randf() < 0.5):
			s.id = k.run
			s.i = float(k.idx)
			return true
	for e: Dictionary in resort.net.exits[run.id]:
		if before < e.idx and s.i >= e.idx and lines.has(e.lift):
			var open := resort.net.is_open(e.lift)
			if e.idx >= run.path.size() - 9 or randf() < 0.4:
				if not open or skiers.size() > want + 1:
					return false
				s.on = "line"
				s.id = e.lift
				lines[e.lift].append(s)
				return true
	return s.i < run.path.size() - 1
