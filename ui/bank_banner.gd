class_name BankBanner
extends Control
## The town's bank on a snowy evening, for the top of the loan window. Drawn in big square pixels.

const PX := 4.0
const SKY := [Color("23305f"), Color("36457d"), Color("56649c"), Color("8791c0")]
const STONE := Color("d8dcec")
const SHADE := Color("a4adcc")
const SNOW := Color("f4f8ff")
const LIT := Color("ffd97a")

var title := ""
var note := ""
var _clock := 0.0

func _init(title_: String, note_: String) -> void:
	title = title_
	note = note_
	custom_minimum_size = Vector2(820, 124)
	clip_contents = true

func _process(dt: float) -> void:
	var was := int(_clock * 10.0)
	_clock += dt
	if int(_clock * 10.0) != was:
		queue_redraw()

func _cell(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(roundf(x) * PX, roundf(y) * PX, roundf(w) * PX, roundf(h) * PX), c)

func _draw() -> void:
	var w := int(size.x / PX) + 1
	var h := int(size.y / PX)
	for i in SKY.size():
		_cell(0, h * i / 4.0, w, h / 4.0 + 1, SKY[i])
	for x in w:
		_cell(x, h * 0.5 + 4.0 * sin(x * 0.06) + 2.0 * sin(x * 0.19 + 1.0), 1, h, Color("4a5890"))
	_cell(0, h - 4, w, 4, SNOW)
	_cell(0, h - 4, w, 1, Color("c9d6ef"))
	var left := w - 50
	# Steps, walls and columns, under a pointed roof with snow on it.
	_cell(left - 2, h - 5, 40, 2, SHADE)
	_cell(left, h - 19, 36, 14, SHADE)
	for i in 5:
		_cell(left + 1 + i * 8, h - 18, 3, 13, STONE)
		if i < 4:
			_cell(left + 5 + i * 8, h - 15, 3, 7 if i != 1 and i != 2 else 10, LIT if i != 1 and i != 2 else Color("5a3a2a"))
	_cell(left - 2, h - 21, 40, 3, STONE)
	for i in 6:
		_cell(left + i * 3, h - 22 - i, 36 - i * 6, 1, STONE)
		_cell(left - 1 + i * 3, h - 23 - i, 4, 1, SNOW)
		_cell(left + 33 - i * 3, h - 23 - i, 4, 1, SNOW)
	_cell(left + 16, h - 25, 4, 3, Look.GOLD)
	_cell(left + 17, h - 24, 2, 1, Color("b98a12"))
	for i in 26:
		var fall := fposmod(_clock * (3.0 + i % 3) + i * 7.3, h)
		_cell(fposmod(i * 31.0 + sin(_clock + i) * 1.5, w), fall, 1, 1, Color(SNOW, 0.8))
	var f := get_theme_default_font()
	for part: Array in [[title, 38, 54, Color.WHITE], [note, 23, 88, Look.GOLD]]:
		draw_string_outline(f, Vector2(18, part[2]), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[1], 8, Look.INK)
		draw_string(f, Vector2(18, part[2]), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[1], part[3])
