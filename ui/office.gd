class_name Office
extends PanelContainer
## The resort at a glance: how happy skiers are, how many come, and where money comes from and goes.

const INCOME := {"tickets": "Lift tickets", "food": "Food", "drink": "Drinks", "parking": "Parking fees", "shops": "Village shops", "hotels": "Hotel rooms", "passes": "Season passes", "goals": "Winter goal", "games": "Event organizers"}
const COSTS := {"lifts": "Lifts", "repairs": "Lift service and repairs", "runs": "Run care", "parks": "Terrain parks", "crews": "Crew pay", "avalanches": "Avalanche control and repairs", "services": "Guest services", "snowmaking": "Snowmaking", "chalet": "Chalet upkeep", "hut": "Warming huts", "supplies": "Food and drink supplies",
	"parking": "Parking upkeep", "shops": "Village upkeep and supplies", "hotels": "Hotel upkeep and laundry", "land": "Land tax", "office": "Office and insurance", "staff": "Staff and power", "bid": "Event bids", "refunds": "Season pass refunds", "interest": "Loan interest", "closed": "Closed days (land tax, office)"}
const DAYS := 30

signal closed

var resort: Resort
var _body := VBoxContainer.new()
var _tabs := {}
var tab := "Overview"
var _year := -1               ## which past winter is showing, counted from the first. -1 is the latest
var _close_in := 0.0          ## seconds until it closes by itself. 0 means it stays open

func _init() -> void:
	visible = false
	custom_minimum_size = Vector2(840, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	head.add_child(_label("Office", 32))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	for t: String in ["Overview", "Skiers", "Lifts", "Crews", "Patrol", "Village", "Money", "Tickets", "Goals", "Years", "Events"]:
		var b := _button(t, func() -> void: open(t))
		b.toggle_mode = true
		_tabs[t] = b
		head.add_child(b)
	head.add_child(_button("X", close))
	_body.add_theme_constant_override("separation", 10)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_body)

func open(which := tab) -> void:
	tab = which
	_close_in = 0.0     # Still in use, so it stays.
	custom_minimum_size.x = 940
	visible = true
	_body.add_theme_constant_override("separation", 6 if tab in ["Crews", "Tickets", "Goals", "Money"] else 10)     # The tallest ones.
	for t: String in _tabs:
		_tabs[t].set_pressed_no_signal(t == tab or t == "Money" and tab == "Bank")
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match tab:
		"Overview": _overview()
		"Skiers": _skiers()
		"Crews": CrewsPage.fill(self, _body)
		"Patrol": PatrolPage.fill(self, _body)
		"Lifts": LiftsPage.fill(self, _body)
		"Tickets": TicketsPage.fill(self, _body)
		"Goals": GoalsPage.fill(self, _body)
		"Village": _village()
		"Money": _money()
		"Bank": BankPage.fill(self, _body)
		"Years": _years()
		"Events": EventsPage.fill(self, _body)
	for i in 2:
		await get_tree().process_frame
		reset_size()

## Closes by itself after a moment, unless the player opens another page first.
func close_soon(seconds: float) -> void:
	_close_in = seconds

func _process(dt: float) -> void:
	if _close_in > 0.0:
		_close_in -= dt
		if _close_in <= 0.0:
			close()

func close() -> void:
	_close_in = 0.0
	_year = -1
	EventsPage.show_vote = false
	EventsPage.picked = ""
	TicketsPage.price = 0
	if visible:
		visible = false
		closed.emit()

## This winter once it has started, otherwise the last one.
func _season() -> Dictionary:
	return resort.season if resort.season.days_open > 0 or resort.last_season.is_empty() else resort.last_season

func _open_today() -> bool:
	return resort.in_season() and resort.today.get("open", false)

func _overview() -> void:
	var s := _season()
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	_body.add_child(tiles)
	if _open_today():
		var t := resort.today
		var net := Resort.sum(t.income) - Resort.sum(t.costs)
		tiles.add_child(_tile("Skiers today", str(t.visitors), "%d min average wait" % roundi(t.wait)))
		tiles.add_child(_tile("Happiness", "%d / 100" % t.happy, _mood(t.happy), _mood_color(t.happy)))
		tiles.add_child(_tile("Today's profit", _signed(net), "%s in, %s out" % [Resort.coins(Resort.sum(t.income)), Resort.coins(Resort.sum(t.costs))], Look.GOOD if net >= 0 else Look.BAD))
	else:
		var n := maxi(1, s.days_open)
		var happy: float = s.happy_sum / maxi(1, s.visitors)
		var any: bool = s.days_open > 0
		tiles.add_child(_tile("Skiers a day", str(s.visitors / n) if any else "-", "last winter" if any else "not open yet"))
		tiles.add_child(_tile("Happiness", "%d / 100" % happy if any else "-", _mood(happy) if any else "not open yet", _mood_color(happy) if any else Look.INK))
		tiles.add_child(_tile("Winter profit", _signed(Resort.profit(s)) if any else "-", "before building and land"))
	tiles.add_child(_tile("In the bank", Resort.coins(resort.cash), "coins, and you owe %s" % Resort.coins(resort.bank.debt()) if resort.bank.loans else "coins", Look.BAD if resort.cash < 0 else Look.INK))
	_body.add_child(_label(headline(), 23, Look.INK, true))
	var charts := HBoxContainer.new()
	charts.add_theme_constant_override("separation", 30)
	_body.add_child(charts)
	charts.add_child(_chart("Skiers", "visitors"))
	charts.add_child(_chart("Profit", "net"))
	var parts := "%d of %d runs and %d of %d lifts are open" % [resort.net.open_runs.size(), resort.runs.size(), resort.net.open_lifts.size(), resort.lifts.size()]
	if resort.in_season():
		_body.add_child(_label(parts + _in_country() + ".", 21, Look.SOFT))
	else:
		_body.add_child(_label("You have %d runs and %d lifts%s." % [resort.runs.size(), resort.lifts.size(), _in_country()], 21, Look.SOFT))

func _in_country() -> String:
	return " at your resort in " + Countries.in_sentence(resort.country) if resort.country else ""

## The one thing most worth fixing, in plain words.
func headline() -> String:
	if not _open_today():
		return resort.today.get("why", "Closed today") + "." if resort.in_season() else "The resort is closed for summer. It's the best time to build."
	var worst := ""
	for k: String in resort.today.losses:
		if resort.today.losses[k] > resort.today.losses.get(worst, 2.0):
			worst = k
	var down := resort.lifts.filter(func(l: Dictionary) -> bool: return resort.lift_care.is_broken(l.id))
	if down and worst in ["", "lines"]:
		return "%s. That makes lines longer everywhere else." % ("%s has broken down" % down[0].name if down.size() == 1 else "%d lifts have broken down" % down.size())
	var crew := resort.staff.shortest()
	if resort.staff.any_strike() or crew and worst in ["", "lines", "snow", "food", "staff"]:
		return "%s %s. %s" % [Balance.CREWS[crew].name, "is on strike" if resort.staff.on_strike(crew) else "is short of people", Balance.CREWS[crew].short]
	return "Skiers are having a great day." if worst == "" else "Biggest complaint: %s. %s" % [SkiDay.loss_text(worst).to_lower(), advice(worst)]

func advice(k: String) -> String:
	if Balance.SHOPS.has(k):
		var name_: String = Balance.SHOPS[k].name.to_lower()
		return "Upgrade your %s in the village, or build another." % name_ if resort.shops.any(func(s: Dictionary) -> bool: return s.kind == k) else "Build %s in the village." % (name_ if k in ["help", "pools"] else "a " + name_)
	match k:
		"lines": return "Try running lifts faster, or add another lift."
		"snow": return "Click a run and raise its care."
		"crowds": return "Cut another run to spread people out."
		"food": return "Build another chalet."
		"cold": return "Build warming huts up on the mountain, or a chalet up there."
		"staff": return "Your crews are unhappy. Open Crews to see why."
		"storm": return "A bigger patrol crew or remote blasters clear more runs."
		"shop_prices": return "Click a shop in the village and lower its price."
		"price": return "Press Tickets and lower the price of a day ticket."
		"menu": return "Click the chalet and lower its prices."
		"parking": return "Click the parking lot and lower the fee."
		"terrain":
			var level := ""
			for l: String in resort.today.fits:
				if level == "" or (1.0 - resort.today.fits[l]) * Balance.MIX[l] > (1.0 - resort.today.fits[level]) * Balance.MIX[level]:
					level = l
			return "%ss want more %s runs." % [level.capitalize(), Balance.WANTS[level][0]]
	return ""

## Who keeps skiers warm. Left out at a small hill without huts, where it doesn't matter yet.
func _warmth() -> void:
	if resort.acres() >= Balance.COLD_EXPECTED[0] or resort.warm_acres() > 0:
		_body.add_child(_label(resort.warm_text(), 21, Look.BAD if resort.nowhere_warm() > 0.0 else Look.SOFT, true))

func _skiers() -> void:
	var charts := HBoxContainer.new()
	charts.add_theme_constant_override("separation", 30)
	_body.add_child(charts)
	charts.add_child(_chart("Skiers", "visitors"))
	charts.add_child(_chart("Happiness out of 100", "happy", "", 100.0))
	if not _open_today():
		_body.add_child(_label(headline(), 23, Look.INK, true))
		var s := _season()
		if s.days_open:
			var grid := _grid(2)
			Look.heads(grid, ["Last winter" if s == resort.last_season else "This winter", "Skiers"])
			_cells(grid, ["Skiers all winter", Resort.coins(s.visitors)])
			_cells(grid, ["Busiest day", "%d on %s" % [s.best_day, s.best_date]])
			_cells(grid, ["Turned away, no parking", Resort.coins(s.turned_away)])
		_warmth()
		return
	var t := resort.today
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	_body.add_child(row)
	var left := _grid(2, row)
	Look.heads(left, ["What costs you happiness", "Points lost"])
	var keys: Array = t.losses.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return t.losses[a] > t.losses[b])
	for k: String in keys:
		if t.losses[k] >= 0.5:
			_cells(left, [SkiDay.loss_text(k), "-%d" % roundi(t.losses[k])])
	var right := _grid(2, row)
	Look.heads(right, ["Skier level", "Happy with your choice of runs"])
	for l: String in t.fits:
		_cells(right, [l.capitalize() + "s", "%d%%" % roundi(t.fits[l] * 100.0)])
	var room := _grid(2)
	Look.heads(room, ["What you have room for", "Skiers a day"])
	for limit: Array in [["parking", "Parking (a firm limit)"], ["food", "Chalet seats"], ["lifts", "Lifts, before lines get long"], ["runs", "Runs, before they get crowded"]]:
		_cells(room, [limit[1], Resort.coins(t.limits[limit[0]])])
	if t.turned_away:
		_body.add_child(_label("%s people were turned away today because parking was full." % Resort.coins(t.turned_away), 21, Look.BAD))
	_warmth()
	_body.add_child(_label(headline(), 21, Look.SOFT, true))

## Every kind of shop: what it takes in, and whether there is enough of it.
func _village() -> void:
	var s := _season()
	var now := _open_today()
	var grid := _grid(6)
	Look.heads(grid, ["Shop", "Built", "Skiers looked after", "Customers today", "Sales today", "Profit this winter" if s == resort.season else "Profit last winter"])
	var total := 0
	for kind: String in Balance.SHOPS:
		var mine := resort.shops.filter(func(x: Dictionary) -> bool: return x.kind == kind)
		if Balance.SHOPS[kind].has("for_staff"):
			var spent: int = mine.reduce(func(n: int, x: Dictionary) -> int: return n - int(s.items.get(x.id, {}).get("cost", 0)), 0)
			total += spent
			_cells(grid, [Balance.SHOPS[kind].name, str(mine.size()) if mine else "None", "%s of %s beds needed" % [Resort.coins(resort.staff.beds()), Resort.coins(resort.staff.beds_needed())], "-", "-", _signed(spent)])
			continue
		var made := 0
		for x: Dictionary in mine:
			var it: Dictionary = s.items.get(x.id, {})
			made += it.get("sales", 0) - it.get("cost", 0)
		total += made
		var t: Dictionary = resort.today.shops[kind] if now else {}
		var short: bool = now and t.served < 1.0
		var room := "%d%%" % floori(t.served * 100.0) if now else "%s a day" % Resort.coins(resort.shop_room(kind))
		if kind == "hotel":
			room = "%s of %s rooms full" % [Resort.coins(t.customers), Resort.coins(resort.open_rooms())] if now else "%s rooms" % Resort.coins(resort.hotel_rooms())
			short = false     # Nobody minds, so an empty or full hotel is no complaint.
		_cells(grid, [Balance.SHOPS[kind].name, str(mine.size()) if mine else "None", room,
			Resort.coins(t.customers) if now else "-", _signed(t.sales) if now else "-", _signed(made)], Look.BAD if short and resort.village_expected() > 0.0 else Look.INK)
	_cells(grid, ["Total", str(resort.shops.size()), "", "", _signed(resort.today.income.shops + resort.today.income.hotels) if now else "-", _signed(total)], Look.GOOD if total >= 0 else Look.BAD)
	_body.add_child(_label(village_mood(), 21, Look.SOFT, true))

## How much shops matter right now, in plain words.
func village_mood() -> String:
	if resort.day < resort.village_from:
		return "Skiers won't mind missing shops until the winter of year %d." % (resort.village_from / Balance.YEAR + 1)
	var x := resort.village_expected()
	if x < 0.15:
		return "Your resort is small, so hardly anyone minds missing shops yet. They will as you grow."
	var lost := 0.0
	for kind: String in Balance.SHOPS:
		lost += Balance.SHOPS[kind].misses * x * (1.0 - minf(1.0, resort.shop_room(kind) / maxf(1.0, resort.today.get("visitors", 0) if _open_today() else resort.market)))
	return "Missing or crowded shops cost you about %d points of happiness, which holds back your reputation." % roundi(lost) if lost >= 0.5 else "Your village has everything skiers want."

func _money() -> void:
	var bank := HBoxContainer.new()
	_body.add_child(bank)
	var owe := _label("You owe the bank %s coins. Your credit score is %d." % [Resort.coins(resort.bank.debt()), roundi(resort.bank.score)] if resort.bank.loans else "You have no loans. Your credit score is %d." % roundi(resort.bank.score), 23)
	owe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bank.add_child(owe)
	bank.add_child(_button("The bank", open.bind("Bank")))
	var s := _season()
	var n := maxi(1, s.days_open)
	var now := _open_today()
	var t: Dictionary = resort.today if now else {"income": {}, "costs": {}}
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var grid := _grid(4, scroll)
	Look.heads(grid, ["Coins in and out", "Today", "Average ski day", "This winter" if s == resort.season else "Last winter"])
	for part: Array in [["income", "Income", INCOME, 1], ["costs", "Expenses", COSTS, -1]]:
		_cells(grid, [part[1], "", "", ""], Look.INK)
		for k: String in part[2]:
			if s[part[0]].get(k, 0) == 0 and t[part[0]].get(k, 0) == 0:
				continue
			var total: int = s[part[0]].get(k, 0) * part[3]
			_cells(grid, ["   " + part[2][k], _signed(t[part[0]].get(k, 0) * part[3]) if now and k != "closed" else "-", _signed(total / n) if s.days_open and k != "closed" else "-", _signed(total)], Look.SOFT)
		var idle: int = s[part[0]].get("closed", 0)
		var sum := Resort.sum(s[part[0]]) * int(part[3])
		_cells(grid, ["   Total", _signed(Resort.sum(t[part[0]]) * int(part[3])) if now else "-", _signed((sum + idle) / n) if s.days_open else "-", _signed(sum)])
	var net := Resort.sum(t.income) - Resort.sum(t.costs)
	var all := Resort.profit(s)
	_cells(grid, ["Profit", _signed(net) if now else "-", _signed((all + int(s.costs.get("closed", 0))) / n) if s.days_open else "-", _signed(all)], Look.GOOD if all >= 0 else Look.BAD)
	# A big resort has more kinds of income and costs than fit on a small screen.
	scroll.custom_minimum_size.y = minf(grid.get_combined_minimum_size().y, get_viewport_rect().size.y - 210.0)
	_body.add_child(_label("Not counted above: %s coins on building and %s on land." % [Resort.coins(s.building), Resort.coins(s.land)], 21, Look.SOFT))

## Every past winter: money and reputation over time, and the report for one of them.
func _years() -> void:
	var all := resort.seasons
	if all.is_empty():
		_body.add_child(_label("Your first winter isn't over yet. Each report is kept here.", 23, Look.INK, true))
		return
	var show := func(i: int) -> void:
		_year = i
		open(tab)
	var charts := HBoxContainer.new()
	charts.add_theme_constant_override("separation", 30)
	_body.add_child(charts)
	var names := all.map(func(s: Dictionary) -> String: return "Year %d" % s.year)
	var profits := BarChart.new().fill("Profit from skiing", all.map(func(s: Dictionary) -> int: return s.profit), names)
	profits.picked.connect(show)
	charts.add_child(profits)
	# Winters from before reputation was recorded are left out, not drawn as zero.
	var first := 0
	while first < all.size() and not all[first].has("reputation"):
		first += 1
	var fame := BarChart.new().fill("Reputation", all.slice(first).map(func(s: Dictionary) -> int: return roundi(s.reputation)), names.slice(first), "", 100.0)
	fame.empty = "Recorded from the end of this winter on."
	fame.picked.connect(func(i: int) -> void: show.call(i + first))
	charts.add_child(fame)
	var at := clampi(_year if _year >= 0 else all.size() - 1, 0, all.size() - 1)
	var s := all[at]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	var name_ := _label("Year %d report" % s.year, 28)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_)
	for step: Array in [["Year before", at - 1], ["Year after", at + 1]]:
		var b := _button(step[0], show.bind(step[1]))
		b.disabled = step[1] < 0 or step[1] >= all.size()
		row.add_child(b)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 40)
	_body.add_child(halves)
	var left := _grid(2, halves)
	Look.heads(left, ["Money", "Coins"])
	_cells(left, ["Profit from skiing", _signed(s.profit)], Look.GOOD if s.profit >= 0 else Look.BAD)
	for k: String in INCOME:
		if s.income.get(k, 0):
			_cells(left, ["   " + INCOME[k], _signed(s.income[k])], Look.SOFT)
	_cells(left, ["   Running costs", _signed(-Resort.sum(s.costs))], Look.SOFT)
	_cells(left, ["Spent on building", _signed(-s.building)])
	_cells(left, ["Spent on land", _signed(-s.land)])
	_cells(left, ["Coins in the bank", Resort.coins(s.cash)])
	var right := _grid(2, halves)
	Look.heads(right, ["The resort", "That winter"])
	_cells(right, ["Reputation", str(roundi(s.reputation)) if s.has("reputation") else "Not recorded"])
	_cells(right, ["Average happiness", "%d out of 100" % s.happy])
	_cells(right, ["Skiers", Resort.coins(s.visitors)])
	_cells(right, ["Busiest day", "%s on %s" % [Resort.coins(s.best_day), s.best_date] if s.best_day else "-"])
	_cells(right, ["Days open", str(s.days_open)])
	_cells(right, ["Runs", str(s.runs)])
	if s.has("lifts"):
		_cells(right, ["Lifts", str(s.lifts)])
	if s.get("breakdowns", 0):
		_cells(right, ["Lift breakdowns", str(s.breakdowns)])
	_cells(right, ["Snow year", Balance.WINTERS[s.winter]])
	if s.has("fell"):
		_cells(right, ["Snowfall, base and top lift", "%d and %d in" % [roundi(s.fell.base), roundi(s.fell.top)]])
	var total: int = all.reduce(func(n: int, x: Dictionary) -> int: return n + int(x.profit), 0)
	_body.add_child(_label("%s coins of profit over %d winter%s. Click a bar to see that year." % [Resort.coins(total), all.size(), "" if all.size() == 1 else "s"], 21, Look.SOFT))

func _chart(title: String, key: String, suffix := "", top := 0.0) -> BarChart:
	var recent := resort.history.slice(-DAYS)
	return BarChart.new().fill(title, recent.map(func(h: Dictionary) -> int: return h[key]),
		recent.map(func(h: Dictionary) -> String: return resort.date_text(h.day)), suffix, top)

func _tile(name_: String, value: String, note: String, color := Look.INK) -> Control:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color("eef3fb"), Look.INK, 10))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	box.add_child(col)
	col.add_child(_label(name_, 20, Look.SOFT))
	col.add_child(_label(value, 36, color))
	col.add_child(_label(note, 19, Look.SOFT))
	return box

func _grid(columns: int, into: Control = _body) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 0)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	into.add_child(g)
	return g

func _cells(grid: GridContainer, texts: Array, color := Look.INK) -> void:
	for i in texts.size():
		var l := _label(texts[i], 21, color)
		if i == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(l)

func _label(text: String, font_size: int, color := Look.INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 780
	return l

func _button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 42)
	b.pressed.connect(act)
	return b

## What skiers say about a price that is x times the fair one.
static func verdict(x: float) -> String:
	return "a bargain" if x < 0.8 else "good value" if x < 0.96 else "fair" if x <= 1.05 else "a bit pricey" if x < 1.3 else "far too expensive"

func _mood(h: float) -> String:
	return "delighted" if h >= 85 else "happy" if h >= 70 else "so-so" if h >= 55 else "unhappy"

func _mood_color(h: float) -> Color:
	return Look.GOOD if h >= 70 else Look.INK if h >= 55 else Look.BAD

func _signed(n: int) -> String:
	return ("+" if n > 0 else "") + Resort.coins(n)
