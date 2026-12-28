class_name BreakdownPicture
extends Control
## A lift that has stopped: patrol lowers the riders on a rope while a mechanic works at the station.
## Drawn in big square pixels.

const PX := 3.0
const SKIN := Color("f2c9a0")
const SNOW := Color("eef4fd")

var riders := 2              ## on each chair
var tow := false
var _clock := 0.0

func _init(kind: String) -> void:
	tow = kind == "tow"
	riders = {"tow": 1, "double": 2, "quad": 4, "six": 6}[kind]
	custom_minimum_size = Vector2(306, 108)
	clip_contents = true

func _process(dt: float) -> void:
	var was := int(_clock * 8.0)
	_clock += dt
	if int(_clock * 8.0) != was:
		queue_redraw()

func _cell(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(roundf(x) * PX, roundf(y) * PX, roundf(w) * PX, roundf(h) * PX), c)

func _draw() -> void:
	var w := int(size.x / PX) + 1
	var h := int(size.y / PX)
	_cell(0, 0, w, h, Color("8fc1ef"))
	for x in w:
		_cell(x, h * 0.45 + 3.0 * sin(x * 0.12) + 1.5 * sin(x * 0.31), 1, h, Color("b9d2ee"))
		_cell(x, _ground(x), 1, h, SNOW)
	_station(8)
	if tow:
		for k in 5:
			_cell(30 + k * 15, _ground(30 + k * 15) - 6, 12, 1, Look.INK)
			_person(34 + k * 15, _ground(34 + k * 15) - 9, k)
	else:
		for x in range(17, w):
			_cell(x, 4.0 - (x - 17) * 0.02, 1, 1, Look.INK)
		for k in 2:
			_chair(36 + k * 36, k)
	_mechanic(23, _ground(23) - 9)
	draw_rect(Rect2(Vector2.ZERO, size), Look.INK, false, 3.0)

func _ground(x: float) -> float:
	return size.y / PX - 5.0 - x * 0.03

func _station(x: int) -> void:
	var y := _ground(x)
	_cell(x - 6, y - 15, 16, 15, Look.INK)
	_cell(x - 5, y - 14, 14, 13, Color("e8413a"))
	_cell(x - 3, y - 11, 5, 5, Color("bfe6f5"))
	_cell(x - 7, y - 17, 18, 3, Look.INK)
	_cell(x - 6, y - 17, 16, 1, Color.WHITE)
	if not tow:
		_cell(x + 9, 3, 2, y - 3, Look.INK)
	# Smoke from the motor room.
	for k in 7:
		var t := fposmod(_clock * 0.35 + k / 7.0, 1.0)
		var big := 2.0 + t * 5.0
		_cell(x + 2 + t * 9.0 + sin(k * 2.3) * 2.0 - big / 2.0, y - 17 - t * 17.0, big, big * 0.8, Color("4a4f66" if k % 2 else "6d7390", 0.9 - t * 0.8))
	# A warning light.
	if int(_clock * 2.0) % 2:
		_cell(x + 5, y - 19, 2, 2, Look.GOLD)

func _chair(x: int, k: int) -> void:
	var swing := roundf(sin(_clock * 1.6 + k * 2.0) * 0.8)
	var wide := riders * 3 + 1
	_cell(x + wide / 2, 4, 1, 6, Look.INK)
	var y := 13.0
	var gone := 1 if k == 0 else 0     # One of them is on the rope.
	for i in riders - gone:
		_rider(x + swing + 1 + i * 3, y - 4, i + k)
	_cell(x + swing, y + 1, wide, 1, Look.INK)
	_cell(x + swing, y - 3, 1, 4, Look.INK)
	if k == 0:
		var t := fposmod(_clock * 0.22, 1.0)
		var at := x + wide - 2.0
		var low := _ground(at) - 6.0
		var down := lerpf(y - 2.0, low, clampf(t * 1.4, 0.0, 1.0))
		_cell(at + 1, 5, 1, down - 4.0, Look.GOLD)
		_rider(at, down, 3)
		_patroller(at + 7, _ground(at + 7) - 8)

func _rider(x: float, y: float, look: int) -> void:
	var coat := Color(["2b6fdb", "35b35a", "ffb02e", "c84fd0", "e8413a", "4fd3e8"][look % 6])
	_cell(x, y, 2, 1, coat.darkened(0.3))
	_cell(x, y + 1, 2, 1, SKIN)
	_cell(x, y + 2, 2, 3, coat)
	_cell(x, y + 5, 1, 2, Look.INK)

func _person(x: float, y: float, look: int) -> void:
	_rider(x, y + 1, look)
	_cell(x - 1, y + 8, 5, 1, Color("c8322a"))

func _patroller(x: float, y: float) -> void:
	_cell(x, y, 3, 1, Color("a22b30"))
	_cell(x, y + 1, 3, 2, SKIN)
	_cell(x - 1, y + 3, 5, 3, Color("e8413a"))
	_cell(x + 1, y + 3, 1, 3, Color.WHITE)
	_cell(x - 3, y + 3 - int(_clock * 2.0) % 2, 3, 1, Color("e8413a"))
	_cell(x, y + 6, 1, 2, Look.INK)
	_cell(x + 2, y + 6, 1, 2, Look.INK)

func _mechanic(x: float, y: float) -> void:
	var up := int(_clock * 3.0) % 2
	_cell(x, y, 3, 1, Color("ffb02e"))
	_cell(x, y + 1, 3, 2, SKIN)
	_cell(x, y + 3, 3, 4, Color("2b6fdb"))
	_cell(x, y + 7, 1, 2, Look.INK)
	_cell(x + 2, y + 7, 1, 2, Look.INK)
	_cell(x - 3, y + 3 - up, 3, 1, Color("2b6fdb"))
	_cell(x - 5, y + 1 - up, 2, 3, Color("a9b6d3"))
