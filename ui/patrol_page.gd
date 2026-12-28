class_name PatrolPage
extends RefCounted
## The Patrol tab of the Office: avalanche danger, what patrol can do about it, and who decides after a storm.

static func fill(office: Office, into: VBoxContainer) -> void:
	var r := office.resort
	var a := r.avalanches
	var steep := r.runs.filter(Avalanches.can_slide)
	if steep.is_empty():
		into.add_child(office._label("Avalanches only happen on black runs, and you have none yet. Once you do, patrol has to deal with the snow on them after every big storm.", 23, Look.INK, true))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	into.add_child(tiles)
	var worst: float = steep.reduce(func(d: float, run: Dictionary) -> float: return maxf(d, a.danger(run)), 0.0)
	tiles.add_child(office._tile("Avalanche danger", Avalanches.danger_name(worst), "on your %d black run%s" % [steep.size(), "" if steep.size() == 1 else "s"], StormPanel.tone(worst)))
	tiles.add_child(office._tile("Patrol can clear", "%d run%s" % [a.capacity(), "" if a.capacity() == 1 else "s"], "a morning"))
	var t: Dictionary = r.season.get("avalanches", {"storms": 0, "slides": 0, "hurt": 0})
	tiles.add_child(office._tile("This winter", "%d avalanche%s" % [t.slides, "" if t.slides == 1 else "s"], "after %d risky morning%s" % [t.storms, "" if t.storms == 1 else "s"], Look.BAD if t.slides else Look.INK))
	tiles.add_child(office._tile("In a row", str(a.clean), "risky mornings, no avalanche"))
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 8)
	into.add_child(who)
	var ask := office._label("After a storm", 24)
	ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(ask)
	for o: Array in [["ask", "Ask me what opens"], ["safe", "Let patrol decide"]]:
		var b := office._button(o[1], func() -> void:
			a.orders = o[0]
			office.open())
		b.toggle_mode = true
		b.set_pressed_no_signal(a.orders == o[0])
		who.add_child(b)
	into.add_child(office._label("Patrol never takes a risk. It clears what it can, longest runs first, and keeps the rest closed. It also decides while you skip ahead, and on the first and last day of an event.", 20, Look.SOFT, true))
	for k: String in Balance.GEAR:
		into.add_child(_gear(office, a, k))
	var busy := r.runs.filter(func(run: Dictionary) -> bool: return a.is_risky(run) or a.job_on(run.id).size() > 0)
	busy.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return a.danger(x) > a.danger(y))
	var more := ""
	if busy and r.in_season():
		var grid := office._grid(3, into)
		Look.heads(grid, ["Run", "Avalanche danger", "Today"])
		for run: Dictionary in busy.slice(0, 3):
			var state: String = r.net.problems.get(run.id, "Open")
			if a.is_late(run.id):
				state = "Cleared this morning"
			elif a.plans.get(run.id, "") == "open" and state == "Open":
				state = "Open, not cleared"
			office._cells(grid, [run.name, "Safe now" if a.is_late(run.id) else Avalanches.danger_name(a.danger(run)), state])
		if busy.size() > 3:
			more = "And %d more. " % (busy.size() - 3)
	into.add_child(office._label(more + "Patrol clears one more run for every %d people in the patrol crew. Extra people help, under Crews." % int(Balance.PATROL_PER_RUN), 20, Look.SOFT))

static func _gear(office: Office, a: Avalanches, k: String) -> Control:
	var spec: Dictionary = Balance.GEAR[k]
	var step := a.next_step(k)
	var job := a.gear_job(k)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color("eef3fb"), Look.INK, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var have: int = a.gear[k]
	col.add_child(office._label(spec.name + (", step %d of %d" % [have, spec.steps.size()] if have and spec.steps.size() > 1 else ", working for you" if have else ""), 25))
	var about := office._label(spec.about, 20, Look.SOFT, true)
	about.custom_minimum_size.x = 540
	col.add_child(about)
	var b: Button
	if job:
		col.add_child(office._label("Ready in %d days" % job.days_left, 20, Look.GOOD))
		var price := a.rush_price(job)
		b = office._button("Finish now, %s" % Balance.tokens(price), func() -> void:
			a.rush(job)
			office.open())
		b.disabled = price > a.resort.tokens
	elif step:
		b = office._button("%s for %s" % ["Hire them" if k == "forecaster" else "Upgrade" if have else "Buy", Resort.coins(step.cost)], func() -> void:
			a.buy(k)
			office.open())
		b.disabled = step.cost > a.resort.cash
		col.add_child(office._label("%s coins a day in winter, ready in %d days" % [Resort.coins(step.daily), step.days], 20, Look.SOFT))
	if b:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	return box
