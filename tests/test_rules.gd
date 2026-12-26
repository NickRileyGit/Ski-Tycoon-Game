extends SceneTree
## godot --headless --script res://tests/test_rules.gd

var failed := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAILED: ", what)

func _init() -> void:
	var land := LandSource.new()
	test_land(land)
	test_build(land)
	test_construction(land)
	test_save(land)
	test_weather(land)
	test_debt(land)
	test_drawn_runs(land)
	test_prices(land)
	test_old_save(land)
	print("%d of %d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)

func opened(land: Object, seed_value := 5) -> Resort:
	var r := Resort.new(land, seed_value)
	check(Autopilot.open_first_hill(r, Vector2i(3, 3)) == "", "a first hill can be built with the starting coins")
	return r

func test_land(land: Object) -> void:
	var r := Resort.new(land, 1)
	check(r.buy_plot(Vector2i(3, 1)) != "", "the first plot must touch the road")
	var price: int = Land.survey(land, Vector2i(3, 3)).price
	check(r.buy_plot(Vector2i(3, 3)) == "" and r.cash == Balance.START_CASH - price, "buying takes the price")
	check(r.can_buy(Vector2i(6, 3)) != "", "land that isn't next door is not for sale")
	check(r.can_buy(Vector2i(4, 3)) == "" and r.can_buy(Vector2i(2, 3)) == "" and r.can_buy(Vector2i(3, 2)) == "", "left, right and uphill are for sale")
	check(r.can_buy(Vector2i(3, 4)) != "", "nothing is for sale below the road")
	var before := r.cash
	check(r.sell_plot(Vector2i(3, 3)) == "" and r.cash - before == int(price * 0.9), "land sells back at 90%")
	var clean := Resort.new(FakeTerrain.new(), 1)
	check(Land.survey(clean.terrain, Vector2i(1, 3)).price < Land.survey(clean.terrain, Vector2i(0, 3)).price, "boulders make land cheaper")
	var far := Land.survey(land, Vector2i(-40, 3))
	check(far.price > 0, "land goes on far to the left")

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
	Autopilot.run_days(a, 60)
	Autopilot.run_days(b, 60)
	check(a.cash == b.cash and a.day == b.day, "and plays on the same way")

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
	check(not r.plan_run(PackedVector2Array([b, b + Vector2(-900, 0)])).ok, "a run can't leave your land")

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
		Autopilot.run_days(w, Balance.SEASON_END + 1 - 40)
		worth[food] = w.last_season.profit
	print("winter profit by food price: ", worth)
	check(worth[14] > worth[7] and worth[14] > worth[24], "fair food prices beat silly ones")

func test_old_save(land: Object) -> void:
	var f := FileAccess.open("res://tests/version_1.save", FileAccess.READ)
	var r := Resort.new(land, 1)
	check(r.restore(f.get_var()), "a save from the first release loads")
	Autopilot.run_days(r, 200)
	check(not r.over and r.season.days_open > 0, "and keeps playing")
