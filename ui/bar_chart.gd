class_name BarChart
extends Control
## One series, one bar a day. Hover a bar to read it.

const GRID := Color("d5dae8")

signal picked(index: int)     ## a bar was clicked

var title := ""
var values: Array = []        ## numbers, oldest first
var names: Array = []         ## a date for each
var suffix := ""
var bar_color := Color("2b6fdb")
var loss_color := Look.BAD
var empty := "Nothing yet. Check back once you've opened."
var top := 0.0                ## fixed top of the scale, or 0 to fit
var _hover := -1

func _init() -> void:
	custom_minimum_size = Vector2(370, 150)
	mouse_exited.connect(func() -> void:
		_hover = -1
		queue_redraw())

func fill(title_: String, values_: Array, names_: Array, suffix_ := "", top_ := 0.0) -> BarChart:
	title = title_
	values = values_
	names = names_
	suffix = suffix_
	top = top_
	return self

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse and values:
		var i := clampi(int(e.position.x / _step()), 0, values.size() - 1)
		if i != _hover:
			_hover = i
			queue_redraw()
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			picked.emit(i)

func _step() -> float:
	return size.x / maxi(10, values.size())

func _draw() -> void:
	var f := get_theme_default_font()
	draw_string(f, Vector2(0, 18), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Look.INK)
	if values.is_empty():
		draw_string(f, Vector2(0, 80), empty, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Look.SOFT)
		return
	var hi: float = maxf(1.0, top if top else values.max())
	var lo: float = minf(0.0, values.min())
	var area := Rect2(0, 30, size.x, size.y - 54)
	var zero := area.position.y + area.size.y * hi / (hi - lo)
	var step := _step()
	draw_line(Vector2(0, area.position.y), Vector2(size.x, area.position.y), GRID, 1.0)
	for i in values.size():
		var h: float = area.size.y * values[i] / (hi - lo)
		var bar := Rect2(i * step + 1, zero - h if h > 0 else zero, maxf(2.0, step - 2), maxf(1.0, absf(h)))
		draw_rect(bar, (bar_color if values[i] >= 0 else loss_color).darkened(0.3 if i == _hover else 0.0))
	draw_line(Vector2(0, zero), Vector2(size.x, zero), Look.SOFT, 1.0)
	var at := _hover if _hover >= 0 else values.size() - 1
	var text := "%s: %s%s" % [names[at], Resort.coins(int(values[at])), suffix]
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(f, Vector2(size.x - w, 18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Look.SOFT)
	draw_string(f, Vector2(0, size.y - 4), names[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Look.SOFT)
	var last: String = names[-1]
	draw_string(f, Vector2(size.x - f.get_string_size(last, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, size.y - 4), last, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Look.SOFT)
