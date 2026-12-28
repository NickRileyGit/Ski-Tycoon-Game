class_name Staff
extends RefCounted
## The people who run the resort, in five crews. You choose how many to hire and what to pay.
##
## How it works:
## 1. Everything you own needs some work done. Balance.CREWS says how much of each running cost is people's pay,
##    and that sets how many a crew needs. A full crew at the going rate costs what the resort always cost.
## 2. Mood follows pay against the going rate, how short-handed they are, and staff housing. It moves slowly.
## 3. Unhappy people leave, and a crew with gaps does its job worse. Happy ones come back each fall with
##    experience, so you need fewer of them.
## 4. A big crew that gets angry gives notice of a strike. You have time to fix it, make a deal or risk it.
## Every number is in Balance. CREW_HARM is the one to turn if being short should hurt more or less.

signal threatened(crew: String)      ## a strike is coming
signal walked_out(crew: String)

var resort: Resort
var crews := {}            ## name -> {want, auto, pay, mood, skill, fill, notice, strike, calm}
var rates := {}            ## name -> the going rate, set each fall
var wobble := 0            ## seed for the rates
var housing_from := 0      ## the first day anyone minds having nowhere to live
var calm_until := Balance.YEAR   ## no strikes before this day
var _work := {}            ## name -> people the whole resort needs, before experience

func _init(r: Resort, seed_value: int) -> void:
	resort = r
	wobble = seed_value
	_roll_rates()
	for k: String in Balance.CREWS:
		_work[k] = 0.0
		## want: jobs you offer. auto: that follows what is needed. fill: the share of those jobs somebody has.
		## notice: the day a strike starts. strike: the day it ends. calm: no new notice before this day.
		crews[k] = {"want": 0, "auto": true, "pay": rates[k], "mood": Balance.FIRST_MOOD, "skill": 0.0, "fill": 1.0, "notice": 0, "strike": 0, "calm": 0}

## Works out how many people everything needs. Called whenever something changes.
func count() -> void:
	var r := resort
	var cost := {"lifts": 0.0, "grooming": 0.0, "snowmaking": r.snowmakers.size() * float(Balance.SNOWMAKER.nightly), "village": 0.0, "patrol": 0.0}
	for l in r.lifts:
		if l.enabled:
			cost.lifts += SkiDay.lift_cost(l)
	for run in r.runs:
		if run.enabled:
			cost.grooming += SkiDay.run_cost(run)
	for b in r.buildings:
		if b.kind in ["chalet", "hut"]:
			cost.village += Balance.building(b).daily
	for s in r.shops:
		cost.village += Balance.shop(s).daily
	for k: String in Balance.CREWS:
		var spec: Dictionary = Balance.CREWS[k]
		_work[k] = cost[k] * spec.share / spec.pay
		if r.runs and r.lifts:
			_work[k] += SkiDay.services_cost(r.market) * spec.services / spec.pay
		if crews[k].auto:
			crews[k].want = needed(k)

# ---------------------------------------------------------------- numbers

## People a crew needs. Experienced ones get more done, so fewer will do.
func needed(k: String) -> int:
	return 0 if _work[k] <= 0.0 else maxi(1, roundi(_work[k] / (1.0 + Balance.EXPERIENCE * crews[k].skill)))

## People on the payroll, whether or not they are striking.
func hired(k: String) -> int:
	return roundi(crews[k].want * crews[k].fill)

func total(count_: Callable) -> int:
	return crews.keys().reduce(func(n: int, k: String) -> int: return n + int(count_.call(k)), 0)

func on_strike(k: String) -> bool:
	return crews[k].strike > resort.day

## How much of its job a crew gets done, 0 to 1. Managers fill in during a strike.
func cover(k: String) -> float:
	if needed(k) == 0:
		return 1.0
	var done := minf(1.0, hired(k) / float(needed(k)))
	return minf(done, Balance.STRIKE_COVER) if on_strike(k) else done

## The same, softened or sharpened by CREW_HARM. This is what the rest of the rules multiply by.
func effect(k: String) -> float:
	return clampf(1.0 - Balance.CREW_HARM * (1.0 - cover(k)), 0.1, 1.0)

## What a crew's pay comes to against a full crew at the ordinary rate, which is what running costs assume.
func pay_factor(k: String) -> float:
	return 0.0 if _work[k] <= 0.0 else _paid_for(k) * crews[k].pay / (_work[k] * Balance.CREWS[k].pay)

## Days of pay a crew costs. Gaps are filled with overtime and strikes with managers and temps, so neither saves money.
func _paid_for(k: String) -> float:
	if needed(k) == 1 and hired(k) == 1:
		return minf(1.0, _work[k])     # Part time, at a tiny resort.
	var here := 0 if on_strike(k) else hired(k)
	return here + maxi(0, crews[k].want - here) * Balance.OVERTIME

## Coins a day for everyone, on a day when everything is open.
func payroll() -> int:
	return total(func(k: String) -> int: return roundi(_paid_for(k) * crews[k].pay))

# ---------------------------------------------------------------- housing

## Beds the crews need. The town finds room for the first few, and about half of the rest.
func beds_needed() -> int:
	return int(maxf(0.0, total(needed) - Balance.TOWN_BEDS) * Balance.NEED_BEDS)

func beds() -> int:
	return resort.open_shops().reduce(func(n: int, s: Dictionary) -> int: return n + int(Balance.shop(s).get("beds", 0)), 0)

func _housing_mood() -> float:
	var need := beds_needed()
	if need == 0:
		return 0.0
	var share := minf(1.0, beds() / float(need))
	var big := minf(1.0, need / 60.0)     # A few people without a room are not a crisis.
	return big * (Balance.HOUSED * share - (Balance.UNHOUSED * (1.0 - share) if resort.day >= housing_from else 0.0))

# ---------------------------------------------------------------- mood

## What moves a crew's mood, in points: pay, work and housing.
func reasons(k: String) -> Dictionary:
	var out := {"pay": clampf((crews[k].pay / float(rates[k]) - 1.0) * 150.0, -45.0, 25.0), "work": 0.0, "housing": _housing_mood()}
	if needed(k) > 0:
		var x := hired(k) / float(needed(k))
		out.work = -45.0 * (1.0 - x) if x < 1.0 else minf(8.0, (x - 1.0) * 40.0)
	return out

## Where a mood is heading.
func heading(k: String) -> float:
	var why := reasons(k)
	return clampf(Balance.FAIR_MOOD + why.pay + why.work + why.housing, 0.0, 100.0)

static func mood_name(mood: float) -> String:
	var out := ""
	for m: Array in Balance.MOODS:
		if mood >= m[0]:
			out = m[1]
	return out

## What a crew would tell you, starting with what bothers it most.
func says(k: String) -> String:
	var why := reasons(k)
	if on_strike(k):
		return "On strike until %s." % resort.date_text(crews[k].strike)
	if crews[k].notice:
		return "They will strike from %s." % resort.date_text(crews[k].notice)
	var worst := "pay"
	for w: String in why:
		if why[w] < why[worst]:
			worst = w
	if why[worst] <= -3.0:
		var under := roundi((1.0 - crews[k].pay / float(rates[k])) * 100.0)
		return {"pay": "\"We could earn %d%% more elsewhere.\"" % roundi(100.0 * under / maxf(1.0, 100.0 - under)), "work": "\"There aren't enough of us.\"", "housing": "\"There's nowhere we can afford to live.\""}[worst]
	if why.pay >= 6.0:
		return "\"Best paid crew around!\""
	if why.housing >= 3.0:
		return "\"Good to live so close.\""
	return "\"It pays the bills.\"" if crews[k].mood < 55.0 else "\"Fair pay, fair work.\""

## How much skiers notice that the people looking after them are unhappy, 0 to 1.
func gloom() -> float:
	var mood := 0.0
	var people := 0
	for k: String in crews:
		mood += crews[k].mood * needed(k)
		people += needed(k)
	return 0.0 if people == 0 else clampf((Balance.GLOOM_BELOW - mood / people) / Balance.GLOOM_BELOW, 0.0, 1.0)

func any_strike() -> bool:
	return crews.keys().any(on_strike)

func lowest_mood() -> int:
	return floori(crews.keys().reduce(func(n: float, k: String) -> float: return minf(n, crews[k].mood) if needed(k) else n, 100.0))

## The crew that holds you back most today, or "".
func shortest() -> String:
	var out := ""
	for k: String in crews:
		if cover(k) < 0.93 and (out == "" or cover(k) < cover(out)):
			out = k
	return out

# ---------------------------------------------------------------- what you can do

func set_pay(k: String, pay: int) -> void:
	crews[k].pay = clampi(pay, 50, 600)
	resort.refresh()

func set_want(k: String, n: int) -> void:
	crews[k].auto = false
	crews[k].want = clampi(n, 0, 5000)
	resort.refresh()

func set_auto(k: String, on: bool) -> void:
	crews[k].auto = on
	resort.refresh()

func pay_going_rate() -> void:
	for k: String in crews:
		crews[k].pay = rates[k]
	resort.refresh()

## The pay that would end a strike or call it off.
func demand(k: String) -> int:
	return maxi(crews[k].pay, ceili(rates[k] * Balance.STRIKE_ASKS / 5.0) * 5)

func make_deal(k: String) -> void:
	var c: Dictionary = crews[k]
	c.pay = demand(k)
	c.auto = true
	_settle(k, 50.0)
	resort.refresh()

func _settle(k: String, mood: float) -> void:
	var c: Dictionary = crews[k]
	c.notice = 0
	c.strike = 0
	c.mood = maxf(c.mood, mood)
	c.calm = resort.day + Balance.STRIKE_REST

# ---------------------------------------------------------------- days

func new_day() -> void:
	var r := resort
	count()
	if r.day_of_year() == Balance.FALL:
		_new_fall()
	var working := r.in_season()
	for k: String in crews:
		var c: Dictionary = crews[k]
		if needed(k) == 0:
			c.notice = 0
			c.strike = 0
			continue
		c.mood = lerpf(c.mood, heading(k), Balance.MOOD_MOVES if working else Balance.MOOD_MOVES / 4.0)
		var stay := clampf(lerpf(Balance.FEWEST_STAY, 1.0, c.mood / Balance.LEAVE_BELOW), 0.0, 1.0)
		c.fill = move_toward(c.fill, stay, 0.03) if working else stay
		if working:
			c.skill = minf(1.0, c.skill + Balance.LEARNS)
			_strikes(k)
		else:
			c.notice = 0
			c.strike = 0

func _strikes(k: String) -> void:
	var c: Dictionary = crews[k]
	var name_: String = Balance.CREWS[k].name
	if c.strike:
		resort.buzz = maxf(0.0, resort.buzz - Balance.STRIKE_FAME)
		if heading(k) >= Balance.STRIKE_OFF:
			_settle(k, 50.0)
			resort.news.emit("The strike is over. %s is back at work." % name_)
		elif resort.day >= c.strike:
			# You gave in on pay in the end, so ignoring a strike once doesn't start an endless row of them.
			c.pay = maxi(c.pay, rates[k])
			_settle(k, 45.0)
			c.skill *= 0.5
			resort.news.emit("%s is back, for the going rate. Some of the best people left." % name_)
	elif c.notice:
		if heading(k) >= Balance.STRIKE_OFF:
			_settle(k, 0.0)
			resort.news.emit("%s called off the strike." % name_)
		elif resort.day >= c.notice:
			c.notice = 0
			c.strike = resort.day + Balance.STRIKE_LASTS
			walked_out.emit(k)
	elif c.mood < Balance.STRIKE_BELOW and _quiet() and heading(k) < Balance.STRIKE_OFF and needed(k) >= Balance.STRIKE_SIZE and resort.day >= maxi(calm_until, c.calm):
		c.notice = resort.day + Balance.STRIKE_WARNING
		threatened.emit(k)

## One dispute at a time is enough.
func _quiet() -> bool:
	return crews.values().all(func(c: Dictionary) -> bool: return not c.notice and not c.strike)

## Each fall the going rates change, and the crews that liked it here come back.
func _new_fall() -> void:
	_roll_rates()
	for k: String in crews:
		crews[k].skill *= returning(k)

## The share of a crew that comes back next winter.
func returning(k: String) -> float:
	return lerpf(0.15, 0.95, smoothstep(25.0, 80.0, crews[k].mood))

## Well known resorts are in expensive places, and every year is a little different.
func _roll_rates() -> void:
	var famous := maxf(0.0, inverse_lerp(Balance.UNKNOWN, 100.0, resort.buzz))
	for k: String in Balance.CREWS:
		var luck := RandomNumberGenerator.new()
		luck.seed = hash([wobble, k, resort.year()])
		var year := luck.randf_range(Balance.RATES_MOVE[0], Balance.RATES_MOVE[1]) if resort.year() > 1 else 1.0
		rates[k] = roundi(Balance.CREWS[k].pay * (1.0 + Balance.FAMOUS_PAY * famous) * year)

# ---------------------------------------------------------------- money

## Takes the pay out of each running cost and adds up what the crews really cost today.
func charge(out: Dictionary) -> void:
	var r := resort
	out.wages = {}
	for k: String in crews:
		out.wages[k] = 0
	for l in r.net.open_lifts:
		_pay(out, "lifts", "lifts", SkiDay.lift_cost(l), l.id)
	for run in r.net.open_runs:
		_pay(out, "grooming", "parks" if Resort.is_park(run) else "runs", SkiDay.run_cost(run), run.id)
	for b in r.open_buildings():
		if b.kind in ["chalet", "hut"]:
			_pay(out, "village", b.kind, Balance.building(b).daily, b.id)
	for s in r.open_shops():
		_pay(out, "village", "hotels" if s.kind == "hotel" else "shops", Balance.shop(s).daily, s.id)
	var services: int = out.costs.services
	for k: String in crews:
		if Balance.CREWS[k].services > 0.0:
			_pay(out, k, "services", services, -1, Balance.CREWS[k].services)
	out.costs.crews = Resort.sum(out.wages)
	# Snowmaking keeps its own line, because it runs on nights when the resort is shut.
	out.wages.snowmaking = roundi(r.snowmakers.reduce(func(n: float, m: Dictionary) -> float: return n + m.get("wages", 0.0), 0.0))

func _pay(out: Dictionary, k: String, line: String, cost: int, id: int, share := -1.0) -> void:
	var part := roundi(cost * (share if share >= 0.0 else Balance.CREWS[k].share))
	var paid := roundi(part * pay_factor(k))
	out.costs[line] -= part
	out.wages[k] += paid
	if id >= 0:
		out.items[id].cost += paid - part

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"crews": crews.duplicate(true), "rates": rates.duplicate(), "wobble": wobble, "housing_from": housing_from, "calm_until": calm_until}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	for k: String in crews:
		if d.crews.has(k):
			crews[k].merge(d.crews[k], true)
			rates[k] = d.rates[k]
	wobble = d.wobble
	housing_from = d.housing_from
	calm_until = d.calm_until
	return true

## For a save from before there were crews: everyone is hired at a fair rate and has worked here before.
## Nobody minds about housing or strikes until the winter after this one.
func move_in() -> void:
	_roll_rates()
	housing_from = (resort.day / Balance.YEAR + 1) * Balance.YEAR
	calm_until = housing_from
	for k: String in crews:
		crews[k].pay = rates[k]
		crews[k].skill = 0.5
