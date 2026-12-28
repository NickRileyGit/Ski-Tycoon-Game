class_name TicketsPage
extends RefCounted
## The Tickets tab of the Office: the price of a day ticket, what kind of winter is coming, and season passes for it.

static var price := 0         ## picked but not on sale yet. 0 is a fair price

static func fill(office: Office, into: VBoxContainer) -> void:
	var r := office.resort
	var p := r.passes
	_day_ticket(office, into)
	into.add_child(HSeparator.new())
	into.add_child(office._label("Season passes", 26))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	into.add_child(tiles)
	var out := r.weather.outlook
	tiles.add_child(office._tile("Winter outlook", Balance.OUTLOOKS[out] if out else "Not out yet", "often right, never certain" if out else "comes out on %s" % r.date_text(Balance.OUTLOOK_DAY), {"dry": Look.BAD, "snowy": Look.GOOD}.get(out, Look.INK)))
	var on: bool = p.is_valid() or p.on_sale() or p.window_open() and p.plan.get("year", 0) == p.next_winter()
	tiles.add_child(office._tile("Season passes sold", Resort.coins(p.plan.sold) if on else "None", "for the winter of year %d" % (p.plan.year if on else p.next_winter())))
	tiles.add_child(office._tile("Paid in advance", Resort.coins(p.plan.money) if on else "-", "coins, yours to spend"))
	into.add_child(office._label("People pay in spring and summer for all of next winter, and then ski without a day ticket. In a snowy year day tickets would earn you a little more. In a dry year you already have the money.", 21, Look.SOFT, true))
	if r.seasons.is_empty():
		into.add_child(office._label("You can sell them once your first winter is over.", 23))
	elif p.can_start():
		_offer(office, into)
	elif on:
		_going(office, into)
	else:
		into.add_child(office._label("You sold no passes for this winter. They go on sale again in spring.", 23))
	if p.window_open() or r.in_season():
		LiftsPage._switch(office, into, "Every spring", [[false, "Ask me"], [true, "Start selling for me"]], p.every_spring, func(v: Variant) -> void: p.every_spring = v)
	into.add_child(office._label("If you are open for fewer than %d days, pass holders get part of their money back." % Balance.PASS_PROMISE, 20, Look.SOFT))
	if p.past:
		var grid := office._grid(6, into)
		Look.heads(grid, ["Past winters", "Snow", "Pass price", "Passes sold", "Paid in advance", "Against day tickets"])
		var latest := p.past.slice(-5)
		latest.reverse()
		for x: Dictionary in latest:
			var better: int = x.money - x.refund - x.worth
			office._cells(grid, ["Year %d" % x.year, Balance.WINTERS[x.winter], str(x.price), Resort.coins(x.sold), Resort.coins(x.money - x.refund), office._signed(better)], Look.GOOD if better > 0 else Look.INK)

## The price at the ticket window, which you can change any day.
static func _day_ticket(office: Office, into: Container) -> void:
	var r := office.resort
	into.add_child(office._label("Day ticket", 26))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	into.add_child(row)
	var change := func(by: int) -> void:
		r.set_ticket(r.ticket + by)
		if r.in_season():
			r.refresh()
		office.open()
	for by: int in [-5, -1, 0, 1, 5]:
		if by:
			row.add_child(office._button("%+d" % by, change.bind(by)))
			continue
		var now := office._label(str(r.ticket), 30)
		now.custom_minimum_size.x = 62
		now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(now)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_child(col)
	row.add_child(pad)
	var t := r.today
	if r.in_season() and t.get("fair", 0):
		col.add_child(office._label("Coins for one day. Skiers say it's %s." % Office.verdict(r.ticket / float(t.fair)), 23))
		col.add_child(office._label("%s skiers today, and %s coins from day tickets." % [Resort.coins(t.visitors), Resort.coins(t.income.tickets)] if t.get("open", false) else "The resort is closed today.", 21, Look.SOFT))
	else:
		col.add_child(office._label("Coins for one day.", 23))
		col.add_child(office._label("You'll hear what skiers think once you open.", 21, Look.SOFT))

## Pick a price and start.
static func _offer(office: Office, into: Container) -> void:
	var r := office.resort
	var p := r.passes
	var fair := p.fair_price()
	var now := price if price else fair
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	into.add_child(row)
	row.add_child(CrewsPage._stepper(office, str(now), func(by: int) -> void:
		price = clampi(now + by * 10, 10, 2000)
		office.open()))
	var n := p.expected(now)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var x := now / float(maxi(1, fair))
	col.add_child(office._label("Coins for a pass. %d is fair, and this is %s." % [fair, "a bargain" if x < 0.9 else "good value" if x < 0.98 else "fair" if x <= 1.03 else "a bit pricey" if x < 1.15 else "too expensive"], 23))
	col.add_child(office._label("About %s people would buy one by opening day, for %s coins." % [Resort.coins(n), Resort.coins(n * now)] if n else "Nobody would buy one at that price.", 21, Look.SOFT if n else Look.BAD))
	if x < 0.9:
		col.add_child(office._label("Cheap passes sell fast, but they replace a lot of day tickets.", 21, Color("b06a00")))
	var go := office._button("Start selling", func() -> void:
		p.start(now)
		price = 0
		office.open())
	go.disabled = n == 0
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	go.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	row.add_child(go)
	into.add_child(office._label("The price stays the same until next spring. The longer they are on sale, the more people buy.", 20, Look.SOFT))

## On sale, or already in use.
static func _going(office: Office, into: Container) -> void:
	var r := office.resort
	var p := r.passes
	if r.in_season():
		var t := r.today
		into.add_child(office._label("%s of today's %s skiers came with a pass." % [Resort.coins(t.holders), Resort.coins(t.visitors)] if t.get("open", false) else "The resort is closed today.", 23))
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	into.add_child(row)
	var text := office._label("On sale for %d coins until the lifts open." % p.plan.price if p.plan.on else "You stopped selling them. The passes already sold still count.", 23)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	row.add_child(office._button("Stop selling" if p.plan.on else "Sell more", func() -> void:
		p.set_on(not p.plan.on)
		office.open()))
