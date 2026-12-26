class_name Game
extends Node2D
## Runs the clock and turns taps into building, buying and reading.

const SAVE_PATH := "user://resort.save"
const TAP_SLOP := 6.0

@export var mountain: Node

var resort: Resort
var crowd: Crowd
var world := WorldView.new()
var hud := GameHud.new()
var speed := 1
var part := 0.0          ## how much of today has passed
var skipping := false
var tool := ""
var style := "steady"
var first := Vector2.INF
var plan := {}
var _press := Vector2.INF
var _drag := 0.0
var _save_soon := false

func _ready() -> void:
	add_child(world)
	add_child(hud)
	hud.tool_picked.connect(pick_tool)
	hud.speed_picked.connect(func(s: int) -> void:
		speed = s
		skipping = false)
	hud.ratings_toggled.connect(func(on: bool) -> void:
		world.show_ratings = on
		world.redraw())
	hud.card_closed.connect(_card_closed)
	hud.skip.pressed.connect(func() -> void:
		skipping = true
		speed = maxi(speed, 1)
		pick_tool(""))
	hud.money.pressed.connect(show_money)
	hud.sky.pressed.connect(show_forecast)
	hud.guests.pressed.connect(show_guests)
	hud.ticket.pressed.connect(show_ticket)
	hud.menu.pressed.connect(show_menu)
	hud.speeds[1].button_pressed = true
	start(load_save())

func start(saved := {}) -> void:
	resort = Resort.new(LandSource.new())
	if saved and not resort.restore(saved):
		hud.say("That save is from an older version, so this is a new game.")
	crowd = Crowd.new(resort)
	crowd.rebuild()
	resort.changed.connect(_changed)
	resort.cleared_tiles.connect(func(tiles: Array) -> void: _clear(tiles))
	resort.news.connect(hud.say)
	resort.season_ended.connect(show_season)
	resort.went_broke.connect(show_broke)
	_clear(resort.cleared.keys())
	world.setup(resort, crowd)
	part = 0.0
	skipping = false
	pick_tool("land" if resort.plots.is_empty() else "")
	if resort.over:
		show_broke()
	_changed()

func _clear(tiles: Array) -> void:
	var t: Array[Vector2i] = []
	t.assign(tiles)
	if mountain and t:
		mountain.set_cleared(t)

func _changed() -> void:
	crowd.rebuild()
	world.redraw()
	_save_soon = true
	_refresh_bar()

# ---------------------------------------------------------------- clock

func _process(dt: float) -> void:
	var busy := tool != "" or resort.plots.is_empty() or resort.over
	if not busy and speed > 0:
		var length := day_length()
		part += dt * (1 if skipping else speed) / length
		var steps := 0
		while part >= 1.0 and steps < 6:
			part -= 1.0
			steps += 1
			resort.next_day()
			if skipping and resort.in_season():
				skipping = false
				part = 0.0
				hud.say("Opening day!" if resort.today.get("open", false) else "The season has started. %s." % resort.today.get("why", ""))
				break
			if speed == 0 or resort.over:
				break
		crowd.step(minf(dt, 0.1) * sqrt(speed), part)
	if _save_soon and not busy:
		_save_soon = false
		save()
	_refresh_clock()

func day_length() -> float:
	if skipping:
		return 0.03
	if not resort.in_season():
		return Balance.SUMMER_DAY_SECONDS
	return Balance.SKI_DAY_SECONDS if resort.today.get("open", false) else Balance.SUMMER_DAY_SECONDS * 2.0

func _refresh_clock() -> void:
	var text := "Year %d   %s" % [resort.year(), resort.date_text()]
	if resort.in_season():
		text += " " + ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][resort.weekday()]
	if tool != "" and not resort.plots.is_empty():
		text += "\nPaused while you build"
	elif speed == 0:
		text += "\nPaused"
	elif resort.in_season():
		text += "\nWinter season"
	else:
		text += "\n%d days to opening" % resort.days_to_opening()
	hud.date.text = text
	hud.speeds[speed].button_pressed = true

func _refresh_bar() -> void:
	var w := resort.weather.today()
	hud.money.text = "%s coins" % Resort.coins(resort.cash)
	hud.money.add_theme_color_override("font_color", Look.BAD if resort.cash < 0 else Look.INK)
	hud.sky.text = "%d°F  %s" % [w.temp, _sky(w)]
	hud.guests.visible = resort.in_season()
	hud.guests.text = "%d skiers today" % resort.today.get("visitors", 0) if resort.today.get("open", false) else "Closed today"
	hud.ticket.text = "Ticket: %d" % resort.ticket
	hud.hint.text = next_step()
	hud.skip.visible = tool == "" and not resort.in_season() and not resort.plots.is_empty()
	hud.hint_box.visible = hud.hint.text != "" or hud.skip.visible
	hud.hint_box.reset_size()

func _sky(w: Dictionary) -> String:
	if w.snow >= 8:
		return "Big storm, %d in" % w.snow
	if w.snow >= 0.5:
		return "Snow, %s in" % String.num(w.snow, 1)
	if w.rain > 0.0:
		return "Rain"
	return "Windy" if w.wind > 30 else "Clear"

## One line that tells a new player what to do next.
func next_step() -> String:
	if resort.over:
		return "The resort has closed."
	if resort.plots.is_empty():
		return "Buy your first plot of land. Tap one to see what it's like."
	if tool == "run":
		return "Tap where the run starts, then where it ends."
	if tool in ["tow", "double"]:
		return "Tap the bottom of the lift, then the top."
	if tool in ["chalet", "parking"]:
		return "Tap flat ground near your lift."
	if tool == "land":
		return "Tap a plot to buy it or sell it."
	var lifts := resort.all_of("lift")
	if lifts.is_empty():
		return "Next: build a rope tow on a gentle slope."
	if resort.all_of("run").is_empty():
		return "Next: cut a run from the top of your lift back to the bottom."
	var kinds := resort.all_of("building").map(func(b: Dictionary) -> String: return b.kind)
	if not kinds.has("chalet"):
		return "Next: build a chalet near the bottom of your lift."
	if not kinds.has("parking"):
		return "Next: add parking. Only %d skiers can park on the road." % Balance.ROADSIDE_SKIERS
	if resort.in_season():
		return "" if resort.today.get("open", false) else resort.today.get("why", "")
	return "Ready for winter. Build more, or skip ahead."

# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press = e.position
			_drag = 0.0
		elif _press != Vector2.INF:
			if _drag < TAP_SLOP:
				tap(_picture(e.position))
			_press = Vector2.INF
	elif e is InputEventMouseMotion:
		if _press != Vector2.INF:
			_drag = maxf(_drag, _press.distance_to(e.position))
		else:
			hover(_picture(e.position))
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				pick_tool("")
				hud.close_card()
			KEY_SPACE:
				speed = 0 if speed else 1

func _picture(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p

func pick_tool(t: String) -> void:
	tool = "" if t == tool and not resort.plots.is_empty() else t
	first = Vector2.INF
	plan = {}
	world.draft = {}
	world.picked = {}
	world.show_land = tool == "land"
	hud.card.visible = false
	for k: String in hud.tools:
		hud.tools[k].set_pressed_no_signal(k == tool)
	world.redraw()
	_refresh_bar()

func hover(at: Vector2) -> void:
	if tool == "" or plan:
		return
	var p := Terrain.to_world(at)
	if p == Vector2.INF:
		return
	match tool:
		"land":
			var plot := Land.at_world(p)
			if plot != world.hover_plot:
				world.hover_plot = plot
				world.redraw()
		"chalet", "parking":
			var b := resort.plan_building(tool, p)
			world.draft = {"item": b.item, "ok": b.ok} if b.has("item") else {"pts": [p], "ok": false}
		_:
			world.draft = {"pts": [first, p] if first != Vector2.INF else [_snapped(p)], "ok": resort.owns(p)}

## Glides the camera to a spot on the ground.
func fly_to(p: Vector2, zoom: float) -> void:
	var cam := get_viewport().get_camera_2d()
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cam, "position", Terrain.to_picture(p), 0.9)
	t.tween_property(cam, "zoom", Vector2.ONE * zoom, 0.9)

func _snapped(p: Vector2) -> Vector2:
	return resort.snap_run_end(p) if tool == "run" else p

func tap(at: Vector2) -> void:
	var p := Terrain.to_world(at)
	if tool == "":
		var item := world.pick(at)
		if item:
			show_item(item)
		else:
			hud.close_card()
		return
	if p == Vector2.INF:
		return
	match tool:
		"land":
			show_plot(Land.at_world(p))
		"chalet", "parking":
			plan = resort.plan_building(tool, p)
			_show_plan()
		_:
			if first == Vector2.INF or plan:
				if not resort.owns(p):
					hud.say("That isn't your land. Buy it first with the Land button.")
					return
				plan = {}
				hud.card.visible = false
				first = _snapped(p)
				world.draft = {"pts": [first], "ok": true}
			else:
				_second = p
				_make_plan()

var _second := Vector2.INF

func _make_plan() -> void:
	plan = resort.plan_run(first, _second, style) if tool == "run" else resort.plan_lift(tool, first, _second)
	_show_plan()

func _show_plan() -> void:
	if not plan.has("item"):
		hud.say(plan.why)
		plan = {}
		if tool in ["chalet", "parking"]:
			world.draft = {}
		return
	var item: Dictionary = plan.item
	world.draft = {"item": item, "ok": plan.ok}
	var rows := []
	match item.type:
		"run":
			world.draft.trace = world.path_of(item)
			rows.append(["Rating", "%s, %d%% at its steepest" % [_rating(item.rating), item.steepest * 100]])
			rows.append(["Length", "%s ft" % Resort.coins(item.length_ft)])
		"lift":
			world.draft.pts = [item.bottom, item.top]
			rows.append(["Length", "%s ft, climbs %d ft" % [Resort.coins(item.length_ft), item.drop_ft]])
			rows.append(["Carries", "%s riders an hour" % Resort.coins(Balance.LIFTS[item.kind].per_hour)])
			rows.append(["Running cost", "%d a day" % Balance.LIFTS[item.kind].daily])
		"building":
			rows.append(["Running cost", "%d a day" % Balance.BUILDINGS[item.kind].daily])
	rows.append(["Cost", "%s coins" % Resort.coins(plan.cost), Look.INK if plan.ok else Look.BAD])
	rows.append(["Work takes", "%d days, starting tomorrow" % plan.days])
	if plan.closes:
		var names: Array = plan.closes.map(func(i: Dictionary) -> String: return i.name)
		rows.append("Closed while you build: %s." % ", ".join(names))
	if not plan.ok:
		rows.append(plan.why)
	var buttons := []
	if item.type == "run":
		for s: Array in [["gentle", "Gentle"], ["steady", "Steady"], ["steep", "Steep"]]:
			buttons.append([s[1], func() -> void:
				style = s[0]
				_make_plan(), false, style == s[0]])
	buttons.append(["Build", _build, not plan.ok])
	var details: Array = plan.lines.map(func(l: Array) -> Array: return [l[0], Resort.coins(l[1])])
	hud.show_card(item.name, rows, buttons, details)

func _build() -> void:
	var why := resort.build(plan)
	if why:
		hud.say(why)
		return
	hud.say("%s: work starts tomorrow." % plan.item.name)
	pick_tool("")

func _card_closed() -> void:
	plan = {}
	first = Vector2.INF
	world.draft = {}
	world.picked = {}
	world.redraw()

# ---------------------------------------------------------------- cards

func show_plot(plot: Vector2i) -> void:
	if not Land.exists(plot):
		return
	world.picked = {"plot": plot}
	world.redraw()
	var s := world.survey(plot)
	var mine := resort.plots.has(plot)
	var rows := [["Boulders", "Lots" if s.rocky > 0.08 else "Some" if s.rocky > 0.03 else "Few", Look.BAD if s.rocky > 0.08 else Look.INK],
		["Top to bottom", "%s ft" % Resort.coins(s.drop_ft)], ["Best for", _best_for(s)]]
	var buttons := []
	if mine:
		var why := resort.can_sell(plot)
		rows.append(["You paid", Resort.coins(resort.plots[plot])])
		rows.append(["Sells for", "%s (90%%)" % Resort.coins(resort.sell_price(plot))])
		if why:
			rows.append(why)
		buttons.append(["Sell", func() -> void:
			hud.say("Sold for %s coins." % Resort.coins(resort.sell_price(plot)))
			resort.sell_plot(plot)
			show_plot(plot), why != ""])
	else:
		var why := resort.can_buy(plot)
		if not why and s.price > resort.cash:
			why = "You are %s coins short." % Resort.coins(s.price - resort.cash)
		rows.append(["Price", "%s coins" % Resort.coins(s.price)])
		if s.rocky > 0.03:
			rows.append("Boulders make land cheaper, but clearing them costs %s a tile." % Resort.coins(Balance.BOULDER_COST))
		if why:
			rows.append(why)
		buttons.append(["Buy", func() -> void:
			var opening := resort.plots.is_empty()
			var no := resort.buy_plot(plot)
			if no:
				hud.say(no)
				return
			hud.say("This land is yours.")
			if opening:
				pick_tool("")
				fly_to(Vector2(Land.rect(plot).get_center()) * 8.0, 1.8)
			else:
				show_plot(plot), why != ""])
	hud.show_card("Your land" if mine else "Land for sale", rows, buttons, [
		["Gentle ground", "%d%%" % (s.gentle * 100)], ["Steady ground", "%d%%" % (s.steady * 100)],
		["Steep ground", "%d%%" % (s.steep * 100)], ["Boulder tiles", s.boulders], ["Land tax", "%d a day" % Balance.LAND_DAILY]])

func _best_for(s: Dictionary) -> String:
	var kinds := []
	if s.gentle > 0.3:
		kinds.append("beginners")
	if s.steady > 0.18:
		kinds.append("intermediates")
	if s.steep > 0.15:
		kinds.append("experts")
	return ", ".join(kinds).capitalize().replace(" ,", ",") if kinds.size() == 1 else ", ".join(kinds) if kinds else "Little skiing"

func show_item(item: Dictionary) -> void:
	world.picked = {"item": item}
	world.redraw()
	for p in resort.projects:
		if p.item == item:
			_show_project(p)
			return
	var rows := []
	var details := []
	var buttons := []
	var trouble: String = resort.net.problems.get(item.id, "") if resort.in_season() else ""
	match item.type:
		"run":
			rows.append(["Rating", _rating(item.rating)])
			rows.append(["Snow", "%d in, %s" % [item.depth, _surface(item.surface)]])
			details = [["Steepest part", "%d%%" % (item.steepest * 100)], ["Length", "%s ft" % Resort.coins(item.length_ft)],
				["Top to bottom", "%s ft" % Resort.coins(item.drop_ft)], ["Skiers today", int(resort.today.get("run_load", {}).get(item.id, 0))],
				["Patrol", "%d a day" % Balance.RUN_DAILY]]
		"lift":
			var spec: Dictionary = Balance.LIFTS[item.kind]
			rows.append(["Wait", "%d min" % roundi(resort.today.get("waits", {}).get(item.id, 0.0)) if resort.net.is_open(item.id) and resort.in_season() else "None"])
			rows.append(["Running cost", "%d a day" % spec.daily])
			details = [["Carries", "%s an hour" % Resort.coins(spec.per_hour)], ["Length", "%s ft" % Resort.coins(item.length_ft)],
				["Climbs", "%s ft" % Resort.coins(item.drop_ft)], ["Closes in wind over", "%d mph" % spec.wind if spec.wind < 900 else "Never"]]
		"building":
			var spec: Dictionary = Balance.BUILDINGS[item.kind]
			rows.append(["Seats", spec.seats] if item.kind == "chalet" else ["Room for", "%d skiers" % spec.skiers])
			rows.append(["Running cost", "%d a day" % spec.daily])
	if item.type != "building":
		if resort.in_season():
			rows.insert(0, ["Today", trouble if trouble else "Open", Look.BAD if trouble else Look.GOOD])
		buttons.append(["Close" if item.enabled else "Open", func() -> void:
			resort.set_enabled(item, not item.enabled)
			show_item(item)])
	var back := resort.salvage(item)
	buttons.append(["Remove", func() -> void:
		hud.show_card("Remove %s?" % item.name, ["You get %s coins back. This can't be undone." % Resort.coins(back)],
			[["Remove it", func() -> void:
				resort.remove(item)
				hud.close_card()], ["Keep it", func() -> void: show_item(item)]])])
	hud.show_card(item.name, rows, buttons, details)

func _show_project(p: Dictionary) -> void:
	var rows := [["Status", "%d days of work left" % p.days_left if p.started else "Starts tomorrow"]]
	var closes: Array = resort.net.closed_by(p).map(func(i: Dictionary) -> String: return i.name)
	if closes:
		rows.append("Keeps closed: %s." % ", ".join(closes))
	hud.show_card(p.item.name, rows, [["Cancel work, get %s back" % Resort.coins(resort.cancel_refund(p)), func() -> void:
		if resort.projects.has(p):
			resort.cancel(p)
		hud.close_card()]])

func show_money() -> void:
	world.picked = {}
	var d := resort.last_day
	var s := resort.season
	var earned: int = s.tickets + s.food - s.staff - s.upkeep
	var rows := []
	if d:
		rows.append(["Yesterday", _signed(d.net), Look.GOOD if d.net >= 0 else Look.BAD])
	rows.append(["This year, running the resort", _signed(earned), Look.GOOD if earned >= 0 else Look.BAD])
	rows.append(["This year, building and land", _signed(-s.building - s.land)])
	hud.show_card("Money", rows, [], [["Tickets", _signed(s.tickets)], ["Food", _signed(s.food)], ["Staff and power", _signed(-s.staff)],
		["Land tax and office", _signed(-s.upkeep)], ["Building", _signed(-s.building)], ["Land", _signed(-s.land)]])

func show_forecast() -> void:
	world.picked = {}
	var rows := []
	var names := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
	var i := 1
	for f in resort.weather.forecast():
		var text := "%d°F, %s" % [f.temp, "rain" if f.rain > 0.05 else "%d in of snow" % f.snow if f.snow >= 1.0 else "windy" if f.wind > 30 else "clear"]
		rows.append([names[(resort.weekday() + i) % 7], text])
		i += 1
	rows.append("The third day is the least certain.")
	hud.show_card("Next three days", rows)

func show_guests() -> void:
	world.picked = {}
	var t := resort.today
	if not t.get("open", false):
		hud.show_card("Closed today", [t.get("why", "")])
		return
	var rows := [["Skiers", t.visitors], ["Happy", "%d out of 100" % t.happy], ["Average wait", "%d min" % roundi(t.wait)]]
	if t.turned_away:
		rows.append(["Turned away, no parking", t.turned_away, Look.BAD])
	var losses := []
	for k: String in t.losses:
		if t.losses[k] >= 1.0:
			losses.append([SkiDay.LOSS_TEXT[k], "-%d" % roundi(t.losses[k]), Look.BAD])
	losses.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) < int(b[1]))
	if losses:
		rows.append("Biggest complaint: %s." % losses[0][0].to_lower())
	hud.show_card("Skiers today", rows, [], losses)

func show_ticket() -> void:
	world.picked = {}
	var rows := [["Day ticket", "%d coins" % resort.ticket]]
	var fair: int = resort.today.get("fair", 0) if resort.in_season() else 0
	if fair:
		var x := resort.ticket / float(fair)
		rows.append("Skiers say: %s." % ("a bargain" if x < 0.8 else "good value" if x < 0.96 else "a fair price" if x <= 1.05 else "a bit pricey" if x < 1.25 else "far too expensive"))
	else:
		rows.append("You'll hear what skiers think once you open.")
	var change := func(by: int) -> void:
		resort.set_ticket(resort.ticket + by)
		if resort.in_season():
			resort.refresh()
		show_ticket()
	hud.show_card("Ticket price", rows, [["-5", change.bind(-5)], ["-1", change.bind(-1)], ["+1", change.bind(1)], ["+5", change.bind(5)]])

func show_season(s: Dictionary) -> void:
	speed = 0
	pick_tool("")
	var words := {"dry": "A dry winter", "normal": "A normal winter", "big": "A huge snow year"}
	var rows := [["Profit from skiing", _signed(s.profit), Look.GOOD if s.profit >= 0 else Look.BAD], ["Coins in the bank", Resort.coins(s.cash)],
		["Skiers", Resort.coins(s.visitors)], ["Days open", "%d of 152" % s.days_open], ["Average happiness", "%d out of 100" % s.happy]]
	if s.worst:
		rows.append("What held you back: %s." % SkiDay.LOSS_TEXT[s.worst].to_lower())
	if s.turned_away > 50:
		rows.append("%s people were turned away because parking was full." % Resort.coins(s.turned_away))
	hud.show_card("Season %d report" % s.year, rows, [["On to summer", func() -> void:
		speed = 1
		hud.close_card()]], [words[s.winter], ["Tickets", _signed(s.tickets)], ["Food", _signed(s.food)], ["Staff and power", _signed(-s.staff)],
		["Land tax and office", _signed(-s.upkeep)], ["Spent on building", _signed(-s.building)], ["Spent on land", _signed(-s.land)],
		["Busiest day", "%s, %d skiers" % [s.best_date, s.best_day]]])

func show_broke() -> void:
	hud.show_card("Out of money", ["The resort was in debt for %d days, so the bank closed it." % Balance.BROKE_DAYS], [["Start again", new_game]])

func show_menu() -> void:
	world.picked = {}
	hud.show_card("Menu", ["The game saves by itself."], [["New game", func() -> void:
		hud.show_card("Start over?", ["This erases your resort."], [["Start over", new_game], ["Keep playing", hud.close_card]])],
		["Save and quit", func() -> void:
			save()
			get_tree().quit()]])

func new_game() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	get_tree().reload_current_scene()

func _signed(n: int) -> String:
	return ("+" if n > 0 else "") + Resort.coins(n)

func _rating(r: String) -> String:
	return {"green": "Green circle", "blue": "Blue square", "black": "Black diamond"}[r]

func _surface(q: float) -> String:
	return "powder" if q > 0.85 else "good" if q > 0.55 else "worn" if q > 0.4 else "slushy or icy"

# ---------------------------------------------------------------- saving

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_var(resort.save())

func load_save() -> Dictionary:
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return {}
	var d: Variant = f.get_var()
	return d if d is Dictionary else {}

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and resort and not resort.over:
		save()
