class_name ResortsPanel
extends Control
## The player's three resorts side by side: open one, start one or delete one.
## It covers the whole screen, and the game waits while it is open.

signal picked(slot: int)
signal deleted(slot: int)
signal closed

const WIDE := 290.0
const TALL := 292.0

var _cards := HBoxContainer.new()
var _open := 1               ## the slot being played
var _resorts := {}           ## slot -> SaveSlots.sum_up, {} for a save that can't be read. Free slots are left out
var _deleting := 0           ## the slot that asks if you are sure

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(Look.INK, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var panel := PanelContainer.new()
	middle.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("My resorts", 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("X", close))
	col.add_child(_label("You can have three. Each has its own land, coins and %s, and saves by itself." % Balance.TOKEN.many, 23, Look.SOFT))
	_cards.add_theme_constant_override("separation", 10)
	col.add_child(_cards)

func ask(open: int, resorts: Dictionary) -> void:
	_open = open
	_resorts = resorts
	_deleting = 0
	_fill()
	move_to_front()     # It can open over the country picker.
	visible = true

func close() -> void:
	visible = false
	closed.emit()

func _fill() -> void:
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	for slot in range(1, SaveSlots.COUNT + 1):
		_cards.add_child(_card(slot))

func _card(slot: int) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(WIDE, TALL)
	card.add_theme_stylebox_override("panel", Look.box(Color("fff6d6") if slot == _open else Color.WHITE, Look.INK, 12))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var used := _resorts.has(slot)
	var about: Dictionary = _resorts.get(slot, {})
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("Resort %d" % slot, 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	if slot == _open and (about or not used):
		head.add_child(_label("Playing now", 21, Look.SOFT))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	if _deleting == slot:
		col.add_child(_text("Delete this resort for good? You can't get it back."))
		buttons.add_child(_button("Delete it", func() -> void: deleted.emit(slot)))
		buttons.add_child(_button("Keep it", _ask_delete.bind(0)))
	elif not used:
		col.add_child(_text("Not started yet." if slot == _open else "Empty. Start a new resort here, and the others stay as they are."))
		buttons.add_child(_button("Carry on", close) if slot == _open else _button("Start a new resort", picked.emit.bind(slot)))
	else:
		if about:
			col.add_child(_label(about.country if about.country else "No country yet", 25))
			for row: Array in [["Date", about.date], ["Runs", about.runs], ["Lifts", about.lifts], ["Reputation", about.reputation], ["Coins", Resort.coins(about.coins)]]:
				col.add_child(_row(row[0], str(row[1])))
			if about.over:
				col.add_child(_label("Closed by the bank", 21, Look.BAD))
			buttons.add_child(_button("Carry on", close) if slot == _open else _button("Play", picked.emit.bind(slot)))
		else:
			col.add_child(_text("This resort couldn't be opened. Its save has been left as it was, so an update of the game may fix it."))
		buttons.add_child(_button("Delete", _ask_delete.bind(slot)))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	col.add_child(buttons)
	return card

func _ask_delete(slot: int) -> void:
	_deleting = slot
	_fill()

func _row(name_: String, value: String) -> Control:
	var row := HBoxContainer.new()
	var a := _label(name_, 23, Look.SOFT)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	row.add_child(_label(value, 23))
	return row

func _text(text: String) -> Label:
	var l := _label(text, 23)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDE - 30.0
	return l

func _label(text: String, size_: int, tone := Look.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", tone)
	return l

func _button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 42)
	b.pressed.connect(act)
	return b
