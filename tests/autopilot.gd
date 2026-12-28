class_name Autopilot
extends RefCounted
## Plays the game by the same rules a person has, so tests can check a whole season.

static func open_first_hill(r: Resort, plot: Vector2i, kind := "tow", second_run := true) -> String:
	var why := r.buy_plot(plot)
	if why:
		return "plot: " + why
	var lift := best_lift(r, plot, kind)
	if lift.is_empty():
		return "lift: no spot"
	why = r.build(lift)
	if why:
		return "lift: " + why
	var a: Vector2 = lift.item.bottom
	var b: Vector2 = lift.item.top
	why = r.build(draw_run(r, b, a, "gentle"))
	if why:
		return "run: " + why
	why = place(r, "chalet", a)
	if why:
		return "chalet: " + why
	why = place(r, "parking", a)
	if why:
		return "parking: " + why
	if second_run:
		why = "no second run"
		for reach: float in [45.0, 60.0, 30.0]:
			for s: float in [1.0, -1.0]:
				var side := (a - b).orthogonal().normalized() * reach * s
				var upper := draw_run(r, b, b.lerp(a, 0.55) + side, "steep")
				if not upper.ok:
					continue
				var lower := draw_run(r, upper.item.path[-1], a, "steady")
				if lower.ok and lower.cost + upper.cost <= r.cash:
					r.build(upper)
					return r.build(lower)
				why = lower.why
	return why

static func best_lift(r: Resort, plot: Vector2i, kind: String) -> Dictionary:
	var box := Rect2(Land.rect(plot).position * 8, Land.rect(plot).size * 8).grow(-24)
	var best := {}
	var score := 0.0
	for i in range(0, int(box.size.x), 40):
		for j in range(80, int(box.size.y), 40):
			for lean: float in [-0.4, 0.0, 0.4]:
				for long: float in [90.0, 145.0, 260.0]:
					var a := box.position + Vector2(i, j)
					var b := a + Vector2(lean, -1).normalized() * long
					if not box.has_point(b):
						continue
					var p := r.plan_lift(kind, a, b)
					if p.has("item") and p.item.drop_ft > score and (p.ok or p.cost < r.cash):
						score = p.item.drop_ft
						best = p
	return best

static func place(r: Resort, kind: String, near: Vector2) -> String:
	var why := "no room"
	for ring in range(3, 12):
		for k in 16:
			var p := r.plan_building(kind, near + Vector2.from_angle(k * TAU / 16.0) * ring * 8.0)
			if p.ok and p.closes.is_empty():
				return r.build(p)
			why = p.why
	return why

## Buys snowmakers until the first n runs are covered from top to bottom.
static func add_snowmakers(r: Resort, n: int) -> String:
	var runs := r.all_of("run")
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	for run: Dictionary in runs.slice(0, n):
		for i in range(10, run.path.size() + 12, 20):
			var k := mini(i, run.path.size() - 6)
			var side: Vector2 = (run.path[k + 1] - run.path[k]).orthogonal().normalized() * 9.0
			var why := "no room"
			for nudge: int in [0, -3, 3]:
				for s: float in [1.0, -1.0]:
					var p := r.plan_snowmaker(run.path[k + nudge] + side * s, run)
					if why:
						why = r.build(p) if p.ok else p.why
			if why:
				return why
			if r.share_covered(run) == 1.0:
				break
	return ""

static func run_days(r: Resort, n: int) -> void:
	for i in n:
		if r.over:
			return
		if r.today.get("open", false):
			r.ticket = r.today.fair
		if r.bank.is_asking():
			r.bank.borrow(r.bank.offers()[0])
		r.next_day()

static func draw_run(r: Resort, from: Vector2, to: Vector2, style: String) -> Dictionary:
	from = r.snap_run_end(from)
	to = r.snap_run_end(to)
	var path := RouteFinder.find(r.terrain, from, to, style, r.owns)
	return r.plan_run(path) if path.size() > 2 else {"ok": false, "why": "no way down"}
