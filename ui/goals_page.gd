class_name GoalsPage
extends RefCounted
## The Goals tab of the Office: this winter's goal, how past ones went, and everything you can achieve once.

const CLOSE_AFTER := 3.0     ## seconds the page stays up once a goal is picked

static func fill(office: Office, into: VBoxContainer) -> void:
	var r := office.resort
	var g := r.winter_goals
	var on := g.year == r.year() and g.offers.size() > 0 and (g.picked >= 0 or g.can_pick())
	var head := "Pick a goal for this winter" if g.can_pick() else "Your goal for the winter of year %d" % g.year if on else "Winter goals"
	into.add_child(office._label(head, 28))
	if on:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		into.add_child(row)
		for i in g.offers.size():
			row.add_child(_offer(office, g, i))
	else:
		into.add_child(office._label("Three goals are offered on %s each year, sized to your resort. Pick one before winter starts, and get paid for reaching it." % r.date_text(Balance.FALL), 21, Look.SOFT, true))
	if g.past:
		var grid := office._grid(3, into)
		Look.heads(grid, ["Past winter goals", "Result", "Paid"])
		var latest := g.past.slice(-3)
		latest.reverse()
		for p: Dictionary in latest:
			office._cells(grid, ["Year %d: %s" % [p.year, g.text(p)], "Reached" if p.won else "Missed", WinterGoals.prize(p) if p.won else ""], Look.GOOD if p.won else Look.INK)
	var done := Goals.LIST.filter(func(x: Dictionary) -> bool: return r.goals_done.has(x.id)).size()
	into.add_child(office._label("Achievements, %d of %d" % [done, Goals.LIST.size()], 28))
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 34)
	list.add_theme_constant_override("v_separation", 0)
	into.add_child(list)
	for i in 2:
		list.add_child(Look.head_row([["Achievement", 0], [Balance.TOKEN.many, 0]], 4))
	for x in Goals.LIST:
		var ok: bool = r.goals_done.has(x.id)
		var line := HBoxContainer.new()
		line.custom_minimum_size.x = 420
		var name_ := office._label(x.name, 20, Look.GOOD if ok else Look.INK)
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_)
		line.add_child(office._label("Done" if ok else "+%d" % x.tokens, 20, Look.GOOD if ok else Look.SOFT))
		list.add_child(line)
	into.add_child(office._label("Achievements pay %s, once each." % Balance.TOKEN.many, 20, Look.SOFT))

static func _offer(office: Office, g: WinterGoals, i: int) -> Control:
	var o := g.offers[i]
	var mine := g.picked == i
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color("fff6d6") if mine else Color("eef3fb"), Look.INK, 10))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if g.picked >= 0 and not mine:
		box.modulate.a = 0.45
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	box.add_child(col)
	col.add_child(office._label(WinterGoals.HARD[i], 20, [Look.GOOD, Color("2b6fdb"), Look.INK][i]))
	var what := office._label(g.text(o), 26, Look.INK, true)
	what.custom_minimum_size = Vector2(262, 60)
	what.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(what)
	col.add_child(office._label("Pays " + WinterGoals.prize(o), 22, Look.SOFT))
	if g.can_pick():
		var b := office._button("Pick this one", func() -> void:
			g.pick(i)
			office.open()
			office.close_soon(CLOSE_AFTER))
		b.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
		col.add_child(b)
	elif mine:
		col.add_child(CrewsPage.MoodBar.new(g.share(o) * 100.0, 100.0, Look.GOOD if g.done else Color("2b6fdb")))
		col.add_child(office._label(g.progress(o) if office.resort.in_season() or g.done else "Starts with the winter", 21, Look.GOOD if g.done else Look.INK))
	return box
