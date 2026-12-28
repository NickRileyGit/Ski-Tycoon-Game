class_name Avalanches
extends RefCounted
## Loose snow on steep runs, and what ski patrol does about it.
##
## How it works:
## 1. Every black run gathers loose snow: what fell in the last few days, more when it is windy or when it suddenly
##    gets warm. It settles by itself over a few days. Loose snow times steepness is the danger.
## 2. Once the danger passes Balance.RISKY, someone has to decide each morning. Patrol clears a run with explosives,
##    so it opens late but is safe. Or it stays closed. Or it opens anyway, with a chance of an avalanche.
## 3. Patrol can only clear so many runs in a morning. Closed ones get their turn on the next.
## 4. An avalanche buries the run, can damage a lift, hurts your name and may hurt people. Nobody ever dies.
## Nothing slides unless the player chose to open it, so there is always a warning.
## Every number is in Balance.

signal storm                         ## there are choices to make this morning
signal slid(what: Dictionary)        ## {run, from, to, caught, hurt, days, lift, lift_days, cost, fame}

const PLANS := {"clear": "Clear first", "closed": "Keep closed", "open": "Open anyway"}

var resort: Resort
var loose := {}                      ## run id -> inches of loose snow where it is steepest
var plans := {}                      ## run id -> a key of PLANS, for runs at risk today
var jobs: Array[Dictionary] = []     ## {kind, id, days_left}. kind is dig, repair, or a key of Balance.GEAR
var gear := {"forecaster": 0, "blasters": 0}   ## steps bought and working
var orders := "ask"                  ## or "safe": patrol decides, and never risks anything
var cautious := false                ## the same for now, while the player skips ahead
var due := {}                        ## an avalanche that will happen today: {run, part}
var scare := 0.0                     ## how fresh the last one is in people's minds, 1 to 0
var gentle_until := Balance.YEAR     ## avalanches are less likely before this day
var clean := 0                       ## storm mornings in a row without an avalanche
var why := ""                        ## snow, wind or warm: what made today risky
var _seed := 0
var _was_temp := 0.0                 ## yesterday, at the bottom
var _asking := false
var _spots := {}                     ## run id -> {from, height}: where it is steepest
var _looking := false                ## working out what would be open with nothing held back

func _init(r: Resort, seed_value: int) -> void:
	resort = r
	_seed = seed_value

# ---------------------------------------------------------------- danger

static func can_slide(run: Dictionary) -> bool:
	return run.rating == "black"

## The steepest part of a run, where avalanches start.
func spot_of(run: Dictionary) -> Dictionary:
	if not _spots.has(run.id):
		var best := 0
		var most := -INF
		var path: PackedVector2Array = run.path
		var over := mini(RunShape.RATE_OVER, path.size() - 1)
		for i in path.size() - over:
			var fall: float = resort.terrain.height_at(path[i]) - resort.terrain.height_at(path[i + over])
			if fall > most:
				most = fall
				best = i
		_spots[run.id] = {"from": best, "height": resort.terrain.height_at(path[best])}
	return _spots[run.id]

## Call after loading, when the same numbers can mean different runs.
func forget() -> void:
	_spots = {}

func danger(run: Dictionary) -> float:
	if not can_slide(run):
		return 0.0
	var steep := clampf(inverse_lerp(Balance.SLIDE_STEEP[0], Balance.SLIDE_STEEP[1], run.steepest), 0.0, 1.0)
	return loose.get(run.id, 0.0) * lerpf(Balance.SLIDE_EASE[0], Balance.SLIDE_EASE[1], steep)

func is_risky(run: Dictionary) -> bool:
	return danger(run) >= Balance.RISKY

static func danger_name(d: float) -> String:
	var out := "Low"
	for x: Array in Balance.DANGERS:
		if d >= x[0]:
			out = x[1]
	return out

## The chance of an avalanche on a run in a day, if it opens without being cleared.
func chance(run: Dictionary) -> float:
	return chance_at(danger(run)) if is_risky(run) else 0.0

func chance_at(how_bad: float) -> float:
	var x := clampf(inverse_lerp(Balance.RISKY, Balance.WORST, how_bad), 0.0, 1.0)
	return lerpf(Balance.SLIDE_CHANCE[0], Balance.SLIDE_CHANCE[1], x * x) * (Balance.SLIDE_GENTLE if is_gentle() else 1.0)

func is_gentle() -> bool:
	return resort.day < gentle_until

## The same for every run you open anyway, together.
func total_chance() -> float:
	var none := 1.0
	for run in resort.runs:
		if plans.get(run.id, "") == "open":
			none *= 1.0 - chance(run)
	return 1.0 - none

## Loose snow after another night, and what brought most of it.
func _after(run: Dictionary, before: float, w: Dictionary, was_temp: float) -> Dictionary:
	var height: float = spot_of(run).height
	var cold := Resort._colder(height)
	var snow: float = Resort.falls_at(height, w).snow
	var wind := snow * Balance.WIND_LOADS * clampf(inverse_lerp(Balance.WIND_FROM[0], Balance.WIND_FROM[1], w.wind), 0.0, 1.0)
	var warm := 0.0
	if was_temp - cold <= Balance.WARM_UP.from and w.temp - cold >= Balance.WARM_UP.to and run.mean >= Balance.WARM_UP.depth:
		warm = Balance.WARM_UP.adds
	var kept := before * Balance.SETTLES
	var most := maxf(kept, maxf(snow, maxf(wind, warm)))
	return {"loose": minf(kept + snow + wind + warm, run.mean), "why": "warm" if warm > 0.0 and warm >= snow else "wind" if wind >= 5.0 and wind > snow * 0.35 else "snow", "most": most}

## Runs that look risky for tomorrow, going by the forecast.
func risky_tomorrow() -> Array:
	var w := resort.weather.forecast()[0]
	return resort.runs.filter(func(run: Dictionary) -> bool:
		if not can_slide(run) or not run.enabled or run.depth < run.needs or job_on(run.id):
			return false
		var then: float = _after(run, 0.0 if plans.get(run.id, "") == "clear" else loose.get(run.id, 0.0), w, resort.weather.today().temp).loose
		var now: float = loose.get(run.id, 0.0)
		loose[run.id] = then
		var out := is_risky(run)
		loose[run.id] = now
		return out)

# ---------------------------------------------------------------- what patrol does

## Runs patrol can clear in one morning.
func capacity() -> int:
	var s := resort.staff
	var people: float = s.hired("patrol") * (1.0 + Balance.EXPERIENCE * s.crews.patrol.skill) * (Balance.STRIKE_COVER if s.on_strike("patrol") else 1.0)
	var n := 0 if people < 1.0 else 1 + int(people / Balance.PATROL_PER_RUN)
	n += Balance.BLASTERS_CLEAR * int(gear.blasters) + Balance.FORECASTER_CLEARS * int(gear.forecaster)
	# The organizers of an event bring their own people.
	return n * 2 if resort.event_on() else n

## Runs at risk today, the longest first.
func at_risk() -> Array:
	var out := resort.runs.filter(func(r: Dictionary) -> bool: return plans.has(r.id))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.length_ft > b.length_ft)
	return out

func count(plan: String) -> int:
	return plans.values().count(plan)

## Whether the choice is out of the player's hands today.
func careful() -> bool:
	if orders == "safe" or cautious:
		return true
	var event := resort.event_on()
	return event != null and event.big_day() != ""

## What patrol would do: clear as many as it can and keep the rest closed.
func advice() -> Dictionary:
	var out := {}
	var left := capacity()
	for run: Dictionary in at_risk():
		out[run.id] = "clear" if left > 0 else "closed"
		left -= 1
	return out

func set_plan(id: int, plan: String) -> String:
	if plan == "clear" and plans[id] != "clear" and count("clear") >= capacity():
		return "Patrol can clear %d this morning. Take another one off first." % capacity()
	plans[id] = plan
	resort.refresh()
	return ""

func set_plans(all: Dictionary) -> void:
	plans = all
	resort.refresh()

## The choices are final for today, so now it shows if one of the risky runs goes. The same choices always end the same way.
func settle() -> void:
	due = {}
	for run: Dictionary in at_risk():
		if plans[run.id] == "open" and resort.net.is_open(run.id):
			var luck := _dice(run.id)
			if luck.randf() < chance(run) and due.is_empty():
				due = {"run": run.id, "part": luck.randf_range(0.3, 0.7)}

func _dice(id: int) -> RandomNumberGenerator:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([_seed, resort.day, id])
	return luck

## Why a run or lift can't open because of an avalanche or the danger of one, or "".
func holds(item: Dictionary) -> String:
	var job := job_on(item.id)
	if job:
		var days := "%d day%s" % [job.days_left, "" if job.days_left == 1 else "s"]
		return "Buried by an avalanche, %s to dig it out" % days if job.kind == "dig" else "Hit by an avalanche, %s to repair" % days
	if item.type == "run" and not _looking and not plans.get(item.id, "") in ["clear", "open"] and is_risky(item):
		return "Closed, avalanche danger"
	return ""

func is_late(id: int) -> bool:
	return plans.get(id, "") == "clear"

func any_late() -> bool:
	return plans.values().has("clear")

## How much of the day has passed when cleared runs open.
func opens_at() -> float:
	return Balance.CLEARED_BY[gear.blasters]

## How much of your steep skiing people miss today, 0 to 1: all day for closed runs, the morning for late ones.
func missed() -> float:
	if plans.is_empty():
		return 0.0
	var all := 0.0
	var gone := 0.0
	for run in resort.runs:
		if can_slide(run) and run.enabled and run.depth >= run.needs:
			all += run.length_ft
			gone += run.length_ft * (opens_at() if is_late(run.id) else 1.0 if holds(run) else 0.0)
	return gone / maxf(1.0, all)

func daily_cost() -> int:
	var n := count("clear") * Balance.CLEAR_COST
	for k: String in gear:
		if gear[k]:
			n += Balance.GEAR[k].steps[gear[k] - 1].daily
	return n

# ---------------------------------------------------------------- equipment and repairs

func job_on(id: int) -> Dictionary:
	for j in jobs:
		if j.id == id:
			return j
	return {}

func gear_job(kind: String) -> Dictionary:
	for j in jobs:
		if j.kind == kind:
			return j
	return {}

## The next step of a kind of equipment, or {} when you have it all.
func next_step(kind: String) -> Dictionary:
	var steps: Array = Balance.GEAR[kind].steps
	return steps[gear[kind]] if gear[kind] < steps.size() else {}

func buy(kind: String) -> String:
	var step := next_step(kind)
	if step.is_empty() or gear_job(kind):
		return "There is nothing more to buy now."
	if step.cost > resort.cash:
		return "You are %s coins short." % Resort.coins(step.cost - resort.cash)
	resort.cash -= step.cost
	resort.season.building += step.cost
	jobs.append({"kind": kind, "id": -1, "days_left": step.days})
	resort.changed.emit()
	return ""

func rush_price(job: Dictionary) -> int:
	return maxi(1, ceili(job.days_left / Balance.DAYS_PER_TOKEN))

func rush(job: Dictionary) -> String:
	if not jobs.has(job):
		return "That work is already done."
	var price := rush_price(job)
	if price > resort.tokens:
		return "You need %s and have %d." % [Balance.tokens(price), resort.tokens]
	resort.tokens -= price
	_finish(job)
	resort.refresh()
	return ""

func _finish(job: Dictionary) -> void:
	jobs.erase(job)
	match job.kind:
		"dig": resort.news.emit("%s is dug out." % resort.find(job.id).name)
		"repair": resort.news.emit("%s is repaired." % resort.find(job.id).name)
		_:
			gear[job.kind] += 1
			resort.news.emit("%s: ready to use." % Balance.GEAR[job.kind].name)

# ---------------------------------------------------------------- days

func new_day() -> void:
	var r := resort
	due = {}
	_asking = false
	scare = maxf(0.0, scare - 1.0 / Balance.SCARE_DAYS)
	for j: Dictionary in jobs.duplicate():
		if j.id >= 0 and r.find(j.id).is_empty():
			jobs.erase(j)     # You tore it down.
			continue
		j.days_left -= 1
		if j.days_left <= 0:
			_finish(j)
	var w := r.weather.today()
	var before := plans
	plans = {}
	var grew := {}
	var most := 0.0
	var now := {}
	for run in r.runs:
		if not can_slide(run):
			continue
		var had: float = 0.0 if before.get(run.id, "") == "clear" else loose.get(run.id, 0.0)
		var then := _after(run, had, w, _was_temp)
		now[run.id] = then.loose
		if then.loose - had * Balance.SETTLES >= Balance.NEW_STORM:
			grew[run.id] = true
			if then.most > most:
				most = then.most
				why = then.why
	loose = now
	_was_temp = w.temp
	if not r.in_season() or not r.runs.any(is_risky):
		return
	_looking = true
	r.net.rebuild()
	_looking = false
	var open := {}
	for run in r.net.open_runs:
		if is_risky(run):
			open[run.id] = run
	if open.is_empty():
		return
	var fresh := open.keys().any(func(id: int) -> bool: return grew.has(id) or not before.has(id))
	for id: int in open:
		plans[id] = "closed"
	if fresh:
		plans = advice()
		clean += 1
		_tally("storms", 1)
		_asking = not careful()
	else:
		_carry_on(before)

## The day after a storm patrol gets to the closed runs, and then to the ones you opened anyway.
func _carry_on(before: Dictionary) -> void:
	var left := capacity()
	for was: String in ["clear", "closed", "open"]:
		for run: Dictionary in at_risk():
			if before.get(run.id, "") == was:
				plans[run.id] = "clear" if left > 0 else "closed" if careful() else was
				left -= 1

## After everything else about the new day is worked out.
func start_day() -> void:
	settle()
	if _asking:
		_asking = false
		storm.emit()

func _tally(key: String, n: int) -> void:
	var t: Dictionary = resort.season.get_or_add("avalanches", {"storms": 0, "slides": 0, "hurt": 0})
	t[key] += n

## Today's avalanche comes down. Returns what it did, or {} if nobody can be on that run any more.
func let_go() -> Dictionary:
	var r := resort
	var run := r.find(due.get("run", -1))
	due = {}
	if run.is_empty() or not r.net.is_open(run.id):
		return {}
	var luck := _dice(run.id + 7)
	var size := clampf(inverse_lerp(Balance.RISKY, Balance.WORST, danger(run)) * 0.6 + luck.randf() * 0.4, 0.0, 1.0)
	var last: int = run.path.size() - 1
	var from: int = mini(spot_of(run).from, last - 6)
	var out := {"run": run.id, "from": from, "to": from + maxi(6, int((last - from) * lerpf(0.55, 0.95, size))), "hurt": 0, "caught": 0, "lift": -1, "lift_days": 0}
	out.hurt = maxi(0, luck.randi_range(-2, 1 + roundi(size * 2.0)))
	out.caught = out.hurt + luck.randi_range(0, 2)
	out.days = _days_of_work(lerpf(Balance.DIG_DAYS[0], Balance.DIG_DAYS[1], size))
	jobs.append({"kind": "dig", "id": run.id, "days_left": out.days, "from": out.from, "to": out.to})
	out.cost = out.days * Balance.DIG_COST + out.hurt * Balance.RESCUE_COST
	var near := _lifts_below(run, out.from, out.to)
	if near and luck.randf() < Balance.LIFT_HIT:
		var l: Dictionary = near[luck.randi() % near.size()]
		out.lift = l.id
		out.lift_days = _days_of_work(lerpf(Balance.REPAIR_DAYS[0], Balance.REPAIR_DAYS[1], size))
		jobs.append({"kind": "repair", "id": l.id, "days_left": out.lift_days})
		var spec: Dictionary = Balance.LIFTS[l.kind]
		out.cost += roundi((spec.base + spec.per_ft * l.length_ft) * Balance.REPAIR_COST)
	r.cash -= out.cost
	r.season.costs.avalanches = r.season.costs.get("avalanches", 0) + out.cost
	var fame := r.buzz
	r.buzz = maxf(0.0, r.buzz - Balance.SLIDE_FAME - Balance.HURT_FAME * out.hurt)
	out.fame = fame - r.buzz
	scare = 1.0
	clean = 0
	_tally("slides", 1)
	_tally("hurt", out.hurt)
	loose[run.id] = 0.0
	plans.erase(run.id)
	r.refresh()
	slid.emit(out)
	return out

## The grooming crew does the digging, so it takes longer when they are short of people.
func _days_of_work(days: float) -> int:
	return ceili(days / maxf(0.4, resort.staff.effect("grooming")))

func _lifts_below(run: Dictionary, from: int, to: int) -> Array:
	return resort.lifts.filter(func(l: Dictionary) -> bool:
		if job_on(l.id):
			return false
		for i in range(from, to, 3):
			if Geometry2D.get_closest_point_to_segment(run.path[i], l.bottom, l.top).distance_to(run.path[i]) < Balance.LIFT_REACH:
				return true
		return false)

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"seed": _seed, "loose": loose.duplicate(), "plans": plans.duplicate(), "jobs": jobs.duplicate(true), "gear": gear.duplicate(), "orders": orders, "due": due.duplicate(),
		"scare": scare, "gentle_until": gentle_until, "clean": clean, "why": why, "was_temp": _was_temp}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	forget()
	_seed = d.seed
	loose = d.loose.duplicate()
	plans = d.plans.duplicate()
	jobs.assign(d.jobs.duplicate(true))
	gear.merge(d.gear, true)
	orders = d.orders
	due = d.due.duplicate()
	scare = d.scare
	gentle_until = d.gentle_until
	clean = d.clean
	why = d.why
	_was_temp = d.was_temp
	return true

## For a save from before there were avalanches. The snow already there is safe, and the first winter is gentle.
## A save from late winter gets the next one too.
func move_in() -> void:
	forget()
	_was_temp = resort.weather.today().temp
	gentle_until = ((resort.day + 120) / Balance.YEAR + 1) * Balance.YEAR
