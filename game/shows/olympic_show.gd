class_name OlympicShow
extends Show
## The biggest night of all. A runner carries the flame up the steps, the cauldron and the rings light up over a full stadium,
## and a ski jumper flies through the night to gold.

const TOP := Vector2(26, 0)          ## the foot of the cauldron
const TOUCH := 4.5                   ## the torch meets it
const LIT := 5.7                     ## the fire reaches the bowl
const CUT := 8.6                     ## from the jump to the podium

const OFF := 3.0                     ## leaves the ramp
const DOWN := 6.9                    ## lands
const LAND := 520.0
const JUMP_END := 14.0               ## the hill starts this far below the ramp

func _init() -> void:
	long = [11.0, 13.2]

func paint() -> Dictionary:
	var out := {"sky": Scenery.sky(Scenery.NIGHT, 520, 420, 190),
		"far": Scenery.range_of(560, 130, 1.0, ["5c6cb4", "43529a", "2f3b78", "20295a"], 71),
		"near": Scenery.range_of(700, 120, 0.9, ["93a6e6", "6d80c8", "4b5ca4", "34427e"], 82, 0.85),
		"woods": Scenery.pines(420, 56, ["24485c", "162b46", "8ea2dc", "1c1a34"], 12),
		"stand_a": Scenery.stand(300, 11, "2a3060", 0.25, 7, 0), "stand_b": Scenery.stand(300, 11, "2a3060", 0.25, 7, 1)}
	var big := Scenery.rings(19.0, 5.0, Color.WHITE)
	for i in 5:
		out["ring%d" % i] = big[i]
	return out

func scene(s: Stage, part: int, t: float) -> void:
	if part == 0:
		_opening(s, t)
	elif t < CUT:
		_jump(s, t)
	else:
		_podium(s, t - CUT)

## Northern lights: curtains that sway, brighter at the bottom.
func _aurora(s: Stage, t: float, y: float, power: float) -> void:
	const COLS := ["3dffb0", "38d6c8", "8c5bf0"]
	for k in 3:
		var col := Color(COLS[k], 0.4 * power)
		var last := Vector2.INF
		for i in 44:
			var x := s.left + (s.right - s.left) * i / 43.0
			var low := y - k * 13.0 + sin(x * 0.021 + t * 0.55 + k * 2.0) * 12.0 + sin(x * 0.05 - t * 0.8 + k) * 5.0
			var p := Vector2(x, low)
			if last != Vector2.INF:
				var tall := 34.0 + 16.0 * sin(x * 0.09 + t * 1.3 + k * 3.0)
				var glow_ := 0.55 + 0.45 * sin(x * 0.13 + t * 1.1 + k)
				var c := Color(col, col.a * glow_)
				RenderingServer.canvas_item_add_polygon(s.c, PackedVector2Array([last - Vector2(0, tall), p - Vector2(0, tall), p, last]), PackedColorArray([Color(col, 0.0), Color(col, 0.0), c, c]))
			last = p

func _rings(s: Stage, middle: Vector2, lit: Callable) -> void:
	var size: Vector2 = art.ring0.get_size()
	for i in 5:
		var on_: float = lit.call(i)
		s.pic(art["ring%d" % i], middle - size / 2.0, Color(0.24, 0.27, 0.48).lerp(Color.WHITE, on_))

func _back(s: Stage, t: float, power: float) -> void:
	s.on(Stage.FAR, 0.0)
	s.strip(art.sky, -210.0)
	_aurora(s, t, -14.0, power * 1.3)
	s.on(Stage.FAR, 0.12)
	s.strip(art.far, -92.0)
	s.on(Stage.FAR, 0.3)
	s.strip(art.near, -76.0)
	s.rect(s.left, 43, s.right - s.left, 200, Color("4b5ca4"))

# ---------------------------------------------------------------- the opening

static func steps(x: float) -> float:
	return 0.0 if x > -48.0 else floorf((-48.0 - x) / 10.0 + 1.0) * 6.0

func _opening(s: Stage, t: float) -> void:
	var climb := clampf(t / 3.9, 0.0, 1.0)
	var x := lerpf(-372.0, 0.0, climb * 0.94 + 0.06 * smoothstep(0.0, 1.0, climb))
	var foot := lerpf(maxf(0.0, (-48.0 - x) * 0.6 + 3.0), 0.0, float(x > -48.0))
	var crane := ease_(t, 4.6, 7.0)
	var near := Vector2(x + 26.0, foot - 26.0)
	s.cam = near.lerp(Vector2(26, -92), crane) + shake(t, LIT, 5.0)
	s.zoom = lerpf(lerpf(1.45, 1.25, ease_(t, 0.0, 3.0)), 0.8, crane)
	var real := s.cam
	s.cam = Vector2(real.x, real.y * 0.55 + 10.0)
	_back(s, t, lerpf(0.45, 1.0, crane))
	s.cam = real
	var party := ease_(t, LIT, LIT + 0.6)
	# The stadium: two banks of people, one above the other.
	s.on(Stage.FAR, 0.8)
	var stand: Texture2D = art.stand_a if int(t * (3.0 + 5.0 * party)) % 2 else art.stand_b
	for tier in 2:
		var y := 26.0 - tier * 92.0 + 36.0
		for i in range(floori(s.left / 300.0), ceili(s.right / 300.0)):
			s.pic(stand, Vector2(i * 300.0 + tier * 37.0, y))
		s.rect(s.left, y - 5, s.right - s.left, 6, Color("1d2350"))
		s.rect(s.left, y - 5, s.right - s.left, 1, Color("ffd23f"))
		for i in range(floori(s.left / 24.0), ceili(s.right / 24.0)):
			s.rect(i * 24.0, y - 3, 8, 2, Color("fff3c4") if (i + int(t * 5.0)) % 3 else Color("8a7a4a"))
	s.rect(s.left, 145, s.right - s.left, 200, Color("232a5e"))
	s.on(Stage.SHINE, 0.8)
	s.flashes(t, s.left, s.right, -28.0, 48.0, 0.1 + 0.16 * party)
	s.flashes(t + 9.0, s.left, s.right, 60.0, 140.0, 0.1 + 0.16 * party)
	s.on(Stage.SHINE)
	for k in 6:
		s.beam(Vector2(-250.0 + k * 110.0, -34.0), sin(t * 0.8 + k * 1.9) * 0.06 + (k - 2.5) * -0.028, 230.0, 26.0, Color(0.65, 0.75, 1.0, 0.34 * party))
	# The rings catch light one after another once the cauldron burns.
	var middle := Vector2(26, -150)
	s.on(Stage.FAR)
	for x2: float in [-30.0, 82.0]:
		s.line(Vector2(x2, -128), Vector2(x2, -40), Color("2a3570"), 2.0)
	var from := func(i: int) -> float: return LIT + 0.35 + [0, 2, 4, 1, 3][i] * 0.3
	_rings(s, middle, func(i: int) -> float: return clampf((t - from.call(i)) / 0.12, 0.0, 1.0))
	s.on(Stage.SHINE)
	for i in 5:
		var age: float = t - from.call(i)
		if age > 0.0:
			var at := middle + Vector2([-46.0, 0.0, 46.0, -23.0, 23.0][i], -9.0 if i < 3 else 10.0)
			s.glow(at, 34.0, Color(Color(["2b6fdb", "8a90c0", "e8413a", "ffd23f", "35b35a"][i]), 0.35 + 0.65 * exp(-age * 5.0)))
			for k in 14:
				var a := k * 2.4 + i
				var p := at + Vector2(cos(a), sin(a)) * (19.0 + 26.0 * (1.0 - exp(-age * 3.0))) + Vector2(0, 40.0 * age * age)
				if age < 1.1:
					s.rect(p.x, p.y, 2, 2, Color(1.0, 0.95, 0.7, 1.0 - age / 1.1))
	var sky := []
	for k in 22:
		var at: float = LIT + 1.3 + k * 0.17
		var side := -1.0 if k % 2 else 1.0
		sky.append([at, 26.0 + side * (92.0 + Stage.dice(k, 3) * 84.0), -118.0 - Stage.dice(k, 4) * 56.0, 34.0 + Stage.dice(k, 5) * 16.0, k * 3 + int(k / 4.0), ["ball", "willow", "ball", "crackle", "ring"][k % 5]])
	var light := s.fireworks(t, sky, -20.0)
	# Steps up to the flame, with a flag on every landing.
	s.on(Stage.NEAR)
	var stone := Color("aab8e6").lerp(Color("ffe6c0"), minf(0.7, party * 0.35 + light * 0.2))
	for i in range(floori(s.left / 10.0) - 1, ceili(s.right / 10.0) + 1):
		var px := i * 10.0
		var mirror := px if px < 26.0 else 52.0 - px - 10.0     # The same on the far side.
		var y := steps(mirror + 0.5)
		s.rect(px, y, 10.2, 300, stone.darkened(0.12 + 0.05 * (i % 2)))
		s.rect(px, y, 10.2, 2, Color.WHITE.lerp(stone, 0.2))
		if y > 0.0:
			s.rect(px if px < 26.0 else px + 9.0, y, 1, 6, stone.darkened(0.45))
		if i % 5 == 0 and y > 0.0:
			s.rect(px, y + 12, 4, 22, stone.darkened(0.35))
	for k in 9:
		for side: float in [-1.0, 1.0]:
			var fx := -70.0 - k * 40.0
			var y := steps(fx)
			s.flag(Vector2(fx if side < 0.0 else 52.0 - fx, y), 54.0, 24, 16, k + int(side + 1.0) * 2, t)
	_cauldron(s, t)
	# The runner and the torch.
	var run := Figure.running(t * 1.9)
	var pose := Figure.mix(run, "wave", ease_(t, 3.8, 4.1))
	if t > 4.1:
		var reach := Figure.pose("wave").duplicate()
		reach[Figure.ELBOW2] = Vector2(9, -25)
		reach[Figure.HAND2] = Vector2(17, -26)
		pose = Figure.mix("wave", reach, ease_(t, 4.1, TOUCH))
		pose = Figure.mix(pose, "cheer", ease_(t, 5.0, 5.4))
	var at := Vector2(x, foot)
	s.rect(x - 9, foot, 20, 1, Color(0.2, 0.25, 0.5, 0.5))
	s.figure(at, pose, "white", "")
	var hand := at + pose[Figure.HAND2]
	var tilt := ease_(t, 4.1, TOUCH) * (1.0 - ease_(t, 4.9, 5.2)) * 0.9
	var up := Vector2.UP.rotated(tilt)
	s.line(hand - up * 5.0, hand + up * 7.0, Sprites.INK, 4.0)
	s.line(hand - up * 4.0, hand + up * 7.0, Color("ffd23f"), 2.0)
	s.flame(hand + up * 7.0, 15.0, 8.0, t)
	s.on(Stage.GLARE)
	s.glow(hand + up * 12.0, 40.0 + sin(t * 13.0) * 2.0, Color(1.0, 0.6, 0.25, 0.6))
	for k in 16:
		# Embers trail behind the runner.
		var age := fposmod(t * 1.2 + k * 0.137, 1.0)
		var back_ := hand + Vector2(-age * 46.0 * float(t < 4.0) + sin(k * 9.0) * 6.0, -14.0 - age * 26.0 + sin(age * 9.0 + k) * 3.0)
		s.rect(back_.x, back_.y, 1, 1, Color(1.0, 0.7, 0.3, 1.0 - age))
	if t > LIT and t < LIT + 0.15:
		s.rect(s.left, s.top, s.right - s.left, s.bottom - s.top, Color(1.0, 0.85, 0.6, 0.55))
	s.confetti(t, LIT + 1.2, 170, Rect2(real.x - 210, real.y - 120, 420, 270))
	s.on(Stage.NEAR, 1.3)
	if t > 4.6:
		s.front_row(s.bottom + 22.0 - 30.0 * crane, t, party, 8)

## A tall white spire with a bowl. The fire winds up it before the bowl catches.
func _cauldron(s: Stage, t: float) -> void:
	var foot := TOP
	s.block(foot.x - 16, foot.y - 6, 32, 7, Color("c3cdf0"))
	s.poly([foot + Vector2(-7, -6), foot + Vector2(7, -6), foot + Vector2(3, -62), foot + Vector2(-3, -62)], Sprites.INK)
	s.poly([foot + Vector2(-6, -6), foot + Vector2(6, -6), foot + Vector2(2, -62), foot + Vector2(-2, -62)], Color("e9eef8"))
	s.poly([foot + Vector2(1, -6), foot + Vector2(6, -6), foot + Vector2(2, -62), foot + Vector2(0, -62)], Color("a5b3e2"))
	var up := clampf((t - TOUCH) / (LIT - TOUCH), 0.0, 1.0)
	for k in 26:
		var h := up - k * 0.012
		if h > 0.0 and up < 1.0 and t > TOUCH:
			var y := -8.0 - h * 56.0
			var w := lerpf(8.0, 4.0, h)
			s.rect(foot.x + sin(h * 21.0) * w - 1.0, foot.y + y, 3, 3, Color(["fff3c4", "ffd23f", "ff7a2f"][mini(2, k / 8)]))
	s.poly([foot + Vector2(-19, -75), foot + Vector2(19, -75), foot + Vector2(10, -61), foot + Vector2(-10, -61)], Sprites.INK)
	s.poly([foot + Vector2(-17, -74), foot + Vector2(17, -74), foot + Vector2(9, -62), foot + Vector2(-9, -62)], Color("ffd23f"))
	s.poly([foot + Vector2(4, -74), foot + Vector2(17, -74), foot + Vector2(9, -62), foot + Vector2(3, -62)], Color("c99a1c"))
	s.rect(foot.x - 20, foot.y - 77, 40, 3, Color("fff3c4"))
	var fire := ease_(t, LIT - 0.05, LIT + 0.2) * (1.0 + 0.6 * exp(-maxf(0.0, t - LIT) * 3.0))
	s.flame(foot + Vector2(0, -75), 37.0, 28.0, t, fire)
	s.on(Stage.GLARE)
	if up > 0.0 and up < 1.0:
		s.glow(foot + Vector2(0, -8.0 - up * 56.0), 22.0, Color(1.0, 0.6, 0.2, 0.8))
	if fire > 0.0:
		s.glow(foot + Vector2(0, -92), 74.0 + sin(t * 12.0) * 3.0, Color(1.0, 0.55, 0.2, 0.55 * minf(1.0, fire)))
	s.on(Stage.NEAR)

# ---------------------------------------------------------------- the ski jump

static func ramp(x: float) -> float:
	if x < -90.0:
		return 0.62 * (x + 90.0) - 28.0
	var u := (x + 90.0) / 90.0
	return -28.0 + 90.0 * (0.62 * u - 0.26 * u * u)

## The hill under the jump: gentle, then steep, then flat again.
static func hill(x: float) -> float:
	x = maxf(0.0, x)
	if x < 240.0:
		return ramp(0.0) + JUMP_END + 0.15 * x + 0.47 * x * x / 480.0
	var y := ramp(0.0) + JUMP_END + 36.0 + 56.4 + 0.62 * (minf(x, 560.0) - 240.0)
	if x > 560.0:
		var d := minf(x, 800.0) - 560.0
		y += 0.62 * d - 0.62 * d * d / 480.0
	return y

static func _flyer(t: float) -> Vector2:
	if t < 0.7:
		return Vector2(-372.0, ramp(-372.0))
	if t < OFF:
		var u := (t - 0.7) / (OFF - 0.7)
		var x := lerpf(-372.0, 0.0, u * u * 0.85 + u * 0.15)
		return Vector2(x, ramp(x))
	if t < DOWN:
		var u := (t - OFF) / (DOWN - OFF)
		var a := ramp(0.0)
		return Vector2(LAND * u, a + (hill(LAND) - a) * (0.13 * u + 0.87 * pow(u, 2.0)))
	var x := LAND + 270.0 * (1.0 - exp(-(t - DOWN) / 1.6))
	return Vector2(x, hill(x))

func _jump(s: Stage, t: float) -> void:
	var at := _flyer(t)
	var u := clampf((t - OFF) / (DOWN - OFF), 0.0, 1.0)
	var flying := t >= OFF and t < DOWN
	s.zoom = lerpf(1.4, 1.12, ease_(t, 0.6, 2.4)) + 0.22 * ease_(t, OFF + 0.2, OFF + 1.3) * (1.0 - ease_(t, DOWN - 1.1, DOWN)) + 0.05 * ease_(t, DOWN, DOWN + 0.8)
	var real := at + Vector2(lerpf(14.0, 34.0, ease_(t, 1.0, OFF)), -16.0 + 14.0 * sin(u * PI)) + shake(t, DOWN, 5.0)
	s.cam = Vector2(real.x * 0.5, lerpf(-50.0, 10.0, clampf((real.y + 200.0) / 560.0, 0.0, 1.0)))
	_back(s, t, 0.9)
	s.on(Stage.FAR, 0.6)
	s.strip(art.woods, 0.0)
	s.rect(s.left, 54, s.right - s.left, 200, Color("6d80c8"))
	s.cam = real
	# The stadium waits at the bottom.
	var stand: Texture2D = art.stand_a if int(t * 7.0) % 2 else art.stand_b
	s.on(Stage.FAR)
	var floor_ := hill(800.0)
	for k in 4:
		s.pic(stand, Vector2(400.0 + k * 300.0, floor_ - 112.0))
		s.rect(400.0 + k * 300.0, floor_ - 116, 300, 5, Color("1d2350"))
		s.rect(400.0 + k * 300.0, floor_ - 116, 300, 1, Color("ffd23f"))
		s.rect(400.0 + k * 300.0, floor_ - 29, 300, 40, Color("27406f"))
	_rings(s, Vector2(858, floor_ - 146), func(_i: int) -> float: return 1.0)
	s.on(Stage.SHINE)
	s.flashes(t, 420.0, 1000.0, floor_ - 108.0, floor_ - 36.0, 0.24)
	for k in 5:
		s.beam(Vector2(440.0 + k * 130.0, floor_ - 112.0), sin(t * 0.9 + k * 2.1) * 0.07, 220.0, 24.0, Color(0.65, 0.75, 1.0, 0.3))
	s.fireworks(t, [[7.1, 560, floor_ - 176, 38.0, 0], [7.3, 760, floor_ - 182, 40.0, 1], [7.6, 660, floor_ - 190, 42.0, 2, "crackle"], [7.8, 880, floor_ - 178, 40.0, 0, "willow"], [8.0, 600, floor_ - 180, 40.0, 4]], floor_ - 90.0)
	s.on(Stage.NEAR)
	if s.right > 0.0:
		slope(s, func(px: float) -> float: return hill(px) if px > 0.0 else 400.0, ["ffffff", "dfe6fb", "c3cdf0", "a5b3e2"], 6.0)
		grain(s, func(px: float) -> float: return hill(px) if px > 0.0 else 900.0, Color("93a6e6"), 3, 9.0)
		# Lines across the hill every so often, red where a great jump lands.
		for k in 9:
			var px := 200.0 + k * 50.0
			s.poly([Vector2(px, hill(px)), Vector2(px + 4, hill(px + 4)), Vector2(px - 6, hill(px) + 40), Vector2(px - 10, hill(px) + 40)], Color("e8413a") if k == 5 else Color("4a86e0"))
		for k in 24:
			var px := 60.0 + k * 34.0
			s.rect(px, hill(px) - 7, 2, 8, Sprites.INK)
			s.rect(px, hill(px) - 8, 2, 2, Color("ffd23f") if k % 2 else Color("ff7a2f"))
	_ramp(s, t)
	var pose := Figure.timed([[0.0, "seat"], [0.5, "seat"], [0.95, "inrun"], [OFF - 0.18, "inrun"], [OFF + 0.12, "leap"], [OFF + 0.6, "fly"], [DOWN - 0.45, "fly"], [DOWN - 0.05, "telemark"], [DOWN + 0.7, "telemark"], [DOWN + 1.05, "cheer"], [8.2, "wave"], [8.5, "cheer"]], t)
	var tilt := atan(0.62) / TAU
	if flying:
		tilt = lerpf(0.018, 0.075, u) - 0.03 * ease_(t, OFF + 0.2, OFF + 0.8) * (1.0 - ease_(t, DOWN - 0.6, DOWN))
	elif t < OFF:
		tilt = atan((ramp(at.x + 5.0) - ramp(at.x - 5.0)) / 10.0) / TAU
	else:
		tilt = atan((hill(at.x + 5.0) - hill(at.x - 5.0)) / 10.0) / TAU
		s.spray(at + Vector2(-12, 0), t, Vector2(-1.0, -0.6), 40, 170.0 * exp(-(t - DOWN) * 1.6), 9)
	if t > DOWN and t < DOWN + 0.8:
		for i in 50:
			var age := t - DOWN
			var p := Vector2(LAND, hill(LAND)) + Vector2(-0.5 + Stage.dice(i, 42) * 2.0, -Stage.dice(i, 41)) * 130.0 * age + Vector2(0, 140.0 * age * age)
			s.rect(p.x, p.y, 2.0 + float(i % 2), 2.0 + float(i % 2), Color(1, 1, 1, 1.0 - age / 0.8))
	s.figure(at, pose, "ice", "skis", tilt)
	if t > 1.6 and t < DOWN:
		# Air rushing past.
		s.on(Stage.GLARE)
		var way := (_flyer(t + 0.02) - _flyer(t - 0.02)).normalized()
		for i in 18:
			var f := fposmod(Stage.dice(i, 51) + t * (1.6 + Stage.dice(i, 52)), 1.0)
			var p := real - way * (f * 440.0 - 220.0) + way.orthogonal() * (Stage.dice(i, 53) - 0.5) * 190.0
			s.line(p, p - way * (26.0 + 24.0 * Stage.dice(i, 54)), Color(0.75, 0.85, 1.0, 0.3 * ease_(t, 1.6, 2.6)), 1.0)
	s.on(Stage.GLARE, 0.0)
	s.flakes(t, 40, Vector2(-50, 24), Color(1, 1, 1, 0.55))
	if t > OFF + 0.5:
		# How far, counted as they fly.
		var feet := int((408.0 + luck * 62.0) * clampf((t - OFF) / (DOWN - OFF), 0.0, 1.0))
		s.cam = Vector2.ZERO
		s.zoom = 1.0
		s.on(Stage.WORDS, 0.0)
		s.words("%d ft" % feet, Vector2(s.right - 44.0, -62), 26.0, Color("ffd23f") if t > DOWN else Color.WHITE, Sprites.INK)
	if t > CUT - 0.18:
		s.on(Stage.WORDS, 0.0)
		s.rect(-400, -200, 800, 400, Color(1, 1, 1, (t - CUT + 0.18) / 0.18))

## The ramp on its tower, lit along the edge.
func _ramp(s: Stage, t: float) -> void:
	if s.left > 20.0:
		return
	for k in 11:
		var x := -400.0 + k * 40.0
		if x < -4.0:
			s.rect(x, ramp(x) + 6, 4, 500, Color("34427e"))
			s.rect(x, ramp(x) + 6, 1, 500, Color("6d80c8"))
			for j in 9:
				s.line(Vector2(x + 2, ramp(x) + 10 + j * 44.0), Vector2(minf(x + 42, 0.0), ramp(x) + 40 + j * 44.0), Color("2a3570"), 1.0)
	var from := maxf(-420.0, floorf(s.left / 6.0) * 6.0)
	var top_ := []
	var under := []
	var x := from
	while x < 0.0:
		top_.append(Vector2(x, ramp(x)))
		under.push_front(Vector2(x, ramp(x) + 9.0))
		x += 6.0
	top_.append(Vector2(0, ramp(0.0)))
	under.push_front(Vector2(0, ramp(0.0) + 9.0))
	if top_.size() > 2:
		s.poly(top_.map(func(p: Vector2) -> Vector2: return p + Vector2(0, -1)) + under.map(func(p: Vector2) -> Vector2: return p + Vector2(0, 1)), Sprites.INK)
		s.poly(top_ + under, Color("e9eef8"))
		for i in top_.size() - 1:
			s.line(top_[i] + Vector2(0, 7), top_[i + 1] + Vector2(0, 7), Color("2b6fdb"), 3.0)
			if posmod(int(top_[i].x / 6.0), 4) == 0:
				s.rect(top_[i].x, top_[i].y + 6, 2, 2, Color("ffd23f") if (int(top_[i].x / 24.0) + int(t * 14.0)) % 4 else Color.WHITE)
	if s.left < -340.0:
		# The bar they sit on, and the lights.
		s.rect(-388, ramp(-376.0) - 8, 14, 3, Color("ffd23f"))
		s.block(-430, ramp(-400.0) - 66, 34, 72, Color("27406f"))
		s.rect(-430, ramp(-400.0) - 66, 34, 4, Color.WHITE)
		s.rect(-424, ramp(-400.0) - 52, 22, 12, Color("ffd76a"))
		s.block(-352, ramp(-352.0) - 40, 8, 16, Color("30344f"))
		s.rect(-349, ramp(-352.0) - 24, 2, 26, Sprites.INK)
		s.rect(-350, ramp(-352.0) - 38, 4, 5, Color("6a2430") if t > 0.6 else Color("ff4a3a"))
		s.rect(-350, ramp(-352.0) - 31, 4, 5, Color("35e060") if t > 0.6 else Color("1f4a34"))

# ---------------------------------------------------------------- the podium

func _podium(s: Stage, t: float) -> void:
	s.cam = Vector2(0, lerpf(14.0, -4.0, ease_(t, 0.0, 2.4)))
	s.zoom = lerpf(1.5, 1.0, ease_(t, 0.0, 2.6))
	_back(s, t + 9.0, 1.0)
	s.on(Stage.SHINE, 0.8)
	for k in 6:
		s.beam(Vector2(-200.0 + k * 80.0, 20.0), sin(t * 1.1 + k * 1.9) * 0.08 + (k - 2.5) * -0.02, 210.0, 24.0, Color(0.75, 0.8, 1.0, 0.36))
	var sky := []
	for k in 24:
		var side := -1.0 if k % 2 else 1.0
		sky.append([-0.6 + k * 0.21, side * (74.0 + Stage.dice(k, 6) * 76.0), -34.0 - Stage.dice(k, 7) * 44.0, 32.0 + Stage.dice(k, 8) * 16.0, k * 5 + int(k / 3.0), ["willow", "ball", "crackle", "ball", "ring"][k % 5]])
	var light := s.fireworks(t, sky, 0.0)
	s.on(Stage.FAR)
	_rings(s, Vector2(0, -56), func(_i: int) -> float: return 1.0)
	s.on(Stage.FAR, 0.9)
	var stand: Texture2D = art.stand_a if int(t * 8.0) % 2 else art.stand_b
	for i in range(floori(s.left / 300.0), ceili(s.right / 300.0)):
		s.pic(stand, Vector2(i * 300.0 + 20.0, -14))
	s.rect(s.left, -17, s.right - s.left, 5, Color("1d2350"))
	s.rect(s.left, -17, s.right - s.left, 1, Color("ffd23f"))
	s.on(Stage.SHINE, 0.9)
	s.flashes(t, s.left, s.right, -10.0, 50.0, 0.26)
	s.on(Stage.NEAR)
	var snow := Color("aab8e6").lerp(Color("fff0d8"), minf(0.75, 0.2 + light * 0.2))
	s.rect(s.left, 50, s.right - s.left, 90, snow)
	s.rect(s.left, 50, s.right - s.left, 2, Color.WHITE)
	for k in 10:
		s.flag(Vector2((72.0 + k / 2 * 26.0) * (1.0 if k % 2 else -1.0), 52.0), 60.0, 20, 14, k, t)
	for p: Array in [[-40.0, 22.0, "2", Color("c3c9dd"), "green"], [40.0, 15.0, "3", Color("c98a4b"), "gold"], [0.0, 34.0, "1", Color("ffd23f"), "ice"]]:
		var x: float = p[0]
		var top_: float = 64.0 - p[1]
		s.block(x - 19, top_, 38, p[1], p[3])
		s.rect(x - 19, top_, 38, 3, Color.WHITE)
		s.rect(x + 13, top_ + 3, 6, p[1] - 3.0, p[3].darkened(0.2))
		s.words(p[2], Vector2(x, top_ + p[1] / 2.0 + 2.0), 17.0, Sprites.INK)
		var first: bool = p[2] == "1"
		var up := ease_(t, 0.5, 0.8) if first else ease_(t, 1.2, 1.5)
		var hop := absf(sin(t * 6.0)) * 5.0 * up if first else 0.0
		var pose := Figure.mix("calm", "podium", up * (0.75 + 0.25 * sin(t * 6.0 + x)))
		s.figure(Vector2(x, top_ - hop), pose, p[4], "", 0.0, false, true)
		# The medal on its ribbon.
		var chest := Vector2(x, top_ - hop - 21.0)
		s.line(chest + Vector2(-3, -6), chest, Color("c8322a"), 1.0)
		s.line(chest + Vector2(3, -6), chest, Color("c8322a"), 1.0)
		s.rect(chest.x - 3, chest.y - 1, 6, 6, Sprites.INK)
		s.rect(chest.x - 2, chest.y, 4, 4, p[3])
		s.on(Stage.GLARE)
		if first:
			s.glow(chest + Vector2(0, 2), 14.0 + 4.0 * sin(t * 7.0), Color(1.0, 0.85, 0.3, 0.7))
			s.glow(Vector2(x, top_ - 18.0), 46.0, Color(1.0, 0.8, 0.4, 0.22))
		s.on(Stage.NEAR)
	for k in 6:
		var x := (92.0 + k / 2 * 30.0) * (1.0 if k % 2 else -1.0)
		s.flame(Vector2(x, 56), 46.0, 12.0, t, ease_(t, 0.3, 0.5) * (0.75 + 0.25 * sin(t * 8.0 + k)))
	s.on(Stage.GLARE)
	s.confetti(t, 0.1, 170, Rect2(-210, -100, 420, 200))
	if t < 0.3:
		s.rect(s.left, s.top, s.right - s.left, s.bottom - s.top, Color(1, 1, 1, 1.0 - t / 0.3))
	s.on(Stage.NEAR, 1.25)
	s.front_row(88.0, t, 1.0, 9)
	result(s, t, 1.6, ["Gold for %s!" % winner], Vector2(0, 59))
