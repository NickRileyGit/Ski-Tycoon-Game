class_name RouteFinder
extends RefCounted
## Finds a natural downhill line between two points, staying on land you own.

const CELL := 12.0
const LIMITS := {"gentle": 0.2, "steady": 0.34, "steep": 0.9}

## allowed: Callable(Vector2) -> bool. Returns an empty path when there is no way down.
static func find(terrain: Object, from: Vector2, to: Vector2, style: String, allowed: Callable) -> PackedVector2Array:
	var limit: float = LIMITS[style]
	var pad := maxf(110.0, from.distance_to(to) * 0.45)
	var area := Rect2(from, Vector2.ZERO).expand(to).grow(pad)
	var w := ceili(area.size.x / CELL)
	var h := ceili(area.size.y / CELL)
	var total := w * h
	var heights := PackedFloat32Array()
	var open := PackedByteArray()
	heights.resize(total)
	open.resize(total)
	for i in total:
		var p := area.position + Vector2(i % w + 0.5, i / w + 0.5) * CELL
		open[i] = 1 if allowed.call(p) else 0
		if open[i]:
			heights[i] = terrain.height_at(p)
	var cell := func(p: Vector2) -> int:
		var c := ((p - area.position) / CELL).floor()
		return clampi(int(c.y), 0, h - 1) * w + clampi(int(c.x), 0, w - 1)
	var start: int = cell.call(from)
	var goal: int = cell.call(to)
	if not open[start] or not open[goal]:
		return PackedVector2Array()
	var steps: Array[Vector3] = []
	for y in range(-2, 3):
		for x in range(-2, 3):
			if (x or y) and not (absi(x) % 2 == 0 and absi(y) % 2 == 0):
				steps.append(Vector3(x, y, Vector2(x, y).length() * CELL))
	var cost := PackedFloat32Array()
	var prev := PackedInt32Array()
	cost.resize(total)
	cost.fill(INF)
	prev.resize(total)
	prev.fill(-1)
	cost[start] = 0.0
	var heap: Array[Vector2] = [Vector2(0, start)]
	while not heap.is_empty():
		var top := _pop(heap)
		var u := int(top.y)
		if u == goal:
			break
		if top.x > cost[u] + 0.01:
			continue
		var ux := u % w
		var uy := u / w
		for s in steps:
			var x := ux + int(s.x)
			var y := uy + int(s.y)
			if x < 0 or y < 0 or x >= w or y >= h:
				continue
			var v := y * w + x
			if not open[v]:
				continue
			var fall := Balance.SLOPE_SCALE * (heights[u] - heights[v]) / s.z
			# A gentle wave keeps runs from being ruler straight.
			var k := 1.25 + 0.25 * sin((x + area.position.x / CELL) * 0.55) * sin((y + area.position.y / CELL) * 0.45)
			if fall < 0.0:
				k += -fall * 90.0
			elif fall < 0.03:
				k += 1.0
			if fall > limit:
				k += (fall - limit) * 45.0
			if limit > 0.5 and fall < 0.35:
				k += (0.35 - fall) * 4.0
			var c := cost[u] + s.z * k
			if c < cost[v]:
				cost[v] = c
				prev[v] = u
				_push(heap, Vector2(c, v))
	if prev[goal] < 0:
		return PackedVector2Array()
	var pts := PackedVector2Array([to])
	var at := prev[goal]
	while at != start and at >= 0:
		pts.append(area.position + Vector2(at % w + 0.5, at / w + 0.5) * CELL)
		at = prev[at]
	pts.append(from)
	pts.reverse()
	return smooth(pts)

## Rounds the corners, then spaces the points 4 px apart.
static func smooth(pts: PackedVector2Array) -> PackedVector2Array:
	for pass_ in 3:
		if pts.size() < 3:
			break
		var o := PackedVector2Array([pts[0]])
		for i in pts.size() - 1:
			o.append(pts[i].lerp(pts[i + 1], 0.25))
			o.append(pts[i].lerp(pts[i + 1], 0.75))
		o.append(pts[-1])
		pts = o
	var out := PackedVector2Array([pts[0]])
	var last := pts[0]
	for p in pts:
		while last.distance_to(p) >= 4.0:
			last = last.move_toward(p, 4.0)
			out.append(last)
	if out[-1].distance_to(pts[-1]) > 0.5:
		out.append(pts[-1])
	return out

static func _push(a: Array[Vector2], e: Vector2) -> void:
	a.append(e)
	var i := a.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if a[p].x <= e.x:
			break
		a[i] = a[p]
		i = p
	a[i] = e

static func _pop(a: Array[Vector2]) -> Vector2:
	var r := a[0]
	var e: Vector2 = a.pop_back()
	var n := a.size()
	if n == 0:
		return r
	var i := 0
	while true:
		var c := 2 * i + 1
		if c >= n:
			break
		if c + 1 < n and a[c + 1].x < a[c].x:
			c += 1
		if a[c].x >= e.x:
			break
		a[i] = a[c]
		i = c
	a[i] = e
	return r
