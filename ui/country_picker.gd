class_name CountryPicker
extends Control
## Asks which country the resort is in. It covers the whole screen, and the game waits until you have chosen.

signal picked(country: String)
signal resorts_pressed

const ROWS := {"Europe": 7, "Asia": 7}     ## the others fit in one column

var choice := ""
var _heading := Label.new()
var _about := Label.new()
var _note := Label.new()
var _go := Button.new()
var _back := Button.new()
var _buttons := {}

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(Look.INK, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	# Centered while it fits, and scrolls in a small window.
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var middle := CenterContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(middle)
	var panel := PanelContainer.new()
	middle.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	_heading.add_theme_font_size_override("font_size", 36)
	col.add_child(_heading)
	_about.add_theme_color_override("font_color", Look.SOFT)
	col.add_child(_about)
	col.add_child(_continent("Europe"))
	var rest := HBoxContainer.new()
	rest.add_theme_constant_override("separation", 5)
	col.add_child(rest)
	rest.add_child(_continent("Asia"))
	for pair: Array in [["North America", "South America"], ["Africa", "Oceania"]]:
		var stack := VBoxContainer.new()
		rest.add_child(stack)
		for c: String in pair:
			stack.add_child(_continent(c))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	col.add_child(foot)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_note)
	_back.text = "My resorts"
	_back.focus_mode = Control.FOCUS_NONE
	_back.custom_minimum_size = Vector2(130, 42)
	_back.pressed.connect(func() -> void: resorts_pressed.emit())
	foot.add_child(_back)
	_go.focus_mode = Control.FOCUS_NONE
	_go.custom_minimum_size = Vector2(300, 42)
	_go.pressed.connect(func() -> void:
		visible = false
		picked.emit(choice))
	foot.add_child(_go)

## has_resort: an older save that never had a country, instead of a new game.
## has_others: the player can go to another resort instead.
func ask(has_resort: bool, has_others := false) -> void:
	_back.visible = has_others
	_heading.text = "Which country is your resort in?" if has_resort else "Where will you build your resort?"
	_about.text = "Your resort stays just as it is. It only needs a home. You can't change this later." if has_resort else "Every new resort gets a mountain of its own. The country doesn't change the land or the prices, and you can't switch later."
	_choose("")
	move_to_front()     # Other buttons are added after it.
	visible = true

func _choose(country: String) -> void:
	choice = country
	for c: String in _buttons:
		_buttons[c].set_pressed_no_signal(c == country)
	_go.disabled = country == ""
	_go.text = "Pick a country" if country == "" else "Choose " + Countries.in_sentence(country)
	_note.text = "South of the equator, so winter comes in the middle of the year." if Countries.is_southern(country) else ""

## A heading over its countries, which read down each column.
func _continent(continent: String) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	var head := Label.new()
	head.text = continent
	col.add_child(head)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 5)
	col.add_child(columns)
	var list: Array = Countries.BY_CONTINENT[continent]
	var rows: int = ROWS.get(continent, list.size())
	for from in range(0, list.size(), rows):
		var one := VBoxContainer.new()
		one.add_theme_constant_override("separation", 3)
		columns.add_child(one)
		for country: String in list.slice(from, from + rows):
			one.add_child(_button(country))
	return col

func _button(country: String) -> Button:
	var b := Button.new()
	b.text = country
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(200, 34)
	b.add_theme_font_size_override("font_size", 21)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, Look.box({"normal": Color.WHITE, "hover": Color("eaf2fd")}.get(state, Look.GOLD), Look.INK, 3))
	b.pressed.connect(_choose.bind(country))
	_buttons[country] = b
	return b
