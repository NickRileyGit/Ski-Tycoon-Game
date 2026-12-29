class_name LiftCare
extends RefCounted
## Lifts wear out, need a repair every summer, and break down when they don't get one.
## The code calls that repair a service, to tell it from getting a broken lift going again.
##
## How it works:
## 1. Every lift has a condition from 100 down to 0. It drops a little each day the lift runs: faster when it is
##    busy, runs at high speed, is old, or the lift crew is short of people.
## 2. A service brings it back up, but every one a bit less than the one before: Balance.REPAIRS_TO. Old lifts cost
##    more to service too, so in the end upgrading or rebuilding one is better. That starts again from 100.
## 3. Below Balance.LIFT_SOUND a lift can break down, and the worse it is the likelier. Busy days are the worst.
## 4. A breakdown closes the lift for days and costs coins and some reputation. Everyone on it gets down safely.
## The condition is always on show, so a breakdown is never out of the blue.
## Every number is in Balance.

signal broke(what: Dictionary)       ## {lift, stuck, days, cost, rush, fame}

var resort: Resort
var state := {}                      ## lift id -> {condition, built, repairs}. built is a day number, repairs how many services it has had
var jobs: Array[Dictionary] = []     ## {id, kind, days_left, rush}. kind is service or broken. rush: coins to halve the days.
                                     ## A broken one with full: true gets a service in the same go
var every_summer := false            ## the crew services what needs it on June 1 without being told
var orders := "ask"                  ## or "fix": repairs start without stopping the game
var due := {}                        ## a breakdown that will happen today: {lift, part}
var rest_until := 0                  ## no breakdowns before this day
var _seed := 0

func _init(r: Resort, seed_value: int) -> void:
	resort = r
	_seed = seed_value

# ---------------------------------------------------------------- condition

func of(l: Dictionary) -> Dictionary:
	if not state.has(l.id):
		state[l.id] = {"condition": 100.0, "built": resort.day, "repairs": 0}
	return state[l.id]

func condition(l: Dictionary) -> float:
	return of(l).condition

## In years.
func age(l: Dictionary) -> float:
	return (resort.day - of(l).built) / float(Balance.YEAR)

static func condition_name(c: float) -> String:
	var out := ""
	for x: Array in Balance.CONDITIONS:
		if c >= x[0]:
			out = x[1]
	return out

## How many services it has had since it was built, upgraded or rebuilt. Saves from before they were counted start at 0.
func repairs(l: Dictionary) -> int:
	return of(l).get("repairs", 0)

## What the next service brings it back to.
func best(l: Dictionary) -> float:
	return Balance.REPAIRS_TO[mini(repairs(l), Balance.REPAIRS_TO.size() - 1)]

## Old enough, or repaired often enough, to be rebuilt.
func can_rebuild(l: Dictionary) -> bool:
	return age(l) >= Balance.REBUILD_FROM or repairs(l) >= Balance.WORN_OUT

## Lifts in a bad way that another service wouldn't help.
func worn_out() -> Array:
	return resort.lifts.filter(func(l: Dictionary) -> bool: return condition(l) < Balance.LIFT_SOUND and best(l) - Balance.SERVICE_FROM <= condition(l) and job_on(l.id).is_empty() and not _being_built(l))

static func list_price(l: Dictionary) -> int:
	var spec: Dictionary = Balance.LIFTS[l.kind]
	return spec.base + spec.per_ft * l.length_ft

## Condition lost in a day of running. load is how full it was, 0 to 1.
func wear(l: Dictionary, load_: float) -> float:
	return Balance.LIFT_WEAR * lerpf(0.6, 1.4, clampf(load_, 0.0, 1.0)) * Balance.LIFT_SPEEDS[l.speed].wear \
		* (1.0 + Balance.LIFT_OLD_WEAR * age(l)) / maxf(0.5, resort.staff.effect("lifts"))

## The chance that a lift breaks down in a day, before counting how busy the day is.
static func risk_at(c: float) -> float:
	return Balance.LIFT_BREAKS * pow(clampf((Balance.LIFT_SOUND - c) / Balance.LIFT_SOUND, 0.0, 1.0), 1.6)

func risk(l: Dictionary) -> float:
	return risk_at(condition(l)) * _busy_day()

func _busy_day() -> float:
	return 1.6 if resort.weekday() >= 5 or SkiDay.is_holiday(resort.day_of_year(), Countries.is_southern(resort.country)) else 0.75

## The chance of at least one breakdown over a whole winter if nobody services this lift now, for the Office.
func winter_risk(l: Dictionary) -> float:
	var fine := 1.0
	var c := condition(l)
	for i in 160:
		fine *= 1.0 - risk_at(c)
		c = maxf(0.0, c - wear(l, 0.5))
	return 1.0 - fine

func job_on(id: int) -> Dictionary:
	for j in jobs:
		if j.id == id:
			return j
	return {}

func is_broken(id: int) -> bool:
	return job_on(id).get("kind", "") == "broken"

## Why a lift can't open, or "".
func holds(l: Dictionary) -> String:
	var j := job_on(l.id)
	if j.is_empty():
		return ""
	var days := "%d day%s" % [j.days_left, "" if j.days_left == 1 else "s"]
	if j.kind == "broken":
		return "Broken down, %s until it %s" % [days, "is fully repaired" if j.get("full", false) else "runs again"]
	return "Being repaired, %s left" % days

# ---------------------------------------------------------------- service and repairs

func _being_built(l: Dictionary) -> bool:
	return resort.projects.any(func(p: Dictionary) -> bool: return p.item == l)

func service_price(l: Dictionary) -> int:
	var price := list_price(l) * Balance.SERVICE_COST * (1.0 + Balance.LIFT_OLD_COST * age(l)) * (Balance.SERVICE_IN_WINTER if resort.in_season() else 1.0)
	return roundi(price / 100.0) * 100

## Worth a service now: it would gain a fair bit, and nothing else is being done to it.
func wants_service(l: Dictionary) -> bool:
	return condition(l) < best(l) - Balance.SERVICE_FROM and job_on(l.id).is_empty() and resort.avalanches.job_on(l.id).is_empty() and not _being_built(l)

## A broken lift only gets patched up. This asks whether it can still have a service in the same go.
func can_add_service(l: Dictionary) -> bool:
	return is_broken(l.id) and not job_on(l.id).get("full", false) and maxf(condition(l), Balance.PATCHED) < best(l) - Balance.SERVICE_FROM

func add_service(l: Dictionary) -> String:
	if not can_add_service(l):
		return "%s can't be repaired any further now." % l.name
	var price := service_price(l)
	if price > resort.cash:
		return "You are %s coins short." % Resort.coins(price - resort.cash)
	_pay(price)
	var job := job_on(l.id)
	job.full = true
	job.days_left += Balance.SERVICE_DAYS
	resort.refresh()
	return ""

## Lifts that want a service, the worst first.
func waiting() -> Array:
	var out := resort.lifts.filter(wants_service)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return condition(a) < condition(b))
	return out

func service_all_price() -> int:
	return waiting().reduce(func(n: int, l: Dictionary) -> int: return n + service_price(l), 0)

func service(l: Dictionary) -> String:
	if not wants_service(l):
		return "%s doesn't need a repair now." % l.name
	var price := service_price(l)
	if price > resort.cash:
		return "You are %s coins short." % Resort.coins(price - resort.cash)
	_pay(price)
	jobs.append({"id": l.id, "kind": "service", "days_left": Balance.SERVICE_DAYS, "rush": 0})
	resort.refresh()
	return ""

## Starts with the worst, and stops when the coins run out. Returns how many.
func service_all() -> int:
	var n := 0
	for l: Dictionary in waiting():
		var price := service_price(l)
		if price <= resort.cash:
			_pay(price)
			jobs.append({"id": l.id, "kind": "service", "days_left": Balance.SERVICE_DAYS, "rush": 0})
			n += 1
	resort.refresh()
	return n

func _pay(n: int) -> void:
	resort.cash -= n
	resort.book("costs", "repairs", n)

## Parts by helicopter: pay the repair again to get it done in half the days.
func rush_parts(job: Dictionary) -> String:
	if not jobs.has(job) or job.rush == 0:
		return "There is nothing to speed up."
	if job.rush > resort.cash:
		return "You are %s coins short." % Resort.coins(job.rush - resort.cash)
	_pay(job.rush)
	job.rush = 0
	job.days_left = ceili(job.days_left / 2.0)
	resort.refresh()
	return ""

func rush_price(job: Dictionary) -> int:
	return maxi(1, ceili(job.days_left / Balance.DAYS_PER_TOKEN))

## Tokens finish the work, but only a service makes a lift reliable again.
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
	var l := resort.find(job.id)
	if l.is_empty():
		return
	if job.kind == "service" or job.get("full", false):
		of(l).condition = maxf(condition(l), best(l))
		of(l).repairs = repairs(l) + 1
		if job.kind == "broken":
			resort.news.emit("%s is running again, fully repaired." % l.name)
	else:
		of(l).condition = maxf(condition(l), Balance.PATCHED)
		resort.news.emit("%s is running again. It still needs a full repair." % l.name)

## A new or rebuilt lift.
func renew(l: Dictionary) -> void:
	state[l.id] = {"condition": 100.0, "built": resort.day, "repairs": 0}
	jobs = jobs.filter(func(j: Dictionary) -> bool: return j.id != l.id)

# ---------------------------------------------------------------- days

## The lifts that ran today are a little more worn.
func close_day(report: Dictionary) -> void:
	for l in resort.net.open_lifts:
		var rides: float = report.items.get(l.id, {}).get("rides", 0)
		of(l).condition = maxf(0.0, condition(l) - wear(l, rides / maxf(1.0, SkiDay.per_hour(l) * 6.0)))

func new_day() -> void:
	due = {}
	var here := {}
	for l in resort.lifts:
		here[l.id] = true
		of(l)
	for id: int in state.keys():
		if not here.has(id):
			state.erase(id)
	for j: Dictionary in jobs.duplicate():
		if not here.has(j.id):
			jobs.erase(j)     # You tore it down.
			continue
		j.days_left -= 1
		if j.days_left <= 0:
			_finish(j)
	if resort.day_of_year() == 0 and every_summer and waiting():
		var all := waiting().size()
		var n := service_all()
		resort.news.emit("%d lift%s in for summer repairs." % [n, " is" if n == 1 else "s are"] + ("" if n == all else " There aren't enough coins for the rest."))

## Whether something gives way today. The same day always ends the same way.
func start_day() -> void:
	var event := resort.event_on()
	if not resort.today.get("open", false) or resort.day < rest_until or resort.avalanches.due or event != null and event.big_day() != "":
		return
	for l in resort.net.open_lifts:
		var luck := RandomNumberGenerator.new()
		luck.seed = hash([_seed, resort.day, l.id])
		if luck.randf() < risk(l):
			due = {"lift": l.id, "part": luck.randf_range(0.25, 0.6)}
			return

## Today's breakdown happens. Returns what it did, or {} if that lift isn't running any more.
func break_down() -> Dictionary:
	var r := resort
	var l := r.find(due.get("lift", -1))
	due = {}
	if l.is_empty() or not r.net.is_open(l.id):
		return {}
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([_seed, r.day, l.id, 7])
	var spec: Dictionary = Balance.LIFTS[l.kind]
	var full := clampf(r.today.items.get(l.id, {}).get("rides", 0) / (SkiDay.per_hour(l) * 6.0), 0.1, 1.0)
	var stuck := maxi(1, int(SkiDay.per_hour(l) * full * l.length_ft / spec.ft_per_min / 60.0))
	var days := ceili(luck.randi_range(spec.fix[0], spec.fix[1]) / maxf(0.4, r.staff.effect("lifts")))
	var parts := roundi(list_price(l) * Balance.BREAK_COST * (1.0 + Balance.LIFT_OLD_COST * age(l)) / 100.0) * 100
	var fame := r.buzz
	r.buzz = maxf(0.0, r.buzz - Balance.BREAK_FAME)
	var out := {"lift": l.id, "stuck": stuck, "days": days, "cost": parts + stuck * r.ticket, "rush": parts, "fame": fame - r.buzz}
	_pay(out.cost)
	jobs.append({"id": l.id, "kind": "broken", "days_left": days, "rush": parts})
	rest_until = r.day + Balance.BREAK_REST
	r.season.breakdowns = r.season.get("breakdowns", 0) + 1
	r.refresh()
	broke.emit(out)
	return out

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"seed": _seed, "state": state.duplicate(true), "jobs": jobs.duplicate(true), "every_summer": every_summer, "orders": orders, "due": due.duplicate(), "rest_until": rest_until}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	_seed = d.seed
	state = d.state.duplicate(true)
	jobs.assign(d.jobs.duplicate(true))
	every_summer = d.every_summer
	orders = d.orders
	due = d.due.duplicate()
	rest_until = d.rest_until
	return true

## For a save from before lifts wore out: all of them have just been serviced and count as new.
func move_in() -> void:
	state = {}
	for l in resort.lifts:
		of(l)
