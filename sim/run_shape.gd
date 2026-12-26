class_name RunShape
extends RefCounted
## Turns a hand-drawn line into a run: smooth, evenly spaced, and checked for slope.

const STEP := 4.0           ## px between points
const RATE_OVER := 11       ## points: the steepest 440 ft sets the rating
const MAX_CLIMB := 18.0     ## px skiers can coast up in all, about 65 ft

## Takes the shake out of a drawn line and spaces the points evenly. The ends stay put.
static func smooth(pts: PackedVector2Array) -> PackedVector2Array:
	var p := even(pts, STEP * 2.0)
	for pass_ in 3:
		var o := p.duplicate()
		for i in range(1, p.size() - 1):
			o[i] = (p[i - 1] + p[i] * 2.0 + p[i + 1]) / 4.0
		p = o
	return even(p, STEP)

static func even(pts: PackedVector2Array, gap: float) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	var last := pts[0]
	for p in pts:
		while last.distance_to(p) >= gap:
			last = last.move_toward(p, gap)
			out.append(last)
	if out[-1].distance_to(pts[-1]) > gap * 0.5:
		out.append(pts[-1])
	else:
		out[-1] = pts[-1]
	return out

static func length(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, pts.size()):
		sum += pts[i - 1].distance_to(pts[i])
	return sum

## Reads a path from its start: rating, climbs and a mark for every point.
## marks holds "green", "blue", "black", or "up" where skiers would have to climb.
static func read(terrain: Object, path: PackedVector2Array) -> Dictionary:
	var hs := PackedFloat32Array()
	for p in path:
		hs.append(terrain.height_at(p))
	var marks := PackedStringArray()
	var climb := 0.0
	var steepest := 0.0
	for i in path.size():
		var a := maxi(0, i - RATE_OVER / 2)
		var b := mini(path.size() - 1, a + RATE_OVER)
		var s := Balance.SLOPE_SCALE * (hs[a] - hs[b]) / maxf(1.0, (b - a) * STEP)
		if b - a >= RATE_OVER:
			steepest = maxf(steepest, s)
		marks.append(Land.rating(s) if s > -0.01 else "up")
		if i:
			climb += maxf(0.0, hs[i] - hs[i - 1])
	return {"steepest": steepest, "climb": climb, "marks": marks, "drop": hs[0] - hs[-1]}
