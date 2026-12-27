class_name XGamesShow
extends Show
## Loud, dark and neon. A giant X lights up stroke by stroke, a snowmobile flips over it,
## and a snowboarder spins across the night in slow motion.

const PINK := Color("ff4fa0")
const LIME := Color("a6ff3f")
const AQUA := Color("4fd3e8")
const LIP := 210.0
const LAND := 560.0
const GO := 0.9              ## the rider drops in
const UP := 2.75             ## leaves the lip
const DOWN := 6.35           ## lands

func _init() -> void:
	long = [9.5, 10.5]
	tint = PINK

func paint() -> Dictionary:
	return {"sky": Scenery.sky(Scenery.NEON, 520, 260, 70),
		"far": Scenery.range_of(560, 100, 1.0, ["6a3f8f", "4d2b73", "361d58", "251342"], 41),
		"near": Scenery.range_of(700, 90, 0.9, ["8a6cc4", "6148a0", "44307c", "2e1f5a"], 52),
		"woods": Scenery.pines(420, 50, ["2c2a5c", "1b1640", "7a63b8", "1a1030"], 6),
		"stand_a": Scenery.stand(300, 6, "2a1850", 0.35, 5, 0), "stand_b": Scenery.stand(300, 6, "2a1850", 0.35, 5, 1)}

func scene(s: Stage, part: int, t: float) -> void:
	if part == 0:
		_opening(s, t)
	else:
		_big_air(s, t)

func _back(s: Stage, t: float, lit: float, moon := Vector2.INF) -> void:
	s.on(Stage.FAR, 0.0)
	s.strip(art.sky, -130.0)
	if moon != Vector2.INF:
		_moon(s, moon)
	s.on(Stage.FAR, 0.1)
	s.strip(art.far, -66.0)
	s.on(Stage.FAR, 0.3)
	s.strip(art.near, -48.0)
	s.on(Stage.FAR, 0.6)
	s.strip(art.woods, -14.0)
	s.rect(s.left, 34, s.right - s.left, 100, Color("4b3a86"))
	s.on(Stage.SHINE, 0.4)
	for k in 6:
		var col: Color = [PINK, AQUA, LIME][k % 3]
		s.beam(Vector2(-170.0 + k * 68.0 + s.cam.x * 0.4, 40.0), sin(t * 1.9 + k * 1.3) * 0.11, 200.0, 16.0, Color(col, 0.42 * lit))

## One stroke of the big X, from corner to corner, with light tubes along it.
func _stroke(s: Stage, at: Vector2, half: Vector2, col: Color, lit: float, t: float) -> void:
	var a := at - half
	var b := at + half
	var w := 11.0
	s.poly([a + Vector2(-w - 2, -2), a + Vector2(w + 2, -2), b + Vector2(w + 2, 2), b + Vector2(-w - 2, 2)], Sprites.INK)
	s.poly([a + Vector2(-w, 0), a + Vector2(w, 0), b + Vector2(w, 0), b + Vector2(-w, 0)], Color("3a2a66").lerp(col, lit))
	s.poly([a + Vector2(-w, 0), a + Vector2(-w + 5, 0), b + Vector2(-w + 5, 0), b + Vector2(-w, 0)], Color("4d3a80").lerp(col.lightened(0.5), lit))
	for k in 9:
		var p := a.lerp(b, (k + 0.5) / 9.0) + Vector2(2, 0)
		var on_ := lit > 0.5 and posmod(k - int(t * 12.0), 4) != 0
		s.rect(p.x - 2, p.y - 2, 4, 4, Color.WHITE if on_ else Color("2a1c4e").lerp(col.darkened(0.3), lit))

func _big_x(s: Stage, at: Vector2, big: float, one: float, two: float, t: float) -> void:
	var half := Vector2(34, 50) * big
	_stroke(s, at, Vector2(half.x, -half.y), AQUA, two, t)
	_stroke(s, at, half, PINK, one, t)

func _opening(s: Stage, t: float) -> void:
	var one := float(t > 1.0) * (1.0 if t > 1.35 else float(int(t * 24.0) % 2))
	var two := float(t > 1.8) * (1.0 if t > 2.1 else float(int(t * 24.0) % 2))
	var party := ease_(t, 2.4, 3.0)
	var beat := maxf(0.0, sin(t * TAU * 1.9)) * party
	s.cam = Vector2(0, lerpf(6.0, -8.0, ease_(t, 0.0, 3.0))) + shake(t, 1.0, 4.0) + shake(t, 1.8, 5.0) + shake(t, 5.2, 3.0)
	s.zoom = lerpf(1.35, 1.0, ease_(t, 0.4, 3.2)) + beat * 0.012
	_back(s, t, party)
	var light := s.fireworks(t, [[3.2, -120, -60, 30.0, 4], [3.4, 122, -58, 30.0, 2], [4.4, -80, -76, 32.0, 3, "crackle"], [5.0, 88, -74, 32.0, 4, "ring"], [6.0, -130, -62, 38.0, 2], [6.3, 128, -62, 38.0, 4],
		[6.9, -60, -80, 34.0, 3, "ring"], [7.2, 62, -78, 34.0, 5, "crackle"], [7.7, -118, -60, 40.0, 4, "willow"], [7.9, 118, -60, 40.0, 2, "willow"], [8.4, 0, -84, 36.0, 3]], 20.0)
	s.on(Stage.FAR)
	var stand: Texture2D = art.stand_a if int(t * (4.0 + 4.0 * party)) % 2 else art.stand_b
	for x0: float in [-410.0, 110.0]:
		s.pic(stand, Vector2(x0, -6))
		s.rect(x0, -10, 300, 4, Sprites.INK)
		s.rect(x0, -10, 300, 1, PINK if beat > 0.4 else AQUA)
	s.on(Stage.SHINE)
	s.flashes(t, s.left, -112.0, -4.0, 38.0, 0.16 * party)
	s.flashes(t + 5.0, 112.0, s.right, -4.0, 38.0, 0.16 * party)
	s.on(Stage.NEAR)
	var snow := Color("5b48a0").lerp(Color("d9b8ff"), minf(0.75, 0.25 * party + light * 0.35 + beat * 0.15))
	# The X stands on a mound with a ramp on each side.
	s.rect(s.left, 42, s.right - s.left, 90, snow)
	s.rect(s.left, 42, s.right - s.left, 2, snow.lightened(0.3))
	s.poly([Vector2(-76, 46), Vector2(-52, 32), Vector2(52, 32), Vector2(76, 46)], snow.lightened(0.18))
	for x: float in [-30.0, 28.0]:
		s.rect(x, 20, 3, 14, Sprites.INK)
	_big_x(s, Vector2(0, -20), 1.0, one, two, t)
	for side: float in [-1.0, 1.0]:
		s.poly([Vector2(side * 158, 46), Vector2(side * 104, 46), Vector2(side * 104, 18), Vector2(side * 118, 30)], Sprites.INK)
		s.poly([Vector2(side * 154, 45), Vector2(side * 106, 45), Vector2(side * 106, 21), Vector2(side * 119, 32)], snow.lightened(0.3))
		s.line(Vector2(side * 105, 21), Vector2(side * 105, 45), LIME, 2.0)
	for i in 22:
		s.rect(s.left + Stage.dice(i, 8) * (s.right - s.left), 52.0 + Stage.dice(i, 9) * 40.0, 6, 1, snow.darkened(0.15))
	s.words("X GAMES", Vector2(0, 58), 24.0, Color.WHITE if two else Color("3a2a66"), Color(PINK if beat > 0.3 else Color("8c2f86"), party))
	# Fire on the beat.
	for k in 8:
		var x := (62.0 + k / 2 * 30.0) * (1.0 if k % 2 else -1.0)
		var go := maxf(0.0, sin((t - 3.0 - k / 2 * 0.13) * TAU * 0.95)) * party
		if t > 6.6:
			go = maxf(go, 0.85)
		s.flame(Vector2(x, 47), 44.0, 10.0, t, go if go > 0.15 else 0.0)
	# The snowmobile, up one ramp, over the X and down the other side.
	if t > 2.6 and t < 6.2:
		var at: Vector2
		var turn := 0.0
		if t < 3.5:
			var u := (t - 2.6) / 0.9
			at = Vector2(lerpf(-290.0, -104.0, u), 44.0 - 26.0 * smoothstep(0.72, 1.0, u))
			turn = -0.09 * smoothstep(0.7, 1.0, u)
		elif t < 5.2:
			var u := (t - 3.5) / 1.7
			at = Vector2(lerpf(-104.0, 108.0, u), 18.0 - sin(u * PI) * 68.0 + 4.0 * u)
			turn = lerpf(-0.09, -0.93, smoothstep(0.05, 0.95, u))
		else:
			var u := (t - 5.2) / 0.8
			at = Vector2(lerpf(108.0, 330.0, u), 22.0 + 22.0 * smoothstep(0.0, 0.22, u))
			turn = 0.07 * (1.0 - smoothstep(0.1, 0.4, u))
		s.on(Stage.SHINE)
		var ahead := Vector2.RIGHT.rotated(turn * TAU)
		s.glow(at + Vector2(0, -14) + ahead * 26.0, 26.0, Color(1.0, 0.95, 0.7, 0.8))
		s.on(Stage.NEAR)
		s.spray(at + Vector2(-16, 0), t, Vector2(-1.0, -0.6).rotated(turn * TAU), 40, 150.0 if t < 3.6 or t > 5.2 else 60.0, 3)
		s.sled(at, "violet", turn)
	# Two snowboarders cross in the air.
	for k in 2:
		var u := (t - 6.7 - k * 0.12) / 1.5
		if u > 0.0 and u < 1.25:
			var way := 1.0 if k == 0 else -1.0
			var at := Vector2(way * lerpf(-104.0, 112.0, u), 20.0 - sin(minf(u, 1.0) * PI) * (58.0 + k * 14.0) + maxf(0.0, u - 1.0) * 90.0)
			var pose := Figure.timed([[0.0, "crouch"], [0.2, "ride"], [0.4, "grab"], [0.75, "grab"], [1.0, "stomp"], [1.2, "ride"]], u)
			s.figure(at, pose, ["pink", "ice"][k], "board", -way * smoothstep(0.08, 0.9, u) * 2.0, k == 1)
	if t > 8.5:
		for k in 2:
			s.figure(Vector2([-88.0, 88.0][k], 72.0), Figure.mix("rider_cheer", "ride", 0.5 + 0.5 * sin(t * 7.0 + k)), ["ice", "pink"][k], "board", 0.0, k == 1)
	s.on(Stage.GLARE)
	if one:
		s.glow(Vector2(0, -20), 90.0, Color(PINK, 0.22 + 0.12 * beat))
	if two:
		s.glow(Vector2(0, -20), 90.0, Color(AQUA, 0.2 + 0.12 * beat))
	for at: float in [1.0, 1.8]:
		if t > at and t < at + 0.12:
			s.rect(s.left, s.top, s.right - s.left, s.bottom - s.top, Color(1, 1, 1, 0.5))
	s.confetti(t, 6.6, 110, Rect2(-190, -100, 380, 190))
	s.on(Stage.NEAR, 1.25)
	s.front_row(85.0, t, lerpf(0.3, 1.0, party), 6)
	s.on(Stage.GLARE, 1.25)
	# Phones held up in the front row.
	for i in range(floori(s.left / 37.0), ceili(s.right / 37.0)):
		if Stage.dice(i, 91) > 0.45:
			var p := Vector2(i * 37.0 + Stage.dice(i, 92) * 14.0, 62.0 + Stage.dice(i, 93) * 5.0 + sin(t * 2.0 + i) * 1.5)
			s.rect(p.x, p.y, 5, 8, Color(0.75, 0.9, 1.0, 0.9))
			s.glow(p + Vector2(2, 4), 9.0, Color(0.5, 0.7, 1.0, 0.4))

func _moon(s: Stage, at: Vector2) -> void:
	for k in 33:
		var y := -33.0 + k * 2.0
		var w := sqrt(maxf(0.0, 33.0 * 33.0 - y * y))
		s.rect(at.x - w, at.y + y, w * 2.0, 2, Color("ffe9f6") if k < 22 else Color("f6c9e8"))
	for spot: Array in [[-14, -10, 9, 6], [8, 6, 12, 7], [-6, 15, 7, 4], [13, -15, 6, 5]]:
		s.rect(at.x + spot[0], at.y + spot[1], spot[2], spot[3], Color("eab8dc"))
	s.on(Stage.SHINE, 0.0)
	s.glow(at, 74.0, Color(0.9, 0.5, 0.8, 0.22))

# ---------------------------------------------------------------- big air

static func ground(x: float) -> float:
	if x < 130.0:
		return 0.62 * (x - 130.0) if x > -60.0 else -117.8 + 0.12 * (x + 60.0)
	if x < LIP:
		var u := (x - 130.0) / (LIP - 130.0)
		return 0.62 * 80.0 * (u - 1.15 * u * u) + 4.0 * u
	if x < LAND - 90.0:
		return 96.0
	return 40.0 + 0.55 * (x - LAND + 90.0) if x < LAND + 60.0 else 40.0 + 82.5 + 0.55 * 45.0 * (1.0 - exp(-(x - LAND - 60.0) / 45.0))

static func _rider(t: float) -> Vector2:
	var x := 0.0
	if t < GO:
		x = -92.0 + 4.0 * t
	elif t < UP:
		var u := (t - GO) / (UP - GO)
		x = lerpf(-88.4, LIP, u * u * 0.8 + u * 0.2)
	elif t < DOWN:
		x = lerpf(LIP, LAND, (t - UP) / (DOWN - UP))
	else:
		x = LAND + 150.0 * (1.0 - exp(-(t - DOWN) / 0.75))
	var y := ground(x)
	if t >= UP and t < DOWN:
		var u := (t - UP) / (DOWN - UP)
		y = lerpf(ground(LIP - 0.01), ground(LAND), u) - 4.0 * u * (1.0 - u) * 118.0
	return Vector2(x, y)

func _big_air(s: Stage, t: float) -> void:
	var at := _rider(t)
	var u := clampf((t - UP) / (DOWN - UP), 0.0, 1.0)
	var flying := t >= UP and t < DOWN
	var over := ease_(t, 7.5, 8.4)
	s.zoom = lerpf(1.35, 1.1, ease_(t, 0.8, 2.4)) + 0.32 * smoothstep(0.1, 0.45, u) * (1.0 - smoothstep(0.75, 1.0, u)) + 0.15 * over
	var look := at + Vector2(24.0, -22.0) + shake(t, DOWN, 7.0)
	# Sideways the camera follows closely. Up and down it lags, so the jump feels high.
	look.y = lerpf(at.y - 22.0, at.y + 8.0, sin(u * PI)) + shake(t, DOWN, 7.0).y - 8.0 * over
	var real := look
	s.cam = Vector2(real.x * 0.5, clampf(real.y * 0.4, -45.0, 12.0))
	# The rider flies across a huge moon.
	_back(s, t, 0.8, Vector2(lerpf(74.0, -62.0, u), -26.0))
	s.cam = real
	var light := s.fireworks(t, [[6.4, LAND - 40, 10, 34.0, 4], [6.5, LAND + 150, 6, 34.0, 2], [7.0, LAND + 60, -10, 38.0, 3, "crackle"], [7.6, LAND + 10, 14, 34.0, 2, "ring"], [7.9, LAND + 220, 10, 38.0, 4],
		[8.4, LAND + 110, -4, 42.0, 5, "crackle"], [8.8, LAND + 30, 4, 42.0, 0, "willow"], [9.0, LAND + 230, 0, 42.0, 4, "willow"], [9.5, LAND + 140, 0, 36.0, 3]], 110.0)
	s.on(Stage.FAR)
	# The tower the ramp stands on.
	if s.left < LIP + 20.0:
		for k in 13:
			var x := -108.0 + k * 26.0
			if x < LIP:
				var y := ground(x) + 4.0
				s.line(Vector2(x, y), Vector2(x, 190), Color("5b48a0"), 2.0)
				if x + 26.0 < LIP:
					for j in 8:
						s.line(Vector2(x, y + j * 32.0), Vector2(x + 26, y + j * 32.0 + 40.0), Color("44307c"), 1.0)
		_big_x(s, Vector2(60, 60), 0.62, 1.0, 1.0, t)
	# Stands around the landing.
	if s.right > LAND - 130.0:
		var pic: Texture2D = art.stand_a if int(t * 8.0) % 2 else art.stand_b
		for k in 2:
			s.pic(pic, Vector2(LAND - 40.0 + k * 300.0, 62.0))
			s.rect(LAND - 40.0 + k * 300.0, 58, 300, 4, Sprites.INK)
			s.rect(LAND - 40.0 + k * 300.0, 58, 300, 1, PINK)
			s.rect(LAND - 40.0 + k * 300.0, 108, 300, 90, Color("2a1850"))
		_big_x(s, Vector2(LAND + 215, 58), 0.8, 1.0, 1.0, t)
	s.on(Stage.SHINE)
	s.flashes(t, LAND - 40.0, LAND + 400.0, 64.0, 108.0, 0.2 if u > 0.3 else 0.05)
	s.on(Stage.NEAR)
	for k in 6:
		var x := LAND + 40.0 + k * 34.0
		var power := ease_(t, DOWN + 0.05 + k * 0.05, DOWN + 0.3 + k * 0.05) * (0.8 + 0.2 * sin(t * 9.0 + k)) * (1.0 - ease_(t, 9.4, 9.9))
		s.flame(Vector2(x, ground(x) + 3.0), 58.0, 12.0, t, power)
	_hill(s, light)
	var turn := 0.0
	var pose := Figure.timed([[0.0, "ride"], [GO - 0.1, "ride"], [GO + 0.3, "crouch"], [UP - 0.25, "crouch"], [UP, "ride"], [UP + 0.5, "grab"], [DOWN - 0.8, "grab"], [DOWN - 0.25, "ride"], [DOWN, "stomp"], [DOWN + 0.45, "stomp"], [DOWN + 0.9, "ride"], [7.9, "ride"], [8.2, "rider_cheer"], [8.5, "ride"], [8.8, "rider_cheer"], [9.1, "ride"], [9.4, "rider_cheer"], [9.7, "ride"], [10.0, "rider_cheer"], [10.4, "ride"]], t)
	var tilt := atan((ground(at.x + 5.0) - ground(at.x - 5.0)) / 10.0) / TAU
	if flying:
		# Three flips, quickest in the middle.
		turn = lerpf(-0.07, -3.0 + 0.08, smoothstep(0.02, 0.97, u))
		for k in range(5, 0, -1):
			# Where the rider just was, fading behind.
			var past := _rider(t - k * 0.05)
			if t - k * 0.05 > UP:
				s.rect(past.x - 2 - k * 0.3, past.y - 16, 4, 4, Color([PINK, AQUA, LIME][k % 3], 0.75 - k * 0.12))
	elif absf(at.x - LIP) < 3.0:
		turn = -0.07
	else:
		turn = tilt
		s.rect(at.x - 16, at.y + 2, 32, 2, Color(0.1, 0.05, 0.3, 0.4))
	if t > GO and t < UP or t > DOWN and t < 8.0:
		s.spray(at + Vector2(-12, 0), t, Vector2(-1.0, -0.7), 36, 90.0 if t < UP else 170.0 * (1.0 - ease_(t, DOWN + 0.3, 7.8)), 4)
	if t > DOWN and t < DOWN + 0.8:
		for i in 64:
			var age := t - DOWN
			var p := Vector2(LAND, ground(LAND)) + Vector2(-0.8 + Stage.dice(i, 42) * 2.4, -Stage.dice(i, 41)) * 170.0 * age + Vector2(0, 160.0 * age * age)
			s.rect(p.x, p.y, 2.0 + float(i % 3), 2.0 + float(i % 3), Color(Color.WHITE if i % 3 else Color("e6c8ff"), 1.0 - age / 0.8))
	s.figure(at, pose, "pink", "board", turn)
	s.on(Stage.GLARE)
	if flying:
		s.glow(at + Vector2(0, -16), 34.0, Color(PINK, 0.25))
		if dice_flash(t):
			s.rect(s.left, s.top, s.right - s.left, s.bottom - s.top, Color(1, 1, 1, 0.12))
	s.confetti(t, DOWN + 0.2, 120, Rect2(real.x - 170, real.y - 110, 340, 230))
	s.on(Stage.GLARE, 0.0)
	s.flakes(t, 34, Vector2(-30, 26), Color(1, 1, 1, 0.5))
	var score := 91.0 + luck * 8.5
	var shown := score * minf(1.0, (t - 7.9) / 0.9)
	if t > 7.8:
		result(s, t, 7.8, ["%.2f" % maxf(0.0, shown), "%s wins the big air" % winner if t > 8.8 else winner], Vector2(-74, -72))

static func dice_flash(t: float) -> bool:
	return Stage.dice(int(t * 14.0), 77) > 0.82

## The ramp, the gap and the landing, lit from below in pink.
func _hill(s: Stage, light: float) -> void:
	var snow := Color("cdb6f5").lerp(Color.WHITE, minf(0.7, light * 0.4 + 0.15))
	var dark := Color("6148a0")
	# The run in, as a thick deck.
	if s.left < LIP + 10.0:
		var from := maxf(-124.0, floorf(s.left / 6.0) * 6.0)
		var top_ := []
		var under := []
		var x := from
		while x < LIP:
			top_.append(Vector2(x, ground(x)))
			under.push_front(Vector2(x, ground(x) + 9.0))
			x += 6.0
		top_.append(Vector2(LIP, ground(LIP - 0.01)))
		under.push_front(Vector2(LIP, ground(LIP - 0.01) + 12.0))
		if top_.size() > 2:
			s.poly(top_.map(func(p: Vector2) -> Vector2: return p + Vector2(0, -1)) + under.map(func(p: Vector2) -> Vector2: return p + Vector2(0, 1)), Sprites.INK)
			s.poly(top_ + under, snow)
			for i in top_.size() - 1:
				s.line(top_[i] + Vector2(0, 8), top_[i + 1] + Vector2(0, 8), PINK, 2.0)
				if i % 3 == 0:
					s.rect(top_[i].x, top_[i].y + 3, 6, 1, Color("a58be0"))
		# A hut at the top, and the word on the lip.
		s.block(-128, -166, 30, 44, Color("2a1c4e"))
		s.rect(-128, -166, 30, 5, PINK)
		s.words("X", Vector2(-113, -146), 24.0, AQUA)
		s.block(LIP - 12, ground(LIP - 0.01) + 11, 13, 60, Color("8c2f86"))
		for k in 6:
			s.rect(LIP - 12, ground(LIP - 0.01) + 13 + k * 10, 13, 4, PINK)
	# The landing.
	if s.right > LAND - 120.0:
		var a := LAND - 90.0
		s.poly([Vector2(a, 41), Vector2(a - 7, 48), Vector2(a - 22, 220), Vector2(a + 6, 220)], dark)
		var line := func(x: float) -> float: return ground(maxf(x, a + 0.01))
		var from := maxf(a, s.left)
		var pts := []
		var x := from
		while x < s.right + 8.0:
			pts.append(Vector2(x, line.call(x)))
			x += 8.0
		if pts.size() > 1:
			for k in 3:
				var shape := pts.map(func(p: Vector2) -> Vector2: return p + Vector2(0, [0.0, 3.0, 30.0][k]))
				shape.append(Vector2(pts[-1].x, 300))
				shape.append(Vector2(pts[0].x, 300))
				s.poly(shape, [Color.WHITE, snow, snow.lerp(dark, 0.35)][k])
			for p: Vector2 in pts:
				if int(p.x / 8.0) % 2:
					s.rect(p.x, line.call(p.x) + 12.0, 6, 2, PINK)
				s.rect(p.x + 3, line.call(p.x) + 24.0 + Stage.dice(int(p.x), 1) * 40.0, 7, 1, dark.lerp(snow, 0.4))
	if s.right > LIP and s.left < LAND:
		s.poly([Vector2(LIP + 2, 170), Vector2(LAND - 95, 170), Vector2(LAND - 95, 300), Vector2(LIP + 2, 300)], dark)
