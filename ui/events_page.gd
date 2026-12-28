class_name EventsPage
extends RefCounted
## The Events tab of the Office: the ladder of events, and for one of them what you need, who you are up against,
## what the committee hints at, and how the last vote went.

const WIDE := 916.0                ## what fits in the Office when this tab is open

static var picked := ""           ## the event showing. Empty for the one to aim at now
static var show_vote := false     ## its last vote instead of the next one

static func fill(office: Office, body: VBoxContainer) -> void:
	# Set closer together than the other tabs, so it all fits above the build buttons.
	var into := _column(body)
	into.add_theme_constant_override("separation", 6)
	var events: Dictionary = office.resort.events
	var e: Contest = events[picked if picked else aim(events)]
	_ladder(office, into, events, e)
	if show_vote and e.results:
		_vote(office, into, e, e.results[-1])
		return
	var n := e.next_vote()
	var in_race := e.has_applied()
	var often: String = "every year" if e.spec.every == 1 else "every %d years" % e.spec.every
	var note := "The committee votes on %s, year %d, and then %s. Bids close on %s." % [office.resort.date_text(e.spec.vote), e.vote_year(n), often, office.resort.date_text(e.spec.closes)]
	if e.is_on():
		note = "It's here, at your resort, until %s!" % office.resort.date_text(e.spec.days[1])
	elif e.is_host():
		note = "You host from %s." % e.dates(e.host_year)
	elif in_race:
		note = "Your bid is in. The committee votes on %s, year %d." % [office.resort.date_text(e.spec.vote), e.vote_year(n)]
	into.add_child(EventsBanner.new("Host " + e.title(), note))
	var mine := e.measure()
	if in_race:
		_race(office, into, e, mine)
	else:
		_list(office, into, e, mine)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 30)
	into.add_child(halves)
	var m := e.mood(n)
	var said := _column(halves)
	said.add_child(_text(office, "Overheard at the committee", Look.INK, 23))
	for k: String in m.cares:
		said.add_child(_text(office, Contest.WORDS[k].cares))
	said.add_child(_text(office, Contest.WORDS[m.relaxed].relaxed))
	var side := _column(halves)
	if in_race:
		var s := e.standing()
		side.add_child(_text(office, "What they say about you", Look.INK, 23))
		side.add_child(_text(office, s.word, Look.GOOD if s.gap >= 1.5 else Look.INK if s.gap >= -10.0 else Look.BAD))
		for part: String in ["praise", "doubt"]:
			if s[part]:
				side.add_child(_text(office, Contest.WORDS[s[part]][part]))
		side.add_child(_text(office, "Top rival, %s: %s" % [s.leader.name, s.leader.about]))
	else:
		side.add_child(_text(office, "How it works", Look.INK, 23))
		side.add_child(_text(office, "Get everything on the list to apply. Then you see your rivals, and can keep building until the vote. One weak spot drags down the whole bid."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	if e.is_host():
		row.add_child(office._label(e.can_apply(), 21, Look.SOFT))
	elif not in_race:
		var why := e.can_apply()
		var b := office._button("Apply for %s coins" % Resort.coins(e.spec.cost), func() -> void:
			e.apply()
			picked = e.key
			office.open())
		b.disabled = why != ""
		row.add_child(b)
		if why:
			row.add_child(office._label(why, 21, Look.SOFT))
	if e.results and e.is_unlocked():
		var last: Dictionary = e.results[-1]
		if last.bid:
			row.add_child(office._button("See the last vote", func() -> void:
				picked = e.key
				show_vote = true
				office.open()))
		else:
			row.add_child(office._label("Last vote: %s." % Contest.place(last.bids[0]), 21, Look.SOFT))
	if e.times_won():
		row.add_child(office._label("Won %s" % ("once" if e.times_won() == 1 else "%d times" % e.times_won()), 21, Look.GOOD))
	if row.get_child_count():
		into.add_child(row)
	else:
		row.free()

## The event to work on now: one you host or bid for, or else the highest one that is open.
static func aim(events: Dictionary) -> String:
	var out := ""
	for k: String in events:
		if events[k].is_unlocked():
			out = k
	for k: String in events:
		if events[k].is_host() or events[k].has_applied():
			out = k
	return out

## One button for each event, from the bottom up. Locked ones can be looked at too.
static func _ladder(office: Office, into: Container, events: Dictionary, now: Contest) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	into.add_child(row)
	var i := 0
	for k: String in events:
		var e: Contest = events[k]
		i += 1
		var b := office._button("%d. %s\n%s" % [i, e.spec.short, e.status()], func() -> void:
			picked = k
			show_vote = false
			office.open())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 180
		b.add_theme_font_size_override("font_size", 21)
		b.toggle_mode = true
		b.set_pressed_no_signal(e == now)
		if not e.is_unlocked() and e != now:
			b.add_theme_stylebox_override("normal", Look.box(Color("d5dae8"), Look.INK))
			b.add_theme_color_override("font_color", Look.SOFT)
		row.add_child(b)

## Before you apply: what you have against what you need.
static func _list(office: Office, into: Container, e: Contest, mine: Dictionary) -> void:
	var grid := office._grid(4, into)
	Look.heads(grid, ["What you need to apply", "You have", "You need", "Status"])
	for k: String in e.spec.needs:
		var ok: bool = mine[k] >= e.least(k)
		office._cells(grid, [Balance.MEASURES[k].name, amount(k, mine[k]), amount(k, e.least(k)), "Ready" if ok else "Not yet"], Look.GOOD if ok else Look.INK)

## After you apply: every bid side by side. The best in each line is green.
static func _race(office: Office, into: Container, e: Contest, mine: Dictionary) -> void:
	var rivals := e.rivals()
	var grid := office._grid(2 + rivals.size(), into)
	grid.add_theme_constant_override("h_separation", 24)
	Look.heads(grid, ["What counts", "You"] + rivals.map(func(x: Dictionary) -> String: return x.name))
	if rivals.any(func(x: Dictionary) -> bool: return x.country != ""):
		office._cells(grid, ["", ""] + rivals.map(func(x: Dictionary) -> String: return x.country), Look.SOFT)
	for k: String in e.spec.needs:
		var row := [mine[k]] + rivals.map(func(x: Dictionary) -> int: return x.has[k])
		office._cells(grid, [Balance.MEASURES[k].name], Look.SOFT)
		for v: int in row:
			var l := office._label(amount(k, v), 21, Look.GOOD if v == row.max() else Look.INK)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(l)

## The night of the vote.
static func _vote(office: Office, into: Container, e: Contest, r: Dictionary) -> void:
	var names: Array = r.bids.map(func(b: Dictionary) -> String: return b.name)
	var title: String = "You won the %s!" % e.spec.name if r.won else "%s wins the vote" % r.winner
	var note := "You host from %s." % e.dates(r.held) if r.won else "The year %d %s go to %s." % [r.held, e.spec.name, r.bids[0].country if r.bids[0].country else r.winner]
	into.add_child(EventsBanner.new(title, note, names.slice(0, 3)))
	into.add_child(office._label("How the committee voted", 23))
	var grid := office._grid(3, into)
	Look.heads(grid, ["Resort", "Share of the votes", "Votes"])
	grid.get_child(1).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT     # Like the bars.
	for b: Dictionary in r.bids:
		var color := Look.GOOD if b.you else Look.INK
		grid.add_child(office._label("Your resort" if b.you else Contest.place(b), 21, color))
		var bar := ColorRect.new()
		bar.color = Look.GOOD if b.you else Color("2b6fdb")
		bar.custom_minimum_size = Vector2(maxf(3.0, 560.0 * b.votes / float(Balance.COMMITTEE)), 18)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		var votes := office._label(str(b.votes), 21, color)
		votes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(votes)
	if r.bid:
		into.add_child(office._label("What they said about you", 23))
		into.add_child(office._label(" ".join(["praise", "doubt"].filter(func(p: String) -> bool: return r[p] != "").map(func(p: String) -> String: return Contest.WORDS[r[p]][p])), 21, Look.SOFT, true))
	if r.won:
		var up := e._after()
		into.add_child(office._label("Expect %d%% more skiers while it lasts, %s coins a day from the organizers, and a bigger crowd afterwards.%s" % [roundi(e.spec.crowd * 100.0 - 100.0), Resort.coins(e.spec.pay),
			" When it is over, you can bid for %s." % up.title() if up and not up.is_unlocked() else ""], 21, Look.SOFT, true))
	else:
		into.add_child(office._label("The committee votes again in year %d. It will want different things, and there will be other rivals." % e.vote_year(r.vote + 1), 21, Look.SOFT, true))
	var ahead := office._button("Look ahead to the next vote", func() -> void:
		picked = e.key
		show_vote = false
		office.open())
	ahead.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	into.add_child(ahead)

static func amount(k: String, v: int) -> String:
	return Resort.coins(v) + Balance.MEASURES[k].get("unit", "")

static func _column(into: Container) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	into.add_child(col)
	return col

static func _text(office: Office, text: String, color := Look.SOFT, font_size := 21) -> Label:
	var l := office._label(text, font_size, color, true)
	l.custom_minimum_size.x = (WIDE - 30.0) / 2.0
	return l
