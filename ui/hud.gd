class_name GameHud
extends CanvasLayer
## Money bar on top, seven buttons along the bottom, and one card at the side for details.

signal tool_picked(tool: String)
signal build_pressed
signal speed_picked(speed: int)
signal ratings_toggled(on: bool)
signal card_closed
signal village_pressed
signal tool_hovered(tool: String)   ## empty when the pointer leaves

var root := Control.new()
var money := Button.new()
var date := Label.new()
var sky := Button.new()
var guests := Button.new()
var snow := Button.new()
var fame := Button.new()
var bottom_bar := PanelContainer.new()
var hint := Label.new()
var hint_box := PanelContainer.new()
var skip := Button.new()
var finish := Button.new()              ## ends a spring season early
var done := Button.new()                ## puts away the tool in use
var menu := Button.new()
var ratings := Button.new()
var slopes := Button.new()              ## see SlopeView
var land := Button.new()
var build_button := Button.new()
var build := BuildPanel.new()
var speeds := {}
var card := PanelContainer.new()
var card_title := Label.new()
var card_body := VBoxContainer.new()
var card_buttons := HFlowContainer.new()
var toast := Label.new()
var toast_box := PanelContainer.new()
var facts := PanelContainer.new()       ## price and limits, beside what you point at
var facts_body := VBoxContainer.new()
var notices := Notices.new()            ## skiers complaining, at the top right
var tip := PanelContainer.new()         ## follows the pointer while you draw
var tip_text := Label.new()
var office_button := Button.new()
var village := Button.new()
var office := Office.new()
var country_picker := CountryPicker.new()
var resorts := ResortsPanel.new()
var tutorial := Tutorial.new()
var storm := StormPanel.new()
var loan := LoanPanel.new()
var _details_open := false
var _toast_left := 0.0

func _ready() -> void:
	layer = 10
	root.theme = Look.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_top()
	_build_bottom()
	_build_card()
	_build_toast()
	_build_extras()

func _build_top() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Look.bar())
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	money.add_theme_font_size_override("font_size", 30)
	date.add_theme_color_override("font_color", Color.WHITE)
	date.custom_minimum_size.x = 176
	for b: Control in [money, date, sky, snow, guests, fame]:
		row.add_child(b)
		if b is Button:
			b.focus_mode = Control.FOCUS_NONE
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var group := ButtonGroup.new()
	for s: Array in [[0, "Pause"], [1, "1x"], [2, "2x"], [4, "4x"], [8, "8x"]]:
		var b := button(s[1], func() -> void: speed_picked.emit(s[0]))
		b.toggle_mode = true
		b.button_group = group
		speeds[s[0]] = b
		row.add_child(b)
	hint_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint_box.position = Vector2(12, 66)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 12)
	hint_box.add_child(hint_row)
	hint_row.add_child(hint)
	hint_row.add_child(skip)
	hint_row.add_child(finish)
	hint_row.add_child(done)
	done.focus_mode = Control.FOCUS_NONE
	done.text = "Done"
	finish.focus_mode = Control.FOCUS_NONE
	finish.text = "Close for summer"
	skip.focus_mode = Control.FOCUS_NONE
	skip.text = "Skip to opening day"
	root.add_child(hint_box)

func _build_bottom() -> void:
	var bar := bottom_bar
	bar.add_theme_stylebox_override("panel", Look.bar())
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	land.text = "Buy land"
	land.toggle_mode = true
	land.pressed.connect(func() -> void: tool_picked.emit("land"))
	land.mouse_entered.connect(func() -> void: tool_hovered.emit("land"))
	land.mouse_exited.connect(func() -> void: tool_hovered.emit(""))
	build_button.text = "Build"
	build_button.toggle_mode = true
	build_button.pressed.connect(func() -> void: build_pressed.emit())
	village.pressed.connect(func() -> void: village_pressed.emit())
	office_button.text = "Office"
	ratings.text = "Run difficulty"
	ratings.toggle_mode = true
	ratings.toggled.connect(func(on: bool) -> void: ratings_toggled.emit(on))
	menu.text = "Menu"
	slopes.text = "Slope difficulty"
	slopes.toggle_mode = true
	for c: Control in [land, build_button, village, gap, office_button, ratings, slopes, menu]:
		row.add_child(c)
		if c is Button:
			c.focus_mode = Control.FOCUS_NONE
			c.custom_minimum_size = Vector2(84, 42)
	inside(false)
	build.picked.connect(func(t: String) -> void: tool_picked.emit(t))
	build.hovered.connect(func(t: String) -> void: tool_hovered.emit(t))

## Land and the two difficulty buttons are only for the mountain, not inside the village or a terrain park.
func inside(on: bool) -> void:
	land.visible = not on
	ratings.visible = not on
	slopes.visible = not on
	village.text = "Back to mountain" if on else "Village"
	if on:
		village.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	else:
		village.remove_theme_stylebox_override("normal")

## Opens the list of what can be built, right above its button.
func open_build(where: String, cash: int, has_village: bool, park := {}) -> void:
	build.open(where, cash, has_village, park)
	build.position = Vector2(maxf(8.0, build_button.global_position.x), bottom_bar.global_position.y - build.size.y - 8.0)

func _build_card() -> void:
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.offset_right = -76
	card.offset_left = -76
	card.custom_minimum_size.x = 330
	card.visible = false
	root.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var head := HBoxContainer.new()
	card_title.add_theme_font_size_override("font_size", 30)
	card_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(card_title)
	head.add_child(button("X", close_card))
	col.add_child(head)
	card_body.add_theme_constant_override("separation", 3)
	col.add_child(card_body)
	card_buttons.add_theme_constant_override("h_separation", 8)
	card_buttons.add_theme_constant_override("v_separation", 8)
	col.add_child(card_buttons)

func _build_toast() -> void:
	toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.offset_top = -76
	toast_box.offset_bottom = -76
	toast_box.add_theme_stylebox_override("panel", Look.box(Look.GOLD, Look.INK, 10))
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.add_child(toast)
	toast_box.visible = false
	root.add_child(toast_box)

func _process(dt: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= dt
		toast_box.visible = _toast_left > 0.0

func say(text: String) -> void:
	toast.text = text
	toast_box.visible = true
	toast_box.reset_size()
	_toast_left = 3.5

func button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 42)
	b.pressed.connect(act)
	return b

## rows: a String for a sentence, or [label, value, colour].
## details: more rows, folded away until asked for.
func show_card(title: String, rows: Array, buttons: Array = [], details: Array = []) -> void:
	card_title.text = title
	for c in card_body.get_children() + card_buttons.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()
	for r: Variant in rows:
		card_body.add_child(_row(r))
	if details:
		var fold := VBoxContainer.new()
		fold.visible = _details_open
		for r: Variant in details:
			fold.add_child(_row(r, true))
		var more := button("Details", func() -> void: pass)
		more.toggle_mode = true
		more.set_pressed_no_signal(_details_open)
		more.toggled.connect(func(on: bool) -> void:
			_details_open = on
			fold.visible = on
			_fit())
		card_body.add_child(fold)
		card_buttons.add_child(more)
	for b: Array in buttons:
		var made := button(b[0], b[1])
		made.disabled = b.size() > 2 and b[2]
		if b.size() > 3 and b[3]:
			made.toggle_mode = true
			made.button_pressed = true
		card_buttons.add_child(made)
	build.close()
	facts.visible = false
	card.visible = true
	_fit()

## Text wraps a frame late, so the card is measured after that.
func _fit() -> void:
	for i in 2:
		await get_tree().process_frame
		card.reset_size()

func close_card() -> void:
	build.close()
	if card.visible:
		card.visible = false
		card_closed.emit()

func _build_extras() -> void:
	office.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	office.grow_horizontal = Control.GROW_DIRECTION_BOTH
	office.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(notices)
	root.add_child(build)
	root.add_child(office)
	for p: PanelContainer in [facts, tip]:
		p.visible = false
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(p)
	facts_body.add_theme_constant_override("separation", 1)
	facts.add_child(facts_body)
	tip.add_theme_stylebox_override("panel", Look.box(Color.WHITE, Look.INK, 6))
	tip.add_child(tip_text)
	root.add_child(country_picker)
	root.add_child(resorts)
	root.add_child(tutorial)
	root.add_child(storm)
	root.add_child(loan)

func show_facts(tool: String, title: String, rows: Array) -> void:
	for c in facts_body.get_children():
		facts_body.remove_child(c)
		c.queue_free()
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 27)
	facts_body.add_child(head)
	for r: Variant in rows:
		facts_body.add_child(_row(r, true))
	facts.visible = true
	for i in 2:
		facts.reset_size()
		if build.visible and tool != "land":
			var x := build.position.x + build.size.x + 10
			facts.position = Vector2(minf(x, root.size.x - facts.size.x - 8), build.position.y + build.size.y - facts.size.y)
		else:
			facts.position = Vector2(maxf(8.0, land.global_position.x), land.global_position.y - facts.size.y - 12)
		await get_tree().process_frame

## A short note beside the pointer. tone colours the box: plain, close to a limit, or not allowed.
func show_tip(text: String, at: Vector2, tone := Color.WHITE) -> void:
	tip.add_theme_stylebox_override("panel", Look.box(tone, Look.INK, 6))
	tip_text.add_theme_color_override("font_color", Color.WHITE if tone == Look.BAD else Look.INK)
	tip_text.text = text
	tip.visible = true
	tip.reset_size()
	var room := root.size - tip.size - Vector2(8, 70)
	var p := at + Vector2(22, -tip.size.y - 14)
	tip.position = Vector2(p.x if p.x < room.x else at.x - tip.size.x - 22, clampf(p.y, 72, room.y))

## r is a sentence, [label, value, colour], or one of the controls:
## {step, value, down, up} for a price, {pick, options, now, set} for a choice.
## {picture} is any control, such as a drawing.
## A table is {heads, lines}. Each line has a text for every column, and can end with a colour.
func _row(r: Variant, small := false) -> Control:
	if r is Dictionary and r.has("hint"):
		return _hint_row(r.hint)
	if r is Dictionary:
		return r.picture if r.has("picture") else _table(r) if r.has("heads") else _control_row(r)
	if r is String:
		var l := Label.new()
		l.text = r
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 306
		if small:
			l.add_theme_font_size_override("font_size", 21)
		return l
	var row := HBoxContainer.new()
	var a := Label.new()
	a.text = r[0]
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_theme_color_override("font_color", Look.SOFT)
	var b := Label.new()
	b.text = str(r[1])
	if r.size() > 2:
		b.add_theme_color_override("font_color", r[2])
	for l: Label in [a, b]:
		if small:
			l.add_theme_font_size_override("font_size", 21)
		row.add_child(l)
	return row

## A nudge in the right direction, on gold so it stands out from the facts.
func _hint_row(text: String) -> Control:
	var box := PanelContainer.new()
	var paper := Look.box(Color("fff3c4"), Look.GOLD, 9)
	box.add_theme_stylebox_override("panel", paper)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	box.add_child(col)
	for part: String in ["Hint", text]:
		var l := Label.new()
		l.text = part
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 286
		if part == "Hint":
			l.add_theme_font_size_override("font_size", 21)
			l.add_theme_color_override("font_color", Look.SOFT)
		col.add_child(l)
	return box

func _table(r: Dictionary) -> Control:
	var grid := GridContainer.new()
	grid.columns = r.heads.size()
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 1)
	Look.heads(grid, r.heads)
	for line: Array in r.lines:
		var tone: Color = line[-1] if line[-1] is Color else Look.INK
		for i in grid.columns:
			var l := Label.new()
			l.text = str(line[i])
			l.add_theme_font_size_override("font_size", 21)
			l.add_theme_color_override("font_color", tone if i else Look.SOFT)
			if i:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(l)
	return grid

func _control_row(r: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var name_ := Label.new()
	name_.text = r.get("step", r.get("pick", ""))
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_.add_theme_color_override("font_color", Look.SOFT)
	row.add_child(name_)
	if r.has("step"):
		row.add_child(button("-", r.down))
		var value := Label.new()
		value.text = str(r.value)
		value.custom_minimum_size.x = 42
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(value)
		row.add_child(button("+", r.up))
	else:
		for o: Array in r.options:
			var b := button(o[1], func() -> void: r.set.call(o[0]))
			b.toggle_mode = true
			b.set_pressed_no_signal(o[0] == r.now)
			row.add_child(b)
	return row
