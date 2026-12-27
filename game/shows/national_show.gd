class_name NationalShow
extends Show
## The whole country is watching: a stone gate with flags at dusk, skiers with torches coming down the mountain,
## and a downhill race with a huge jump into a full arena.

const LIP := 1010.0
const LAND := 1290.0
const FINISH := 1640.0

func _init() -> void:
	long = [9.0, 10.4]

func paint() -> Dictionary:
	return {"dusk": Scenery.sky(Scenery.DUSK, 520, 300, 90), "day": Scenery.sky(["2f6fc4", "4a90e2", "8fc1ef", "ffe2b8"]),
		"far_dusk": Scenery.range_of(560, 110, 1.0, ["7c8ac6", "5e6cae", "465494", "35417c"], 21),
		"hill_dusk": Scenery.range_of(700, 150, 0.95, ["aab8e6", "8496cf", "6275b4", "46568f"], 33, 0.8),
		"far": Scenery.range_of(560, 120, 1.0, ["ffffff", "e6f0fb", "c6daf2", "a3c1e8"], 21),
		"hill": Scenery.range_of(700, 110, 0.9, ["ffffff", "eef4fd", "d6e4f7", "b4cbec"], 33),
		"woods_dusk": Scenery.pines(420, 58, ["2c5564", "1c3350", "a3b2e0", "2a2038"], 8),
		"woods": Scenery.pines(420, 60, ["23806a", "14524a", "ffffff", "5b3a29"], 8),
		"tree": Scenery.pines(52, 88, ["23806a", "14524a", "ffffff", "5b3a29"], 3, 52),
		"stand_a": Scenery.stand(300, 5, "50557a", 0.0, 1, 0), "stand_b": Scenery.stand(300, 5, "50557a", 0.0, 1, 1),
		"dark_a": Scenery.stand(300, 6, "2a3060", 0.35, 2, 0), "dark_b": Scenery.stand(300, 6, "2a3060", 0.35, 2, 1)}

func scene(s: Stage, part: int, t: float) -> void:
	if part == 0:
		_opening(s, t)
	else:
		_race(s, t)

## The way the torches come down, on the hill behind.
static func _trail(x: float) -> Vector2:
	return Vector2(42.0 + sin(x * 11.0) * lerpf(4.0, 46.0, x), lerpf(-116.0, -14.0, x))

func _opening(s: Stage, t: float) -> void:
	var down := ease_(t, 1.2, 4.6)
	s.cam = Vector2(lerpf(-34.0, 0.0, down), lerpf(-84.0, -6.0, down))
	s.zoom = lerpf(1.3, 1.0, down)
	s.on(Stage.FAR, 0.0)
	s.strip(art.dusk, -130.0)
	s.on(Stage.FAR, 0.35)
	s.strip(art.far_dusk, -124.0)
	s.on(Stage.FAR, 0.7)
	s.strip(art.hill_dusk, -140.0)
	s.rect(s.left, 8, s.right - s.left, 100, Color("6275b4"))
	s.on(Stage.SHINE, 0.7)
	for k in 32:
		var x := t * 0.105 + 0.28 - k * 0.026
		if x < 0.0 or x > 1.0:
			continue
		var p := _trail(x)
		s.glow(p, 7.0, Color(1.0, 0.5, 0.15, 0.55))
		s.rect(p.x - 1, p.y - 2, 2, 2, Color("ffd98a"))
	s.on(Stage.FAR, 0.85)
	s.strip(art.woods_dusk, -34.0)
	s.rect(s.left, 20, s.right - s.left, 100, Color("8b9ad2"))
	s.on(Stage.SHINE, 0.9)
	var lit := ease_(t, 2.6, 3.6)
	for k in 4:
		s.beam(Vector2(-150.0 + k * 100.0, 26.0), sin(t * 0.9 + k * 1.7) * 0.07 + (k - 1.5) * -0.035, 190.0, 24.0, Color(0.6, 0.72, 1.0, 0.3 * lit))
	var show_ := [[4.4, -110, -52, 28.0, 1], [4.8, 104, -58, 30.0, 0], [5.3, -40, -76, 34.0, 2, "ring"], [5.6, 60, -74, 30.0, 5, "crackle"], [6.1, -130, -66, 38.0, 0, "willow"], [6.4, 134, -62, 38.0, 0, "willow"],
		[6.9, 0, -80, 40.0, 1], [7.2, -78, -58, 30.0, 6, "crackle"], [7.4, 84, -60, 30.0, 2], [7.8, -20, -70, 36.0, 4], [8.1, 120, -72, 30.0, 0, "ring"]]
	var light := s.fireworks(t, show_, 20.0)
	var joy := lerpf(0.4, 1.0, ease_(t, 4.0, 5.0))
	s.on(Stage.FAR)
	var beat := int(t * (3.0 + joy * 5.0)) % 2
	var stand: Texture2D = art.dark_a if beat else art.dark_b
	for side: float in [-1.0, 1.0]:
		var x0 := 98.0 if side > 0.0 else -398.0
		s.pic(stand, Vector2(x0, -12))
		s.rect(x0, -16, 300, 4, Sprites.INK)
		s.rect(x0, 34, 300, 8, Color("1d3157"))
		s.rect(x0, 34, 300, 1, Color("ffd23f"))
	s.on(Stage.NEAR)
	s.rect(s.left, 42, s.right - s.left, 90, Color("c3cdf0").lerp(Color("fff0d8"), minf(0.6, light * 0.4)))
	s.rect(s.left, 42, s.right - s.left, 2, Color("7384c0"))
	# A blue carpet through the gate.
	s.poly([Vector2(-30, 42), Vector2(30, 42), Vector2(64, 110), Vector2(-64, 110)], Color("27406f"))
	s.poly([Vector2(-26, 42), Vector2(26, 42), Vector2(56, 110), Vector2(-56, 110)], Color("2b5fb8"))
	for i in 24:
		s.rect(s.left + Stage.dice(i, 8) * (s.right - s.left), 50.0 + Stage.dice(i, 9) * 46.0, 5, 1, Color("a5b3e2"))
	_gate(s, t, lit)
	for k in 8:
		var fx := (68.0 + k / 2 * 26.0) * (1.0 if k % 2 else -1.0)
		s.flag(Vector2(fx, 47.0), 70.0 - k * 2.0, 20, 14, k, t)
	# Teams come in with their flags.
	for k in 6:
		var there := -92.0 + k * 37.0
		var arrive := 4.6 + absf(k - 2.5) * 0.12
		var f := clampf((t - 0.6) / (arrive - 0.6), 0.0, 1.0)
		var from := -290.0 - k * 34.0 if k < 3 else 290.0 + (5 - k) * 34.0
		if k < 3:
			there = -18.0 - (2 - k) * 38.0
			from = -250.0 - (2 - k) * 52.0
		else:
			there = 18.0 + (k - 3) * 38.0
			from = 250.0 + (k - 3) * 52.0
		var at := Vector2(lerpf(from, there, 1.0 - pow(1.0 - f, 1.6)), 66.0 + (k % 3) * 5.0)
		var stride := 0.5 - 0.5 * cos(t * 5.5 + k)
		var pose := Figure.mix(Figure.mix("skate", "stand", stride), "wave", 0.0)
		var up := Figure.pose("wave").duplicate()
		for j: int in [Figure.ELBOW2, Figure.HAND2]:
			pose[j] = up[j] + Vector2(0, sin(t * 6.0 + k) * 1.2)
		pose = Figure.mix(pose, Figure.mix("wave", "cheer", 0.5 + 0.5 * sin(t * 7.0 + k * 1.7)), ease_(t, arrive, arrive + 0.4))
		var flip := k >= 3
		var hand := pose[Figure.HAND2] * Vector2(-1.0 if flip else 1.0, 1.0)
		s.rect(at.x - 15, at.y, 31, 2, Color("8b9ad2"))
		s.flag(at + hand + Vector2(-1, 8), 36.0, 22, 15, k + 2, t)
		s.figure(at, pose, ["blue", "red", "gold", "white", "green", "violet"][k], "skis", 0.0, flip)
	s.on(Stage.GLARE)
	for x: float in [-58.0, 58.0]:
		s.glow(Vector2(x, -49), 26.0, Color(1.0, 0.6, 0.25, 0.7))
	s.confetti(t, 5.0, 90, Rect2(-170, -100, 340, 190))
	s.on(Stage.NEAR, 1.25)
	s.front_row(85.0, t, joy, 4)

## Two stone towers with fire bowls and a wide beam between them.
func _gate(s: Stage, t: float, lit: float) -> void:
	for x: float in [-70.0, 46.0]:
		s.block(x, -36, 24, 84, Color("8a90b8"))
		for r in 11:
			for k in 3:
				s.rect(x + 1 + k * 8 + (r % 2) * 3 - 1, -35 + r * 7.6, 6, 6, Color("a3a9cf") if (r * 3 + k) % 4 else Color("747ba6"))
		s.rect(x + 20, -36, 4, 84, Color("5d6494"))
		s.block(x - 3, -42, 30, 6, Color("a3a9cf"))
		s.rect(x - 3, -44, 30, 2, Color.WHITE)
		s.block(x + 6, -46, 12, 4, Color("50557a"))
		s.flame(Vector2(x + 12, -45), 17.0, 12.0, t)
		# A long cloth down each tower.
		s.block(x + 6, -26, 12, 52, Color("c8322a"))
		s.rect(x + 8, -26, 2, 52, Color("ffd23f"))
		s.poly([Vector2(x + 6, 26), Vector2(x + 18, 26), Vector2(x + 12, 20)], Color("a3a9cf"))
	s.block(-46, -34, 92, 24, Color("1d3157"))
	s.rect(-46, -34, 92, 2, Color("ffd23f"))
	s.rect(-46, -12, 92, 2, Color("ffd23f"))
	var glow_ := Color("ffe9a8").lerp(Color("50557a"), 1.0 - lit)
	s.words("NATIONAL", Vector2(0, -26.5), 13.0, glow_)
	s.words("CHAMPIONSHIPS", Vector2(0, -17.0), 11.0, glow_)
	for k in 12:
		s.rect(-44 + k * 8, -37, 3, 2, Color("ffd23f") if (k + int(t * 6.0)) % 3 else Color("fff3c4"))

# ---------------------------------------------------------------- the downhill

static func ground(x: float) -> float:
	var y := 0.34 * minf(x, FINISH - 60.0)
	if x > FINISH - 60.0:
		y += 0.34 * 70.0 * (1.0 - exp(-(x - FINISH + 60.0) / 70.0))
	if x > LIP - 70.0 and x <= LIP:
		y -= 15.0 * pow((x - LIP + 70.0) / 70.0, 2.0)
	elif x > LIP:
		y += 34.0 * smoothstep(LIP, LIP + 60.0, x) - 34.0 * smoothstep(LAND + 30.0, LAND + 260.0, x)
	return y

## Seconds as the skier lives them: the jump is in slow motion.
static func lived(t: float) -> float:
	const UP := 4.8
	const DOWN := 6.85
	if t < UP:
		return t
	if t < DOWN:
		return UP + (t - UP) * 0.42
	return UP + (DOWN - UP) * 0.42 + (t - DOWN)

static func along(t: float) -> float:
	var w := lived(t) - 1.35
	if w < 0.0:
		return 0.0
	var top_speed := 338.0
	var x := top_speed * (w - 0.55 * (1.0 - exp(-w / 0.55)) * 0.9)
	var stop := FINISH + 20.0
	if x <= stop:
		return x
	return stop + 120.0 * (1.0 - exp(-(x - stop) / 120.0))

func _race(s: Stage, t: float) -> void:
	var x := along(t)
	var fast := clampf((along(t + 0.02) - along(t - 0.02)) / 0.04 / 338.0, 0.0, 1.0)
	var air := x > LIP and x < LAND
	var u := inverse_lerp(LIP, LAND, x)
	var feet := Vector2(x, ground(x))
	if air:
		feet.y = lerpf(ground(LIP), ground(LAND), u) - sin(u * PI) * 74.0
	var done := ease_(t, 8.2, 9.0)
	s.zoom = lerpf(1.45, 1.05, ease_(t, 1.2, 2.2)) - 0.12 * smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.75, 1.0, u)) + 0.02 * done
	s.cam = Vector2(x * 0.4, 6.0 - (sin(clampf(u, 0.0, 1.0) * PI) * 26.0))
	s.on(Stage.FAR, 0.0)
	s.strip(art.day, -104.0)
	s.on(Stage.FAR, 0.12)
	s.strip(art.far, -78.0)
	s.on(Stage.FAR, 0.3)
	s.strip(art.hill, -44.0)
	s.on(Stage.FAR, 0.7)
	s.strip(art.woods, -30.0)
	s.rect(s.left, 26, s.right - s.left, 140, Color("dfeaf8"))
	var jolt := shake(t, 6.86, 6.0)
	s.cam = feet + Vector2(lerpf(12.0, 46.0, fast) - 30.0 * done, -20.0 - 22.0 * done) + jolt
	if t < 1.35:
		s.cam = feet + Vector2(12.0, -20.0)
	else:
		# The camera leads by less at first, so the start doesn't jump.
		s.cam.x = feet.x + lerpf(12.0, 46.0, smoothstep(0.0, 1.0, fast)) - 30.0 * done + jolt.x
	s.on(Stage.FAR)
	slope(s, func(px: float) -> float: return 0.34 * minf(px, FINISH) - 30.0, ["eef4fd", "f4f8fe"], 16.0)
	for i in range(floori(s.left / 74.0) - 1, ceili(s.right / 74.0) + 1):
		var px := i * 74.0 + Stage.dice(i, 16) * 40.0
		if px < FINISH - 330.0:
			s.pic(art.tree, Vector2(px, 0.34 * px - 112.0 - Stage.dice(i, 17) * 10.0))
	s.on(Stage.NEAR)
	_arena(s, t)
	slope(s, func(px: float) -> float: return ground(px) - 12.0, ["b4cbec", "ffffff", "f4f8fe", "e6f0fb"])
	grain(s, func(px: float) -> float: return ground(px) - 8.0, Color("c6daf2"), 4, 6.0 + 20.0 * fast)
	net(s, func(px: float) -> float: return ground(px) - 11.0, 0.0, Color("e8413a"), 10.0)
	# Blue dye marks the course.
	for off: float in [-4.0, 22.0]:
		for i in range(floori(s.left / 10.0), ceili(s.right / 10.0)):
			var px := i * 10.0
			if px > LIP and px < LIP + 60.0:
				continue
			s.line(Vector2(px, ground(px) + off), Vector2(px + 7.0, ground(px + 7.0) + off), Color("4a86e0"), 1.0)
	_lip(s)
	if t < 3.2:
		_hut(s, t)
	_finish_back(s)
	var pose := Figure.timed([[0.0, "race"], [0.9, "push"], [1.35, "skate"], [1.7, "push"], [2.0, "skate"], [2.35, "race"], [2.7, "tuck"], [4.5, "tuck"], [4.75, "race"], [5.2, "leap"], [6.5, "leap"], [6.86, "land"], [7.2, "tuck"], [7.85, "tuck"], [8.1, "brake"], [8.8, "brake"], [9.05, "cheer"], [9.3, "wave"], [9.55, "cheer"], [9.8, "wave"], [10.05, "cheer"], [10.3, "wave"]], t)
	var lean := 0.0
	if air:
		lean = lerpf(-0.03, 0.055, u) + sin(t * 9.0) * 0.006
	elif t < 8.2:
		lean = atan((ground(x + 6.0) - ground(x - 6.0)) / 12.0) / TAU * minf(1.0, t / 1.3) if x > 12.0 else 0.0
	if not air:
		s.rect(feet.x - 16, feet.y + 1, 34, 2, Color(0.4, 0.55, 0.8, 0.45))
		s.spray(feet + Vector2(-10, 0), t, Vector2(-1.0, -0.4), int(16 + 26 * fast), 150.0 * fast * (1.0 - done), 5)
	else:
		var low := ground(x)
		s.rect(feet.x - 12, low + 6, 26, 2, Color(0.4, 0.55, 0.8, 0.35))
	if t > 6.86 and t < 7.66:
		# A cloud of snow where the skis come down.
		for i in 54:
			var age := t - 6.86
			var d := Stage.dice(i, 41)
			var p := Vector2(LAND, ground(LAND)) + Vector2(-0.3 + Stage.dice(i, 42) * 1.8, -d) * 150.0 * age + Vector2(0, 150.0 * age * age)
			s.rect(p.x, p.y, 2.0 + float(i % 3), 2.0 + float(i % 3), Color(1, 1, 1, 1.0 - age / 0.8))
	if t > 7.9 and t < 8.9:
		s.spray(feet + Vector2(6, 0), t, Vector2(0.9, -0.8), 60, 190.0 * (1.0 - ease_(t, 8.1, 8.8)), 6)
	s.figure(feet, pose, "ice", "poles", lean)
	_finish_front(s, t)
	if fast > 0.75 and not air:
		s.on(Stage.GLARE)
		for i in 16:
			var y := s.top + Stage.dice(i + int(t * 20.0) * 17, 45) * (s.bottom - s.top)
			var px := s.right - fposmod(Stage.dice(i, 46) * 400.0 + t * 900.0, s.right - s.left + 60.0)
			s.rect(px, y, 34.0 + 30.0 * Stage.dice(i, 47), 1, Color(1, 1, 1, 0.35 * (fast - 0.75) * 4.0))
	var yy := ground(FINISH)
	s.fireworks(t, [[7.9, FINISH - 30, yy - 104, 30.0, 0], [8.2, FINISH + 170, yy - 98, 30.0, 1], [8.6, FINISH + 60, yy - 118, 36.0, 2, "ring"], [9.0, FINISH + 10, yy - 100, 34.0, 0, "willow"], [9.3, FINISH + 200, yy - 108, 34.0, 4], [9.5, FINISH + 110, yy - 100, 30.0, 5, "crackle"]], yy - 40.0)
	s.on(Stage.GLARE)
	s.confetti(t, 8.0, 90, Rect2(s.cam.x - 160, s.cam.y - 100, 320, 190))
	if t < 4.6:
		s.on(Stage.NEAR, 1.6)
		for i in range(floori(s.left / 330.0), ceili(s.right / 330.0)):
			var px := i * 330.0 + 100.0
			if x > 60.0:
				s.rect(px, s.top, 5, s.bottom - s.top, Color("a82a2e"))
				s.rect(px + 1, s.top, 1, s.bottom - s.top, Color("e8413a"))
	result(s, t, 9.0, [winner, "wins the downhill in 1:%05.2f" % (36.0 + luck * 9.0)], Vector2(-66, -72))

func _lip(s: Stage) -> void:
	if s.right < LIP - 80.0 or s.left > LIP + 80.0:
		return
	var y := ground(LIP)
	s.poly([Vector2(LIP - 1, y), Vector2(LIP + 3, y + 1), Vector2(LIP + 46, ground(LIP + 46) + 2), Vector2(LIP + 40, ground(LIP + 46) + 14), Vector2(LIP - 6, y + 26)], Color("8fabd4"))
	s.poly([Vector2(LIP - 1, y + 12), Vector2(LIP + 24, y + 26), Vector2(LIP + 40, ground(LIP + 46) + 8), Vector2(LIP - 4, y + 26)], Color("6d8bbd"))
	s.line(Vector2(LIP - 34, ground(LIP - 34)), Vector2(LIP, y), Color("2b6fdb"), 2.0)

func _hut(s: Stage, t: float) -> void:
	s.block(-74, -64, 62, 66, Color("a4633a"))
	for k in 9:
		s.rect(-74, -58 + k * 7, 62, 1, Color("7c4527"))
	s.rect(-66, -44, 44, 44, Color("2a2036"))
	s.poly([Vector2(-84, -62), Vector2(-42, -86), Vector2(0, -62)], Sprites.INK)
	s.poly([Vector2(-80, -64), Vector2(-42, -84), Vector2(-4, -64)], Color("ffffff"))
	s.block(-64, -60, 44, 11, Color("c8322a"))
	s.words("START", Vector2(-42, -54), 11.0, Color.WHITE)
	# Three red lights, then green.
	s.block(16, -58, 7, 23, Color("30344f"))
	s.rect(19, -35, 1, 35, Sprites.INK)
	for k in 3:
		var on_ := t > 0.25 + k * 0.33 and t < 1.3
		s.rect(18, -56 + k * 7, 3, 5, Color("35e060") if t >= 1.3 else Color("ff4a3a") if on_ else Color("6a2430"))
	s.on(Stage.GLARE)
	for k in 3:
		if t > 0.25 + k * 0.33:
			s.glow(Vector2(19.5, -53.5 + k * 7), 11.0, Color(0.2, 1.0, 0.4, 0.7) if t >= 1.3 else Color(1.0, 0.25, 0.2, 0.7))
	s.on(Stage.NEAR)
	var swing := ease_(t, 1.32, 1.5) * 1.3
	s.line(Vector2(9, -12), Vector2(9, -12) + Vector2.RIGHT.rotated(-swing) * 12.0, Color("ffd23f"), 2.0)

## Grandstands on both sides of the finish.
func _arena(s: Stage, t: float) -> void:
	if s.right < FINISH - 320.0:
		return
	var y := ground(FINISH + 60.0) - 84.0
	var pic: Texture2D = art.stand_a if int(t * 8.0) % 2 else art.stand_b
	for k in 2:
		var x0 := FINISH - 70.0 + k * 300.0
		s.rect(x0, y - 8, 300, 6, Sprites.INK)
		s.rect(x0, y - 7, 300, 3, Color.WHITE)
		s.pic(pic, Vector2(x0, y - 3))
		s.rect(x0, y + 37, 300, 28, Color("1d3157"))
		for j in 6:
			s.words(["NATIONALS", "YEAR %d" % year][j % 2], Vector2(x0 + 26 + j * 50, y + 45), 11.0, Color("ffd23f") if j % 2 else Color.WHITE)
	for k in 9:
		s.flag(Vector2(FINISH - 60.0 + k * 40.0, y - 6), 24.0, 16, 11, k, t)

func _finish_back(s: Stage) -> void:
	var y := ground(FINISH)
	s.block(FINISH - 6, y - 96, 9, 84, Color("2b6fdb"))
	for k in 18:
		s.rect(FINISH - 10 + k * 2, y - 12 + k * 2.4, 6, 3, Color("e8413a"))

func _finish_front(s: Stage, t: float) -> void:
	var y := ground(FINISH)
	if s.right < FINISH - 30.0:
		return
	s.block(FINISH + 28, y - 62, 11, 94, Color("2b6fdb"))
	s.rect(FINISH + 28, y - 62, 3, 94, Color("6fa3f0"))
	s.poly([Vector2(FINISH - 10, y - 104), Vector2(FINISH + 44, y - 70), Vector2(FINISH + 44, y - 46), Vector2(FINISH - 10, y - 82)], Sprites.INK)
	s.poly([Vector2(FINISH - 8, y - 101), Vector2(FINISH + 42, y - 69), Vector2(FINISH + 42, y - 49), Vector2(FINISH - 8, y - 83)], Color("2b6fdb"))
	s.poly([Vector2(FINISH - 8, y - 101), Vector2(FINISH + 42, y - 69), Vector2(FINISH + 42, y - 65), Vector2(FINISH - 8, y - 97)], Color("ffd23f"))
	for k in 7:
		for j in 2:
			if (k + j) % 2:
				var a := Vector2(FINISH - 7 + k * 7, y - 95 + k * 4.5 + j * 6.0)
				s.poly([a, a + Vector2(7, 4.5), a + Vector2(7, 10.5), a + Vector2(0, 6)], Color.WHITE)
	for x: float in [FINISH + 66.0, FINISH + 100.0, FINISH + 172.0, FINISH + 206.0]:
		var power := ease_(t, 7.85 + (x - FINISH) * 0.001, 8.1) * (1.0 - ease_(t, 9.4, 9.8))
		s.flame(Vector2(x, ground(x) - 10.0), 46.0, 11.0, t, power)
