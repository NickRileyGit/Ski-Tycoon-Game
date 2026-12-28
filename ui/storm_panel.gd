class_name StormPanel
extends Control
## The morning after a storm: which steep runs patrol clears, which stay closed and which open anyway.
## It covers the whole screen, and the game waits until you have decided.

const TALLEST := 258.0       ## px for the list before it scrolls
const WIDE := 880.0
const PICKS := {"clear": 104, "closed": 116, "open": 124}   ## px for each button

var resort: Resort
var _panel := PanelContainer.new()
var _rows := {}              ## run id -> {plan name: Button}
var _tiles := HBoxContainer.new()
var _limit := Label.new()
var _full := Label.new()

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(Look.INK, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	middle.add_child(_panel)

func ask(r: Resort) -> void:
	resort = r
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()
	_rows = {}
	_tiles = HBoxContainer.new()
	_tiles.add_theme_constant_override("separation", 10)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	_panel.add_child(col)
	var a := resort.avalanches
	var risky := a.at_risk()
	col.add_child(StormBanner.new({"snow": "Big storm overnight", "wind": "Strong wind overnight", "warm": "A sudden warm-up"}[a.why], _what_happened(risky.size())))
	_limit = _label("", 23)
	col.add_child(_limit)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var tall := risky.size() * 47.0 - 5.0
	scroll.custom_minimum_size = Vector2(WIDE, minf(TALLEST, tall))
	var bar := 0.0
	if tall > TALLEST:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
		bar = scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 5)
	col.add_child(table)
	var heads := [["Run", 0], ["Length", 86], ["Avalanche danger", 146]]
	if a.gear.forecaster:
		heads.append(["Chance", 70])
	table.add_child(Look.head_row(heads + [["What to do with it", PICKS.clear + PICKS.closed + PICKS.open + 16]], 8, 0, bar))
	table.add_child(scroll)
	for run: Dictionary in risky:
		list.add_child(_row(run))
	col.add_child(_label(_scale(), 21, Look.SOFT))
	col.add_child(_tiles)
	_full = _label("", 21, Look.SOFT)
	col.add_child(_full)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	col.add_child(foot)
	var go := _button("Open for the day", _done)
	go.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	foot.add_child(go)
	foot.add_child(_button("Patrol's advice", func() -> void:
		a.set_plans(a.advice())
		_update()))
	foot.add_child(_button("Open everything", func() -> void:
		var all := {}
		for id: int in a.plans:
			all[id] = "open"
		a.set_plans(all)
		_update()))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	foot.add_child(_button("Let patrol decide from now on", func() -> void:
		a.orders = "safe"
		a.set_plans(a.advice())
		_done()))
	_update()
	move_to_front()
	visible = true

func _done() -> void:
	resort.avalanches.settle()
	visible = false
	resort.changed.emit()

func _what_happened(n: int) -> String:
	var w := resort.weather.today()
	var deep := roundi(Resort.falls_at(resort.top_height(), w).snow)
	var runs := "%d black run%s could have an avalanche." % [n, "" if n == 1 else "s"]
	match resort.avalanches.why:
		"wind": return "%d mph wind piled snow onto steep slopes. %s" % [w.wind, runs]
		"warm": return "The snow is getting heavy and loose. " + runs
	return "%d in of new snow up high. %s" % [deep, runs]

func _row(run: Dictionary) -> Control:
	var a := resort.avalanches
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_ := _label(run.name, 24)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_)
	row.add_child(_column("%s ft" % Resort.coins(run.length_ft), 86, Look.SOFT))
	var d := a.danger(run)
	row.add_child(_column(Avalanches.danger_name(d), 146, tone(d)))
	if a.gear.forecaster:
		row.add_child(_column(odds(a.chance(run)), 70, tone(d)))
	var picks := {}
	for plan: String in Avalanches.PLANS:
		var b := _button(Avalanches.PLANS[plan], func() -> void:
			a.set_plan(run.id, plan)
			_update())
		b.toggle_mode = true
		b.custom_minimum_size.x = PICKS[plan]
		picks[plan] = b
		row.add_child(b)
	_rows[run.id] = picks
	return row

## What the danger words mean, in chances.
func _scale() -> String:
	var steps := Balance.DANGERS
	var parts := []
	for i in steps.size():
		var least := resort.avalanches.chance_at(steps[i][0])
		var most := resort.avalanches.chance_at(steps[i + 1][0] if i + 1 < steps.size() else Balance.WORST)
		parts.append("%s %d to %s" % [steps[i][1], maxi(1, roundi(least * 100.0)), odds(most)])
	return "Chance of an avalanche today if you open a run anyway: %s." % ", ".join(parts)

func _update() -> void:
	var a := resort.avalanches
	var left := a.capacity() - a.count("clear")
	for id: int in _rows:
		for plan: String in _rows[id]:
			var b: Button = _rows[id][plan]
			b.set_pressed_no_signal(a.plans[id] == plan)
			b.disabled = plan == "clear" and left <= 0 and a.plans[id] != "clear"
	_limit.text = "Patrol can clear %d run%s this morning. %s" % [a.capacity(), "" if a.capacity() == 1 else "s", "You have picked them all." if left <= 0 else "Pick %d more if you like." % left]
	for c in _tiles.get_children():
		_tiles.remove_child(c)
		c.queue_free()
	var t := resort.today
	var open: bool = t.get("open", false)
	_tile("Skiers today", Resort.coins(t.visitors) if open else "Closed")
	_tile("Happiness", "%d / 100" % t.happy if open else "-")
	_tile("Runs open today", "%d of %d" % [resort.net.open_runs.size(), resort.runs.size()])
	var risk := a.total_chance()
	_tile("Chance of an avalanche", "None" if risk <= 0.0 else odds(risk) if a.gear.forecaster else "Small" if risk < 0.05 else "Serious" if risk < 0.15 else "Very high", Look.GOOD if risk <= 0.0 else Color("b06a00") if risk < 0.05 else Look.BAD)
	_full.text = "Cleared runs are safe but open late in the morning. Closed ones get their turn tomorrow."
	if a.count("open"):
		_full.text = "An avalanche buries the run for days, can damage a lift and costs reputation. Skiers can get hurt, but everyone gets better."

static func odds(x: float) -> String:
	return "%d%%" % maxi(1, roundi(x * 100.0))

static func tone(d: float) -> Color:
	return Look.INK if d < Balance.RISKY else Color("b06a00") if d < Balance.DANGERS[1][0] else Look.BAD

func _tile(name_: String, value: String, color := Look.INK) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Look.box(Color("eef3fb"), Look.INK, 8))
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	box.add_child(col)
	col.add_child(_label(name_, 20, Look.SOFT))
	col.add_child(_label(value, 30, color))
	_tiles.add_child(box)

func _column(text: String, wide: int, color: Color) -> Label:
	var l := _label(text, 22, color)
	l.custom_minimum_size.x = wide
	return l

func _label(text: String, font_size: int, color := Look.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func _button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 42
	b.pressed.connect(act)
	return b
