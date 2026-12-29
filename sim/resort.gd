class_name Resort
extends RefCounted
## The whole game with no drawing in it: land, building, days, money and saving.
## `terrain` is anything with height_at(Vector2), has_trees(Vector2i) and boulders(Vector2i).

signal changed                       ## something was built, sold, opened or closed
signal cleared_tiles(tiles: Array)   ## trees and boulders to take off the map
signal day_ended(report: Dictionary)
signal season_ended(report: Dictionary)
signal went_broke
signal news(text: String)

const SAVE_VERSION := 10
const HISTORY_DAYS := 400
const MONTHS := [["Jun", 30], ["Jul", 31], ["Aug", 31], ["Sep", 30], ["Oct", 31], ["Nov", 30], ["Dec", 31],
	["Jan", 31], ["Feb", 28], ["Mar", 31], ["Apr", 30], ["May", 31]]
const LIFT_HALF_WIDTH := 4.0         ## px kept clear along the cable
const PACK_STEP := 50.0              ## px of height between the entries of pack
const FIRST := ["Juniper", "Lantern", "Marmot", "Pinecone", "Thunder", "Snowshoe", "Cinder", "Magpie", "Willow",
	"Badger", "Ember", "Moonlight", "Larkspur", "Timber", "Kettle", "Sawtooth"]
const SECOND := {"green": ["Way", "Meadow", "Stroll", "Trail", "Glide"], "blue": ["Cruiser", "Run", "Alley", "Bowl", "Glade"],
	"black": ["Chute", "Drop", "Face", "Gulch", "Plunge"],
	"park": ["Park", "Yard", "Playground", "Garden", "Line"]}

var terrain: Object
var weather := Weather.new()
var cash := Balance.START_CASH
var day := 0
var ticket := Balance.DEFAULT_TICKET
var plots := {}                      ## Vector2i -> price paid
var cleared := {}                    ## Vector2i -> true
var runs: Array[Dictionary] = []
var lifts: Array[Dictionary] = []
var buildings: Array[Dictionary] = []
var snowmakers: Array[Dictionary] = []
var shops: Array[Dictionary] = []    ## the village. lot is the place each one stands
var shop_prices := _fair_prices()    ## kind -> price
var village_from := 0                ## the first day skiers mind a village without shops
var huts_from := 0                   ## the first day skiers mind having nowhere to warm up
var projects: Array[Dictionary] = []
var next_id := 1
var buzz := Balance.UNKNOWN          ## reputation, which follows fame_target()
var menu := {"food": Balance.MENU.food.fair, "drink": Balance.MENU.drink.fair}   ## one price list for every chalet
var tokens := Balance.START_TOKENS
var goals_done := {}                 ## goal id -> the day it was reached
var pack := _bare_pack()             ## natural snow on untouched ground at each height, for runs cut during winter
var market := Balance.MARKET         ## people who would come on an ordinary day
var broke_days := 0
var winter_on := false               ## the ski season is under way
var idle_days := 0                   ## closed days in a row
var over := false
var staff: Staff
var complaints := Complaints.new(self)
var thawed := -Balance.YEAR          ## the last day warm air or rain spoiled most runs, until fresh snow covers it. Not saved
var avalanches: Avalanches
var winter_goals: WinterGoals
var lift_care: LiftCare
var passes: SeasonPasses
var bank: Bank
var ahead := {"income": {}, "costs": {}}   ## coins in and out since winter ended, which belong to the next one
var mountain := 0                    ## which land it is on, see Terrain.use. 0 is the first mountain
var country := ""                    ## a name from Countries, or empty until the player has picked
var notice := ""                     ## something to tell the player after loading an older save
var today := {}                      ## how the current ski day is going to go
var season := {}
var last_season := {}
var last_day := {}
var seasons: Array[Dictionary] = []
var history: Array[Dictionary] = []  ## one short line per ski day, for the charts
var net: Network
var events := {}                     ## event name -> Contest, from the bottom of the ladder up
var _by_id := {}
var _surveys := {}
var _heights := {}                   ## run id -> height of each section
var _cover := {}                     ## snowmaker id -> covered_by, until runs change
var _cover_for := []
var _by_runs := {}                   ## building id -> whether a run is close, until runs change
var _by_runs_for := []

func _init(terrain_: Object, seed_value := 0) -> void:
	terrain = terrain_
	net = Network.new(self)
	weather.start(seed_value if seed_value else randi(), day)
	for k: String in Balance.EVENTS:
		events[k] = Contest.new(self, k, seed_value if seed_value else randi())
	staff = Staff.new(self, seed_value if seed_value else randi())
	winter_goals = WinterGoals.new(self, seed_value if seed_value else randi())
	avalanches = Avalanches.new(self, seed_value if seed_value else randi())
	lift_care = LiftCare.new(self, seed_value if seed_value else randi())
	passes = SeasonPasses.new(self)
	bank = Bank.new(self)
	season = _blank_season()
	refresh()

# ---------------------------------------------------------------- calendar

func day_of_year() -> int:
	return day % Balance.YEAR

func year() -> int:
	return day / Balance.YEAR + 1

## From the end of a winter until June 1.
func is_winter_over() -> bool:
	return last_season.get("year", 0) == year()

func in_season() -> bool:
	return winter_on

## After Apr 15 you can call it a season whenever you like.
func can_end_season() -> bool:
	return winter_on and day_of_year() > Balance.SEASON_END

func end_season() -> void:
	if can_end_season():
		_end_season()
		refresh()

## The event being held here today, or null.
func event_on() -> Contest:
	for key: String in events:
		if events[key].is_on():
			return events[key]
	return null

func weekday() -> int:
	return day % 7   ## 0 is Monday

## The day numbers are the same everywhere, so every rule counts from the start of summer. Only the dates differ:
## summer starts on Jun 1 in the north and on Dec 1 in the south.
func date_text(d := day) -> String:
	return date_in(d % Balance.YEAR, Countries.is_southern(country))

static func date_in(t: int, southern: bool) -> String:
	for m: Array in _months(southern):
		if t < m[1]:
			return "%s %d" % [m[0], t + 1]
		t -= m[1]
	return ""

static func _months(southern: bool) -> Array:
	return MONTHS.slice(6) + MONTHS.slice(0, 6) if southern else MONTHS

## Moves in to a country. Dates already written down in the reports change to its calendar.
func settle(where: String) -> void:
	var was := Countries.is_southern(country)
	country = where
	if Countries.is_southern(country) != was:
		_rewrite_dates(was)
	refresh()

func _rewrite_dates(was_southern: bool) -> void:
	var new_text := {}
	for t in Balance.YEAR:
		new_text[date_in(t, was_southern)] = date_in(t, not was_southern)
	var reports: Array[Dictionary] = [season, last_season]
	reports.append_array(seasons)
	var done: Array[Dictionary] = []
	for s in reports:
		# Last season can be the same report as the newest of the past ones, and must change only once.
		if done.any(func(x: Dictionary) -> bool: return is_same(x, s)):
			continue
		done.append(s)
		for k: String in ["first_day", "final_day", "best_date"]:
			if s.get(k, "") != "":
				s[k] = new_text[s[k]]

func days_to_opening() -> int:
	return posmod(Balance.SEASON_START - day_of_year(), Balance.YEAR)

# ---------------------------------------------------------------- land

func can_buy(plot: Vector2i) -> String:
	if not Land.exists(plot):
		return "That is past the edge of the mountain."
	if plots.has(plot):
		return "You already own this."
	if plots.is_empty():
		return "" if plot.y == Land.BANDS - 1 else "Your first plot has to touch the valley road."
	for n in Land.neighbours(plot):
		if plots.has(n):
			return ""
	return "Only land next to yours is for sale."

func survey(plot: Vector2i) -> Dictionary:
	if not _surveys.has(plot):
		_surveys[plot] = Land.survey(terrain, plot)
	return _surveys[plot]

func land_price(plot: Vector2i) -> int:
	var s := survey(plot)
	return int(roundf(s.ground * s.height * land_demand() / 1000.0) * 1000)

## How much more owners ask because of how big and profitable the resort is. 1 for a newcomer.
func land_demand() -> float:
	var best := 0
	for s: Dictionary in seasons.slice(-Balance.LAND_WINTERS):
		best = maxi(best, s.get("profit", 0))
	return 1.0 + Balance.LAND_PER_PLOT * plots.size() + Balance.LAND_PROFIT * best / float(Balance.LAND_BASE)

func buy_plot(plot: Vector2i) -> String:
	var why := can_buy(plot)
	if why:
		return why
	var price := land_price(plot)
	if price > cash:
		return "You are %s coins short." % coins(price - cash)
	cash -= price
	season.land += price
	plots[plot] = price
	changed.emit()
	return ""

func can_sell(plot: Vector2i) -> String:
	if not plots.has(plot):
		return "You don't own this."
	var r := Land.rect(plot)
	for item: Dictionary in runs + lifts + buildings + snowmakers:
		for t: Vector2i in item.tiles:
			if r.has_point(t):
				return "Remove %s first." % item.name
	for p in projects:
		for t: Vector2i in p.item.tiles:
			if r.has_point(t):
				return "Work is under way here."
	return ""

func sell_price(plot: Vector2i) -> int:
	return int(plots.get(plot, 0) * Balance.SELL_BACK)

func sell_plot(plot: Vector2i) -> String:
	var why := can_sell(plot)
	if why:
		return why
	cash += sell_price(plot)
	season.land -= sell_price(plot)
	plots.erase(plot)
	changed.emit()
	return ""

func owns(p: Vector2) -> bool:
	return plots.has(Land.at_world(p))

# ---------------------------------------------------------------- planning (nothing is spent yet)

## quick skips working out what has to close, for use while the mouse moves.
## drawn: the line as the player drew it, in world px, either way up.
func plan_run(drawn: PackedVector2Array, quick := false) -> Dictionary:
	if RunShape.length(drawn) < 40.0:
		return _no("That is too short for a run.")
	var pts := drawn.duplicate()
	pts[0] = snap_run_end(pts[0])
	pts[-1] = snap_run_end(pts[-1])
	if terrain.height_at(pts[0]) < terrain.height_at(pts[-1]):
		pts.reverse()
	var path := RunShape.smooth(pts)
	var shape := RunShape.read(terrain, path)
	var tiles := _tiles_along(path, Balance.RUN_HALF_WIDTH)
	var item := {"type": "run", "path": path, "tiles": tiles, "rating": Land.rating(shape.steepest), "steepest": shape.steepest, "rocky": shape.rocky, "needs": shape.needs,
		"length_ft": int(RunShape.length(path) * Balance.FT_PER_PX),
		"drop_ft": int(shape.drop * Balance.SLOPE_SCALE * Balance.FT_PER_PX), "depth": 0.0, "mean": 0.0, "sections": _sections(path, 0.0), "surface": 0.6, "enabled": true, "care": "normal"}
	item.name = _run_name(item.rating)
	var lines := _clearing_lines(tiles)
	lines.append(["Shape the run", tiles.size() * Balance.GRADE_COST])
	var plan := _plan(item, lines, 2 + ceili(tiles.size() / 18.0), path, quick)
	plan.marks = shape.marks
	plan.joins = _run_joins(path)
	var why := ""
	if shape.climb > RunShape.MAX_CLIMB:
		why = "Too much uphill: %d ft in all, and skiers can only coast up %d. Redraw the red parts so they go downhill." % [_feet_up(shape.climb), _feet_up(RunShape.MAX_CLIMB)]
	plan.uphill = _feet_up(shape.climb) if shape.marks.has("up") else 0
	plan.uphill_limit = _feet_up(RunShape.MAX_CLIMB)
	for i in path.size():
		if not owns(path[i]):
			why = "Runs have to stay on your land."
			plan.marks[i] = "up"
	for t in tiles:
		if not why and _building_at(t):
			why = "%s is in the way." % _building_at(t).name
	if not why and _park_on(path, Balance.RUN_HALF_WIDTH):
		why = "%s is in the way. Join it at its top or bottom." % _park_on(path, Balance.RUN_HALF_WIDTH).name
	if why:
		plan.ok = false
		plan.why = why
	return plan

static func _feet_up(px: float) -> int:
	return int(px * Balance.SLOPE_SCALE * Balance.FT_PER_PX)

static func _sections(path: PackedVector2Array, depth: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(ceili(path.size() / float(Balance.SECTION)))
	out.fill(depth)
	return out

## What a run's two ends connect to. Empty when that end is loose.
func _run_joins(path: PackedVector2Array, own := {}) -> Dictionary:
	var out := {"top": "", "bottom": ""}
	for run: Dictionary in all_of("run"):
		if run == own:
			continue
		if Network.near(run.path, path[0]) >= 0:
			out.top = run.name
		if Network.near(run.path, path[-1]) >= 0:
			out.bottom = run.name
	for l: Dictionary in all_of("lift"):
		if Network.near(path, l.top) >= 0:
			out.top = l.name
		if Network.near(path, l.bottom) >= 0:
			out.bottom = l.name
	return out

func plan_lift(kind: String, a: Vector2, b: Vector2, quick := false) -> Dictionary:
	var spec: Dictionary = Balance.LIFTS[kind]
	if terrain.height_at(a) > terrain.height_at(b):
		var t := a
		a = b
		b = t
	var line := PackedVector2Array()
	var n := maxi(1, ceili(a.distance_to(b) / 4.0))
	for i in n + 1:
		line.append(a.lerp(b, i / float(n)))
	for p in line:
		if not owns(p):
			return _no("Lifts have to stay on your land.")
	var ft := int(a.distance_to(b) * Balance.FT_PER_PX)
	if ft < spec.min_ft:
		return _no("Too short. A %s needs at least %s ft." % [spec.name.to_lower(), coins(spec.min_ft)])
	if ft > spec.max_ft:
		return _no("Too long. A %s reaches %s ft at most." % [spec.name.to_lower(), coins(spec.max_ft)])
	var drop: float = (terrain.height_at(b) - terrain.height_at(a)) * Balance.SLOPE_SCALE * Balance.FT_PER_PX
	if drop < 40.0:
		return _no("The top has to be higher than the bottom.")
	for i in range(11, line.size()):
		if Balance.SLOPE_SCALE * (terrain.height_at(line[i]) - terrain.height_at(line[i - 11])) / 44.0 > spec.max_slope:
			return _no("Too steep for a rope tow. Look for gentler ground.")
	# Room at the bottom for the lift line.
	var tiles := _tiles_along(line, LIFT_HALF_WIDTH)
	for t in tiles:
		if _building_at(t):
			return _no("%s is in the way." % _building_at(t).name)
	for t in _line_room(a):
		if _building_at(t):
			return _no(_too_close(_building_at(t)))
		if not tiles.has(t) and plots.has(Land.at_tile(t)):
			tiles.append(t)
	if _park_on(PackedVector2Array([a, b]), 0.0):
		return _no("%s is in the way." % _park_on(PackedVector2Array([a, b]), 0.0).name)
	var item := {"type": "lift", "kind": kind, "bottom": a, "top": b, "tiles": tiles, "length_ft": ft, "drop_ft": int(drop),
		"enabled": true, "speed": "normal", "name": "%s %d" % [spec.name, 1 + _count_lifts(kind)]}
	var lines := _clearing_lines(tiles)
	lines.append([spec.name, spec.base])
	lines.append(["%s ft of line" % coins(ft), ft * spec.per_ft])
	return _plan(item, lines, spec.days, line, quick)

## Where skiers wait at the bottom of a lift.
static func _line_room(bottom: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(0, 3):
		for x in range(-3, 4):
			out.append(Land.tile_of(bottom) + Vector2i(x, y))
	return out

static func _too_close(b: Dictionary) -> String:
	return "%s is too close. Skiers need room to line up at the bottom of a lift." % b.name

## The ground a building tool needs when its first or only click is at a spot. A lift is meant to start at
## the bottom. When its other end is set already, the lower of the two is the bottom.
func _needs_free(tool: String, at: Vector2, other := Vector2.INF) -> Array[Vector2i]:
	if Balance.BUILDINGS.has(tool):
		return _footprint(tool, at)
	var out := _tiles_along(PackedVector2Array([at]), Balance.RUN_HALF_WIDTH if tool == "run" else LIFT_HALF_WIDTH)
	if Balance.LIFTS.has(tool) and (other == Vector2.INF or terrain.height_at(at) <= terrain.height_at(other)):
		out.append_array(_line_room(at))
	return out

## Why a run or lift can't start at a spot because of a building, or "".
func start_blocked(tool: String, at: Vector2) -> String:
	for t in _needs_free(tool, at):
		var b := _building_at(t)
		if b and Balance.LIFTS.has(tool) and not _tiles_along(PackedVector2Array([at]), LIFT_HALF_WIDTH).has(t):
			return _too_close(b)
		if b:
			return "%s is in the way." % b.name
	return ""

## The edges of the ground around buildings where a tool can't be used, as pairs of points in world px.
func no_go_edges(tool: String, other := Vector2.INF) -> PackedVector2Array:
	const CELL := Balance.TILE / 2.0
	var out := PackedVector2Array()
	if not (tool == "run" or Balance.LIFTS.has(tool) or Balance.BUILDINGS.has(tool)):
		return out
	var built := {}
	var near := {}
	var reach: Vector2i = Balance.BUILDINGS[tool].size if Balance.BUILDINGS.has(tool) else Vector2i(4, 4)
	for b: Dictionary in all_of("building"):
		for t: Vector2i in b.tiles:
			built[t] = true
		var r := Rect2i(b.tiles[0], Vector2i.ONE).expand(b.tiles[-1] + Vector2i.ONE).grow_individual(reach.x, reach.y, reach.x, reach.y)
		for y in range(r.position.y * 2, r.end.y * 2):
			for x in range(r.position.x * 2, r.end.x * 2):
				near[Vector2i(x, y)] = true
	var shut := {}
	for c: Vector2i in near:
		if _needs_free(tool, (Vector2(c) + Vector2(0.5, 0.5)) * CELL, other).any(func(t: Vector2i) -> bool: return built.has(t)):
			shut[c] = true
	for c: Vector2i in shut:
		var corners := [c, c + Vector2i(1, 0), c + Vector2i(1, 1), c + Vector2i(0, 1)]
		for k in 4:
			if not shut.has(c + [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT][k]):
				out.append(Vector2(corners[k]) * CELL)
				out.append(Vector2(corners[(k + 1) % 4]) * CELL)
	return out

static func _corner(kind: String, at: Vector2) -> Vector2i:
	return Land.tile_of(at) - Balance.BUILDINGS[kind].size / 2

static func _footprint(kind: String, at: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in Balance.BUILDINGS[kind].size.y:
		for x: int in Balance.BUILDINGS[kind].size.x:
			out.append(_corner(kind, at) + Vector2i(x, y))
	return out

func plan_building(kind: String, at: Vector2) -> Dictionary:
	var spec: Dictionary = Balance.BUILDINGS[kind]
	var size: Vector2i = spec.size
	var corner := _corner(kind, at)
	var tiles := _footprint(kind, at)
	var pts := PackedVector2Array()
	var steep := 0.0
	for t in tiles:
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * Balance.TILE
		pts.append(p)
		steep = maxf(steep, Land.slope(terrain, p))
		if not owns(p):
			return _no("That has to go on your land.")
		if _taken(t):
			return _no("%s is in the way." % _taken(t).name)
	if steep > spec.get("steepest", Balance.BUILD_STEEPEST):
		return _no("Too steep to build on. Find flatter ground.")
	var item := {"type": "building", "kind": kind, "tiles": tiles, "corner": corner, "level": 0,
		"at": (Vector2(corner) + Vector2(size) * 0.5) * Balance.TILE, "name": spec.name}
	if kind == "hut" and cold_spot(item.at):
		return _no(cold_spot(item.at))
	if kind == "parking":
		item.fee = 0
	var lines := _clearing_lines(tiles)
	lines.append([spec.name, spec.cost])
	return _plan(item, lines, spec.days, pts)

## Sets a snowmaker beside the run nearest to `at`.
func plan_snowmaker(at: Vector2, beside := {}) -> Dictionary:
	var run: Dictionary = beside if beside else run_beside(at)
	if run.is_empty():
		return _no("Put it beside a run." if all_of("run") else "Build a run first, then put it alongside.")
	var path: PackedVector2Array = run.path
	var i := 0
	for k in path.size():
		if path[k].distance_to(at) < path[i].distance_to(at):
			i = k
	var out := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).orthogonal().normalized()
	if out.dot(at - path[i]) < 0.0:
		out = -out
	at = path[i] + out * (half_width(run) + 5.0)
	var t := Land.tile_of(at)
	if not owns(at):
		return _no("That has to go on your land.")
	if _building_at(t, true):
		return _no("%s is in the way." % _building_at(t, true).name)
	var spec: Dictionary = Balance.SNOWMAKER
	var tiles: Array[Vector2i] = [t]
	var item := {"type": "snowmaker", "kind": "snowmaker", "at": at, "tiles": tiles, "target": "deep", "made": 0.0, "cost": 0, "why": "",
		"name": "%s %d" % [spec.name, 1 + all_of("snowmaker").size()]}
	var lines := _clearing_lines(tiles)
	lines.append([spec.name, spec.cost])
	var plan := _plan(item, lines, spec.days, PackedVector2Array([at]), true)
	plan.runs = covered_by(at).map(func(c: Array) -> String: return c[0].name)
	return plan

## The run nearest to a spot, if it is close enough for a snowmaker.
func run_beside(at: Vector2) -> Dictionary:
	var best := Balance.SNOWMAKER_REACH
	var out := {}
	for r: Dictionary in all_of("run"):
		for p: Vector2 in r.path:
			if p.distance_to(at) < best:
				best = p.distance_to(at)
				out = r
	return out

## The parts of runs inside a snowmaker's circle: [run, section numbers] for each run.
func covered_by(at: Vector2) -> Array:
	var out := []
	for r: Dictionary in all_of("run"):
		var parts := []
		for k in r.sections.size():
			var mid: Vector2 = r.path[mini(k * Balance.SECTION + Balance.SECTION / 2, r.path.size() - 1)]
			if mid.distance_to(at) <= Balance.SNOWMAKER.radius:
				parts.append(k)
		if parts:
			out.append([r, parts])
	return out

## The same for a snowmaker you own, remembered so a hundred of them stay quick.
func cover_of(m: Dictionary) -> Array:
	var ids := all_of("run").map(func(r: Dictionary) -> int: return r.id)
	if ids != _cover_for:
		_cover = {}
		_cover_for = ids
	if not _cover.has(m.id):
		_cover[m.id] = covered_by(m.at)
	return _cover[m.id]

## How much of a run has a snowmaker, 0 to 1.
func share_covered(run: Dictionary) -> float:
	return _covered_parts(run).size() / float(run.sections.size())

func _covered_parts(run: Dictionary) -> Dictionary:
	var seen := {}
	for m: Dictionary in all_of("snowmaker"):
		for c: Array in covered_by(m.at):
			if c[0].id == run.id:
				for k: int in c[1]:
					seen[k] = true
	return seen

## Wet bulb temperature at a spot on a night. Higher ground is colder.
func wet_bulb_at(at: Vector2, d: Dictionary) -> float:
	return Weather.wet_bulb(Weather.night_low(d) - lapse(at), d.humid)

func lapse(at: Vector2) -> float:
	return _colder(terrain.height_at(at))

static func _colder(height: float) -> float:
	return height / 450.0 * 6.0

## How many times the snow at the bottom falls at a height.
static func snow_share(height: float) -> float:
	var pts: Array = Balance.SNOW_BY_HEIGHT
	for i in range(1, pts.size()):
		if height < pts[i][0]:
			return lerpf(pts[i - 1][1], pts[i][1], maxf(0.0, inverse_lerp(pts[i - 1][0], pts[i][0], height)))
	return pts[-1][1]

## Inches of snow and rain at a height, from the weather at the bottom. Rain down there can be snow up here.
static func falls_at(height: float, w: Dictionary) -> Dictionary:
	var wet: float = w.snow + w.rain * 10.0
	var share: float = w.snow / wet if wet > 0.0 else 0.0
	share = maxf(share, clampf((36.0 - w.temp + _colder(height)) / 5.0, 0.0, 1.0))
	return {"snow": wet * share * snow_share(height), "rain": wet * (1.0 - share) * 0.1}

## The highest point skiers can get to.
func top_height() -> float:
	return lifts.reduce(func(h: float, l: Dictionary) -> float: return maxf(h, terrain.height_at(l.top)), 0.0)

func _heights_of(run: Dictionary) -> PackedFloat32Array:
	if not _heights.has(run.id):
		var out := PackedFloat32Array()
		for k in run.sections.size():
			out.append(terrain.height_at(run.path[mini(k * Balance.SECTION + Balance.SECTION / 2, run.path.size() - 1)]))
		_heights[run.id] = out
	return _heights[run.id]

## Average snow on the lowest, middle and highest thirds of the ground your runs cover.
func snow_by_height() -> Array:
	var low := INF
	var high := -INF
	for r in runs:
		for h in _heights_of(r):
			low = minf(low, h)
			high = maxf(high, h)
	var sums := [0.0, 0.0, 0.0]
	var counts := [0, 0, 0]
	for r in runs:
		var at := _heights_of(r)
		for k in at.size():
			var third := clampi(int((at[k] - low) / maxf(1.0, high - low) * 3.0), 0, 2)
			sums[third] += r.sections[k]
			counts[third] += 1
	return range(3).map(func(i: int) -> float: return sums[i] / maxi(1, counts[i]))

## How hard a snowmaker can run, 0 to 1.
static func snow_output(wet_bulb: float) -> float:
	var s: Dictionary = Balance.SNOWMAKER
	if wet_bulb > s.warmest:
		return 0.0
	return lerpf(s.least, 1.0, clampf((s.warmest - wet_bulb) / (s.warmest - s.best), 0.0, 1.0))

## Inches one snowmaker adds in a night when it is spread over this many sections of run.
static func inches_made(sections: int, wet_bulb: float) -> float:
	var length := sections * Balance.SECTION * RunShape.STEP * Balance.FT_PER_PX
	return Balance.SNOWMAKER.feet * snow_output(wet_bulb) / (length * Balance.RUN_HALF_WIDTH * 2.0 * Balance.FT_PER_PX) * 12.0

func _plan(item: Dictionary, lines: Array, days: int, zone: PackedVector2Array, quick := false) -> Dictionary:
	var cost := 0
	for l: Array in lines:
		cost += l[1]
	var project := {"item": item, "cost": cost, "days": days, "days_left": days, "zone": zone, "started": false}
	var plan := {"ok": cost <= cash, "why": "", "cost": cost, "lines": lines, "days": days, "item": item,
		"project": project, "closes": [] if quick else net.closed_by(project)}
	if cost > cash:
		plan.why = "You are %s coins short." % coins(cost - cash)
	return plan

func _no(why: String) -> Dictionary:
	return {"ok": false, "why": why}

## Pulls a click onto a nearby lift station or run, so things join up.
func snap_run_end(p: Vector2) -> Vector2:
	var best := Balance.JOIN
	var out := p
	for l in all_of("lift"):
		for e: Vector2 in [l.bottom, l.top]:
			if e.distance_to(p) < best:
				best = e.distance_to(p)
				out = e
	if out != p:
		return out
	best = 14.0
	for r in all_of("run"):
		for q: Vector2 in ([r.path[0], r.path[-1]] if is_park(r) else r.path):
			if q.distance_to(p) < best:
				best = q.distance_to(p)
				out = q
	return out

## Finished things and things being built.
func all_of(type: String) -> Array:
	var out: Array = {"run": runs, "lift": lifts, "building": buildings, "snowmaker": snowmakers, "shop": shops, "feature": _park_features()}[type].duplicate()
	for p in projects:
		if p.item.type == type and not p.has("to"):
			out.append(p.item)
	return out

# ---------------------------------------------------------------- terrain parks
# A park is one of the runs, with kind "park", a level, and a list of features. Snow, links and
# lifts treat it like any other run. Its rating is "park", so it never counts as green, blue or black.

static func is_park(run: Dictionary) -> bool:
	return run.get("kind", "") == "park"

static func half_width(run: Dictionary) -> float:
	return Balance.PARK.half_width if is_park(run) else Balance.RUN_HALF_WIDTH

## Every finished park.
func parks() -> Array[Dictionary]:
	return runs.filter(is_park)

## How good a park's features are, 0 to 100. A mix counts for more than many of the same.
static func park_rating(park: Dictionary) -> float:
	var had := {}
	var points := 0.0
	for f: Dictionary in park.features:
		points += Balance.FEATURES[f.kind].thrill * pow(0.5, had.get(f.kind, 0))
		had[f.kind] = had.get(f.kind, 0) + 1
	return minf(100.0, points / Balance.FULL_THRILL * 100.0)

## All your parks that are open today, 0 to 100 together. The best one counts most.
func parks_rating() -> float:
	return _rate_parks(net.open_runs.filter(is_park))

## The same for every park that has been open in the past year, so it holds through summer. For goals.
func park_score() -> float:
	return _rate_parks(known_runs().filter(is_park))

func has_halfpipe() -> bool:
	return _park_features().any(func(f: Dictionary) -> bool: return f.kind in ["halfpipe", "superpipe"])

static func _rate_parks(some: Array) -> float:
	var each := some.map(park_rating)
	each.sort()
	each.reverse()
	var sum := 0.0
	for i in mini(each.size(), Balance.PARK_SHARES.size()):
		sum += each[i] * Balance.PARK_SHARES[i]
	return minf(100.0, sum)

func _park_features() -> Array:
	var out := []
	for p in parks():
		out.append_array(p.features)
	return out

## A park from its top down the steepest way.
func plan_park(top: Vector2, quick := false) -> Dictionary:
	var spec: Dictionary = Balance.PARK
	var way := Vector2.ZERO
	var most := -INF
	for k in 32:
		var d := Vector2.from_angle(k * TAU / 32.0)
		var drop: float = terrain.height_at(top) - terrain.height_at(top + d * spec.length) if (top + d * spec.length).y < Balance.TILE * Land.ROWS * Land.BANDS else -INF
		if drop > most:
			most = drop
			way = d
	var path := RunShape.even(PackedVector2Array([top, top + way * spec.length]), RunShape.STEP)
	var shape := RunShape.read(terrain, path)
	var tiles := _tiles_of_park(path)
	var level: Dictionary = Balance.PARK_LEVELS[0]
	var item := {"type": "run", "kind": "park", "level": 0, "features": [], "path": path, "tiles": tiles, "at": path[path.size() / 2], "rating": "park",
		"steepest": shape.steepest, "rocky": shape.rocky, "needs": shape.needs + spec.extra_snow, "length_ft": int(spec.length * Balance.FT_PER_PX),
		"drop_ft": int(shape.drop * Balance.SLOPE_SCALE * Balance.FT_PER_PX), "depth": 0.0, "mean": 0.0, "sections": _sections(path, 0.0), "surface": 0.6, "enabled": true, "care": "normal"}
	item.name = _run_name("park")
	var lines := _clearing_lines(tiles)
	lines.append(["Shape the ground", tiles.size() * Balance.GRADE_COST])
	lines.append([level.name, level.cost])
	var plan := _plan(item, lines, level.days, path, quick)
	plan.joins = _run_joins(path)
	var slope: float = most * Balance.SLOPE_SCALE / spec.length
	var why := ""
	if slope < spec.least_slope:
		why = "Too flat here. Riders need speed, so find a steeper slope."
	elif slope > spec.most_slope or shape.steepest > spec.most_slope * 1.3:
		why = "Too steep here for jumps and rails. Find a gentler slope."
	elif shape.climb > 4.0:
		why = "Too bumpy here. The ground has to go downhill all the way."
	for t in tiles:
		if not plots.has(Land.at_tile(t)):
			why = "The whole park has to be on your land."
	if not why:
		why = _in_the_way_of_park(path, tiles)
	if why:
		plan.ok = false
		plan.why = why
	return plan

static func _tiles_of_park(path: PackedVector2Array) -> Array[Vector2i]:
	var side := (path[-1] - path[0]).orthogonal().normalized()
	var seen := {}
	for p in path:
		for k in range(-2, 3):
			seen[Land.tile_of(p + side * Balance.PARK.half_width * k / 2.0)] = true
	var out: Array[Vector2i] = []
	out.assign(seen.keys())
	return out

## Trails may touch a park's top and bottom, but nothing goes through the middle.
func _in_the_way_of_park(path: PackedVector2Array, tiles: Array[Vector2i]) -> String:
	for t in tiles:
		if _building_at(t, true):
			return "%s is in the way." % _building_at(t, true).name
	for l: Dictionary in all_of("lift"):
		if _crosses(PackedVector2Array([l.bottom, l.top]), path, 0.0):
			return "%s is in the way." % l.name
	for r: Dictionary in all_of("run"):
		if _crosses(r.path, path, half_width(r)):
			return "%s is in the way. Only the top and bottom of a park can touch a trail." % r.name
	return ""

## True if a line goes over a park, leaving out its two ends where trails join.
static func _crosses(line: PackedVector2Array, park: PackedVector2Array, wide: float) -> bool:
	var down := (park[-1] - park[0]).normalized()
	for p in RunShape.even(line, RunShape.STEP):
		var along := (p - park[0]).dot(down)
		if along > Balance.JOIN and along < Balance.PARK.length - Balance.JOIN and absf((p - park[0]).dot(down.orthogonal())) < Balance.PARK.half_width + wide:
			return true
	return false

func _park_on(line: PackedVector2Array, wide: float) -> Dictionary:
	for p: Dictionary in all_of("run"):
		if is_park(p) and _crosses(line, p.path, wide):
			return p
	return {}

## Ramps, pipes and stairs are built out of snow, so they melt in summer. You still own them, and the crew
## builds them again as soon as the park has the snow it needs to open. Boxes and rails stand all year.
static func has_melted(park: Dictionary, kind: String) -> bool:
	return Balance.FEATURES[kind].get("snow", false) and park.depth < park.needs

## The places a feature takes up, counted across and then down. Empty when it would stick out of the bottom.
static func feature_spots(kind: String, spot: int) -> Array:
	var out := range(spot, spot + Balance.FEATURES[kind].rows * Balance.PARK_LANES, Balance.PARK_LANES)
	return out if spot >= 0 and out[-1] < Balance.PARK_LANES * Balance.PARK_ROWS else []

## A park's features, finished or not.
func features_in(park: Dictionary) -> Array:
	return all_of("feature").filter(func(f: Dictionary) -> bool: return f.park == park.id)

## What stands on one of a park's places. Empty when it is free.
func feature_on(park: Dictionary, spot: int) -> Dictionary:
	for f: Dictionary in features_in(park):
		if feature_spots(f.kind, f.spot).has(spot):
			return f
	return {}

## Why a feature can't go somewhere, or "". leaving is one that is about to move out of the way.
func can_place(park: Dictionary, kind: String, spot: int, leaving := {}) -> String:
	var spec: Dictionary = Balance.FEATURES[kind]
	if park.level < spec.level:
		return "Upgrade to a %s first." % Balance.PARK_LEVELS[spec.level].name.to_lower()
	var spots := feature_spots(kind, spot)
	if spots.is_empty():
		return "Too close to the bottom. A %s is %d places long." % [spec.name.to_lower(), spec.rows]
	for s: int in spots:
		var there := feature_on(park, s)
		if there and there != leaving:
			return "%s is in the way. This needs %d free place%s in a line downhill." % [there.name, spec.rows, "" if spec.rows == 1 else "s"]
	return ""

func plan_feature(park: Dictionary, kind: String, spot: int) -> Dictionary:
	var why := can_place(park, kind, spot)
	if why:
		return _no(why)
	var spec: Dictionary = Balance.FEATURES[kind]
	var tiles: Array[Vector2i] = []
	var item := {"type": "feature", "kind": kind, "park": park.id, "spot": spot, "tiles": tiles, "name": spec.name}
	return _plan(item, [[spec.name, spec.cost]], spec.days, PackedVector2Array(), true)

## Free, like moving shops.
func move_feature(f: Dictionary, spot: int) -> String:
	var why := can_place(find(f.park), f.kind, spot, f)
	if not why:
		f.spot = spot
		changed.emit()
	return why

# ---------------------------------------------------------------- the village

static func _fair_prices() -> Dictionary:
	var out := {}
	for k: String in Balance.SHOPS:
		out[k] = Balance.SHOPS[k].fair
	return out

## The shop on a lot, finished or not. Empty when the lot is free.
func shop_on(lot: int) -> Dictionary:
	for s: Dictionary in all_of("shop"):
		if s.lot == lot:
			return s
	return {}

func plan_shop(kind: String, lot: int) -> Dictionary:
	if lot < 0 or lot >= Balance.LOTS:
		return _no("Pick one of the empty lots.")
	if shop_on(lot):
		return _no("%s is already there." % shop_on(lot).name)
	var tiles: Array[Vector2i] = []
	var item := {"type": "shop", "kind": kind, "level": 0, "lot": lot, "tiles": tiles, "name": Balance.SHOPS[kind].name}
	var spec := Balance.shop(item)
	return _plan(item, [[spec.name, spec.cost]], spec.days, PackedVector2Array(), true)

## Moves a shop to another lot, swapping with whatever stands there. Free, so you can arrange the village as you like.
func move_shop(shop: Dictionary, lot: int) -> void:
	if lot < 0 or lot >= Balance.LOTS:
		return
	var other := shop_on(lot)
	if other:
		other.lot = shop.lot
	shop.lot = lot
	changed.emit()

func set_shop_price(kind: String, price: int) -> void:
	shop_prices[kind] = clampi(price, 1, 200)
	refresh()

## Shops that aren't shut for an upgrade.
func open_shops() -> Array[Dictionary]:
	return shops.filter(func(s: Dictionary) -> bool: return not net.shut.has(s.id))

## Skiers a day that the open shops of one kind can look after.
func shop_room(kind: String) -> int:
	return open_shops().reduce(func(n: int, s: Dictionary) -> int: return n + (Balance.shop(s).enough if s.kind == kind else 0), 0)

## Finished hotel rooms, counting hotels that are shut for an upgrade.
func hotel_rooms() -> int:
	return shops.reduce(func(n: int, s: Dictionary) -> int: return n + int(Balance.shop(s).get("rooms", 0)), 0)

## Rooms that can be slept in tonight.
func open_rooms() -> int:
	return open_shops().reduce(func(n: int, s: Dictionary) -> int: return n + int(Balance.shop(s).get("rooms", 0)), 0)

## How much skiers mind missing shops, 0 to 1.
func village_expected() -> float:
	if day < village_from:
		return 0.0
	return clampf(inverse_lerp(Balance.VILLAGE_EXPECTED[0], Balance.VILLAGE_EXPECTED[1], market), 0.0, 1.0)

# ---------------------------------------------------------------- keeping warm

## Skiable acres: the ground covered by every run you keep open.
func acres() -> float:
	var feet := 0.0
	for run in runs:
		if run.enabled:
			feet += run.length_ft
	return feet * Balance.RUN_HALF_WIDTH * 2.0 * Balance.FT_PER_PX / 43_560.0

func is_up_high(at: Vector2) -> bool:
	return terrain.height_at(at) * Balance.SLOPE_SCALE * Balance.FT_PER_PX >= Balance.HUT_HEIGHT

## Why a hut or chalet here wouldn't keep skiers warm. Empty when it would.
func cold_spot(at: Vector2) -> String:
	if not is_up_high(at):
		return "Too low to warm skiers up. That takes a spot at least %d ft above the valley floor." % Balance.HUT_HEIGHT
	if not _is_by_run(at, all_of("run")):
		return "Too far from your runs to warm skiers up. That takes a run within %d ft." % (Balance.HUT_REACH * Balance.FT_PER_PX)
	return ""

static func _is_by_run(at: Vector2, some: Array) -> bool:
	for r: Dictionary in some:
		for p: Vector2 in r.path:
			if p.distance_to(at) <= Balance.HUT_REACH:
				return true
	return false

## Acres a finished building keeps warm. Remembered, so big resorts stay quick.
func warms(b: Dictionary) -> int:
	var ids := runs.map(func(r: Dictionary) -> int: return r.id)
	if ids != _by_runs_for:
		_by_runs = {}
		_by_runs_for = ids
	if not _by_runs.has(b.id):
		_by_runs[b.id] = is_up_high(b.at) and _is_by_run(b.at, runs)
	return Balance.building(b).get("warms", 0) if _by_runs[b.id] else 0

## Acres looked after by every hut and mountain chalet that is open.
func warm_acres() -> int:
	return open_buildings().reduce(func(n: int, b: Dictionary) -> int: return n + warms(b), 0)

## How much skiers suffer from having nowhere to warm up, 0 to 1.
func nowhere_warm() -> float:
	if day < huts_from:
		return 0.0
	var size := acres()
	var minds := clampf(inverse_lerp(Balance.COLD_EXPECTED[0], Balance.COLD_EXPECTED[1], size), 0.0, 1.0)
	return minds * (1.0 - minf(1.0, warm_acres() / size)) if minds > 0.0 else 0.0

## The same in words.
func warm_text() -> String:
	var text := "Your warming huts and mountain chalets look after %s of your %s acres." % [coins(mini(warm_acres(), int(acres()))), coins(int(acres()))]
	if day < huts_from:
		text += " Skiers won't mind until the winter of year %d." % (huts_from / Balance.YEAR + 1)
	elif acres() < Balance.COLD_EXPECTED[0]:
		text += " Skiers don't mind at a hill under %d acres." % Balance.COLD_EXPECTED[0]
	return text

# ---------------------------------------------------------------- building

func build(plan: Dictionary) -> String:
	if not plan.ok:
		return plan.why
	if plan.cost > cash:
		return "You are %s coins short." % coins(plan.cost - cash)
	cash -= plan.cost
	season.building += plan.cost
	plan.item.id = next_id
	plan.project.id = next_id
	plan.item.paid = plan.cost
	next_id += 1
	projects.append(plan.project)
	refresh()
	return ""

## What the next step up would be and cost. Empty when there is nothing better to build.
func plan_upgrade(item: Dictionary) -> Dictionary:
	var out := {}
	if item.type == "lift" and Balance.LIFT_UPGRADES.has(item.kind):
		var kind: String = Balance.LIFT_UPGRADES[item.kind]
		var old: Dictionary = Balance.LIFTS[item.kind]
		var spec: Dictionary = Balance.LIFTS[kind]
		var cost: int = spec.base + spec.per_ft * item.length_ft - int((old.base + old.per_ft * item.length_ft) * Balance.TRADE_IN)
		out = {"to": kind, "spec": spec, "cost": cost, "days": spec.days, "ok": true, "why": ""}
		if item.length_ft < spec.min_ft and lift_care.can_rebuild(item):
			out = _plan_rebuild(item)
		elif item.length_ft < spec.min_ft:
			out.ok = false
			out.why = "Too short. A %s needs at least %d ft." % [spec.name.to_lower(), spec.min_ft]
	elif item.type == "lift" and lift_care.can_rebuild(item):
		out = _plan_rebuild(item)
	elif item.type == "shop" and item.level + 1 < Balance.SHOP_LEVELS.size():
		var spec := Balance.shop(item, item.level + 1)
		out = {"to": item.level + 1, "spec": spec, "cost": spec.cost, "days": spec.days, "ok": true, "why": ""}
	elif item.type == "building" and item.level < Balance.BUILDING_UPGRADES[item.kind].size():
		var spec := Balance.building(item, item.level + 1)
		out = {"to": item.level + 1, "spec": spec, "cost": spec.cost, "days": spec.days, "ok": true, "why": ""}
	elif is_park(item) and item.level + 1 < Balance.PARK_LEVELS.size():
		var spec: Dictionary = Balance.PARK_LEVELS[item.level + 1]
		out = {"to": item.level + 1, "spec": spec, "cost": spec.cost, "days": spec.days, "ok": true, "why": ""}
	if out and out.ok and out.cost > cash:
		out.ok = false
		out.why = "You are %s coins short." % coins(out.cost - cash)
	return out

## The same kind of lift again, all new.
func _plan_rebuild(l: Dictionary) -> Dictionary:
	var spec: Dictionary = Balance.LIFTS[l.kind]
	return {"to": l.kind, "spec": spec, "cost": roundi(LiftCare.list_price(l) * Balance.REBUILD / 1000.0) * 1000, "days": ceili(spec.days / 2.0), "ok": true, "why": ""}

## Starts the work. The lift or building is closed until it is done.
func upgrade(item: Dictionary) -> String:
	var up := plan_upgrade(item)
	if up.is_empty() or projects.any(func(p: Dictionary) -> bool: return p.item == item):
		return "There is nothing to upgrade."
	if not up.ok:
		return up.why
	cash -= up.cost
	season.building += up.cost
	var zone := PackedVector2Array([] if item.type == "shop" else [item.at] if item.has("at") else [item.bottom, item.top])
	projects.append({"id": next_id, "item": item, "to": up.to, "cost": up.cost, "days": up.days, "days_left": up.days, "zone": zone, "started": false})
	next_id += 1
	refresh()
	return ""

func _finish_upgrade(p: Dictionary) -> void:
	var item: Dictionary = p.item
	var was: String = item.name
	if item.type == "lift":
		lift_care.renew(item)
		if p.to == item.kind:
			news.emit("%s is as good as new." % item.name)
			return
		item.name = ""
		item.kind = p.to
		var n := 1
		while lifts.any(func(l: Dictionary) -> bool: return l.name == "%s %d" % [Balance.LIFTS[p.to].name, n]):
			n += 1
		item.name = "%s %d" % [Balance.LIFTS[p.to].name, n]
	elif is_park(item):
		item.level = p.to
		item.paid += p.cost
		news.emit("%s is now a %s." % [was, Balance.PARK_LEVELS[p.to].name.to_lower()])
		return
	else:
		item.level = p.to
		item.name = Balance.shop(item).name if item.type == "shop" else Balance.building(item).name
	item.paid += p.cost
	news.emit("%s is now %s." % [was, item.name if item.type == "lift" else "a " + item.name.to_lower()])

func open_buildings() -> Array[Dictionary]:
	return buildings.filter(func(b: Dictionary) -> bool: return not net.shut.has(b.id))

func has_chalet() -> bool:
	return open_buildings().any(func(b: Dictionary) -> bool: return b.kind == "chalet")

func cancel_refund(project: Dictionary) -> int:
	return int(project.cost * (Balance.CANCEL_REFUND if project.started else 1.0))

func cancel(project: Dictionary) -> void:
	cash += cancel_refund(project)
	season.building -= cancel_refund(project)
	projects.erase(project)
	refresh()

func salvage(item: Dictionary) -> int:
	return 0 if item.type == "run" and not is_park(item) else int(item.paid * Balance.SALVAGE)

func remove(item: Dictionary) -> void:
	cash += salvage(item)
	season.building -= salvage(item)
	projects = projects.filter(func(p: Dictionary) -> bool: return p.item != item and (item.type != "run" or p.item.get("park", -1) != item.id))
	if item.type == "feature":
		find(item.park).features.erase(item)
	runs.erase(item)
	lifts.erase(item)
	buildings.erase(item)
	snowmakers.erase(item)
	shops.erase(item)
	refresh()

func set_enabled(item: Dictionary, on: bool) -> void:
	item.enabled = on
	refresh()

## Changes one setting on something you built, such as a lift's speed or a price. Every chalet shares one menu.
func adjust(item: Dictionary, key: String, value: Variant) -> void:
	if key in ["food", "drink"]:
		menu[key] = clampi(value, 1, 60)
	elif key == "fee":
		item.fee = clampi(value, 0, 40)
	else:
		item[key] = value
	refresh()

func set_ticket(price: int) -> void:
	ticket = clampi(price, 5, 200)
	changed.emit()

func find(id: int) -> Dictionary:
	if _by_id.has(id):
		return _by_id[id]
	for i: Dictionary in runs + lifts + buildings + snowmakers + shops + _park_features():
		if i.id == id:
			return i
	return {}

func refresh() -> void:
	_by_id = {}
	for i: Dictionary in runs + lifts + buildings + snowmakers + shops + _park_features():
		_by_id[i.id] = i
	staff.count()
	net.rebuild()
	if in_season():
		today = SkiDay.play(self)
	changed.emit()

func has_trees(t: Vector2i) -> bool:
	return not cleared.has(t) and terrain.has_trees(t)

func has_boulders(t: Vector2i) -> bool:
	return not cleared.has(t) and bool(terrain.boulders(t))

func _clearing_lines(tiles: Array[Vector2i]) -> Array:
	var trees := 0
	var rocks := 0
	for t in tiles:
		trees += int(has_trees(t))
		rocks += int(has_boulders(t))
	var out := []
	if trees:
		out.append(["Clear trees (%d tiles)" % trees, trees * Balance.TREE_COST])
	if rocks:
		out.append(["Haul away boulders (%d tiles)" % rocks, rocks * Balance.BOULDER_COST])
	return out

func _tiles_along(pts: PackedVector2Array, half: float) -> Array[Vector2i]:
	var seen := {}
	for p in pts:
		for d: Vector2 in [Vector2.ZERO, Vector2(half, 0), Vector2(-half, 0), Vector2(0, half), Vector2(0, -half)]:
			seen[Land.tile_of(p + d)] = true
	var out: Array[Vector2i] = []
	out.assign(seen.keys())
	return out

func _taken(t: Vector2i) -> Dictionary:
	for type: String in ["building", "lift", "run", "snowmaker"]:
		for i: Dictionary in all_of(type):
			if i.tiles.has(t):
				return i
	return {}

## Snowmakers are small enough to work around, so runs and lifts can go past them.
func _building_at(t: Vector2i, snowmakers_too := false) -> Dictionary:
	for b: Dictionary in all_of("building") + (all_of("snowmaker") if snowmakers_too else []):
		if b.tiles.has(t):
			return b
	return {}

func _count_lifts(kind: String) -> int:
	return all_of("lift").filter(func(l: Dictionary) -> bool: return l.kind == kind).size()

func _run_name(rating: String) -> String:
	var used := all_of("run").map(func(r: Dictionary) -> String: return r.name)
	for k in 200:
		var n: String = FIRST[(next_id * 5 + k) % FIRST.size()] + " " + SECOND[rating][(next_id + k / 3) % 5]
		if not used.has(n):
			return n
	return "Run %d" % next_id

# ---------------------------------------------------------------- days

## Finishes today and starts tomorrow.
func next_day() -> void:
	if over:
		return
	if avalanches.due:
		avalanches.let_go()
	if lift_care.due:
		lift_care.break_down()
	var report := _close_out()
	last_day = report
	day_ended.emit(report)
	day += 1
	if day_of_year() == 0:
		season = _blank_season()
		for part: String in ahead:
			season[part].merge(ahead[part], true)
		ahead = {"income": {}, "costs": {}}
	if day_of_year() == Balance.OUTLOOK_DAY:
		weather.roll_winter()
		weather.look_ahead(year(), last_season.get("winter", "") == "drought")
		if seasons:
			news.emit("The outlook for this winter is out: %s." % Balance.OUTLOOKS[weather.outlook].to_lower())
	if huts_from and day == huts_from and nowhere_warm() > 0.0:
		news.emit("Skiers will mind the cold this winter. " + warm_text())
	weather.advance(day)
	if day == Balance.SEASON_START - 3:
		# The first winter always starts with one good storm, so opening day has snow.
		weather.days[2].merge({"snow": 17.0, "rain": 0.0, "temp": 25}, true)
		weather.days[1].merge({"snow": 13.0, "rain": 0.0, "temp": 24}, true)
	_overnight_snow()
	_work_on_projects()
	_turn_season()
	staff.new_day()
	avalanches.new_day()
	lift_care.new_day()
	refresh()
	avalanches.start_day()
	lift_care.start_day()
	passes.new_day()
	bank.new_day()
	for k: String in events:
		events[k].new_day()
	winter_goals.new_day()
	Goals.check(self)

## Adds coins in or out to the winter they belong to. The cash itself is the caller's job.
func book(part: String, key: String, n: int) -> void:
	var into: Dictionary = (ahead if is_winter_over() else season)[part]
	into[key] = into.get(key, 0) + n

## Winter starts once you can ski, or on Nov 15 whatever the snow. It ends when the snow runs out after Apr 15.
func _turn_season() -> void:
	var t := day_of_year()
	net.rebuild()
	var ski := can_ski()
	if winter_on:
		idle_days = 0 if ski else idle_days + 1
		var bare := not runs.any(func(r: Dictionary) -> bool: return r.depth >= r.needs)
		if t > Balance.LATEST_CLOSE or t > Balance.SEASON_END and (bare or idle_days >= Balance.IDLE_DAYS):
			_end_season()
	elif t >= Balance.EARLIEST_OPEN and t <= Balance.SEASON_END and (ski or t >= Balance.SEASON_START):
		winter_on = true
		idle_days = 0

## The chalet the village belongs to: the biggest finished one, and one down in the valley if there is any.
func main_chalet() -> Dictionary:
	var out := {}
	for b in buildings:
		if b.kind != "chalet":
			continue
		var better: bool = out.is_empty() or b.level > out.level
		if out and is_up_high(b.at) != is_up_high(out.at):
			better = is_up_high(out.at)
		if better:
			out = b
	return out

## Can people walk from any chalet to a lift starting here?
func buildings_near(bottom: Vector2) -> bool:
	return all_of("building").any(func(b: Dictionary) -> bool: return b.kind == "chalet" and Network.can_walk(terrain, b.at, bottom))

func lifts_near(at: Vector2) -> Array:
	return all_of("lift").filter(func(l: Dictionary) -> bool: return Network.can_walk(terrain, at, l.bottom)).map(func(l: Dictionary) -> String: return l.name)

## Where the pool of skiers is heading at the resort's present size.
func market_target() -> float:
	return Balance.MARKET_BASE + Balance.MARKET_SHARE * SkiDay.capacity(self).total

## The same, once people who went home unhappy have stopped coming.
func _pool_heading(care: float) -> float:
	return market_target() * SkiDay.come_back(care)

## Where the pool is heading with days run like today.
func pool_heading() -> float:
	return _pool_heading(today.care) if today.get("open", false) else market_target()

func size_name() -> String:
	var total: int = SkiDay.capacity(self).total
	var out := ""
	for s: Array in Balance.SIZES:
		if total >= s[0]:
			out = s[1]
	return out

func can_ski() -> bool:
	return net.open_lifts.size() > 0 and net.open_runs.size() > 0 and has_chalet()

func _close_out() -> Dictionary:
	var skiing: bool = in_season() and today.get("open", false)
	var r: Dictionary = today.duplicate(true) if skiing else {"open": false, "visitors": 0, "happy": 0.0, "losses": {},
		"income": SkiDay.no_income(), "costs": SkiDay.standing_costs(self), "items": {}, "why": today.get("why", "") if in_season() else ""}
	r.day = day
	r.net = sum(r.income) - sum(r.costs)
	cash += r.net
	if skiing:
		for part: String in ["income", "costs"]:
			for k: String in r[part]:
				season[part][k] = season[part].get(k, 0) + r[part][k]
	else:
		season.costs.closed = season.costs.get("closed", 0) + sum(r.costs) - r.costs.snowmaking
		season.costs.snowmaking = season.costs.get("snowmaking", 0) + r.costs.snowmaking
	for m in snowmakers:
		r.items[m.id] = {"cost": m.cost, "made": m.made, "nights": int(m.cost > 0)}
	for id: int in r.items:
		var total: Dictionary = season.items.get_or_add(id, {})
		for k: String in r.items[id]:
			total[k] = total.get(k, 0) + r.items[id][k]
	if skiing:
		season.days_open += 1
		if season.get("first_day", "") == "":
			season.first_day = date_text()
		season.final_day = date_text()
		season.visitors += r.visitors
		season.happy_sum += r.happy * r.visitors
		season.turned_away += r.turned_away
		lift_care.close_day(r)
		passes.close_day(r)
		for run in net.open_runs:
			run.skied = day
		var goal := fame_target(r.care)
		buzz = lerpf(buzz, goal, Balance.FAME_UP if goal > buzz else Balance.FAME_DOWN)
		market = lerpf(market, _pool_heading(r.care), Balance.WORD_SPREADS * buzz / Balance.UNKNOWN)
		if r.visitors > season.best_day:
			season.best_day = r.visitors
			season.best_date = date_text()
		for k: String in r.losses:
			season.losses[k] = season.losses.get(k, 0.0) + r.losses[k] * r.visitors
	if in_season():
		history.append({"day": day, "visitors": r.visitors, "happy": roundi(r.happy), "net": r.net})
		if history.size() > HISTORY_DAYS:
			history.pop_front()
	# The bank lends until you owe too much, see Bank. After that it counts winter days, when you have a way to earn.
	if cash >= 0:
		broke_days = 0
	elif in_season():
		broke_days += 1
	if broke_days >= Balance.BROKE_DAYS:
		over = true
		went_broke.emit()
	return r

static func sum(d: Dictionary) -> int:
	var n := 0
	for k: String in d:
		n += d[k]
	return n

## What a stretch of days earned from running the resort, leaving out building and land.
static func profit(s: Dictionary) -> int:
	return sum(s.income) - sum(s.costs)

## Runs that have been open in the past year, which is what people know you for.
func known_runs() -> Array:
	return runs.filter(func(r: Dictionary) -> bool: return r.enabled and day - r.get("skied", -Balance.YEAR) < Balance.YEAR)

## The best reputation your runs allow, when everything else is done well.
func fame_limit() -> float:
	return Balance.FAME_LEAST + (100.0 - Balance.FAME_LEAST) * pow(SkiDay.choice(SkiDay.tastes(known_runs())), 2.0)

## Where reputation is heading. care is a day's happiness, leaving out the choice of runs.
func fame_target(care: float) -> float:
	return fame_limit() * minf(1.0, care / Balance.GREAT_DAY)

func fame_name() -> String:
	var out := ""
	for f: Array in Balance.FAMES:
		if buzz >= f[0]:
			out = f[1]
	return out

func _overnight_snow() -> void:
	var w := weather.today()
	for m in snowmakers:
		m.made = 0.0
		m.cost = 0
		m.wages = 0.0
		m.why = "Waiting for " + ("April" if Countries.is_southern(country) else "October")
	var sun := sun_strength(day_of_year())
	_settle_pack(pack, w, sun)
	if day_of_year() < Balance.SNOW_START or day_of_year() > Balance.SEASON_END and not winter_on:
		# Nobody skis now, so what is left just melts, from the bottom up.
		for r in runs:
			var heights := _heights_of(r)
			for k in r.sections.size():
				r.sections[k] = _settled(r.sections[k], heights[k], w, sun)
			_measure(r)
		return
	if season.has("fell"):
		season.fell.base += falls_at(0.0, w).snow
		season.fell.top += falls_at(top_height(), w).snow
	var spoiled := 0.0     # Feet of runs: more than 0 when most got wet, less when most got fresh snow.
	for r in runs:
		var mid: Vector2 = r.path[r.path.size() / 2]
		var temp: float = w.temp - lapse(mid)
		var here := falls_at(terrain.height_at(mid), w)
		var fresh: float = here.snow
		var heights := _heights_of(r)
		var traffic: float = last_day.get("run_load", {}).get(r.id, 0.0)
		for k in r.sections.size():
			r.sections[k] = maxf(0.0, _settled(r.sections[k], heights[k], w, sun) - minf(Balance.MOST_WEAR, traffic * Balance.WEAR))
		if fresh >= 1.0:
			r.surface = minf(1.0, maxf(r.surface, 0.55) + fresh * 0.09)
			spoiled -= r.length_ft
		elif temp > 37.0 or here.rain > 0.05:
			r.surface = lerpf(r.surface, 0.3, 0.45)
			spoiled += r.length_ft
		else:
			r.surface = lerpf(r.surface, Balance.RUN_CARE[r.care].rest * lerpf(0.6, 1.0, staff.effect("grooming")), 0.18) - minf(0.05, traffic * 0.0002)
	if spoiled:
		thawed = day if spoiled > 0.0 else -Balance.YEAR
	for m in snowmakers:
		_run_snowmaker(m)
	for r in runs:
		_measure(r)

## How a run's surface feels to ski.
static func snow_word(q: float) -> String:
	return "powder" if q > 0.85 else "good" if q > 0.55 else "worn" if q > 0.4 else "slushy or icy"

## How hard the sun melts snow: 0 in midwinter, 1 from May 1 to Aug 1.
static func sun_strength(date: int) -> float:
	return smoothstep(273.0, 335.0, date) if date >= Balance.SNOW_START else 1.0 - smoothstep(61.0, 122.0, date)

## How much of the ground this many inches hides, 0 to 1. In spring the
## same depth is a mix of deep drifts and bare ground.
static func snow_cover(depth: float, date: int) -> float:
	return clampf(depth / lerpf(Balance.WHITE_AT, Balance.DRIFTS_FROM, sun_strength(date)), 0.0, 1.0)

## The cover on untouched ground today, every PACK_STEP of height from the bottom up.
func cover_by_height() -> PackedFloat32Array:
	var out := pack.duplicate()
	for i in out.size():
		out[i] = snow_cover(out[i], day_of_year())
	return out

## A night's new snow, melting and packing down at one height.
static func _settled(depth: float, height: float, w: Dictionary, sun: float) -> float:
	var fell := falls_at(height, w)
	var melt: float = maxf(0.0, w.temp - _colder(height) - 33.0) * lerpf(Balance.MELT, Balance.SPRING_MELT, sun) + fell.rain * 1.2
	var packed := maxf(0.0, depth - Balance.PACK_FROM) * Balance.PACKING
	return maxf(0.0, depth + fell.snow * 0.75 - melt - packed - 0.06)

static func _bare_pack() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(13)
	return out

static func _settle_pack(p: PackedFloat32Array, w: Dictionary, sun: float) -> void:
	for i in p.size():
		p[i] = _settled(p[i], i * PACK_STEP, w, sun)

static func _pack_at(p: PackedFloat32Array, height: float) -> float:
	var i := clampf(height / PACK_STEP, 0.0, p.size() - 1.001)
	return lerpf(p[int(i)], p[int(i) + 1], i - int(i))

## The snow an average winter has on the ground by this date.
static func usual_pack(date: int) -> PackedFloat32Array:
	var out := _bare_pack()
	const WINTERS := 12
	for n in WINTERS:
		var w := Weather.new()
		w.start(n + 1, Balance.SNOW_START - 1)
		w.power = 1.0
		var p := _bare_pack()
		for d in range(Balance.SNOW_START, date + 1):
			w.advance(d)
			_settle_pack(p, w.today(), smoothstep(273.0, 335.0, d))
		for i in p.size():
			out[i] += p[i] / WINTERS
	return out

## Never takes snow away.
func _top_up(run: Dictionary, from: PackedFloat32Array) -> void:
	var heights := _heights_of(run)
	for k in run.sections.size():
		run.sections[k] = maxf(run.sections[k], _pack_at(from, heights[k]))
	_measure(run)

## depth is the thinnest part, which decides if a run can open. mean is the average.
static func _measure(run: Dictionary) -> void:
	run.depth = INF
	run.mean = 0.0
	for d: float in run.sections:
		run.depth = minf(run.depth, d)
		run.mean += d / run.sections.size()

## Average inches over every run, counting long runs for more.
func average_snow() -> float:
	var deep := 0.0
	var feet := 0.0
	for r in runs:
		deep += r.mean * r.length_ft
		feet += r.length_ft
	return deep / maxf(1.0, feet)

func _run_snowmaker(m: Dictionary) -> void:
	var extra: float = Balance.SNOW_TARGETS[m.target].get("extra", 0.0)
	var wet := wet_bulb_at(m.at, weather.today())
	var covered := cover_of(m).filter(func(c: Array) -> bool: return find(c[0].id).size() > 0)
	var thin := []   ## [run, section] for every part that still needs snow
	for c: Array in covered:
		for k: int in c[1]:
			if c[0].sections[k] < c[0].needs + extra:
				thin.append([c[0], k])
	if m.target == "off":
		m.why = "Switched off"
	elif covered.is_empty():
		m.why = "No finished run in its circle"
	elif thin.is_empty():
		m.why = "The snow is deep enough"
	elif snow_output(wet) == 0.0:
		m.why = "Too warm last night"
	else:
		m.why = ""
		m.made = inches_made(thin.size(), wet) * staff.effect("snowmaking")
		var share: float = Balance.CREWS.snowmaking.share
		m.wages = Balance.SNOWMAKER.nightly * share * staff.pay_factor("snowmaking")
		m.cost = roundi(Balance.SNOWMAKER.nightly * (1.0 - share) + m.wages)
		for t: Array in thin:
			t[0].sections[t[1]] = minf(t[0].needs + extra, t[0].sections[t[1]] + m.made)
			t[0].surface = maxf(t[0].surface, 0.55)

func _work_on_projects() -> void:
	for p: Dictionary in projects.duplicate():
		_break_ground(p)
		p.days_left -= 1
		if p.days_left <= 0:
			_complete(p)

func _break_ground(p: Dictionary) -> void:
	if p.started:
		return
	p.started = true
	var fresh: Array = p.item.tiles.filter(func(t: Vector2i) -> bool: return not cleared.has(t))
	for t: Vector2i in fresh:
		cleared[t] = true
	cleared_tiles.emit(fresh)

func _complete(p: Dictionary) -> void:
	projects.erase(p)
	if p.has("to"):
		_finish_upgrade(p)
		return
	match p.item.type:
		"run":
			# The snow that already fell here this winter is still on the ground.
			_top_up(p.item, pack)
			runs.append(p.item)
		"lift": lifts.append(p.item)
		"building": buildings.append(p.item)
		"snowmaker": snowmakers.append(p.item)
		"shop": shops.append(p.item)
		"feature": find(p.item.park).features.append(p.item)
	news.emit("%s is finished." % p.item.name)

# ---------------------------------------------------------------- tokens

## Tokens to finish this work today.
func rush_price(project: Dictionary) -> int:
	return maxi(1, ceili(project.days_left / Balance.DAYS_PER_TOKEN))

func rush(project: Dictionary) -> String:
	if not projects.has(project):
		return "That work is already done."
	var price := rush_price(project)
	if price > tokens:
		return "You need %s and have %d." % [Balance.tokens(price), tokens]
	tokens -= price
	_break_ground(project)
	_complete(project)
	refresh()
	return ""

## The one way tokens come in, for goals now and the shop later.
func earn_tokens(n: int) -> void:
	tokens += n
	changed.emit()

func _blank_season() -> Dictionary:
	return {"income": SkiDay.no_income(), "costs": {}, "items": {}, "land": 0, "building": 0, "days_open": 0, "visitors": 0,
		"happy_sum": 0.0, "turned_away": 0, "best_day": 0, "best_date": "", "losses": {}, "first_day": "", "final_day": "", "fell": {"base": 0.0, "top": 0.0}}

func _end_season() -> void:
	winter_on = false
	idle_days = 0
	passes.finish()
	var goal := winter_goals.finish()
	last_season = season.duplicate(true)
	last_season.goal = goal
	last_season.year = year()
	last_season.winter = weather.winter
	last_season.runs = runs.size() - parks().size()
	last_season.lifts = lifts.size()
	last_season.reputation = buzz
	last_season.happy = season.happy_sum / maxi(1, season.visitors)
	last_season.profit = profit(season)
	last_season.harder = true
	last_season.cash = cash
	var worst := ""
	for k: String in season.losses:
		if worst == "" or season.losses[k] > season.losses[worst]:
			worst = k
	last_season.worst = worst
	last_season.usual = SkiDay.ordinary_day(self) * Balance.PASS_DAYS
	weather.outlook = ""
	seasons.append(last_season)
	season_ended.emit(last_season)

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	var d := {"version": SAVE_VERSION, "weather": weather.save(), "events": {}, "mountain": mountain, "country": country, "southern_dates": Countries.is_southern(country),
		"staff": staff.save(), "winter_goals": winter_goals.save(), "avalanches": avalanches.save(),
		"lift_care": lift_care.save(), "passes": passes.save(), "bank": bank.save(), "ahead": ahead.duplicate(true), "huts_from": huts_from, "harder": true}
	for k: String in events:
		d.events[k] = events[k].save()
	for k: String in _saved():
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Dictionary or v is Array else v
	return d

## False when the save can't be read or any part of it stops on an error. Then this resort is only half filled in,
## and must never be saved over the real one.
func restore(d: Dictionary) -> bool:
	if d.get("version", 0) == 1:
		d = _from_version_1(d)
	if d.get("version", 0) == 2:
		d = _from_version_2(d)
	var whole_run_guns: bool = d.get("version", 0) == 3
	if whole_run_guns:
		d = _from_version_3(d)
	var fixed_market: bool = d.get("version", 0) == 4
	if fixed_market:
		d = d.duplicate(true)
		d.version = 5
		d.market = Balance.MARKET
	var easy_fame: bool = d.get("version", 0) == 5
	if easy_fame:
		d = d.duplicate(true)
		d.version = 6
		for r: Dictionary in d.runs:
			r.skied = d.day
	if d.get("version", 0) == 6:
		d = _from_version_6(d)
	var little_snow: bool = d.get("version", 0) == 7
	if little_snow:
		d = d.duplicate(true)
		d.version = 8
		d.pack = _bare_pack()
	var one_depth: bool = d.get("version", 0) == 8
	if one_depth:
		d = d.duplicate(true)
		d.version = 9
	var no_village: bool = d.get("version", 0) == 9
	if no_village:
		d = d.duplicate(true)
		d.version = 10
		d.shops = []
		d.shop_prices = _fair_prices()
		# A whole summer to build in before anyone minds.
		d.village_from = (d.day / Balance.YEAR + 1) * Balance.YEAR
	if d.get("version", 0) != SAVE_VERSION:
		return false
	if not weather.restore(d.weather):
		return false
	# Saves from before you could pick a country have none, and the game asks.
	country = d.get("country", "")
	# And saves from before every resort had its own are on the first mountain.
	mountain = d.get("mountain", 0)
	# The first version only had the Olympics.
	var held: Dictionary = d.get("events", {"olympics": d.olympics} if d.has("olympics") else {})
	for k: String in held:
		if not events[k].restore(held[k]):
			return false
	for k: String in _saved():
		if get(k) is Array:
			get(k).assign(d[k])
		else:
			set(k, d[k])
	# For one release, southern countries still had northern dates.
	if Countries.is_southern(country) and not d.get("southern_dates", false):
		_rewrite_dates(false)
	# Kinds of shop that came after this save was made.
	shop_prices.merge(_fair_prices())
	net.forget()
	for r: Dictionary in all_of("run"):
		var shape := RunShape.read(terrain, r.path)
		r.rocky = shape.rocky
		r.needs = shape.needs + (Balance.PARK.extra_snow if is_park(r) else 0.0)
	# A whole summer to build in before anyone gets cold in a resort from before warming huts.
	huts_from = d.get("huts_from", (d.day / Balance.YEAR + 1) * Balance.YEAR)
	_by_id = {}
	_by_runs = {}
	_cover = {}
	_heights = {}
	# Loading makes copies, so point each upgrade back at the thing it is for.
	for p in projects:
		if p.has("to"):
			p.item = find(p.item.id)
	if whole_run_guns:
		_spread_snowmakers()
	if d.has("staff"):
		if not staff.restore(d.staff) or not winter_goals.restore(d.winter_goals):
			return false
	else:
		staff.move_in()
	if d.has("avalanches"):
		if not avalanches.restore(d.avalanches):
			return false
	else:
		avalanches.move_in()
	if d.has("lift_care"):
		if not lift_care.restore(d.lift_care) or not passes.restore(d.passes):
			return false
		ahead = d.ahead.duplicate(true)
	else:
		lift_care.move_in()
		_see_outlook()
	if d.has("bank"):
		if not bank.restore(d.bank):
			return false
	else:
		bank.move_in()
	refresh()
	if fixed_market:
		# The pool used to stay at 250 however big you got. Catch up half way, and word spreads from there.
		market = lerpf(market, maxf(market, market_target()), 0.5)
		refresh()
	if easy_fame:
		_rescore_fame()
	if little_snow and winter_on:
		_catch_up_snow()
	if one_depth and runs:
		_explain_needs()
	if no_village and has_chalet():
		_explain_village()
	if not d.has("events") and d.seasons:
		_explain_events()
	if not d.has("staff") and d.lifts:
		_explain_crews()
	if not d.has("avalanches") and d.lifts:
		_explain_avalanches()
	if not d.has("lift_care") and d.lifts:
		_explain_lift_care()
	if not d.has("bank") and d.lifts:
		_explain_bank()
	if not d.has("huts_from") and d.lifts:
		_explain_huts()
	if not d.has("harder"):
		winter_goals.ease()
		# Nobody goes on strike over the new rules before there was a summer to do something about it.
		staff.calm_until = maxi(staff.calm_until, (day / Balance.YEAR + 1) * Balance.YEAR)
		if d.lifts:
			_explain_harder()
	return true

## For a save from before there were outlooks. The next winter isn't a very dry one yet.
func _see_outlook() -> void:
	weather.very_dry_from = year() + (1 if day_of_year() < Balance.OUTLOOK_DAY else 2)
	if day_of_year() >= Balance.OUTLOOK_DAY and not in_season() and not is_winter_over():
		weather.look_ahead(year(), true)

## Each chalet had its own prices, there were no tokens, and past winters didn't record reputation.
func _from_version_6(old: Dictionary) -> Dictionary:
	var d := old.duplicate(true)
	d.version = 7
	d.tokens = Balance.START_TOKENS
	d.goals_done = {}
	d.menu = {}
	var chalets: Array = d.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")
	for k: String in Balance.MENU:
		# The price most chalets have, or the first one's if they all differ.
		var votes := {}
		for b: Dictionary in chalets:
			votes[b.prices[k]] = votes.get(b.prices[k], 0) + 1
		d.menu[k] = Balance.MENU[k].fair
		for price: int in votes:
			if votes[price] == votes.values().max():
				d.menu[k] = price
				break
	for b: Dictionary in d.buildings:
		b.erase("prices")
	for p: Dictionary in d.projects:
		p.item.erase("prices")
	# Reputation only moves on ski days, so until the next one it is what last winter ended with.
	if d.seasons and not d.winter_on and d.season.days_open == 0:
		d.seasons[-1].reputation = d.buzz
	return d

## Runs finished in winter used to start almost bare, and it snowed less than on real mountains.
## Brings every run up to what an average winter has by now.
func _catch_up_snow() -> void:
	pack = usual_pack(day_of_year())
	var was := average_snow()
	for r in runs:
		_top_up(r, pack)
	if average_snow() > was + 1.0:
		var text := "It snows more now, and runs built in winter start with the snow that has already fallen there. Your runs went from %d to %d inches on average." % [roundi(was), roundi(average_snow())]
		notice = text if notice == "" else notice + "\n\n" + text
	refresh()

## Every run used to open on 12 inches. Says so, and names any that the new rule shuts today.
func _explain_needs() -> void:
	var text := "Runs now need different amounts of snow to open, like real ones: 1.5 ft on gentle, smooth ground, and up to 5.5 ft where it is steep and rocky. Click Snow on the top bar to see what each of yours needs."
	if winter_on:
		var shut := runs.filter(func(r: Dictionary) -> bool: return r.enabled and r.depth >= 12.0 and r.depth < r.needs)
		if shut:
			var names := shut.slice(0, 6).map(func(r: Dictionary) -> String: return r.name)
			text += "\n\nWaiting for more snow now: %s%s." % [", ".join(names), " and %d more" % (shut.size() - 6) if shut.size() > 6 else ""]
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_village() -> void:
	var text := "You have a village now. Press Village at the bottom, or point at a chalet, to build shops there. Skiers won't mind an empty one until the winter of year %d. After that, a resort without rentals, guest services and the rest loses happiness and reputation." % [village_from / Balance.YEAR + 1]
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_crews() -> void:
	var text := "Your %d people now work in five crews, all hired at the going rate. Open the Office and press Crews to set their pay. Nobody will strike or complain about housing until the winter of year %d. Each fall you can also pick a goal for the winter, under Goals." % [staff.total(staff.hired), staff.calm_until / Balance.YEAR + 1]
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_avalanches() -> void:
	var steep := runs.filter(Avalanches.can_slide).size()
	var text := "Black runs can have avalanches now. "
	text += "Yours %s with safe snow. " % ("starts" if steep == 1 else "all start") if steep else "You have none yet. "
	text += "After a big storm you choose which ones ski patrol clears first, which stay closed and which open anyway. Skiers can get hurt, but everyone always gets better. Avalanches are half as likely until the winter of year %d. Open the Office and press Patrol to see more." % (avalanches.gentle_until / Balance.YEAR + 1)
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_lift_care() -> void:
	var text := "Lifts wear out now. Yours %s, and a repair each summer keeps them running. Skip it and they start to break down. Each repair brings a lift back a little less, until it is time to upgrade or rebuild it. Open the Office and press Lifts." % ("counts as new" if lifts.size() == 1 else "all count as new")
	text += "\n\nSome winters can be very dry from year %d on. An outlook comes out each %s, and you can sell season passes from spring on to have money whatever the snow does. Press Passes in the Office." % [weather.very_dry_from, date_in(Balance.OUTLOOK_DAY, Countries.is_southern(country))]
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_bank() -> void:
	var text := "There is a bank now. If you run out of coins you have to take out a loan, with interest every month. How much depends on your credit score. Yours starts at %d, which is %s. Open the Office, press Money and then The bank to see it." % [roundi(bank.score), Bank.score_name(bank.score).to_lower()]
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_harder() -> void:
	var text := "The game is harder now. About 15%% fewer skiers come, and they mind lines, poor snow and high prices more. If they go home unhappy they stop coming back. Crews want more than the going rate to be really content, and big crews want beds. Nobody will strike before the winter of year %d." % [staff.calm_until / Balance.YEAR + 1]
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_huts() -> void:
	var text := "Skiers get cold now, so a mountain needs warming huts, or chalets up on the slopes. The bigger it is, the more it needs. " + warm_text()
	text += " After that, a big resort with too few loses happiness and reputation. Press Build to add a warming hut."
	notice = text if notice == "" else notice + "\n\n" + text

func _explain_events() -> void:
	var names: Array = events.values().map(func(e: Contest) -> String: return e.spec.short)
	var text := "There is a ladder of events to host now: %s. Hosting one lets you bid for the next. Open the Office and press Events to see what each one needs." % ", ".join(names)
	var top: Contest = events.olympics
	if top.has_applied() or top.is_host():
		text += "\n\nThe %s need a bigger resort than before, but %s still stands." % [top.spec.name, "your bid" if top.has_applied() else "your win"]
	notice = text if notice == "" else notice + "\n\n" + text

## Reputation used to be plain happiness, so two good runs could reach 90. Score it the new way at once.
func _rescore_fame() -> void:
	var was := roundi(buzz)
	buzz = minf(buzz, fame_target(buzz)) if season.days_open or seasons else Balance.UNKNOWN
	if roundi(buzz) < was:
		notice = "Reputation is harder to earn now. Yours was %d and is %d on the new scale. You did nothing wrong, and about as many skiers still come. Click Reputation on the top bar to see what would raise it." % [was, roundi(buzz)]
	refresh()

## The first release had no menu prices, lift speeds, run care or separate income streams.
func _from_version_1(old: Dictionary) -> Dictionary:
	var d := old.duplicate(true)
	d.version = 2
	d.history = []
	d.last_day = {}
	var things: Array = d.runs + d.lifts + d.buildings
	for p: Dictionary in d.projects:
		things.append(p.item)
	for i: Dictionary in things:
		match i.type:
			"run": i.care = "normal"
			"lift": i.speed = "normal"
			"building":
				if i.kind == "chalet":
					i.prices = {"food": Balance.MENU.food.fair, "drink": Balance.MENU.drink.fair}
				else:
					i.fee = 0
	for s: Dictionary in [d.season, d.last_season] + d.seasons:
		if s:
			s.income = {"tickets": s.tickets, "food": s.food, "drink": 0, "parking": 0}
			s.costs = {"staff": s.staff, "closed": s.upkeep}
			s.items = {}
	return d

## Winters used to run from Nov 15 to Apr 15 exactly, and there were no snowmakers.
func _from_version_2(old: Dictionary) -> Dictionary:
	var d := old.duplicate(true)
	d.version = 3
	d.snowmakers = []
	d.idle_days = 0
	var t: int = d.day % Balance.YEAR
	d.winter_on = t >= Balance.SEASON_START and t <= Balance.SEASON_END
	for h: Dictionary in d.history:
		if h.visitors > 0 and h.day / Balance.YEAR == d.day / Balance.YEAR:
			d.season.first_day = date_text(h.day)
			break
	return d

## Runs had one depth from top to bottom, and buildings couldn't be upgraded.
func _from_version_3(old: Dictionary) -> Dictionary:
	var d := old.duplicate(true)
	d.version = 4
	var things: Array = d.runs + d.buildings
	for p: Dictionary in d.projects:
		things.append(p.item)
	for i: Dictionary in things:
		if i.type == "run":
			i.sections = _sections(i.path, i.depth)
			i.mean = i.depth
		elif i.type == "building":
			i.level = 0
	return d

## A snowmaker used to cover its whole run. This adds free ones along the way, so nobody loses cover they paid for.
func _spread_snowmakers() -> void:
	var paid_for := {}
	for m: Dictionary in all_of("snowmaker"):
		paid_for[m.run] = true
		m.erase("run")
	for run: Dictionary in all_of("run"):
		if paid_for.has(run.id):
			cover_run(run)

## Sets free snowmakers along a run until every part has one.
func cover_run(run: Dictionary) -> void:
	for tries in 40:
		var bare := _first_bare(run)
		if bare < 0:
			return
		# A little further on, so the circle reaches back to the bare part.
		var i := mini((bare + 2) * Balance.SECTION, run.path.size() - 2)
		var side: Vector2 = (run.path[i + 1] - run.path[i]).orthogonal().normalized() * 9.0
		var set_down := false
		for back in range(0, 3):
			for s: float in [1.0, -1.0]:
				var p := plan_snowmaker(run.path[maxi(0, i - back * Balance.SECTION)] + side * s, run)
				if set_down or not p.has("item"):
					continue
				p.item.id = next_id
				p.item.paid = 0
				next_id += 1
				snowmakers.append(p.item)
				for t: Vector2i in p.item.tiles:
					cleared[t] = true
				if _first_bare(run) == bare:
					snowmakers.erase(p.item)
				else:
					set_down = true
		if not set_down:
			return

func _first_bare(run: Dictionary) -> int:
	var seen := _covered_parts(run)
	for k in run.sections.size():
		if not seen.has(k):
			return k
	return -1

func _saved() -> Array[String]:
	return ["cash", "day", "ticket", "plots", "cleared", "runs", "lifts", "buildings", "snowmakers", "shops", "shop_prices", "village_from", "projects", "next_id", "buzz", "market", "menu", "pack", "tokens", "goals_done",
		"broke_days", "winter_on", "idle_days", "over", "season", "last_season", "last_day", "seasons", "history"]

static func coins(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out
