class_name Show
extends RefCounted
## One event's two scenes: the opening (part 0) and the final (part 1). Each event has its own script beside this one.
## paint() makes the still pictures, away from the main thread. scene() draws one moment and must not remember anything.

const WINNERS := ["Kari Holt", "Mika Sund", "Jo Feral", "Ana Brandt", "Teo Marsh", "Lena Voss", "Rui Okada", "Sasha Lind", "Max Corvin", "Noa Keller",
	"Pia Storm", "Eli Frost", "Yuki Arai", "Remy Blanc", "Tove Dahl", "Sam Rook", "Ida Falk", "Leo Winter"]

var long := [8.0, 8.0]       ## seconds for each scene
var tint := Color("ffd23f")  ## of the captions
var art := {}                ## name -> texture
var spec := {}               ## its line in Balance.EVENTS
var year := 1
var winner := ""
var luck := 0.5              ## 0 to 1, for times and scores

func paint() -> Dictionary:
	return {}

func scene(_s: Stage, _part: int, _t: float) -> void:
	pass

static func make(key: String) -> Show:
	return {"regional": RegionalShow, "national": NationalShow, "xgames": XGamesShow, "olympics": OlympicShow}[key].new()

func about(key: String, year_: int) -> void:
	spec = Balance.EVENTS[key]
	year = year_
	winner = WINNERS[absi(hash([key, year])) % WINNERS.size()]
	luck = Stage.dice(year, hash(key) % 1000)

# ---------------------------------------------------------------- helpers

## 0 before a, 1 after b, smooth between.
static func ease_(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)

static func shake(t: float, from: float, hard: float) -> Vector2:
	var age := t - from
	return Vector2(sin(age * 71.0), cos(age * 57.0)) * hard * exp(-age * 6.0) if age > 0.0 else Vector2.ZERO

## The snow someone skis on, from its line down. line gives the height of the ground at x.
static func slope(s: Stage, line: Callable, cols: Array, step := 8.0) -> void:
	var from := floorf(s.left / step) * step
	var n := int((s.right - from) / step) + 2
	var pts := PackedVector2Array()
	for i in n:
		pts.append(Vector2(from + i * step, line.call(from + i * step)))
	# Upright strips, because a steep drop can fold one big shape over itself.
	var order := PackedInt32Array()
	for i in n - 1:
		order.append_array(PackedInt32Array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2]))
	for k in cols.size():
		var shape := PackedVector2Array()
		for p in pts:
			shape.append(p + Vector2(0, [0.0, 3.0, 20.0, 52.0][k]))
			shape.append(Vector2(p.x, maxf(p.y + 60.0, s.bottom + 90.0)))
		var col := PackedColorArray()
		col.resize(shape.size())
		col.fill(Color(cols[k]))
		RenderingServer.canvas_item_add_triangle_array(s.c, order, shape, col)

## Marks in the snow, so you can see how fast it goes by.
static func grain(s: Stage, line: Callable, col: Color, n := 3, long_ := 6.0) -> void:
	const STEP := 26.0
	for i in range(floori(s.left / STEP), ceili(s.right / STEP)):
		for k in n:
			var x := i * STEP + Stage.dice(i, k + 70) * STEP
			var y: float = line.call(x) + 5.0 + Stage.dice(i, k + 80) * 70.0
			s.rect(x, y, long_ * (0.5 + Stage.dice(i, k + 90)), 1.0, col)

## A board with the result. rows are sentences, the first one biggest.
func result(s: Stage, t: float, from: float, rows: Array, at := Vector2(0, -52)) -> void:
	if t < from:
		return
	var pop := 1.0 - pow(1.0 - minf(1.0, (t - from) / 0.35), 3.0)
	s.cam = Vector2.ZERO
	s.zoom = 1.0
	s.on(Stage.WORDS, 0.0)
	var wide := 0.0
	for i in rows.size():
		wide = maxf(wide, Look.font.get_string_size(rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x * (17.0 if i == 0 else 11.0) / 40.0)
	wide += 18.0
	var tall := 9.0 + 15.0 + 12.0 * (rows.size() - 1)
	var y := at.y - (1.0 - pop) * 70.0
	s.rect(at.x - wide / 2.0 - 2, y - 2, wide + 4, tall + 4, Sprites.INK)
	s.rect(at.x - wide / 2.0, y, wide, tall, tint)
	s.rect(at.x - wide / 2.0, y, wide, 1, Color.WHITE)
	for i in rows.size():
		s.words(rows[i], Vector2(at.x, y + 11.0 + (6.0 + i * 11.0 if i else 0.0)), 17.0 if i == 0 else 11.0, Sprites.INK)

## Poles with red netting, along a course.
static func net(s: Stage, line: Callable, off: float, col: Color, high := 9.0) -> void:
	const STEP := 24.0
	for i in range(floori(s.left / STEP) - 1, ceili(s.right / STEP) + 1):
		var a := Vector2(i * STEP, line.call(i * STEP) + off)
		var b := Vector2((i + 1) * STEP, line.call((i + 1) * STEP) + off)
		s.poly([a - Vector2(0, high), b - Vector2(0, high), b, a], Color(col, 0.55))
		s.line(a - Vector2(0, high), b - Vector2(0, high), col, 1.0)
		s.line(a - Vector2(0, high / 2.0), b - Vector2(0, high / 2.0), col, 1.0)
		s.rect(a.x, a.y - high - 2.0, 1, high + 3.0, Sprites.INK)
