class_name Goals
extends RefCounted
## Things to achieve that pay tokens. To add one, put a line in LIST:
##   {"id": "fame_90", "name": "Reach a reputation of 90", "tokens": 40, "reached": func(r: Resort) -> bool: return r.buzz >= 90.0}
## Never change an id once it has shipped, because saves remember which goals were paid.

static var LIST: Array[Dictionary] = _events() + _firsts()

## One for the first win of each event.
static func _events() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: String in Balance.EVENTS:
		out.append({"id": k, "name": "Win the vote for the " + Balance.EVENTS[k].name, "done": "You won the vote for the " + Balance.EVENTS[k].name, "tokens": Balance.EVENTS[k].tokens,
			"reached": func(r: Resort) -> bool: return r.events[k].times_won() > 0})
	return out

## Things to do once, from a first winter to the very end.
static func _firsts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x: Array in [["runs", "Own %d runs", "You own %d runs", [[10, 5], [50, 25], [150, 100]], func(r: Resort) -> int: return r.runs.size() - r.parks().size()],
			["day", "Welcome %s skiers in a day", "%s skiers came in one day", [[1000, 5], [5000, 20], [10_000, 40]], func(r: Resort) -> int: return r.last_day.get("visitors", 0)],
			["fame", "Reach a reputation of %d", "Your reputation reached %d", [[60, 10], [75, 20], [90, 50]], func(r: Resort) -> int: return floori(r.buzz)],
			["winter", "Reach %d winter goals", "You reached %d winter goals", [[3, 15], [10, 40]], func(r: Resort) -> int: return r.winter_goals.times_won()],
			["storms", "Get through %d storms in a row without an avalanche", "You got through %d storms in a row without an avalanche", [[15, 10], [60, 40]], func(r: Resort) -> int: return r.avalanches.clean],
			["dry", "Make a profit in a very dry winter", "You made a profit in a very dry winter", [[1, 25]], func(r: Resort) -> int: return int(r.last_season.get("winter", "") == "drought" and r.last_season.profit > 0)],
			["passes", "Sell %s season passes for one winter", "You sold %s season passes for one winter", [[25_000, 20]], func(r: Resort) -> int: return r.passes.most_sold()],
			["crews", "Have 100 people in your crews, all at a mood of %d", "100 happy people work for you, all at a mood of %d", [[72, 20]], func(r: Resort) -> int: return r.staff.lowest_mood() if r.staff.total(r.staff.hired) >= 100 else 0]]:
		for step: Array in x[3]:
			var n: Variant = Resort.coins(step[0]) if x[0] in ["day", "passes"] else step[0]
			out.append({"id": "%s_%d" % [x[0], step[0]], "name": x[1] % n if "%" in x[1] else x[1], "done": x[2] % n if "%" in x[2] else x[2], "tokens": step[1], "reached": func(r: Resort) -> bool: return x[4].call(r) >= step[0]})
	return out

## Pays for every goal reached for the first time. Looked at once a day.
static func check(r: Resort) -> void:
	for g in LIST:
		if not r.goals_done.has(g.id) and g.reached.call(r):
			r.goals_done[g.id] = r.day
			r.earn_tokens(g.tokens)
			r.news.emit("%s! You earned %s." % [g.get("done", g.name), Balance.tokens(g.tokens)])
