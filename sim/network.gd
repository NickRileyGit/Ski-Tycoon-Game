class_name Network
extends RefCounted
## Works out which lifts reach which runs, what is roped off, and what skiers can get to.

const NO_RUN := "No open run starts at the top"

var resort: WeakRef
var _shape := []      ## the runs and lifts the maps below were worked out for
var from_lift := {}   ## lift id -> [{run, idx}]       runs you can ski from its top
var onto := {}        ## lift id -> [lift ids]          lifts that start a short walk from its top
var exits := {}       ## run id  -> [{lift, idx}]      lifts you can reach from it
var links := {}       ## run id  -> [{run, at, idx}]   leave at `at`, join the other run at `idx`
var shut := {}        ## id -> project name            closed by construction
var walk_lifts := {}  ## id -> true                    lifts people can walk to from an open chalet
var open_lifts: Array[Dictionary] = []
var open_runs: Array[Dictionary] = []
var problems := {}    ## id -> why it isn't open
var late := false     ## some runs open only after patrol has cleared them
var early := {}       ## id -> true                    what is open before that, when late

func _init(r: Resort) -> void:
	resort = weakref(r)

func rebuild() -> void:
	var r: Resort = resort.get_ref()
	shut = {}
	problems = {}
	for p in r.projects:
		if p.started:
			for i: Dictionary in closed_by(p):
				shut[i.id] = p.item.name
	var shape := (r.runs + r.lifts).map(func(i: Dictionary) -> int: return i.id)
	if shape != _shape:
		_join(r)
		_shape = shape
	_open(r)
	var roped := {}
	if r.staff and r.staff.effect("patrol") < 0.93:
		roped = _rope_off(r, r.staff.effect("patrol"))
	late = r.avalanches != null and r.avalanches.any_late()
	early = {}
	if late:
		var day := [open_lifts, open_runs, walk_lifts, problems.duplicate()]
		_open(r, roped, true)
		for i: Dictionary in open_lifts + open_runs:
			early[i.id] = true
		open_lifts = day[0]
		open_runs = day[1]
		walk_lifts = day[2]
		problems = day[3]

## Too few patrollers can only look after some of the runs, so the steepest stay closed.
## The resort never shuts altogether for this: when that would happen, fewer runs are roped off.
## Returns the ones that are.
func _rope_off(r: Resort, share: float) -> Dictionary:
	var some := open_runs.duplicate()
	var keep := maxi(1, ceili(r.runs.size() * share))
	some.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.steepest > b.steepest)
	var most := some.size()
	some = some.slice(0, maxi(0, most - keep))
	while some:
		var roped := {}
		for run: Dictionary in some:
			roped[run.id] = true
		_open(r, roped)
		if open_runs.size() >= mini(keep, most) * 0.6:
			return roped
		some = some.slice(0, some.size() / 2)
	_open(r)
	return {}

## Call after loading, when the same numbers can mean different runs.
func forget() -> void:
	_shape = []

## Works out what touches what. Slow at a big resort, so it only runs when something is built or removed.
func _join(r: Resort) -> void:
	from_lift = {}
	onto = {}
	exits = {}
	links = {}
	for run in r.runs:
		exits[run.id] = []
		links[run.id] = []
	for l in r.lifts:
		from_lift[l.id] = []
		onto[l.id] = []
		for next in r.lifts:
			if next.id != l.id and can_walk(r.terrain, l.top, next.bottom):
				onto[l.id].append(next.id)
		for run in r.runs:
			var i := near(run.path, l.top)
			if i >= 0 and i < run.path.size() - 8:
				from_lift[l.id].append({"run": run.id, "idx": i})
			i = near(run.path, l.bottom)
			if i > 8:
				exits[run.id].append({"lift": l.id, "idx": i})
	for a in r.runs:
		for b in r.runs:
			if a.id == b.id:
				continue
			var i := near(a.path, b.path[0])
			if i > 8 and i < a.path.size() - 8:
				links[a.id].append({"run": b.id, "at": i, "idx": 0})
			i = near(b.path, a.path[-1])
			if i >= 0 and i < b.path.size() - 8:
				links[a.id].append({"run": b.id, "at": a.path.size() - 1, "idx": i})

static func near(path: PackedVector2Array, p: Vector2) -> int:
	var best := Balance.JOIN
	var out := -1
	for i in path.size():
		var d := path[i].distance_to(p)
		if d < best:
			best = d
			out = i
	return out

## Which finished runs and lifts have to close while this project is worked on.
func closed_by(project: Dictionary) -> Array[Dictionary]:
	var r: Resort = resort.get_ref()
	var out: Array[Dictionary] = []
	var item: Dictionary = project.item
	if project.has("to"):
		return [item]
	if item.type in ["shop", "feature"]:
		return out     # The village is out of the way of everything, and park crews work around the riders.
	var zone: PackedVector2Array = project.zone
	var reach := Balance.ZONE + (Resort.half_width(item) if item.type == "run" else Balance.RUN_HALF_WIDTH)
	# Joining a run or a lift at the ends of a new run is fine; cutting across it is not.
	var ends: Array[Vector2] = []
	if item.type == "run":
		ends = [zone[0], zone[-1]]
	for run in r.runs:
		if _touches(run.path, zone, reach, ends):
			out.append(run)
	for l in r.lifts:
		var line := PackedVector2Array()
		var n := ceili(l.bottom.distance_to(l.top) / 8.0)
		for i in n + 1:
			line.append(l.bottom.lerp(l.top, i / float(n)))
		if _touches(line, zone, reach, ends):
			out.append(l)
	return out

func _touches(line: PackedVector2Array, zone: PackedVector2Array, reach: float, ends: Array[Vector2]) -> bool:
	var box := Rect2(zone[0], Vector2.ZERO)
	for z in zone:
		box = box.expand(z)
	box = box.grow(reach)
	for p in line:
		if not box.has_point(p):
			continue
		if ends.any(func(e: Vector2) -> bool: return e.distance_to(p) < 42.0):
			continue
		for k in range(0, zone.size(), 2):
			if zone[k].distance_to(p) < reach:
				return true
	return false

## before_late leaves out the runs that patrol is still clearing.
func _open(r: Resort, roped := {}, before_late := false) -> void:
	open_lifts = []
	open_runs = []
	var ready_runs := {}
	var ready_lifts := {}
	for run in r.runs:
		if shut.has(run.id):
			problems[run.id] = "Roped off while %s is being built" % shut[run.id]
		elif not run.enabled:
			problems[run.id] = "You closed it"
		elif roped.has(run.id):
			problems[run.id] = "Roped off, not enough ski patrol"
		elif run.depth < run.needs:
			problems[run.id] = "Needs %s of snow, thinnest part has %s" % [Balance.feet(run.needs), Balance.feet(run.depth)]
		elif r.avalanches and r.avalanches.holds(run):
			problems[run.id] = r.avalanches.holds(run)
		elif before_late and r.avalanches.is_late(run.id):
			pass
		else:
			ready_runs[run.id] = run
	var wind: float = r.weather.today().wind
	for l in r.lifts:
		if shut.has(l.id):
			problems[l.id] = "Closed while %s is being built" % shut[l.id]
		elif not l.enabled:
			problems[l.id] = "You closed it"
		elif r.avalanches and r.avalanches.holds(l):
			problems[l.id] = r.avalanches.holds(l)
		elif r.lift_care and r.lift_care.holds(l):
			problems[l.id] = r.lift_care.holds(l)
		elif wind > Balance.LIFTS[l.kind].wind:
			problems[l.id] = "Too windy today"
		else:
			ready_lifts[l.id] = l
	# Drop runs that dead-end and lifts with no way down, until nothing changes.
	var good := ready_runs.duplicate()
	var again := true
	while again:
		again = false
		for id: int in good.keys():
			var ok: bool = exits[id].any(func(e: Dictionary) -> bool: return ready_lifts.has(e.lift)) \
				or links[id].any(func(k: Dictionary) -> bool: return good.has(k.run) and k.run != id and _leads_out(k.run, good, ready_lifts, {id: true}))
			if not ok:
				good.erase(id)
				problems[id] = "Doesn't lead back to an open lift"
				again = true
		for id: int in ready_lifts.keys():
			if _ways_down(id, good, ready_lifts, {}).is_empty():
				ready_lifts.erase(id)
				problems[id] = NO_RUN
				again = true
	# Walk outward from the lifts people can walk to from a chalet.
	var seen_lifts := {}
	var seen_runs := {}
	var todo: Array[int] = []
	var add_lift := func(id: int) -> void:
		if ready_lifts.has(id) and not seen_lifts.has(id):
			seen_lifts[id] = true
			todo.append(id)
	walk_lifts = {}
	for l in r.lifts:
		for b in r.open_buildings():
			if b.kind == "chalet" and can_walk(r.terrain, b.at, l.bottom):
				walk_lifts[l.id] = true
				add_lift.call(l.id)
	while not todo.is_empty():
		var l: int = todo.pop_back()
		for next: int in onto[l]:
			add_lift.call(next)
		var walk: Array[int] = []
		for e: Dictionary in from_lift[l]:
			walk.append(e.run)
		while not walk.is_empty():
			var u: int = walk.pop_back()
			if seen_runs.has(u) or not good.has(u):
				continue
			seen_runs[u] = true
			for e: Dictionary in exits[u]:
				add_lift.call(e.lift)
			for k: Dictionary in links[u]:
				walk.append(k.run)
	for id: int in good:
		if seen_runs.has(id):
			open_runs.append(good[id])
		else:
			problems[id] = "No open lift reaches the top"
	for id: int in ready_lifts:
		if not seen_lifts.has(id):
			problems[id] = _no_way_in(r, id)
		else:
			open_lifts.append(ready_lifts[id])

static func can_walk(terrain: Object, from: Vector2, to: Vector2) -> bool:
	return from.distance_to(to) <= Balance.WALK and terrain.height_at(to) - terrain.height_at(from) <= Balance.WALK_CLIMB

## The open runs people ski after riding a lift: those from its top, or if there are none, from the lifts they step onto there.
func runs_after(id: int) -> Array:
	var runs := {}
	for run in open_runs:
		runs[run.id] = run
	var lifts := {}
	for l in open_lifts:
		lifts[l.id] = l
	return _ways_down(id, runs, lifts, {})

func _ways_down(id: int, runs: Dictionary, lifts: Dictionary, seen: Dictionary) -> Array:
	seen[id] = true
	var out: Array = from_lift[id].filter(func(e: Dictionary) -> bool: return runs.has(e.run))
	if out.is_empty():
		for next: int in onto[id]:
			if lifts.has(next) and not seen.has(next):
				out.append_array(_ways_down(next, runs, lifts, seen))
	return out

## Why nobody can get to a lift that is otherwise ready.
func _no_way_in(r: Resort, id: int) -> String:
	for run in r.runs:
		var own: bool = from_lift[id].any(func(e: Dictionary) -> bool: return e.run == run.id)
		if not own and exits[run.id].any(func(e: Dictionary) -> bool: return e.lift == id):
			return "Can't be reached until %s opens" % run.name
	for l in r.lifts:
		if onto[l.id].has(id):
			return "Can't be reached until %s opens" % l.name
	return "Too far to walk from a chalet, and no run or lift leads here"

func _leads_out(id: int, good: Dictionary, ready_lifts: Dictionary, seen: Dictionary) -> bool:
	if seen.has(id):
		return false
	seen[id] = true
	if exits[id].any(func(e: Dictionary) -> bool: return ready_lifts.has(e.lift)):
		return true
	return links[id].any(func(k: Dictionary) -> bool: return good.has(k.run) and _leads_out(k.run, good, ready_lifts, seen))

func is_open(id: int) -> bool:
	return open_runs.any(func(r: Dictionary) -> bool: return r.id == id) or open_lifts.any(func(l: Dictionary) -> bool: return l.id == id)

## The same at a moment of the day, because patrol opens some runs late.
func is_open_at(id: int, part: float) -> bool:
	return early.has(id) if is_early(part) else is_open(id)

## Patrol is still at work.
func is_early(part: float) -> bool:
	return late and part < (resort.get_ref() as Resort).avalanches.opens_at()
