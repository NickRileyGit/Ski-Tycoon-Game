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
## rocky: 0 to 1 for the rockiest stretch. needs: inches of snow to open.
## marks holds "green", "blue", "black", or "up" where skiers would have to climb.
static func read(terrain: Object, path: PackedVector2Array) -> Dictionary:
	var hs := PackedFloat32Array()
	var rocks := PackedFloat32Array()
	for p in path:
		hs.append(terrain.height_at(p))
		rocks.append(terrain.rock_at(p))
	var marks := PackedStringArray()
	var climb := 0.0
	var steepest := 0.0
	var rockiest := 0.0
	for i in path.size():
		var a := maxi(0, i - RATE_OVER / 2)
		var b := mini(path.size() - 1, a + RATE_OVER)
		var s := Balance.SLOPE_SCALE * (hs[a] - hs[b]) / maxf(1.0, (b - a) * STEP)
		if b - a >= RATE_OVER:
			steepest = maxf(steepest, s)
			var rock := 0.0
			for k in range(a, b):
				rock += rocks[k] / RATE_OVER
			rockiest = maxf(rockiest, rock)
		marks.append(Land.rating(s) if s > -0.01 else "up")
		if i:
			climb += maxf(0.0, hs[i] - hs[i - 1])
	return {"steepest": steepest, "rocky": rockiest, "needs": depth_needed(steepest, rockiest), "climb": climb, "marks": marks, "drop": hs[0] - hs[-1]}

## The slope that sets a run's rating, and what the next one up takes.
static func rating_rows(run: Dictionary) -> Array:
	var rows := [["Steepest %d ft" % _rated_ft(), "%d%%" % (run.steepest * 100)]]
	var next: String = {"green": "blue", "blue": "black"}.get(run.rating, "")
	if next:
		rows.append(["%s starts at" % next.capitalize(), "%d%%" % roundi(Land.HARDER[next] * 100)])
	return rows

## The same on one line, for beside the pointer.
static func rating_note(run: Dictionary) -> String:
	var rows := rating_rows(run)
	return "%s: %s" % rows[0] + (". %s %s" % rows[1] if rows.size() > 1 else "")

## Why a run is easier than ground it crosses, or empty when it isn't.
static func why_easier(terrain: Object, run: Dictionary) -> String:
	var order := ["green", "blue", "black"]
	var path: PackedVector2Array = run.path
	var ground := PackedFloat32Array()
	var patch := 0.0     # the steepest single spot
	for p in path:
		var dx: float = terrain.height_at(p + Vector2(4, 0)) - terrain.height_at(p - Vector2(4, 0))
		var dy: float = terrain.height_at(p + Vector2(0, 4)) - terrain.height_at(p - Vector2(0, 4))
		ground.append(Balance.SLOPE_SCALE * Vector2(dx, dy).length() / 8.0)
		patch = maxf(patch, ground[-1])
	var stretch := 0.0   # the steepest ground that lasts long enough to count
	for i in path.size() - RATE_OVER:
		var sum := 0.0
		for k in range(i, i + RATE_OVER):
			sum += ground[k] / RATE_OVER
		stretch = maxf(stretch, sum)
	var own := order.find(run.rating)
	if order.find(Land.rating(stretch)) > own and run.steepest < stretch * 0.9:
		return "It crosses %s ground at an angle, which is gentler. Aim straight downhill to make it harder." % Land.rating(stretch)
	if order.find(Land.rating(patch)) > own:
		return "It crosses some %s ground, but for less than %d ft, so gentler parts even it out." % [Land.rating(patch), _rated_ft()]
	return ""

static func _rated_ft() -> int:
	return roundi(RATE_OVER * STEP * Balance.FT_PER_PX)

## Inches of snow that cover a run well enough to open it, to the nearest half foot.
static func depth_needed(steepest: float, rocky: float) -> float:
	var table := Balance.NEEDS
	var feet: float = table[0][1]
	for i in range(1, table.size()):
		feet = lerpf(feet, table[i][1], clampf(inverse_lerp(table[i - 1][0], table[i][0], steepest), 0.0, 1.0))
	return snappedf(feet + rocky * Balance.ROCK_NEEDS, 0.5) * 12.0

## Why a run needs as much snow as it does.
static func why_needs(run: Dictionary) -> String:
	if run.rating == "park":
		return "Jumps and rails are set in snow, so a park takes a foot more than a run on the same ground."
	var steep: bool = run.rating != "green"
	var rock: bool = run.rocky >= Balance.PART_ROCKY
	if steep and rock:
		return "Steep and rocky, so it takes more snow to cover the rocks and stay covered."
	if rock:
		return "Rocky ground, so it takes more snow to cover the rocks."
	if run.rating == "black":
		return "Very steep, so skiers scrape the snow off and it takes a deep base to stay covered."
	if steep:
		return "Steeper than a green run, so it takes a deeper base to stay covered."
	return "Gentle, smooth ground opens with the least snow."
