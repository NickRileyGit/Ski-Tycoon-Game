class_name RunEdges
extends RefCounted
## Works out where runs meet, so they look like one piece of ground: an edge stops where it would
## cross another run, a run that ends on another gets a round end, and the corners in between are
## filled in with a curve. Only for looks. Everything is in world px, so it holds from every side.

const CELL := 16.0
const OWN := 6              ## points along the same run that are too close to count as another run
const SLACK := 0.8          ## px an edge may lie inside a run before it is cut, for runs side by side
const REACH := 2.5          ## px: runs this close side by side count as one, with no line between them
const FAR := 64.0           ## px squared: a step with both ends this far off can't reach. Steps are 4 px long, parks aside
const GAP := 7.0            ## px: a corner is filled in up to where the two edges are this far apart
const SHORT := 4.0          ## px: the least and most of an edge a corner takes up
const LONG := 26.0

## One for each of the runs asked about: {lines, caps, corners, strips, buried}.
## lines: the edges that show, each {pts, idx}, where idx is the nearest point of the path.
## caps, corners and strips: fans of ground to fill in, each {pts, idx}. Strips close the narrow
## gap to a run right beside this one.
## buried: how many steps at the top and bottom lie wholly on other runs, [top, bottom].
var shapes: Array[Dictionary] = []

var _runs: Array = []       ## everything that can cut an edge
var _cells := {}            ## cell -> the steps of runs that reach into it, as places in the lists below
var _from := PackedVector2Array()
var _to := PackedVector2Array()
var _run_of := PackedInt32Array()
var _step := PackedInt32Array()
var _owner := {}            ## cell -> the id of the only run in it, or -1 when an edge there may be cut

## rounded: also fill in the corners where two of these meet.
static func between(some: Array, others: Array, rounded := true) -> RunEdges:
	var e := RunEdges.new()
	e._runs = others
	for k in others.size():
		e._note_cells(k)
	for run: Dictionary in some:
		e.shapes.append(e._shape(run))
	if rounded:
		e._round_corners()
	return e

func _note_cells(k: int) -> void:
	var path: PackedVector2Array = _runs[k].path
	var id: int = _runs[k].id
	var wide := Vector2.ONE * Resort.half_width(_runs[k])
	var last := {}
	for i in range(1, path.size()):
		var from := ((path[i - 1].min(path[i]) - wide) / CELL).floor()
		var to := ((path[i - 1].max(path[i]) + wide) / CELL).floor()
		for x in range(int(from.x), int(to.x) + 1):
			for y in range(int(from.y), int(to.y) + 1):
				var cell := Vector2i(x, y)
				if not _cells.has(cell):
					_cells[cell] = PackedInt32Array()
					_owner[cell] = id
				elif _owner[cell] != id or last.has(cell) and i - last[cell] > OWN:
					_owner[cell] = -1
				last[cell] = i
				_cells[cell].append(_from.size())
		_from.append(path[i - 1])
		_to.append(path[i])
		_run_of.append(k)
		_step.append(i)

## Whether a spot beside point i of a run lies on another run, or on another part of the same one.
## slack: how far inside, or below 0 how far outside, still counts beside the middle of a run.
func _covered(p: Vector2, id: int, i: int, slack := SLACK) -> bool:
	var cell := Vector2i((p / CELL).floor())
	if _owner.get(cell, id) == id:
		return false
	var here: PackedInt32Array = _cells[cell]
	for n in here:
		var a := _from[n]
		var b := _to[n]
		if p.distance_squared_to(a) > FAR and p.distance_squared_to(b) > FAR and not Resort.is_park(_runs[_run_of[n]]):
			continue
		var run: Dictionary = _runs[_run_of[n]]
		var j := _step[n]
		if run.id == id and absi(j - i) <= OWN:
			continue
		var near := Geometry2D.get_closest_point_to_segment(p, a, b)
		if Resort.is_park(run) and absf((p - near).dot((b - a).normalized())) > 0.01:
			continue     # Parks have square ends.
		var at_end: bool = j == 1 and near == a or j == run.path.size() - 1 and near == b
		if p.distance_to(near) < Resort.half_width(run) - (SLACK if at_end else slack):
			return true
	return false

func _shape(run: Dictionary) -> Dictionary:
	var path: PackedVector2Array = run.path
	var wide := Resort.half_width(run)
	var n := path.size()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var side := side_of(path, i) * wide
		left.append(path[i] + side)
		right.append(path[i] - side)
	var out := {"lines": [], "caps": [], "corners": [], "strips": [], "buried": [0, 0], "id": run.id}
	# Round ends, only where they run into something.
	var round_top := not Resort.is_park(run) and _touches(run, path[0], 0)
	var round_bottom := not Resort.is_park(run) and _touches(run, path[-1], n - 1)
	var ends := [0 if round_top else -1, n - 1 if round_bottom else -1]
	# Once round the whole run: down the left, up the right. A loose end leaves a gap.
	var loop: Array[Dictionary] = [{"pts": left, "idx": PackedInt32Array(range(n))}]
	if round_bottom:
		var cap := _cap(path[-1], left[-1], right[-1], n - 1)
		out.caps.append({"pts": cap.pts, "idx": n - 1})
		_extend(loop[0], cap.pts.slice(1, -1), cap.idx.slice(1, -1))
	else:
		loop.append({"pts": PackedVector2Array(), "idx": PackedInt32Array()})
	right.reverse()
	_extend(loop[-1], right, PackedInt32Array(range(n - 1, -1, -1)))
	if round_top:
		var cap := _cap(path[0], right[-1], left[0], 0)
		out.caps.append({"pts": cap.pts, "idx": 0})
		_extend(loop[-1], cap.pts.slice(1), cap.idx.slice(1))
		if loop.size() == 2:
			var first: Dictionary = loop.pop_front()
			_extend(loop[0], first.pts.slice(1), first.idx.slice(1))
	var closed := round_top and round_bottom
	for line in loop:
		_cut(line, path, run.id, ends, closed, out)
	if round_top:
		while out.buried[0] < n - 1 and _step_covered(path, wide, run.id, out.buried[0]):
			out.buried[0] += 1
	if round_bottom:
		while out.buried[1] < n - 1 - out.buried[0] and _step_covered(path, wide, run.id, n - 1 - out.buried[1]):
			out.buried[1] += 1
	return out

static func side_of(path: PackedVector2Array, i: int) -> Vector2:
	return (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).orthogonal().normalized()

static func _extend(line: Dictionary, pts: PackedVector2Array, idx: PackedInt32Array) -> void:
	line.pts += pts
	line.idx += idx

## Half a circle round the end of a run, from one edge to the other.
static func _cap(mid: Vector2, from: Vector2, to: Vector2, i: int) -> Dictionary:
	var pts := PackedVector2Array()
	var idx := PackedInt32Array()
	for k in 9:
		pts.append(mid + (from - mid).rotated(PI * k / 8.0))
		idx.append(i)
	pts[-1] = to
	return {"pts": pts, "idx": idx}

func _touches(run: Dictionary, end: Vector2, i: int) -> bool:
	var wide := Resort.half_width(run)
	if _covered(end, run.id, i):
		return true
	for k in 8:
		if _covered(end + Vector2.from_angle(k * TAU / 8.0) * wide, run.id, i):
			return true
	return false

func _step_covered(path: PackedVector2Array, wide: float, id: int, i: int) -> bool:
	var side := side_of(path, i) * wide
	return _covered(path[i] + side, id, i) and _covered(path[i] - side, id, i)

## Splits an edge into the parts that show.
func _cut(line: Dictionary, path: PackedVector2Array, id: int, ends: Array, closed: bool, shape: Dictionary) -> void:
	var out: Array = shape.lines
	var pts: PackedVector2Array = line.pts
	var idx: PackedInt32Array = line.idx
	var on := PackedByteArray()
	for i in pts.size():
		on.append(1 if _is_cut(pts[i], path, id, idx[i], ends) else 0)
	for i in range(1, pts.size()):
		if on[i] and on[i - 1] and idx[i] != idx[i - 1] and not (_covered(pts[i], id, idx[i]) and _covered(pts[i - 1], id, idx[i - 1])):
			var out_a := (pts[i - 1] - path[idx[i - 1]]).normalized() * REACH
			var out_b := (pts[i] - path[idx[i]]).normalized() * REACH
			shape.strips.append({"pts": PackedVector2Array([pts[i - 1], pts[i], pts[i] + out_b, pts[i - 1] + out_a]), "idx": maxi(idx[i], idx[i - 1])})
	if closed and on.has(1):
		# Start somewhere covered, so no part is split where the loop begins.
		var at := on.find(1)
		pts = pts.slice(at) + pts.slice(1, at + 1)
		idx = idx.slice(at) + idx.slice(1, at + 1)
		on = on.slice(at) + on.slice(1, at + 1)
	var part := {}
	for i in pts.size():
		if i and on[i] != on[i - 1]:
			var hit := _crossing(pts[i - 1], pts[i], path, id, idx[i], ends, on[i - 1] == 1)
			if on[i]:
				part.pts.append(hit)
				part.idx.append(idx[i - 1])
				part.cut[1] = true
				out.append(part)
				part = {}
			else:
				part = {"pts": PackedVector2Array([hit]), "idx": PackedInt32Array([idx[i]]), "cut": [true, false]}
		if not on[i]:
			if part.is_empty():
				part = {"pts": PackedVector2Array(), "idx": PackedInt32Array(), "cut": [false, false]}
			part.pts.append(pts[i])
			part.idx.append(idx[i])
	if part:
		out.append(part)

## Whether an edge is hidden at a spot: on another run, or right beside one. The round end of
## a run also gives way to the edge it only touches.
func _is_cut(p: Vector2, path: PackedVector2Array, id: int, i: int, ends: Array) -> bool:
	return _covered(p, id, i, -SLACK if ends.has(i) else SLACK) or _covered(p + (p - path[i]).normalized() * REACH, id, i)

func _crossing(a: Vector2, b: Vector2, path: PackedVector2Array, id: int, i: int, ends: Array, a_covered: bool) -> Vector2:
	for k in 6:
		var mid := (a + b) / 2.0
		if _is_cut(mid, path, id, i, ends) == a_covered:
			a = mid
		else:
			b = mid
	return (a + b) / 2.0

# ---------------------------------------------------------------- corners

## Where the cut edges of two runs meet there is a sharp corner. Both give way to one curve.
func _round_corners() -> void:
	var ends: Array[Dictionary] = []
	for shape in shapes:
		for line: Dictionary in shape.lines:
			var long := RunShape.length(line.pts)
			for e in 2:
				if line.cut[e]:
					var at: Vector2 = line.pts[-1 if e else 0]
					ends.append({"at": at, "line": line, "end": e, "shape": shape, "room": long * (0.48 if line.cut[1 - e] else 0.9), "used": false})
	ends.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.x < b.at.x)
	var curves := []
	for i in ends.size():
		if ends[i].used:
			continue
		var best := 3.5
		var other := -1
		for j in range(i + 1, ends.size()):
			if ends[j].at.x - ends[i].at.x > best:
				break
			var far: float = ends[i].at.distance_to(ends[j].at)
			if not ends[j].used and far < best:
				best = far
				other = j
		if other >= 0:
			ends[i].used = true
			ends[other].used = true
			curves.append(_curve(ends[i], ends[other]))
	# Only now, so that every corner was measured on whole edges.
	for c: Dictionary in curves:
		for k in 2:
			_give_way(c.ends[k], c.back, c.halves[k])

func _curve(a: Dictionary, b: Dictionary) -> Dictionary:
	var room := minf(LONG, minf(a.room, b.room))
	var back := minf(SHORT, room)
	while back < room and _along(a, back).distance_to(_along(b, back)) < GAP:
		back += 1.0
	back = minf(back, room)
	var tip: Vector2 = (a.at + b.at) / 2.0
	var from := _along(a, back)
	var to := _along(b, back)
	var pts := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		pts.append(from.lerp(tip, t).lerp(tip.lerp(to, t), t))
	# The ground between the curve and the corner. It starts a little way in, so that no gap shows.
	var side_a := _part(a, back)
	var side_b := _part(b, back)
	side_b.reverse()
	var fan := PackedVector2Array([tip - (pts[4] - tip).normalized() * 8.0]) + side_a + pts + side_b
	var i: int = a.line.idx[-1 if a.end else 0]
	a.shape.corners.append({"pts": fan, "idx": i})
	var second := pts.slice(4)
	second.reverse()
	return {"ends": [a, b], "back": back, "halves": [pts.slice(0, 5), second]}

## The spot this far along an edge from its cut end.
static func _along(e: Dictionary, far: float) -> Vector2:
	return _part(e, far)[-1]

## The first stretch of an edge from its cut end.
static func _part(e: Dictionary, far: float) -> PackedVector2Array:
	var pts: PackedVector2Array = e.line.pts
	var n := pts.size()
	var out := PackedVector2Array([e.at])
	for i in range(1, n):
		var next := pts[n - 1 - i] if e.end else pts[i]
		var gap := out[-1].distance_to(next)
		if gap >= far:
			out.append(out[-1].move_toward(next, far))
			break
		out.append(next)
		far -= gap
	return out

## Shortens an edge and ends it with its half of the curve, which starts where the edge now stops.
static func _give_way(e: Dictionary, back: float, half: PackedVector2Array) -> void:
	var pts: PackedVector2Array = e.line.pts
	var idx: PackedInt32Array = e.line.idx
	if e.end:
		pts.reverse()
		idx.reverse()
	var i := 1
	while i < pts.size() - 1 and pts[i - 1].distance_to(pts[i]) <= back:
		back -= pts[i - 1].distance_to(pts[i])
		i += 1
	var by := idx[i]
	pts = pts.slice(i)
	idx = idx.slice(i)
	var extra := half.duplicate()
	extra.reverse()
	pts = extra + pts
	var same := PackedInt32Array()
	same.resize(extra.size())
	same.fill(by)
	idx = same + idx
	if e.end:
		pts.reverse()
		idx.reverse()
	e.line.pts = pts
	e.line.idx = idx
