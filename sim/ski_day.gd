class_name SkiDay
extends RefCounted
## Works out one ski day: who comes, how long they wait, what they spend, how happy they leave.

const LOSS_TEXT := {
	"lines": "Long lift lines", "snow": "Poor snow", "terrain": "Not enough runs for their level",
	"crowds": "Crowded runs", "food": "No room in the chalet", "price": "The ticket price",
}

static func play(r: Resort) -> Dictionary:
	var out := {"open": false, "why": "", "visitors": 0, "tickets": 0, "food": 0, "staff": _staff(r), "happy": 0.0,
		"losses": {}, "turned_away": 0, "waits": {}, "lift_share": {}, "run_load": {}, "fair": 0}
	if not r.buildings.any(func(b: Dictionary) -> bool: return b.kind == "chalet"):
		out.why = "You need a chalet to open"
	elif r.net.open_lifts.is_empty() or r.net.open_runs.is_empty():
		out.why = _why_closed(r)
	if out.why:
		return out
	out.open = true
	var w := r.weather.today()

	# How well the open runs suit each kind of skier, and how much of it there is.
	var match_ := {}
	var suit := 0.0
	for level: String in Balance.MIX:
		var best := 0.0
		for run in r.net.open_runs:
			best = maxf(best, Balance.SUITS[level][run.rating])
		match_[level] = best
		suit += best * Balance.MIX[level]
	var feet := 0.0
	var surface := 0.0
	for run in r.net.open_runs:
		feet += run.length_ft
		surface += run.surface * run.length_ft
	surface /= feet
	var size := 1.0 - exp(-feet / 14000.0)
	var comfort := 0.0
	for l in r.net.open_lifts:
		comfort = maxf(comfort, Balance.LIFTS[l.kind].comfort)
	var quality := (0.5 + 0.5 * suit) * (0.35 + 0.75 * size) + comfort
	out.fair = roundi(22.0 + 24.0 * quality)

	var visitors: float = Balance.MARKET * season_curve(r) * [0.65, 0.65, 0.65, 0.65, 0.8, 1.4, 1.2][r.weekday()]
	visitors *= weather_pull(w) * quality * (0.7 + 0.5 * surface) * (0.45 + r.buzz / 110.0) * price_pull(r.ticket, out.fair)
	var room := Balance.ROADSIDE_SKIERS
	var seats := 0
	for b in r.buildings:
		room += Balance.BUILDINGS[b.kind].get("skiers", 0)
		seats += Balance.BUILDINGS[b.kind].get("seats", 0)
	out.turned_away = maxi(0, int(visitors) - room)
	out.visitors = mini(int(visitors), room)

	_spread(r, out)
	var wait := 0.0
	for id: int in out.waits:
		wait += out.waits[id] * out.lift_share[id]
	out.wait = wait
	var crowd := 0.0
	for run in r.net.open_runs:
		var here: float = out.visitors * 0.6 * 0.45 * out.run_load[run.id] / maxf(1.0, out.visitors)
		crowd = maxf(crowd, here / (run.length_ft / 55.0))
	var fed := minf(1.0, seats * 2.2 / maxf(1.0, out.visitors))

	out.losses = {
		"lines": minf(40.0, maxf(0.0, wait - 1.0) * 2.4),
		"snow": (1.0 - surface) * 24.0,
		"terrain": (1.0 - suit) * 26.0,
		"crowds": clampf(crowd - 0.6, 0.0, 1.0) * 20.0,
		"food": (1.0 - fed) * 10.0,
		"price": clampf((r.ticket / float(out.fair) - 1.0) * 45.0, 0.0, 25.0),
	}
	var happy := 97.0 + comfort * 30.0
	for k: String in out.losses:
		happy -= out.losses[k]
	out.happy = clampf(happy, 0.0, 100.0)
	out.tickets = out.visitors * r.ticket
	out.food = int(minf(out.visitors, seats * 2.2) * Balance.FOOD_SPEND)
	return out

## Shares skiers between lifts, with fewer picking a lift the longer its line gets.
static func _spread(r: Resort, out: Dictionary) -> void:
	var here: float = out.visitors * 0.62
	var pull := {}
	var cycle := {}
	for l in r.net.open_lifts:
		var spec: Dictionary = Balance.LIFTS[l.kind]
		var reach := 0.0
		var feet := 0.0
		for e: Dictionary in r.net.from_lift[l.id]:
			var run := r.find(e.run)
			if not r.net.is_open(e.run):
				continue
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
			var per_hour: float = Balance.LIFTS[r.find(id).kind].per_hour
			var line := maxf(0.4, here * share / per_hour * 60.0 - cycle[id])
			out.waits[id] = lerpf(out.waits[id], line, 0.5)
	for run in r.net.open_runs:
		out.run_load[run.id] = 0.0
	for id: int in pull:
		var picks := {}
		var sum := 0.0
		for e: Dictionary in r.net.from_lift[id]:
			if r.net.is_open(e.run):
				var run := r.find(e.run)
				var like := 0.0
				for level: String in Balance.MIX:
					like += Balance.MIX[level] * Balance.SUITS[level][run.rating]
				picks[e.run] = like
				sum += like
		for k: int in picks:
			out.run_load[k] += out.visitors * out.lift_share[id] * picks[k] / sum

static func _staff(r: Resort) -> int:
	var c := 0
	for l in r.net.open_lifts:
		c += Balance.LIFTS[l.kind].daily
	for b in r.buildings:
		c += Balance.BUILDINGS[b.kind].daily
	return c + r.net.open_runs.size() * Balance.RUN_DAILY

static func _why_closed(r: Resort) -> String:
	if r.lifts.is_empty():
		return "You need a lift to open"
	if r.runs.is_empty():
		return "You need a run to open"
	for x: Dictionary in r.runs + r.lifts:
		if r.net.problems.has(x.id):
			return "%s: %s" % [x.name, r.net.problems[x.id]]
	return "Nothing is open"

static func season_curve(r: Resort) -> float:
	var t := r.day_of_year()
	var pts := [[167, 0.5], [190, 0.75], [215, 1.0], [270, 1.0], [295, 0.8], [318, 0.4]]
	var s := 0.5
	for i in pts.size() - 1:
		if t >= pts[i][0]:
			s = lerpf(pts[i][1], pts[i + 1][1], clampf((t - pts[i][0]) / float(pts[i + 1][0] - pts[i][0]), 0.0, 1.0))
	if is_holiday(t):
		s *= 1.45
	return s

static func is_holiday(t: int) -> bool:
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

## A fair price is the best earner: going over loses people faster than going under gains them.
static func price_pull(ticket: int, fair: int) -> float:
	var x := ticket / float(fair)
	return minf(1.3, 1.0 + (1.0 - x) * 0.6) if x <= 1.0 else pow(0.8, (x - 1.0) * 10.0)

## How full the hill is through the day, 0 at opening to 1 at the peak.
static func fill(t: float) -> float:
	return smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.72, 1.0, t))
