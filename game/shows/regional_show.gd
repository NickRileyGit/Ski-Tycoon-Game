class_name RegionalShow
extends Show
## A small hill's big day: a log gate, paper flags, neighbours cheering, and a slalom race down to a wooden finish.

const FINISH := 1080.0
const GATE := 90.0           ## px between slalom gates
const CHEERS := ["e8413a", "ffd23f", "2b6fdb", "ffffff"]

func _init() -> void:
	long = [8.0, 8.5]

func paint() -> Dictionary:
	return {"sunset": Scenery.sky(Scenery.SUNSET, 520, 220, 14), "day": Scenery.sky(Scenery.DAY),
		"far_pink": Scenery.range_of(560, 90, 1.0, ["f0a08a", "d9828a", "b8688c", "8f5488"], 4),
		"near_pink": Scenery.range_of(640, 78, 0.8, ["ffe3d0", "f3c3c0", "d79bb4", "a878a8"], 9),
		"far": Scenery.range_of(560, 100, 1.0, ["ffffff", "e6f0fb", "c6daf2", "a3c1e8"], 4),
		"near": Scenery.range_of(640, 80, 0.8, ["ffffff", "eef4fd", "d6e4f7", "b4cbec"], 9),
		"woods_pink": Scenery.pines(420, 52, ["3c5a5e", "2b3f52", "f0c4c8", "4a2f35"], 5),
		"woods": Scenery.pines(420, 52, ["23806a", "14524a", "ffffff", "5b3a29"], 5),
		"tree": Scenery.pines(46, 74, ["23806a", "14524a", "ffffff", "5b3a29"], 2, 46)}

func scene(s: Stage, part: int, t: float) -> void:
	if part == 0:
		_opening(s, t)
	else:
		_race(s, t)

func _opening(s: Stage, t: float) -> void:
	var go := 1.0 - pow(1.0 - clampf(t / 5.2, 0.0, 1.0), 2.4)
	s.cam = Vector2(lerpf(-230.0, 0.0, go), lerpf(14.0, -4.0, go))
	s.zoom = lerpf(1.22, 1.0, go)
	s.on(Stage.FAR, 0.0)
	s.strip(art.sunset, -104.0)
	s.on(Stage.FAR, 0.08)
	s.rect(52, -26, 22, 22, Color("fff0b8"))
	s.rect(49, -23, 28, 16, Color("fff0b8"))
	s.strip(art.far_pink, -54.0)
	s.on(Stage.FAR, 0.2)
	s.strip(art.near_pink, -42.0)
	s.on(Stage.FAR, 0.45)
	s.strip(art.woods_pink, -20.0)
	s.on(Stage.FAR, 0.75)
	s.rect(s.left, 28, s.right - s.left, 90, Color("f6d3cf"))
	var x := -330.0
	for shop: String in ["coffee", "rental", "school", "gift", "coffee", "help"]:
		var pic: Texture2D = VillageArt.shops[shop][int(shop == "rental")]
		s.pic(pic, Vector2(x, 34.0 - pic.get_height()), Color("f2c9d4"))
		x += 92.0
	s.on(Stage.SHINE, 0.75)
	for k in 6:
		s.glow(Vector2(-303.0 + k * 92.0, 22.0), 22.0, Color(1.0, 0.7, 0.3, 0.35))
	var joy := lerpf(0.35, 1.0, ease_(t, 3.8, 5.2))
	s.on(Stage.FAR)
	s.crowd(-420.0, 330.0, 46.0, t, joy, 1, Color("ffe6e0"))
	s.on(Stage.NEAR)
	_fence(s, 46.0)
	s.rect(s.left, 46, s.right - s.left, 80, Color("ffe9df"))
	s.rect(s.left, 46, s.right - s.left, 2, Color("dba9b8"))
	for i in range(floori(s.left / 13.0), ceili(s.right / 13.0)):
		s.rect(i * 13.0 + Stage.dice(i, 1) * 9.0, 52.0 + Stage.dice(i, 2) * 44.0, 3.0 + Stage.dice(i, 3) * 5.0, 1, Color("f0c3c4"))
	for k in 5:
		s.flag(Vector2(-300.0 + k * 52.0, 47.0), 46.0, 20, 13, k, t)
	s.bunting(Vector2(-300, 2), Vector2(-196, 2), 9.0, t, CHEERS)
	s.bunting(Vector2(-196, 2), Vector2(-66, -44), 12.0, t, CHEERS)
	_gate(s, t)
	s.bunting(Vector2(66, -44), Vector2(230, 2), 14.0, t, CHEERS)
	# Five from the ski club glide in and wave.
	for k in 5:
		var there := 74.0 - k * 37.0
		var arrive := 4.1 + k * 0.28
		var f := clampf((t + 0.7) / (arrive + 0.7), 0.0, 1.0)
		var at := Vector2(lerpf(-215.0 - k * 46.0, there, 1.0 - pow(1.0 - f, 1.7)), 66.0 + (k % 2) * 8.0)
		var stride := 0.5 - 0.5 * cos(t * 5.0 + k * 1.3)
		var move := Figure.mix("skate", "push", stride)
		var hello := Figure.mix("wave", "cheer", 0.5 + 0.5 * sin(t * 7.0 + k * 2.0))
		s.rect(at.x - 14, at.y, 30, 2, Color("e0afb9"))
		s.figure(at, Figure.mix(move, hello, ease_(t, arrive - 0.5, arrive)), ["red", "blue", "green", "gold", "violet"][k], "poles")
		s.on(Stage.NEAR)
	var sky := [[4.6, -92, -50, 24.0, 0], [5.2, 84, -58, 28.0, 1], [5.9, -20, -72, 26.0, 2, "ring"], [6.3, 118, -36, 24.0, 5, "crackle"], [6.7, -110, -64, 32.0, 0, "willow"]]
	s.fireworks(t, sky, 30.0)
	s.on(Stage.GLARE)
	s.confetti(t, 4.4, 46, Rect2(-130, -90, 260, 180))
	s.on(Stage.NEAR, 1.25)
	s.front_row(85.0, t, joy, 2)

func _fence(s: Stage, y: float) -> void:
	for i in range(floori(s.left / 16.0) - 1, ceili(s.right / 16.0)):
		s.rect(i * 16.0, y - 11, 3, 12, Sprites.INK)
		s.rect(i * 16.0 + 1, y - 11, 1, 12, Color("b87343"))
	s.rect(s.left, y - 9, s.right - s.left, 4, Sprites.INK)
	s.rect(s.left, y - 8, s.right - s.left, 2, Color("b87343"))

## Two logs, a beam with snow on it, and a painted cloth.
func _gate(s: Stage, t: float) -> void:
	for x: float in [-72.0, 64.0]:
		s.block(x, -50, 8, 102, Color("a4633a"))
		s.rect(x, -50, 3, 102, Color("c98a4b"))
		for k in 6:
			s.rect(x + 2, -42 + k * 17, 5, 1, Color("7c4527"))
		s.rect(x - 4, 49, 16, 5, Color.WHITE)
	s.block(-82, -58, 164, 9, Color("a4633a"))
	s.rect(-82, -58, 164, 3, Color("c98a4b"))
	s.rect(-84, -62, 168, 4, Color.WHITE)
	for k in 14:
		s.rect(-82 + k * 12, -58, 5, 1 + k % 3, Color.WHITE)
	# The cloth moves a little in the wind.
	for k in 32:
		var y := sin(t * 3.0 + k * 0.4) * 0.8
		s.rect(-64 + k * 4, -48 + y, 4, 24, Sprites.INK)
		s.rect(-64 + k * 4, -47 + y, 4, 22, Color("fff6e0"))
		s.rect(-64 + k * 4, -28 + y, 4, 2, Color("e8413a"))
	s.words(spec.name.to_upper(), Vector2(0, -38), 13.0, Color("c8322a"))
	for x: float in [-88.0, 86.0]:
		s.flag(Vector2(x, -58), 24.0, 18, 12, 0 if x < 0.0 else 1, t)

# ---------------------------------------------------------------- the slalom

static func ground(x: float) -> float:
	const FLAT := FINISH + 30.0
	return 0.27 * x if x < FLAT else 0.27 * FLAT + 0.27 * 60.0 * (1.0 - exp(-(x - FLAT) / 60.0))

static func along(t: float) -> float:
	const BRAKE := 6.5
	var before := minf(t, BRAKE)
	var x := 190.0 * before - 125.0 * (1.0 - exp(-before / 0.7))
	return x if t < BRAKE else x + 190.0 * 0.5 * (1.0 - exp(-(t - BRAKE) / 0.5))

func _race(s: Stage, t: float) -> void:
	var x := along(t)
	var done := ease_(t, 6.3, 7.1)
	var weave := sin(x / GATE * PI) * (1.0 - ease_(x, FINISH - 130.0, FINISH - 30.0)) * ease_(x, 10.0, 60.0)
	var y := ground(x)
	s.zoom = lerpf(1.18, 1.0, ease_(t, 0.0, 1.6)) + 0.14 * done
	s.cam = Vector2(x * 0.45, 4.0)
	s.on(Stage.FAR, 0.0)
	s.strip(art.day, -104.0)
	s.on(Stage.FAR, 0.1)
	s.strip(art.far, -62.0)
	s.on(Stage.FAR, 0.3)
	s.strip(art.near, -46.0)
	s.on(Stage.FAR, 0.6)
	s.strip(art.woods, -34.0)
	s.rect(s.left, 16, s.right - s.left, 120, Color("dfeaf8"))
	s.cam = Vector2(lerpf(x + 34.0, x + 6.0, done), y - 26.0)
	s.on(Stage.FAR)
	var behind := func(px: float) -> float: return ground(px) - 26.0
	slope(s, behind, ["eef4fd", "f4f8fe"])
	for i in range(floori(s.left / 58.0) - 1, ceili(s.right / 58.0) + 1):
		var px := i * 58.0 + Stage.dice(i, 6) * 30.0
		if px < FINISH - 130.0:
			s.pic(art.tree, Vector2(px, ground(px) - 94.0 - Stage.dice(i, 7) * 8.0))
	s.on(Stage.NEAR)
	# Neighbours along the last stretch.
	for k in 34:
		var px := FINISH - 150.0 + k * 11.0
		if px > s.left - 20.0 and px < s.right:
			var beat := sin(t * (7.0 + k % 4) + k * 2.3)
			s.pic(Stage.fans[(k * 7) % 6 * 2 + int(beat > 0.1)], Vector2(px, ground(px) - 41.0 - maxf(0.0, beat) * 4.0))
	slope(s, func(px: float) -> float: return ground(px) - 20.0, ["b4cbec", "ffffff", "f4f8fe", "e6f0fb"])
	grain(s, func(px: float) -> float: return ground(px) - 18.0, Color("cfe0f5"))
	if s.right > FINISH - 160.0:
		net(s, func(px: float) -> float: return maxf(ground(px), ground(FINISH - 160.0)) - 18.0, 0.0, Color("ff7a2f"), 8.0)
	# The cut of the skis behind.
	for k in 60:
		var px := x - k * 4.0
		if px > 0.0:
			var w := sin(px / GATE * PI) * (1.0 - ease_(px, FINISH - 130.0, FINISH - 30.0)) * ease_(px, 10.0, 60.0)
			s.rect(px, ground(px) + w * 14.0, 4, 1, Color("a9c3e8"))
			s.rect(px, ground(px) + w * 14.0 + 3, 4, 1, Color("c6daf2"))
	var skier := func() -> void:
		var feet := Vector2(x, y + weave * 14.0)
		var hard := absf(weave)
		var pose := Figure.mix("race", "tuck", hard * 0.75)
		if t < 0.7:
			pose = Figure.mix(Figure.mix("push", "skate", 0.5 + 0.5 * cos(t * 9.0)), pose, ease_(t, 0.3, 0.7))
		pose = Figure.mix(pose, "brake", ease_(t, 6.4, 6.7))
		pose = Figure.mix(pose, Figure.mix("cheer", "wave", 0.5 + 0.5 * sin(t * 8.0)), ease_(t, 7.1, 7.4))
		var lean := 0.042 * (1.0 - done) + cos(x / GATE * PI) * 0.025 * (1.0 - done)
		s.rect(feet.x - 15, feet.y + 1, 32, 2, Color(0.4, 0.55, 0.8, 0.45))
		s.spray(feet + Vector2(-6, 0), t, Vector2(-0.8, -0.75), 44, 210.0 * hard * hard * (1.0 - done) + 220.0 * ease_(t, 6.45, 6.55) * (1.0 - ease_(t, 6.9, 7.1)), 1)
		s.figure(feet, pose, "red", "poles", lean, false, false, 1.0 + weave * 0.08)
	var gates := range(maxi(1, floori(s.left / GATE)), ceili(minf(s.right, FINISH - 100.0) / GATE) + 1)
	for i: int in gates:
		if i % 2:
			_pole_gate(s, i, x)
	if weave < 0.0:
		skier.call()
	for i: int in gates:
		if i % 2 == 0:
			_pole_gate(s, i, x)
	_finish(s, true)
	if weave >= 0.0:
		skier.call()
	_finish(s, false)
	s.on(Stage.GLARE)
	s.confetti(t, 6.5, 60, Rect2(s.cam.x - 130, s.cam.y - 100, 270, 190))
	s.fireworks(t, [[6.7, FINISH + 20, y - 100, 24.0, 0], [7.1, FINISH + 150, y - 96, 26.0, 1], [7.6, FINISH + 70, y - 112, 28.0, 4]], y - 40.0)
	s.on(Stage.NEAR, 1.5)
	for i in range(floori(s.left / 210.0), ceili(s.right / 210.0)):
		if t < 6.0:
			# Branches rush by close to the camera.
			var px := i * 210.0 + 60.0
			s.poly([Vector2(px, s.bottom), Vector2(px + 14, s.bottom - 34), Vector2(px + 28, s.bottom)], Color("0f3f3a"))
			s.poly([Vector2(px + 4, s.bottom - 18), Vector2(px + 14, s.bottom - 46), Vector2(px + 24, s.bottom - 18)], Color("14524a"))
	result(s, t, 7.2, [winner, "wins the slalom in 0:%05.2f" % (46.0 + luck * 5.0)], Vector2(-72, -70))

## A gate: the pole bends away as the skier brushes it. They go round the outside, so it stands nearer the middle.
func _pole_gate(s: Stage, i: int, x: float) -> void:
	var px := (i - 0.5) * GATE
	var at := Vector2(px, ground(px) + (5.0 if i % 2 else -5.0))
	var hit := x - px
	var bend := 0.0
	if hit > -4.0:
		bend = sin(minf(1.0, (hit + 4.0) / 26.0) * PI / 2.0) * exp(-maxf(0.0, hit - 22.0) / 26.0) * 1.1 + sin(hit * 0.25) * 0.14 * exp(-maxf(0.0, hit) / 60.0)
	var col := Color("e8413a") if i % 2 else Color("2b6fdb")
	for off: float in [0.0, 13.0]:
		var foot := at + Vector2(off, off * 0.27)
		var top_ := foot + Vector2.UP.rotated(bend * (1.0 if off == 0.0 else 0.35)) * 27.0
		s.line(foot, top_, Sprites.INK, 3.0)
		s.line(foot, top_, col, 1.6)
	var a := at + Vector2.UP.rotated(bend) * 25.0
	var b := at + Vector2(13, 3.5) + Vector2.UP.rotated(bend * 0.35) * 25.0
	s.cloth(a, b, b + (at + Vector2(13, 3.5) - b) * 0.45, a + (at - a) * 0.45, col)

func _finish(s: Stage, back: bool) -> void:
	var y := ground(FINISH)
	if back:
		s.block(FINISH - 3, y - 92, 6, 76, Color("a4633a"))
		for k in 16:
			s.rect(FINISH - 16 + k * 2, y - 16 + k * 3, 6, 3, Color("e8413a") if k % 2 else Color.WHITE)
		return
	s.block(FINISH + 22, y - 62, 7, 96, Color("b87343"))
	s.rect(FINISH + 22, y - 62, 2, 96, Color("d9a066"))
	s.poly([Vector2(FINISH - 5, y - 93), Vector2(FINISH + 32, y - 64), Vector2(FINISH + 32, y - 42), Vector2(FINISH - 5, y - 72)], Sprites.INK)
	s.poly([Vector2(FINISH - 4, y - 91), Vector2(FINISH + 31, y - 63), Vector2(FINISH + 31, y - 44), Vector2(FINISH - 4, y - 73)], Color("e8413a"))
	for k in 5:
		for j in 2:
			var a := Vector2(FINISH - 3 + k * 7, y - 90 + k * 5.6 + j * 9.0)
			s.poly([a, a + Vector2(3.5, 2.8), a + Vector2(3.5, 11.0), a + Vector2(0, 8.5)], Color.WHITE)
