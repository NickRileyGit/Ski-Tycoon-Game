class_name LiftsPage
extends RefCounted
## The Lifts tab of the Office: how worn every lift is, and repairing them.

const TALLEST := 258.0       ## px for the list before it scrolls

static func fill(office: Office, into: VBoxContainer) -> void:
	var r := office.resort
	var care := r.lift_care
	if r.lifts.is_empty():
		into.add_child(office._label("You have no lifts yet. Once you do, this page shows how worn each one is.", 23, Look.INK, true))
		return
	var waiting := care.waiting()
	var price := care.service_all_price()
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	into.add_child(tiles)
	var average: float = r.lifts.reduce(func(n: float, l: Dictionary) -> float: return n + care.condition(l), 0.0) / r.lifts.size()
	tiles.add_child(office._tile("Average condition", "%d / 100" % average, LiftCare.condition_name(average).to_lower(), tone(average)))
	var shaky := r.lifts.filter(func(l: Dictionary) -> bool: return care.condition(l) < Balance.LIFT_SOUND).size()
	tiles.add_child(office._tile("Could break down", "%d of %d" % [shaky, r.lifts.size()], "lifts below %d" % int(Balance.LIFT_SOUND), Look.BAD if shaky else Look.INK))
	var broke: int = r.season.get("breakdowns", 0)
	tiles.add_child(office._tile("This winter", "%d breakdown%s" % [broke, "" if broke == 1 else "s"], "%s coins of care" % Resort.coins(r.season.costs.get("repairs", 0) + r.ahead.costs.get("repairs", 0)), Look.BAD if broke else Look.INK))
	var all := HBoxContainer.new()
	all.add_theme_constant_override("separation", 12)
	into.add_child(all)
	var note := office._label("A repair costs half again as much in winter, and closes the lift for %d days." % Balance.SERVICE_DAYS if r.in_season() else "Summer is the time to repair lifts. It takes %d days and nobody misses them." % Balance.SERVICE_DAYS, 21, Look.SOFT)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	all.add_child(note)
	var go := office._button("Repair all %d for %s" % [waiting.size(), Resort.coins(price)] if waiting.size() > 1 else "Repair all", func() -> void:
		care.service_all()
		office.open())
	go.disabled = waiting.size() < 2 or price > r.cash
	if not go.disabled:
		go.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	all.add_child(go)
	var lifts := r.lifts.duplicate()
	lifts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return care.condition(a) < care.condition(b))
	var tall := lifts.size() * 47.0 - 5.0
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(TALLEST, tall)
	var bar := 0.0
	if tall > TALLEST:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		bar = scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	const MID := HORIZONTAL_ALIGNMENT_CENTER
	into.add_child(Look.head_row([["Lift", 0], ["Age", 78], ["Repairs", 76, MID], ["Condition out of 100", 262], ["Break down if skipped", 180, MID], ["Next repair", 190, MID]], 12, 4, bar + 4))
	into.add_child(scroll)
	for l: Dictionary in lifts:
		list.add_child(_row(office, l))
	_switch(office, into, "Every summer", [[false, "I repair them"], [true, "Repair them for me"]], care.every_summer, func(v: Variant) -> void: care.every_summer = v)
	_switch(office, into, "When a lift breaks down", [["ask", "Stop and show me"], ["fix", "Just start repairs"]], care.orders, func(v: Variant) -> void: care.orders = v)
	into.add_child(office._label("Lifts wear faster when they are busy, run fast or get old, or when the lift crew is short of people. Each repair brings one back a bit less, until you upgrade or rebuild it. After a breakdown the crew gets a lift running, but only a repair puts it back in shape. \"Break down if skipped\" is the chance over a whole winter.", 20, Look.SOFT, true))

static func _row(office: Office, l: Dictionary) -> Control:
	var r := office.resort
	var care := r.lift_care
	var c := care.condition(l)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 42
	row.add_theme_constant_override("separation", 12)
	var name_ := _cell(office, l.name, 0)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_)
	row.add_child(_cell(office, "New" if care.age(l) < 1.0 else "%d year%s" % [int(care.age(l)), "" if int(care.age(l)) == 1 else "s"], 78, Look.SOFT))
	var times := _cell(office, str(care.repairs(l)), 76, Look.SOFT)
	times.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(times)
	var state := HBoxContainer.new()
	state.custom_minimum_size.x = 262
	state.add_theme_constant_override("separation", 10)
	var bar := CrewsPage.MoodBar.new(c, care.best(l), tone(c))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.x = 92
	state.add_child(bar)
	var job := care.job_on(l.id)
	var broken: bool = job.get("kind", "") == "broken"
	var days := "%d day%s" % [job.days_left, "" if job.days_left == 1 else "s"] if job else ""
	state.add_child(_cell(office, "Broken, %s" % days if broken else "%d, %s" % [int(c), LiftCare.condition_name(c).to_lower()], 0, Look.BAD if broken else tone(c)))
	row.add_child(state)
	var odds := care.winter_risk(l)
	var chance := _cell(office, "Hardly any" if odds < 0.05 else "%d%%" % mini(99, roundi(odds * 100.0)), 180, Look.BAD if odds >= 0.5 else Color("b06a00") if odds >= 0.05 else Look.GOOD)
	chance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(chance)
	if care.wants_service(l) or care.can_add_service(l):
		var b := office._button("To %d, %s" % [int(care.best(l)), Resort.coins(care.service_price(l))], func() -> void:
			if broken:
				care.add_service(l)
			else:
				care.service(l)
			office.open())
		b.custom_minimum_size.x = 190
		b.disabled = care.service_price(l) > r.cash
		row.add_child(b)
	else:
		var held: String = r.avalanches.holds(l) if r.avalanches.job_on(l.id) else ""
		var text := "Worn out, replace it" if l in care.worn_out() else "Not needed"
		if job:
			text = ("Full repair" if job.get("full", false) else "Patching it up") if broken else "Done in %s" % days
		elif held or r.projects.any(func(p: Dictionary) -> bool: return p.item == l):
			text = "Being worked on"
		var done := _cell(office, text, 190, Look.SOFT)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(done)
	return row

static func _cell(office: Office, text: String, wide: int, color := Look.INK) -> Label:
	var l := office._label(text, 23, color)
	l.custom_minimum_size.x = wide
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## A question with two answers. Also used by the Tickets tab.
static func _switch(office: Office, into: Container, text: String, options: Array, now: Variant, set_to: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	into.add_child(row)
	var ask := office._label(text, 24)
	ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ask)
	for o: Array in options:
		var b := office._button(o[1], func() -> void:
			set_to.call(o[0])
			office.open())
		b.toggle_mode = true
		b.set_pressed_no_signal(now == o[0])
		row.add_child(b)

static func tone(c: float) -> Color:
	return Look.GOOD if c >= Balance.LIFT_SOUND else Color("b06a00") if c >= Balance.LIFT_WARNS else Look.BAD
