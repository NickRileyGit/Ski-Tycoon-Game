class_name SkiDay
extends RefCounted
## Works out one ski day: who comes, how long they wait, what they spend, how happy they leave.

const LOSS_TEXT := {
	"lines": "Long lift lines", "snow": "Poor snow", "terrain": "Not enough runs for their level",
	"crowds": "Crowded runs", "food": "No room in the chalet", "price": "The ticket price",
	"staff": "Grumpy staff", "menu": "Food and drink prices", "parking": "Paying to park", "shop_prices": "Prices in the village",
	"storm": "Steep runs closed after a storm", "cold": "Cold, with nowhere to warm up",
}

## What a complaint is about, in words. Shops are listed by kind.
static func loss_text(k: String) -> String:
	return Balance.SHOPS[k].text if Balance.SHOPS.has(k) else LOSS_TEXT[k]

static func play(r: Resort) -> Dictionary:
	var out := {"open": false, "why": "", "visitors": 0, "income": no_income(), "costs": standing_costs(r), "items": {}, "happy": 0.0,
		"losses": {}, "fits": {}, "turned_away": 0, "shops": {}, "rooms_filled": 0, "guests": 0, "waits": {}, "lift_share": {}, "run_load": {}, "cycle": {}, "fair": 0, "holders": 0}
	if not r.buildings.any(func(b: Dictionary) -> bool: return b.kind == "chalet"):
		out.why = "You need a chalet to open"
	elif not r.has_chalet():
		out.why = "Your only chalet is closed for work"
	elif r.net.open_lifts.is_empty() or r.net.open_runs.is_empty():
		out.why = _why_closed(r)
	if out.why:
		return out
	out.open = true
	out.costs = _costs(r, out)
	var w := r.weather.today()

	var feet := 0.0
	var surface := 0.0
	for run in r.net.open_runs:
		feet += run.length_ft
		surface += run.surface * run.length_ft
	surface /= feet
	out.fits = tastes(r.net.open_runs)
	var comfort := _comfort(r.net.open_lifts)
	var quality := _quality(r.net.open_runs, r.net.open_lifts)
	out.fair = fair_ticket(r.net.open_runs, r.net.open_lifts)

	var parks := r.parks_rating() / 100.0
	var visitors: float = r.market * (1.0 + Balance.PARK_PULL * parks) * season_curve(r) * [0.65, 0.65, 0.65, 0.65, 0.8, 1.4, 1.2][r.weekday()]
	for k: String in r.events:
		if r.events[k].is_on():
			visitors *= r.events[k].spec.crowd
			out.income.games = r.events[k].spec.pay
	visitors *= weather_pull(w) * quality * (0.7 + 0.5 * surface) * fame_pull(r.buzz) * price_pull(r.ticket, out.fair)
	visitors *= 1.0 - clampf(_menu_over(r) * 0.18, 0.0, 0.4)
	visitors *= 1.0 - clampf(_fee(r) * 0.008, 0.0, 0.5)
	visitors *= 1.0 - Balance.GLOOM_CROWD * r.staff.gloom()
	var missed := r.avalanches.missed()
	visitors *= (1.0 - Balance.POWDER_LOST * missed) * (1.0 - Balance.SCARE_CROWD * r.avalanches.scare)
	if r.staff.any_strike():
		visitors *= Balance.STRIKE_CROWD
	visitors *= Balance.DRY_CROWD.get(r.weather.winter, 1.0)
	var held := r.passes.share()
	visitors *= 1.0 + Balance.PASS_EXTRA * held
	var room := Balance.ROADSIDE_SKIERS
	var seats := 0
	var charm := 0.0
	for b in r.open_buildings():
		var spec := Balance.building(b)
		room += spec.get("skiers", 0)
		seats += spec.get("seats", 0)
		charm = maxf(charm, spec.get("charm", 0.0))
	# Hotel guests don't need parking, and some only come because they can stay.
	out.rooms_filled = mini(r.open_rooms(), int(visitors * buyers("hotel", r.shop_prices.hotel)))
	out.guests = out.rooms_filled * Balance.PER_ROOM
	visitors += out.guests * Balance.FROM_AFAR
	room += out.guests
	out.turned_away = maxi(0, int(visitors) - room)
	out.visitors = mini(int(visitors), room)

	_spread(r, out)
	for id: int in out.lift_share:
		var l := r.find(id)
		var trips: float = minf(14.0, 300.0 / maxf(1.0, out.cycle[id] + out.waits[id]))
		out.items[id].rides = mini(int(out.visitors * out.lift_share[id] * trips), int(per_hour(l) * 6 * r.staff.effect("lifts")))
	for run in r.net.open_runs:
		out.items[run.id].skiers = int(out.run_load[run.id]) if not Resort.is_park(run) else _park_riders(out.visitors, run)
	var wait := 0.0
	for id: int in out.waits:
		wait += out.waits[id] * out.lift_share[id]
	out.wait = wait
	var crowd := 0.0
	for run in r.net.open_runs:
		var here: float = out.visitors * 0.6 * 0.45 * out.run_load[run.id] / maxf(1.0, out.visitors)
		crowd = maxf(crowd, here / (run.length_ft / 55.0))
	var fed := minf(1.0, seats * r.staff.effect("village") * Balance.SEATINGS / maxf(1.0, out.visitors))

	out.losses = {
		"lines": minf(40.0, maxf(0.0, wait - 1.0) * 2.4),
		"snow": (1.0 - surface) * 24.0,
		"terrain": (1.0 - choice(out.fits)) * 26.0,
		"crowds": clampf(crowd - 0.6, 0.0, 1.0) * 20.0,
		"food": (1.0 - fed) * 10.0,
		"staff": r.staff.gloom() * Balance.GLOOM,
		"storm": missed * Balance.POWDER_ANGER,
		"cold": r.nowhere_warm() * chill(w.temp) * Balance.COLD,
		"menu": clampf(_menu_over(r) * 16.0, 0.0, 20.0),
		"parking": minf(15.0, _fee(r) * 0.7),
		"price": clampf((r.ticket / float(out.fair) - 1.0) * 45.0, 0.0, 25.0) * (1.0 - held),
	}
	charm += _sell_in_village(r, out) + Balance.PARK_CHARM * parks
	# Cheap food makes people a little happier than fair food.
	for k: String in out.losses:
		if k not in ["terrain", "cold"]:
			out.losses[k] *= Balance.PICKY
	var happy := Balance.CHEER + comfort * 30.0 + charm + clampf(-_menu_over(r) * 6.0, 0.0, 3.0)
	for k: String in out.losses:
		happy -= out.losses[k]
	out.happy = clampf(happy, 0.0, 100.0)
	out.care = clampf(happy + out.losses.terrain, 0.0, 100.0)   ## how well it is run, whatever its size
	out.holders = int(out.visitors * held)
	out.income.tickets = (out.visitors - out.holders) * r.ticket
	out.costs.services = int(services_cost(out.visitors))
	_sell_lunch(r, out, seats)
	_park(r, out)
	r.staff.charge(out)
	out.limits = _limits(r, out, room, seats)
	return out

## How good the skiing looks from the parking lot: whether each kind of skier has something to ski, how much there is,
## and how nice the best lift is.
static func _quality(runs: Array, lifts: Array) -> float:
	var suit := 0.0
	for level: String in Balance.MIX:
		var best := 0.0
		for run: Dictionary in runs:
			best = maxf(best, Balance.SUITS[level][run.rating])
		suit += best * Balance.MIX[level]
	var feet: float = runs.reduce(func(n: float, run: Dictionary) -> float: return n + run.length_ft, 0.0)
	return (0.5 + 0.5 * suit) * (0.35 + 0.75 * (1.0 - exp(-feet / 14000.0))) + _comfort(lifts)

static func _comfort(lifts: Array) -> float:
	return lifts.reduce(func(n: float, l: Dictionary) -> float: return maxf(n, Balance.LIFTS[l.kind].comfort), 0.0)

## Skiers on an average winter day with every run open that has been open in the past year, and fairly priced tickets.
static func ordinary_day(r: Resort) -> float:
	var runs := r.known_runs()
	var room := Balance.ROADSIDE_SKIERS + r.hotel_rooms() * Balance.PER_ROOM
	for b in r.buildings:
		room += Balance.building(b).get("skiers", 0)
	return minf(r.market * _quality(runs, r.lifts) * fame_pull(r.buzz) * Balance.AVERAGE_DAY, room)

## What skiers think a day ticket is worth with these runs and lifts.
static func fair_ticket(runs: Array, lifts: Array) -> int:
	return roundi(22.0 + 24.0 * _quality(runs, lifts))

static func services_cost(visitors: float) -> float:
	return visitors * Balance.SERVICES * visitors / (visitors + Balance.SERVICES_HALF)

## About how many skiers a day each part of the resort can take. Parking is a hard limit.
## Past the others people still come, but lines, crowds and hunger make them unhappy.
static func _limits(r: Resort, out: Dictionary, room: int, seats: int) -> Dictionary:
	var lifts := 0.0
	for l in r.net.open_lifts:
		lifts += _lift_room(l, out.cycle[l.id]) * r.staff.effect("lifts")
	return {"parking": room, "food": int(seats * r.staff.effect("village") * Balance.SEATINGS), "lifts": int(lifts), "runs": int(_run_room(r.net.open_runs))}

## Skiers a day before a lift's line gets long. About 62% are out on the hill at once.
static func _lift_room(l: Dictionary, cycle: float) -> float:
	return per_hour(l) * (cycle + 3.0) / 60.0 / 0.62

static func _run_room(runs: Array) -> float:
	return runs.reduce(func(n: float, run: Dictionary) -> float: return n + run.length_ft, 0.0) / 55.0 * 0.6 / 0.27

## Minutes for a ride up and the longest run back down.
static func _cycle(r: Resort, l: Dictionary) -> float:
	var feet := 0.0
	for e: Dictionary in r.net.from_lift[l.id]:
		feet = maxf(feet, r.find(e.run).length_ft)
	return l.length_ft / Balance.LIFTS[l.kind].ft_per_min + feet / 900.0 + 1.5

## How big the whole resort is, in skiers a day it could take in comfort: lifts, runs, and the smaller of the two.
static func capacity(r: Resort) -> Dictionary:
	var lifts := 0.0
	for l in r.lifts:
		if l.enabled:
			lifts += _lift_room(l, _cycle(r, l))
	var runs := _run_room(r.runs.filter(func(run: Dictionary) -> bool: return run.enabled))
	return {"lifts": int(lifts), "runs": int(runs), "total": int(minf(lifts, runs))}

## How pleased each kind of skier is with a set of runs, 0 to 1. Runs of their own color count most,
## each one adds less than the last, and the others are only a change of scene.
static func tastes(runs: Array) -> Dictionary:
	var out := {}
	for level: String in Balance.WANTS:
		var want: Array = Balance.WANTS[level]
		var own := 0.0
		var others := 0.0
		for run: Dictionary in runs:
			var size := clampf(run.length_ft / Balance.FULL_RUN, 0.2, 1.0)
			if run.rating == want[0]:
				own += size
			else:
				others += size * Balance.SUITS[level][run.rating]
		out[level] = 1.0 - (1.0 - _enough(own, want[1])) * (1.0 - 0.35 * _enough(others, want[1]))
	return out

static func _enough(n: float, want: float) -> float:
	return minf(1.0, log(1.0 + 2.0 * n) / log(1.0 + 2.0 * want))

## The same for all skiers together.
static func choice(fits: Dictionary) -> float:
	var sum := 0.0
	for level: String in fits:
		sum += fits[level] * Balance.MIX[level]
	return sum

## How many people come for a good name, against the pool. About 1 for an unknown resort, 1.4 for a legend.
static func fame_pull(fame: float) -> float:
	return Balance.CROWD * (0.5 + 0.7 * sqrt(fame / Balance.UNKNOWN))

## The share of the pool that stays after days run this well. See Balance.COME_BACK.
static func come_back(care: float) -> float:
	return lerpf(Balance.COME_BACK.least, 1.0, clampf(inverse_lerp(Balance.COME_BACK.none, Balance.COME_BACK.all, care), 0.0, 1.0))

static func no_income() -> Dictionary:
	return {"tickets": 0, "food": 0, "drink": 0, "parking": 0, "shops": 0, "hotels": 0}

## Owed every day of the year, open or not.
static func standing_costs(r: Resort) -> Dictionary:
	var built := r.runs.size() + r.lifts.size() > 0
	return {"land": r.plots.size() * Balance.LAND_DAILY, "office": Balance.OFFICE_DAILY if built and r.in_season() else 0,
		"snowmaking": r.snowmakers.reduce(func(n: int, m: Dictionary) -> int: return n + m.cost, 0)}

static func _costs(r: Resort, out: Dictionary) -> Dictionary:
	var c := standing_costs(r)
	c.merge({"lifts": 0, "runs": 0, "parks": 0, "chalet": 0, "hut": 0, "supplies": 0, "parking": 0, "shops": 0, "hotels": 0, "crews": 0, "avalanches": r.avalanches.daily_cost()})
	for l in r.net.open_lifts:
		var cost := lift_cost(l)
		c.lifts += cost
		out.items[l.id] = {"cost": cost}
	for run in r.net.open_runs:
		var cost := run_cost(run)
		c["parks" if Resort.is_park(run) else "runs"] += cost
		out.items[run.id] = {"cost": cost}
	for b in r.open_buildings():
		var cost: int = Balance.building(b).daily
		c[b.kind] += cost
		out.items[b.id] = {"cost": cost}
	for s in r.open_shops():
		var cost: int = Balance.shop(s).daily
		c["hotels" if s.kind == "hotel" else "shops"] += cost
		out.items[s.id] = {"cost": cost}
	return c

## Care for the snow, and in a park the crew and everything they look after.
static func run_cost(run: Dictionary) -> int:
	var cost: int = Balance.RUN_CARE[run.care].cost
	if Resort.is_park(run):
		cost += Balance.PARK_LEVELS[run.level].daily
		for f: Dictionary in run.features:
			cost += Balance.FEATURES[f.kind].daily
	return cost

static func _park_riders(visitors: int, park: Dictionary) -> int:
	return int(visitors * lerpf(Balance.PARK_RIDERS[0], Balance.PARK_RIDERS[1], Resort.park_rating(park) / 100.0))

static func lift_cost(l: Dictionary) -> int:
	return roundi(Balance.LIFTS[l.kind].daily * Balance.LIFT_SPEEDS[l.speed].cost)

static func per_hour(l: Dictionary) -> int:
	return roundi(Balance.LIFTS[l.kind].per_hour * Balance.LIFT_SPEEDS[l.speed].riders)

## The share of guests who buy at a price. Raising it past fair loses buyers fast.
static func buyers(what: String, price: int) -> float:
	var m: Dictionary = Balance.SHOPS[what] if Balance.SHOPS.has(what) else Balance.MENU[what]
	return clampf(m.buyers * (1.9 - 0.9 * price / float(m.fair)), 0.0, 1.0)

static func _sell_lunch(r: Resort, out: Dictionary, seats: int) -> void:
	for b in r.open_buildings():
		if b.kind != "chalet":
			continue
		var room: float = Balance.building(b).seats
		var guests: float = minf(out.visitors * room / seats, room * Balance.SEATINGS) * r.staff.effect("village")
		var it: Dictionary = out.items[b.id]
		it.guests = int(guests)
		for k: String in Balance.MENU:
			var sold := int(guests * buyers(k, r.menu[k]))
			it[k + "_sold"] = sold
			it[k] = sold * int(r.menu[k])
			it.cost += sold * Balance.MENU[k].supplies
			out.income[k] += it[k]
			out.costs.supplies += sold * Balance.MENU[k].supplies

## Sales at each shop, and how much skiers mind the ones that are missing or too small.
## Returns the happiness points for the kinds that look after everyone.
static func _sell_in_village(r: Resort, out: Dictionary) -> float:
	var expected := r.village_expected()
	var charm := 0.0
	var over := 0.0
	var kinds := 0
	var beds := r.open_rooms()
	for kind: String in Balance.SHOPS:
		var spec: Dictionary = Balance.SHOPS[kind]
		var price: int = r.shop_prices[kind]
		var room := r.shop_room(kind)
		var served := minf(1.0, room / maxf(1.0, out.visitors))
		if spec.has("for_staff"):
			out.losses[kind] = 0.0
			out.shops[kind] = {"served": 1.0, "customers": 0, "sales": 0, "cost": 0}
			continue
		var into := "shops"
		if kind == "hotel":
			into = "hotels"
			served = minf(1.0, beds / maxf(1.0, out.visitors * buyers(kind, price)))
		else:
			served *= r.staff.effect("village")
		out.losses[kind] = spec.misses * (1.0 - served) * expected
		out.shops[kind] = {"served": served, "customers": 0, "sales": 0, "cost": 0}
		if room == 0:
			continue
		charm += served * Balance.SHOP_CHARM
		over += maxf(0.0, price / float(spec.fair) - 1.0)
		kinds += 1
		var all: Dictionary = out.shops[kind]
		for s in r.open_shops():
			if s.kind != kind:
				continue
			var it: Dictionary = out.items[s.id]
			it.customers = int(out.visitors * served * Balance.shop(s).enough / room * buyers(kind, price))
			if kind == "hotel":
				it.customers = int(out.rooms_filled * Balance.shop(s).rooms / beds)
			it.sales = it.customers * price
			it.cost += it.customers * int(spec.supplies)
			out.income[into] += it.sales
			out.costs[into] += it.customers * int(spec.supplies)
			for k: String in ["customers", "sales", "cost"]:
				all[k] += it[k]
	out.losses.shop_prices = clampf(over / maxi(1, kinds) * 10.0, 0.0, 10.0)
	return charm

static func _park(r: Resort, out: Dictionary) -> void:
	# The free road fills up last.
	var left: int = out.visitors
	for b in r.open_buildings():
		if b.kind == "parking":
			var here := mini(left, Balance.building(b).skiers)
			left -= here
			var cars := ceili(here / Balance.PER_CAR)
			out.items[b.id].cars = cars
			out.items[b.id].fees = cars * int(b.fee)
			out.income.parking += cars * int(b.fee)

## How far menu prices sit over fair. 0.5 is half again too much.
static func _menu_over(r: Resort) -> float:
	return (r.menu.food / float(Balance.MENU.food.fair) - 1.0) * 0.65 + (r.menu.drink / float(Balance.MENU.drink.fair) - 1.0) * 0.35

static func _fee(r: Resort) -> float:
	var sum := 0.0
	var n := 0
	for b in r.open_buildings():
		if b.kind == "parking":
			sum += b.fee
			n += 1
	return sum / maxi(1, n)

## Shares skiers between lifts, with fewer picking a lift the longer its line gets.
static func _spread(r: Resort, out: Dictionary) -> void:
	var here: float = out.visitors * 0.62
	var pull := {}
	var cycle: Dictionary = out.cycle
	for l in r.net.open_lifts:
		var spec: Dictionary = Balance.LIFTS[l.kind]
		var reach := 0.0
		var feet := 0.0
		for e: Dictionary in r.net.runs_after(l.id):
			var run := r.find(e.run)
			reach += run.length_ft * (0.5 + run.surface)
			feet = maxf(feet, run.length_ft)
		pull[l.id] = (1.0 - exp(-reach / 5000.0)) * (1.0 + spec.comfort * 3.0)
		cycle[l.id] = l.length_ft / spec.ft_per_min + feet / 900.0 + 1.5
		out.waits[l.id] = 0.0
	for pass_ in 12:
		var total := 0.0
		for id: int in pull:
			total += pull[id] / (1.0 + out.waits[id] / 6.0)
		for id: int in pull:
			var share: float = pull[id] / (1.0 + out.waits[id] / 6.0) / total
			out.lift_share[id] = share
			var per_hour_: float = per_hour(r.find(id)) * r.staff.effect("lifts")
			var line := maxf(0.4, here * share / per_hour_ * 60.0 - cycle[id])
			out.waits[id] = lerpf(out.waits[id], line, 0.5)
	for run in r.net.open_runs:
		out.run_load[run.id] = 0.0
	for id: int in pull:
		var picks := {}
		var sum := 0.0
		for e: Dictionary in r.net.runs_after(id):
			var run := r.find(e.run)
			var like := 0.0
			for level: String in Balance.MIX:
				like += Balance.MIX[level] * Balance.SUITS[level][run.rating]
			picks[e.run] = like
			sum += like
		for k: int in picks:
			out.run_load[k] += out.visitors * out.lift_share[id] * picks[k] / sum

static func _why_closed(r: Resort) -> String:
	if r.lifts.is_empty():
		return "You need a lift to open"
	if r.runs.is_empty():
		return "You need a run to open"
	if r.net.walk_lifts.is_empty():
		return "No lift starts within %s ft of a chalet" % Resort.coins(int(Balance.WALK * Balance.FT_PER_PX))
	# What stops the first lift people can walk to: the lift itself, or the runs from its top.
	for id: int in r.net.walk_lifts:
		var lift := r.find(id)
		if r.net.problems.get(id, "") == Network.NO_RUN and not r.net.from_lift[id].is_empty():
			var run := r.find(r.net.from_lift[id][0].run)
			return "%s: %s" % [run.name, r.net.problems.get(run.id, "")]
		return "%s: %s" % [lift.name, r.net.problems.get(id, "")]
	return "Nothing is open"

static func season_curve(r: Resort) -> float:
	var t := r.day_of_year()
	# Few resorts are open in October, so the ones that are draw a crowd.
	var pts := [[136, 0.75], [160, 0.7], [167, 0.5], [190, 0.75], [215, 1.0], [270, 1.0], [295, 0.8], [318, 0.4], [340, 0.25], [357, 0.15]]
	var s := 0.75
	for i in pts.size() - 1:
		if t >= pts[i][0]:
			s = lerpf(pts[i][1], pts[i + 1][1], clampf((t - pts[i][0]) / float(pts[i + 1][0] - pts[i][0]), 0.0, 1.0))
	if is_holiday(t, Countries.is_southern(r.country)):
		s *= 1.45
	return s

static func is_holiday(t: int, southern := false) -> bool:
	if southern:
		return (t >= 216 and t <= 229) or (t >= 259 and t <= 262)   ## The July school holidays, Jul 5 to 18, and a long weekend from Aug 17
	return (t >= 203 and t <= 216) or (t >= 259 and t <= 262)   ## Dec 21 to Jan 3, and Presidents' weekend

static func weather_pull(w: Dictionary) -> float:
	var f := 1.0
	if w.temp < 5:
		f = 0.6
	elif w.temp < 14:
		f = 0.85
	if w.snow >= 8.0:
		f *= 1.6
	elif w.snow >= 4.0:
		f *= 1.3
	if w.rain > 0.08:
		f *= 0.45
	if w.wind > 30:
		f *= 0.75
	return f

## How cold skiers get, 0 on a mild day to 1 on a bitter one.
static func chill(temp: float) -> float:
	return clampf(inverse_lerp(Balance.COLD_TEMPS[0], Balance.COLD_TEMPS[1], temp), 0.0, 1.0)

## A fair price is the best earner: going over loses people faster than going under gains them.
static func price_pull(ticket: int, fair: int) -> float:
	var x := ticket / float(fair)
	return minf(1.3, 1.0 + (1.0 - x) * 0.6) if x <= 1.0 else pow(0.8, (x - 1.0) * 10.0)

## How full the hill is through the day, 0 at opening to 1 at the peak.
static func fill(t: float) -> float:
	return smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.72, 1.0, t))
