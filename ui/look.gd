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
