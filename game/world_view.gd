class_name WorldView
extends Node2D
## Draws the resort on top of the mountain, in the mountain's own picture space.

const DETAIL_ZOOM := 0.8
const CABLE := 13.0
enum { GRASS, PATCHY, THIN, SNOWY }   ## how a part of a run looks

const LAND_STEP := 400.0   ## scrolling this far draws the land for sale again

var resort: Resort
var crowd: Crowd
var show_ratings := false
var show_land := false
var show_falls := false    ## while drawing a run or lift from above
var labels := Callable()   ## in the slope difficulty view, gives the heights to write on the lines
var hover_plot := Vector2i(9999, 9999)
var picked := {}          ## the thing or plot whose card is open
var show_circles := false  ## while placing a snowmaker, everyone's circle shows
var draft := {}           ## what a build tool is lining up: {pts, item, ok}
var no_go := ["", Vector2.INF]   ## the building tool in hand and where its line starts, to mark the ground buildings block
var zoom := 1.0
var _land_drawn := 0
var early := false        ## patrol is still clearing runs, and nobody may ski those yet
var calm := true          ## time passes slowly enough to see patrol at work
var scene: AvalancheScene ## the avalanche coming down, if there is one
var cover := Resort._bare_pack()   ## how white the ground is by height, as the mountain shows it

var _static := Node2D.new()
var _moving := Node2D.new()
var _paths := {}          ## item id -> {pic, hid}
var _no_go_for := []       ## what _no_go_lines was worked out for
var _no_go_lines := PackedVector2Array()   ## in the picture
var _shapes := {}         ## run id -> its edges and round ends in the picture, see RunEdges
var _edged := []          ## the runs that _shapes was made for
var _last_zoom := 1.0
var _rested := 0.0        ## seconds since the zoom last changed

func setup(r: Resort, c: Crowd) -> void:
	resort = r
	crowd = c
	Sprites.load_all()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not _static.get_parent():
		add_child(_static)
		add_child(_moving)
		_static.draw.connect(_draw_static)
		_moving.draw.connect(_draw_moving)
	_paths = {}
	_edged = []
	redraw()

## The camera has gone round to the other side, so every line lands somewhere new.
func turned() -> void:
	_paths = {}
	for shape: Dictionary in _shapes.values():
		_put_shape(shape)
	redraw()

func redraw() -> void:
	_no_go_for = []
	_static.queue_redraw()

## Drawing everything again takes a big resort long enough to stutter, so while the camera zooms
## the last drawing is only stretched. It is redone once the zoom rests or has gone a long way.
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam:
		_rested = _rested + dt if is_equal_approx(cam.zoom.x, _last_zoom) else 0.0
		_last_zoom = cam.zoom.x
		var off := maxf(cam.zoom.x / zoom, zoom / cam.zoom.x)
		if off > 1.03 and _rested > 0.1 or off > 2.0 or (cam.zoom.x < DETAIL_ZOOM) != (zoom < DETAIL_ZOOM):
			zoom = cam.zoom.x
			redraw()
		# Plots for sale are only drawn around the middle of the screen.
		var land := roundi(cam.position.x / LAND_STEP)
		if land != _land_drawn and (show_land or resort and resort.plots.is_empty()):
			_land_drawn = land
			redraw()
	_moving.queue_redraw()

func path_of(item: Dictionary) -> Dictionary:
	var key: int = item.get("id", -1)
	if key >= 0 and _paths.has(key):
		return _paths[key]
	var pic := PackedVector2Array()
	var hid := PackedByteArray()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var pts: PackedVector2Array = item.path
	for i in pts.size():
		var side := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).orthogonal().normalized() * Resort.half_width(item)
		pic.append(Terrain.to_picture(pts[i]))
		left.append(Terrain.to_picture(pts[i] + side))
		right.append(Terrain.to_picture(pts[i] - side))
		hid.append(1 if Terrain.is_hidden(pts[i]) else 0)
	var out := {"pic": pic, "hid": hid, "left": left, "right": right}
	if key >= 0:
		_paths[key] = out
	return out

# ---------------------------------------------------------------- things that rarely change

func _draw_static() -> void:
	if not resort:
		return
	var c := _static
	_draw_land(c)
	_join_runs()
	# All the ground first, so no run covers the edge of another.
	for run in resort.runs:
		_snow(c, run, path_of(run), true)
	for run in resort.runs:
		_snow(c, run, path_of(run), false)
	if show_ratings:
		for run in resort.runs:
			_tint(c, run)
	for run in resort.runs:
		_draw_edges(c, run, false)
	for p in resort.projects:
		if p.item.type == "run":
			if show_ratings:
				_tint(c, p.item)
			_draw_edges(c, p.item, true)
	if picked.has("item") and Resort.is_park(picked.item):
		for side: String in ["left", "right"]:
			_trace(c, path_of(picked.item), side, Color("ffd23f"), maxf(3.0, 3.0 / zoom))
	elif picked.has("item") and picked.item.type == "run":
		_trace(c, path_of(picked.item), "pic", Color("ffd23f"), maxf(3.0, 3.0 / zoom))
	for j in resort.avalanches.jobs:
		if j.kind == "dig" and not (scene.is_on and scene.what.run == j.id):
			AvalancheScene.aftermath(c, path_of(resort.find(j.id)), j)
	var things := []
	if resort.avalanches.gear.blasters:
		for run in resort.runs:
			if Avalanches.can_slide(run):
				var i: int = resort.avalanches.spot_of(run).from
				var side: Vector2 = (run.path[mini(i + 1, run.path.size() - 1)] - run.path[maxi(i - 1, 0)]).orthogonal().normalized()
				var at: Vector2 = run.path[i] + side * (Balance.RUN_HALF_WIDTH + 4.0)
				things.append([at.y, "blaster", run, at])
	for l in resort.all_of("lift"):
		things.append([l.bottom.y, "station", l, l.bottom])
		things.append([l.top.y, "station", l, l.top])
		var n := maxi(2, roundi(l.bottom.distance_to(l.top) / (40.0 if l.kind == "tow" else 85.0)))
		for i in range(1, n):
			var p: Vector2 = l.bottom.lerp(l.top, i / float(n))
			things.append([p.y, "tower", l, p])
	for b in resort.all_of("building"):
		things.append([b.at.y, "building", b, b.at])
	for m in resort.all_of("snowmaker"):
		things.append([m.at.y, "snowmaker", m, m.at])
	for b in resort.buildings:
		if b.kind == "parking":
			_draw_driveway(c, b)
	things.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if Terrain.from_behind else a[0] < b[0])
	for l in resort.lifts:
		_draw_cable(c, l)
	for t: Array in things:
		_draw_thing(c, t[1], t[2], t[3])
	for p in resort.projects:
		if not p.item.type in ["shop", "feature"]:
			_draw_sign(c, p)
	for j in resort.avalanches.jobs:
		if j.kind in ["dig", "repair"] and not (scene.is_on and scene.what.run == j.id):
			_draw_sign(c, {"item": resort.find(j.id)})
	if zoom < DETAIL_ZOOM:
		_draw_far(c)

## Works out where runs meet, when one was added, finished or removed.
func _join_runs() -> void:
	var building := []
	for p in resort.projects:
		if p.item.type == "run" and not p.has("to"):
			building.append(p.item)
	var ids := func(r: Dictionary) -> int: return r.id
	var now := [resort.runs.map(ids), building.map(ids)]
	if now == _edged:
		return
	# Work under way leaves finished runs alone, so those only change when one of them does.
	var shapes := []
	if _edged.is_empty() or now[0] != _edged[0]:
		_shapes = {}
		_paths = {}     # Their ground changes shape too.
		shapes = RunEdges.between(resort.runs, resort.runs).shapes
	if building:
		shapes += RunEdges.between(building, resort.runs + building, false).shapes
	for shape: Dictionary in shapes:
		_shapes[shape.id] = shape
		_put_shape(shape)
	_edged = now

## Where the edges, round ends and corners land in the picture, from the side that is showing.
func _put_shape(shape: Dictionary) -> void:
	for kind: String in ["lines", "caps", "corners", "strips"]:
		for part: Dictionary in shape[kind]:
			var pic := PackedVector2Array()
			for q: Vector2 in part.pts:
				pic.append(Terrain.to_picture(q))
			part.pic = pic

## Colors a run by how hard it is. The snow or grass is mixed in here, not seen through, so
## the color stays the same where runs overlap.
func _tint(c: Node2D, run: Dictionary) -> void:
	var p := path_of(run)
	var col: Color = Sprites.RATING[run.rating]
	for i in range(1, p.pic.size()):
		if not p.hid[i]:
			var tint := Color(col, 0.75)     # Work under way has trees below it, no snow or grass yet.
			if p.has("thin"):
				tint = Color("eef4fd" if p.thin[mini(i / Balance.SECTION, p.thin.size() - 1)] > PATCHY else "a4ca64").lerp(col, 0.75)
			c.draw_line((p.left[i - 1] + p.right[i - 1]) / 2, (p.right[i] + p.left[i]) / 2, tint, 8.0)

func _draw_edges(c: Node2D, run: Dictionary, building: bool) -> void:
	var p := path_of(run)
	var col: Color = Sprites.RATING[run.rating]
	var shut := not building and resort.in_season() and not resort.net.is_open(run.id)
	var late: bool = early and not shut and not building and not resort.net.early.has(run.id)
	if building:
		col = Color("ff9d2e")
	elif shut:
		col = Color("d0402f")
	elif late:
		col = Color("ffb02e")
	elif labels.is_valid():
		col = Color.WHITE     # The ground has the colors now, so a run needs another edge to stand out.
	var dash := 3 if building or shut or late else 0
	for line: Dictionary in _shapes[run.id].lines:
		for k in range(1, line.pic.size()):
			var i: int = maxi(line.idx[k - 1], line.idx[k])
			if not p.hid[i] and not (dash and (i / dash) % 2):
				c.draw_line(line.pic[k - 1], line.pic[k], col, 1.0)
	if Resort.is_park(run):
		if show_ratings:
			return
		for f: Dictionary in resort.features_in(run) if not building else []:
			if resort.find(f.id) and not Resort.has_melted(run, f.kind):
				_draw_feature(c, run, f)

## A spot in a park: along is 0 at the top and 1 at the bottom, across is -1 at one edge and 1 at the other.
## Seen from the front, the first lane is on the left, the same as inside the park.
static func in_park(park: Dictionary, along: float, across: float) -> Vector2:
	var top: Vector2 = park.path[0]
	var side: Vector2 = (park.path[-1] - top).orthogonal().normalized()
	if side.x < 0.0:
		side = -side
	return top.lerp(park.path[-1], along) + side * across * Balance.PARK.half_width

## A park feature small enough for the mountain. The full pictures are in ParkArt.
func _draw_feature(c: Node2D, park: Dictionary, f: Dictionary) -> void:
	var rows: int = Balance.FEATURES[f.kind].rows
	var from: float = f.spot / Balance.PARK_LANES / float(Balance.PARK_ROWS)
	var long := rows / float(Balance.PARK_ROWS)
	var across: float = (f.spot % Balance.PARK_LANES - 1) * 0.62
	var spot := func(along: float, out := 0.0) -> Vector2: return Terrain.to_picture(in_park(park, from + long * along, across + out)).round()
	if Terrain.is_hidden(in_park(park, from + long * 0.5, across)):
		return
	var white := is_white(park.at)
	var top := Color("ffffff" if white else "c9e08a")
	var face := Color("7f9fd0" if white else "5d8c43")
	var mid: Vector2 = spot.call(0.5)
	match f.kind:
		"box", "rail", "rainbow":
			var col := Color({"box": "ff7a2f", "rail": "e8413a", "rainbow": "7a4fd0"}[f.kind])
			c.draw_line(spot.call(0.25) + Vector2(1, 1), spot.call(0.8) + Vector2(1, 1), face, 2.0)
			c.draw_line(spot.call(0.25) - Vector2(0, 2), spot.call(0.8) - Vector2(0, 2), Sprites.INK, 3.0 if f.kind == "box" else 2.0)
			c.draw_line(spot.call(0.25) - Vector2(0, 2), spot.call(0.8) - Vector2(0, 2), col, 2.0 if f.kind == "box" else 1.0)
		"stairs":
			for k in 4:
				c.draw_rect(Rect2(mid + Vector2(-4, -5 + k * 3), Vector2(8, 2)), Color("6d7391"))
				c.draw_rect(Rect2(mid + Vector2(-4, -5 + k * 3), Vector2(8, 1)), Color("c3c8da"))
			c.draw_line(mid + Vector2(0, -8), mid + Vector2(0, 7), Color("e8413a"), 1.0)
		"kicker", "table", "jump":
			var w: float = {"kicker": 5.0, "table": 7.0, "jump": 9.0}[f.kind]
			var h: float = {"kicker": 2.0, "table": 3.0, "jump": 5.0}[f.kind]
			var lip: Vector2 = spot.call(0.45)
			c.draw_rect(Rect2(lip - Vector2(w / 2.0, h + 4.0).floor(), Vector2(w, h + 1.0)), top)
			c.draw_rect(Rect2(lip - Vector2(w / 2.0, 3.0).floor(), Vector2(w, h)), face)
			c.draw_rect(Rect2(lip - Vector2(w / 2.0, 4.0).floor(), Vector2(w, 1)), Color("2b6fdb"))
			c.draw_rect(Rect2(spot.call(0.8) - Vector2(w / 2.0, 2.0).floor(), Vector2(w, 3)), top)
			c.draw_rect(Rect2(spot.call(0.8) - Vector2(w / 2.0, -1.0).floor(), Vector2(w, 1)), face)
		"halfpipe", "superpipe":
			var w := 4.0 if f.kind == "halfpipe" else 5.0
			var a: Vector2 = spot.call(0.08)
			var b: Vector2 = spot.call(0.95)
			c.draw_line(a, b, Color("d6e4f7" if white else "8bb655"), w * 2.0)
			for s: float in [-1.0, 1.0]:
				c.draw_line(a + Vector2(s * w, 0), b + Vector2(s * w, 0), face if s < 0.0 else Color("a9c3e8" if white else "7aa94c"), 2.0)
				c.draw_line(a + Vector2(s * (w + 1.5), -1), b + Vector2(s * (w + 1.5), -1), top, 1.0)
				c.draw_line(a + Vector2(s * (w + 2.5), -1), b + Vector2(s * (w + 2.5), -1), Color("2b6fdb"), 1.0)
		"bigair":
			var gate: Vector2 = spot.call(0.12)
			var lip: Vector2 = spot.call(0.5)
			c.draw_line(gate, lip, Sprites.INK, 7.0)
			c.draw_line(gate, lip, top, 5.0)
			c.draw_rect(Rect2(lip + Vector2(-4, 0), Vector2(8, 7)), Sprites.INK)
			c.draw_rect(Rect2(lip + Vector2(-3, 0), Vector2(6, 6)), Color("c8322a"))
			c.draw_rect(Rect2(gate + Vector2(-5, -9), Vector2(10, 10)), Sprites.INK)
			c.draw_rect(Rect2(gate + Vector2(-4, -8), Vector2(8, 5)), Color("ffd23f"))
			c.draw_line(spot.call(0.75), spot.call(0.97), top, 9.0)
			c.draw_line(spot.call(0.97) - Vector2(5, 0), spot.call(0.97) + Vector2(5, 0), face, 1.0)

## The ground on a run, lit from the left like the mountain: snow, or mown grass in summer. The
## shapes are kept until a part of the run gains or loses enough snow to look different, because big resorts have hundreds of them.
## under: only the parts that go below every run, where this one runs into others.
func _snow(c: Node2D, run: Dictionary, p: Dictionary, under: bool) -> void:
	var thin := PackedByteArray()
	for d: float in run.sections:
		var white := Resort.snow_cover(d, resort.day_of_year())
		thin.append(GRASS if white < 0.15 else PATCHY if white < 0.6 else THIN if d < run.needs else SNOWY)
	if p.get("thin") != thin:
		p.thin = thin
		_shape_snow(run, p)
	var part: Dictionary = p.under if under else p.over
	if part.corners:
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), part.order, part.corners, part.colors)

func _shape_snow(run: Dictionary, p: Dictionary) -> void:
	const TONES := [Color("ffffff"), Color("eef4fd"), Color("d6e4f7"), Color("b4cbec")]
	const MOWN := [Color("b9da74"), Color("a4ca64"), Color("8bb655"), Color("6f9b49")]
	var pts: PackedVector2Array = run.path
	var shape: Dictionary = _shapes[run.id]
	var parts := []
	for k in 2:
		parts.append({"corners": PackedVector2Array(), "colors": PackedColorArray(), "order": PackedInt32Array()})
	var specks := []   ## [rect, colour], on top of the snow
	var look := func(i: int) -> Array:
		var dx := (Terrain.height_at(pts[i] + Vector2(4, 0)) - Terrain.height_at(pts[i] - Vector2(4, 0))) / 8.0 * Terrain.rightward()
		var state: int = p.thin[mini(i / Balance.SECTION, p.thin.size() - 1)]
		return [state, MOWN if state <= PATCHY else TONES, clampi(roundi(0.4 - dx * 2.0), 0, 2)]
	for fan: Dictionary in shape.caps + shape.corners + shape.strips:
		if not p.hid[fan.idx]:
			var here: Array = look.call(fan.idx)
			_add_fan(parts[0], fan.pic, here[1][here[2]])
	for i in range(1, pts.size()):
		if p.hid[i]:
			continue
		var buried: bool = i <= shape.buried[0] or i >= pts.size() - shape.buried[1]
		var here: Array = look.call(i)
		var state: int = here[0]
		var tones: Array = here[1]
		_add_fan(parts[0 if buried else 1], PackedVector2Array([p.left[i - 1], p.right[i - 1], p.right[i], p.left[i]]), tones[here[2]])
		if buried:
			continue
		# Patches of snow, or grass pokes through where a run is still too thin to ski.
		var bare := state in [PATCHY, THIN]
		for k in 9 if bare else 3:
			var spot: Vector2 = p.left[i - 1].lerp(p.right[i], 0.12 + 0.76 * (hash(Vector2i(i, k)) % 100) / 100.0)
			specks.append([Rect2(spot.round(), Vector2.ONE * (2.0 if bare and k % 2 else 1.0)), Color.WHITE if state == PATCHY else Color("a08a5a") if bare else tones[here[2] + 1]])
	for s: Array in specks:
		var r: Rect2 = s[0]
		_add_fan(parts[1], PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), s[1])
	p.under = parts[0]
	p.over = parts[1]

## Adds a shape in one colour, as triangles that all start at its first point.
static func _add_fan(to: Dictionary, pts: PackedVector2Array, col: Color) -> void:
	var from: int = to.corners.size()
	to.corners.append_array(pts)
	for k in pts.size():
		to.colors.append(col)
	for k in range(1, pts.size() - 1):
		to.order.append_array(PackedInt32Array([from, from + k, from + k + 1]))

## Skiers wait in a winding line below the lift.
func _line_spot(bottom: Vector2, i: int) -> Vector2:
	var row := i / 9
	var across := i % 9 if row % 2 == 0 else 8 - i % 9
	return bottom + Vector2(-20.0 + across * 5.0, 5.0 + row * 7.0)

## Follows a line over the ground, skipping parts behind a ridge. dash > 0 breaks it up.
func _trace(c: Node2D, p: Dictionary, key: String, col: Color, width: float, dash := 0) -> void:
	var pts: PackedVector2Array = p[key]
	for i in range(1, pts.size()):
		if p.hid[i] or (dash and (i / dash) % 2):
			continue
		c.draw_line(pts[i - 1], pts[i], col, width)

func _draw_cable(c: Node2D, l: Dictionary) -> void:
	var up := 5.0 if l.kind == "tow" else CABLE
	var n := maxi(2, ceili(l.bottom.distance_to(l.top) / 12.0))
	for side: float in ([0.0] if l.kind == "tow" else [-1.0, 1.0]):
		var last := Vector2.INF
		for i in n + 1:
			var w: Vector2 = l.bottom.lerp(l.top, i / float(n))
			var q := Terrain.to_picture(w, up) + _side(l) * side * 5.0
			if last != Vector2.INF and not Terrain.is_hidden(w, up):
				c.draw_line(last, q, Sprites.INK, 1.0)
			last = q

func _side(l: Dictionary) -> Vector2:
	var d := (Terrain.to_picture(l.top) - Terrain.to_picture(l.bottom)).normalized()
	return Vector2(-d.y, d.x * 0.7)

## True if a ridge hides something standing on the ground. In front, a roof peeking over
## a ridge still counts as showing. From behind, that would lay buildings from the front
## over the ridge. Lift stations stay, because back runs start at them.
func _out_of_sight(what: String, at: Vector2) -> bool:
	return Terrain.is_hidden(at, 0.0 if Terrain.from_behind and what in ["building", "snowmaker"] else 8.0)

func _draw_thing(c: Node2D, what: String, item: Dictionary, at: Vector2) -> void:
	if _out_of_sight(what, at):
		return
	var q := Terrain.to_picture(at).round()
	var made := item.has("id") and not resort.find(item.id).is_empty()
	var col := Color.WHITE if made else Color(1, 1, 1, 0.55)
	var white := is_white(at)
	match what:
		"blaster":
			AvalancheScene.blaster(c, q)
		"station":
			var t: Texture2D = {"tow": Sprites.tow_shed, "double": Sprites.hut, "quad": Sprites.big_hut, "six": Sprites.fast_hut}[item.kind]
			t = Sprites.dressed(t, white)
			c.draw_texture(t, q - Vector2(t.get_width() / 2, t.get_height() - 2), col)
		"tower":
			if not made:
				return
			if item.kind == "tow":
				c.draw_rect(Rect2(q - Vector2(0, 6), Vector2(1, 6)), Sprites.INK)
			else:
				c.draw_rect(Rect2(q - Vector2(1, CABLE), Vector2(2, CABLE)), Sprites.INK)
				var s := _side(item) * 6.0
				c.draw_line(q - Vector2(0, CABLE) - s, q - Vector2(0, CABLE) + s, Sprites.INK, 2.0)
		"building":
			var t: Texture2D = {"chalet": Sprites.chalets, "hut": Sprites.warming_huts, "parking": Sprites.parkings}[item.kind][item.level]
			t = Sprites.dressed(t, white)
			var drop: int = {"chalet": t.get_height() - 8, "hut": t.get_height() - 5, "parking": 11}[item.kind]
			c.draw_texture(t, q - Vector2(t.get_width() / 2, drop), col)
		"snowmaker":
			var t := Sprites.dressed(Sprites.snowmaker, white)
			var flip := _facing(item) > 0.0
			c.draw_texture_rect(t, Rect2(q - Vector2(6, 11), t.get_size() * Vector2(-1 if flip else 1, 1)), false, col)

## Whether snow lies on the ground, and so on roofs, at a spot.
func is_white(at: Vector2) -> bool:
	return Resort._pack_at(cover, Terrain.height_at(at)) > 0.4

## A ploughed lane from a parking lot down to the valley road.
func _draw_driveway(c: Node2D, b: Dictionary) -> void:
	if Terrain.from_behind and Terrain.is_hidden(b.at):
		return
	var edge := Color(SlicePainter.ROAD_EDGE if is_white(b.at) else SlicePainter.ROAD_EDGE_SUMMER)
	var last := Vector2.INF
	for i in 21:
		var q := Terrain.to_picture(Vector2(b.at.x, lerpf(b.at.y, Terrain.ROAD.x + 5.0, i / 20.0)))
		if last != Vector2.INF:
			c.draw_line(last, q, edge, 13.0)
		last = q
	for i in 20:
		var a := Terrain.to_picture(Vector2(b.at.x, lerpf(b.at.y, Terrain.ROAD.x + 5.0, i / 20.0)))
		var e := Terrain.to_picture(Vector2(b.at.x, lerpf(b.at.y, Terrain.ROAD.x + 5.0, (i + 1) / 20.0)))
		c.draw_line(a, e, Color("5b6080"), 9.0)

func _draw_cars(c: Node2D) -> void:
	for car in crowd.cars:
		if Terrain.from_behind and Terrain.is_hidden(Vector2(car.x, car.y)):
			continue
		var t: Texture2D = Sprites.cars[car.look]
		c.draw_texture(t, (Terrain.to_picture(Vector2(car.x, car.y)) - Vector2(4, 5)).round())

## The yellow circle a snowmaker covers, lying on the ground, with the parts of runs it reaches in gold.
func _draw_circle(c: Node2D, at: Vector2, strong: bool) -> void:
	var wide := maxf(1.0, 1.6 / zoom)
	var last := Vector2.INF
	for i in 49:
		var w := at + Vector2.from_angle(i * TAU / 48.0) * Balance.SNOWMAKER.radius
		var q := Terrain.to_picture(w)
		if last != Vector2.INF and not Terrain.is_hidden(w):
			if strong:
				c.draw_line(last, q, Sprites.INK, wide * 2.2)
			c.draw_line(last, q, Color("ffd23f", 1.0 if strong else 0.65), wide)
		last = q
	for part: Array in resort.covered_by(at):
		var p := path_of(part[0])
		for k: int in part[1]:
			for i in range(k * Balance.SECTION, mini((k + 1) * Balance.SECTION, p.pic.size() - 1)):
				if not p.hid[i]:
					c.draw_line(p.pic[i], p.pic[i + 1], Color("ffd23f", 0.6 if strong else 0.3), 6.0)

func _facing(m: Dictionary) -> float:
	var path: PackedVector2Array = resort.run_beside(m.at).get("path", PackedVector2Array())
	var best := Vector2.INF
	for p in path:
		if p.distance_to(m.at) < best.distance_to(m.at):
			best = p
	return Terrain.rightward() if path and best.x > m.at.x else -Terrain.rightward()

func _draw_sign(c: Node2D, p: Dictionary) -> void:
	var item: Dictionary = p.item
	var at: Vector2 = item.at if item.has("at") else item.path[item.path.size() / 2] if item.type == "run" else item.bottom.lerp(item.top, 0.5)
	if Terrain.from_behind and Terrain.is_hidden(at):
		return
	var q := Terrain.to_picture(at)
	var k := maxf(1.0, 1.0 / zoom)
	c.draw_set_transform(q, 0.0, Vector2(k, k))
	c.draw_texture(Sprites.works, Vector2(-6, -16))
	c.draw_set_transform(Vector2.ZERO)

## Over the bottom of a lift: gold when it needs a repair, red when it has broken down, white while it is being repaired.
func _draw_wrench(c: Node2D, l: Dictionary) -> void:
	if _out_of_sight("station", l.bottom):
		return
	var k := maxf(1.0, 1.0 / zoom)
	c.draw_set_transform(Terrain.to_picture(l.bottom), 0.0, Vector2(k, k))
	var broken: bool = resort.lift_care.is_broken(l.id)
	var back := Color("e8413a") if broken else Color.WHITE if resort.lift_care.job_on(l.id) else Look.GOLD
	c.draw_rect(Rect2(-9, -43, 18, 18), Sprites.INK)
	c.draw_rect(Rect2(-8, -42, 16, 16), back)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-3, -26), Vector2(3, -26), Vector2(0, -22)]), Sprites.INK)
	var ink := Color.WHITE if broken else Sprites.INK
	for p: Array in [[2, -41, 2, 3], [5, -38, 3, 2], [1, -39, 2, 4], [3, -37, 3, 2], [-1, -37, 3, 3], [-3, -35, 3, 3], [-5, -33, 3, 3], [-6, -31, 3, 3]]:
		c.draw_rect(Rect2(p[0], p[1], p[2], p[3]), ink)
	c.draw_set_transform(Vector2.ZERO)

## Smoke from the motor of a lift that has broken down.
func _draw_smoke(c: Node2D) -> void:
	for j in resort.lift_care.jobs:
		var l := resort.find(j.id)
		if j.kind != "broken" or l.is_empty() or _out_of_sight("station", l.bottom):
			continue
		var from := Terrain.to_picture(l.bottom) + Vector2(5, -12)
		for k in 9:
			var t := fposmod(Time.get_ticks_msec() / 1000.0 * 0.4 + k / 9.0, 1.0)
			var big := roundf(2.0 + t * 5.0)
			c.draw_rect(Rect2((from + Vector2(t * 12.0 + sin(k * 2.3) * 2.0, -t * 26.0)).round(), Vector2.ONE * big), Color("3c4157" if k % 2 else "6d7390", 0.85 - t * 0.8))

func _draw_far(c: Node2D) -> void:
	for m in resort.snowmakers:
		if Terrain.from_behind and Terrain.is_hidden(m.at):
			continue
		c.draw_circle(Terrain.to_picture(m.at), 3.0 / zoom, Color("ffb02e"))
	for run in resort.runs:
		if labels.is_valid():
			_trace(c, path_of(run), "pic", Color.WHITE, 4.0 / zoom)
		_trace(c, path_of(run), "pic", Sprites.RATING[run.rating], 1.6 / zoom)
	for l in resort.lifts:
		if Terrain.from_behind:
			continue     # Too close in to need these, and most would cut through a ridge.
		var a := Terrain.to_picture(l.bottom)
		var b := Terrain.to_picture(l.top)
		c.draw_line(a, b, Color("c8322a"), 2.0 / zoom)
		for e: Vector2 in [a, b]:
			c.draw_rect(Rect2(e - Vector2(3, 3) / zoom, Vector2(6, 6) / zoom), Color("c8322a"))

func _draw_land(c: Node2D) -> void:
	var span := {}
	if resort.plots.is_empty():
		var mid := Land.at_world(centre()).x
		for x in range(mid - 6, mid + 7):
			span[Vector2i(x, Land.BANDS - 1)] = true
	else:
		for p: Vector2i in resort.plots:
			span[p] = true
			for n in Land.neighbours(p):
				span[n] = true
	for p: Vector2i in span:
		var mine: bool = resort.plots.has(p)
		var col := Color("ffd23f") if mine else Color.WHITE
		var on: bool = p == hover_plot or picked.get("plot", Vector2i(9999, 9999)) == p
		if show_land:
			# Your own plots only get a faint line here, enough to pick one to sell.
			_outline(c, p, Color(col, 0.45 if mine and not on else 1.0), (3.0 if on else 0.8 if mine else 1.6) / minf(zoom, 1.5), 0.0 if mine and not on else 1.0)
			_plot_label(c, p, mine)
		elif resort.plots.is_empty():
			_outline(c, p, Color(col, 0.8), 1.7 / minf(zoom, 1.5), 0.4)
	_draw_border(c)

## One line around everything you own.
func _draw_border(c: Node2D) -> void:
	for p: Vector2i in resort.plots:
		var r := Rect2(Land.rect(p).position * 8, Land.rect(p).size * 8)
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for k in 4:
			if not resort.plots.has(p + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][k]):
				_edge(c, corners[k], corners[(k + 1) % 4], Color("ffd23f", 0.95), 2.4 / minf(zoom, 1.5), 0.55)

func _outline(c: Node2D, plot: Vector2i, col: Color, width: float, ink := 1.0) -> void:
	var r := Rect2(Land.rect(plot).position * 8, Land.rect(plot).size * 8).grow(-3)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		_edge(c, corners[k], corners[(k + 1) % 4], col, width, ink)

func _edge(c: Node2D, a: Vector2, b: Vector2, col: Color, width: float, ink: float) -> void:
	var last := Vector2.INF
	for i in 33:
		var w := a.lerp(b, i / 32.0)
		var q := Terrain.to_picture(w)
		if last != Vector2.INF and not Terrain.is_hidden(w):
			c.draw_line(last, q, Color(Sprites.INK, ink), width * 2.2)
			c.draw_line(last, q, col, width)
		last = q

func _plot_label(c: Node2D, plot: Vector2i, mine: bool) -> void:
	var font := ThemeDB.fallback_font if not Look.font else Look.font
	var text := "Yours" if mine else Resort.coins(resort.land_price(plot))
	var r := Land.rect(plot)
	if Terrain.from_behind and Terrain.is_hidden(Vector2(r.get_center()) * 8.0):
		return
	var q := Terrain.to_picture(Vector2(r.get_center()) * 8.0)
	var k := 1.0 / zoom
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	c.draw_set_transform(q, 0.0, Vector2(k, k))
	c.draw_rect(Rect2(-w / 2 - 8, -15, w + 16, 28), Sprites.INK)
	c.draw_rect(Rect2(-w / 2 - 6, -13, w + 12, 24), Color("ffd23f") if mine else Color.WHITE)
	c.draw_string(font, Vector2(-w / 2, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Sprites.INK)
	c.draw_set_transform(Vector2.ZERO)

## The spot on the ground in the middle of the screen.
func centre() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	if not cam:
		return Vector2(1400, 1300)
	var w := Terrain.to_world(cam.get_screen_center_position())
	if w != Vector2.INF:
		return w
	# Looking at the sky, so take the ridge or peak below it.
	var x := cam.get_screen_center_position().x * Terrain.rightward()
	return Vector2(x, BackSide.fold(roundi(x / BackSide.COLUMN)).y if Terrain.from_behind else 120.0)

# ---------------------------------------------------------------- skiers, chairs and the build tool

func _draw_moving() -> void:
	if not resort:
		return
	var c := _moving
	if show_circles:
		for m in resort.all_of("snowmaker"):
			_draw_circle(c, m.at, false)
	if picked.get("item", {}).get("type", "") == "snowmaker":
		_draw_circle(c, picked.item.at, true)
	if draft.has("item") and draft.item.type == "snowmaker":
		_draw_circle(c, draft.item.at, true)
	_draw_event(c)
	if zoom >= 0.45:
		_draw_cars(c)
		_draw_people(c)
		_draw_snowmaking(c)
		_draw_patrol(c)
		_draw_smoke(c)
	for l in resort.lifts:
		if resort.lift_care.job_on(l.id) or resort.lift_care.condition(l) < Balance.LIFT_WARNS:
			_draw_wrench(c, l)
	if labels.is_valid():
		_draw_heights(c)
	elif show_falls and Terrain.from_above:
		_draw_falls(c)
	_draw_no_go(c)
	if not draft.is_empty():
		_draw_draft(c)

## A red edge around the buildings, inside which the tool in hand can't be used.
func _draw_no_go(c: Node2D) -> void:
	var now := no_go + [Terrain.from_behind, Terrain.from_above]
	if now != _no_go_for:
		_no_go_for = now
		_no_go_lines.clear()
		var edges := resort.no_go_edges(no_go[0], no_go[1])
		for i in range(0, edges.size(), 2):
			if not Terrain.is_hidden(edges[i]) and not Terrain.is_hidden(edges[i + 1]):
				_no_go_lines.append(Terrain.to_picture(edges[i]))
				_no_go_lines.append(Terrain.to_picture(edges[i + 1]))
	if _no_go_lines:
		var w := maxf(1.5, 2.0 / zoom)
		c.draw_multiline(_no_go_lines, Sprites.INK, w * 2.0)
		c.draw_multiline(_no_go_lines, Color("ff5a4f"), w)

## While an event is on, a gate stands in front of the biggest chalet and flags fly at the lifts.
func _draw_event(c: Node2D) -> void:
	var event := resort.event_on()
	if not event:
		return
	var clock := Time.get_ticks_msec() / 1000.0
	var chalet := resort.main_chalet()
	for i in resort.lifts.size():
		var at: Vector2 = resort.lifts[i].bottom
		if not _out_of_sight("station", at):
			for k in 2:
				EventDressing.flag(c, Terrain.to_picture(at) + Vector2(-17 + k * 30, 6), 22.0, 10, i + k, clock)
	if chalet and not _out_of_sight("building", chalet.at):
		EventDressing.draw_gate(c, event.key, Terrain.to_picture(chalet.at) + Vector2(0, 8), clock)

func _draw_people(c: Node2D) -> void:
	for s in crowd.skiers:
		if s.on != "run":
			continue
		var run := resort.find(s.id)
		if run.is_empty():
			continue
		var p := path_of(run)
		var i := mini(int(s.i), p.pic.size() - 2)
		if p.hid[i]:
			continue
		var q: Vector2 = p.pic[i].lerp(p.pic[i + 1], s.i - i) + Vector2(sin(_sway(s)) * (3.8 if s.board else 2.6), 0)
		if Resort.is_park(run):
			q = _park_rider(run, s)
		_person(c, s, q)
	for l in resort.lifts:
		var line: Array = crowd.lines.get(l.id, [])
		for i in mini(line.size(), 60):
			var w: Vector2 = _line_spot(l.bottom, i)
			if not Terrain.is_hidden(w):
				_person(c, line[i], Terrain.to_picture(w))
		var side := _side(l)
		for slot: Dictionary in crowd.slots.get(l.id, []):
			var up: bool = slot.f <= 1.0
			var f: float = slot.f if up else 2.0 - slot.f
			var w: Vector2 = l.bottom.lerp(l.top, f)
			if l.kind == "tow":
				if up and slot.riders and not Terrain.is_hidden(w):
					_person(c, slot.riders[0], Terrain.to_picture(w) + Vector2(2, 0))
				continue
			if Terrain.is_hidden(w, CABLE):
				continue
			var q := Terrain.to_picture(w, CABLE) + side * (-5.0 if up else 5.0)
			var t: Texture2D = ({"double": Sprites.chairs, "quad": Sprites.quads, "six": Sprites.sixes}[l.kind])[slot.riders.size() if up else 0]
			c.draw_texture(t, (q - Vector2(t.get_width() / 2, 0)).round())

## Riders in a park keep to one lane and leave the ground on its jumps.
func _park_rider(park: Dictionary, s: Dictionary) -> Vector2:
	var along: float = clampf(s.i / (park.path.size() - 1.0), 0.0, 1.0)
	var lane := int(s.wob * 10.0) % Balance.PARK_LANES
	var up := 0.0
	var swing := sin(_sway(s)) * 0.1
	for f: Dictionary in park.features:
		var t: float = (along * Balance.PARK_ROWS - f.spot / Balance.PARK_LANES) / Balance.FEATURES[f.kind].rows
		if f.spot % Balance.PARK_LANES == lane and t > 0.0 and t < 1.0:
			var high: float = {"kicker": 5.0, "table": 8.0, "jump": 13.0, "bigair": 22.0}.get(f.kind, 0.0)
			up = sin(clampf((t - 0.45) / 0.45, 0.0, 1.0) * PI) * high
			swing = sin(t * TAU * 1.5) * 0.36 if f.kind in ["halfpipe", "superpipe"] else 0.0
	return Terrain.to_picture(in_park(park, along, (lane - 1) * 0.62 + swing), up)

## Patrol clearing runs in the morning, and digging out buried ones all day.
func _draw_patrol(c: Node2D) -> void:
	var a := resort.avalanches
	if early and calm:
		for id: int in a.plans:
			var run := resort.find(id)
			if a.is_late(id) and run:
				AvalancheScene.blast(c, path_of(run), a.spot_of(run).from, crowd.clock, id)
	for j in a.jobs:
		var run := resort.find(j.id)
		if j.kind != "dig" or run.is_empty() or scene.is_on and scene.what.run == j.id:
			continue
		var p := path_of(run)
		for k in 3:
			var i := mini(int(lerpf(j.from, j.to, 0.5 + 0.18 * k)), p.pic.size() - 1)
			if not p.hid[i]:
				AvalancheScene.patroller(c, p.pic[i] + Vector2(k * 5.0 - 5.0, 0), int(crowd.clock * 3.0) + k)

## Snow drifting out of the machines that ran last night.
func _draw_snowmaking(c: Node2D) -> void:
	for m in resort.snowmakers:
		if m.made <= 0.0 or _out_of_sight("snowmaker", m.at):
			continue
		var way := _facing(m)
		var from := Terrain.to_picture(m.at) + Vector2(way * 5.0, -8.0)
		for k in 26:
			var t := fposmod(Time.get_ticks_msec() / 1000.0 * 0.7 + k * 0.383, 1.0)
			var spread := sin(k * 12.9) * 5.0 * t
			var q := from + Vector2(way * t * 24.0, -9.0 * t + 15.0 * t * t + spread)
			c.draw_rect(Rect2(q.round(), Vector2.ONE * (2.0 if k % 3 == 0 else 1.0)), Color("ffffff" if k % 2 else "9fc3ee", 1.0 - t * 0.6))

func _person(c: Node2D, s: Dictionary, q: Vector2) -> void:
	if zoom >= DETAIL_ZOOM:
		if s.board:
			c.draw_texture(Sprites.boarders[s.look * 2 + int(cos(_sway(s)) < 0.0)], (q - Vector2(4, 7)).round())
		else:
			c.draw_texture(Sprites.skiers[s.look], (q - Vector2(3, 7)).round())
	else:
		c.draw_rect(Rect2(q - Vector2(1, 2), Vector2(2, 2)), Color(Sprites.OUTFITS[s.look][2]))

## Where someone is in their turns. Snowboarders take wider, slower ones.
func _sway(s: Dictionary) -> float:
	return crowd.clock * (1.4 if s.board else 2.0) + s.wob

## Feet above the valley floor, on the thick lines of the slope difficulty view.
func _draw_heights(c: Node2D) -> void:
	const SIZE := 18
	const APART := 30.0          # Screen points between two on top of each other.
	var last := Vector3(INF, INF, 0.0)
	for at: Vector3 in labels.call():
		if at.x == last.x and absf(at.y - last.y) * zoom_now() < APART:
			continue
		last = at
		var text := "%s ft" % Resort.coins(int(at.z))
		var left := -Look.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x / 2.0
		c.draw_set_transform(Vector2(at.x, at.y), 0.0, Vector2.ONE / zoom_now())
		c.draw_string_outline(Look.font, Vector2(left, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 7, Sprites.INK)
		c.draw_string(Look.font, Vector2(left, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color.WHITE)
	c.draw_set_transform(Vector2.ZERO)

func zoom_now() -> float:
	return get_viewport().get_camera_2d().zoom.x

## Small arrows down the slope, colored like the runs. From above the land looks flat, so
## these show which way it falls and where the valleys are.
func _draw_falls(c: Node2D) -> void:
	const GAP := 42
	var cam := get_viewport().get_camera_2d() as MapCamera
	var view := cam.view_rect().grow(GAP)
	var low := maxi(0, floori((view.position.y - Terrain.ABOVE_TOP) / GAP))
	var high := mini(Terrain.DEPTH / GAP, ceili((view.end.y - Terrain.ABOVE_TOP + 260.0) / GAP))
	var k := maxf(1.3, 1.2 / zoom)
	for col in range(floori(view.position.x / GAP), ceili(view.end.x / GAP) + 1):
		for row in range(low, high):
			var w := Vector2(col + (0.5 if row % 2 else 0.0), row + 0.5) * GAP
			var fall := -Vector2(Terrain.height_at(w + Vector2(8, 0)) - Terrain.height_at(w - Vector2(8, 0)),
				Terrain.height_at(w + Vector2(0, 8)) - Terrain.height_at(w - Vector2(0, 8))) / 16.0
			if fall.length() < 0.1 or not resort.owns(w):
				continue
			var way := fall.normalized()
			var tip := Terrain.to_picture(w) + way * 4.0 * k
			var wing := way.orthogonal() * 4.0 * k
			var back := tip - way * 6.0 * k
			var col_: Color = Sprites.RATING[Land.rating(Balance.SLOPE_SCALE * fall.length())]
			for pass_ in 2:
				c.draw_polyline(PackedVector2Array([back + wing, tip, back - wing]), Color.WHITE if pass_ == 0 else col_, (4.0 if pass_ == 0 else 2.0) * k)

func _dot(c: Node2D, q: Vector2, col: Color, size: float) -> void:
	c.draw_circle(q, 5.0 * size / minf(zoom, 1.0), Sprites.INK)
	c.draw_circle(q, 3.5 * size / minf(zoom, 1.0), col)

func _note(c: Node2D, q: Vector2, text: String) -> void:
	var font := ThemeDB.fallback_font if not Look.font else Look.font
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	c.draw_set_transform(q, 0.0, Vector2.ONE / zoom)
	c.draw_rect(Rect2(-wide / 2 - 8, 14, wide + 16, 28), Sprites.INK)
	c.draw_rect(Rect2(-wide / 2 - 6, 16, wide + 12, 24), Color.WHITE)
	c.draw_string(font, Vector2(-wide / 2, 35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Sprites.INK)
	c.draw_set_transform(Vector2.ZERO)

## The picture point for a spot, or for the closest ground in sight in line with it.
func nearest_seen(w: Vector2) -> Vector2:
	for step in 60:
		for way: float in [1.0, -1.0]:
			var near := Vector2(w.x, w.y + step * 5.0 * way)
			if near.y >= 0.0 and near.y < Terrain.DEPTH and not Terrain.is_hidden(near):
				return Terrain.to_picture(near)
	return Terrain.to_picture(w)

func _draw_draft(c: Node2D) -> void:
	var col := Color("ffd23f") if draft.get("ok", true) else Color("ff5a4f")
	var w := maxf(2.0, 2.0 / zoom)
	if draft.has("item"):
		var item: Dictionary = draft.item
		if Resort.is_park(item):
			_draw_new_park(c, item, col, w)
		elif item.type == "run":
			_trace(c, draft.trace, "pic", Color.WHITE, 9.0)
			for i in range(1, draft.trace.pic.size()):
				var mark: String = draft.marks[i]
				if not draft.trace.hid[i]:
					c.draw_line(draft.trace.pic[i - 1], draft.trace.pic[i], Look.BAD if mark == "up" else Sprites.RATING[mark], w * 1.8)
				elif i % 4 < 2:
					# Behind a ridge: dashes, so it doesn't look like it lies on this side.
					c.draw_line(draft.trace.pic[i - 1], draft.trace.pic[i], Color(1, 1, 1, 0.8), w)
			if draft.has("end"):
				_dot(c, nearest_seen(draft.end), Color("ffd23f"), 1.5)
		elif item.type != "lift":
			_draw_thing(c, item.type, item, item.at)
			for t: Vector2i in item.tiles:
				var q := Terrain.to_picture((Vector2(t) + Vector2(0.5, 0.5)) * 8.0)
				c.draw_rect(Rect2(q - Vector2(3, 1.5), Vector2(6, 3)), Color(col, 0.55))
	if draft.has("pen"):
		# The newest bit of a drawn run, before it has been read.
		var last := Vector2.INF
		for p: Vector2 in draft.pen:
			var q := Terrain.to_picture(p)
			if last != Vector2.INF:
				c.draw_line(last, q, Color.WHITE, w * 1.8)
			last = q
	var pts: Array = draft.get("pts", [])
	if pts.size() == 2 and not (draft.has("item") and draft.item.type == "run"):
		var last := Vector2.INF
		for i in 25:
			var q := Terrain.to_picture(pts[0].lerp(pts[1], i / 24.0))
			var out_of_sight := Terrain.is_hidden(pts[0].lerp(pts[1], i / 24.0), CABLE)
			if last != Vector2.INF and not (out_of_sight and i % 2):
				c.draw_line(last, q, Sprites.INK, w * 2.0)
				c.draw_line(last, q, Color.WHITE if out_of_sight else col, w)
			last = q
	for p: Vector2 in pts:
		var lost := Terrain.is_hidden(p, CABLE)
		_dot(c, Terrain.to_picture(p), Color.WHITE if lost else col, 1.0)
		if lost:
			_note(c, Terrain.to_picture(p), "Start, behind the ridge" if not Terrain.from_behind else "Start, on the other side")

## Where a park would go, and whether each end meets a trail.
func _draw_new_park(c: Node2D, item: Dictionary, col: Color, w: float) -> void:
	var p := path_of(item)
	for i in range(1, p.pic.size()):
		c.draw_line((p.left[i - 1] + p.left[i]) / 2.0, (p.right[i - 1] + p.right[i]) / 2.0, Color(col, 0.3), p.pic[i].distance_to(p.pic[i - 1]) + 1.0)
	for side: String in ["left", "right"]:
		c.draw_polyline(p[side], Sprites.INK, w * 2.0)
		c.draw_polyline(p[side], col, w)
	for i: int in [0, p.pic.size() - 1]:
		c.draw_line(p.left[i], p.right[i], Sprites.INK, w * 2.0)
		c.draw_line(p.left[i], p.right[i], col, w)
	for lane in [-1, 0, 1]:
		for row in Balance.PARK_ROWS:
			c.draw_circle(Terrain.to_picture(in_park(item, (row + 0.5) / Balance.PARK_ROWS, lane * 0.62)), 1.6, col)
	if draft.has("joins"):
		for end: Array in [["top", p.pic[0]], ["bottom", p.pic[-1]]]:
			_dot(c, end[1], Look.GOLD if draft.joins[end[0]] else Color.WHITE, 1.0)

# ---------------------------------------------------------------- tapping

## The run, lift, building or project nearest a spot in the picture.
func pick(at: Vector2) -> Dictionary:
	var best := maxf(9.0, 14.0 / zoom)
	var out := {}
	for b in resort.all_of("building"):
		if _out_of_sight("building", b.at):
			continue
		var q := Terrain.to_picture(b.at) - Vector2(0, 8 if b.kind == "chalet" else 0)
		var up: float = 14.0 + b.level * {"chalet": 9.0, "hut": 3.0, "parking": 0.0}[b.kind]
		if absf(at.x - q.x) < {"chalet": 22.0, "hut": 11.0 + b.level * 3.0, "parking": 36.0}[b.kind] and at.y < q.y + 14.0 and at.y > q.y - up:
			return b
	for m in resort.all_of("snowmaker"):
		if _out_of_sight("snowmaker", m.at):
			continue
		if at.distance_to(Terrain.to_picture(m.at) - Vector2(0, 6)) < maxf(8.0, 10.0 / zoom):
			return m
	for l in resort.all_of("lift"):
		for i in 41:
			var w: Vector2 = l.bottom.lerp(l.top, i / 40.0)
			var d := Terrain.to_picture(w, 6.0).distance_to(at) - 2.0
			if d < best and not Terrain.is_hidden(w, 6.0):
				best = d
				out = l
	for run in resort.all_of("run"):
		var p := path_of(run)
		for i in range(0, p.pic.size(), 2):
			var d: float = p.pic[i].distance_to(at) - (8.0 if Resort.is_park(run) else 0.0)
			if d < best and not p.hid[i]:
				best = d
				out = run
	return out
