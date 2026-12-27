class_name OlympicsBanner
extends Control
## A night on the mountain with a torch burning, drawn in big square pixels like the rest of the game.

const PX := 4.0
const NIGHT := [Color("141735"), Color("1d2350"), Color("2a3570"), Color("3c4f94")]
const RIDGE := Color("5e77b8")
const SNOW := Color("eef3fb")
const SHADE := Color("b9c9ea")

var title := ""
var note := ""
var steps := []        ## names for the podium: first, second, third
var _clock := 0.0

func _init(title_: String, note_: String, steps_ := []) -> void:
	title = title_
	note = note_
	steps = steps_
	custom_minimum_size = Vector2(780, 128 if steps else 78)
	clip_contents = true

func _process(dt: float) -> void:
	var was := int(_clock * 6.0)
	_clock += dt
	if int(_clock * 6.0) != was:
		queue_redraw()

func _cell(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * PX, y * PX, w * PX, h * PX), c)

func _draw() -> void:
	var w := int(size.x / PX) + 1
	var h := int(size.y / PX)
	for i in NIGHT.size():
		_cell(0, h * i / 4, w, h / 4 + 1, NIGHT[i])
	for i in 34:
		_cell(hash(i * 13) % w, hash(i * 31 + 5) % (h / 2), 1, 1, Color(1, 1, 1, 0.75 if (i + int(_clock)) % 5 else 0.3))
	for x in w:
		var far := int(h * 0.42 + 4.0 * sin(x * 0.09) + 2.0 * sin(x * 0.31 + 1.0))
		_cell(x, far, 1, h, RIDGE)
		if far < h * 0.45:
			_cell(x, far, 1, 1 + x % 2, SHADE)
		var near := int(h * 0.80 + 2.0 * sin(x * 0.05 + 2.0))
		_cell(x, near, 1, h, SNOW)
	_torch(w - 13, h)
	if steps:
		_podium(w - 52, h)
	var f := get_theme_default_font()
	for part: Array in [[title, 34, 38 if steps else 34, Color.WHITE], [note, 22, 64 if steps else 60, Look.GOLD]]:
		draw_string_outline(f, Vector2(16, part[2]), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[1], 8, Look.INK)
		draw_string(f, Vector2(16, part[2]), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, part[1], part[3])

func _torch(x: int, h: int) -> void:
	_cell(x + 1, h - 10, 3, 9, Color("8a91b0"))
	_cell(x + 1, h - 10, 1, 9, Color("c3c9dd"))
	_cell(x - 1, h - 13, 7, 2, Look.GOLD)
	_cell(x, h - 11, 5, 1, Color("c99a1c"))
	var lean := int(_clock * 6.0) % 3 - 1
	_cell(x, h - 15, 5, 2, Color("ff8a2a"))
	_cell(x + 1 + mini(lean, 0), h - 17, 4, 2, Color("ff8a2a"))
	_cell(x + 2 + lean, h - 19, 2, 2, Color("ff8a2a"))
	_cell(x + 1, h - 15, 3, 2, Look.GOLD)
	_cell(x + 2, h - 16, 1, 1, Look.GOLD)

func _podium(x: int, h: int) -> void:
	var f := get_theme_default_font()
	for s: Array in [[1, 0, 7, Color("c3c9dd")], [0, 12, 11, Look.GOLD], [2, 24, 5, Color("c98a4b")]]:
		if s[0] >= steps.size():
			continue
		var left: int = x + s[1]
		var top: int = h - s[2]
		_cell(left, top, 11, s[2], s[3])
		_cell(left, top, 11, 1, Color.WHITE)
		draw_string(f, Vector2(left * PX, h * PX - 6), str(s[0] + 1), HORIZONTAL_ALIGNMENT_CENTER, 11 * PX, 20, Look.INK)
		# A little skier in the winner's colors stands on each step.
		var suit := Look.GOOD if steps[s[0]] == "You" else [Color("d8433b"), Color("2b6fdb"), Color("8c4bc0")][s[0]] as Color
		_cell(left + 4, top - 6, 3, 2, Color("f2c9a0"))
		_cell(left + 4, top - 7, 3, 1, suit)
		_cell(left + 3, top - 4, 5, 2, suit)
		_cell(left + 4, top - 2, 3, 2, Look.INK)
		if s[0] == 0:
			_cell(left + 2, top - 7, 1, 4, suit)
			_cell(left + 8, top - 7, 1, 4, suit)
