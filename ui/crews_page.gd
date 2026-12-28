class_name CrewsPage
extends RefCounted
## The Crews tab of the Office: how many people each crew has, what they are paid and how they feel.

static func fill(office: Office, into: VBoxContainer) -> void:
	var r := office.resort
	var s := r.staff
	if s.total(s.needed) == 0:
		into.add_child(office._label("You have no crews yet. People are hired by themselves once you have a lift and a run.", 23, Look.INK, true))
		return
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	into.add_child(tiles)
	var gloom := s.gloom()
	tiles.add_child(office._tile("People", "%s of %s" % [Resort.coins(s.total(s.hired)), Resort.coins(s.total(s.needed))], "working, of those you need"))
	tiles.add_child(office._tile("Pay on a full day", Resort.coins(s.payroll()), "coins, on days you are open"))
	var beds := s.beds()
	var need := s.beds_needed()
	tiles.add_child(office._tile("Staff beds", "%s of %s" % [Resort.coins(beds), Resort.coins(need)] if need else "None needed", "The town has room" if need == 0 else "Everyone has a home" if beds >= need else "Build housing in the village" if r.day >= s.housing_from else "No complaints until year %d" % (s.housing_from / Balance.YEAR + 1), Look.BAD if beds < need and r.day >= s.housing_from else Look.INK))
	const MID := HORIZONTAL_ALIGNMENT_CENTER
	into.add_child(Look.head_row([["Crew", 0], ["People", 186, MID], ["Coins a day, each", 170, MID], ["Mood out of 100", 140]], 12, 5, 5))
	for k: String in s.crews:
		if s.needed(k) > 0:
			into.add_child(_row(office, s, k))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	into.add_child(foot)
	var fair: bool = s.crews.keys().all(func(k: String) -> bool: return s.crews[k].pay == s.rates[k])
	var level := office._button("Pay all the going rate", func() -> void:
		s.pay_going_rate()
		office.open())
	level.disabled = fair
	foot.add_child(level)
	var note := office._label("Skiers notice unhappy staff, and fewer come." if gloom > 0.05 else "Going rates change every %s. Happy crews come back with experience, so you need fewer people." % r.date_text(Balance.FALL), 21, Look.BAD if gloom > 0.05 else Look.SOFT)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(note)

static func _row(office: Office, s: Staff, k: String) -> Control:
	var c: Dictionary = s.crews[k]
	var trouble: bool = c.notice > 0 or s.on_strike(k)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color("fdeceb") if trouble else Color("eef3fb"), Look.BAD if trouble else Look.INK, 5))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(CrewPicture.new(k, c.mood, s.on_strike(k)))
	var who := _column(row, 0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(office._label(Balance.CREWS[k].name, 25))
	who.add_child(office._label(s.says(k), 20, Look.BAD if trouble else Look.SOFT))
	if s.cover(k) < 0.93:
		who.add_child(office._label(Balance.CREWS[k].short, 20, Look.BAD))
	var people := _column(row, 186)
	var hired := s.hired(k)
	people.add_child(_stepper(office, "%d" % c.want, func(by: int) -> void:
		s.set_want(k, c.want + by * maxi(1, roundi(c.want * 0.05)))
		office.open()))
	var auto := office._label("Hiring what's needed" if c.auto else "", 19, Look.SOFT)
	if c.want > hired:
		auto.text = "%d jobs nobody wants" % (c.want - hired) if c.want - hired > 1 else "1 job nobody wants"
		auto.add_theme_color_override("font_color", Look.BAD)
	elif not c.auto:
		auto.text = "needs %d" % s.needed(k)
		auto.add_theme_color_override("font_color", Look.BAD if c.want < s.needed(k) else Look.SOFT)
	auto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not c.auto and c.want != s.needed(k):
		people.add_child(_small_button(office, "Hire %d" % s.needed(k), func() -> void:
			s.set_auto(k, true)
			office.open()))
	else:
		people.add_child(auto)
	var pay := _column(row, 170)
	pay.add_child(_stepper(office, "%d" % c.pay, func(by: int) -> void:
		s.set_pay(k, c.pay + by * 5)
		office.open()))
	var gap := roundi((c.pay / float(s.rates[k]) - 1.0) * 100.0)
	var rate := office._label("going rate %d" % s.rates[k], 19, Look.BAD if gap <= -4 else Look.GOOD if gap >= 4 else Look.SOFT)
	rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if trouble:
		pay.add_child(_small_button(office, "Agree to %d" % s.demand(k), func() -> void:
			s.make_deal(k)
			office.open()))
	else:
		pay.add_child(rate)
	var feel := _column(row, 140)
	feel.add_child(office._label("%s, %d" % [Staff.mood_name(c.mood), floori(c.mood)], 23, _color(c.mood)))
	feel.add_child(MoodBar.new(c.mood, s.heading(k), _color(c.mood)))
	return box

static func _color(mood: float) -> Color:
	return Look.GOOD if mood >= 55.0 else Color("b06a00") if mood >= 45.0 else Look.BAD

static func _column(into: Container, wide: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = wide
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 1)
	into.add_child(col)
	return col

static func _small_button(office: Office, text: String, act: Callable) -> Button:
	var b := office._button(text, act)
	b.add_theme_font_size_override("font_size", 19)
	b.custom_minimum_size.y = 28
	b.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK, 2))
	return b

static func _stepper(office: Office, value: String, change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.add_child(office._button("-", change.bind(-1)))
	var l := office._label(value, 26)
	l.custom_minimum_size.x = 50
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(l)
	row.add_child(office._button("+", change.bind(1)))
	return row

## A bar from 0 to 100, with a mark for where it is heading or has to get to.
class MoodBar extends Control:
	var now := 0.0
	var later := 0.0
	var color := Look.GOOD

	func _init(now_: float, later_: float, color_: Color) -> void:
		color = color_
		now = now_
		later = later_
		custom_minimum_size = Vector2(140, 20)

	func _draw() -> void:
		draw_rect(Rect2(0, 3, size.x, 14), Look.INK)
		draw_rect(Rect2(3, 6, size.x - 6, 8), Color.WHITE)
		draw_rect(Rect2(3, 6, (size.x - 6) * now / 100.0, 8), color)
		var x := roundf(3 + (size.x - 6) * later / 100.0)
		draw_rect(Rect2(x - 3, 0, 6, 20), Look.INK)
		draw_rect(Rect2(x - 1, 2, 2, 16), Look.GOLD)
