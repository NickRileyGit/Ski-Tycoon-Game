class_name StormBanner
extends Control
## Dawn after a storm: patrol on the ridge, setting off the snow on the steep face. Drawn in big square pixels.

const PX := 4.0
const DAWN := [Color("4a5f9e"), Color("7d86bd"), Color("c79bb4"), Color("f2b99a")]
const FACE := Color("eef4fd")
const SHADE := Color("b4cbec")
const DEEP := Color("8fabd4")
const EVERY := 3.2           ## seconds from one blast to the next

var title := ""
var note := ""
var _clock := 0.0

func _init(title_: String, note_: String) -> void:
	title = title_
	note = note_
	custom_minimum_size = Vector2(880, 124)
	clip_contents = true

func _process(dt: float) -> void:
	var was := int(_clock * 12.0)
	_clock += dt
	if int(_clock * 12.0) != was:
		queue_redraw()

func _cell(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(roundf(x) * PX, roundf(y) * PX, roundf(w) * PX, roundf(h) * PX), c)

## Where the steep face is, counted from the right edge.
func _ridge(x: float, w: int) -> float:
	var from_top := absf(x - (w - 62))
	return 10.0 + from_top * (0.62 if x > w - 62 else 0.36) + 1.2 * sin(x * 0.7)

func _draw() -> void:
	var w := int(size.x / PX) + 1
	var h := int(size.y / PX)
	for i in DAWN.size():
		_cell(0, h * i / 4.0, w, h / 4.0 + 1, DAWN[i])
	for x in w:
		var far := h * 0.55 + 3.0 * sin(x * 0.11) + 2.0 * sin(x * 0.27 + 1.0)
		_cell(x, far, 1, h, Color("93a0cf"))
		var y := _ridge(x, w)
		if y < h:
			_cell(x, y, 1, h, FACE)
			# The side away from the sun, and a few rock bands.
			if x > w - 62:
				_cell(x, y + 1, 1, h, SHADE)
			if hash(x * 7) % 5 == 0:
				_cell(x, y + 6 + hash(x) % 8, 1, 2, DEEP)
	for k in 3:
		_blast(w - 34 + k * 11, h, fposmod(_clock / EVERY + k * 0.37, 1.0), w)
	for k in 2:
		_patroller(w - 70 + k * 7, _ridge(w - 70 + k * 7, w))
	var f := get_theme_default_font()
	for part: Array in [[title, 38, 54, Color.WHITE], [note, 23, 88, Look.GOLD]]:
		draw_string_outline(f, Vector2(18, part[2]), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[1], 8, Look.INK)
		draw_string(f, Vector2(18, part[2]), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[1], part[3])

func _blast(x: int, h: int, t: float, w: int) -> void:
	var y := _ridge(x, w) + 3.0
	if t < 0.07:
		_cell(x - 3, y - 2, 7, 5, Color("ff8a2a"))
		_cell(x - 2, y - 3, 5, 7, Look.GOLD)
		_cell(x - 1, y - 1, 3, 3, Color.WHITE)
		return
	if t > 0.7:
		return
	var age := t / 0.7
	for k in 9:
		var back := k * 0.07
		var at := clampf(age - back, 0.0, 1.0)
		var wide := 3.0 + at * 6.0 + k % 3
		var col := Color.WHITE if k % 2 else DEEP
		_cell(x + at * 14.0 - wide / 2.0 + sin(k * 2.1) * 2.0, y + at * 15.0 - wide * 0.7, wide, wide * 0.8, Color(col, 1.0 - age * 0.8))

func _patroller(x: int, y: float) -> void:
	_cell(x, y - 7, 3, 1, Color("a22b30"))
	_cell(x, y - 6, 3, 2, Color("f2c9a0"))
	_cell(x - 1, y - 4, 5, 3, Color("e8413a"))
	_cell(x + 1, y - 4, 1, 3, Color.WHITE)
	_cell(x, y - 1, 1, 2, Look.INK)
	_cell(x + 2, y - 1, 1, 2, Look.INK)
