class_name Look
extends RefCounted
## Fonts, colours and the pixel-style theme every menu uses.

const INK := Color("1b1f3a")
const GOLD := Color("ffd23f")
const GOOD := Color("1f8a45")
const BAD := Color("c8322a")
const SOFT := Color("5a6187")

static var font: Font

static func theme() -> Theme:
	# The mountain's font draws 2 like 8 and 5 like S, which is no good for prices.
	var f: Font = load("res://ui/fonts/jersey10.ttf")
	font = f
	var t := Theme.new()
	t.default_font = f
	t.default_font_size = 23
	t.set_color("font_color", "Label", INK)
	for state: Array in [["normal", Color.WHITE, INK], ["hover", Color("eaf2fd"), INK], ["pressed", GOLD, INK],
			["hover_pressed", GOLD, INK], ["disabled", Color("d5dae8"), INK]]:
		t.set_stylebox(state[0], "Button", box(state[1], state[2]))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("8a91b0"))
	t.set_stylebox("panel", "PanelContainer", box(Color.WHITE, INK, 12))
	return t

static func box(fill: Color, edge: Color, pad := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(3)
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	return s

static func bar() -> StyleBoxFlat:
	var s := box(INK, INK, 6)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s

## The strip behind a table's column headers. reach_left and reach_right fill the gaps between columns.
static func strip(reach_left := 0.0, reach_right := 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("d9e2f3")
	s.anti_aliasing = false
	s.expand_margin_left = reach_left
	s.expand_margin_right = reach_right
	return s

## Column headers as the first row of a grid. Every table in the game starts with these.
static func heads(grid: GridContainer, texts: Array, font_size := 21) -> void:
	var gap := grid.get_theme_constant("h_separation") / 2.0
	for i in texts.size():
		var l := Label.new()
		l.text = texts[i]
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_stylebox_override("normal", strip(gap if i else 4.0, gap if i < texts.size() - 1 else 4.0))
		if i == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(l)

## Column headers over rows that are not a grid: [text, width] for each. The first one takes the room that is left.
static func head_row(columns: Array, separation: int, pad_left := 0.0, pad_right := 0.0) -> Control:
	var box_ := PanelContainer.new()
	var s := strip()
	s.content_margin_left = pad_left
	s.content_margin_right = pad_right
	box_.add_theme_stylebox_override("panel", s)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	box_.add_child(row)
	for i in columns.size():
		var l := Label.new()
		l.text = columns[i][0]
		l.add_theme_font_size_override("font_size", 21)
		l.custom_minimum_size.x = columns[i][1]
		if i == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		elif columns[i].size() > 2:
			l.horizontal_alignment = columns[i][2]
		row.add_child(l)
	return box_
