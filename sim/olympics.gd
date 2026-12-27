class_name Olympics
extends RefCounted
## The race to host the Winter Olympics. A committee votes every fourth winter. You need a big enough
## resort to apply, and then you have to beat made-up resorts from around the world.
##
## How the vote works:
## 1. Each thing in Balance.OLYMPICS is worth 0 to 1: LEAST_WORTH at the minimum, 1 at `best` and nothing extra above that.
## 2. Every vote the committee cares double about two of them and half about another. It only hints which.
## 3. A bid's score is the weighted average, pulled down by its weakest point.
## 4. The day itself moves every score a little. The highest score wins.
## Rivals are scored in exactly the same way as the player.

## The only place the name is written, so it is easy to change.
const NAME := "Winter Olympics"

## What the committee says. cares: it counts double. relaxed: it counts half. doubt and praise: about your own bid.
const WORDS := {
	"acres": {"cares": "\"Last time everyone was on top of each other. We want room to breathe.\"",
		"relaxed": "\"A small mountain can still put on a big show.\"",
		"doubt": "They think your mountain feels small.", "praise": "They got lost on your mountain, and loved it."},
	"black": {"cares": "\"The best skiers alive are coming. Please don't bore them.\"",
		"relaxed": "\"It doesn't all have to be frightening, you know.\"",
		"doubt": "They think the best skiers would find it easy.", "praise": "Your steep runs scared them, in a good way."},
	"drop": {"cares": "\"A champion's legs should be burning long before the finish.\"",
		"relaxed": "\"Short races are exciting too.\"",
		"doubt": "They say the big race would be over too soon.", "praise": "They can't stop talking about your longest descent."},
	"room": {"cares": "\"Nobody should miss a final because they were standing in a line.\"",
		"relaxed": "\"People will wait. It's the Games.\"",
		"doubt": "They worry about getting the crowds up the hill.", "praise": "They never once waited for a lift."},
	"village": {"cares": "\"Medals are won on the mountain. Memories are made in the streets.\"",
		"relaxed": "\"We come for the sport, not the shopping.\"",
		"doubt": "They ran out of things to do after dark.", "praise": "They stayed out late in your village."},
	"rooms": {"cares": "\"Last time the athletes slept an hour away. Never again.\"",
		"relaxed": "\"Some of us rather enjoy a train ride in the morning.\"",
		"doubt": "They wonder where everyone would sleep.", "praise": "They slept very well."},
	"parks": {"cares": "\"Young people have stopped watching. Show us something that flies.\"",
		"relaxed": "\"All that spinning makes some of us dizzy.\"",
		"doubt": "They saw nothing that would make a teenager look up.", "praise": "They tried to clap and hold their breath at once."},
	"snow": {"cares": "\"We once had to bring the snow in by truck. We'd rather not talk about it.\"",
		"relaxed": "\"The sky will provide. It usually does.\"",
		"doubt": "They keep asking what happens in a dry winter.", "praise": "They stopped worrying about the weather."},
	"fame": {"cares": "\"We'd like to name the host without having to explain where it is.\"",
		"relaxed": "\"We do love discovering somewhere new.\"",
		"doubt": "Half of them hadn't heard of you.", "praise": "They had all heard of you before they came."},
}

## Made-up resorts. best and worst are what each is known for.
const RIVALS := [
	{"name": "Eisenkamm", "country": "Austria", "best": ["drop", "fame"], "worst": ["parks"], "about": "Racing has been its whole life for a century."},
	{"name": "Val Cordier", "country": "France", "best": ["acres", "rooms"], "worst": ["village"], "about": "Endless runs, and hotels as far as you can see."},
	{"name": "Skarnheim", "country": "Norway", "best": ["snow", "black"], "worst": ["rooms"], "about": "Cold, steep and proud of both."},
	{"name": "Yukimori", "country": "Japan", "best": ["village", "acres"], "worst": ["drop"], "about": "Deep snow, and a village everybody falls for."},
	{"name": "Monte Falcetto", "country": "Italy", "best": ["village", "fame"], "worst": ["snow"], "about": "Beautiful food. Nervous about the weather."},
	{"name": "Silver Moose", "country": "Canada", "best": ["parks", "black"], "worst": ["village"], "about": "Big jumps, big trees, not much town."},
	{"name": "Baekho Valley", "country": "South Korea", "best": ["room", "parks"], "worst": ["acres"], "about": "Brand new, very fast and very well organized."},
	{"name": "Glarnspitz", "country": "Switzerland", "best": ["rooms", "drop"], "worst": ["room"], "about": "Grand hotels and slow, charming lifts."},
	{"name": "Lumikero", "country": "Finland", "best": ["snow", "parks"], "worst": ["drop"], "about": "A gentle hill with the best park riders alive."},
	{"name": "Stormhorn", "country": "Sweden", "best": ["room", "snow"], "worst": ["black"], "about": "Never late, never short of snow, never steep."},
]

signal voted(result: Dictionary)

var resort: Resort
var seed_value := 0
var applied := 0                     ## the number of the vote you have applied for, or 0
var results: Array[Dictionary] = []  ## every vote so far, oldest first
var host_year := 0                   ## the winter you host, or 0

func _init(r: Resort) -> void:
	resort = r

# ---------------------------------------------------------------- calendar. Vote 1 is in year 4, vote 2 in year 8

static func vote_day(n: int) -> int:
	return (n * Balance.OLYMPIC_YEARS - 1) * Balance.YEAR + Balance.OLYMPIC_VOTE

static func deadline(n: int) -> int:
	return (n * Balance.OLYMPIC_YEARS - 1) * Balance.YEAR + Balance.OLYMPIC_DEADLINE

## The next vote still to come.
func next_vote() -> int:
	var n := 1
	while vote_day(n) <= resort.day:
		n += 1
	return n

func vote_year(n := next_vote()) -> int:
	return n * Balance.OLYMPIC_YEARS

func has_applied() -> bool:
	return applied == next_vote()

func too_late() -> bool:
	return resort.day > deadline(next_vote())

func is_games_day(day := resort.day) -> bool:
	var t := day % Balance.YEAR
	return host_year > 0 and day / Balance.YEAR + 1 == host_year and t >= Balance.GAMES[0] and t <= Balance.GAMES[1]

## True from winning the vote until the Games are over.
func is_host() -> bool:
	return host_year > 0 and resort.day <= (host_year - 1) * Balance.YEAR + Balance.GAMES[1]

func times_won() -> int:
	return results.filter(func(x: Dictionary) -> bool: return x.won).size()

# ---------------------------------------------------------------- what you have

## The things that count. Hotels and terrain parks join once the game has them.
static func criteria() -> Array:
	if _criteria.is_empty():
		var made := (Resort as Script).get_script_method_list().map(func(m: Dictionary) -> String: return m.name)
		_criteria = Balance.OLYMPICS.keys().filter(func(k: String) -> bool: return Balance.OLYMPICS[k].get("needs", made[0]) in made)
	return _criteria

static var _criteria := []

## Everything the committee measures, from what is finished and switched on.
func measure() -> Dictionary:
	var out := {}
	var feet := 0.0
	var black := 0
	var drop := 0
	for run in resort.runs:
		if not run.enabled:
			continue
		feet += run.length_ft
		if run.rating == "black":
			black += int(run.length_ft >= Balance.FULL_RUN)
			drop = maxi(drop, run.drop_ft)
	out.acres = int(feet * Balance.RUN_HALF_WIDTH * 2.0 * Balance.FT_PER_PX / 43_560.0)
	out.black = black
	out.drop = drop
	out.room = SkiDay.capacity(resort).total
	# A village is only as good as the thing it is shortest of.
	var room := {}
	for kind: String in Balance.SHOPS:
		if kind != "hotel":
			room[kind] = 0
	for s in resort.shops:
		if room.has(s.kind):
			room[s.kind] += Balance.shop(s).enough
	out.village = room.values().min()
	out.snow = _snowmaking_share(feet)
	out.fame = roundi(resort.buzz)
	for k: String in Balance.OLYMPICS:
		if Balance.OLYMPICS[k].has("needs"):
			out[k] = roundi(resort.call(Balance.OLYMPICS[k].needs)) if resort.has_method(Balance.OLYMPICS[k].needs) else 0
	return out

## How much of your runs have snowmakers beside them, in percent.
func _snowmaking_share(feet: float) -> int:
	var parts := {}
	for m in resort.snowmakers:
		for c: Array in resort.cover_of(m):
			var seen: Dictionary = parts.get_or_add(c[0].id, {})
			for k: int in c[1]:
				seen[k] = true
	var covered := 0.0
	for run in resort.runs:
		if run.enabled and parts.has(run.id):
			covered += run.length_ft * parts[run.id].size() / float(run.sections.size())
	return int(100.0 * covered / maxf(1.0, feet))

## The things you still have too little of.
func missing(mine := measure()) -> Array:
	return criteria().filter(func(k: String) -> bool: return mine[k] < Balance.OLYMPICS[k].least)

## Why you can't apply right now, or an empty string.
func can_apply() -> String:
	if has_applied():
		return "Your bid is in."
	if too_late():
		return "Bids for this vote have closed. The next one opens on Mar 1."
	if is_host():
		return "You are hosting next. You can bid again after the Games."
	if missing():
		return "You need everything on the list before you can apply."
	if resort.cash < Balance.BID_COST:
		return "You are %s coins short." % Resort.coins(Balance.BID_COST - resort.cash)
	return ""

func apply() -> String:
	var why := can_apply()
	if why:
		return why
	resort.cash -= Balance.BID_COST
	resort.season.costs.bid = resort.season.costs.get("bid", 0) + Balance.BID_COST
	applied = next_vote()
	resort.changed.emit()
	return ""

# ---------------------------------------------------------------- the committee

func _dice(n: int, what: String) -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new()
	d.seed = hash([seed_value, n, what])
	return d

static func _shuffled(from: Array, d: RandomNumberGenerator) -> Array:
	var left := from.duplicate()
	var out := []
	while left:
		out.append(left.pop_at(d.randi_range(0, left.size() - 1)))
	return out

## What this vote cares about: {weights, cares, relaxed}.
func mood(n := next_vote()) -> Dictionary:
	# Dealt from the full list, so the mood stays the same when an update adds something to measure.
	var keys: Array = _shuffled(Balance.OLYMPICS.keys(), _dice(n, "mood")).filter(func(k: String) -> bool: return k in criteria())
	var weights := {}
	for k: String in keys:
		weights[k] = Balance.OLYMPICS[k].weight
	for i in 2:
		weights[keys[i]] *= 2.0
	weights[keys[2]] *= 0.5
	return {"weights": weights, "cares": keys.slice(0, 2), "relaxed": keys[2]}

## What an amount is worth to the committee, 0 to 1.
static func worth(k: String, amount: float) -> float:
	var c: Dictionary = Balance.OLYMPICS[k]
	if amount < c.least:
		return Balance.LEAST_WORTH * amount / c.least
	return lerpf(Balance.LEAST_WORTH, 1.0, clampf(inverse_lerp(c.least, c.best, amount), 0.0, 1.0))

## The other way round, for making up rivals.
static func amount_for(k: String, x: float) -> int:
	var c: Dictionary = Balance.OLYMPICS[k]
	var a: float = c.least * x / Balance.LEAST_WORTH if x < Balance.LEAST_WORTH else lerpf(c.least, c.best, inverse_lerp(Balance.LEAST_WORTH, 1.0, x))
	return roundi(a / c.step) * int(c.step)

## A whole bid, 0 to 100.
static func score(amounts: Dictionary, weights: Dictionary) -> float:
	var sum := 0.0
	var all := 0.0
	var weakest := 1.0
	for k: String in weights:
		var x := worth(k, amounts[k])
		sum += x * weights[k]
		all += weights[k]
		weakest = minf(weakest, x)
	return 100.0 * lerpf(sum / all, weakest, Balance.WEAK_POINT)

## The resorts you are up against: name, country, about and what each has. They keep building until the vote.
func rivals(n := next_vote()) -> Array:
	var d := _dice(n, "rivals")
	var picked := _shuffled(RIVALS, d).slice(0, Balance.RIVAL_LEVELS.size())
	# Nobody hosts twice in a row.
	if n > 1 and results.size() and results[-1].vote == n - 1:
		var last: String = results[-1].winner
		if picked.any(func(x: Dictionary) -> bool: return x.name == last):
			picked = _shuffled(RIVALS.filter(func(x: Dictionary) -> bool: return x.name != last), _dice(n, "again")).slice(0, picked.size())
	var years_left := maxi(0, ceili((vote_day(n) - resort.day) / float(Balance.YEAR)) - 1)
	var out := []
	for i in picked.size():
		var who: Dictionary = picked[i]
		var level: float = d.randf_range(Balance.RIVAL_LEVELS[i][0], Balance.RIVAL_LEVELS[i][1])
		level += minf(Balance.RIVALS_GROW[1], (n - 1) * Balance.RIVALS_GROW[0]) - years_left * 0.02
		var has := {}
		for k: String in Balance.OLYMPICS:
			var x := level + d.randf_range(-0.07, 0.07)
			if k in who.best:
				x += 0.12
			elif k in who.worst:
				x -= 0.2
			has[k] = amount_for(k, clampf(x, Balance.LEAST_WORTH, 1.0))
		out.append({"name": who.name, "country": who.country, "about": who.about, "has": has})
	return _shuffled(out, d)

## How the bid looks today: {gap, leader, doubt, praise, word}. gap is points ahead of the best rival.
func standing() -> Dictionary:
	var m := mood()
	var mine := measure()
	var leader := {}
	var most := 0.0
	for x: Dictionary in rivals():
		var s := score(x.has, m.weights)
		if s > most:
			most = s
			leader = x
	var gap := score(mine, m.weights) - most
	var word := "Nobody on the committee is talking about you."
	if gap >= 7.0:
		word = "You are the one to beat."
	elif gap >= 1.5:
		word = "You are a favorite, but %s is close." % leader.name
	elif gap >= -3.0:
		word = "It is too close to call between you and %s." % leader.name
	elif gap >= -10.0:
		word = "You are in the running, but they prefer %s." % leader.name
	elif gap >= -20.0:
		word = "You are an outsider. %s is well ahead." % leader.name
	return {"gap": gap, "leader": leader.name, "word": word}.merged(_opinion(mine, m.weights))

## The most and least impressive things about a bid.
static func _opinion(mine: Dictionary, weights: Dictionary) -> Dictionary:
	var keys: Array = weights.keys()
	var gain := func(k: String) -> float: return worth(k, mine[k]) * weights[k]
	var loss := func(k: String) -> float: return (1.0 - worth(k, mine[k])) * weights[k]
	var top: String = keys.reduce(func(a: String, b: String) -> String: return b if gain.call(b) > gain.call(a) else a)
	var low: String = keys.reduce(func(a: String, b: String) -> String: return b if loss.call(b) > loss.call(a) else a)
	return {"praise": top, "doubt": low if loss.call(low) > 0.05 else ""}

## Called once a day.
func new_day() -> void:
	var t := resort.day_of_year()
	if resort.day == vote_day(next_vote_on(resort.day)):
		_vote(next_vote_on(resort.day))
	elif resort.day == deadline(next_vote()) - 60 and not has_applied() and not is_host() and missing().is_empty():
		resort.news.emit("Two months left to bid for the %s. See the Office." % NAME)
	elif is_games_day() and t == Balance.GAMES[0]:
		resort.news.emit("The %s begin at your resort today!" % NAME)
	elif host_year == resort.year() and t == Balance.GAMES[1] + 1:
		resort.market *= Balance.GAMES_FAME
		resort.news.emit("The Games are over. The whole world has seen your resort now.")

static func next_vote_on(day: int) -> int:
	return maxi(1, ceili((day - Balance.OLYMPIC_VOTE + Balance.YEAR) / float(Balance.OLYMPIC_YEARS * Balance.YEAR)))

func _vote(n: int) -> void:
	var weights: Dictionary = mood(n).weights
	var luck := _dice(n, "day")
	var bids := []
	for x: Dictionary in rivals(n):
		bids.append({"name": x.name, "country": x.country, "you": false, "score": score(x.has, weights)})
	var out := {"vote": n, "year": vote_year(n), "bid": applied == n, "won": false}
	if out.bid:
		var mine := measure()
		out.merge(_opinion(mine, weights))
		bids.append({"name": "You", "country": "", "you": true, "score": score(mine, weights)})
	for b: Dictionary in bids:
		b.score += luck.randf_range(-Balance.VOTE_LUCK, Balance.VOTE_LUCK)
	bids.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	_count_votes(bids)
	out.bids = bids
	out.winner = bids[0].name
	out.won = bids[0].you
	results.append(out)
	if out.won:
		host_year = out.year + 1
	elif not out.bid:
		resort.news.emit("%s, %s, will host the year %d %s." % [out.winner, bids[0].country, out.year + 1, NAME])
	voted.emit(out)

## Splits the committee's votes. Close bids get close counts. bids are sorted, best first.
static func _count_votes(bids: Array) -> void:
	var all := 0.0
	for b: Dictionary in bids:
		all += exp((b.score - bids[0].score) / 5.0)
	var left := Balance.COMMITTEE
	for i in range(bids.size() - 1, 0, -1):
		bids[i].votes = int(Balance.COMMITTEE * exp((bids[i].score - bids[0].score) / 5.0) / all)
		left -= bids[i].votes
	bids[0].votes = left
	if bids[0].votes == bids[1].votes:
		bids[0].votes += 1
		bids[1].votes -= 1

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"seed": seed_value, "applied": applied, "results": results.duplicate(true), "host_year": host_year}

func restore(d: Dictionary) -> void:
	seed_value = d.seed
	applied = d.applied
	results.assign(d.results)
	host_year = d.host_year
