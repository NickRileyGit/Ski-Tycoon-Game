class_name SeasonPasses
extends RefCounted
## Season passes: skiers pay in spring and summer for the whole of next winter.
##
## How it works:
## 1. Sales can start as soon as a winter is over. You set the price once. People buy a few each day until the lifts
##    open, so starting early sells more. Once the winter outlook is out in fall, a dry one puts buyers off.
## 2. In winter a share of the skiers have a pass, and they pay nothing at the ticket window.
## 3. A fair pass costs less than the day tickets it replaces. In a good winter you would have earned a little more
##    without it. In a dry one you already have the money.
## 4. If you are hardly open, pass holders get part of their money back.
## Every number is in Balance.

var resort: Resort
var plan := {}                       ## the passes for one winter: {year, price, sold, money, on, days, worth}. worth: what holders would have paid for day tickets
var past: Array[Dictionary] = []     ## the same for winters that are over, with refund and winter
var every_spring := false            ## start selling by itself, at the same price against a fair one
var ratio := 1.0                     ## the last price picked, against a fair one

func _init(r: Resort) -> void:
	resort = r

## The winter that passes are sold for now.
func next_winter() -> int:
	return resort.year() + int(resort.is_winter_over())

func window_open() -> bool:
	return not resort.in_season() and not resort.seasons.is_empty() and not resort.lifts.is_empty()

func can_start() -> bool:
	return window_open() and plan.get("year", 0) != next_winter()

func on_sale() -> bool:
	return window_open() and plan.get("on", false) and plan.year == next_winter()

## Passes that count this winter.
func is_valid() -> bool:
	return plan.get("sold", 0) > 0 and resort.in_season() and plan.year == resort.year()

func fair_price() -> int:
	return roundi(SkiDay.fair_ticket(resort.runs.filter(func(x: Dictionary) -> bool: return x.enabled), resort.lifts) * Balance.PASS_WORTH / 10.0) * 10

## Skier visits in an ordinary winter at the resort as it is now. The best of the last three winters shows how far
## off the sum is here, so one dry year doesn't make passes look better than they are. A first winter doesn't count.
func usual_visits() -> float:
	var fit := 0.0
	for s: Dictionary in resort.seasons.slice(maxi(1, resort.seasons.size() - 3)):
		fit = maxf(fit, s.visitors / maxf(1.0, s.get("usual", 0.0)) if s.has("usual") else 0.0)
	return SkiDay.ordinary_day(resort) * Balance.PASS_DAYS * (clampf(fit, 0.6, 1.3) if fit > 0.0 else 1.0)

## The share of all visits that would be made with a pass at this price, once everyone who wants one has bought it.
func wanted(price: int) -> float:
	var x := price / float(maxi(1, fair_price()))
	var share := clampf(Balance.PASS_BUYERS + (1.0 - x) * Balance.PASS_PRICE_PULL, 0.0, Balance.PASS_MOST)
	share *= lerpf(0.7, 1.15, resort.buzz / 100.0) * clampf(resort.last_season.get("happy", 65.0) / 70.0, 0.6, 1.1)
	if past and past[-1].refund > 0 and past[-1].year == next_winter() - 1:
		share *= 0.8     # Once bitten.
	return share * Balance.OUTLOOK_BUYERS.get(resort.weather.outlook, 1.0)

## How many people will have bought by opening day, if sales start now.
func expected(price: int) -> int:
	return int(wanted(price) * usual_visits() / Balance.PASS_VISITS * _reached(days_left()))

func days_left() -> int:
	return posmod(Balance.SEASON_START - resort.day_of_year(), Balance.YEAR)

static func _reached(days: int) -> float:
	return 1.0 - exp(-days / Balance.PASS_PACE)

func start(price: int) -> String:
	if not can_start():
		return "Passes go on sale once winter is over."
	ratio = price / float(maxi(1, fair_price()))
	plan = {"year": next_winter(), "price": price, "sold": 0, "money": 0, "on": true, "days": 0, "worth": 0}
	resort.changed.emit()
	return ""

## Stops the sale, or carries on with it.
func set_on(on: bool) -> void:
	plan.on = on
	resort.changed.emit()

func new_day() -> void:
	if every_spring and can_start():
		start(maxi(10, roundi(fair_price() * ratio / 10.0) * 10))
		resort.news.emit("Season passes are on sale for %d coins." % plan.price)
	if not on_sale():
		return
	plan.days += 1
	var n := int(wanted(plan.price) * usual_visits() / Balance.PASS_VISITS * _reached(plan.days)) - int(plan.sold)
	if n > 0:
		plan.sold += n
		plan.money += n * int(plan.price)
		resort.cash += n * int(plan.price)
		resort.book("income", "passes", n * int(plan.price))

## The share of today's skiers who have a pass. As the resort grows, the same holders are a smaller share.
## Snow doesn't change it, so in a dry winter holders stay home as much as anyone. But they have already paid.
func share() -> float:
	if not is_valid():
		return 0.0
	return minf(Balance.PASS_MOST, plan.sold * Balance.PASS_VISITS / maxf(1.0, usual_visits()))

## Counts what today's holders would have paid at the window.
func close_day(report: Dictionary) -> void:
	if is_valid():
		plan.worth += report.get("holders", 0) * resort.ticket

## Winter is over. Pays people back if there was hardly any skiing.
func finish() -> void:
	if plan.is_empty() or plan.year != resort.year() or plan.sold == 0:
		return
	var refund := int(plan.money * maxf(0.0, 1.0 - resort.season.days_open / float(Balance.PASS_PROMISE)))
	if refund:
		resort.cash -= refund
		resort.season.costs.refunds = refund
	var done := plan.duplicate()
	done.merge({"refund": refund, "winter": resort.weather.winter, "open": resort.season.days_open})
	past.append(done)

func most_sold() -> int:
	return past.reduce(func(n: int, p: Dictionary) -> int: return maxi(n, p.sold), plan.get("sold", 0))

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"plan": plan.duplicate(), "past": past.duplicate(true), "every_spring": every_spring, "ratio": ratio}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	plan = d.plan.duplicate()
	past.assign(d.past.duplicate(true))
	every_spring = d.every_spring
	ratio = d.ratio
	return true
