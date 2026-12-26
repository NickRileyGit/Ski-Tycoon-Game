class_name Crowd
extends RefCounted
## The skiers you can see. The rules decide how many are here and how long lines are;
## this moves them around at a speed that is nice to watch.

const LIFT_SPEED := {"tow": 22.0, "double": 26.0}      ## px a second
const SKI_SPEED := {"green": 22.0, "blue": 30.0, "black": 38.0}
const GAP := {"tow": 9.0, "double": 30.0}              ## px between riders or chairs
const MOST := 500

var resort: Resort
var skiers: Array[Dictionary] = []
var slots := {}    ## lift id -> [{f, riders}]   f runs 0..1 up, 1..2 back down
var lines := {}    ## lift id -> [skier]
var clock := 0.0
var _arrive := 0.0

func _init(r: Resort) -> void:
	resort = r

func rebuild() -> void:
	var keep := {}
	for l in resort.lifts:
		keep[l.id] = true
		if not slots.has(l.id):
			var n := maxi(4, roundi(l.bottom.distance_to(l.top) * 2.0 / GAP[l.kind]))
			var s := []
			for i in n:
				s.append({"f": i * 2.0 / n, "riders": []})
			slots[l.id] = s
			lines[l.id] = []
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

func _pick_lift() -> int:
	var x := randf()
	var share: Dictionary = resort.today.get("lift_share", {})
	for id: int in share:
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
	# A lift stands still at night and moves while anyone is around.
	if want == 0 and not busy and line.is_empty():
		return
	while line.size() > 0 and skiers.size() > want + 4:
		skiers.erase(line.pop_back())
	var length: float = l.bottom.distance_to(l.top)
	var hoped := _hoped(l.id, want)
	var seats := 1 if l.kind == "tow" else 2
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
			while open and line.size() > 0 and slot.riders.size() < seats and (line.size() > hoped or randf() < 0.45):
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
		if resort.net.is_open(e.run):
			var like: float = 0.05 + Balance.SUITS[s.level][resort.find(e.run).rating]
			picks.append([e, like])
			total += like
	var x := randf() * total
	for p: Array in picks:
		x -= p[1]
		if x <= 0.0:
			s.on = "run"
			s.id = p[0].run
			s.i = float(p[0].idx)
			return true
	return false

## False when the skier leaves.
func _step_run(s: Dictionary, dt: float, want: int) -> bool:
	var run := resort.find(s.id)
	if run.is_empty():
		return false
	var before: float = s.i
	s.i += dt * SKI_SPEED[run.rating] * s.pace / 4.0
	for k: Dictionary in resort.net.links[run.id]:
		if before < k.at and s.i >= k.at and resort.net.is_open(k.run) and (k.at >= run.path.size() - 2 or randf() < 0.5):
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
