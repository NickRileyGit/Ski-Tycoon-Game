class_name PlayStyles
extends RefCounted
## Four ways to run a resort. All of them buy another lift with six runs whenever they can pay for it.

## careful: fair prices, the going rate, lift service, beds for crews and shops for everyone.
## ordinary: the same, but forgets about beds for the crews and only builds half the shops.
## careless: builds and never looks at anything again.
## greedy: charges too much and pays too little.
const ALL := ["careful", "ordinary", "careless", "greedy"]
const START := 500_000
const LAND := 260_000       ## for each lift's worth, about what a plot costs early on
const RUN := 45_000

## One line of numbers for each winter.
static func play(style: String, seed_value: int, winters: int) -> Array:
	var r := Resort.new(FakeTerrain.new(), seed_value)
	r.cash = START
	r.huts_from = 99_999     # Warming huts are tested on their own.
	r.day = 0
	add_hill(r)
	r.refresh()
	r.staff.pay_going_rate()
	r.lift_care.every_summer = style in ["careful", "ordinary"]
	var out := []
	for w in winters:
		summer(r, style)
		var loans := 0
		for i in Balance.YEAR:
			if r.over:
				break
			if r.bank.is_asking():
				r.bank.borrow(r.bank.offers()[0])
				loans += 1
			if style in ["careful", "ordinary"]:
				if r.day_of_year() == Balance.FALL + 1:
					r.staff.pay_going_rate()
				if r.today.get("open", false):
					r.ticket = r.today.fair
			elif style == "greedy" and r.today.get("open", false):
				r.ticket = roundi(r.today.fair * 1.2)
			r.next_day()
		var l := r.last_season
		out.append({"lifts": r.lifts.size(), "skiers": l.visitors / maxi(1, l.days_open), "happy": l.happy, "fame": r.buzz, "mood": r.staff.lowest_mood(),
			"profit": l.profit, "cash": r.cash, "loans": loans, "over": r.over, "worst": l.worst})
		if r.over:
			break
	return out

static func line(w: Dictionary) -> String:
	return "%d lifts %d/day happy %d fame %d mood %d %s profit %.2fM cash %.2fM%s%s" % [w.lifts, w.skiers, w.happy, w.fame, w.mood, w.worst, w.profit / 1e6, w.cash / 1e6,
		" LOANS %d" % w.loans if w.loans else "", " BROKE" if w.over else ""]

static func summer(r: Resort, style: String) -> void:
	if style == "greedy":
		for k: String in r.staff.crews:
			r.staff.crews[k].pay = roundi(r.staff.rates[k] * 0.85)
		r.menu.food = 18
	var crowd := r.market * 1.6
	if style in ["careful", "ordinary"]:
		for b in r.buildings:
			if b.kind == "chalet" and b.level < 2 and crowd / r.lifts.size() > Balance.building(b).seats * Balance.SEATINGS:
				if spend(r, Balance.BUILDING_UPGRADES.chalet[b.level].cost):
					b.level += 1
		# A shop pays off once enough people come. A small hill doesn't need them all.
		var from := {"coffee": 300.0, "rental": 400.0, "help": 700.0, "school": 800.0, "gift": 1000.0, "pools": 1500.0}
		for k: String in from.keys() if style == "careful" else from.keys().slice(0, 3):
			if r.market > from[k]:
				shop(r, k, func() -> bool: return r.shop_room(k) < crowd)
	if style == "careful":
		shop(r, "housing", func() -> bool: return r.staff.beds_needed() > 20 and r.staff.beds() < r.staff.beds_needed())
	for b in r.buildings:
		if b.kind == "parking" and b.level < 3 and crowd * 1.3 / r.lifts.size() > Balance.building(b).skiers:
			if spend(r, Balance.BUILDING_UPGRADES.parking[b.level].cost):
				b.level += 1
	while r.lifts.size() < 24 and r.cash > hill_cost(r) * 1.05 + (150_000 if style in ["careful", "ordinary"] else 0):
		r.cash -= hill_cost(r)
		add_hill(r)
		r.refresh()
	r.refresh()

static func shop(r: Resort, kind: String, wants: Callable) -> void:
	while wants.call():
		var mine := r.shops.filter(func(s: Dictionary) -> bool: return s.kind == kind)
		if mine.is_empty() or mine.all(func(s: Dictionary) -> bool: return s.level == 2):
			if mine.size() >= 3 or not spend(r, Balance.SHOPS[kind].cost):
				return
			r.next_id += 1
			r.shops.append({"type": "shop", "kind": kind, "level": 0, "lot": r.shops.size(), "tiles": [], "name": kind, "id": 900_000 + r.next_id, "paid": 0})
		else:
			var s: Dictionary = mine.filter(func(x: Dictionary) -> bool: return x.level < 2)[0]
			if not spend(r, Balance.shop(s, s.level + 1).cost):
				return
			s.level += 1
		r.refresh()

static func spend(r: Resort, cost: int) -> bool:
	if r.cash < cost + 60_000:
		return false
	r.cash -= cost
	return true

static func kind_of(n: int) -> String:
	return "double" if n < 2 else "quad"

static func hill_cost(r: Resort) -> int:
	var spec: Dictionary = Balance.LIFTS[kind_of(r.lifts.size())]
	return int(spec.base + spec.per_ft * 2400 + RUN * 6 + Balance.BUILDINGS.chalet.cost + Balance.BUILDINGS.parking.cost + LAND * (1.0 + Balance.LAND_PER_PLOT * r.lifts.size()))

## A lift with six runs, a chalet and a parking lot.
static func add_hill(r: Resort) -> void:
	var i := r.lifts.size()
	var x := i * 900.0
	var id := i * 100 + 1
	r.lifts.append({"id": id, "type": "lift", "kind": kind_of(i), "name": "L%d" % i, "bottom": Vector2(x, 900), "top": Vector2(x, 660),
		"tiles": [], "length_ft": 2400, "drop_ft": 700, "enabled": true, "speed": "normal", "paid": 0})
	for k in 6 if i else 2:
		var out := Vector2(30.0 * (k - 3.0), 0)
		var path := RunShape.even(PackedVector2Array([Vector2(x, 660), Vector2(x, 760) + out, Vector2(x, 900)]), 4.0)
		r.runs.append({"id": id + 1 + k, "type": "run", "name": "R", "path": path, "tiles": [], "rating": ["green", "blue", "black"][k % 3], "steepest": 0.3, "rocky": 0.0, "needs": 24.0,
			"length_ft": int(RunShape.length(path) * 10), "drop_ft": 700, "depth": 0.0, "mean": 0.0, "sections": Resort._sections(path, 0.0),
			"surface": 0.7, "enabled": true, "care": "normal"})
	r.buildings.append({"id": id + 50, "type": "building", "kind": "chalet", "level": 0, "name": "Lodge", "tiles": [], "at": Vector2(x + 20, 900), "paid": 0})
	r.buildings.append({"id": id + 51, "type": "building", "kind": "parking", "level": 0, "name": "Lot", "tiles": [], "at": Vector2(x, 960), "fee": 0, "paid": 0})
