class_name AvalancheScene
extends Node2D
## An avalanche coming down a run, in the mountain's own picture space. The clock waits while it falls.
## Also draws what it leaves behind, and patrol at work before the runs open.

signal finished

const SNOW := [Color("ffffff"), Color("dfe9f7"), Color("b4cbec"), Color("8fabd4")]
const CLOUD := 40            ## puffs behind the front
const WAITS := 1.1           ## seconds for the camera to get there
const DIGS := 3.2            ## seconds to get everyone out

var is_on := false
var what := {}
var world: WorldView
var _clock := 0.0
var _falls := 3.0            ## seconds to reach the bottom
var _people: Array[Dictionary] = []   ## {i, side, look, board, caught}

func play(w: WorldView, what_: Dictionary) -> void:
	world = w
	what = what_
	_clock = -WAITS
	_falls = clampf((what.to - what.from) / 24.0, 2.2, 4.2)
	_people = []
	var here := world.crowd.skiers.filter(func(s: Dictionary) -> bool: return s.on == "run" and s.id == what.run)
	for s: Dictionary in here:
		world.crowd.skiers.erase(s)
		_people.append({"i": s.i, "side": 1.0 if s.wob > PI else -1.0, "look": s.look, "caught": false})
	# Those furthest down can get out of the way. The ones close to where it breaks are caught.
	var below := _people.filter(func(p: Dictionary) -> bool: return p.i > what.from + 4)
	below.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.i < b.i)
	for k: int in what.caught:
		if k < below.size():
			below[k].caught = true
		else:
			_people.append({"i": lerpf(what.from, what.to, 0.35 + 0.13 * k), "side": 1.0, "look": k % 6, "caught": true})
	is_on = true
	set_process(true)

func _process(dt: float) -> void:
	if not is_on:
		return
	_clock += minf(dt, 0.05)
	queue_redraw()
	# The ground trembles a little.
	var cam := get_viewport().get_camera_2d()
	if cam:
		var shake := 1.6 * smoothstep(0.0, 0.4, _clock) * (1.0 - smoothstep(_falls - 0.3, _falls + 0.4, _clock))
		cam.offset = Vector2(sin(_clock * 47.0), cos(_clock * 39.0)) * shake / cam.zoom.x * 1.5
	if _clock > _falls + (DIGS if what.caught else 1.4):
		is_on = false
		if cam:
			cam.offset = Vector2.ZERO
		queue_redraw()
		finished.emit()

## How far down it has got, in points of the run.
func _front(t := _clock) -> float:
	return lerpf(what.from, what.to, pow(clampf(t / _falls, 0.0, 1.0), 1.35))

func _draw() -> void:
	if not is_on:
		return
	var run := world.resort.find(what.run)
	if run.is_empty():
		return
	var p := world.path_of(run)
	var front := _front()
	if _clock > 0.0:
		debris(self, p, what.run, what.from, what.to, int(front))
	for who in _people:
		_draw_person(p, who, front)
	if _clock > -0.4:
		_crack(self, p, what.from, clampf((_clock + 0.4) / 0.4, 0.0, 1.0))
	if _clock > 0.0:
		_cloud(p, front)
	if _clock > _falls + 0.3:
		for k in 3:
			var i := mini(int(lerpf(what.from, what.to, 0.4 + 0.17 * k)), p.pic.size() - 1)
			var came := clampf((_clock - _falls - 0.3) / 0.8, 0.0, 1.0)
			if not p.hid[i]:
				patroller(self, p.pic[i] + Vector2(lerpf(34.0, 7.0, came), lerpf(-12.0, 0.0, came)), int(_clock * 5.0) + k)

func _draw_person(p: Dictionary, who: Dictionary, front: float) -> void:
	var i := clampi(int(who.i), 0, p.pic.size() - 1)
	if p.hid[i]:
		return
	var at: Vector2 = p.pic[i]
	var skier: Texture2D = Sprites.skiers[who.look]
	if who.i <= what.from:
		draw_texture(skier, (at - Vector2(3, 7)).round())     # Above it, and safe.
	elif not who.caught:
		var away: float = who.side * 16.0 * smoothstep(-0.2, 1.0, _clock)
		draw_texture(skier, (at + Vector2(away, -7)).round() - Vector2(3, 0))
	elif front < who.i:
		draw_texture(skier, (at - Vector2(3, 7)).round())
	else:
		# Out they climb, one after the other, with their arms up.
		var up := smoothstep(0.0, 0.5, _clock - _falls - 1.0 - 0.25 * absf(who.i - what.from) / 20.0)
		if up > 0.0:
			var tall := ceilf(7.0 * up)
			draw_texture_rect_region(skier, Rect2((at + Vector2(-3, -tall)).round(), Vector2(7, tall)), Rect2(0, 0, 7, tall))
			if up >= 1.0:
				for s: float in [-1.0, 1.0]:
					draw_rect(Rect2((at + Vector2(3.0 * s, -8 - int(_clock * 6.0) % 2)).round(), Vector2(1, 3)), Color(Sprites.OUTFITS[who.look][2]))

func _cloud(p: Dictionary, front: float) -> void:
	var fade := 1.0 - smoothstep(_falls, _falls + 1.0, _clock)
	if fade <= 0.0:
		return
	for pass_ in 2:
		for j in range(CLOUD - 1, -1, -1):
			var at := front - j * 0.95 + 1.5
			var i := clampi(int(at), 0, p.pic.size() - 1)
			if at < what.from or p.hid[i]:
				continue
			var age := j / float(CLOUD)
			var spread := 6.0 + 11.0 * age
			var q: Vector2 = p.pic[i] + Vector2(sin(j * 2.4 + _clock * 3.0) * spread, cos(j * 1.7) * 3.0 - 16.0 * age)
			var r := 5.0 + 9.0 * sqrt(age) + (hash(j) % 4)
			var clear := (1.0 - age * age) * fade
			if pass_ == 0:
				blob(self, q + Vector2(2, 4), r, Color(SNOW[3], clear))
			else:
				blob(self, q, r - 1.0, Color(SNOW[1 if j % 3 == 0 else 0], clear))
	# Lumps thrown out ahead of it.
	for k in 7:
		var i := clampi(int(front) + 1 + k % 4, 0, p.pic.size() - 1)
		if not p.hid[i] and _clock < _falls:
			var hop := absf(sin(_clock * 9.0 + k * 1.3)) * 6.0
			draw_rect(Rect2((p.pic[i] + Vector2(sin(k * 2.2) * 8.0, -hop)).round(), Vector2.ONE * (1 + k % 2)), SNOW[k % 2])

# ---------------------------------------------------------------- shared with the mountain

## A round puff made of square pixels.
static func blob(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	at = at.round()
	for part: Vector2 in [Vector2(1.0, 0.45), Vector2(0.45, 1.0)]:
		var half := Vector2(roundf(r * part.x), roundf(r * part.y))
		c.draw_rect(Rect2(at - half, half * 2.0), col)
	var mid := Vector2.ONE * roundf(r * 0.78)
	c.draw_rect(Rect2(at - mid, mid * 2.0), col)

## Where the snow broke off: a jagged wall across the run.
static func _crack(c: CanvasItem, p: Dictionary, from: int, share := 1.0) -> void:
	if p.hid[from]:
		return
	var a: Vector2 = p.left[from]
	var b: Vector2 = p.right[from]
	for k in int(12 * share):
		var q := (a.lerp(b, k / 11.0) + Vector2(0, (hash(k) % 3) - 1)).round()
		c.draw_rect(Rect2(q, Vector2(2, 2)), Color("5f7fb8"))
		c.draw_rect(Rect2(q - Vector2(0, 1), Vector2(2, 1)), Color.WHITE)

## Bare, scoured snow at the top and heaps of broken blocks further down.
static func debris(c: CanvasItem, p: Dictionary, id: int, from: int, to: int, front: int) -> void:
	for i in range(from + 1, mini(mini(front, to), p.pic.size() - 1) + 1):
		if p.hid[i]:
			continue
		var along := (i - from) / float(to - from)
		if along < 0.45:
			c.draw_line(p.left[i], p.right[i], Color(SNOW[3], 0.45 * (1.0 - along * 2.0)), 2.0)
		for k in 1 + int(along * 4.0):
			var luck := hash(Vector3i(id, i, k))
			var q: Vector2 = p.left[i].lerp(p.right[i], (luck % 130) / 100.0 - 0.15).round()
			var s := Vector2(2 + luck / 130 % 3, 2 + luck / 390 % 2) * (1.0 if along < 0.6 else 1.35)
			s = s.round()
			c.draw_rect(Rect2(q - s / 2.0 + Vector2(0, 1), s + Vector2(1, 0)), SNOW[3])
			c.draw_rect(Rect2(q - s / 2.0, s), SNOW[1])
			c.draw_rect(Rect2(q - s / 2.0, Vector2(s.x, 1)), SNOW[0])

static func patroller(c: CanvasItem, at: Vector2, step: int) -> void:
	at = at.round()
	c.draw_rect(Rect2(at + Vector2(-1, -7), Vector2(3, 1)), Color("a22b30"))
	c.draw_rect(Rect2(at + Vector2(-1, -6), Vector2(3, 1)), Color("f2c9a0"))
	c.draw_rect(Rect2(at + Vector2(-2, -5), Vector2(5, 3)), Color("e8413a"))
	c.draw_rect(Rect2(at + Vector2(0, -5), Vector2(1, 3)), Color.WHITE)
	c.draw_rect(Rect2(at + Vector2(-1, -2), Vector2(1, 2)), Sprites.INK)
	c.draw_rect(Rect2(at + Vector2(1, -2), Vector2(1, 2)), Sprites.INK)
	# A shovel or a pole, up and down.
	c.draw_rect(Rect2(at + Vector2(4, -7 + step % 2 * 2), Vector2(1, 7)), Sprites.INK)

## What is left of an avalanche while people dig.
static func aftermath(c: CanvasItem, p: Dictionary, job: Dictionary) -> void:
	debris(c, p, job.id, job.from, job.to, job.to)
	_crack(c, p, mini(job.from, p.pic.size() - 1))

## Patrol clearing a run before it opens: a flash where it is steepest, and a small slide.
static func blast(c: CanvasItem, p: Dictionary, from: int, clock: float, id: int) -> void:
	var last: int = p.pic.size() - 1
	from = mini(from, last)
	var t := fposmod(clock * 0.42 + (hash(id) % 100) / 100.0, 1.0)
	if not p.hid[from]:
		patroller(c, p.pic[maxi(0, from - 5)] + Vector2(-11, 0), 0)
		if t < 0.07:
			blob(c, p.pic[from], 7.0, Color("ff8a2a"))
			blob(c, p.pic[from], 4.5, Color("ffd23f"))
			blob(c, p.pic[from], 2.0, Color.WHITE)
	if t < 0.07:
		return
	for j in 12:
		var i := clampi(from + int(22.0 * pow(t, 0.8)) - j, from, last)
		if p.hid[i]:
			continue
		var clear := (1.0 - t) * (1.0 - j / 14.0)
		var q: Vector2 = p.pic[i] + Vector2(sin(j * 2.4) * 4.5, -j * 0.4)
		blob(c, q + Vector2(1, 1), 2.5 + j * 0.25, Color(SNOW[2], clear))
		blob(c, q, 2.0 + j * 0.25, Color(SNOW[0], clear))

## A tower that sets off the snow by remote control.
static func blaster(c: CanvasItem, q: Vector2) -> void:
	q = q.round()
	c.draw_rect(Rect2(q + Vector2(-1, -13), Vector2(2, 13)), Sprites.INK)
	c.draw_rect(Rect2(q + Vector2(-1, -13), Vector2(8, 2)), Sprites.INK)
	c.draw_rect(Rect2(q + Vector2(3, -12), Vector2(5, 6)), Sprites.INK)
	c.draw_rect(Rect2(q + Vector2(4, -11), Vector2(3, 4)), Color("ff7a2f"))
	c.draw_rect(Rect2(q + Vector2(4, -11), Vector2(3, 1)), Color("ffd23f"))
