class_name Contest
extends RefCounted
## The race to host one event. A committee votes every so often. You need a big enough resort to apply,
## and then you have to beat made-up resorts. Balance.EVENTS is the ladder: hosting one event unlocks the next.
##
## How a vote works:
## 1. Each thing in the event's `needs` is worth 0 to 1: LEAST_WORTH at the minimum, 1 at the top and nothing extra above that.
## 2. Every vote the committee cares double about two of them and half about another. It only hints which.
## 3. A bid's score is the weighted average, pulled down by its weakest point.
## 4. The day itself moves every score a little. The highest score wins.
## Rivals are scored in exactly the same way as the player.

## What the committee says. cares: it counts double. relaxed: it counts half. doubt and praise: about your own bid.
const WORDS := {
	"acres": {"cares": "\"Last time was too crowded. We want room to breathe.\"",
		"relaxed": "\"A small mountain can still put on a big show.\"",
		"doubt": "They think your mountain feels small.", "praise": "They got lost on your mountain, and loved it."},
	"black": {"cares": "\"The best skiers alive are coming. Please don't bore them.\"",
		"relaxed": "\"It doesn't all have to be frightening, you know.\"",
		"doubt": "They think the best skiers would find it easy.", "praise": "Your steep runs scared them, in a good way."},
	"drop": {"cares": "\"Legs should be burning long before the finish.\"",
		"relaxed": "\"Short races are exciting too.\"",
		"doubt": "They say the big race would be over too soon.", "praise": "They can't stop talking about your longest descent."},
	"room": {"cares": "\"Nobody should miss a final because of a lift line.\"",
		"relaxed": "\"People will wait.\"",
		"doubt": "They worry about getting the crowds up the hill.", "praise": "They never once waited for a lift."},
	"village": {"cares": "\"Memories are made in the village after dark.\"",
		"relaxed": "\"We come for the sport, not the shopping.\"",
		"doubt": "They ran out of things to do after dark.", "praise": "They stayed out late in your village."},
	"rooms": {"cares": "\"Last time everyone slept an hour away. Never again.\"",
		"relaxed": "\"Some of us enjoy a train ride in the morning.\"",
		"doubt": "They wonder where everyone would sleep.", "praise": "They slept very well."},
	"parks": {"cares": "\"Young people stopped watching. Make something fly.\"",
		"relaxed": "\"All that spinning makes some of us dizzy.\"",
		"doubt": "They saw nothing to make a teenager look up.", "praise": "They tried to clap and hold their breath at once."},
	"park1": {"cares": "\"One great jump is all anyone will remember.\"",
		"relaxed": "\"It isn't only about the biggest jump.\"",
		"doubt": "They have seen better parks than your best one.", "praise": "They want to move into your terrain park."},
	"park2": {"cares": "\"We want two shows at once, so nobody gets bored.\"",
		"relaxed": "\"A small second park will do.\"",
		"doubt": "They think your second park is an afterthought.", "praise": "They couldn't decide which park to watch."},
	"snow": {"cares": "\"We once had to truck the snow in. So embarrassing.\"",
		"relaxed": "\"The sky will provide. It usually does.\"",
		"doubt": "They keep asking what happens in a dry winter.", "praise": "They stopped worrying about the weather."},
	"fame": {"cares": "\"We want a host we don't have to explain to people.\"",
		"relaxed": "\"We do love discovering somewhere new.\"",
		"doubt": "Half of them hadn't heard of you.", "praise": "They had all heard of you before they came."},
}

## Made-up resorts for each event. best and worst are what each is known for.
const RIVALS := {
	"regional": [
		{"name": "Pinecone Hill", "best": ["fame"], "worst": ["drop"], "about": "Everyone here learned to ski on it."},
		{"name": "Old Baldy Tows", "best": ["black"], "worst": ["room"], "about": "Steep, icy and run by one family."},
		{"name": "Fiddler's Notch", "best": ["drop"], "worst": ["acres"], "about": "One long run, and very proud of it."},
		{"name": "Copperpot", "best": ["room"], "worst": ["black"], "about": "New lifts on a gentle hill."},
		{"name": "Badger Bowl", "best": ["acres"], "worst": ["fame"], "about": "Lots of room, and hardly anybody knows."},
		{"name": "Three Barns", "best": ["fame", "room"], "worst": ["drop"], "about": "Hot soup and short lines."}],
	"national": [
		{"name": "Thunder Basin", "best": ["black", "drop"], "worst": ["village"], "about": "Racers love it. Their parents don't."},
		{"name": "Marlow Peak", "best": ["village", "rooms"], "worst": ["black"], "about": "A pretty town with a hill behind it."},
		{"name": "Gray Wolf Ridge", "best": ["acres", "black"], "worst": ["rooms"], "about": "Huge, wild and a long way from a bed."},
		{"name": "Kestrel Mountain", "best": ["room", "fame"], "worst": ["drop"], "about": "The busiest slopes in the country."},
		{"name": "Lantern Pass", "best": ["fame", "village"], "worst": ["acres"], "about": "Small, old and loved by everyone."},
		{"name": "Ironwood", "best": ["drop", "room"], "worst": ["fame"], "about": "Built for racing, and nobody has noticed yet."},
		{"name": "Halfmoon Lake", "best": ["rooms", "acres"], "worst": ["village"], "about": "One giant hotel and a lot of snow."}],
	"xgames": [
		{"name": "Silver Moose", "country": "Canada", "best": ["park1"], "worst": ["rooms"], "about": "Big jumps, big trees, not much town."},
		{"name": "Lumikero", "country": "Finland", "best": ["park1", "park2"], "worst": ["room"], "about": "A gentle hill with the best park riders alive."},
		{"name": "Baekho Valley", "country": "South Korea", "best": ["room", "park2"], "worst": ["fame"], "about": "Brand new, very fast and very well organized."},
		{"name": "Dropline", "country": "United States", "best": ["park1", "fame"], "worst": ["park2"], "about": "One famous jump, on every poster."},
		{"name": "Kuuma Park", "country": "Sweden", "best": ["park2"], "worst": ["rooms"], "about": "Night riding until the lights go out."},
		{"name": "Tuhua Peaks", "country": "New Zealand", "best": ["fame", "rooms"], "worst": ["park2"], "about": "Where the riders spend their summers."},
		{"name": "Val Cordier", "country": "France", "best": ["rooms", "room"], "worst": ["park1"], "about": "Endless hotels, and a park it bought last year."}],
	"olympics": [
		{"name": "Eisenkamm", "country": "Austria", "best": ["drop", "fame"], "worst": ["parks"], "about": "Racing has been its whole life for a century."},
		{"name": "Val Cordier", "country": "France", "best": ["acres", "rooms"], "worst": ["village"], "about": "Endless runs, and hotels as far as you can see."},
		{"name": "Skarnheim", "country": "Norway", "best": ["snow", "black"], "worst": ["rooms"], "about": "Cold, steep and proud of both."},
		{"name": "Yukimori", "country": "Japan", "best": ["village", "acres"], "worst": ["drop"], "about": "Deep snow, and a village everybody falls for."},
		{"name": "Monte Falcetto", "country": "Italy", "best": ["village", "fame"], "worst": ["snow"], "about": "Beautiful food. Nervous about the weather."},
		{"name": "Silver Moose", "country": "Canada", "best": ["parks", "black"], "worst": ["village"], "about": "Big jumps, big trees, not much town."},
		{"name": "Baekho Valley", "country": "South Korea", "best": ["room", "parks"], "worst": ["acres"], "about": "Brand new, very fast and very well organized."},
		{"name": "Glarnspitz", "country": "Switzerland", "best": ["rooms", "drop"], "worst": ["room"], "about": "Grand hotels and slow, charming lifts."},
		{"name": "Lumikero", "country": "Finland", "best": ["snow", "parks"], "worst": ["drop"], "about": "A gentle hill with the best park riders alive."},
		{"name": "Stormhorn", "country": "Sweden", "best": ["room", "snow"], "worst": ["black"], "about": "Never late, never short of snow, never steep."},],
}

signal voted(result: Dictionary)

var resort: Resort
var key := ""
var spec: Dictionary                 ## its line in Balance.EVENTS
var seed_value := 0
var applied := 0                     ## the number of the vote you have applied for, or 0
var results: Array[Dictionary] = []  ## every vote so far, oldest first
var host_year := 0                   ## the last year you were chosen to host, or 0
var seen := [false, false]           ## whether its opening and its final have been watched

func _init(r: Resort, key_: String, seed_: int) -> void:
	resort = r
	key = key_
	spec = Balance.EVENTS[key]
	seed_value = seed_

## Its name with "the" in front, for use in a sentence.
func title() -> String:
	return "the " + spec.name

# ---------------------------------------------------------------- calendar. Vote n is in year n times `every`

func vote_day(n: int) -> int:
	return (n * spec.every - 1) * Balance.YEAR + int(spec.vote)

func deadline(n: int) -> int:
	return (n * spec.every - 1) * Balance.YEAR + int(spec.closes)

## The next vote still to come.
func next_vote() -> int:
	return next_vote_on(resort.day + 1)

## The first vote on this day or later.
func next_vote_on(day: int) -> int:
	return maxi(1, ceili((day - spec.vote + Balance.YEAR) / float(spec.every * Balance.YEAR)))

func vote_year(n := next_vote()) -> int:
	return n * spec.every

## The year the winner of a vote hosts: the same winter if there is still time.
func held_in(n: int) -> int:
	return vote_year(n) + int(spec.vote > spec.days[0])

## "Feb 6 to Feb 22, year 13"
func dates(year: int) -> String:
	return "%s to %s, year %d" % [resort.date_text(spec.days[0]), resort.date_text(spec.days[1]), year]

func has_applied() -> bool:
	return applied == next_vote()

func too_late() -> bool:
	return resort.day > deadline(next_vote())

func is_on(day := resort.day) -> bool:
	var t := day % Balance.YEAR
	return host_year > 0 and day / Balance.YEAR + 1 == host_year and t >= spec.days[0] and t <= spec.days[1]

## "opening" on its first day here, "final" on its last, and "" on every other day.
func big_day() -> String:
	if not is_on() or not resort.in_season():
		return ""
	return {spec.days[0]: "opening", spec.days[1]: "final"}.get(resort.day_of_year(), "")

## Every year you have held it to the end, oldest first.
func years_hosted() -> Array:
	return results.filter(func(x: Dictionary) -> bool: return x.won and _is_over(x.held)).map(func(x: Dictionary) -> int: return x.held)

## True from winning a vote until the event is over.
func is_host() -> bool:
	return host_year > 0 and not _is_over(host_year)

func _is_over(year: int) -> bool:
	return resort.day > (year - 1) * Balance.YEAR + int(spec.days[1])

func times_won() -> int:
	return results.filter(func(x: Dictionary) -> bool: return x.won).size()

## True once you have held it at least once, all the way to the end.
func has_hosted() -> bool:
	return not years_hosted().is_empty()

# ---------------------------------------------------------------- the ladder

## The event you have to host first. Null for the first one.
func before() -> Contest:
	var keys := Balance.EVENTS.keys()
	var i := keys.find(key)
	return resort.events[keys[i - 1]] if i > 0 else null

## Open once you have hosted the one before. Anything you already won or bid for stays open, and so does all below it.
func is_unlocked() -> bool:
	if before() == null or before().has_hosted():
		return true
	var keys := Balance.EVENTS.keys()
	return keys.slice(keys.find(key)).any(func(k: String) -> bool:
		var e: Contest = resort.events[k]
		return e.times_won() > 0 or e.has_applied())

## Where you are with this event, in a word or two.
func status() -> String:
	if is_on():
		return "On now"
	if is_host():
		return "You host on %s" % resort.date_text(spec.days[0])
	if has_applied():
		return "Bid in, vote %s" % resort.date_text(spec.vote)
	if not is_unlocked():
		return "Locked"
	return "Hosted" if has_hosted() else "Open to bid"

# ---------------------------------------------------------------- what you have

func least(k: String) -> int:
	return spec.needs[k][0]

## Everything a committee can measure, from what is finished and switched on.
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
	out.acres = int(resort.acres())
	out.black = black
	out.drop = drop
	out.room = SkiDay.capacity(resort).total
	# A village is only as good as the thing it is shortest of.
	var room := {}
	for kind: String in Balance.SHOPS:
		if kind != "hotel" and not Balance.SHOPS[kind].has("for_staff"):
			room[kind] = 0
	for s in resort.shops:
		if room.has(s.kind):
			room[s.kind] += Balance.shop(s).enough
	out.village = room.values().min()
	out.snow = _snowmaking_share(feet)
	out.fame = roundi(resort.buzz)
	out.rooms = resort.hotel_rooms()
	out.parks = roundi(resort.park_score())
	var parks := resort.known_runs().filter(Resort.is_park).map(Resort.park_rating)
	parks.sort()
	out.park1 = roundi(parks[-1]) if parks.size() > 0 else 0
	out.park2 = roundi(parks[-2]) if parks.size() > 1 else 0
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
	return spec.needs.keys().filter(func(k: String) -> bool: return mine[k] < least(k))

## Why you can't apply right now, or an empty string.
func can_apply() -> String:
	if not is_unlocked():
		return "Host %s first." % before().title()
	if has_applied():
		return "Your bid is in."
	if is_host():
		return "You host this one next. You can bid again afterwards."
	if too_late():
		return "Bids for this vote have closed. You can bid again from %s." % resort.date_text(spec.vote)
	if missing():
		return "You need everything on the list before you can apply."
	if resort.cash < spec.cost:
		return "You are %s coins short." % Resort.coins(spec.cost - resort.cash)
	return ""

func apply() -> String:
	var why := can_apply()
	if why:
		return why
	resort.cash -= spec.cost
	resort.season.costs.bid = resort.season.costs.get("bid", 0) + spec.cost
	applied = next_vote()
	resort.changed.emit()
	return ""

# ---------------------------------------------------------------- the committee

func _dice(n: int, what: String) -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new()
	d.seed = hash([seed_value, n, what if key == "olympics" else key + what])
	return d

static func _shuffled(from: Array, d: RandomNumberGenerator) -> Array:
	var left := from.duplicate()
	var out := []
	while left:
		out.append(left.pop_at(d.randi_range(0, left.size() - 1)))
	return out

## What this vote cares about: {weights, cares, relaxed}.
func mood(n := next_vote()) -> Dictionary:
	var keys := _shuffled(spec.needs.keys(), _dice(n, "mood"))
	var weights := {}
	for k: String in keys:
		weights[k] = spec.needs[k][2]
	for i in 2:
		weights[keys[i]] *= 2.0
	weights[keys[2]] *= 0.5
	return {"weights": weights, "cares": keys.slice(0, 2), "relaxed": keys[2]}

## What an amount is worth to the committee, 0 to 1.
func worth(k: String, amount: float) -> float:
	var c: Array = spec.needs[k]
	if amount < c[0]:
		return Balance.LEAST_WORTH * amount / c[0]
	return lerpf(Balance.LEAST_WORTH, 1.0, clampf(inverse_lerp(c[0], c[1], amount), 0.0, 1.0))

## The other way round, for making up rivals.
func amount_for(k: String, x: float) -> int:
	var c: Array = spec.needs[k]
	var a: float = c[0] * x / Balance.LEAST_WORTH if x < Balance.LEAST_WORTH else lerpf(c[0], c[1], inverse_lerp(Balance.LEAST_WORTH, 1.0, x))
	var step: int = Balance.MEASURES[k].step
	return roundi(a / step) * step

## A whole bid, 0 to 100.
func score(amounts: Dictionary, weights: Dictionary) -> float:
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
	# Nobody hosts twice in a row, and the player is the only one bidding from their own country.
	var last: String = results[-1].winner if results.size() and results[-1].vote == n - 1 else ""
	var home: Variant = resort.get("country")
	var from: Array = RIVALS[key].filter(func(x: Dictionary) -> bool: return x.name != last and (not x.has("country") or x.country != home))
	var picked := _shuffled(from, d).slice(0, spec.rivals.size())
	var years_left := maxi(0, ceili((vote_day(n) - resort.day) / float(Balance.YEAR)) - 1)
	var out := []
	for i in picked.size():
		var who: Dictionary = picked[i]
		var level: float = d.randf_range(spec.rivals[i][0], spec.rivals[i][1])
		level += minf(spec.grow[1], (n - 1) * spec.grow[0]) - years_left * 0.02
		var has := {}
		for k: String in spec.needs:
			var x := level + d.randf_range(-0.07, 0.07)
			if k in who.best:
				x += 0.12
			elif k in who.worst:
				x -= 0.2
			has[k] = amount_for(k, clampf(x, Balance.LEAST_WORTH, 1.0))
		out.append({"name": who.name, "country": who.get("country", ""), "about": who.about, "has": has})
	return _shuffled(out, d)

## How the bid looks today: {gap, leader, doubt, praise, word}. gap is points ahead of the best rival, leader.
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
	return {"gap": gap, "leader": leader, "word": word}.merged(_opinion(mine, m.weights))

## The best thing about a bid, and what costs it the most. Either is empty when nothing stands out.
func _opinion(mine: Dictionary, weights: Dictionary) -> Dictionary:
	var out := {"praise": "", "doubt": ""}
	var best := 0.7
	var lost := 0.0
	for k: String in weights:
		var x := worth(k, mine[k])
		if x > best:
			best = x
			out.praise = k
		if x < 0.8 and (1.0 - x) * weights[k] > lost:
			lost = (1.0 - x) * weights[k]
			out.doubt = k
	if out.praise == out.doubt:
		out.praise = ""
	return out

## Called once a day.
func new_day() -> void:
	var n := next_vote_on(resort.day)
	if resort.day == vote_day(n):
		_vote(n)
	elif resort.day == deadline(next_vote()) - 60 and can_apply() == "":
		resort.news.emit("Two months left to bid for %s. See the Office." % title())
	elif is_on() and resort.day_of_year() == spec.days[0]:
		resort.news.emit("The %s start at your resort today!" % spec.name)
	elif host_year == resort.year() and resort.day_of_year() == spec.days[1] + 1:
		resort.market *= spec.fame
		var up := _after()
		var more := " Now you can bid for %s!" % up.title() if up and not up.times_won() else ""
		if years_hosted().size() == 1:
			more += " A new sign in your village marks the year."
		resort.news.emit("The %s are over, and more people know your resort.%s" % [spec.name, more])

## The next event up the ladder, or null at the top.
func _after() -> Contest:
	var keys := Balance.EVENTS.keys()
	var i := keys.find(key) + 1
	return resort.events[keys[i]] if i < keys.size() else null

func _vote(n: int) -> void:
	var weights: Dictionary = mood(n).weights
	var luck := _dice(n, "day")
	var bids := []
	for x: Dictionary in rivals(n):
		bids.append({"name": x.name, "country": x.country, "you": false, "score": score(x.has, weights)})
	var out := {"vote": n, "year": vote_year(n), "held": held_in(n), "bid": applied == n, "won": false}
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
		host_year = out.held
	elif not out.bid and is_unlocked() and not has_hosted():
		resort.news.emit("%s will host %s." % [place(bids[0]), title()])
	voted.emit(out)

## A resort and where it is.
static func place(b: Dictionary) -> String:
	return "%s, %s" % [b.name, b.country] if b.country else b.name

## Splits the committee's votes. Close bids get close counts. bids are sorted, best first.
static func _count_votes(bids: Array) -> void:
	var all := 0.0
	for b: Dictionary in bids:
		all += exp((b.score - bids[0].score) / 9.0)
	var left := Balance.COMMITTEE
	for i in range(bids.size() - 1, 0, -1):
		bids[i].votes = int(Balance.COMMITTEE * exp((bids[i].score - bids[0].score) / 9.0) / all)
		left -= bids[i].votes
	bids[0].votes = left
	if bids[0].votes == bids[1].votes:
		bids[0].votes += 1
		bids[1].votes -= 1

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"seed": seed_value, "applied": applied, "results": results.duplicate(true), "host_year": host_year, "seen": seen.duplicate()}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	seed_value = d.seed
	applied = d.applied
	results.assign(d.results)
	for x in results:
		x.held = x.get("held", held_in(x.vote))
	host_year = d.host_year
	seen = d.get("seen", [false, false])
	return true
