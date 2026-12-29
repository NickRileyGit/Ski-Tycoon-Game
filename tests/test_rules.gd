extends SceneTree
## godot --headless --script res://tests/test_rules.gd
## To run only some, name them after two dashes: ... test_rules.gd -- village tokens

var failed := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAILED: ", what)

func _init() -> void:
	var land := LandSource.new()
	var tests := {
		"land": test_land.bind(land),
		"build": test_build.bind(land),
		"no_go": test_no_go.bind(land),
		"construction": test_construction.bind(land),
		"save": test_save.bind(land),
		"every_winter_loads": test_every_winter_loads.bind(land),
		"slots": test_slots.bind(land),
		"weather": test_weather.bind(land),
		"debt": test_debt.bind(land),
		"loans": test_loans.bind(land),
		"credit": test_credit.bind(land),
		"bank_in_old_saves": test_bank_in_old_saves.bind(land),
		"drawn_runs": test_drawn_runs.bind(land),
		"prices": test_prices.bind(land),
		"why_rated": test_why_rated,
		"old_save": test_old_save.bind(land),
		"wet_bulb": test_wet_bulb,
		"snowmaking": test_snowmaking.bind(land),
		"snow_needed": test_snow_needed.bind(land),
		"circles": test_circles.bind(land),
		"way_in": test_way_in.bind(land),
		"upgrades": test_upgrades.bind(land),
		"reputation": test_reputation.bind(land),
		"growth": test_growth,
		"height_snow": test_height_snow.bind(land),
		"snow_odds": test_snow_odds.bind(land),
		"menu_and_years": test_menu_and_years.bind(land),
		"tokens": test_tokens.bind(land),
		"seen_from_behind": test_seen_from_behind,
		"village": test_village.bind(land),
		"hotels": test_hotels.bind(land),
		"seasons": test_seasons.bind(land),
		"parks": test_parks.bind(land),
		"country": test_country.bind(land),
		"mountains": test_mountains,
		"tutorial": test_tutorial,
		"southern_winter": test_southern_winter.bind(land),
		"events": test_events.bind(land),
		"ladder": test_ladder.bind(land),
		"event_odds": test_event_odds,
		"big_days": test_big_days.bind(land),
		"shows": test_shows,
		"crews": test_crews.bind(land),
		"strikes": test_strikes.bind(land),
		"housing": test_housing,
		"winter_goals": test_winter_goals.bind(land),
		"crews_in_old_saves": test_crews_in_old_saves.bind(land),
		"avalanche_danger": test_avalanche_danger,
		"patrol": test_patrol,
		"avalanches": test_avalanches,
		"avalanche_days": test_avalanche_days.bind(land),
		"avalanches_in_old_saves": test_avalanches_in_old_saves.bind(land),
		"lift_wear": test_lift_wear,
		"breakdowns": test_breakdowns,
		"rebuilding": test_rebuilding,
		"repeated_repairs": test_repeated_repairs,
		"dry_winters": test_dry_winters.bind(land),
		"season_passes": test_season_passes.bind(land),
		"pass_refunds": test_pass_refunds.bind(land),
		"lift_care_in_old_saves": test_lift_care_in_old_saves.bind(land),
		"play_styles": test_play_styles,
		"harder_in_old_saves": test_harder_in_old_saves.bind(land),
		"warming_huts": test_warming_huts.bind(land),
		"huts_in_old_saves": test_huts_in_old_saves.bind(land),
		"run_edges": test_run_edges,
		"complaints": test_complaints,
		"complaint_stories": test_complaint_stories,
	}
	var only := OS.get_cmdline_user_args()
	for t: String in tests:
		if only.is_empty() or t in only:
			tests[t].call()
	print("%d of %d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)

func opened(land: Object, seed_value := 5) -> Resort:
	var r := Resort.new(land, seed_value)
	check(Autopilot.open_first_hill(r, Vector2i(3, 3)) == "", "a first hill can be built with the starting coins")
	return r

## Buildings on the front must not be drawn over a ridge when you look from behind.
func test_seen_from_behind() -> void:
	var view := WorldView.new()
	Terrain.from_behind = true
	var edge := 0     # Spots only just behind a ridge, where this went wrong before.
	for x in range(900, 1700, 20):
		for y in range(720, 1400, 4):
			var at := Vector2(x, y)
			if Terrain.is_hidden(at) and not Terrain.is_hidden(at, 8.0):
				edge += 1
				check(view._out_of_sight("building", at) and view._out_of_sight("snowmaker", at), "nothing shows over the ridge at %s" % at)
	check(edge > 20, "found spots just behind a ridge (%d)" % edge)
	check(not view._out_of_sight("building", Vector2(1250, 620)), "buildings on the back slope do show")
	Terrain.from_behind = false
	view.free()

func test_land(land: Object) -> void:
	var r := Resort.new(land, 1)
	check(r.buy_plot(Vector2i(3, 1)) != "", "the first plot must touch the road")
	var price: int = r.land_price(Vector2i(3, 3))
	check(r.buy_plot(Vector2i(3, 3)) == "" and r.cash == Balance.START_CASH - price, "buying takes the price")
	check(r.can_buy(Vector2i(6, 3)) != "", "land that isn't next door is not for sale")
	check(r.can_buy(Vector2i(4, 3)) == "" and r.can_buy(Vector2i(2, 3)) == "" and r.can_buy(Vector2i(3, 2)) == "", "left, right and uphill are for sale")
	check(r.can_buy(Vector2i(3, 4)) != "", "nothing is for sale below the road")
	var before := r.cash
	check(r.sell_plot(Vector2i(3, 3)) == "" and r.cash - before == int(price * 0.9), "land sells back at 90%")
	var clean := Resort.new(FakeTerrain.new(), 1)
	check(clean.land_price(Vector2i(1, 3)) < clean.land_price(Vector2i(0, 3)), "boulders make land cheaper")
	var far := Land.survey(land, Vector2i(-40, 3))
	check(far.ground > 0, "land goes on far to the left")
	var dear := 0
	var affordable := true
	for x in range(-20, 20):
		affordable = affordable and r.land_price(Vector2i(x, 3)) < Balance.START_CASH * 0.6
		for y in Land.BANDS - 1:
			dear += int(r.land_price(Vector2i(x, y)) > r.land_price(Vector2i(x, y + 1)))
	print("plots that cost more than the one below: %d of 120" % dear)
	check(dear >= 108, "land costs more higher up")
	check(affordable, "a newcomer can afford any plot on the road")
	var next := Vector2i(4, 3)
	r.cash = 90_000_000
	r.buy_plot(Vector2i(3, 3))
	var quiet := r.land_price(next)
	check(quiet > int(quiet / r.land_demand()), "owning land makes the next plot dearer")
	for profit: int in [440_000, 4_000_000, 50_000_000]:
		r.seasons.assign([{"profit": profit}, {"profit": 0}])
		print("after a winter earning %d: valley %d, summit %d" % [profit, r.land_price(next), r.land_price(Vector2i(4, 0))])
		check(r.land_price(next) > profit * 0.12 and r.land_price(Vector2i(4, 0)) < maxi(profit * 2, 1), "land hurts but is in reach after earning %d" % profit)
	var worth := r.cash
	r.buy_plot(next)
	r.seasons.append({"profit": 200_000_000})
	r.sell_plot(next)
	check(r.cash < worth, "land can't be flipped for a profit when prices rise")

func test_build(land: Object) -> void:
	var r := opened(land)
	check(r.cash >= 0, "opening never overspends")
	check(r.can_sell(Vector2i(3, 3)) != "", "a plot with things on it can't be sold")
	var p := r.projects[-1]
	var before := r.cash
	r.cancel(p)
	check(r.cash - before == p.cost, "cancelling before work starts gives everything back")
	r.next_day()
	p = r.projects[0]
	before = r.cash
	check(r.cancel_refund(p) == int(p.cost * 0.5), "cancelling later gives half back")
	r = opened(land)
	Autopilot.run_days(r, Balance.SEASON_START)
	check(r.projects.is_empty() and r.lifts.size() == 1, "summer is long enough to build the first hill")
	check(r.today.open, "it opens on Nov 15: " + r.today.why)
	r.set_ticket(r.today.fair * 2)
	r.refresh()
	var dear: int = r.today.visitors
	r.set_ticket(r.today.fair)
	r.refresh()
	check(r.today.visitors > dear * 2, "a silly price scares people off")
	r.set_enabled(r.lifts[0], false)
	check(not r.today.open, "closing the only lift closes the resort")

## The red edge, the first click and the finished plan all have to agree about buildings.
func test_no_go(land: Object) -> void:
	var r := opened(land)
	r.cash = 90_000_000
	var chalet: Dictionary = r.all_of("building").filter(func(b: Dictionary) -> bool: return b.kind == "chalet")[0]
	check(r.start_blocked("tow", chalet.at) == "Chalet is in the way.", "no lift starts on a chalet")
	check(r.start_blocked("run", chalet.at) == "Chalet is in the way.", "and no run")
	var beside: Vector2 = chalet.at + Vector2(5 * 8, 0)
	check(r.start_blocked("double", beside).contains("room to line up"), "or right beside one, and it says why: " + r.start_blocked("double", beside))
	check(r.start_blocked("run", beside) == "", "a run may")
	var tried := [0, 0]
	for y in range(-60, 61, 6):
		for x in range(-70, 71, 6):
			var at: Vector2 = chalet.at + Vector2(x, y)
			var plan := r.plan_lift("double", at, at + Vector2(40 if x > 0 else -40, -90), true)
			if not plan.has("item") and not (plan.why.contains("in the way") or plan.why.contains("too close")):
				continue
			var stopped := r.start_blocked("double", at) != ""
			tried[int(stopped)] += 1
			if stopped:
				check(not plan.ok, "a spot that is refused could never be a bottom: %s" % at)
			elif plan.why.contains("too close"):
				check(false, "a lift that can start has room for its line: %s" % at)
	check(tried[0] > 20 and tried[1] > 20, "tried spots inside and outside (%s)" % [tried])
	for tool: String in ["run", "tow", "chalet", "parking", "hut"]:
		check(r.no_go_edges(tool).size() > 20, "%s shows an edge" % tool)
	check(r.no_go_edges("").is_empty() and r.no_go_edges("land").is_empty() and r.no_go_edges("park").is_empty(), "other tools don't")
	var low: Vector2 = chalet.at + Vector2(0, 200)
	check(r.no_go_edges("double", low).size() < r.no_go_edges("double").size(), "the top of a lift can be closer to a chalet than the bottom")

func test_construction(land: Object) -> void:
	var r := opened(land)
	Autopilot.run_days(r, Balance.SEASON_START + 5)
	r.cash = 2_000_000
	var tow := r.lifts[0]
	var across: Vector2 = (tow.top - tow.bottom).orthogonal().normalized() * 60.0
	var mid: Vector2 = tow.bottom.lerp(tow.top, 0.5)
	var plan := {}
	for tilt: float in [0.0, 30.0, -30.0, 60.0]:
		plan = r.plan_lift("double", mid - across, mid + across + Vector2(0, -tilt))
		if plan.ok:
			break
	check(plan.ok, "a chairlift can cross the tow: " + plan.why)
	check(plan.closes.has(tow), "the plan says the tow will close")
	r.build(plan)
	check(r.net.is_open(tow.id), "nothing closes until work starts")
	r.next_day()
	check(not r.net.is_open(tow.id), "the tow closes during the work")
	r.cancel(r.projects[-1])
	check(r.net.is_open(tow.id) or r.runs.all(func(x: Dictionary) -> bool: return x.depth < 12.0), "it opens again afterwards")

func test_save(land: Object) -> void:
	var a := opened(land)
	Autopilot.run_days(a, 200)
	var bytes := var_to_bytes(a.save())
	var b := Resort.new(land, 99)
	check(b.restore(bytes_to_var(bytes)), "a save loads")
	check(b.save().hash() == a.save().hash(), "a loaded game is the same game")
	for part: String in ["weather", "staff", "winter_goals", "avalanches", "lift_care", "passes", "bank"]:
		var broken: Dictionary = bytes_to_var(bytes)
		broken[part] = {}
		print("(an error about a missing key is meant to follow)")
		check(not Resort.new(land, 99).restore(broken), "a save with a broken %s says it did not load" % part)
	Autopilot.run_days(a, 60)
	Autopilot.run_days(b, 60)
	check(a.cash == b.cash and a.day == b.day, "and plays on the same way")

## A save made in any kind of winter, with any outlook, at any time of the year.
func test_every_winter_loads(land: Object) -> void:
	var a := opened(land)
	for days: int in [Balance.OUTLOOK_DAY + 1, 100, 100]:
		Autopilot.run_days(a, days)
		for kind: String in Balance.WINTERS:
			for outlook: String in [""] + Balance.OUTLOOKS.keys():
				a.weather.winter = kind
				a.weather.power = 0.56 if kind == "drought" else 1.0
				a.weather.outlook = outlook
				var b := Resort.new(land, 99)
				check(b.restore(bytes_to_var(var_to_bytes(a.save()))) and b.save().hash() == a.save().hash(), "a %s winter with outlook '%s' loads on day %d" % [kind, outlook, a.day])
	for kind: String in ["dry", "normal", "big"]:
		var old := a.save()
		old.weather.winter = kind
		old.weather.erase("power")
		check(Resort.new(land, 99).restore(old), "a save from before winters had a strength loads in a %s one" % kind)

func test_weather(land: Object) -> void:
	var snow := {"dry": [], "normal": [], "big": []}
	for s in range(1, 60):
		var r := Resort.new(land, s)
		var sum := 0.0
		for d in Balance.SEASON_END:
			r.next_day()
			sum += r.weather.today().snow
		snow[r.weather.winter].append(sum)
	var mean := func(a: Array) -> float: return a.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxi(1, a.size())
	print("snow in a dry, normal and big winter: %d, %d, %d in" % [mean.call(snow.dry), mean.call(snow.normal), mean.call(snow.big)])
	check(mean.call(snow.dry) < mean.call(snow.normal) and mean.call(snow.normal) < mean.call(snow.big), "winters differ")

func test_debt(land: Object) -> void:
	var r := opened(land)
	r.cash = -1_000_000
	Autopilot.run_days(r, Balance.SEASON_START)
	check(not r.over, "the bank waits through summer")
	Autopilot.run_days(r, Balance.BROKE_DAYS)
	check(r.over, "a winter in debt ends the game")

func test_loans(land: Object) -> void:
	var r := opened(land)
	var bank := r.bank
	check(not bank.is_asking() and bank.loans.is_empty(), "nobody needs a loan while there are coins")
	r.cash = 0
	check(bank.is_asking() and bank.offers().size() == 3, "at 0 coins you have to take one, in three sizes")
	r.cash = -7_300
	var o: Dictionary = bank.offers()[0]
	check(o.amount >= 7_300 + Balance.LOAN_SPARE and is_equal_approx(o.rate, 0.12), "the smallest covers the hole and some more")
	check(bank.offers()[2].amount > o.amount and bank.offers()[2].rate > o.rate, "bigger ones cost a bit more")
	var cost := bank.total_cost(o)
	var l := bank.borrow(o)
	check(r.cash == o.amount - 7_300 and bank.debt() == o.amount and not bank.is_asking(), "the coins come at once")
	check(roundi(bank.score) == 620, "the credit score drops")
	# From here on, watch every payment.
	r.cash = 500_000
	var paid := 0
	var summer := 0
	var months := 0
	while bank.loans and months < 40:
		var owed := bank.debt()
		var due := bank.next_payment(l)
		var at := bank.next_payment_day()
		while r.day < at - 1:
			Autopilot.run_days(r, 1)
		check(bank.debt() == owed, "nothing is paid between the firsts")
		var books: int = r.season.costs.get("interest", 0) + r.ahead.costs.get("interest", 0)
		Autopilot.run_days(r, 1)
		if not r.in_season():
			summer += owed - bank.debt()
		if r.day_of_year() > 30 or months < 2:
			check(r.season.costs.get("interest", 0) + r.ahead.costs.get("interest", 0) == books + due - (owed - bank.debt()), "interest is in the books")
		paid += due
		months += 1
	check(bank.loans.is_empty() and paid == cost, "the total is what the bank said: %d and %d" % [paid, cost])
	check(paid > o.amount * 1.08 and paid < o.amount * 1.3, "interest is noticeable but fair with a decent score")
	check(summer == 0, "in summer only interest is due")
	check(bank.score > 650.0, "paying it all on time makes up for the loan")
	# Paying early.
	r.cash = -1
	l = bank.borrow(bank.offers()[0])
	r.cash = 100
	check(bank.pay_back(l, l.owed) != "" and r.cash == 100, "you can't pay back what you don't have")
	r.cash = 900_000
	var score := bank.score
	Autopilot.run_days(r, 1)
	var before := r.cash
	var price := bank.pay_all_price(l)
	check(bank.pay_back(l, l.owed) == "" and bank.loans.is_empty() and r.cash == before - price, "a loan can be paid off early")
	check(bank.score <= score + Balance.CREDIT_ON_TIME, "straight away, that earns no points")

func test_credit(land: Object) -> void:
	for i in range(1, Balance.CREDIT_RATES.size()):
		check(Balance.CREDIT_RATES[i][1] < Balance.CREDIT_RATES[i - 1][1], "a better score is always cheaper")
	check(Bank.rate_at(300.0) == 0.6 and is_equal_approx(Bank.rate_at(850.0), 0.04), "from awful to excellent")
	var r := opened(land)
	var bank := r.bank
	var rates := []
	var limits := []
	while not bank.is_refusing() and rates.size() < 20:
		r.cash = -500
		if bank.is_refusing():
			break
		limits.append(bank.limit())
		rates.append(bank.offers()[0].rate)
		bank.borrow(bank.offers()[0])
	print("one loan after another costs ", rates.map(func(x: float) -> String: return "%d%%" % roundi(x * 100.0)), ", limits ", limits)
	check(rates.size() >= 3 and rates.size() < 10 and rates[-1] > rates[0] * 2.0, "each loan is dearer than the last, until the bank says no")
	check(limits[-1] < limits[0], "and it lends less")
	var heard := []
	bank.refused.connect(func() -> void: heard.append(true))
	Autopilot.run_days(r, 3)
	check(heard.size() == 1, "it says no once, not every day")
	# Missing payments.
	r = opened(land)
	r.cash = -1
	var l: Dictionary = r.bank.borrow(r.bank.offers()[0])
	r.cash = 5
	var score := r.bank.score
	while l.missed == 0:
		r.cash = 5
		r.next_day()
	check(l.owed > l.borrowed and r.bank.score == score - Balance.CREDIT_MISSED, "a missed payment adds to the loan and costs points")
	check(r.cash >= -5_000, "and takes no coins")
	var again := Resort.new(land, 2)
	again.restore(bytes_to_var(var_to_bytes(r.save())))
	check(again.bank.save().hash() == r.bank.save().hash() and again.notice == "", "loans are saved")
	r = opened(land)
	r.cash = 900_000
	Autopilot.run_days(r, Balance.YEAR * 2)
	check(r.bank.score > 700.0, "staying out of debt builds a good score")

func test_bank_in_old_saves(land: Object) -> void:
	for v in range(1, 11):
		var old: Dictionary = FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()
		var r := Resort.new(land, 1)
		check(r.restore(old) and r.cash == old.cash and r.bank.loans.is_empty(), "version %d loads without debt" % v)
		check(r.bank.score >= Balance.CREDIT_START and r.bank.score <= Balance.CREDIT_MOVE_IN, "with a fair credit score")
		check(not r.lifts or r.notice.contains("There is a bank now"), "and says so")
		Autopilot.run_days(r, Balance.YEAR)
		check(not r.over, "and a year goes by")
		var again := Resort.new(land, 2)
		again.restore(bytes_to_var(var_to_bytes(r.save())))
		check(not again.notice.contains("There is a bank now"), "once")

func test_drawn_runs(land: Object) -> void:
	var r := Resort.new(land, 3)
	r.buy_plot(Vector2i(3, 3))
	var lift := Autopilot.best_lift(r, Vector2i(3, 3), "tow")
	r.build(lift)
	var a: Vector2 = lift.item.bottom
	var b: Vector2 = lift.item.top
	var side := (a - b).orthogonal().normalized()
	var line := PackedVector2Array()
	for i in 21:
		line.append(b.lerp(a, i / 20.0) + side * sin(i / 20.0 * TAU) * 30.0)
	var plan := r.plan_run(line)
	check(plan.ok, "a curved run can be drawn: " + plan.why)
	check(plan.item.length_ft > a.distance_to(b) * 10.5, "curves make it longer than a straight line")
	var bend := 0.0
	for p: Vector2 in plan.item.path:
		bend = maxf(bend, absf((p - b).dot(side)))
	check(bend > 24.0, "it follows the drawn curve")
	check(plan.joins.top != "" and plan.joins.bottom != "", "both ends join the lift")
	line.reverse()
	check(r.plan_run(line).item.path[0] == plan.item.path[0], "it can be drawn from the bottom up")
	var hop := PackedVector2Array([b, a, b, a])
	check(not r.plan_run(hop).ok, "a run that climbs back up is refused")
	check(r.plan_run(hop).why.contains("uphill"), "and says it is too much uphill")
	check(not r.plan_run(PackedVector2Array([b, b + Vector2(-900, 0)])).ok, "a run can't leave your land")

## A plain slope, steep in a band, to see how a run on it is explained.
class Ramp:
	var steep: float
	var band := INF     ## how far down the steep part goes
	func _init(s: float, b := INF) -> void:
		steep = s
		band = b
	func height_at(p: Vector2) -> float:
		return 900.0 - (minf(p.y, band) * steep + maxf(0.0, p.y - band) * 0.1) / Balance.SLOPE_SCALE
	func rock_at(_p: Vector2) -> float:
		return 0.0

func test_why_rated() -> void:
	var look := func(land: Object, to: Vector2) -> Dictionary:
		var path := RunShape.even(PackedVector2Array([Vector2.ZERO, to]), RunShape.STEP)
		var run := RunShape.read(land, path)
		run.path = path
		run.rating = Land.rating(run.steepest)
		run.why = RunShape.why_easier(land, run)
		return run
	var straight: Dictionary = look.call(Ramp.new(0.3), Vector2(0, 200))
	check(straight.rating == "blue" and straight.why == "", "straight down blue ground is blue, with nothing to explain")
	check(RunShape.rating_note(straight).ends_with("Black starts at 40%"), "a blue run says what black takes")
	var across: Dictionary = look.call(Ramp.new(0.3), Vector2(200, 200))
	check(across.rating == "green" and across.why.contains("blue ground at an angle"), "cutting across blue ground is green, and says why")
	check(RunShape.rating_note(across) == "Steepest 440 ft: 21%. Blue starts at 25%", "and how far off blue it is")
	var short: Dictionary = look.call(Ramp.new(0.3, 24.0), Vector2(0, 200))
	check(short.rating == "green" and short.why.contains("even it out"), "a short blue patch is evened out, and says so")
	var black: Dictionary = look.call(Ramp.new(0.5), Vector2(0, 200))
	check(RunShape.rating_note(black) == "Steepest 440 ft: 50%", "nothing is harder than black")

func test_prices(land: Object) -> void:
	var r := opened(land)
	Autopilot.run_days(r, Balance.SEASON_START + 40)
	while not r.today.open:
		r.next_day()
	var chalet: Dictionary = r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")[0]
	var lot: Dictionary = r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "parking")[0]
	var before := r.today.duplicate(true)
	check(before.income.food == before.items[chalet.id].food and before.income.drink > 0, "the chalet reports food and drink")
	r.adjust(chalet, "food", 26)
	check(r.today.happy < before.happy and r.today.visitors < before.visitors, "dear food makes fewer, unhappier skiers")
	r.adjust(chalet, "food", 14)
	check(r.today.hash() == before.hash(), "putting the price back undoes it")
	r.adjust(lot, "fee", 10)
	check(r.today.income.parking > 0 and r.today.visitors + r.today.turned_away < before.visitors + before.turned_away and r.today.happy < before.happy, "a parking fee earns money and annoys people")
	r.adjust(lot, "fee", 0)
	r.adjust(r.lifts[0], "speed", "fast")
	check(r.today.costs.lifts > before.costs.lifts and r.today.wait <= before.wait, "fast lifts cost more and never lengthen the line")
	r.adjust(r.lifts[0], "speed", "normal")
	# Over a whole winter no silly setting should beat fair prices.
	var worth := {}
	for food: int in [7, 14, 18, 24]:
		var w := opened(land)
		Autopilot.run_days(w, 40)
		w.adjust(w.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")[0], "food", food)
		Autopilot.run_days(w, Balance.LATEST_CLOSE + 1 - 40)
		worth[food] = w.last_season.profit
	print("winter profit by food price: ", worth)
	check(worth[14] > worth[7] and worth[14] > worth[24], "fair food prices beat silly ones")

## Three resorts, each in its own file. The first is where the only save used to be.
func test_slots(land: Object) -> void:
	var before := SaveSlots.folder
	SaveSlots.folder = "user://test_slots"
	DirAccess.make_dir_absolute(SaveSlots.folder)
	check(SaveSlots.path(1).get_file() == "resort.save", "the save from before there were three is the first")
	check(SaveSlots.current() == 1 and not SaveSlots.is_used(1) and SaveSlots.read(1).is_empty(), "it starts with the first, empty")
	var a := opened(land)
	a.settle("France")
	var b := Resort.new(land, 7)
	b.settle("Chile")
	SaveSlots.write(1, a.save())
	SaveSlots.write(3, b.save())
	SaveSlots.set_current(3)
	check(SaveSlots.current() == 3, "the one played last is remembered")
	check(SaveSlots.read(1).hash() == a.save().hash() and SaveSlots.read(3).hash() == b.save().hash() and not SaveSlots.is_used(2), "resorts don't mix")
	var about := SaveSlots.sum_up(SaveSlots.read(1))
	check(about.country == "France" and about.lifts == a.lifts.size() and about.runs == a.runs.size() and about.coins == a.cash, "the list says what is in a save")
	check(not FileAccess.file_exists(SaveSlots.path(1) + ".new"), "nothing is left lying around")
	SaveSlots.erase(3)
	check(not SaveSlots.is_used(3) and SaveSlots.is_used(1), "deleting one leaves the others")
	for v in range(1, Resort.SAVE_VERSION + 1):
		var old: Dictionary = FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()
		check(SaveSlots.sum_up(old).lifts == old.lifts.size(), "the list can read a save from version %d" % v)
	SaveSlots.erase(1)
	DirAccess.remove_absolute(SaveSlots.folder.path_join("resorts.cfg"))
	DirAccess.remove_absolute(SaveSlots.folder)
	SaveSlots.folder = before

func test_old_save(land: Object) -> void:
	var f := FileAccess.open("res://tests/version_1.save", FileAccess.READ)
	var r := Resort.new(land, 1)
	check(r.restore(f.get_var()), "a save from the first release loads")
	Autopilot.run_days(r, 200)
	check(not r.over and r.season.days_open > 0, "and keeps playing")
	f = FileAccess.open("res://tests/version_2.save", FileAccess.READ)
	r = Resort.new(land, 1)
	check(r.restore(f.get_var()), "a save from the second release loads")
	check(r.in_season() and r.today.open, "in the middle of the same winter")
	check(r.season.first_day != "", "knowing when that winter opened")
	Autopilot.run_days(r, 30)
	check(r.in_season() and Autopilot.add_snowmakers(r, 1) == "", "snowmakers can be added to it")
	Autopilot.run_days(r, Balance.YEAR)
	check(not r.over and r.last_season.days_open > 100, "and it plays through the next winter")
	f = FileAccess.open("res://tests/version_3.save", FileAccess.READ)
	var old: Dictionary = f.get_var()
	r = Resort.new(land, 1)
	check(r.restore(old), "a save from the third release loads")
	check(r.today.open and r.cash == old.cash, "still open, with the same coins")
	for run in r.runs:
		var had: bool = old.snowmakers.any(func(m: Dictionary) -> bool: return m.run == run.id)
		check(not had or r.share_covered(run) == 1.0, "runs that had a snowmaker are still fully covered")
	check(r.snowmakers.size() > old.snowmakers.size(), "with free ones added")
	var again := Resort.new(land, 2)
	again.restore(bytes_to_var(var_to_bytes(r.save())))
	check(again.snowmakers.size() == r.snowmakers.size(), "but only once")
	f = FileAccess.open("res://tests/version_4.save", FileAccess.READ)
	r = Resort.new(land, 1)
	check(r.restore(f.get_var()) and r.projects.size() == 1, "a save from the fourth release loads")
	Autopilot.run_days(r, 40)
	check(r.lifts.any(func(l: Dictionary) -> bool: return l.kind == "quad"), "and its upgrade finishes")
	r = again
	check(r.market >= Balance.MARKET, "the pool of skiers starts to grow")
	Autopilot.run_days(r, Balance.YEAR)
	check(not r.over and r.last_season.days_open > 100, "and it plays through the next winter")

## Published examples: 32 F at 25% is 24 F wet bulb, 35.6 F at 30% is 27 F, and 32 F at 90% is too warm.
func test_wet_bulb() -> void:
	check(absf(Weather.wet_bulb(32.0, 25.0) - 24.0) < 1.0, "wet bulb of freezing dry air")
	check(absf(Weather.wet_bulb(35.6, 30.0) - 27.0) < 1.0, "wet bulb of mild dry air")
	check(Resort.snow_output(Weather.wet_bulb(35.6, 30.0)) > 0.0, "snow can be made just above freezing in dry air")
	check(Resort.snow_output(Weather.wet_bulb(32.0, 90.0)) == 0.0, "but not at freezing in damp air")
	check(Resort.snow_output(15.0) == 1.0 and Resort.snow_output(24.0) < 0.5, "colder nights make more")

func test_snowmaking(land: Object) -> void:
	var none := Resort.new(land, 2)
	none.buy_plot(Vector2i(3, 3))
	check(not none.plan_snowmaker(Vector2(1100, 1300)).ok, "a snowmaker needs a run")
	var opens := {}
	var closes := {}
	var skied := {}
	for guns: int in [0, 1, 3]:
		opens[guns] = 0
		closes[guns] = 0
		skied[guns] = 0
		for s in range(1, 13):
			var r := opened(land, s)
			r.cash += 1_000_000
			check(Autopilot.add_snowmakers(r, guns) == "", "snowmakers fit beside the runs")
			for m: Dictionary in r.all_of("snowmaker"):
				r.adjust(m, "target", "most")
			var warm := 0
			while r.last_season.is_empty():
				if r.day >= Balance.YEAR:
					check(false, "every winter ends")
					break
				if r.in_season() and r.season.days_open == 0 and r.today.open:
					opens[guns] += r.day_of_year() / 12.0
				Autopilot.run_days(r, 1)
				for m in r.snowmakers:
					warm += int(m.made > 0.0 and r.wet_bulb_at(m.at, r.weather.today()) > 28.0)
			check(warm == 0, "nothing is made above 28 F wet bulb")
			closes[guns] += r.day_of_year() / 12.0
			skied[guns] += r.last_season.days_open / 12.0
			if guns:
				check(r.last_season.costs.snowmaking > 0, "snowmaking costs money")
	for guns: int in opens:
		print("%d runs with snowmakers: opens %s, closes %s, %d days open" % [guns, none.date_text(roundi(opens[guns])), none.date_text(roundi(closes[guns])), skied[guns]])
	check(opens[3] < opens[0] - 7.0, "snowmakers open the season earlier")
	check(closes[3] >= closes[0], "and never end it sooner. Spring depends mostly on natural snow")

## A smooth beginner run opens on the base real resorts start with, and steep rocky ground needs several feet.
func test_snow_needed(land: Object) -> void:
	check(RunShape.depth_needed(0.1, 0.0) == 18.0, "gentle, smooth ground opens with 1.5 ft")
	check(RunShape.depth_needed(0.4, 0.0) == 36.0 and RunShape.depth_needed(0.4, 1.0) == 48.0, "a steep run needs 3 ft, or 4 over rocks")
	check(RunShape.depth_needed(0.9, 1.0) == 66.0, "and nothing needs more than 5.5 ft")
	for s in 20:
		check(RunShape.depth_needed(s * 0.04 + 0.04, 0.3) >= RunShape.depth_needed(s * 0.04, 0.3), "steeper never needs less")
	check(Balance.feet(23.9) == "1.9 ft" and Balance.feet(24.0) == "2 ft" and Balance.feet(66.0) == "5.5 ft", "a run just short never looks ready")
	var r := opened(land)
	Autopilot.run_days(r, 60)
	var run := r.runs[0]
	r.winter_on = true
	run.sections.fill(run.needs)
	Resort._measure(run)
	r.refresh()
	check(not r.net.problems.get(run.id, "").begins_with("Needs"), "a run opens at its own depth")
	run.needs += 6.0
	r.refresh()
	check(r.net.problems.get(run.id, "").begins_with("Needs"), "and one that needs more stays shut in the same snow")
	run.needs -= 6.0
	var m := {"id": 990, "type": "snowmaker", "name": "S", "at": run.path[4], "tiles": [], "target": "deep", "made": 0.0, "cost": 0, "why": "", "paid": 0}
	r.snowmakers.append(m)
	run.sections.fill(run.needs)
	for n in 200:
		r.weather.days[0].merge({"temp": 5.0}, true)
		r._run_snowmaker(m)
	check(absf(run.sections[1] - run.needs - 12.0) < 0.1, "a snowmaker stops a foot above what the run needs")
	r = Resort.new(land, 1)
	var old: Dictionary = FileAccess.open("res://tests/version_8.save", FileAccess.READ).get_var()
	check(r.restore(old) and r.runs.all(func(x: Dictionary) -> bool: return x.needs >= 18.0), "a save from the eighth release learns what its runs need")
	check(r.notice.contains("Waiting for more snow now: "), "and says which ones that shuts")
	var again := Resort.new(land, 2)
	again.restore(bytes_to_var(var_to_bytes(r.save())))
	check(not again.notice.contains("Waiting"), "but only once")

func test_circles(land: Object) -> void:
	var r := opened(land)
	Autopilot.run_days(r, 60)
	r.cash += 500_000
	var run := r.runs[0]
	for x in r.runs:
		run = x if x.length_ft > run.length_ft else run
	var plan := r.plan_snowmaker(run.path[8] + Vector2(6, 0), run)
	check(r.build(plan) == "", "a snowmaker can go at the top of a run")
	check(r.share_covered(run) > 0.1 and r.share_covered(run) < 0.8, "it covers part of a long run")
	while r.snowmakers.is_empty() or r.snowmakers[0].made == 0.0:
		r.next_day()
	check(run.sections[0] > run.sections[-1] and run.depth < run.mean, "snow piles up only inside the circle")
	check(not r.net.is_open(run.id), "and the run waits for its thinnest part")

func test_way_in(land: Object) -> void:
	var r := opened(land)
	Autopilot.run_days(r, Balance.SEASON_START + 1)
	check(r.today.open and r.net.walk_lifts.size() == 1, "the first lift is a walk from the chalet")
	var chalet: Dictionary = r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")[0]
	var tow := r.lifts[0]
	var home: Vector2 = chalet.at
	chalet.at = tow.bottom + Vector2(160, 0)
	r.refresh()
	check(not r.today.open and r.today.why.contains("chalet"), "a chalet too far away can't open the resort: " + r.today.why)
	chalet.at = home
	# A second lift up the hill, reached only by skiing down from the first.
	var upper := tow.duplicate(true)
	var far: Vector2 = tow.top + Vector2(0, -400)
	upper.merge({"id": 900, "name": "Upper", "bottom": far, "top": far + Vector2(0, -100)}, true)
	var loop := r.runs[0].duplicate(true)
	loop.merge({"id": 901, "name": "Loop", "path": RunShape.even(PackedVector2Array([upper.top, far]), 4.0)}, true)
	r.lifts.append(upper)
	r.runs.append(loop)
	r.refresh()
	check(not r.net.is_open(900) and r.net.is_open(tow.id), "a lift nobody can get to stays shut: " + r.net.problems.get(900, ""))
	var link := r.runs[0].duplicate(true)
	link.merge({"id": 902, "name": "Link", "path": RunShape.even(PackedVector2Array([tow.top, far]), 4.0)}, true)
	r.runs.append(link)
	r.refresh()
	check(r.net.is_open(900), "it opens once a run leads there")
	link.enabled = false
	r.refresh()
	check(not r.net.is_open(900) and r.net.problems[900].contains("Link"), "and says which run it waits for: " + r.net.problems.get(900, ""))
	r.set_enabled(tow, false)
	check(not r.today.open, "closing the way in closes everything above it")
	r.set_enabled(tow, true)
	# The same lift starting where the first one drops people off, then a third on top of that.
	var start: Vector2 = tow.top
	for step: Array in [[upper, loop], [upper.duplicate(true), loop.duplicate(true)]]:
		var top := start + Vector2(0, -100)
		step[0].merge({"bottom": start, "top": top}, true)
		step[1].path = RunShape.even(PackedVector2Array([top, start]), 4.0)
		start = top
		if step[0] != upper:
			step[0].id = 903
			step[1].id = 904
			step[1].name = "High loop"
			r.lifts.append(step[0])
			r.runs.append(step[1])
	r.runs.erase(link)
	r.net.forget()
	r.refresh()
	check(r.net.is_open(900) and r.net.is_open(903), "lifts that start where another drops people off open, one after the other")
	check(r.today.lift_share[903] > 0.0, "and people ride them")
	loop.depth = 0.0
	r.refresh()
	check(r.net.is_open(900) and r.net.is_open(903) and r.today.lift_share[900] > 0.0, "a lift with no open run of its own still carries people to the next one")
	r.runs[-1].depth = 0.0
	r.refresh()
	check(not r.net.is_open(900) and not r.net.is_open(903), "but not when nothing above has enough snow")
	r.runs[-1].depth = 40.0
	r.set_enabled(tow, false)
	check(r.net.problems[900].contains(tow.name), "and it names the lift it waits for: " + r.net.problems[900])

func test_upgrades(land: Object) -> void:
	var r := opened(land)
	Autopilot.run_days(r, 60)
	r.cash = 5_000_000
	var tow := r.lifts[0]
	var chalet: Dictionary = r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")[0]
	var lot: Dictionary = r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "parking")[0]
	var before := r.cash
	var price: int = r.plan_upgrade(chalet).cost
	check(r.upgrade(chalet) == "" and r.cash == before - price, "a chalet can be upgraded")
	check(r.upgrade(chalet) != "", "but not twice at once")
	check(r.all_of("building").size() == 2, "it isn't counted twice during the work")
	r.next_day()
	check(not r.has_chalet(), "it closes during the work")
	var bytes := var_to_bytes(r.save())
	var copy := Resort.new(land, 9)
	copy.restore(bytes_to_var(bytes))
	Autopilot.run_days(copy, 60)
	check(copy.buildings.any(func(b: Dictionary) -> bool: return b.level == 1), "saving during the work keeps it going")
	Autopilot.run_days(r, 30)
	check(chalet.level == 1 and chalet.name == "Lodge" and r.has_chalet(), "it becomes a lodge")
	check(r.upgrade(lot) == "" and r.upgrade(chalet) == "", "lots and lodges go further")
	if tow.length_ft >= 600:
		check(r.upgrade(tow) == "", "a rope tow can become a chairlift")
		Autopilot.run_days(r, 50)
		check(tow.kind == "double" and r.upgrade(tow) == "", "and then a quad")
	Autopilot.run_days(r, 50)
	check(tow.kind == "quad" and tow.name == "Quad chair 1" and r.upgrade(tow) == "", "and then a fast six")
	check(chalet.level == 2 and lot.level == 1, "everything finishes")
	Autopilot.run_days(r, 60)
	check(tow.kind == "six" and r.plan_upgrade(tow).is_empty(), "which is as far as it goes")
	while not r.today.open:
		r.next_day()
	check(r.today.limits.parking == 390 and r.today.limits.food == 748, "and there is room for more skiers")

## Clones one lift, its runs, a lodge and parking many times over, on ground that is the same everywhere.
func big_resort(lifts: int, runs_each: int) -> Resort:
	var r := Resort.new(FakeTerrain.new(), 4)
	for i in lifts:
		var x := i * 900.0
		var id := i * 100 + 1
		r.lifts.append({"id": id, "type": "lift", "kind": "quad", "name": "L%d" % i, "bottom": Vector2(x, 900), "top": Vector2(x, 540),
			"tiles": [], "length_ft": 3600, "drop_ft": 900, "enabled": true, "speed": "normal", "paid": 0})
		for k in runs_each:
			var out := Vector2(30.0 * (k - runs_each / 2.0), 0)
			var path := RunShape.even(PackedVector2Array([Vector2(x, 540), Vector2(x, 700) + out, Vector2(x, 900)]), 4.0)
			r.runs.append({"id": id + 1 + k, "type": "run", "name": "R", "path": path, "tiles": [], "rating": ["green", "blue", "black"][k % 3], "steepest": 0.3, "rocky": 0.0, "needs": 24.0,
				"length_ft": int(RunShape.length(path) * 10), "drop_ft": 900, "depth": 40.0, "mean": 40.0, "sections": Resort._sections(path, 40.0),
				"surface": 0.7, "enabled": true, "care": "extra"})
		r.buildings.append({"id": id + 50, "type": "building", "kind": "chalet", "level": 2, "name": "Lodge", "tiles": [], "at": Vector2(x + 20, 900), "paid": 0})
		r.buildings.append({"id": id + 51, "type": "building", "kind": "parking", "level": 3, "name": "Bus", "tiles": [], "at": Vector2(x, 960), "fee": 0, "paid": 0})
	r.day = 225
	r.winter_on = true
	r.refresh()
	return r

func runs_of(counts: Dictionary, feet := 2500) -> Array:
	var out := []
	for color: String in counts:
		for i in counts[color]:
			out.append({"rating": color, "length_ft": feet})
	return out

func test_reputation(land: Object) -> void:
	var none: float = SkiDay.tastes(runs_of({"green": 3, "blue": 6})).expert
	var one: float = SkiDay.tastes(runs_of({"green": 3, "blue": 6, "black": 1})).expert
	var ten: float = SkiDay.tastes(runs_of({"green": 3, "blue": 6, "black": 10})).expert
	var fifty: float = SkiDay.tastes(runs_of({"black": 50})).expert
	print("experts with 0, 1, 10 and 50 black runs: %.2f %.2f %.2f %.2f" % [none, one, ten, fifty])
	check(one > none * 1.8 and one < 0.6, "one black run helps experts a lot but is far from enough")
	check(ten > one and ten < 0.9 and fifty > 0.99, "it takes 50 to satisfy them")
	check(SkiDay.tastes(runs_of({"black": 50}, 300)).expert < 0.85, "tiny runs don't count in full")
	var r := opened(land)
	check(r.buzz == 40.0, "a new resort is unknown")
	Autopilot.run_days(r, Balance.YEAR)
	print("after one winter: reputation %d, limit %d, happiness %d, profit %d" % [r.buzz, r.fame_limit(), r.last_season.happy, r.last_season.profit])
	check(r.buzz > 30.0 and r.buzz < 48.0, "and a small one stays near 40")
	var limits := []
	for size: Array in [[1, 6], [3, 5], [5, 6], [10, 6], [20, 7]]:
		var b := big_resort(size[0], size[1])
		for run in b.runs:
			run.skied = b.day
		limits.append("%d runs: %d" % [b.runs.size(), b.fame_limit()])
	print("best reputation by size: ", limits)
	var giant := big_resort(26, 6)
	for i in giant.runs.size():
		giant.runs[i].rating = "green" if i < 40 else "blue" if i < 98 else "black"
	giant.buzz = 90.0
	giant.refresh()
	giant.next_day()
	check(giant.fame_limit() > 99.0 and giant.buzz > 90.0, "a giant with plenty of everything can climb to the top")
	for run in giant.runs:
		run.surface = 0.0
		run.care = "light"
	giant.ticket = 200
	giant.refresh()
	giant.next_day()
	check(giant.fame_target(giant.last_day.care) < 75.0, "but not if it is run badly")
	var f := FileAccess.open("res://tests/version_5.save", FileAccess.READ)
	var old: Dictionary = f.get_var()
	r = Resort.new(land, 1)
	check(r.restore(old), "a save from the fifth release loads")
	print("old save: reputation %d is now %d, visitors %d" % [old.buzz, r.buzz, r.today.visitors])
	check(r.buzz < old.buzz and r.buzz > 35.0 and r.notice != "", "its reputation is scored the new way, and the player is told")
	check(r.today.visitors > 0, "and skiers still come")
	var again := Resort.new(land, 1)
	again.restore(bytes_to_var(var_to_bytes(r.save())))
	check(again.notice == "" and again.buzz == r.buzz, "only once")

func test_height_snow(land: Object) -> void:
	var cold := {"snow": 10.0, "rain": 0.0, "temp": 20}
	var base: float = Resort.falls_at(0.0, cold).snow
	var middle: float = Resort.falls_at(250.0, cold).snow
	var peak: float = Resort.falls_at(500.0, cold).snow
	check(base == 10.0 and middle > base * 2.0 and peak > middle * 1.1 and peak < base * 3.0, "snow by height follows real resorts: %.1f %.1f %.1f" % [base, middle, peak])
	var mild := {"snow": 0.0, "rain": 0.5, "temp": 38}
	check(Resort.falls_at(0.0, mild).snow == 0.0 and Resort.falls_at(500.0, mild).snow > 0.0, "rain in the valley can be snow at the top")
	var sums := [0.0, 0.0, 0.0]
	var deepest := 0.0
	for seed_value in range(1, 25):
		var r := opened(land, seed_value)
		Autopilot.run_days(r, 60)
		var run := r.runs[0].duplicate(true)
		run.merge({"id": 950, "path": RunShape.even(PackedVector2Array([Vector2(880, 60), Vector2(880, 260)]), 4.0)}, true)
		run.sections = Resort._sections(run.path, 0.0)
		r.runs.append(run)
		while r.day < 304:
			r.next_day()
			var w := r.weather.today()
			for i in 3:
				sums[i] += Resort.falls_at([0.0, 250.0, 500.0][i], w).snow / 24.0
			deepest = maxf(deepest, run.mean)
		var levels := r.snow_by_height()
		check(levels[2] > levels[0], "high ground holds more snow than low ground")
	print("average winter to Apr 1: %d in at the base, %d in the middle, %d at the peak. deepest high run %d" % [sums[0], sums[1], sums[2], deepest])
	# These are all first winters, so the storm that opens them adds up to 45 in at the peak.
	check(sums[0] > 100 and sums[0] < 220 and sums[2] > 300 and sums[2] < 550, "in the range real resorts report")
	check(deepest < 260.0, "deep snow packs down")

func test_snow_odds(land: Object) -> void:
	const WINTERS := 300
	var months := {}
	var days := 0
	var peak: Array[float] = []
	for n in WINTERS:
		var w := Weather.new()
		w.start(n + 1, Balance.SNOW_START - 1)
		var p := Resort._bare_pack()
		for d in range(Balance.SNOW_START, 365):
			w.advance(d)
			days += int(w.today().snow > 0.0 and d < 334)
			for m: Array in Weather.MONTHS:
				if d >= m[0] and d < m[0] + m[1]:
					months[m[0]] = months.get(m[0], 0.0) + w.today().snow / WINTERS
			Resort._settle_pack(p, w.today(), smoothstep(273.0, 335.0, d))
			if d == 213:
				peak.append(Resort._pack_at(p, 500.0))
	for m: Array in Weather.MONTHS:
		check(absf(months[m[0]] / (m[3] * Balance.SNOWIER) - 1.0) < 0.2, "month from day %d gets its share: %.1f in" % [m[0], months[m[0]]])
	peak.sort()
	print("snow days Oct to Apr %.1f. depth at the peak on Dec 31: 1 winter in 50 under %d, half over %d" % [days / float(WINTERS), peak[WINTERS / 50], peak[WINTERS / 2]])
	check(peak[WINTERS / 50] > 24.0, "the peak is open by New Year in all but freak winters")
	# A run finished in winter has the same snow as one that was there all along.
	var r := opened(land, 3)
	Autopilot.run_days(r, 200)
	var fresh := r.runs[0].duplicate(true)
	fresh.merge({"id": 960, "path": RunShape.even(PackedVector2Array([Vector2(880, 60), Vector2(880, 260)]), 4.0)}, true)
	fresh.sections = Resort._sections(fresh.path, 0.0)
	r._complete({"item": fresh})
	check(fresh.depth > r.runs[0].depth and fresh.depth > 24.0, "a high run finished in December starts with the snow already there: %d in" % fresh.depth)
	var old: Dictionary = FileAccess.open("res://tests/version_7.save", FileAccess.READ).get_var()
	var s := Resort.new(land, 1)
	check(s.restore(old) and s.notice != "", "a save from the seventh release loads, and says what changed")
	print("version 7 save: ", s.notice)
	check(s.today.open and s.runs.all(func(x: Dictionary) -> bool: return x.depth >= x.needs), "with enough snow to open")
	check(s.cash == old.cash and s.day == old.day, "and nothing else touched")
	var again := Resort.new(land, 1)
	again.restore(bytes_to_var(var_to_bytes(s.save())))
	check(again.notice == "" and is_equal_approx(again.average_snow(), s.average_snow()), "only once")
	var summer := old.duplicate(true)
	summer.winter_on = false
	summer.day += 200
	s = Resort.new(land, 1)
	check(s.restore(summer) and not s.notice.contains("snows more"), "summer saves get no snow")

func test_menu_and_years(land: Object) -> void:
	var f := FileAccess.open("res://tests/version_6.save", FileAccess.READ)
	var old: Dictionary = f.get_var()
	var r := Resort.new(land, 1)
	check(r.restore(old) and r.today.open, "a save from the sixth release loads")
	check(r.seasons.size() == old.seasons.size() and r.seasons[0].profit == old.seasons[0].profit, "with its past winters")
	check(r.menu.food in [14, 17] and not r.buildings[0].has("prices"), "and one menu for the resort")
	var chalets := r.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")
	r.adjust(chalets[0], "food", 20)
	r.projects.clear()
	r.refresh()
	for b: Dictionary in chalets:
		check(r.today.items[b.id].food == r.today.items[b.id].food_sold * 20, "a price set at one chalet counts at every chalet")
	r.menu.food = 14
	var winters := r.seasons.size()
	Autopilot.run_days(r, Balance.YEAR)
	check(r.seasons.size() == winters + 1 and r.seasons[-1].reputation > 0.0 and not r.seasons[0].has("reputation"), "winters from now on record reputation")
	check(r.seasons[-1].has("lifts"), "and lifts")
	Autopilot.run_days(r, Balance.YEAR)
	check(r.seasons[-1].fell.top > r.seasons[-1].fell.base, "and snowfall")
	var summer := old.duplicate(true)
	summer.winter_on = false
	summer.season.days_open = 0
	var s := Resort.new(land, 1)
	s.restore(summer)
	check(s.seasons[-1].reputation == summer.buzz, "loading in summer still knows last winter's reputation")

func test_tokens(land: Object) -> void:
	var r := opened(land)
	check(r.tokens == Balance.START_TOKENS, "everyone starts with a few tokens")
	var p := r.projects[0]
	var price := r.rush_price(p)
	r.tokens = price - 1
	check(r.rush(p) != "" and r.projects.has(p) and r.tokens == price - 1, "too few tokens changes nothing")
	r.tokens = 200
	var cash := r.cash
	check(r.rush(p) == "" and r.tokens == 200 - price and r.cash == cash and not r.projects.has(p), "tokens finish work right away")
	check(r.find(p.item.id).size() > 0 and p.item.tiles.all(func(t: Vector2i) -> bool: return r.cleared.has(t)), "and it is really there, with its trees cleared")
	check(r.rush(p) != "" and r.tokens == 200 - price, "it can't be paid for twice")
	while r.projects:
		r.rush(r.projects[0])
	r.cash = 5_000_000
	r.upgrade(r.lifts[0])
	check(r.rush(r.projects[0]) == "" and r.lifts[0].kind == "double", "upgrades finish too")
	var kept := Resort.new(land, 1)
	kept.restore(bytes_to_var(var_to_bytes(r.save())))
	check(kept.tokens == r.tokens, "tokens are saved")
	var real := Goals.LIST.duplicate()
	Goals.LIST.assign([{"id": "test", "name": "Test", "tokens": 40, "reached": func(x: Resort) -> bool: return x.lifts.size() > 0}])
	var before := r.tokens
	r.next_day()
	r.next_day()
	check(r.tokens == before + 40, "a goal pays once")
	kept.restore(bytes_to_var(var_to_bytes(r.save())))
	kept.next_day()
	check(kept.tokens == before + 40, "even after loading")
	Goals.LIST.assign(real)

func test_growth() -> void:
	var small := big_resort(1, 6)
	var large := big_resort(20, 6)
	check(large.market_target() > small.market_target() * 10.0, "a bigger resort can draw far more people")
	check(big_resort(60, 6).market_target() > large.market_target() * 2.5, "with no ceiling")
	for i in 300:
		large.snowmakers.append({"id": 90_000 + i, "type": "snowmaker", "name": "S", "at": Vector2((i % 20) * 900.0, 560.0 + 20.0 * (i / 20)),
			"tiles": [], "target": "most", "made": 0.0, "cost": 0, "why": "", "paid": 0})
	large.next_day()
	var was := large.market
	var t := Time.get_ticks_msec()
	for i in 10:
		large.next_day()
	print("a day at a 20-lift, 120-run, 300-snowmaker resort takes %d ms to work out" % ((Time.get_ticks_msec() - t) / 10))
	check(large.market > was and large.market < large.market_target(), "word spreads day by day")
	large.market = large.market_target()
	var sum := 0
	var most := 0
	var happy := 0.0
	var net := 0
	for i in 28:
		large.ticket = large.today.fair
		large.next_day()
		sum += large.last_day.visitors
		most = maxi(most, large.last_day.visitors)
		happy += large.last_day.happy / 28.0
		net += large.last_day.net
	print("20 lifts and 120 runs: comfortable with %d, average %d, best day %d, happiness %d, profit a day %d, %s" % [SkiDay.capacity(large).total, sum / 28, most, happy, net / 28, large.size_name()])
	check(sum / 28 > 3500 and sum / 28 < SkiDay.capacity(large).total * 0.8, "a Copper-sized resort gets Copper-sized crowds")
	check(happy > 60.0, "and they enjoy it")

func test_village(land: Object) -> void:
	# A small hill: shops can be built, moved, upgraded and removed, and hardly anyone minds going without.
	var r := opened(land)
	r.tokens = 1000
	while r.projects:
		r.rush(r.projects[0])
	check(r.village_expected() < 0.1, "a new hill isn't expected to have shops")
	r.cash = 5_000_000
	var plan := r.plan_shop("coffee", 3)
	check(plan.ok and plan.closes.is_empty() and r.build(plan) == "", "a shop can be built and closes nothing")
	check(not r.plan_shop("gift", 3).ok and not r.plan_shop("gift", Balance.LOTS).ok, "but not on a taken lot or off the end")
	check(r.cash == 5_000_000 - Balance.SHOPS.coffee.cost, "for the listed price")
	for i in plan.days:
		check(r.shops.is_empty(), "work takes the days it says")
		r.next_day()
	check(r.shops.size() == 1 and r.projects.is_empty(), "then it is finished")
	r.build(r.plan_shop("gift", 5))
	r.move_shop(r.shops[0], 5)
	check(r.shop_on(5).kind == "coffee" and r.shop_on(3).kind == "gift", "shops swap places, even while one is being built")
	var kept := Resort.new(land, 1)
	check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.shop_on(5).kind == "coffee" and kept.shop_on(3).kind == "gift", "the village is saved")
	r.upgrade(r.shops[0])
	r.next_day()
	check(r.open_shops().is_empty(), "a shop is shut during an upgrade")
	kept = Resort.new(land, 1)
	kept.restore(bytes_to_var(var_to_bytes(r.save())))
	for x: Resort in [r, kept]:
		while x.projects:
			x.rush(x.projects[0])
		check(x.shops.any(func(s: Dictionary) -> bool: return s.kind == "coffee" and s.level == 1 and s.name == "Cafe"), "and better after it, also when saved halfway")
	r.remove(r.shop_on(5))
	check(r.shop_on(5).is_empty() and r.shops.size() == 1, "a shop can be removed")

	# A big resort: missing shops cost happiness, and with it reputation.
	var big := big_resort(6, 6)
	big.market = 4000.0
	big.refresh()
	var without: Dictionary = big.today
	var missed := 0.0
	for kind: String in Balance.SHOPS:
		missed += without.losses[kind]
		check(is_equal_approx(without.losses[kind], Balance.SHOPS[kind].misses * Balance.PICKY), "with no %s, a big resort loses all of its points" % kind)
	check(without.losses.rental > without.losses.gift and without.losses.help > without.losses.gift, "rentals and guest services matter most")
	check(without.income.shops + without.income.hotels == 0 and without.costs.shops + without.costs.hotels == 0, "no shops, no sales")
	for kind: String in Balance.SHOPS:
		big.shops.append({"type": "shop", "kind": kind, "level": 2, "lot": big.shops.size(), "tiles": [], "name": kind, "id": 90_000 + big.shops.size(), "paid": 0})
	big.refresh()
	var with: Dictionary = big.today
	check(with.happy > without.happy + 10.0 and big.fame_target(with.care) > big.fame_target(without.care) + 3.0, "a full village lifts happiness and reputation")
	print("village at %d skiers: happiness %d to %d, reputation heading for %d to %d, profit a day %d to %d" % [with.visitors, without.happy, with.happy, big.fame_target(without.care), big.fame_target(with.care),
		Resort.sum(without.income) - Resort.sum(without.costs), Resort.sum(with.income) - Resort.sum(with.costs)])
	var sales := 0
	for s in big.shops:
		if s.kind == "housing":
			check(not with.items[s.id].has("sales") and with.items[s.id].cost > 0, "staff housing sells nothing")
			continue
		sales += with.items[s.id].sales
		check(with.items[s.id].customers > 0 and with.items[s.id].sales == with.items[s.id].customers * big.shop_prices[s.kind], "%s sells" % s.kind)
	check(sales == with.income.shops + with.income.hotels, "each shop's sales add up to the total")
	big.set_shop_price("coffee", 12)
	check(big.today.shops.coffee.customers < with.shops.coffee.customers and big.today.losses.shop_prices > 0.0, "a high price loses customers and goodwill")
	big.set_shop_price("coffee", 6)
	big.shops[0].level = 0
	big.refresh()
	check(big.today.shops.rental.served < 0.5 and big.today.losses.rental > 1.0, "a shop that is too small only helps some")
	big.next_day()
	check(big.season.income.shops > 0 and big.season.items[big.shops[0].id].sales > 0, "sales count toward the season")

	# In summer the village is nearly empty, and nothing is sold.
	var walk := Villagers.new()
	walk.resort = big
	walk.fill()
	for i in 600:
		walk.step(0.1)
	var busy := walk.all.size()
	big.winter_on = false
	big.day = 400
	big.refresh()
	for i in 250:
		walk.step(0.1)
	print("people in the village: %d in winter, %d in summer" % [busy, walk.all.size()])
	check(busy > 50 and walk.all.size() <= 3, "the winter crowd goes home for the summer")
	var cash := big.cash
	big.next_day()
	check(big.last_day.income.get("shops", 0) == 0 and big.last_day.costs.get("shops", 0) == 0 and big.cash <= cash, "shops sell nothing and cost nothing in summer")

	# An older save gets time to build before it matters.
	var old: Dictionary = FileAccess.open("res://tests/version_9.save", FileAccess.READ).get_var()
	old.market = 4000.0
	var s := Resort.new(land, 1)
	check(s.restore(old) and s.today.open and s.notice.contains("village"), "a save from before the village loads and says what changed")
	check(s.buzz == old.buzz and s.cash == old.cash and s.today.losses.rental == 0.0, "losing nothing at first")
	while s.day < s.village_from + 200:
		s.next_day()
		if s.day < s.village_from:
			check(s.village_expected() == 0.0, "all through its first winter and summer")
	check(s.village_from % Balance.YEAR == 0 and s.village_expected() > 0.5, "and then skiers expect shops")


## The land turns white from the top down and green from the bottom up.
func test_seasons(land: Object) -> void:
	var r := opened(land)
	var spring_mix := false
	var fall_mix := false
	for d in Balance.YEAR * 3:
		r.next_day()
		var cover := r.cover_by_height()
		var t := r.day_of_year()
		if t > 35 and t < Balance.SNOW_START - 30:
			check(cover[4] == 0.0 and r.average_snow() == 0.0, "the mountain is green on %s" % r.date_text())
		if t > 215 and t < 270 and r.day < Balance.YEAR:
			check(cover[0] == 1.0, "and all white in midwinter")
		if t > Balance.SNOW_START and t < 200 or t > 290:
			for i in range(1, cover.size()):
				check(cover[i] >= cover[i - 1] - 0.01, "higher ground is never barer, on %s" % r.date_text())
		if cover[1] < 0.5 and cover[9] > 0.9:
			spring_mix = spring_mix or t > 300
			fall_mix = fall_mix or t < 220
	check(spring_mix, "in spring the valley is green while the peaks are white")
	check(fall_mix, "in fall the peaks turn white first")
	check(Resort.snow_cover(20.0, 330) < Resort.snow_cover(20.0, 200), "the same snow is patchier in spring")
	check(Resort.sun_strength(0) == 1.0 and Resort.sun_strength(Balance.YEAR - 1) == 1.0, "the sun stays strong into June")
	check(Snowfall.fits(0, false) and Snowfall.fits(1, false) and not Snowfall.fits(2, false) and not Snowfall.fits(1, true), "falling snow shows only at normal speed or paused")

## A chairlift with a run down it and a park beside it, all finished but not linked.
func hill_with_park(land: Object) -> Dictionary:
	var r := opened(land)
	r.cash = 90_000_000
	r.tokens = 100_000
	for p: Vector2i in [Vector2i(4, 3), Vector2i(2, 3), Vector2i(3, 2)]:
		r.buy_plot(p)
	var chair := Autopilot.best_lift(r, Vector2i(3, 3), "double")
	r.build(chair)
	var a: Vector2 = chair.item.bottom
	var b: Vector2 = chair.item.top
	for dx in range(-160, 161, 20):
		var plan := r.plan_park(b.lerp(a, 0.2) + Vector2(dx, 0))
		if plan.ok:
			var up := Autopilot.draw_run(r, b, plan.item.path[0], "steady")
			var down := Autopilot.draw_run(r, plan.item.path[-1], a, "gentle")
			if up.ok and down.ok:
				r.build(plan)
				while r.projects:
					r.rush(r.projects[0])
				return {"r": r, "park": r.parks()[0], "up": [b, plan.item.path[0]], "down": [plan.item.path[-1], a]}
	check(false, "there is room for a park beside a chairlift")
	return {}

func test_parks(land: Object) -> void:
	var made := hill_with_park(land)
	var r: Resort = made.r
	var park: Dictionary = made.park
	var path: PackedVector2Array = park.path
	check(land.height_at(path[0]) > land.height_at(path[-1]) and Resort.is_park(park) and park.level == 0, "a park runs downhill and starts at the first level")
	check(not r.plan_park(path[0]).ok and not r.plan_park(Vector2(1100, 1460)).ok and not r.plan_park(Vector2(-3000, 900)).ok, "not on top of another, on flat ground, or on land you don't own")
	var side := (path[-1] - path[0]).orthogonal().normalized() * 70.0
	var mid: Vector2 = park.at
	check(r.plan_run(PackedVector2Array([mid - side, mid + side])).why != "" and r.plan_lift("double", mid - side, mid + side).why != "", "no run or lift can cut across it")
	check(not r.plan_building("chalet", mid).ok, "or building stand in it")

	# It opens once trails lead to its top and away from its bottom.
	while not r.in_season() or r.day_of_year() < 220:
		r.next_day()
	check(r.today.open and not r.net.is_open(park.id) and r.parks_rating() == 0.0 and r.park_score() == 0.0, "a park nobody can get to stays shut")
	var up := Autopilot.draw_run(r, made.up[0], made.up[1], "steady")
	check(up.ok and up.joins.bottom != "" and r.build(up) == "", "a run can lead to its top: " + up.why)
	var down := Autopilot.draw_run(r, made.down[0], made.down[1], "gentle")
	check(down.ok and down.joins.top == park.name and r.build(down) == "", "and another can start at its bottom: " + down.why)
	while r.projects:
		r.rush(r.projects[0])
	for x: Dictionary in r.runs:
		x.sections.fill(80.0)
		Resort._measure(x)
	r.refresh()
	check(r.net.is_open(park.id), "then it opens: " + r.net.problems.get(park.id, ""))
	var joins := r._run_joins(park.path, park)
	check(joins.top != "" and joins.bottom != "", "and knows what it is linked to")

	# Features go in places, the big ones need more, and better ones wait for upgrades.
	check(r.plan_feature(park, "halfpipe", 0).why.contains("Upgrade"), "a new park can't have a halfpipe")
	check(r.build(r.plan_feature(park, "rail", 1)) == "", "but it can have a rail")
	check(not r.plan_feature(park, "box", 1).ok, "only one thing fits a place, even while it is being built")
	check(r.net.is_open(park.id) and Resort.park_rating(park) == 0.0, "the park stays open meanwhile")
	var kept := Resort.new(land, 1)
	check(kept.restore(bytes_to_var(var_to_bytes(r.save()))), "it can be saved during the work")
	for x: Resort in [r, kept]:
		for i in Balance.FEATURES.rail.days + 1:
			x.next_day()
		check(x.parks()[0].features.size() == 1 and x.find(x.parks()[0].features[0].id).kind == "rail", "and the rail gets finished")
	check(Resort.park_rating(park) == 5.0 / Balance.FULL_THRILL * 100.0, "which gives the park a rating")
	var last := r.next_id
	var levels := []
	for level in range(1, Balance.PARK_LEVELS.size()):
		var cash := r.cash
		check(r.upgrade(park) == "" and r.cash == cash - Balance.PARK_LEVELS[level].cost, "it can be upgraded")
		r.next_day()
		check(not r.net.is_open(park.id), "and closes for that")
		r.rush(r.projects[0])
		check(park.level == level and park.features.size() == 1, "the features are still there after it")
		levels.append(Balance.FEATURES.keys().filter(func(k: String) -> bool: return r.can_place(park, k, 0) == "").size())
	check(levels[0] > 3 and levels == [5, 7, 8, 10], "each level unlocks more: %s" % [levels])
	check(r.plan_upgrade(park).is_empty(), "until the last one")
	check(r.can_place(park, "superpipe", 1) != "" and r.can_place(park, "superpipe", 6) != "" and r.can_place(park, "superpipe", 0) == "", "a superpipe needs three free places in a line")
	for f: Array in [["superpipe", 0], ["bigair", 2], ["jump", 4], ["stairs", 7], ["table", 10], ["rainbow", 9], ["kicker", 11]]:
		check(r.build(r.plan_feature(park, f[0], f[1])) == "", "%s fits" % f[0])
		r.rush(r.projects[0])
	check(r.next_id > last and range(12).all(func(s: int) -> bool: return r.feature_on(park, s).size() > 0), "every place is taken")
	check(Resort.park_rating(park) > 95.0 and r.has_halfpipe(), "a full, mixed park rates near 100")
	var same := {"features": []}
	for i in 12:
		same.features.append({"kind": "jump"})
	check(Resort.park_rating(same) < 30.0, "twelve of the same thing don't")
	var pipe: Dictionary = r.feature_on(park, 3)
	check(pipe.kind == "superpipe" and r.move_feature(pipe, 3) != "", "it can't move onto the thing below it")
	r.remove(r.feature_on(park, 9))
	check(r.move_feature(pipe, 3) == "" and r.feature_on(park, 9) == pipe and r.feature_on(park, 0).is_empty(), "but it can slide down over its own place once that is gone")

	# What it does for the resort.
	r.refresh()
	r.next_day()
	check(r.net.is_open(park.id) and r.park_score() > 90.0, "it counts once it has been open")
	var with: Dictionary = r.today
	check(absi(with.items[park.id].cost - SkiDay.run_cost(park)) < 900 and with.items[park.id].cost > 9000 and with.items[park.id].skiers > with.visitors * 0.25, "the crew costs money and people ride it")
	var filled: Array = park.features
	park.features = []
	r.refresh()
	var without: Dictionary = r.today
	park.features = filled
	print("a park rated %d: skiers %d to %d, happiness %d to %d, costs %d a day" % [Resort.park_rating(park), without.visitors, with.visitors, without.happy, with.happy, with.costs.parks])
	check(with.visitors + with.turned_away > without.visitors + without.turned_away and with.happy > without.happy + 3.0, "it draws people and pleases them")
	r.set_enabled(park, false)
	check(r.park_score() == 0.0, "a closed park doesn't count")
	r.set_enabled(park, true)
	kept.restore(bytes_to_var(var_to_bytes(r.save())))
	check(kept.save().hash() == r.save().hash() and kept.parks()[0].features.size() == 7, "a full park is saved")

	# Snow features melt in summer and come back for nothing.
	var gone := func(x: Dictionary) -> Array: return x.features.filter(func(f: Dictionary) -> bool: return Resort.has_melted(x, f.kind))
	var bare: Dictionary = kept.parks()[0]
	check(gone.call(bare).is_empty(), "every feature stands while the park has its snow")
	while kept.in_season() or bare.depth > 0.0:
		kept.next_day()
	check(gone.call(bare).size() == 6 and gone.call(bare).all(func(f: Dictionary) -> bool: return f.kind not in ["box", "rail", "rainbow"]), "only rails and boxes are left in summer")
	while not kept.net.is_open(bare.id) and kept.day < 2000:
		check(bare.depth >= bare.needs or not gone.call(bare).is_empty(), "nothing made of snow stands before there is enough")
		kept.next_day()
	check(kept.net.is_open(bare.id) and gone.call(bare).is_empty() and bare.features.size() == 7 and Resort.park_rating(bare) == Resort.park_rating(park), "and they are all back when it opens")

	# People ride every place without ever leaving the picture.
	var riders := ParkRiders.new()
	riders.enter(r, park)
	var highest := 0.0
	for i in 1500:
		riders.step(0.05)
		for p in riders.all:
			var pose := riders.pose(p)
			highest = maxf(highest, pose.up)
			if pose.at.x < 0.0 or pose.at.x > ParkView.WIDTH:
				check(false, "riders stay in the park")
	check(riders.all.size() > 5 and highest > 25.0, "riders get big air: %d px" % highest)

	r.build(r.plan_feature(park, "kicker", 0))
	r.remove(park)
	check(r.parks().is_empty() and r.projects.is_empty() and not r.has_halfpipe(), "removing a park takes everything in it along")
	r.next_day()
	var old := Resort.new(land, 1)
	old.restore(FileAccess.open("res://tests/version_9.save", FileAccess.READ).get_var())
	check(old.parks().is_empty() and old.parks_rating() == 0.0 and old.today.losses.keys().all(func(k: String) -> bool: return not k.contains("park") or k == "parking"), "an older save has no parks and loses nothing for it")

## A bid with these amounts of everything, without building it.
class Bidder extends Contest:
	var amounts := {}
	func measure() -> Dictionary:
		return amounts

## How often a bid wins. level: how far everything is from the minimum (0) to the top (1), unless `amounts` says otherwise.
func win_rate(event: String, level: float, amounts := {}) -> float:
	var r := Resort.new(FakeTerrain.new(), 1)
	var won := 0
	const TRIES := 400
	for i in TRIES:
		var o := Bidder.new(r, event, i + 1)
		for k: String in o.spec.needs:
			o.amounts[k] = amounts.get(k, lerpf(o.spec.needs[k][0], o.spec.needs[k][1], level))
		var n := 4 + i % 3
		o.applied = n
		r.day = o.vote_day(n)
		o._vote(n)
		won += int(o.results[-1].won)
	return won / float(TRIES)

func test_events(land: Object) -> void:
	var r := opened(land)
	for k: String in Balance.EVENTS:
		var e: Contest = r.events[k]
		for n in range(1, 9):
			check(e.vote_day(n) / Balance.YEAR + 1 == n * e.spec.every and e.next_vote_on(e.vote_day(n)) == n and e.next_vote_on(e.vote_day(n) + 1) == n + 1, "%s vote %d is in year %d" % [k, n, n * e.spec.every])
		for need: String in e.spec.needs:
			check(e.spec.needs[need][0] < e.spec.needs[need][1] and Balance.MEASURES.has(need) and Contest.WORDS.has(need), "%s: %s has numbers and words" % [k, need])
		for who: Dictionary in Contest.RIVALS[k]:
			for need: String in who.best + who.worst:
				check(e.spec.needs.has(need), "%s is known for something %s look at" % [who.name, k])
	check(r.date_text(r.events.olympics.vote_day(1)) == "Mar 1" and r.date_text(r.events.olympics.deadline(1)) == "Feb 1", "the Olympic vote is on Mar 1, and bids close on Feb 1")
	check(r.events.national.held_in(5) == 5 and r.events.olympics.held_in(3) == 13, "small events are held the same winter, the Olympics a year later")
	Autopilot.run_days(r, 10)
	r.cash = 9_000_000
	check(r.events.regional.missing().size() == 5 and r.events.regional.apply() != "" and r.cash == 9_000_000, "a first hill can't apply, and pays nothing")

	# Every measure, on a big resort.
	var big := big_resort(12, 6)
	big.day = 14 * Balance.YEAR
	big.winter_on = false
	var bid: Contest = big.events.national
	var got := bid.measure()
	print("12 lifts and 72 runs: ", got)
	check(got.acres > 300 and got.black == 24 and got.drop == 900 and got.village == 0 and got.snow == 0, "acres, black runs and drop are measured")
	big.runs[2].drop_ft = 1200
	big.runs[2].enabled = false
	check(bid.measure().black == 23 and bid.measure().drop == 900, "closed runs don't count")
	big.runs[2].enabled = true
	for kind: String in Balance.SHOPS.keys().filter(func(k: String) -> bool: return k not in ["hotel", "housing"]):
		check(bid.measure().village == 0, "one missing kind of shop leaves the village at nothing")
		big.shops.append({"type": "shop", "kind": kind, "level": 1, "lot": big.shops.size(), "tiles": [], "name": kind, "id": 90_000 + big.shops.size(), "paid": 0})
	check(bid.measure().village == 2500 and bid.measure().rooms == 0, "the whole village counts, and has no hotel yet")
	big.shops.append({"type": "shop", "kind": "hotel", "level": 2, "lot": 7, "tiles": [], "name": "H", "id": 90_050, "paid": 0})
	check(bid.measure().rooms == 800 and bid.measure().village == 2500, "hotels count as rooms, not as shops")
	for run in big.runs:
		for k in range(4, run.path.size(), 9):
			big.snowmakers.append({"id": 95_000 + big.snowmakers.size(), "type": "snowmaker", "name": "S", "at": run.path[k], "tiles": [], "target": "off", "made": 0.0, "cost": 0, "why": "", "paid": 0})
	big.refresh()
	check(bid.measure().snow > 95, "and snowmakers")
	big.buzz = 70.0
	check(bid.missing().is_empty() and bid.measure().parks == 0 and big.events.xgames.missing().has("park1"), "ready for nationals, but not for the X Games")
	var park: Dictionary = big.runs[0].duplicate(true)
	park.merge({"id": 96_000, "kind": "park", "rating": "park", "level": 4, "skied": big.day, "features": []}, true)
	for f: Array in [["superpipe", 0], ["bigair", 2]]:
		park.features.append({"type": "feature", "kind": f[0], "spot": f[1], "park": park.id, "tiles": [], "name": f[0], "id": park.id + park.features.size() + 1, "paid": 0})
	big.runs.append(park)
	check(bid.measure().parks >= 60 and bid.measure().park1 == bid.measure().parks and bid.measure().park2 == 0, "a good park counts: %d" % bid.measure().parks)
	var second := park.duplicate(true)
	second.id = 97_000
	second.features.pop_back()
	big.runs.append(second)
	check(bid.measure().park1 > bid.measure().park2 and bid.measure().park2 > 0, "and so does a second one: %d" % bid.measure().park2)
	big.cash = 5_000_000
	check(bid.apply().contains("Regional") and big.cash == 5_000_000, "nationals stay locked before regionals: " + bid.can_apply())
	big.events.regional.results.append({"vote": 14, "won": true, "winner": "You", "held": 14})
	big.cash = 249_999
	check(bid.apply().contains("short"), "a bid costs money")
	big.cash = 5_000_000
	check(bid.missing().is_empty() and bid.apply() == "" and big.cash == 4_750_000, "then it can apply: %s" % [bid.missing()])
	check(bid.apply() != "" and big.cash == 4_750_000, "only once")
	var field := bid.rivals()
	check(field.size() == 4 and field.hash() == bid.rivals().hash(), "against the same four rivals each time you look")
	var kept := Resort.new(big.terrain, 77)
	check(kept.restore(bytes_to_var(var_to_bytes(big.save()))) and kept.events.national.has_applied() and kept.events.national.rivals().hash() == field.hash() and kept.events.national.mood().hash() == bid.mood().hash(), "also after loading")
	var words := bid.standing()
	check(words.word != "" and Contest.WORDS.has(words.doubt), "and hears where it stands: " + words.word)
	var seen := []
	bid.voted.connect(func(x: Dictionary) -> void: seen.append(x))
	big.day = bid.vote_day(15) - 1
	big.next_day()
	check(seen.size() == 1 and seen[0].bid and seen[0].bids.size() == 5 and seen[0].bids.reduce(func(n: int, b: Dictionary) -> int: return n + b.votes, 0) == Balance.COMMITTEE, "the committee votes on the day")
	check(seen[0].bids[0].votes > seen[0].bids[1].votes, "and the winner has the most votes")
	big.next_day()
	check(seen.size() == 1 and bid.next_vote() == 16 and not bid.has_applied(), "once, and then the next race begins")

## Hosting one event opens the next, all the way up.
func test_ladder(land: Object) -> void:
	var r := big_resort(12, 6)
	var keys := Balance.EVENTS.keys()
	r.day = 0
	for i in keys.size():
		var e: Contest = r.events[keys[i]]
		for k: String in keys.slice(i + 1):
			check(not r.events[k].is_unlocked() and r.events[k].can_apply().contains(r.events[k].before().spec.name), "%s waits for the one before" % k)
		check(e.is_unlocked() and EventsPage.aim(r.events) == keys[i], "%s is open" % keys[i])
		var n := e.next_vote()
		e.results.append({"vote": n, "won": true, "winner": "You", "held": e.held_in(n), "bid": true})
		e.host_year = e.held_in(n)
		r.day = (e.host_year - 1) * Balance.YEAR + e.spec.days[0] - 1
		r.winter_on = true
		r.refresh()
		check(not r.today.income.has("games") and e.is_host() and (i + 1 == keys.size() or not r.events[keys[i + 1]].is_unlocked()), "winning the vote isn't enough, you have to hold it")
		var usual: int = r.today.visitors
		var held := e.host_year
		e.host_year = 0
		r.day += 1
		r.refresh()
		usual = r.today.visitors
		e.host_year = held
		r.refresh()
		check(e.is_on() and r.today.income.games == e.spec.pay and r.today.visitors > usual * 1.15, "%s bring a crowd and pay" % keys[i])
		r.day = (held - 1) * Balance.YEAR + e.spec.days[1]
		var before := r.market
		for g in Goals.LIST:
			if not r.events.has(g.id):
				r.goals_done[g.id] = 0     # Only the event is counted here.
		var tokens := r.tokens
		r.next_day()
		check(r.market > before * (e.spec.fame - 0.02) and not e.is_host() and e.has_hosted(), "and leave fame behind")
		r.next_day()
		check(r.tokens == tokens + e.spec.tokens, "winning %s pays tokens once" % keys[i])
	check(EventsPage.aim(r.events) == "olympics", "the top stays open")

	# Saves from before, without any events and with only the Olympics.
	var old: Dictionary = FileAccess.open("res://tests/version_10.save", FileAccess.READ).get_var()
	var s := Resort.new(land, 1)
	check(s.restore(old) and s.notice.contains("ladder") and s.cash == old.cash and not s.events.national.is_unlocked(), "a save from before events loads and says what's new")
	var again := Resort.new(land, 2)
	again.restore(bytes_to_var(var_to_bytes(s.save())))
	check(not again.notice.contains("ladder") and again.events.regional.seed_value == s.events.regional.seed_value, "but only once")
	Autopilot.run_days(s, Balance.YEAR * 4)
	check(s.events.regional.results.size() == 4 and s.events.olympics.results.size() == 1 and not s.events.olympics.results[0].bid, "and votes go on without the player")
	old.olympics = {"seed": 42, "applied": 1, "results": [], "host_year": 0}
	s = Resort.new(land, 1)
	check(s.restore(old) and s.events.olympics.has_applied() and s.events.olympics.is_unlocked() and s.notice.contains("still stands"), "an Olympic bid already in still stands")
	s.day = s.events.olympics.vote_day(1) - 1
	s.next_day()
	check(s.events.olympics.results.size() == 1 and s.events.olympics.results[0].bid, "and gets its vote")
	old.olympics = {"seed": 42, "applied": 1, "results": [{"vote": 1, "year": 4, "bid": true, "won": true, "winner": "You", "bids": [], "praise": "", "doubt": ""}], "host_year": 5}
	old.day = 4 * Balance.YEAR + 100
	s = Resort.new(land, 1)
	check(s.restore(old) and s.events.olympics.is_host() and s.events.olympics.results[0].held == 5 and s.events.xgames.is_unlocked(), "and so does an Olympics already won")

## The first and last day of an event stand out, and every year it was held is remembered.
func test_big_days(land: Object) -> void:
	var r := opened(land)
	r.winter_on = true
	for key: String in Balance.EVENTS:
		var e: Contest = r.events[key]
		e.results.assign([{"vote": 1, "won": true, "winner": "You", "held": 3}, {"vote": 2, "won": false, "winner": "X", "held": 4}, {"vote": 3, "won": true, "winner": "You", "held": 6}])
		e.host_year = 6
		var found := {}
		for t in Balance.YEAR:
			r.day = 5 * Balance.YEAR + t
			if e.big_day():
				found[t] = e.big_day()
				check(r.event_on() == e, "%s is the event of the day" % key)
		check(found == {e.spec.days[0]: "opening", e.spec.days[1]: "final"}, "%s has two big days: %s" % [key, found])
		check(e.years_hosted() == [3, 6], "years it was held, without the vote that was lost")
		r.day = 5 * Balance.YEAR + e.spec.days[1]
		check(e.years_hosted() == [3], "but this year counts only once it is over")
		r.winter_on = false
		check(e.big_day() == "", "nothing special once the lifts are closed for summer")
		r.winter_on = true
		e.seen[1] = true
		var saved: Dictionary = r.save()
		var again := Resort.new(land, 1)
		again.restore(bytes_to_var(var_to_bytes(saved)))
		check(again.events[key].seen == [false, true] and again.events[key].years_hosted() == [3], "both are in the save")
		saved.events[key].erase("seen")
		again = Resort.new(land, 1)
		again.restore(saved)
		check(again.events[key].seen == [false, false] and again.events[key].has_hosted(), "a save from before the scenes keeps its years, and its sign")
		e.results.clear()
		e.host_year = 0
	check(r.event_on() == null, "and then nothing is on")

## Every scene can be drawn from start to end, at a few screen shapes, and has what it needs.
func test_shows() -> void:
	Look.theme()     # Loads the font.
	Sprites.load_all()
	VillageArt.load_all()
	EventDressing.load_all()
	for key: String in Balance.EVENTS:
		check(EventDressing.SIGNS.has(key) and EventDressing.signs.has(key) and EventDressing.gates.has(key) and EventEvening.SHOW_AT.has(key) and EventEvening.DARK.has(key), "%s has its sign, gate and evening" % key)
		var show_ := Show.make(key)
		var pics := show_.paint()
		for k: String in pics:
			show_.art[k] = ImageTexture.create_from_image(pics[k])
		show_.about(key, 7)
		for size: Vector2 in [Vector2(1280, 800), Vector2(2340, 1080)]:
			var stage := Stage.new()
			stage.set_anchors_preset(Control.PRESET_TOP_LEFT)
			stage.size = size
			for part in 2:
				check(show_.long[part] >= 5.0 and show_.long[part] < 14.0, "%s scene %d is short" % [key, part])
				var drawn := 0
				for i in int(show_.long[part] * 5.0):
					stage.begin()
					show_.scene(stage, part, i / 5.0)
					drawn = maxi(drawn, stage._used)
				check(drawn > 0 and drawn <= Stage.CELLS * 5, "somebody is in it, and there is room for everybody: %d" % drawn)
			stage.free()

func test_event_odds() -> void:
	for event: String in Balance.EVENTS:
		var odds := {}
		for level: float in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
			odds[level] = win_rate(event, level)
		print("%s, chance to win from only the minimum (0) to the top (1): %s" % [event, odds])
		check(odds[1.0] > 0.95, "the best possible bid for %s wins" % event)
	# What Nick's resort had on Dec 27, when they said it should be about right for nationals.
	var nick := {"acres": 350, "black": 6, "drop": 1465, "room": 5592}
	print("that resort at regionals %.2f, nationals %.2f with small shops and a hotel, %.2f with better ones" % [win_rate("regional", 0.7, nick), win_rate("national", 0.1, nick), win_rate("national", 0.4, nick)])
	check(win_rate("regional", 0.7, nick) > 0.8, "a resort that size nearly always gets regionals")
	check(win_rate("national", 0.3, nick) > 0.25 and win_rate("national", 0.3, nick) < 0.75, "and has a fair chance at nationals")
	check(win_rate("olympics", 0.0) == 0.0 and win_rate("olympics", 0.5) < 0.05, "the Olympics stay very hard")
	check(win_rate("olympics", 0.9, {"village": 5000}) < win_rate("olympics", 0.9) - 0.1, "a weak spot hurts")
	var was := {"acres": 900, "black": 50, "drop": 1700, "room": 14_000, "village": 10_000, "rooms": 3500, "parks": 95, "snow": 90, "fame": 95}
	print("a bid that always won the Olympics before: %.2f now" % win_rate("olympics", 1.0, was))
	check(win_rate("olympics", 1.0, was) < 0.75, "harder than they were")
	for event: String in Balance.EVENTS:
		var winners := {}
		var o: Contest = Resort.new(FakeTerrain.new(), 5).events[event]
		for n in range(1, 60):
			o.resort.day = o.vote_day(n)
			o._vote(n)
			winners[o.results[-1].winner] = winners.get(o.results[-1].winner, 0) + 1
			check(n == 1 or o.results[-1].winner != o.results[-2].winner, "nobody hosts twice in a row")
		check(winners.size() >= 5, "different resorts win: %s" % winners)

func test_country(land: Object) -> void:
	var r := opened(land)
	check(r.country == "", "a new resort has no country until one is picked")
	r.country = "Canada"
	var kept := Resort.new(land, 2)
	check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.country == "Canada", "the country is saved")
	for v: int in [1, 10]:
		var old: Dictionary = FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()
		var s := Resort.new(land, 1)
		check(s.restore(old) and s.country == "" and s.cash == old.cash and s.day == old.day, "a version %d save loads unharmed and is asked for its country" % v)
	var seen := {}
	for c: String in Countries.NAMES:
		check(not seen.has(c), "%s is listed once" % c)
		seen[c] = true
	var used := Countries.SOUTHERN.duplicate()
	for event: String in Contest.RIVALS:
		for who: Dictionary in Contest.RIVALS[event]:
			if who.has("country"):
				used.append(who.country)
	for c: String in used:
		check(seen.has(c), "%s is on the list" % c)
	check(not seen.has("Guatemala"), "countries without skiing are not")
	check(Countries.in_sentence("United States") == "the United States" and Countries.in_sentence("Canada") == "Canada", "names read well in a sentence")

## Every new resort has its own land. Whatever it is, the first hill has to be affordable.
func test_mountains() -> void:
	for number: int in [11, 22, 33]:
		Terrain.use(number)
		var r := opened(LandSource.new())
		r.mountain = number
		var kept := Resort.new(LandSource.new(), 2)
		check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.mountain == number, "the mountain is saved")
	Terrain.use(0)
	var old: Dictionary = FileAccess.open("res://tests/version_10.save", FileAccess.READ).get_var()
	var s := Resort.new(LandSource.new(), 1)
	s.mountain = 5
	check(s.restore(old) and s.mountain == 0, "resorts from before stay on the first mountain")

## Every page has its clip, all of it fits in 3 minutes, and it can be skipped.
func test_tutorial() -> void:
	var player := VideoStreamPlayer.new()
	var all := 0.0
	for p: Dictionary in Tutorial.PAGES:
		var long := 0.0
		if p.has("clip"):
			var found := ResourceLoader.exists(Tutorial.clip_path(p.clip))
			check(found, "the tutorial has a clip for " + p.title)
			if found:
				player.stream = load(Tutorial.clip_path(p.clip))
				long = player.get_stream_length()
				check(long > 4.0, "and it plays: " + p.title)
		check(p.text.count("*") % 2 == 0, "every highlight ends: " + p.title)
		all += Tutorial.time_for(p, long)
	player.free()
	check(all <= Tutorial.LONGEST, "the tutorial takes 3 minutes at most, now %d seconds" % all)
	print("The tutorial takes about %d seconds" % all)
	var t := Tutorial.new()
	var ended := [0]
	t.closed.connect(func() -> void: ended[0] += 1)
	t.open(true)
	check(t.visible and t.page == 0, "it opens on the first page")
	t.turn(-1)
	check(t.page == 0, "there is nothing before that")
	t.close()
	check(not t.visible and ended[0] == 1, "it can be skipped")
	t.open(true)
	for i in Tutorial.PAGES.size() - 1:
		t.turn(1)
	check(t.visible and t.page == Tutorial.PAGES.size() - 1, "every page can be reached")
	t.turn(1)
	check(not t.visible and ended[0] == 2, "and the last one starts the game")
	t.free()

## Southern countries have the same year, with dates half a year away.
func test_southern_winter(land: Object) -> void:
	var r := opened(land)
	var seen := {}
	for t in Balance.YEAR:
		seen[Resort.date_in(t, true)] = true
	check(seen.size() == Balance.YEAR and not seen.has(""), "every day has its own date")
	check(r.date_text(0) == "Jun 1" and r.date_text(Balance.SEASON_START) == "Nov 15", "the north keeps its dates")
	Autopilot.run_days(r, Balance.YEAR + 230)
	check(r.in_season() and r.seasons.size() == 1 and r.season.first_day != "", "a resort in the middle of its second winter")
	var saved := bytes_to_var(var_to_bytes(r.save())) as Dictionary
	var day := r.day
	var cash := r.cash
	var opened_on: String = r.seasons[0].first_day
	r.settle("Chile")
	check(r.day == day and r.cash == cash and r.in_season(), "moving south in midwinter leaves the resort alone")
	check(r.date_text(0) == "Dec 1" and r.date_text(Balance.SEASON_START) == "May 17" and r.date_text().begins_with("Jul"), "and midwinter is in July: %s" % r.date_text())
	for s: Dictionary in [r.season, r.last_season, r.seasons[0]]:
		for k: String in ["first_day", "final_day", "best_date"]:
			check(s[k].left(3) in ["Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov"], "past winters use the new dates too: %s" % s[k])
	check(r.seasons[0].first_day != opened_on and r.last_season.first_day == r.seasons[0].first_day, "and agree with each other")
	var kept := Resort.new(land, 2)
	kept.restore(bytes_to_var(var_to_bytes(r.save())))
	check(kept.save().hash() == r.save().hash(), "dates change once, not again on loading")
	# Picked in the release before, when Chile still had northern dates.
	saved.country = "Chile"
	saved.erase("southern_dates")
	var early := Resort.new(land, 3)
	check(early.restore(saved) and early.seasons.hash() == r.seasons.hash() and early.season.first_day == r.season.first_day, "a southern resort from the release before gets them on loading")
	Autopilot.run_days(early, Balance.YEAR)
	check(early.seasons.size() == 2 and early.seasons[1].final_day.left(3) in ["Oct", "Nov"], "and its winter ends in spring there: %s" % early.seasons[1].final_day)
	var july := range(Balance.YEAR).filter(func(t: int) -> bool: return SkiDay.is_holiday(t, true)).map(func(t: int) -> String: return Resort.date_in(t, true))
	check(july[0] == "Jul 5" and july[13] == "Jul 18" and july[14] == "Aug 17" and july.size() == 18, "southern holidays are in July and August")

func test_hotels(land: Object) -> void:
	var r := opened(land)
	r.tokens = 1000
	r.cash = 9_000_000
	check(r.build(r.plan_shop("hotel", 0)) == "" and r.hotel_rooms() == 0, "a hotel has no rooms until it is finished")
	while r.projects:
		r.rush(r.projects[0])
	check(r.hotel_rooms() == 80, "then it has 80")
	r.upgrade(r.shops[0])
	r.next_day()
	check(r.hotel_rooms() == 80 and r.open_rooms() == 0, "during an upgrade they are counted but can't be slept in")
	r.rush(r.projects[0])
	check(r.hotel_rooms() == 250 and r.shops[0].name == "Resort hotel", "and there are more after it")

	var big := big_resort(6, 6)
	big.market = 4000.0
	big.refresh()
	var without: Dictionary = big.today
	for i in 2:
		big.shops.append({"type": "shop", "kind": "hotel", "level": 1 + i, "lot": i, "tiles": [], "name": "H", "id": 90_000 + i, "paid": 0})
	big.refresh()
	var with: Dictionary = big.today
	check(with.visitors > without.visitors and with.guests == with.rooms_filled * 2, "beds bring more skiers")
	check(with.items[90_000].customers + with.items[90_001].customers <= with.rooms_filled and with.items[90_001].customers <= 800, "no hotel sells more rooms than it has")
	check(with.income.hotels > with.costs.hotels, "a busy resort's hotels earn money")
	print("hotels at %d skiers (%d without): %d of %d rooms, %d a day" % [with.visitors, without.visitors, with.rooms_filled, big.open_rooms(), with.income.hotels - with.costs.hotels])
	big.set_shop_price("hotel", 160)
	check(big.today.rooms_filled < with.rooms_filled, "dear rooms stay empty")
	big.set_shop_price("hotel", 95)
	for b in big.buildings:
		b.level = 0
	big.refresh()
	check(big.today.visitors == 40 + 6 * 150 + big.today.guests, "guests come on top of the parking limit")
	big.market = 200.0
	big.refresh()
	check(big.today.income.hotels < big.today.costs.hotels, "a huge hotel at a tiny resort loses money")

	# A save from before hotels, with a village already in it.
	var d := bytes_to_var(var_to_bytes(big.save())) as Dictionary
	d.shop_prices.erase("hotel")
	d.shop_prices.coffee = 9
	d.shops = d.shops.filter(func(s: Dictionary) -> bool: return s.kind != "hotel")
	for part: String in ["income", "costs"]:
		d.season[part].erase("hotels")
	var old := Resort.new(land, 1)
	check(old.restore(d) and old.shop_prices.hotel == 95 and old.shop_prices.coffee == 9 and old.hotel_rooms() == 0, "a save from before hotels loads with its prices")
	old.next_day()
	old.next_day()
	check(old.season.income.has("shops"), "and plays on")

## Puts every mood where it is heading, as if a long time had passed.
func settle_moods(r: Resort) -> void:
	for i in 6:
		for k: String in r.staff.crews:
			r.staff.crews[k].mood = r.staff.heading(k)
			r.staff.crews[k].fill = clampf(lerpf(Balance.FEWEST_STAY, 1.0, r.staff.crews[k].mood / Balance.LEAVE_BELOW), 0.0, 1.0)
	r.refresh()

func test_crews(land: Object) -> void:
	var r := opened(land)
	check(r.staff.total(r.staff.needed) == 0, "nobody works at a resort with nothing built")
	Autopilot.run_days(r, Balance.SEASON_START + 5)
	var small := r.staff.total(r.staff.hired)
	check(small >= 3 and small <= 10, "a first hill runs with a handful of people (%d)" % small)
	check(r.staff.crews.keys().all(func(k: String) -> bool: return r.staff.cover(k) == 1.0), "hired without being asked")

	var big := big_resort(8, 6)
	big.market = 5000.0
	big.staff.housing_from = 99_999
	for k: String in big.staff.crews:
		big.staff.crews[k].pay = Balance.CREWS[k].pay
		big.staff.rates[k] = Balance.CREWS[k].pay
	big.refresh()
	var full: Dictionary = big.today
	print("a resort with 48 runs and %d skiers: %s, %d coins a day in pay out of %d" % [full.visitors, big.staff.crews.keys().map(func(k: String) -> String: return "%s %d" % [k, big.staff.hired(k)]), full.costs.crews, Resort.sum(full.costs)])
	# A full crew at the ordinary rate costs what the resort did before there were crews.
	var before := SkiDay.standing_costs(big)
	var plain: int = Resort.sum(before) + full.costs.supplies + int(SkiDay.services_cost(full.visitors))
	for l in big.lifts:
		plain += SkiDay.lift_cost(l)
	for run in big.runs:
		plain += SkiDay.run_cost(run)
	for b in big.buildings:
		plain += Balance.building(b).daily
	check(absf(Resort.sum(full.costs) / float(plain) - 1.0) < 0.01, "fair pay adds nothing to the bill: %d, was %d" % [Resort.sum(full.costs), plain])
	var on_items: int = big.lifts.reduce(func(n: int, l: Dictionary) -> int: return n + full.items[l.id].cost, 0)
	check(absi(on_items - full.costs.lifts - full.wages.lifts) < 20, "lift cards add up to the lifts and their crew")
	check(full.costs.values().all(func(c: int) -> bool: return c >= 0), "no cost is negative")

	# Each crew matters.
	for k: String in ["lifts", "patrol", "village"]:
		big.staff.set_want(k, big.staff.needed(k) / 2)
		var short: Dictionary = big.today
		check(big.staff.shortest() == k and short.costs.crews < full.costs.crews, "half a crew costs less")
		match k:
			"lifts": check(short.wait > full.wait * 1.5 and short.losses.lines > full.losses.lines, "but lines grow, from %.1f to %.1f min" % [full.wait, short.wait])
			"patrol":
				check(big.net.open_runs.size() < 48 and big.net.open_runs.size() >= 20, "but runs are roped off, %d open" % big.net.open_runs.size())
				check(short.open and big.net.problems.values().any(func(p: String) -> bool: return p.contains("patrol")), "and say why")
			"village": check(short.losses.food > full.losses.food or short.limits.food < full.limits.food, "but fewer people get served")
		big.staff.set_auto(k, true)
	check(big.net.open_runs.size() == 48, "a full patrol opens everything again")
	big.staff.set_want("grooming", 0)
	for i in 8:
		big.next_day()
	var rough: float = big.runs[0].surface
	var kept := big_resort(8, 6)
	for i in 8:
		kept.next_day()
	check(rough < kept.runs[0].surface - 0.05, "without groomers the snow gets rough: %.2f, not %.2f" % [rough, kept.runs[0].surface])

	# Mood.
	var s := kept.staff
	s.housing_from = 99_999
	settle_moods(kept)
	check(absf(s.crews.lifts.mood - Balance.FAIR_MOOD) < 3.0, "fair pay keeps people content (%d)" % s.crews.lifts.mood)
	s.set_pay("lifts", roundi(s.rates.lifts * 1.15))
	check(s.heading("lifts") > 72.0 and s.heading("patrol") < 65.0, "better pay makes that crew happy")
	s.set_pay("lifts", roundi(s.rates.lifts * 0.75))
	check(s.heading("lifts") < Balance.STRIKE_BELOW and s.says("lifts").contains("elsewhere"), "poor pay makes it unhappy, and it says so")
	settle_moods(kept)
	check(s.hired("lifts") < s.needed("lifts") and s.cover("lifts") < 1.0, "and people leave")
	s.pay_going_rate()
	settle_moods(kept)
	check(s.cover("lifts") == 1.0, "a fair rate brings them back, so nothing is lost for good")
	s.crews.lifts.skill = 1.0
	var fresh := s.needed("lifts")
	s.crews.lifts.skill = 0.0
	check(fresh < s.needed("lifts"), "old hands get more done")
	s.crews.lifts.skill = 0.8
	s.crews.village.skill = 0.8
	s.crews.lifts.mood = 80.0
	s.crews.village.mood = 25.0
	s._new_fall()
	check(s.crews.lifts.skill > 0.7 and s.crews.village.skill < 0.2, "happy crews come back in the fall, unhappy ones don't")

func test_strikes(land: Object) -> void:
	var angry := func() -> Resort:
		var r := big_resort(8, 6)
		r.market = 5000.0
		r.staff.housing_from = 99_999
		r.staff.calm_until = 0
		r.refresh()
		r.staff.set_pay("patrol", int(r.staff.rates.patrol * 0.7))
		return r
	var r: Resort = angry.call()
	var seen := []
	r.staff.threatened.connect(func(k: String) -> void: seen.append("warned " + k))
	r.staff.walked_out.connect(func(k: String) -> void: seen.append("out " + k))
	var days := 0
	while seen.is_empty() and days < 100:
		r.next_day()
		days += 1
	check(seen == ["warned patrol"] and days > 20, "bad pay takes weeks to become a strike notice (%d days)" % days)
	check(not r.staff.on_strike("patrol") and r.staff.crews.patrol.notice == r.day + Balance.STRIKE_WARNING, "with two weeks to act")
	var kept := Resort.new(r.terrain, 9)
	check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.staff.crews.hash() == r.staff.crews.hash() and kept.staff.rates.hash() == r.staff.rates.hash(), "which survives saving")
	kept.staff.make_deal("patrol")
	for i in 40:
		kept.next_day()
	check(not kept.staff.crews.patrol.notice and not kept.staff.crews.patrol.strike and kept.staff.crews.patrol.pay > kept.staff.rates.patrol, "a deal ends it, for more than the going rate")
	var raised := Resort.new(r.terrain, 9)
	raised.restore(bytes_to_var(var_to_bytes(r.save())))
	raised.staff.set_pay("patrol", raised.staff.rates.patrol)
	raised.next_day()
	check(raised.staff.crews.patrol.notice == 0, "so does fair pay before it starts")
	# Risk it.
	var fame := r.buzz
	for i in Balance.STRIKE_WARNING:
		check(not r.staff.on_strike("patrol"), "nobody walks out early")
		r.next_day()
	check(seen == ["warned patrol", "out patrol"] and r.staff.on_strike("patrol"), "then they walk out")
	check(r.today.open and r.net.open_runs.size() <= 48 * 0.4 and r.today.wages.patrol > 0, "about a quarter of the runs stay open (%d), and temps still cost money" % r.net.open_runs.size())
	for i in Balance.STRIKE_LASTS + 1:
		r.next_day()
	check(not r.staff.on_strike("patrol") and r.net.open_runs.size() > 25 and r.buzz < fame, "it ends by itself, and costs reputation")
	check(r.staff.crews.patrol.calm > r.day, "and doesn't start again at once")
	for i in 400:
		r.next_day()
	check(not r.over, "a strike never closes the resort for good")
	r = opened(land)
	Autopilot.run_days(r, Balance.YEAR)
	r.staff.set_pay("lifts", 50)
	Autopilot.run_days(r, Balance.YEAR)
	check(r.staff.crews.lifts.strike == 0 and r.staff.crews.lifts.notice == 0, "two lift operators don't strike")

func test_housing() -> void:
	var r := big_resort(8, 6)
	r.market = 5000.0
	r.refresh()
	var s := r.staff
	check(s.beds_needed() > 60 and s.beds() == 0, "a big resort needs beds for its crews (%d)" % s.beds_needed())
	var without := s.heading("lifts")
	check(without < 50.0 and without > Balance.STRIKE_BELOW and s.says("lifts").contains("live"), "without them moods drop, but not to a strike (%d)" % without)
	r.shops.append({"type": "shop", "kind": "housing", "level": 2, "lot": 0, "tiles": [], "name": "Housing", "id": 90_000, "paid": 0})
	r.refresh()
	check(s.beds() == 650 and s.heading("lifts") > Balance.FAIR_MOOD, "with them they rise (%d)" % s.heading("lifts"))
	check(r.shop_room("housing") == 0 and r.hotel_rooms() == 0 and r.today.losses.housing == 0.0, "skiers can't stay there")

func test_winter_goals(land: Object) -> void:
	var r := opened(land)
	check(r.winter_goals.offers.is_empty(), "no goals before fall")
	Autopilot.run_days(r, Balance.FALL + 1)
	var g := r.winter_goals
	check(g.offers.size() == 3 and g.can_pick() and g.offers.map(func(o: Dictionary) -> String: return o.kind).size() == 3, "three goals each fall")
	check(g.offers[0].coins > 0 and g.offers[1].coins > g.offers[0].coins and g.offers[2].tokens > 0, "harder ones pay more")
	g.pick(1)
	g.pick(2)
	check(g.picked == 1, "you pick one, and can't swap it")
	var kept := Resort.new(land, 2)
	kept.restore(bytes_to_var(var_to_bytes(r.save())))
	check(kept.winter_goals.save().hash() == g.save().hash(), "and it is saved")
	# Every kind can be won and lost.
	for kind: String in WinterGoals.KINDS:
		for win: bool in [true, false]:
			var x := Resort.new(land, 3)
			x.restore(bytes_to_var(var_to_bytes(r.save())))
			var easy := {"early": 200, "crews": 1}
			x.winter_goals.offers[1] = {"kind": kind, "target": easy.get(kind, 1) if win else 130 if kind == "early" else 90_000_000, "coins": 77_000, "tokens": 0}
			if kind == "profit" or not win or kind in ["days", "early", "fame"]:
				Autopilot.run_days(x, Balance.LATEST_CLOSE - x.day_of_year() + 1)
				check(x.last_season.goal.won == win and x.last_season.income.has("goals") == win, "%s can be %s" % [kind, "won" if win else "lost"])
			check(x.winter_goals.text(x.winter_goals.offers[1]) != "" and x.winter_goals.progress(x.winter_goals.offers[1]) != "", "it has words")
	# The goals fit any size, year after year.
	var kinds := {}
	for size: int in [1, 4, 12]:
		var big := big_resort(size, 6)
		big.last_season = {"days_open": 160, "visitors": 160 * 400 * size, "best_day": 900 * size, "happy": 71.0, "profit": 900_000 * size, "income": {}}
		for y in 20:
			big.day = Balance.YEAR * (y + 2) + Balance.FALL
			big.winter_on = false
			big.winter_goals.new_day()
			for i in 3:
				var o: Dictionary = big.winter_goals.offers[i]
				kinds[o.kind] = kinds.get(o.kind, 0) + 1
				if y == 0:
					print("size %d, goal %d: %s, for %s" % [size, i + 1, big.winter_goals.text(o), WinterGoals.prize(o)])
				check(o.target > 0, "it asks for something")
	check(kinds.size() == WinterGoals.KINDS.size(), "every kind comes up: %s" % kinds)
	var ids := Goals.LIST.map(func(x: Dictionary) -> String: return x.id)
	for id: String in ids:
		check(ids.count(id) == 1, "%s is one achievement" % id)

func test_crews_in_old_saves(land: Object) -> void:
	for v in range(1, 11):
		var old: Dictionary = FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()
		var r := Resort.new(land, 1)
		check(r.restore(old) and r.cash == old.cash, "version %d loads" % v)
		var s := r.staff
		check(s.crews.keys().all(func(k: String) -> bool: return s.cover(k) == 1.0 and s.crews[k].pay == s.rates[k]), "with full crews at fair pay")
		check(not r.lifts or r.notice.contains("crews"), "and says so")
		var again := Resort.new(land, 2)
		again.restore(bytes_to_var(var_to_bytes(r.save())))
		check(not again.notice.contains("crews"), "once")
		s.crews.lifts.pay = 60
		while r.day < s.calm_until:
			r.next_day()
			check(s.crews.lifts.notice == 0, "no strike in the first winter")

## Calm, cold weather with nothing falling, for as long as you like.
func quiet(r: Resort) -> void:
	for d in r.weather.days:
		d.merge({"snow": 0.0, "rain": 0.0, "wind": 8, "temp": 20}, true)

## Black runs with this much loose snow on them, and a full patrol crew.
func after_storm(inches: float, lifts := 4) -> Resort:
	var r := big_resort(lifts, 6)
	r.staff.housing_from = 99_999
	quiet(r)
	r.avalanches.gentle_until = 0
	for run in r.runs:
		r.avalanches.loose[run.id] = inches
	r.weather.days[1].snow = 6.0
	r.next_day()
	quiet(r)
	return r

func test_avalanche_danger() -> void:
	var r := big_resort(1, 6)
	var a := r.avalanches
	var black: Dictionary = r.runs[2]
	quiet(r)
	var next := func(w: Dictionary, was: float, before := 0.0) -> float:
		var today := r.weather.today().duplicate()
		today.merge(w, true)
		return a._after(black, before, today, was).loose
	check(next.call({}, 20.0) == 0.0, "calm, cold days add nothing")
	check(next.call({"snow": 10.0}, 20.0) > 10.0, "a storm does, and more up high")
	check(next.call({"snow": 10.0, "wind": 40}, 20.0) > next.call({"snow": 10.0}, 20.0) * 1.4, "wind makes it worse")
	check(next.call({"temp": 45}, 25.0) > 10.0 and next.call({"temp": 45}, 44.0) == 0.0, "so does a sudden warm-up, but not a warm spell")
	check(next.call({}, 20.0, 30.0) < 20.0, "it settles by itself")
	for run in r.runs:
		a.loose[run.id] = 40.0
	check(r.runs.all(func(x: Dictionary) -> bool: return a.is_risky(x) == (x.rating == "black")), "only black runs can slide")
	var steep := black.duplicate()
	steep.steepest = 0.6
	check(a.danger(steep) > a.danger(black), "the steeper the worse")
	a.gentle_until = 0
	var hard := a.chance(black)
	a.gentle_until = 9999
	check(hard > 0.0 and is_equal_approx(a.chance(black), hard * Balance.SLIDE_GENTLE), "and the first winter is gentler")
	# A year of real weather, with a mountain as high as the real one.
	var storms := []
	for seed_value in 6:
		var x := big_resort(2, 6)
		x.weather.start(seed_value + 1, x.day)
		for run in x.runs:
			x.avalanches._spots[run.id] = {"from": 20, "height": 330.0}
		for i in Balance.YEAR * 2:
			x.next_day()
		storms.append(x.seasons[1].get("avalanches", {"storms": 0}).storms)
	print("storm mornings in a winter, on six winters: %s" % [storms])
	check(storms.max() <= 20 and storms.min() >= 1, "a few times a winter, not every day")

func test_patrol() -> void:
	var r := after_storm(70.0)
	var a := r.avalanches
	check(a.plans.size() == 8 and a.careful() == false, "all eight black runs need a decision")
	var can := a.capacity()
	check(can >= 1 and can < 8 and a.count("clear") == can and a.count("closed") == 8 - can, "patrol clears what it can (%d) and closes the rest" % can)
	check(r.net.open_runs.size() == 24 - 8 + can and r.net.problems.values().any(func(p: String) -> bool: return p.contains("avalanche")), "closed ones say why")
	check(a.total_chance() == 0.0 and a.due.is_empty(), "nothing can happen if you follow its advice")
	check(r.net.is_early(0.1) and not r.net.is_early(0.5), "cleared runs open during the morning")
	for run: Dictionary in a.at_risk():
		check(not r.net.is_open_at(run.id, 0.1) and r.net.is_open_at(run.id, 0.5) == (a.plans[run.id] == "clear"), "and not before")
	check(r.net.is_open_at(r.runs[0].id, 0.1), "the others open on time")
	var held: Array = a.at_risk().filter(func(x: Dictionary) -> bool: return a.plans[x.id] == "closed")
	check(a.set_plan(held[0].id, "clear") != "" and a.plans[held[0].id] == "closed", "patrol can't do more than it can")
	var safe: Dictionary = r.today
	check(safe.costs.avalanches == can * Balance.CLEAR_COST, "explosives cost a little")
	for run in held:
		a.set_plan(run.id, "open")
	check(r.today.visitors > safe.visitors and r.today.happy > safe.happy, "opening them anyway brings more and happier skiers: %d and %d, not %d and %d" % [r.today.visitors, r.today.happy, safe.visitors, safe.happy])
	check(a.total_chance() > 0.1, "at a real risk (%d%%)" % (a.total_chance() * 100))
	for run in held:
		a.set_plan(run.id, "closed")
	# The next morning needs no new decision.
	var asked := [0]
	a.storm.connect(func() -> void: asked[0] += 1)
	for run in r.runs:
		if a.plans.has(run.id):
			a.loose[run.id] = 70.0
	r.next_day()
	check(asked[0] == 0 and a.count("clear") > 0 and held.any(func(x: Dictionary) -> bool: return a.is_late(x.id)), "the closed ones get their turn the day after")
	check(a.plans.size() == 8 - can, "and the cleared ones are done with")
	for i in 6:
		quiet(r)
		r.next_day()
	check(a.plans.is_empty() and r.net.open_runs.size() == 24, "in the end everything is open again")
	# More people, equipment and events.
	var was := a.capacity()
	r.staff.set_want("patrol", r.staff.needed("patrol") + 2 * int(Balance.PATROL_PER_RUN))
	check(a.capacity() == was + 2, "a bigger crew clears more")
	r.cash = 100_000_000
	for k: String in Balance.GEAR:
		for step: Dictionary in Balance.GEAR[k].steps:
			var cash := r.cash
			var could := a.capacity()
			check(a.buy(k) == "" and r.cash == cash - step.cost and a.buy(k) != "", "%s can be bought one step at a time" % k)
			check(a.capacity() == could and a.rush(a.gear_job(k)) == "" and a.capacity() > could, "and helps once it is ready")
			r.tokens = 50
		check(a.next_step(k).is_empty(), "until you have it all")
	check(a.opens_at() < Balance.CLEARED_BY[0], "blasters are quicker too")
	r.weather.days[1].snow = 20.0
	check(a.risky_tomorrow().size() == 8, "a forecaster sees it coming")
	check(a.loose.values().all(func(x: float) -> bool: return x < 20.0), "without changing anything")
	r.staff.crews.patrol.strike = r.day + 5
	check(a.capacity() < was + 2 + 7, "a strike holds patrol back")

func test_avalanches() -> void:
	# Open everything after huge storms, until every kind of thing has happened.
	var slides := 0
	var hurt := 0
	var lifts := 0
	var mornings := 0
	for n in 60:
		var r := after_storm(70.0)
		var a := r.avalanches
		a._seed = n
		for id: int in a.plans.keys():
			a.plans[id] = "open"
		r.refresh()
		a.settle()
		mornings += 1
		if a.due.is_empty():
			continue
		slides += 1
		var again: Dictionary = a.due.duplicate()
		a.settle()
		check(a.due == again, "the same choice always ends the same way")
		var kept := Resort.new(r.terrain, 1)
		check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.avalanches.due == again and kept.avalanches.save().hash() == a.save().hash(), "also after saving and loading")
		var seen := []
		a.slid.connect(func(w: Dictionary) -> void: seen.append(w))
		var before := [r.cash, r.buzz, r.today.visitors]
		var what := a.let_go()
		check(seen == [what] and a.due.is_empty(), "you hear about it once")
		var run := r.find(what.run)
		check(what.from < what.to and what.to < run.path.size() and what.days >= 3 and what.days <= 10, "it buries part of the run for days")
		check(not r.net.is_open(run.id) and r.net.problems[run.id].contains("Buried"), "which closes it")
		check(r.cash == before[0] - what.cost and r.buzz < before[1] and r.buzz > before[1] - 6.0 and r.today.visitors < before[2], "it costs coins, reputation and skiers, within reason")
		check(what.caught >= what.hurt and what.hurt <= 3 and what.caught <= 5, "a few people at most are caught")
		hurt += what.hurt
		if what.lift >= 0:
			lifts += 1
			check(not r.net.is_open(what.lift) and r.net.problems[what.lift].contains("repair"), "a damaged lift stands still")
			r.tokens = 50
			check(a.rush(a.job_on(what.lift)) == "" and r.net.problems.get(what.lift, "").contains("repair") == false, "Snowflakes repair it at once")
			check(r.tokens < 50 and a.job_on(run.id).size() > 0, "but only that")
		for i in 12:
			quiet(r)
			r.next_day()
		check(a.jobs.is_empty() and r.net.is_open(run.id), "and in the end everything is back to normal")
		check(r.season.avalanches.slides == 1 and a.clean < 10, "the report counts it")
	print("%d avalanches on %d mornings with everything open after a huge storm, %d people hurt, %d lifts hit" % [slides, mornings, hurt, lifts])
	check(slides > 15 and slides < 60 and hurt > 0 and lifts > 0, "all of it can happen, but none of it is certain")
	# Tearing down what is buried.
	var r := after_storm(70.0)
	r.avalanches.due = {"run": r.runs[2].id, "part": 0.5}
	r.avalanches.plans[r.runs[2].id] = "open"
	r.refresh()
	r.next_day()
	check(r.avalanches.jobs.size() > 0, "one that is due still comes when the day is cut short")
	r.remove(r.find(r.avalanches.jobs[0].id))
	for i in 12:
		r.next_day()
	check(r.avalanches.jobs.filter(func(j: Dictionary) -> bool: return j.kind == "dig").is_empty(), "a run that is gone needs no digging")

func test_avalanche_days(land: Object) -> void:
	# Skipping ahead, and letting patrol decide, never ask and never risk anything.
	for how: String in ["skip", "safe", "event"]:
		var r := big_resort(4, 6)
		var asked := [0]
		r.avalanches.storm.connect(func() -> void: asked[0] += 1)
		r.avalanches.cautious = how == "skip"
		if how == "safe":
			r.avalanches.orders = "safe"
		var e: Contest = r.events.regional
		if how == "event":
			e.results.assign([{"vote": 1, "won": true, "winner": "You", "held": 1}])
			e.host_year = 1
			r.day = e.spec.days[0] - 1
		var can := r.avalanches.capacity()
		for run in r.runs:
			r.avalanches.loose[run.id] = 70.0
		r.weather.days[1].snow = 9.0
		r.next_day()
		var a := r.avalanches
		check(a.plans.size() == 8 and a.careful() and asked[0] == 0 and a.count("open") == 0, "%s: patrol decides by itself" % how)
		if how == "event":
			check(e.big_day() == "opening" and a.capacity() == can * 2, "with help from the organizers")
			r.weather.days[1].snow = 30.0
			r.next_day()
			check(asked[0] == 1, "in the days between you decide again")
			for id: int in a.plans.keys():
				a.plans[id] = "open"
			r.next_day()
			check(e.big_day() == "final" and a.count("open") == 0 and a.due.is_empty(), "but nothing is left to chance on the last day")
	# Summer.
	var r := after_storm(70.0)
	r.avalanches.plans.clear()
	r._end_season()
	r.next_day()
	check(r.avalanches.plans.is_empty(), "nobody has to decide anything in summer")
	# A tiny hill with one black run can still open.
	r = opened(land)
	Autopilot.run_days(r, Balance.YEAR * 2)
	check(not r.over and r.last_season.days_open > 100, "a first hill gets through its winters")

func test_avalanches_in_old_saves(land: Object) -> void:
	for v in range(1, 11):
		var old: Dictionary = FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()
		var r := Resort.new(land, 1)
		check(r.restore(old) and r.cash == old.cash, "version %d loads" % v)
		check(not r.lifts or r.notice.contains("avalanches"), "and explains avalanches")
		var a := r.avalanches
		check(a.plans.is_empty() and a.jobs.is_empty() and a.is_gentle() and a.gentle_until % Balance.YEAR == 0, "with safe snow and a gentle first winter")
		check(a.gentle_until - r.day >= 120, "that isn't nearly over")
		var again := Resort.new(land, 2)
		again.restore(bytes_to_var(var_to_bytes(r.save())))
		check(not again.notice.contains("avalanches"), "once")
	# Nick's kind of resort: black runs, crews, halfway through a winter.
	var big := big_resort(4, 6)
	var d: Dictionary = bytes_to_var(var_to_bytes(big.save()))
	d.erase("avalanches")
	var r := Resort.new(big.terrain, 3)
	check(r.restore(d) and r.net.open_runs.size() == big.net.open_runs.size() and r.today.visitors == big.today.visitors, "a resort with black runs opens just as it was")
	for i in Balance.YEAR:
		r.next_day()
	check(not r.over and r.season.days_open + r.last_season.days_open > 100, "and plays on")

func test_lift_wear() -> void:
	var r := big_resort(3, 6)
	var care := r.lift_care
	quiet(r)
	var l: Dictionary = r.lifts[0]
	check(r.lifts.all(func(x: Dictionary) -> bool: return care.condition(x) == 100.0 and care.risk(x) == 0.0 and not care.wants_service(x)), "new lifts are sound")
	r.next_day()
	check(care.condition(l) < 100.0 and care.condition(l) > 99.0, "a day of running wears them a little")
	var calm := care.wear(l, 0.5)
	check(care.wear(l, 1.0) > calm, "busy lifts wear faster")
	l.speed = "fast"
	check(care.wear(l, 0.5) > calm, "so do fast ones")
	l.speed = "normal"
	care.of(l).built -= Balance.YEAR * 10
	check(care.wear(l, 0.5) > calm and care.service_price(l) > care.service_price(r.lifts[1]), "old ones wear faster and cost more to repair")
	check(LiftCare.risk_at(Balance.LIFT_SOUND) == 0.0 and LiftCare.risk_at(20.0) > LiftCare.risk_at(50.0), "the worse the condition the likelier a breakdown")
	r.set_enabled(r.lifts[2], false)
	var idle := care.condition(r.lifts[2])
	r.next_day()
	check(care.condition(r.lifts[2]) == idle, "a closed lift doesn't wear")
	r.set_enabled(r.lifts[2], true)
	# A service.
	care.of(r.lifts[1]).condition = 50.0
	care.of(l).condition = 30.0
	check(care.waiting() == [l, r.lifts[1]], "the worst comes first")
	var dear := care.service_price(l)
	var cash := r.cash
	check(care.service(l) == "" and r.cash == cash - dear and r.season.costs.repairs == dear, "it costs coins")
	check(care.service(l) != "" and not r.net.is_open(l.id) and r.net.problems[l.id].contains("repaired"), "and closes the lift for a moment in winter")
	r.next_day()
	r.next_day()
	check(r.net.is_open(l.id) and care.condition(l) > 95.0 and care.repairs(l) == 1, "then it is nearly new")
	r._end_season()
	check(care.service_price(l) < dear, "it is cheaper in summer")
	r.cash = 100
	check(care.service(r.lifts[1]).contains("short") and care.service_all() == 0, "not without coins")
	# Money spent after winter counts for the next one.
	r.cash = 90_000_000
	var before: int = r.season.costs.repairs
	check(care.service_all() >= 1 and r.season.costs.repairs == before and r.ahead.costs.repairs > 0, "a service in spring belongs to next winter")
	var owed: int = r.ahead.costs.repairs
	while r.day_of_year() != 0:
		r.next_day()
	check(r.season.costs.repairs == owed and r.ahead.costs.is_empty(), "and shows up in its books")
	# Standing orders.
	care.every_summer = true
	for x in r.lifts:
		care.of(x).condition = 40.0
	Autopilot.run_days(r, Balance.YEAR)
	check(r.lifts.all(func(x: Dictionary) -> bool: return care.job_on(x.id).get("kind", "") == "service"), "every June 1 they go in by themselves")

func test_breakdowns() -> void:
	var r := big_resort(4, 6)
	var care := r.lift_care
	quiet(r)
	var l: Dictionary = r.lifts[1]
	var heard := []
	care.broke.connect(func(w: Dictionary) -> void: heard.append(w))
	for x in r.lifts:
		care.of(x).condition = 0.0
	var tries := 0
	while care.due.is_empty() and tries < 200:
		quiet(r)
		r.next_day()
		tries += 1
	check(care.due.size() == 2, "worn out lifts do break down (after %d days)" % tries)
	var kept := Resort.new(r.terrain, 1)
	check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.lift_care.due == care.due and kept.lift_care.save().hash() == care.save().hash(), "and that is saved")
	l = r.find(care.due.lift)
	var was := [r.cash, r.buzz, r.today.limits.lifts]
	var what := care.break_down()
	check(heard == [what] and care.due.is_empty() and what.stuck > 0, "you hear about it once")
	check(not r.net.is_open(l.id) and r.net.problems[l.id].contains("Broken down") and care.is_broken(l.id), "it stands still")
	check(r.cash == was[0] - what.cost and r.buzz < was[1] and r.buzz > was[1] - 1.0 and r.today.limits.lifts < was[2], "it costs coins and a little reputation, and leaves less room for skiers")
	check(r.season.breakdowns == 1 and r.season.costs.repairs == what.cost, "the report counts it")
	var said := r.complaints.about_breakdown(l)
	r.season.breakdowns += 1
	check(said != "" and r.complaints.about_breakdown(l) != said, "people say something else about the next one")
	r.season.breakdowns -= 1
	var job := care.job_on(l.id)
	job.days_left = 5
	check(care.rush_parts(job) == "" and job.days_left == 3 and care.rush_parts(job) != "", "flying in parts halves the work, once")
	r.tokens = 0
	check(care.rush(job) != "" and care.is_broken(l.id), "Snowflakes only work if you have them")
	r.tokens = 5
	check(care.rush(job) == "" and r.tokens == 4 and r.net.is_open(l.id), "and finish repairs at once")
	check(care.condition(l) == Balance.PATCHED and care.risk(l) > 0.0 and care.wants_service(l) and care.repairs(l) == 0, "but the lift still needs a real repair")
	care.jobs.append({"id": l.id, "kind": "broken", "days_left": 1, "rush": 0})
	var left := r.cash
	check(not care.wants_service(l) and care.can_add_service(l) and care.add_service(l) == "" and r.cash < left and care.job_on(l.id).days_left == 1 + Balance.SERVICE_DAYS, "which can be added while it is being fixed")
	check(care.add_service(l) != "" and care.holds(l).contains("fully repaired"), "once")
	care._finish(care.job_on(l.id))
	check(care.condition(l) == 96.0 and care.repairs(l) == 1, "and counts as one")
	r.day = care.rest_until - 2
	r.next_day()
	check(care.due.is_empty(), "there are a few quiet days before the next one")
	# Looked after or not, over the years.
	var counts := {}
	for good: bool in [true, false]:
		var b := big_resort(4, 3)
		b.lift_care.every_summer = good
		Autopilot.run_days(b, Balance.YEAR * 4)
		counts[good] = b.seasons.reduce(func(n: int, s: Dictionary) -> int: return n + int(s.get("breakdowns", 0)), 0)
		if good:
			check(b.lifts.all(func(x: Dictionary) -> bool: return b.lift_care.condition(x) > 45.0), "looked after, they stay in shape")
	print("breakdowns of 4 lifts in 4 winters: %d with a service each summer, %d without" % [counts[true], counts[false]])
	check(counts[true] <= 2 and counts[false] >= 6, "a service is what keeps them running")
	# One that is torn down, and event days.
	r = big_resort(2, 6)
	r.lift_care.jobs.append({"id": r.lifts[0].id, "kind": "broken", "days_left": 3, "rush": 100})
	r.remove(r.lifts[0])
	r.next_day()
	check(r.lift_care.jobs.is_empty() and r.lift_care.state.size() == 1, "a lift that is gone needs no repairs")
	var e: Contest = r.events.regional
	e.results.assign([{"vote": 1, "won": true, "winner": "You", "held": 1}])
	e.host_year = 1
	for seed_value in 40:
		r.day = e.spec.days[0]
		r.lift_care._seed = seed_value
		r.lift_care.of(r.lifts[0]).condition = 0.0
		r.lift_care.start_day()
		check(e.big_day() == "opening" and r.lift_care.due.is_empty(), "nothing breaks on the big day of an event")

func test_rebuilding() -> void:
	var r := big_resort(2, 6)
	r.cash = 90_000_000
	var l: Dictionary = r.lifts[0]
	l.kind = "six"
	check(r.plan_upgrade(l).is_empty(), "nothing is better than a new fast six")
	r.lift_care.of(l).built = r.day - Balance.YEAR * 12
	r.lift_care.of(l).condition = 20.0
	var up := r.plan_upgrade(l)
	check(up.ok and up.to == "six" and up.cost < LiftCare.list_price(l), "an old one can be rebuilt for less than a new one")
	var named: String = l.name
	check(r.upgrade(l) == "", "it starts")
	check(not r.lift_care.wants_service(l), "nobody services a lift that is being rebuilt")
	for i in up.days + 1:
		r.next_day()
	check(l.kind == "six" and l.name == named and r.lift_care.age(l) < 0.1 and r.lift_care.condition(l) > 99.0, "and is like new")
	var q: Dictionary = r.lifts[1]
	r.lift_care.of(q).condition = 20.0
	r.upgrade(q)
	r.rush(r.projects[0]) if r.rush_price(r.projects[0]) <= r.tokens else r._complete(r.projects[0])
	check(q.kind == "six" and r.lift_care.condition(q) == 100.0, "an upgrade is a new lift too")

## Every repair brings a lift back a little less, until it is upgraded or rebuilt.
func test_repeated_repairs() -> void:
	var r := big_resort(2, 6)
	r.cash = 90_000_000
	var care := r.lift_care
	var l: Dictionary = r.lifts[0]
	l.kind = "six"
	var got := []
	for i in 8:
		care.of(l).condition = 20.0
		check(care.service(l) == "", "it can be repaired again")
		care._finish(care.job_on(l.id))
		got.append(care.condition(l))
		check(r.plan_upgrade(l).is_empty() == (i < 2), "after three repairs it can be rebuilt")
	check(got == [96.0, 92.0, 85.0, 77.0, 68.0, 58.0, 50.0, 50.0], "96, 92, 85 and so on down")
	care.of(l).condition = 45.0
	check(not care.wants_service(l) and care.worn_out() == [l], "in the end another one doesn't help")
	var kept := Resort.new(r.terrain, 1)
	check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.lift_care.repairs(kept.lifts[0]) == 8, "the count is saved")
	var old := r.save()
	for id: int in old.lift_care.state:
		old.lift_care.state[id].erase("repairs")
	check(kept.restore(old) and kept.lift_care.repairs(kept.lifts[0]) == 0 and kept.lift_care.condition(kept.lifts[0]) == 45.0, "a save from before the count starts at none")
	check(r.upgrade(l) == "", "rebuilding starts")
	r._complete(r.projects[0])
	check(care.condition(l) == 100.0 and care.repairs(l) == 0 and care.best(l) == 96.0, "and starts it all again")

func test_dry_winters(land: Object) -> void:
	var said := {"drought": {}, "dry": {}, "normal": {}, "big": {}}
	var kinds := {}
	var years := 0
	for seed_value in 60:
		var w := Weather.new()
		w.start(seed_value + 1, 0)
		var had := false
		for y in range(1, 21):
			w.roll_winter()
			w.look_ahead(y, had)
			check(not (w.winter == "drought" and (had or y < Balance.VERY_DRY_FROM)), "never two in a row, and never at the start")
			had = w.winter == "drought"
			years += 1
			kinds[w.winter] = kinds.get(w.winter, 0) + 1
			said[w.winter][w.outlook] = said[w.winter].get(w.outlook, 0) + 1
	print("winters of %d: %s, outlooks: %s" % [years, kinds, said])
	check(kinds.drought > years * 0.07 and kinds.drought < years * 0.17, "about one winter in nine is very dry")
	check(said.drought.get("dry", 0) > kinds.drought * 0.9, "and you nearly always see it coming")
	check(said.dry.get("dry", 0) > said.dry.get("snowy", 0) * 3 and said.big.get("snowy", 0) > said.big.get("dry", 0) * 3 and said.normal.size() == 3, "other outlooks are often right, never certain")
	var results := {}
	for kind: String in ["normal", "drought"]:
		var r := opened(land)
		Autopilot.run_days(r, Balance.OUTLOOK_DAY + 1)
		check(r.weather.outlook != "", "the outlook is out in fall")
		r.weather.power = 0.56 if kind == "drought" else 1.0
		r.weather.winter = kind
		while r.seasons.is_empty():
			Autopilot.run_days(r, 1)
		check(r.weather.outlook == "" and r.last_season.winter == kind and not r.over, "it is gone after winter")
		results[kind] = r.last_season
	print("a first hill in a normal and a very dry winter: %d and %d days open, %d and %d profit" % [results.normal.days_open, results.drought.days_open, results.normal.profit, results.drought.profit])
	check(results.drought.profit < results.normal.profit * 0.85 and results.drought.days_open > 30, "a very dry winter hurts but can be survived")

func test_season_passes(land: Object) -> void:
	var r := opened(land, 2)
	check(not r.passes.can_start() and r.passes.start(200) != "", "no passes before the first winter")
	while r.seasons.is_empty():
		Autopilot.run_days(r, 1)
	var p := r.passes
	var fair := p.fair_price()
	check(p.can_start() and p.next_winter() == 2 and fair > 150 and fair < 500, "they go on sale in spring, at about %d" % fair)
	check(p.expected(fair) > p.expected(roundi(fair * 1.15)) and p.expected(roundi(fair * 0.8)) > p.expected(fair) and p.expected(fair * 2) == 0, "cheaper ones sell better")
	var books := Resort.profit(r.season)
	check(p.start(fair) == "" and p.start(fair) != "" and p.on_sale(), "the price is set once")
	var cash := r.cash
	r.next_day()
	r.next_day()
	check(p.plan.sold > 0 and r.cash > cash and Resort.profit(r.season) <= books and r.ahead.income.passes == p.plan.money, "the money comes in at once, and belongs to next winter")
	while r.day_of_year() != 5:
		r.next_day()
	check(r.season.income.passes == p.plan.money and r.last_season.income.get("passes", 0) == 0, "in its books too")
	p.set_on(false)
	var n: int = p.plan.sold
	r.next_day()
	check(p.plan.sold == n, "you can stop")
	p.set_on(true)
	r.next_day()
	check(p.plan.sold > n, "and carry on")
	var kept := Resort.new(land, 9)
	check(kept.restore(bytes_to_var(var_to_bytes(r.save()))) and kept.passes.save().hash() == p.save().hash(), "it is saved")
	while not r.today.get("open", false) or not r.in_season():
		r.next_day()
	check(p.is_valid() and not p.on_sale() and p.share() > 0.1 and p.share() <= Balance.PASS_MOST, "in winter some skiers have one (%d%%)" % (p.share() * 100))
	check(r.today.holders > 0 and r.today.income.tickets == (r.today.visitors - r.today.holders) * r.ticket, "and they don't pay at the window")
	Autopilot.run_days(r, 200)
	var done: Dictionary = p.past[0]
	print("passes: %d sold for %d, paid %d, day tickets would have been %d" % [done.sold, done.price, done.money, done.worth])
	check(p.past.size() == 1 and done.refund == 0 and r.seasons[1].income.passes == done.money, "the report has them")
	check(done.worth > done.money * 0.8 and done.worth < done.money * 1.5, "a fair pass is worth about what it replaces")
	# Next spring by itself.
	p.every_spring = true
	while not p.can_start() and not p.on_sale():
		r.next_day()
	r.next_day()
	check(p.on_sale() and p.plan.year == r.year() + int(r.is_winter_over()) and p.plan.price > 100, "you can have them sold every spring")

func test_pass_refunds(land: Object) -> void:
	# The same dry winter with and without passes, and a resort that hardly opens.
	var profits := {}
	for sell: bool in [false, true]:
		var r := opened(land, 2)
		while r.seasons.size() < 2:
			if sell and r.passes.can_start():
				r.passes.start(r.passes.fair_price())
			if r.seasons.size() == 1:
				r.weather.power = 0.56
			Autopilot.run_days(r, 1)
		profits[sell] = r.last_season.profit
	print("second winter very dry: profit %d without passes, %d with" % [profits[false], profits[true]])
	check(profits[true] > profits[false] * 1.05, "passes soften a dry winter")
	var r := opened(land, 2)
	while r.seasons.is_empty():
		Autopilot.run_days(r, 1)
	r.passes.start(r.passes.fair_price())
	while not r.in_season():
		r.next_day()
	for l in r.lifts:
		r.set_enabled(l, false)
	var cash := 0
	while r.seasons.size() < 2:
		cash = r.cash
		r.next_day()
	check(r.passes.past[0].refund > r.passes.past[0].money * 0.9 and r.cash < cash and r.last_season.costs.refunds == r.passes.past[0].refund, "selling passes and staying shut earns nothing")

func test_lift_care_in_old_saves(land: Object) -> void:
	for v in range(1, 11):
		var old: Dictionary = FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()
		var r := Resort.new(land, 1)
		check(r.restore(old) and r.cash == old.cash, "version %d loads" % v)
		check(r.lifts.all(func(l: Dictionary) -> bool: return r.lift_care.condition(l) == 100.0), "with lifts in good shape")
		check(not r.lifts or r.notice.contains("Lifts wear out"), "and says so")
		check(r.weather.very_dry_from > r.year() and r.weather.winter != "drought", "the next winter isn't a very dry one")
		var again := Resort.new(land, 2)
		again.restore(bytes_to_var(var_to_bytes(r.save())))
		check(not again.notice.contains("Lifts wear out") and again.weather.very_dry_from == r.weather.very_dry_from, "once")
		Autopilot.run_days(r, Balance.YEAR)
		check(not r.over, "and a year goes by")

## The made-up mountain with a flat valley floor, so the lodges at the lifts stand low.
class ValleyTerrain extends FakeTerrain:
	func height_at(p: Vector2) -> float:
		return maxf(0.0, super(p) - 165.0) * 2.2

func valley_resort() -> Resort:
	var r := big_resort(8, 6)
	r.terrain = ValleyTerrain.new()
	r.next_id = 5000
	r._by_runs = {}
	r.refresh()
	return r

## A big resort needs somewhere warm up on the mountain. By the road doesn't count.
func test_warming_huts(land: Object) -> void:
	var small := opened(land)
	Autopilot.run_days(small, 230)
	check(small.acres() < Balance.COLD_EXPECTED[0] and small.today.losses.cold == 0.0, "nobody gets cold at a first hill")

	var r := valley_resort()
	r.cash = 10_000_000
	r.weather.days[0].temp = 20
	r.refresh()
	var without: Dictionary = r.today
	print("%d acres without huts at 20 F: %.1f points lost" % [r.acres(), without.losses.cold])
	check(r.acres() > Balance.COLD_EXPECTED[1] and r.warm_acres() == 0, "the lodges by the lifts are too low to count")
	check(without.losses.cold > 5.0 and without.losses.cold < 10.0, "so on a usual winter day skiers are cold")
	r.weather.days[0].temp = 0
	r.refresh()
	check(is_equal_approx(r.today.losses.cold, Balance.COLD), "more so on a bitter one")
	r.weather.days[0].temp = 50
	r.refresh()
	check(r.today.losses.cold == 0.0, "and not in spring")
	r.weather.days[0].temp = 20

	var run: Dictionary = r.runs[0]
	check(not r.plan_building("hut", run.path[-1] + Vector2(0, 20)).ok, "a hut can't go by the road")
	var spot := Vector2.ZERO
	for x in r.runs:
		for t in range(2, 40):
			var at: Vector2 = x.path[t] - Vector2(20, 0)
			for near: Vector2 in [Vector2.ZERO, Vector2(16, 16), Vector2(-16, -16)]:
				r.plots[Land.at_world(at + near)] = 1
			if spot == Vector2.ZERO and r.plan_building("hut", at).ok:
				spot = at
	check(spot != Vector2.ZERO, "but beside a run higher up it can")
	var far := spot - Vector2(300, 0)
	r.plots[Land.at_world(far)] = 1
	check(r.plan_building("hut", far).why.contains("run"), "and not far from every run: " + r.plan_building("hut", far).why)
	r.tokens = 1000
	r.build(r.plan_building("hut", spot))
	check(r.warm_acres() == 0, "it helps once it is finished")
	r.rush(r.projects[0])
	var hut: Dictionary = r.buildings[-1]
	check(r.warm_acres() == Balance.BUILDINGS.hut.warms and r.today.losses.cold < without.losses.cold, "then fewer are cold")
	check(r.today.items[hut.id].cost > 0 and r.today.costs.hut > 0, "for a daily cost")
	check(r.upgrade(hut) == "", "it can be upgraded")
	r.rush(r.projects[0])
	check(hut.name == "Big warming hut" and r.warm_acres() == 70, "to look after more")
	hut.kind = "chalet"
	hut.level = 1
	r.refresh()
	check(r.warm_acres() == 70, "a lodge up here does the same")
	hut.level = 3
	r.refresh()
	check(r.main_chalet().id != hut.id, "but the village stays in the valley")
	for id: int in [99_998, 99_999]:
		r.buildings.append(hut.duplicate(true))
		r.buildings[-1].id = id
	r.refresh()
	check(r.warm_acres() >= r.acres() and r.today.losses.cold == 0.0, "with enough of them nobody is cold")
	check(r.today.happy > without.happy + 4.0, "and everyone is happier")
	hut.kind = "hut"
	hut.level = 0
	r.runs.clear()
	r.refresh()
	check(r.warm_acres() == 0, "a hut with no run beside it warms nobody")

## A resort from before warming huts gets a whole summer to build them.
func test_huts_in_old_saves(land: Object) -> void:
	var old := valley_resort()
	old.day = Balance.YEAR * 3 + 225
	old.refresh()
	var d: Dictionary = bytes_to_var(var_to_bytes(old.save()))
	d.erase("huts_from")
	var r := Resort.new(ValleyTerrain.new(), 1)
	check(r.restore(d) and r.notice.contains("warming huts"), "an older save loads and says what changed")
	check(r.huts_from == Balance.YEAR * 4 and r.today.losses.cold == 0.0, "nobody is cold this winter")
	var told := [false]
	r.news.connect(func(t: String) -> void: told[0] = told[0] or t.contains("mind the cold"))
	while r.day < r.huts_from:
		r.next_day()
	check(told[0], "on June 1 it says how many acres still need huts")
	check(r.nowhere_warm() == 1.0, "and the winter after that they are")
	var again := Resort.new(ValleyTerrain.new(), 1)
	check(again.restore(bytes_to_var(var_to_bytes(r.save()))) and again.huts_from == r.huts_from and not again.notice.contains("warming"), "it only says so once")
	for v in range(1, 11):
		var s := Resort.new(land, 1)
		check(s.restore(FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()) and s.huts_from > s.day, "a version %d save gets the same warning" % v)

## Looking after the place has to pay, and greed must not.
func test_play_styles() -> void:
	check(SkiDay.come_back(90.0) == 1.0 and SkiDay.come_back(40.0) == Balance.COME_BACK.least, "happy skiers come back, unhappy ones mostly don't")
	var careful := PlayStyles.play("careful", 1, 5)
	var greedy := PlayStyles.play("greedy", 1, 5)
	print("careful: ", PlayStyles.line(careful[-1]), "\ngreedy: ", PlayStyles.line(greedy[-1]))
	check(careful.all(func(w: Dictionary) -> bool: return w.profit > 0 and w.loans == 0) and careful[-1].lifts > 1, "a well run hill earns enough to grow")
	check(greedy[-1].profit < 0 and greedy[-1].lifts == 1, "high prices and poor pay end up losing money")

func test_harder_in_old_saves(land: Object) -> void:
	for v in range(1, 11):
		var r := Resort.new(land, 1)
		check(r.restore(FileAccess.open("res://tests/version_%d.save" % v, FileAccess.READ).get_var()), "version %d loads" % v)
		check(r.notice.contains("harder") and r.staff.calm_until > r.day, "says it is harder, with a summer to get ready")
	var now := opened(land)
	Autopilot.run_days(now, Balance.YEAR + Balance.FALL + 1)
	var d := now.save()
	d.erase("harder")
	d.last_season.erase("harder")
	d.winter_goals.offers[0].merge({"kind": "record", "target": 1000}, true)
	var r := Resort.new(land, 1)
	check(r.restore(bytes_to_var(var_to_bytes(d))) and r.winter_goals.offers[0].target == 850 and r.cash == now.cash, "goals set before are eased")
	var old := r.winter_goals._start("crowd")
	check(r.winter_goals._target("crowd", 0) < old * 0.95, "and so are the next ones")
	var again := Resort.new(land, 1)
	check(again.restore(bytes_to_var(var_to_bytes(r.save()))) and not again.notice.contains("harder") and again.winter_goals.offers[0].target == 850, "but only once")

## Notices only repeat after a while, grow angrier, and stay away when nothing is wrong.
func test_complaints() -> void:
	for k: String in SkiDay.LOSS_TEXT.keys() + Balance.SHOPS.keys():
		check(Complaints.WORDS.has(k) or k in ["terrain", "hotel", "housing"], "%s has words" % k)
	var r := valley_resort()
	r.day = Balance.YEAR + 225
	r.refresh()
	check(r.today.open, "it is open")
	var c := r.complaints
	var set_ := func(l: Dictionary) -> void:
		for k: String in r.today.losses:
			r.today.losses[k] = l.get(k, 0.0)
	set_.call({"terrain": 20.0, "cold": 1.0})
	check(c.hear().is_empty(), "small things and too few runs stay quiet")
	set_.call({"cold": 3.0, "lines": 2.6})
	var n := c.hear()
	check(n.about == "cold" and not n.bad and n.title == "Skiers are getting cold!", "the worst one is heard first")
	check(c.hear().about == "lines" and c.hear().is_empty(), "then the next, and each only once")
	set_.call({"cold": 3.0, "lines": 9.0})
	n = c.hear()
	check(n.about == "lines" and n.bad and n.detail.contains("%d bad review" % c.reviews("lines")) and c.reviews("lines") > 0, "it comes back when it gets worse, with reviews")
	check(c.hear().is_empty(), "but not twice")
	r.day += Balance.GRUMBLE_AGAIN
	check(c.hear().about == "lines" and c.hear().about == "cold", "after a month it comes up again")
	var few := c.reviews("lines")
	r.today.losses.lines = 18.0
	check(c.reviews("lines") > few, "worse lines mean more bad reviews")
	r.today.open = false
	r.day += Balance.GRUMBLE_AGAIN
	check(c.hear().is_empty(), "nobody complains on a closed day")

## Every complaint can explain itself, and following its hint makes it smaller.
func test_complaint_stories() -> void:
	var fresh := func() -> Resort:
		var r := valley_resort()
		r.cash = 50_000_000
		r.day = Balance.YEAR + 225
		r.weather.days[0].merge({"temp": 20, "snow": 0.0, "rain": 0.0, "wind": 5}, true)
		r.refresh()
		return r
	var r: Resort = fresh.call()
	for k: String in Complaints.WORDS:
		var s := ComplaintStory.tell(r, k)
		check(s.what != "" and s.hint != "" and ComplaintStory.TITLES.has(k), "%s has a story, a hint and a title" % k)
	# Rough snow: first the care, then the crew, then a thaw.
	var ski := func(x: Resort, days: int) -> void:
		for i in days:
			x.weather.days[0].merge({"temp": 20, "snow": 0.0, "rain": 0.0}, true)
			x.last_day = x.today
			x._overnight_snow()
			x.refresh()
	for run in r.runs:
		run.care = "light"
	r.thawed = -Balance.YEAR
	ski.call(r, 25)
	var rough: float = r.today.losses.snow
	var story := ComplaintStory.tell(r, "snow")
	check(rough > Balance.ANGRY and story.hint.contains("grooming crew for a reason"), "light care makes rough snow, and the hint says so")
	for run in r.runs:
		run.care = "extra"
	ski.call(r, 25)
	check(r.today.losses.snow < rough * 0.8, "more care helps, from %.1f to %.1f points" % [rough, r.today.losses.snow])
	r.staff.crews.grooming.fill = 0.4
	r.staff.crews.grooming.skill = 0.0
	r.refresh()
	check(ComplaintStory.tell(r, "snow").show == {"office": "Crews"}, "with a short crew it points at the crew: %s" % ComplaintStory.tell(r, "snow").what)
	r.weather.days[0].merge({"temp": 60, "snow": 0.0, "rain": 0.4}, true)
	r._overnight_snow()
	check(r.thawed == r.day and ComplaintStory.tell(r, "snow").what.contains("last night"), "rain gets the blame the morning after")
	r.weather.days[0].merge({"temp": 20, "snow": 8.0, "rain": 0.0}, true)
	r._overnight_snow()
	check(r.thawed < 0, "until fresh snow falls")
	# Lines: a slow lift, a broken one, and a short crew.
	r = fresh.call()
	r.market = 14_000.0
	for l in r.lifts:
		l.speed = "slow"
	r.refresh()
	var slow: float = r.today.losses.lines
	check(slow > 0.0 and ComplaintStory.tell(r, "lines").hint.contains("hurry"), "a slow lift gets a nudge (%.1f points): %s" % [slow, ComplaintStory.tell(r, "lines").hint])
	for l in r.lifts:
		l.speed = "fast"
	r.refresh()
	check(r.today.losses.lines < slow and not ComplaintStory.tell(r, "lines").hint.contains("hurry"), "faster lifts shorten the line, and the hint moves on (%.1f points)" % r.today.losses.lines)
	# A shop that is missing, then built.
	check(ComplaintStory.tell(r, "rental").what.contains("There is none"), "a missing shop is called missing")
	check(ComplaintStory.tell(r, "cold").rows[1][1].begins_with("0 of"), "the cold story counts warm acres")
	# Every hint can be looked into.
	for k: String in Complaints.WORDS:
		var show: Dictionary = ComplaintStory.tell(r, k).show
		check(not show.has("item") or not r.find(show.item).is_empty(), "%s points at something real" % k)
	# On strike.
	r.staff.crews.lifts.strike = r.day + 5
	check(r.staff.on_strike("lifts") and ComplaintStory.tell(r, "strike").what.contains("lift crew"), "a strike names the crew")

## Where runs meet, no edge crosses another run, and the corners are filled in.
func test_run_edges() -> void:
	var line := func(id: int, from: Vector2, to: Vector2) -> Dictionary:
		return {"id": id, "type": "run", "path": RunShape.even(PackedVector2Array([from, to]), RunShape.STEP)}
	var wide := Balance.RUN_HALF_WIDTH
	var main: Dictionary = line.call(1, Vector2(100, 0), Vector2(100, 200))
	var alone := RunEdges.between([main], [main]).shapes[0]
	check(alone.lines.size() == 2 and alone.caps.is_empty() and alone.corners.is_empty(), "a run on its own has two whole edges")
	var side: Dictionary = line.call(2, Vector2(100, 100), Vector2(180, 160))
	var cross: Dictionary = line.call(3, Vector2(40, 40), Vector2(160, 50))
	var beside: Dictionary = line.call(4, Vector2(89, 120), Vector2(89, 190))
	for others: Array in [[side], [cross], [side, cross], [side, cross, beside]]:
		var runs := [main] + others
		var shapes := RunEdges.between(runs, runs).shapes
		var clear := true
		var corners := 0
		for shape in shapes:
			corners += shape.corners.size()
			for l: Dictionary in shape.lines:
				check(l.pts.size() == l.idx.size(), "every point of an edge knows its place")
				for q: Vector2 in l.pts:
					for run: Dictionary in runs:
						for i in range(1, run.path.size()):
							if q.distance_to(Geometry2D.get_closest_point_to_segment(q, run.path[i - 1], run.path[i])) < wide - 1.0:
								clear = false
		check(clear, "no edge lies on a run, with %d runs" % runs.size())
		check(corners >= 2 * others.size() if beside not in others else corners > 0, "corners are filled in, with %d runs" % runs.size())
	var shapes := RunEdges.between([main, side], [main, side]).shapes
	check(shapes[1].caps.size() == 1 and shapes[1].buried[0] > 0 and shapes[1].buried[1] == 0, "a run is only round where it meets another")
	var work := RunEdges.between([side], [main, side], false).shapes[0]
	check(work.corners.is_empty() and work.lines.size() > 0, "work under way fills in no corners")
