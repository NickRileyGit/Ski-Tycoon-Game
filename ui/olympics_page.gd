class_name OlympicsPage
extends RefCounted
## The Olympics tab of the Office: what you need, who you are up against, what the committee hints at,
## and how the last vote went.

static var show_vote := false     ## the last vote instead of the next one

static func fill(office: Office, body: VBoxContainer) -> void:
	# Set closer together than the other tabs, so it all fits above the build buttons.
	var into := _column(body)
	into.add_theme_constant_override("separation", 6)
	var o := office.resort.olympics
	if show_vote and o.results:
		_vote(office, into, o, o.results[-1])
		return
	var n := o.next_vote()
	var in_race := o.has_applied()
	var note := "The committee votes on Mar 1, year %d. Bids close on Feb 1." % o.vote_year(n)
	if o.is_games_day():
		note = "The Games are here, at your resort!"
	elif o.is_host():
		note = "You host the Games from Feb 6 to Feb 22, year %d." % o.host_year
	elif in_race:
		note = "Your bid is in. The committee votes on Mar 1, year %d." % o.vote_year(n)
	into.add_child(OlympicsBanner.new("Host the " + Olympics.NAME, note))
	var mine := o.measure()
	if in_race:
		_race(office, into, o, mine)
	else:
		_list(office, into, o, mine)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 30)
	into.add_child(halves)
	var m := o.mood(n)
	var said := _column(halves)
	said.add_child(_text(office, "Overheard at the committee", Look.INK, 23))
	for k: String in m.cares:
		said.add_child(_text(office, Olympics.WORDS[k].cares))
	said.add_child(_text(office, Olympics.WORDS[m.relaxed].relaxed))
	var side := _column(halves)
	if in_race:
		var s := o.standing()
		side.add_child(_text(office, "What they say about you", Look.INK, 23))
		side.add_child(_text(office, s.word, Look.GOOD if s.gap >= 1.5 else Look.INK if s.gap >= -10.0 else Look.BAD))
		for part: String in ["praise", "doubt"]:
			if s[part]:
				side.add_child(_text(office, Olympics.WORDS[s[part]][part]))
		side.add_child(_text(office, "Your toughest rival, %s: %s" % [s.leader.name, s.leader.about]))
	else:
		side.add_child(_text(office, "How it works", Look.INK, 23))
		side.add_child(_text(office, "Meet everything on the list to apply. Then you see your rivals, and can keep building until the vote. The minimum gets you in, but it won't win: the committee compares everything, and one weak spot drags down the whole bid."))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	into.add_child(row)
	if o.is_host():
		row.add_child(office._label(o.can_apply(), 21, Look.SOFT))
	elif not in_race:
		var why := o.can_apply()
		var b := office._button("Apply for %s coins" % Resort.coins(Balance.BID_COST), func() -> void:
			o.apply()
			office.open())
		b.disabled = why != ""
		row.add_child(b)
		if why:
			row.add_child(office._label(why, 21, Look.SOFT))
	if o.results:
		var last: Dictionary = o.results[-1]
		if last.bid:
			row.add_child(office._button("See the last vote", func() -> void:
				show_vote = true
				office.open()))
		else:
			row.add_child(office._label("Last vote: %s, %s." % [last.winner, last.bids[0].country], 21, Look.SOFT))
	if o.times_won():
		row.add_child(office._label("Won %s" % ("once" if o.times_won() == 1 else "%d times" % o.times_won()), 21, Look.GOOD))

## Before you apply: what you have against what you need.
static func _list(office: Office, into: Container, o: Olympics, mine: Dictionary) -> void:
	var grid := office._grid(4, into)
	office._cells(grid, ["What you need to apply", "You have", "You need", ""], Look.SOFT)
	for k: String in Olympics.criteria():
		var ok: bool = mine[k] >= Balance.OLYMPICS[k].least
		office._cells(grid, [Balance.OLYMPICS[k].name, amount(k, mine[k]), amount(k, Balance.OLYMPICS[k].least), "Ready" if ok else "Not yet"], Look.GOOD if ok else Look.INK)

## After you apply: every bid side by side. The best in each line is green.
static func _race(office: Office, into: Container, o: Olympics, mine: Dictionary) -> void:
	var rivals := o.rivals()
	var grid := office._grid(2 + rivals.size(), into)
	grid.add_theme_constant_override("h_separation", 16)
	office._cells(grid, ["", "You"] + rivals.map(func(x: Dictionary) -> String: return x.name))
	office._cells(grid, ["", ""] + rivals.map(func(x: Dictionary) -> String: return x.country), Look.SOFT)
	for k: String in Olympics.criteria():
		var row := [mine[k]] + rivals.map(func(x: Dictionary) -> int: return x.has[k])
		office._cells(grid, [Balance.OLYMPICS[k].name], Look.SOFT)
		for v: int in row:
			var l := office._label(amount(k, v), 21, Look.GOOD if v == row.max() else Look.INK)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(l)

## The night of the vote.
static func _vote(office: Office, into: Container, o: Olympics, r: Dictionary) -> void:
	var names: Array = r.bids.map(func(b: Dictionary) -> String: return b.name)
	var title: String = "You won the %s!" % Olympics.NAME if r.won else "%s wins the vote" % r.winner
	into.add_child(OlympicsBanner.new(title, "You host the Games from Feb 6 to Feb 22, year %d." % (r.year + 1) if r.won else "The year %d %s go to %s." % [r.year + 1, Olympics.NAME, r.bids[0].country], names.slice(0, 3)))
	into.add_child(office._label("How the committee voted", 23))
	var grid := office._grid(3, into)
	for b: Dictionary in r.bids:
		var color := Look.GOOD if b.you else Look.INK
		grid.add_child(office._label("Your resort" if b.you else "%s, %s" % [b.name, b.country], 21, color))
		var bar := ColorRect.new()
		bar.color = Look.GOOD if b.you else Color("2b6fdb")
		bar.custom_minimum_size = Vector2(maxf(3.0, 440.0 * b.votes / float(Balance.COMMITTEE)), 18)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		grid.add_child(office._label("%d vote%s" % [b.votes, "" if b.votes == 1 else "s"], 21, color))
	if r.bid:
		into.add_child(office._label("What they said about you", 23))
		into.add_child(office._label(" ".join(["praise", "doubt"].filter(func(p: String) -> bool: return r[p] != "").map(func(p: String) -> String: return Olympics.WORDS[r[p]][p])), 21, Look.SOFT, true))
	if r.won:
		into.add_child(office._label("Expect half as many skiers again during the Games, %s coins a day from the organizers, and a bigger crowd for good afterwards." % Resort.coins(Balance.GAMES_PAY), 21, Look.SOFT, true))
	else:
		into.add_child(office._label("The committee votes again in year %d. It will want different things, and there will be other rivals." % o.vote_year(r.vote + 1), 21, Look.SOFT, true))
	var ahead := office._button("Look ahead to the next vote", func() -> void:
		show_vote = false
		office.open())
	ahead.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	into.add_child(ahead)

static func amount(k: String, v: int) -> String:
	return Resort.coins(v) + Balance.OLYMPICS[k].get("unit", "")

static func _column(into: Container) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	into.add_child(col)
	return col

static func _text(office: Office, text: String, color := Look.SOFT, font_size := 21) -> Label:
	var l := office._label(text, font_size, color, true)
	l.custom_minimum_size.x = 375
	return l
