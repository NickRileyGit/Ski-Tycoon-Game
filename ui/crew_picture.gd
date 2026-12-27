class_name CrewPicture
extends Control
## Two people from a crew at work, drawn in big square pixels. Their faces and arms follow their mood.

const PX := 3.0
const SIZE := Vector2(30, 18)
const SKIN := Color("f2c9a0")
## hat, jacket, darker jacket, trousers
const PAINT := {
	"lifts": ["27406f", "2b6fdb", "1c479c", "30344f"],
	"patrol": ["e8413a", "e8413a", "a22b30", "1b1f3a"],
	"grooming": ["ff7a2f", "ffb02e", "bd7f12", "5a4632"],
	"snowmaking": ["4fd3e8", "eef3fb", "a9b6d3", "2f5da3"],
	"village": ["2b8f88", "35b35a", "1f7d3e", "5a4632"],
}

var crew := ""
var mood := 60.0
var striking := false
var _clock := 0.0

func _init(crew_: String, mood_: float, striking_: bool) -> void:
	crew = crew_
	mood = mood_
	striking = striking_
	custom_minimum_size = SIZE * PX
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clip_contents = true

func _process(dt: float) -> void:
	var was := int(_clock * 3.0)
	_clock += dt
	if int(_clock * 3.0) != was:
		queue_redraw()

func _cell(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x * PX, y * PX, w * PX, h * PX), c)

func _draw() -> void:
	_cell(0, 0, SIZE.x, SIZE.y, Color("8fc1ef"))
	for x in int(SIZE.x):
		_cell(x, 9 + roundi(2.0 * sin(x * 0.35 + crew.length())), 1, 9, Color("cfe2f5"))
	_cell(0, 14, SIZE.x, 4, Color("ffffff"))
	_scene()
	_person(4, 0)
	_person(13, 1)
	draw_rect(Rect2(Vector2.ZERO, size), Look.INK, false, 3.0)

## What they work with, on the right.
func _scene() -> void:
	match crew:
		"lifts":
			_cell(17, 1, 13, 1, Look.INK)
			_cell(25, 1, 1, 6, Look.INK)
			_cell(22, 9, 7, 1, Look.INK)
			_cell(22, 7, 7, 2, Color("e8413a"))
			_cell(22, 6, 7, 1, Look.INK)
		"patrol":
			_cell(23, 4, 1, 12, Color("a9b6d3"))
			_cell(20, 3, 8, 6, Look.INK)
			_cell(21, 4, 6, 4, Color.WHITE)
			_cell(23, 4, 2, 4, Color("e8413a"))
			_cell(21, 5, 6, 2, Color("e8413a"))
		"grooming":
			_cell(20, 6, 6, 5, Look.INK)
			_cell(21, 7, 4, 3, Color("bfe6f7"))
			_cell(19, 10, 10, 3, Color("e8413a"))
			_cell(19, 13, 10, 3, Look.INK)
			for x in 4:
				_cell(20 + x * 2 + int(_clock * 3.0) % 2, 14, 1, 1, Color("8a91b0"))
		"snowmaking":
			_cell(24, 9, 2, 7, Look.INK)
			_cell(22, 5, 7, 5, Look.INK)
			_cell(23, 6, 5, 3, Color("ffd23f"))
			for k in 5:
				_cell(21 - (k * 2 + int(_clock * 3.0)) % 5, 3 + (k * 3) % 6, 1, 1, Color.WHITE)
		"village":
			_cell(20, 5, 10, 11, Look.INK)
			_cell(21, 8, 9, 8, Color("8a5533"))
			for x in 5:
				_cell(20 + x * 2, 5, 2, 3, Color("e8413a") if x % 2 else Color.WHITE)
			_cell(23, 10, 5, 4, Color("ffd76a"))

func _person(x: int, i: int) -> void:
	var c: Array = PAINT[crew].map(func(hex: String) -> Color: return Color(hex))
	var glad := mood >= 72.0 and not striking
	var hop := 1 if glad and (int(_clock * 3.0) + i) % 4 == 0 else 0
	var y := 4 - hop
	_cell(x + 1, y, 4, 1, Look.INK)
	_cell(x, y + 1, 6, 2, c[0])
	_cell(x, y + 3, 6, 3, SKIN)
	_cell(x + 1, y + 3, 1, 1, Look.INK)
	_cell(x + 4, y + 3, 1, 1, Look.INK)
	if striking or mood < 45.0:
		_cell(x + 2, y + 5, 2, 1, Color("a22b30"))
	else:
		_cell(x + 2, y + 5, 2, 1, Color.WHITE if glad else Color("c98a6a"))
	_cell(x, y + 6, 6, 4, c[1])
	_cell(x + 5, y + 6, 1, 4, c[2])
	if crew == "patrol":
		_cell(x + 2, y + 7, 2, 1, Color.WHITE)
	_cell(x + 1, y + 10, 2, 2, c[3])
	_cell(x + 3, y + 10, 2, 2, c[3])
	_cell(x, y + 12, 6, 1, Look.INK)
	if striking and i == 0:
		# A picket sign.
		_cell(x + 6, y + 1, 1, 9, Color("8a5533"))
		_cell(x + 4, y - 4, 7, 5, Look.INK)
		_cell(x + 5, y - 3, 5, 3, Color.WHITE)
		_cell(x + 5, y - 2, 5, 1, Color("c8322a"))
	elif glad:
		_cell(x - 1, y + 4, 1, 3, c[1])
		_cell(x + 6, y + 4, 1, 3, c[2])
	else:
		_cell(x - 1, y + 6, 1, 3, c[1])
		_cell(x + 6, y + 6, 1, 3, c[2])
