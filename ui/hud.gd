class_name GameHud
extends CanvasLayer
## Money bar on top, build tools along the bottom, and one card at the side for details.

signal tool_picked(tool: String)
signal speed_picked(speed: int)
signal ratings_toggled(on: bool)
signal card_closed

const TOOLS := [["land", "Land"], ["run", "Run"], ["tow", "Rope tow"], ["double", "Chairlift"], ["chalet", "Chalet"], ["parking", "Parking"]]

var root := Control.new()
var money := Button.new()
var date := Label.new()
var sky := Button.new()
var guests := Button.new()
var hint := Label.new()
var hint_box := PanelContainer.new()
var skip := Button.new()
var ticket := Button.new()
var menu := Button.new()
var ratings := Button.new()
var tools := {}
var speeds := {}
var card := PanelContainer.new()
var card_title := Label.new()
var card_body := VBoxContainer.new()
var card_buttons := HFlowContainer.new()
var toast := Label.new()
var toast_box := PanelContainer.new()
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
	date.custom_minimum_size.x = 190
	for b: Control in [money, date, sky, guests]:
		row.add_child(b)
		if b is Button:
			b.focus_mode = Control.FOCUS_NONE
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var group := ButtonGroup.new()
	for s: Array in [[0, "Pause"], [1, "1x"], [2, "2x"], [4, "4x"]]:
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
	skip.focus_mode = Control.FOCUS_NONE
	skip.text = "Skip to opening day"
	root.add_child(hint_box)

func _build_bottom() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Look.bar())
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bar)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	bar.add_child(row)
	for t: Array in TOOLS:
		var b := button(t[1], func() -> void: tool_picked.emit(t[0]))
		b.toggle_mode = true
		tools[t[0]] = b
		row.add_child(b)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	ratings.text = "Run difficulty"
	ratings.toggle_mode = true
	ratings.toggled.connect(func(on: bool) -> void: ratings_toggled.emit(on))
	menu.text = "Menu"
	for b: Button in [ratings, ticket, menu]:
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 42
		row.add_child(b)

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
		fold.visible = false
		for r: Variant in details:
			fold.add_child(_row(r, true))
		var more := button("Details", func() -> void: pass)
		more.toggle_mode = true
		more.toggled.connect(func(on: bool) -> void:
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
	card.visible = true
	_fit()

## Text wraps a frame late, so the card is measured after that.
func _fit() -> void:
	for i in 2:
		await get_tree().process_frame
		card.reset_size()

func close_card() -> void:
	if card.visible:
		card.visible = false
		card_closed.emit()

func _row(r: Variant, small := false) -> Control:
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
