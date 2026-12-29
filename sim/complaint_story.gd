class_name ComplaintStory
extends RefCounted
## What is behind a complaint, for the card that opens from its notice: what happened today, the numbers, and a hint.
## A hint nudges toward something that helps with today's cause, but never says exactly what to do.

const TITLES := {
	"cold": "Cold skiers", "lines": "Long lift lines", "snow": "Rough snow", "crowds": "Crowded runs", "food": "No seats for lunch",
	"price": "Pricey tickets", "menu": "Pricey lunch", "parking": "Paid parking", "shop_prices": "Pricey village", "staff": "Grumpy staff",
	"storm": "Steep runs closed", "strike": "On strike", "rental": "No gear to rent", "help": "Nobody to ask", "school": "No ski lessons",
	"coffee": "No coffee", "pools": "Nowhere to relax", "gift": "Nowhere to buy gifts",
}
## [with none in the village, with too little room]
const SHOP_HINTS := {
	"rental": ["Not everyone owns skis. Somebody could make good money lending them some.", "The rental racks are empty by ten. A bigger shop has bigger racks."],
	"help": ["Lost gloves, lost kids, lost tempers. A friendly face in the village would help.", "One help desk can only answer so many questions."],
	"school": ["Half of them are learning by falling over. A teacher might be kinder.", "The classes are full. Beginners don't mind who teaches them, or where."],
	"coffee": ["Nobody is nice before their first coffee. The village could smell a lot better.", "The coffee line is longer than the lift line. More cups, less grumbling."],
	"pools": ["Sore legs dream of hot water at the end of the day.", "It's a hot pool, not a sardine can. People need room to float."],
	"gift": ["Grandma expects a mug. Right now there's nowhere to buy one.", "The mugs sell out before lunch. A little more shelf space would do."],
}

## what: a few sentences. rows: for the card. hint: one or two sentences.
## show: where to look, as {"item": id}, {"office": tab} or {"village": kind}, or empty.
static func tell(r: Resort, about: String) -> Dictionary:
	if Balance.SHOPS.has(about):
		return _shop(r, about)
	match about:
		"cold": return _cold(r)
		"lines": return _lines(r)
		"snow": return _snow(r)
		"crowds": return _crowds(r)
		"food": return _food(r)
		"price": return _price(r)
		"menu": return _menu(r)
		"parking": return _parking(r)
		"shop_prices": return _shop_prices(r)
		"staff": return _staff(r)
		"storm": return _storm(r)
		"strike": return _strike(r)
	return {}

static func _story(what: String, rows: Array, hint: String, show := {}) -> Dictionary:
	return {"what": what, "rows": rows, "hint": hint, "show": show}

static func _s(n: int) -> String:
	return "" if n == 1 else "s"

# ---------------------------------------------------------------- crews

static func _is_short(r: Resort, crew: String) -> bool:
	return r.staff.effect(crew) < 0.93

static func _crew_state(r: Resort, crew: String) -> String:
	var name_: String = Balance.CREWS[crew].name.to_lower()
	if r.staff.on_strike(crew):
		return "Your %s is on strike." % name_
	return "Your %s has %d of the %d people it needs." % [name_, r.staff.hired(crew), r.staff.needed(crew)]

static func _crew_hint(r: Resort, crew: String) -> String:
	if r.staff.on_strike(crew):
		return "They have a price. So does waiting them out."
	if r.staff.crews[crew].want < r.staff.needed(crew):
		return "They are doing their best, but you asked for a very small team."
	return "People keep quitting. Something about the job is bothering them, and it's worth finding out what."

# ---------------------------------------------------------------- the mountain

static func _cold(r: Resort) -> Dictionary:
	var acres := int(r.acres())
	var warm := mini(r.warm_acres(), acres)
	var what := "It's %d°F out, and " % r.weather.today().temp
	what += "nowhere up on the mountain is warm. The buildings by the road are too far down to help." if warm == 0 else "the warm places up on the mountain only look after part of your runs."
	var hint := "It's a long way down for a hot chocolate. Imagine one halfway up." if warm == 0 else "The warm spots you have are packed. The mountain has room for more, or for bigger ones."
	var shut := r.all_of("building").filter(func(b: Dictionary) -> bool: return r.warms(b) > 0 and b not in r.open_buildings())
	if shut:
		what += " %s is closed for work." % shut[0].name
	return _story(what, [["Temperature", "%d°F" % r.weather.today().temp], ["Acres kept warm", "%s of %s" % [Resort.coins(warm), Resort.coins(acres)]]], hint)

static func _lines(r: Resort) -> Dictionary:
	var waits: Dictionary = r.today.waits
	var lifts := r.net.open_lifts.duplicate()
	lifts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return waits.get(a.id, 0.0) > waits.get(b.id, 0.0))
	var top: Dictionary = lifts[0]
	var rows := [{"heads": ["Lift", "Speed", "Wait"], "lines": lifts.slice(0, 3).map(func(l: Dictionary) -> Array:
		return [l.name, Balance.LIFT_SPEEDS[l.speed].name, "%d min" % roundi(waits.get(l.id, 0.0))])},
		["Skiers today", Resort.coins(r.today.visitors)], ["Lifts are comfortable with", Resort.coins(r.today.limits.lifts)]]
	var what := "The longest line is at %s, about %d minutes." % [top.name, roundi(waits.get(top.id, 0.0))]
	var show := {"item": top.id}
	var down := r.lifts.filter(func(l: Dictionary) -> bool: return r.lift_care.is_broken(l.id))
	if down:
		return _story(what + " %s has broken down, so everyone crowds onto the others." % down[0].name, rows,
			"The repair crew works at its own pace. There are ways to hurry it along.", {"item": down[0].id})
	if _is_short(r, "lifts"):
		return _story("%s %s That makes every lift slower." % [what, _crew_state(r, "lifts")], rows, _crew_hint(r, "lifts"), {"office": "Crews"})
	if SkiDay.is_holiday(r.day_of_year(), Countries.is_southern(r.country)):
		what += " It's a holiday, so more people came than usual."
	elif r.weekday() >= 5:
		what += " It's the weekend, the busiest time of the week."
	var blown := r.lifts.filter(func(l: Dictionary) -> bool: return l.enabled and r.weather.today().wind > Balance.LIFTS[l.kind].wind)
	if blown:
		return _story("%s The wind closed %d lift%s today." % [what, blown.size(), _s(blown.size())], rows,
			"You can't argue with the wind. More ways up in calmer times make a bad day easier.", show)
	if top.speed != "fast":
		return _story(what, rows, "That lift isn't in a hurry, but the people in line are.", show)
	return _story(what + " It already runs as fast as it can.", rows, "It can't go any faster. Bigger chairs, or another way up, would share the load.", show)

static func _snow(r: Resort) -> Dictionary:
	var runs := r.net.open_runs.duplicate()
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (1.0 - a.surface) * a.length_ft > (1.0 - b.surface) * b.length_ft)
	var rows := [{"heads": ["Run", "Snow", "Care"], "lines": runs.slice(0, 3).map(func(run: Dictionary) -> Array:
		return [run.name, Resort.snow_word(run.surface), Balance.RUN_CARE[run.care].name])}]
	# What holds the snow back, using the same rules as Resort._overnight_snow.
	var best: float = Balance.RUN_CARE.extra.rest
	var loads: Dictionary = r.last_day.get("run_load", {})
	var effort := lerpf(0.6, 1.0, r.staff.effect("grooming"))
	var feet := 0.0
	var gap := {"care": 0.0, "crew": 0.0, "wear": 0.0}
	var busiest: Dictionary = runs[0]
	for run: Dictionary in runs:
		var rest: float = Balance.RUN_CARE[run.care].rest
		var wear := minf(0.05, loads.get(run.id, 0.0) * 0.0002) / 0.18
		feet += run.length_ft
		gap.care += (best - rest) * run.length_ft
		gap.crew += rest * (1.0 - effort) * run.length_ft
		gap.wear += wear * run.length_ft
		if loads.get(run.id, 0.0) > loads.get(busiest.id, 0.0):
			busiest = run
	var lazy := runs.filter(func(run: Dictionary) -> bool: return run.care != "extra")
	var show := {"item": (lazy[0] if lazy else runs[0]).id}
	var ago := r.day - r.thawed
	if ago <= Balance.THAW_SHOWS:
		var what := "Warm air or rain last night turned the snow to slush." if ago == 0 else "Warm air or rain turned the snow to slush %d day%s ago, and it hasn't recovered yet." % [ago, _s(ago)]
		return _story(what, rows, "Nobody can groom the rain away, but runs that get more attention bounce back sooner." if lazy
			else "Your grooming crew is giving it everything. It needs a few cold nights, or some fresh snow.", show)
	if gap.crew > 0.03 * feet and gap.crew >= maxf(gap.care, gap.wear):
		return _story("Runs aren't getting smoothed out at night. " + _crew_state(r, "grooming"), rows, _crew_hint(r, "grooming"), {"office": "Crews"})
	if lazy and gap.care >= gap.wear:
		return _story("No fresh snow has covered the bumps, and most runs only get a quick smoothing at night." if gap.care < 0.25 * feet
			else "No fresh snow has covered the bumps, and hardly anyone smooths the runs at night.", rows,
			"You have a grooming crew for a reason. They could do a lot more than you ask of them.", show)
	if gap.wear > 0.08 * feet:
		return _story("Skis wear the snow down all day. About %s people went down %s yesterday, more than the groomers can smooth out in a night." % [Resort.coins(int(loads.get(busiest.id, 0.0))), busiest.name], rows,
			"You have a grooming crew for a reason. Busy runs need them most." if lazy else "The groomers are giving it everything. The same crowd on more runs would be easier on the snow.", show)
	return _story("No fresh snow has fallen lately, and the old snow has been skied over many times.", rows,
		"Your grooming crew is giving it everything. The rest is up to the clouds.", show)

static func _crowds(r: Resort) -> Dictionary:
	# The same sum as in SkiDay.play.
	var on := func(run: Dictionary) -> float: return 0.27 * r.today.run_load.get(run.id, 0.0)
	var runs := r.net.open_runs.duplicate()
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return on.call(a) / a.length_ft > on.call(b) / b.length_ft)
	var top: Dictionary = runs[0]
	var here: float = maxf(1.0, on.call(top))
	var rows := [{"heads": ["Run", "At once", "Room each"], "lines": runs.slice(0, 3).map(func(run: Dictionary) -> Array:
		return [run.name, Resort.coins(int(on.call(run))), "%d ft" % maxi(1, int(run.length_ft / maxf(1.0, on.call(run))))])}, ["Runs open", "%d of %d" % [runs.size(), r.runs.size()]]]
	var what := "%s is the worst: about %s people at once, one every %d ft." % [top.name, Resort.coins(int(here)), maxi(1, int(top.length_ft / here))]
	var shut := r.runs.size() - runs.size()
	if shut * 3 >= r.runs.size():
		return _story(what + " %d of your runs aren't open today, so everyone shares the rest." % shut, rows, "Plenty of your mountain is standing empty. It's worth finding out what keeps it closed.", {"item": top.id})
	return _story(what, rows, "Everyone from the lift ends up in the same place. If only there were another way down.", {"item": top.id})

static func _storm(r: Resort) -> Dictionary:
	var a := r.avalanches
	var closed := a.count("closed")
	var late := a.count("clear")
	var can := a.capacity()
	var rows := [["Closed all day", "%d run%s" % [closed, _s(closed)]], ["Opened late", "%d run%s" % [late, _s(late)]], ["Patrol can clear", "%d a morning" % can]]
	var what := "The snow on your steep runs could slide, so not all of them opened on time. Experts came for exactly those runs."
	var show := {"office": "Patrol"}
	if r.staff.on_strike("patrol"):
		return _story(what + " " + _crew_state(r, "patrol"), rows, _crew_hint(r, "patrol"), {"office": "Crews"})
	if closed and late < can:
		return _story(what, rows, "Patrol had time for more this morning. You have a ski patrol for a reason.", show)
	if closed:
		return _story(what, rows, "Patrol can only be in so many places before breakfast. More hands, or something louder, would help.", show)
	return _story(what, rows, "Patrol got to all of them, just not very early. Some tools work faster than a shovel.", show)

# ---------------------------------------------------------------- buildings and prices

static func _food(r: Resort) -> Dictionary:
	var room: int = r.today.limits.food
	var rows := [["Skiers today", Resort.coins(r.today.visitors)], ["Chalets can feed", Resort.coins(room)]]
	var seats := 0
	for b in r.open_buildings():
		seats += Balance.building(b).get("seats", 0)
	var chalets := r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")
	if seats * Balance.SEATINGS >= r.today.visitors and _is_short(r, "village"):
		return _story("There are enough chairs, but not enough people to cook and serve. " + _crew_state(r, "village"), rows, _crew_hint(r, "village"), {"office": "Crews"})
	var what := "%s people came, and your chalets can only feed %s of them." % [Resort.coins(r.today.visitors), Resort.coins(room)]
	var open := r.open_buildings()
	var shut := chalets.filter(func(b: Dictionary) -> bool: return b not in open)
	if shut:
		return _story(what + " %s is closed for work." % shut[0].name, rows, "This one passes by itself once the builders are done.", {"item": shut[0].id})
	return _story(what, rows, "Eating a sandwich on a snowbank gets old. People would pay for a warm seat.", {"item": chalets[0].id})

static func _price(r: Resort) -> Dictionary:
	var rows := [["Day ticket", "%d coins" % r.ticket], ["Skiers say it's", Office.verdict(r.ticket / float(r.today.fair))], ["Runs open", "%d of %d" % [r.net.open_runs.size(), r.runs.size()]]]
	return _story("People compare the ticket with the runs and lifts that are open today, and they feel they paid too much.", rows,
		"A few grumpy people paying a lot, or many happy ones paying a bit less? Do the math.", {"office": "Tickets"})

static func _menu(r: Resort) -> Dictionary:
	var rows := [{"heads": ["On the menu", "Price", "Skiers say"], "lines": Balance.MENU.keys().map(func(k: String) -> Array:
		return [Balance.MENU[k].name, str(r.menu[k]), Office.verdict(r.menu[k] / float(Balance.MENU[k].fair))])}]
	var chalets := r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")
	return _story("People looked at the menu, sighed and put their wallets away.", rows, "Is that burger made of gold? A smaller price might sell a lot more of them.", {"item": chalets[0].id})

static func _parking(r: Resort) -> Dictionary:
	var lots := r.open_buildings().filter(func(b: Dictionary) -> bool: return b.kind == "parking")
	lots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.fee > b.fee)
	var rows := [{"heads": ["Parking", "Price per car"], "lines": lots.slice(0, 3).map(func(b: Dictionary) -> Array: return [b.name, str(b.fee)])},
		["Earned today", Resort.coins(r.today.income.parking)]]
	return _story("The first thing people do at your resort is pay, before they have even seen the snow.", rows,
		"First impressions count. There may be happier places to earn those coins.", {"item": lots[0].id} if lots else {})

static func _shop_prices(r: Resort) -> Dictionary:
	var over := func(k: String) -> float: return r.shop_prices[k] / float(Balance.SHOPS[k].fair)
	var kinds := Balance.SHOPS.keys().filter(func(k: String) -> bool: return not Balance.SHOPS[k].has("for_staff") and r.shop_room(k) > 0 and over.call(k) > 1.0)
	kinds.sort_custom(func(a: String, b: String) -> bool: return over.call(a) > over.call(b))
	var rows := []
	if kinds:
		rows.append({"heads": ["In the village", "Price", "Skiers say"], "lines": kinds.slice(0, 3).map(func(k: String) -> Array:
			return [Balance.SHOPS[k].sells, str(r.shop_prices[k]), Office.verdict(over.call(k))])})
	return _story("People like your village, but not what it does to their wallets.", rows,
		"Window shopping is free, and that's what they are doing. Friendlier prices would bring them inside.", {"village": kinds[0]} if kinds else {})

static func _shop(r: Resort, kind: String) -> Dictionary:
	var name_: String = Balance.SHOPS[kind].name.to_lower()
	var built := r.shops.filter(func(s: Dictionary) -> bool: return s.kind == kind)
	var room := r.shop_room(kind)
	var rows := [["Skiers today", Resort.coins(r.today.visitors)], ["Room for", Resort.coins(room)], ["Looked after", "%d%%" % floori(r.today.shops[kind].served * 100.0)]]
	var show := {"village": kind}
	if room == 0 and built.is_empty():
		return _story("Your resort has grown, and people expect %s in the village. There is none." % (name_ if kind in ["help", "pools"] else "a " + name_), rows, SHOP_HINTS[kind][0], show)
	if room >= r.today.visitors and _is_short(r, "village"):
		return _story("There is room for everyone, but not enough people to serve them. " + _crew_state(r, "village"), rows, _crew_hint(r, "village"), {"office": "Crews"})
	if built.size() > r.open_shops().filter(func(s: Dictionary) -> bool: return s.kind == kind).size():
		return _story("Your %s in the village can't serve everyone while it is being worked on." % name_, rows, "This one passes by itself once the builders are done.", show)
	return _story("Your %s can look after %s people a day, and %s came." % [name_, Resort.coins(room), Resort.coins(r.today.visitors)], rows, SHOP_HINTS[kind][1], show)

# ---------------------------------------------------------------- staff

static func _staff(r: Resort) -> Dictionary:
	var s := r.staff
	var crews := s.crews.keys().filter(func(k: String) -> bool: return s.needed(k) > 0)
	crews.sort_custom(func(a: String, b: String) -> bool: return s.crews[a].mood < s.crews[b].mood)
	var worst: String = crews[0]
	var rows := [{"heads": ["Crew", "Mood"], "lines": crews.slice(0, 3).map(func(k: String) -> Array:
		return [Balance.CREWS[k].name, Staff.mood_name(s.crews[k].mood)])}]
	var why := s.reasons(worst)
	var hint := "They are cheering up already. A bad mood just takes a while to pass."
	if s.heading(worst) < Balance.GLOOM_BELOW:
		var most: String = why.keys().reduce(func(a: String, b: String) -> String: return a if why[a] <= why[b] else b)
		hint = {"pay": "The resort next door seems to pay better, and everyone at lunch knows it.", "work": "There's a lot of work and too few hands. Tired people don't smile much.",
			"housing": "It's hard to smile after an hour on the bus. They would love to live closer."}[most]
	return _story("Unhappy people run the lifts and serve the soup, and skiers can tell. The %s is the unhappiest. They say: %s" % [Balance.CREWS[worst].name.to_lower(), s.says(worst)], rows, hint, {"office": "Crews"})

static func _strike(r: Resort) -> Dictionary:
	var s := r.staff
	for k: String in s.crews:
		if s.on_strike(k):
			return _story("The %s walked out. Managers cover about a quarter of the work. %s" % [Balance.CREWS[k].name.to_lower(), Balance.CREWS[k].short],
				[["Back by", r.date_text(s.crews[k].strike)], ["Mood", Staff.mood_name(s.crews[k].mood)], ["Pay", "%d a day" % s.crews[k].pay], ["Going rate", "%d a day" % s.rates[k]]], _crew_hint(r, k), {"office": "Crews"})
	return {}
