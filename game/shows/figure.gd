class_name Figure
extends RefCounted
## A bigger skier for the event shows, made of joints instead of a fixed picture. A pose is a list of joints,
## so anything between two poses can be drawn and movement stays smooth. Stage draws them on a coarse grid,
## which is what makes them look like the rest of the game.

enum { HIP, NECK, HEAD, KNEE, FOOT, KNEE2, FOOT2, ELBOW, HAND, ELBOW2, HAND2, SKIS, POLES }

## Facing right, with the feet at 0, 0. The one with a 2 is further from us.
## The last two pairs are degrees: near and far ski, then near and far pole.
const POSES := {
	"stand": [0, -17, 1, -28, 2, -34, 2, -9, 1, -1, -1, -9, -2, -1, -3, -23, 2, -19, 4, -23, 7, -19, 0, 0, 100, 96],
	"skate": [-3, -16, 4, -26, 7, -31, 3, -10, 3, -1, -5, -9, -8, -2, 0, -20, 6, -18, 8, -22, 13, -21, 0, 14, 128, 120],
	"push": [-4, -15, 5, -24, 8, -29, 2, -9, 0, -1, 2, -9, -1, -1, -3, -19, -9, -16, 1, -20, -4, -17, 0, 0, 160, 156],
	"race": [-6, -13, 3, -22, 7, -27, 3, -10, -1, -1, 2, -9, 1, -1, 3, -15, 10, -17, 7, -18, 14, -19, 0, 0, 158, 154],
	"tuck": [-8, -11, 3, -15, 8, -17, 3, -9, -1, -1, 4, -9, 1, -1, 4, -10, 12, -13, 6, -11, 13, -14, 0, 0, 176, 172],
	"leap": [-4, -14, 5, -19, 10, -22, 5, -11, 0, -3, 6, -11, 2, -3, 1, -17, 7, -11, 11, -21, 17, -17, -6, -9, 168, 160],
	"land": [-6, -9, 3, -17, 7, -21, 6, -9, 0, -1, 5, -9, 2, -1, -2, -20, -8, -25, 8, -21, 14, -26, 0, 0, 170, 20],
	"cheer": [0, -17, 0, -28, 1, -34, 2, -9, 1, -1, -1, -9, -2, -1, -6, -31, -8, -39, 6, -31, 9, -39, 0, 0, 250, 290],
	"wave": [0, -17, 1, -28, 2, -34, 2, -9, 1, -1, -1, -9, -2, -1, -3, -23, 2, -19, 7, -31, 8, -39, 0, 0, 100, 285],
	"brake": [-7, -12, -1, -22, 2, -27, 1, -8, 3, -1, -2, -7, 0, -1, -5, -26, -11, -30, 5, -25, 11, -29, -8, -8, 215, 310],
	"inrun": [-7, -10, 4, -13, 9, -15, 4, -9, 0, -1, 5, -9, 2, -1, -2, -12, -10, -10, -1, -13, -9, -12, 0, 0, 0, 0],
	"fly": [9, -11, 19, -18, 25, -21, 5, -7, 0, -1, 6, -7, 1, -1, 13, -12, 7, -8, 15, -14, 9, -10, -9, -24, 0, 0],
	"telemark": [0, -13, 1, -24, 3, -30, 9, -9, 7, -1, -3, -5, -9, -2, -6, -24, -13, -26, 8, -25, 15, -27, 0, 0, 0, 0],
	"run_a": [0, -17, 3, -28, 5, -34, 7, -13, 6, -4, -3, -9, -10, -6, -4, -23, -1, -17, 7, -29, 9, -37, 0, 0, 0, 0],
	"run_b": [0, -18, 3, -29, 5, -35, 2, -9, -1, -1, 3, -11, -4, -8, -3, -23, 1, -18, 7, -30, 9, -38, 0, 0, 0, 0],
	"run_c": [0, -17, 3, -28, 5, -34, -3, -9, -10, -6, 7, -13, 6, -4, 0, -22, 6, -20, 7, -29, 9, -37, 0, 0, 0, 0],
	"run_d": [0, -18, 3, -29, 5, -35, 3, -11, -4, -8, 2, -9, -1, -1, -1, -23, 4, -19, 7, -30, 9, -38, 0, 0, 0, 0],
	"ride": [0, -12, 0, -23, 3, -28, 8, -8, 6, -2, -7, -8, -6, -2, 6, -19, 12, -17, -6, -19, -12, -17, 0, 0, 0, 0],
	"crouch": [-1, -8, 2, -17, 6, -21, 9, -8, 6, -2, -8, -7, -6, -2, 7, -13, 13, -12, -5, -14, -12, -15, 0, 0, 0, 0],
	"grab": [-1, -9, 4, -16, 8, -19, 9, -9, 6, -2, -8, -8, -6, -2, 7, -10, 4, -3, -4, -20, -10, -25, 0, 0, 0, 0],
	"stomp": [0, -8, 1, -18, 4, -23, 9, -7, 6, -2, -9, -7, -6, -2, 8, -21, 14, -24, -6, -21, -13, -24, 0, 0, 0, 0],
	"rider_cheer": [0, -14, 0, -25, 2, -31, 6, -8, 6, -2, -5, -8, -6, -2, 7, -29, 10, -36, -6, -29, -9, -36, 0, 0, 0, 0],
	"seat": [-6, -8, 1, -17, 4, -23, 3, -8, 3, -1, 4, -8, 4, -1, 5, -14, 11, -13, 6, -15, 12, -14, 0, 0, 0, 0],
	"podium": [0, -17, 0, -28, 0, -34, 2, -9, 3, -1, -2, -9, -3, -1, 6, -31, 9, -39, -6, -31, -9, -39, 0, 0, 0, 0],
	"calm": [0, -17, 0, -28, 0, -34, 2, -9, 3, -1, -2, -9, -3, -1, 6, -23, 6, -17, -6, -23, -6, -17, 0, 0, 0, 0],
}

## Colours: suit, its shade, trousers, their shade, helmet, goggles, skis or board.
const LOOKS := {
	"red": ["e8413a", "a82a2e", "27406f", "1b2c50", "ffffff", "ffb02e", "ffd23f"],
	"blue": ["2b6fdb", "1c479c", "30344f", "20233a", "ffd23f", "ff7a2f", "e8413a"],
	"green": ["35b35a", "1f7d3e", "3a3d52", "272a3b", "e8413a", "4fd3e8", "ffffff"],
	"gold": ["ffd23f", "c99a1c", "e8413a", "a82a2e", "ffffff", "2b6fdb", "2b6fdb"],
	"pink": ["ff4fa0", "b82c74", "e9eef8", "b9c6de", "4fd3e8", "ffd23f", "a6ff3f"],
	"violet": ["8c5bf0", "5d39a6", "e9eef8", "b9c6de", "ff7a2f", "4fd3e8", "4fd3e8"],
	"white": ["ffffff", "c3cfe6", "ffffff", "c3cfe6", "ffd23f", "ff7a2f", "ffd23f"],
	"ice": ["4fd3e8", "2286a8", "ffffff", "c3cfe6", "2b6fdb", "ff7a2f", "e8413a"],
}
const SKIN := Color("f2c08d")

static var _made := {}

static func pose(name: String) -> PackedVector2Array:
	if not _made.has(name):
		var out := PackedVector2Array()
		var p: Array = POSES[name]
		for i in range(0, p.size(), 2):
			out.append(Vector2(p[i], p[i + 1]))
		_made[name] = out
	return _made[name]

## Part of the way from one pose to another. a and b are names or poses.
static func mix(a: Variant, b: Variant, x: float) -> PackedVector2Array:
	var p: PackedVector2Array = pose(a) if a is String else a
	var q: PackedVector2Array = pose(b) if b is String else b
	x = smoothstep(0.0, 1.0, x)
	var out := PackedVector2Array()
	for i in p.size():
		out.append(p[i].lerp(q[i], x))
	return out

## Goes through poses at set times. keys: [[time, name], ...]
static func timed(keys: Array, t: float) -> PackedVector2Array:
	for i in range(1, keys.size()):
		if t < keys[i][0]:
			return mix(keys[i - 1][1], keys[i][1], clampf((t - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]), 0.0, 1.0))
	return pose(keys[-1][1])

## Legs of somebody running with an arm up. One turn of x is two steps.
static func running(x: float) -> PackedVector2Array:
	const STEPS := ["run_a", "run_b", "run_c", "run_d"]
	var i := floori(fposmod(x, 1.0) * 4.0)
	var f := fposmod(x, 1.0) * 4.0 - i
	var p := pose(STEPS[i])
	var q := pose(STEPS[(i + 1) % 4])
	var out := PackedVector2Array()
	for k in p.size():
		out.append(p[k].lerp(q[k], f))
	return out

## gear: "skis", "poles" (skis too), "board" or "". front: we see the face, not the side of it.
static func draw(c: RID, p: PackedVector2Array, look: Array, gear: String, front := false) -> void:
	var col := look.map(func(hex: String) -> Color: return Color(hex))
	for edge in [true, false]:
		var grow := 2.0 if edge else 0.0
		var ink := Sprites.INK
		if gear == "poles":
			_pole(c, p[HAND2], p[POLES].y, edge)
		if gear in ["skis", "poles"]:
			_ski(c, p[FOOT2] + Vector2(0, 1), p[SKIS].y, ink if edge else col[6].darkened(0.25), grow)
		_limb(c, p[NECK] + Vector2(0, 2), p[ELBOW2], p[HAND2], 3.0 + grow, ink if edge else col[1])
		_dot(c, p[HAND2], 1.6 + grow / 2.0, ink if edge else Color("30344f"))
		_limb(c, p[HIP], p[KNEE2], p[FOOT2], 4.0 + grow, ink if edge else col[3])
		_dot(c, p[FOOT2], 2.0 + grow / 2.0, ink if edge else Color("30344f"))
		if gear == "board":
			_board(c, (p[FOOT] + p[FOOT2]) / 2.0 + Vector2(0, 2), p[SKIS].x, ink if edge else col[6], grow)
		elif gear != "":
			_ski(c, p[FOOT] + Vector2(0, 1), p[SKIS].x, ink if edge else col[6], grow)
		_limb(c, p[HIP], p[KNEE], p[FOOT], 5.0 + grow, ink if edge else col[2])
		_dot(c, p[FOOT], 2.4 + grow / 2.0, ink if edge else Color("4a4f73"))
		_stick(c, p[HIP], p[NECK], 8.0 + grow, ink if edge else col[0])
		if not edge:
			# Shade down the back, and a white band with a number across the chest.
			var side := (p[NECK] - p[HIP]).orthogonal().normalized()
			_line(c, p[HIP] + side * -2.8, p[NECK] + side * -2.8, col[1], 2.0)
			var mid := p[HIP].lerp(p[NECK], 0.62)
			_line(c, mid + side * -2.6, mid + side * 4.0, Color.WHITE if col[0] != Color.WHITE else col[4], 4.0)
			_line(c, mid + side * 0.0, mid + side * 2.0, ink, 2.0)
		_dot(c, p[HEAD], 4.6 + grow / 2.0, ink if edge else col[4])
		if not edge:
			_face(c, p, col, front)
		_limb(c, p[NECK] + Vector2(0, 2), p[ELBOW], p[HAND], 3.4 + grow, ink if edge else col[0].lightened(0.12))
		_dot(c, p[HAND], 1.9 + grow / 2.0, ink if edge else Color("4a4f73"))
		if gear == "poles":
			_pole(c, p[HAND], p[POLES].x, edge)

static func _face(c: RID, p: PackedVector2Array, col: Array, front: bool) -> void:
	var h := p[HEAD]
	if front:
		_line(c, h + Vector2(-3, 2.5), h + Vector2(3, 2.5), SKIN, 3.0)
		_line(c, h + Vector2(-3.5, 0), h + Vector2(3.5, 0), Sprites.INK, 3.0)
		_line(c, h + Vector2(-2.5, 0), h + Vector2(2.5, 0), col[5], 2.0)
		return
	var up := (h - p[NECK]).normalized()
	# Heads stay nearly level however far the body leans.
	up = up.lerp(Vector2.UP, 0.6).normalized() if up.y < 0.2 else up
	var ahead := Vector2(-up.y, up.x)
	_line(c, h + ahead * 1.0 - up * 2.6, h + ahead * 4.2 - up * 2.6, SKIN, 2.6)
	_line(c, h + ahead * -3.6, h + ahead * 4.6, Sprites.INK, 2.0)
	_line(c, h + ahead * 0.6, h + ahead * 4.8, col[5], 2.6)
	_line(c, h + ahead * 2.6 + up * 0.8, h + ahead * 4.0 + up * 0.8, Color.WHITE, 1.0)

static func _limb(c: RID, a: Vector2, b: Vector2, d: Vector2, wide: float, col: Color) -> void:
	_stick(c, a, b, wide, col)
	_stick(c, b, d, wide * 0.9, col)

static func _stick(c: RID, a: Vector2, b: Vector2, wide: float, col: Color) -> void:
	_line(c, a, b, col, wide)
	_dot(c, a, wide / 2.0, col)
	_dot(c, b, wide / 2.0, col)

static func _ski(c: RID, at: Vector2, degrees: float, col: Color, grow: float) -> void:
	var d := Vector2.from_angle(deg_to_rad(degrees))
	var up := Vector2(d.y, -d.x)
	_line(c, at - d * (13.0 + grow / 2.0), at + d * 16.0, col, 2.0 + grow)
	_line(c, at + d * 15.0, at + d * (19.0 + grow / 2.0) + up * 3.0, col, 2.0 + grow)

static func _board(c: RID, at: Vector2, degrees: float, col: Color, grow: float) -> void:
	var d := Vector2.from_angle(deg_to_rad(degrees))
	var up := Vector2(d.y, -d.x)
	_line(c, at - d * 13.0, at + d * 13.0, col, 3.0 + grow)
	for s: float in [-1.0, 1.0]:
		_line(c, at + d * s * 12.0, at + d * s * (16.5 + grow / 2.0) + up * 2.5, col, 3.0 + grow)

static func _pole(c: RID, at: Vector2, degrees: float, edge: bool) -> void:
	if edge:
		return
	var d := Vector2.from_angle(deg_to_rad(degrees))
	_line(c, at - d * 2.0, at + d * 18.0, Sprites.INK, 1.0)
	_line(c, at + d * 16.0 + d.orthogonal() * 2.0, at + d * 16.0 - d.orthogonal() * 2.0, Sprites.INK, 1.0)

static func _line(c: RID, a: Vector2, b: Vector2, col: Color, wide: float) -> void:
	RenderingServer.canvas_item_add_line(c, a, b, col, wide)

static func _dot(c: RID, at: Vector2, r: float, col: Color) -> void:
	RenderingServer.canvas_item_add_circle(c, at, r, col)

## A snowmobile, with whoever sits on it.
static func draw_sled(c: RID, look: Array) -> void:
	var red := Color("ff4fa0")
	var seat := pose("seat").duplicate()
	for i in SKIS:
		seat[i] += Vector2(-3, -7)
	_poly(c, [-20, -2, -17, 2, 6, 2, 9, -3, 6, -8, -19, -8], Sprites.INK)
	_poly(c, [-17, -1, -15, 1, 5, 1, 7, -3, 5, -5, -17, -5], Color("50557a"))
	for x in range(-15, 6, 4):
		_line(c, Vector2(x, -4), Vector2(x, 1), Sprites.INK, 1.0)
	_poly(c, [-21, -12, -22, -6, 14, -4, 21, -7, 14, -13, 9, -18, 5, -12], Sprites.INK)
	_poly(c, [-19, -11, -20, -7, 13, -5, 19, -7, 13, -12, 9, -16, 5, -11], red)
	_poly(c, [-19, -11, -20, -9, 2, -8, 5, -11], Color("2a2350"))
	_line(c, Vector2(8, -7), Vector2(17, -7), Color("a6ff3f"), 2.0)
	_line(c, Vector2(14, -5), Vector2(17, 1), Sprites.INK, 2.0)
	_line(c, Vector2(9, 2), Vector2(24, 2), Sprites.INK, 2.0)
	_line(c, Vector2(23, 2), Vector2(27, -1), Sprites.INK, 2.0)
	_dot(c, Vector2(18, -8), 1.5, Color("fff3c4"))
	draw(c, seat, look, "")

static func _poly(c: RID, flat: Array, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		pts.append(Vector2(flat[i], flat[i + 1]))
	RenderingServer.canvas_item_add_polygon(c, pts, PackedColorArray([col]))
