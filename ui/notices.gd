class_name Notices
extends Control
## Little messages that slide in at the top right, stay a few seconds and slide out. Click one to see what skiers think.

signal pressed(about: String)

const WIDE := 330.0
const STAYS := 7.0           ## seconds
const GAP := 8.0
const MOST := 3
## A skier's face, drawn in big pixels: hat, goggles and a frown.
const FACE := ["..hhhh..", ".hhhhhh.", ".wwwwww.", "gggggggg", "gbbggbbg", ".ffffff.", ".ffmmff.", ".fmffmf.", "..ffff.."]

var top := 66.0              ## where the first one goes
var right := 12.0            ## room to leave at the right edge
var _all: Array[Dictionary] = []   ## box, left: seconds to go

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_notice(n: Dictionary) -> void:
	var tone := Look.BAD if n.bad else Color("2b6fdb") if n.about == "cold" else Color("e08a1e")
	var box := PanelContainer.new()
	var frame := Look.box(Color.WHITE, Look.INK, 10)
	box.add_theme_stylebox_override("panel", frame)
	box.custom_minimum_size.x = WIDE
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			box.accept_event()
			clear()
			pressed.emit(n.about))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(_face(tone, n.about == "cold"))
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	for part: Array in [[n.title, 23, Look.BAD if n.bad else Look.INK], [n.detail, 20, Look.SOFT]]:
		if part[0] == "":
			continue
		var l := Label.new()
		l.text = part[0]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", part[1])
		l.add_theme_color_override("font_color", part[2])
		words.add_child(l)
	add_child(box)
	box.position = Vector2(size.x, top + _stack_height())
	_all.append({"box": box, "left": STAYS})
	if _all.size() > MOST:
		_all[0].left = 0.0

func clear() -> void:
	for n in _all:
		n.box.queue_free()
	_all.clear()

func count() -> int:
	return _all.size()

func _stack_height() -> float:
	return _all.reduce(func(y: float, n: Dictionary) -> float: return y + n.box.size.y + GAP, 0.0)

func _process(dt: float) -> void:
	var y := top
	for n: Dictionary in _all.duplicate():
		var box: PanelContainer = n.box
		n.left -= dt
		# Text wraps a frame late, so the height is taken again every frame.
		box.size = Vector2(WIDE, 0)
		var goal := Vector2(size.x - right - WIDE if n.left > 0.0 else size.x + 8.0, y)
		box.position = box.position.lerp(goal, 1.0 - exp(-dt * 11.0))
		if n.left > 0.0:
			y += box.size.y + GAP
		elif box.position.x > size.x - 2.0:
			_all.erase(n)
			box.queue_free()

func _face(tone: Color, cold: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(40, 45)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := {"h": tone, "w": Color("d5dae8"), "g": Look.INK, "b": Color("8fd0f0"), "f": Color("bcd6f5") if cold else Color("f2c9a0"), "m": Look.INK}
	c.draw.connect(func() -> void:
		for y in FACE.size():
			for x in 8:
				if paint.has(FACE[y][x]):
					c.draw_rect(Rect2(x * 5, y * 5, 5, 5), paint[FACE[y][x]]))
	return c
