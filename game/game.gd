class_name Game
extends Node2D
## Runs the clock and turns taps into building, buying and reading.

const TAP_SLOP := 6.0

@export var mountain: MountainView
@export var back_of_mountain: MountainView
@export var mountain_from_above: MountainView

var slot := SaveSlots.current()   ## which of the player's resorts this is
var resort: Resort
var crowd: Crowd
var world := WorldView.new()
var hud := GameHud.new()
var back := BackView.new()
var slopes := SlopeView.new()
var village := VillageView.new()
var park := ParkView.new()
var snowfall := Snowfall.new()
var evening := EventEvening.new()
var shows := EventShow.new()
var slide := AvalancheScene.new()
var speed := 1           ## the one picked. See pace()
var part := 0.0          ## how much of today has passed
var skipping := false
var _skip_winter := false  ## skipping to the end of winter, not to opening day
var tool := ""
var first := Vector2.INF
var plan := {}
var _stroke := PackedVector2Array()   ## a run as it is being drawn
var _bridging := false                ## the next point may be across hidden ground
var _drawing := false                 ## the button is down with a drawing tool
var _read_at := 0                     ## when the drawn run was last read, in ms
var _refresh_card := Callable()       ## redraws the open card when the day changes
var _press := Vector2.INF
var _drag := 0.0
var _save_soon := false
var _heard := -1         ## the last day skiers were asked for complaints
var _quiet := 0.0        ## seconds until the next complaint may show
var cant_open := false   ## this slot has a save that didn't load. Nothing is saved over it

func _ready() -> void:
	add_child(world)
	world.scene = slide
	add_child(slide)
	slide.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slide.finished.connect(_after_avalanche)
	add_child(hud)
	add_child(slopes)
	slopes.setup(self)
	add_child(back)
	back.setup(self)
	add_child(village)
	village.setup(self)
	add_child(park)
	park.setup(self)
	add_child(evening)
	evening.setup(self)
	add_child(snowfall)
	snowfall.setup(self)
	add_child(shows)
	hud.tool_picked.connect(_pick_from_bar)
	hud.build_pressed.connect(_toggle_build)
	hud.build.toggled.connect(func(_on: bool) -> void: _light_buttons())
	hud.done.pressed.connect(func() -> void: pick_tool(""))
	hud.speed_picked.connect(func(s: int) -> void:
		speed = s
		skipping = false
		_refresh_bar())
	hud.ratings_toggled.connect(func(on: bool) -> void:
		world.show_ratings = on
		world.redraw())
	hud.card_closed.connect(_card_closed)
	hud.finish.pressed.connect(func() -> void: resort.end_season())
	hud.skip.pressed.connect(func() -> void:
		if skipping:
			skipping = false
			_refresh_bar()
			return
		skipping = true
		_skip_winter = resort.in_season()
		speed = maxi(speed, 1)
		pick_tool(""))
	hud.money.pressed.connect(open_office.bind("Money"))
	hud.office_button.pressed.connect(open_office.bind("Overview"))
	hud.tool_hovered.connect(_show_facts)
	hud.sky.pressed.connect(show_forecast)
	hud.snow.pressed.connect(show_snow)
	hud.fame.pressed.connect(show_reputation)
	hud.village_pressed.connect(func() -> void:
		if park.is_open:
			park.leave()
		elif village.is_open or village.main_chalet():
			hud.build.close()
			village.toggle()
		else:
			hud.say("Build a chalet first. The village goes up around it."))
	hud.bottom_bar.resized.connect(_fit_camera)
	_fit_camera.call_deferred()
	hud.guests.pressed.connect(open_office.bind("Skiers"))
	hud.menu.pressed.connect(show_menu)
	hud.notices.pressed.connect(func(n: Dictionary) -> void:
		pick_tool("")
		show_complaint(n))
	hud.country_picker.picked.connect(_settle)
	hud.country_picker.resorts_pressed.connect(show_resorts)
	hud.loan.signed.connect(func(l: Dictionary) -> void:
		hud.say("The bank lent you %s coins at %s interest a year." % [Resort.coins(l.borrowed), LoanPanel.percent(l.rate)])
		_refresh_bar())
	# The arrow keys turn its pages, so they shouldn't scroll the mountain as well.
	hud.tutorial.visibility_changed.connect(func() -> void: get_viewport().get_camera_2d().set_process(not hud.tutorial.visible))
	hud.resorts.picked.connect(open_resort)
	hud.resorts.deleted.connect(delete_resort)
	hud.resorts.closed.connect(func() -> void:
		if cant_open:
			show_resorts.call_deferred()
		elif resort.over:
			show_broke())
	hud.speeds[1].button_pressed = true
	# What the resort played before this one had cut down is still standing here.
	LandCover.cleared = {}
	start(SaveSlots.read(slot))

func start(saved := {}) -> void:
	cant_open = true
	# The land has to be there before a save is read, because runs are measured on it.
	Terrain.use(saved.get("mountain", 0))
	resort = Resort.new(LandSource.new())
	cant_open = not resort.restore(saved) if saved else SaveSlots.is_used(slot)
	if saved.is_empty() or cant_open:
		Terrain.use(Terrain.new_mountain())
		resort = Resort.new(LandSource.new())
		resort.mountain = Terrain.mountain
	crowd = Crowd.new(resort)
	crowd.rebuild()
	resort.changed.connect(_changed)
	resort.cleared_tiles.connect(func(tiles: Array) -> void: _clear(tiles))
	resort.news.connect(hud.say)
	hud.office.resort = resort
	resort.day_ended.connect(func(_r: Dictionary) -> void: _day_turned = true)
	resort.season_ended.connect(show_season)
	resort.went_broke.connect(show_broke)
	for k: String in resort.events:
		resort.events[k].voted.connect(show_vote.bind(k))
	resort.winter_goals.offered.connect(_stop_for.bind("Goals"))
	resort.staff.threatened.connect(_strike_card.bind(true))
	resort.staff.walked_out.connect(_strike_card.bind(false))
	resort.avalanches.storm.connect(_storm_morning)
	resort.avalanches.slid.connect(_avalanche)
	resort.lift_care.broke.connect(_lift_broke)
	resort.bank.refused.connect(_bank_refused)
	_clear(resort.cleared.keys())
	_show_snow(true)
	world.setup(resort, crowd)
	village.people.clear()
	part = 0.0
	_watched = -1
	_heard = -1
	hud.notices.clear()
	_get_shows_ready()
	skipping = false
	pick_tool("land" if resort.plots.is_empty() else "")
	if cant_open:
		show_resorts()
	elif resort.over:
		show_broke()
	elif resort.notice:
		hud.show_card("What changed", [resort.notice])
	if resort.country == "" and not resort.over and not cant_open:
		hud.country_picker.ask(not resort.plots.is_empty(), _has_other_resorts())
	_changed()

func _settle(country: String) -> void:
	resort.settle(country)
	var welcome := hud.say.bind("Welcome to %s!" % Countries.in_sentence(country))
	if resort.plots.is_empty():
		hud.tutorial.closed.connect(welcome, CONNECT_ONE_SHOT)
		hud.tutorial.open(true)
	else:
		welcome.call()
	_changed()

## Lets the camera scroll far enough down to see the road above the bottom bar.
func _fit_camera() -> void:
	var cam := get_viewport().get_camera_2d() as MapCamera
	if cam:
		cam.covered_below = hud.bottom_bar.size.y
		cam.scroll_by(Vector2.ZERO)

func _clear(tiles: Array) -> void:
	var t: Array[Vector2i] = []
	t.assign(tiles)
	if mountain and t:
		mountain.set_cleared(t)
		back_of_mountain.set_cleared(t)
		mountain_from_above.set_cleared(t)

## Tells every view how white the ground is today.
func _show_snow(at_once := false) -> void:
	world.cover = resort.cover_by_height()
	if mountain:
		for side: MountainView in [mountain, back_of_mountain, mountain_from_above]:
			side.set_snow(world.cover, at_once)

func _changed() -> void:
	crowd.rebuild()
	_show_snow()
	world.redraw()
	_save_soon = true
	_refresh_bar()

# ---------------------------------------------------------------- clock

func _process(dt: float) -> void:
	if speed > 0 and not is_busy() and resort.bank.is_asking():
		_ask_for_loan()
	var busy := is_busy()
	world.no_go = ["" if plan else tool, first]
	if _drawing:
		_scroll_at_edge(dt)
		if world.draft.has("pen") and _stroke.size() > 2 and Time.get_ticks_msec() - _read_at >= 60:
			_read_drawn()
	resort.avalanches.cautious = skipping
	if not busy and speed > 0:
		var length := day_length()
		part += dt * (1 if is_skipping() else pace()) / length
		var steps := 0
		if resort.avalanches.due and part >= resort.avalanches.due.part and not skipping:
			resort.avalanches.let_go()
		while not _breaks_down() and part >= 1.0 and steps < 6:
			part -= 1.0
			steps += 1
			resort.next_day()
			_get_shows_ready()
			if big_day():
				# Even the fastest speed starts this day at the beginning.
				part = 0.0
				_refresh_bar()
				break
			if skipping and resort.in_season() != _skip_winter:
				skipping = false
				part = 0.0
				crowd.clear()
				_refresh_bar()
				if _skip_winter:
					break
				hud.say(("Opening early, on %s!" % resort.date_text() if resort.day_of_year() < Balance.SEASON_START else "Opening day!") if resort.today.get("open", false) else "The season has started. %s." % resort.today.get("why", ""))
				break
			if speed == 0 or resort.over or hud.office.visible or hud.storm.visible or slide.is_on or resort.bank.is_asking():
				break
		if _day_turned and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_day_turned = false
			if hud.card.visible and _refresh_card.is_valid():
				_refresh_card.call()
		crowd.step(minf(dt, 0.1) * sqrt(pace()), part)
		_play_show()
		_hear_complaints()
	elif slide.is_on:
		crowd.step(minf(dt, 0.1), part)
	_quiet -= dt
	_place_notices()
	_watch_patrol()
	if _save_soon and not busy:
		_save_soon = false
		save()
	_refresh_clock()

## Stops the day at the moment a lift breaks down, however fast the days go by.
func _breaks_down() -> bool:
	var at: float = resort.lift_care.due.get("part", INF)
	if part < at or resort.lift_care.break_down().is_empty():
		return false
	part = at
	return true

## Once a day skiers may say what bothers them. Nobody can read that while days are skipped.
func _hear_complaints() -> void:
	if skipping or _heard == resort.day or part < Balance.HEARD_AT or _quiet > 0.0:
		return
	_heard = resort.day
	var n := resort.complaints.hear()
	if n:
		hud.notices.show_notice(n)
		_quiet = Balance.NOTICE_GAP

## What is behind a notice, with a hint. The clock waits while it is open.
func show_complaint(n: Dictionary) -> void:
	var story: Dictionary = n.story
	var rows := [story.what]
	if n.lost:
		rows.append(["Happiness lost today", "-%d out of 100" % roundi(n.lost), Look.BAD])
	if n.bad and n.about != "strike":
		rows.append(n.detail)
	rows += story.rows + [{"hint": story.hint}]
	var buttons := []
	var show: Dictionary = story.show
	if show.has("item") and resort.find(show.item):
		var item := resort.find(show.item)
		buttons.append(["Show %s" % item.name, _visit.bind(item)])
	elif show.has("office"):
		buttons.append(["Open %s" % show.office, open_office.bind(show.office)])
	elif show.has("village") and village.main_chalet():
		buttons.append(["Show Village" if not village.is_open else "Show the shop", _visit_shop.bind(show.village)])
	buttons.append(["All complaints", open_office.bind("Skiers")])
	hud.show_card(ComplaintStory.TITLES[n.about], rows, buttons)
	_refresh_card = show_complaint.bind(n)

func _is_reading() -> bool:
	return hud.card.visible and _refresh_card.is_valid() and _refresh_card.get_method() == "show_complaint"

## Goes to something on the mountain, from wherever you are, and opens its card.
func _visit(item: Dictionary) -> void:
	hud.close_card()
	if village.is_open:
		await village.leave()
	elif park.is_open:
		await park.leave()
	var at: Vector2 = item.path[item.path.size() / 2] if item.has("path") else item.bottom.lerp(item.top, 0.25) if item.type == "lift" else item.at
	if world._out_of_sight("station", at):
		await back.turn(Vector2.INF)
		if world._out_of_sight("station", at):
			await back.rise()
	fly_to(at, 2.0)
	show_item(item)

## Goes to the village, and to the shop of this kind if there is one.
func _visit_shop(kind: String) -> void:
	hud.close_card()
	if park.is_open:
		await park.leave()
	if not village.is_open:
		await village.enter(village.main_chalet())
	for s in resort.shops:
		if s.kind == kind:
			show_item(s)
			return

## Under the view buttons, and beside a card when one is open.
func _place_notices() -> void:
	hud.notices.visible = not shows.is_on
	hud.notices.top = back.below()
	hud.notices.right = hud.root.size.x - hud.card.position.x + 8.0 if hud.card.visible else 12.0

## Time stands still while you build, read the office or the tutorial, or pick a country or a resort.
func is_busy() -> bool:
	return shows.is_on or slide.is_on or hud.storm.visible or hud.loan.visible or hud.country_picker.visible or hud.resorts.visible or hud.tutorial.visible or village.is_moving() or park.is_moving() or tool != "" or hud.build.visible or resort.plots.is_empty() or resort.over or hud.office.visible or _is_reading()

## The event whose first or last day is today, or null. Those days always pass at normal speed.
func big_day() -> Contest:
	var event := resort.event_on()
	return event if event and event.big_day() else null

## How fast time passes: the speed picked, but never faster than normal on an event's big days.
func pace() -> int:
	return mini(speed, 1) if big_day() else speed

## Skipping waits for an event's big days too, and then goes on.
func is_skipping() -> bool:
	return skipping and not big_day()

## Paints the scenes of an event you will host, long before they are needed.
func _get_shows_ready() -> void:
	for key: String in resort.events:
		if resort.events[key].is_host():
			shows.prepare(key)

## The opening and the final of an event, each on its own day.
func _play_show() -> void:
	var event := big_day()
	if not event or _watched == resort.day:
		return
	var which := int(event.big_day() == "final")
	if part >= EventEvening.SHOW_AT[event.key][which]:
		_watched = resort.day
		shows.play(event.key, which, resort.year(), event.seen[which])
		event.seen[which] = true

## Whether the village or a park fills the screen, instead of the mountain.
func is_inside() -> bool:
	return village.is_open or park.is_open

func day_length() -> float:
	if big_day():
		return Balance.EVENT_DAY_SECONDS
	if skipping:
		return 0.03
	if not resort.in_season():
		return Balance.SUMMER_DAY_SECONDS
	return Balance.SKI_DAY_SECONDS if resort.today.get("open", false) else Balance.SUMMER_DAY_SECONDS * 2.0

func _refresh_clock() -> void:
	var text := "Year %d   %s" % [resort.year(), resort.date_text()]
	if resort.in_season():
		text += " " + ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][resort.weekday()]
	if (tool != "" or hud.build.visible) and not resort.plots.is_empty():
		text += "\nPaused while you build"
	elif speed == 0 or hud.office.visible or _is_reading():
		text += "\nPaused"
	elif resort.in_season():
		var on := resort.event_on()
		text += "\n" + on.spec.short if on else "\nSpring skiing" if resort.can_end_season() else "\nWinter season"
	else:
		text += "\n%d days to opening" % resort.days_to_opening()
	hud.date.text = text
	hud.speeds[pace()].button_pressed = true
	for s: int in [2, 4, 8]:
		hud.speeds[s].disabled = big_day() != null

func _refresh_bar() -> void:
	var w := resort.weather.today()
	hud.money.text = "%s coins" % Resort.coins(resort.cash)
	hud.money.add_theme_color_override("font_color", Look.BAD if resort.cash < 0 else Look.INK)
	hud.sky.text = "%d°F  %s" % [w.temp, _sky(w)]
	hud.snow.visible = not resort.runs.is_empty()
	hud.snow.text = "Snow: %s" % Balance.feet(resort.average_snow())
	hud.fame.visible = not resort.plots.is_empty()
	hud.fame.text = "Reputation: %d" % roundi(resort.buzz)
	hud.guests.visible = resort.in_season()
	hud.guests.text = "%s skiers" % Resort.coins(resort.today.get("visitors", 0)) if resort.today.get("open", false) else "Closed today"
	hud.hint.text = next_step()
	hud.hint.visible = hud.hint.text != ""
	hud.skip.visible = (skipping or not big_day()) and tool == "" and not resort.over and not resort.plots.is_empty()
	hud.skip.text = "Stop" if skipping else "Skip to end of winter" if resort.in_season() else "Skip to opening day"
	hud.finish.visible = hud.skip.visible and not skipping and resort.can_end_season()
	hud.done.visible = tool != "" and not resort.plots.is_empty()
	hud.hint_box.visible = hud.hint.text != "" or hud.skip.visible or hud.done.visible
	hud.hint_box.reset_size()

## Inches at the bottom, and at the top of the highest lift when that is much more.
func _snowfall(w: Dictionary) -> String:
	var top: float = Resort.falls_at(resort.top_height(), w).snow
	return "%d to %d in" % [roundi(w.snow), roundi(top)] if top >= w.snow * 1.25 and roundi(top) > roundi(w.snow) else "%d in" % roundi(w.snow)

func _sky(w: Dictionary) -> String:
	if w.snow >= 8:
		return "Big storm, " + _snowfall(w)
	if w.snow >= 0.5:
		return "Snow, " + _snowfall(w)
	if w.rain > 0.0 and Resort.falls_at(resort.top_height(), w).snow >= 1.0:
		return "Rain, snow up high"
	if w.rain > 0.0:
		return "Rain"
	return "Windy" if w.wind > 30 else "Clear"

## One line on how the tool in hand works, or on what is going on. It never says what to build.
func next_step() -> String:
	if resort.over:
		return "The resort has closed."
	if resort.plots.is_empty():
		return "Buy your first plot of land. Tap one to see what it's like."
	if tool in ["tow", "double"] and first != Vector2.INF and not plan:
		return "Start set. Now click where the lift ends. You can change the view first."
	if tool == "run" and _stroke.size() > 1:
		return "Press on the gold dot to carry on. You can change the view first."
	if tool == "run":
		return "Press and drag to draw a run. Downhill is toward you here too." if Terrain.from_behind else "Press and drag to draw a run. Curves are fine. Start near the top of a lift."
	if tool in ["tow", "double"]:
		var spec: Dictionary = Balance.LIFTS[tool]
		return "Drag from the bottom of the lift to the top. %s coins a foot, up to %s ft." % [spec.per_ft, Resort.coins(spec.max_ft)]
	if tool == "snowmaker":
		return "Tap beside a run. The yellow circle is the part it covers, so long runs need several."
	if tool == "hut":
		return "Tap a spot beside a run, at least %d ft above the valley floor." % Balance.HUT_HEIGHT
	if tool in ["chalet", "parking"]:
		return "Tap flat ground near your lift."
	if tool == "park":
		return "Tap a slope to put the park there, next to a trail. A gold end already meets one."
	if big_day() and tool == "":
		return "%s day of the %s. Today can't be sped up." % ["First" if big_day().big_day() == "opening" else "Final", big_day().spec.name]
	if village.is_open:
		return village.next_step()
	if park.is_open:
		return park.next_step()
	if tool == "land":
		return "Tap a plot to buy it or sell it."
	if resort.bank.is_refusing():
		return "The bank won't lend you more. " + ("Get above 0 coins within %d ski days, or it closes the resort." % (Balance.BROKE_DAYS - resort.broke_days))
	for k: String in resort.staff.crews:
		if resort.staff.crews[k].notice or resort.staff.on_strike(k):
			return "%s %s %s. Open the Office and press Crews." % [Balance.CREWS[k].name, "will strike from" if resort.staff.crews[k].notice else "is on strike until", resort.date_text(resort.staff.crews[k].notice + resort.staff.crews[k].strike)]
	if resort.in_season() and resort.today.get("open", false):
		return _patrol_news()
	if resort.in_season():
		return resort.today.get("why", "")
	if resort.winter_goals.can_pick():
		return "Open the Office and press Goals to pick a goal for this winter."
	# What to build is up to the player, so a resort with parts missing gets no advice, only the outlook.
	var is_ready := resort.all_of("lift") and resort.all_of("run") and resort.all_of("building").any(func(b: Dictionary) -> bool: return b.kind == "chalet")
	var passes := resort.passes
	if is_ready and passes.can_start() and not passes.every_spring and (resort.day_of_year() > Balance.SEASON_END or resort.day_of_year() < 45):
		return "Open the Office and press Tickets to sell season passes for next winter."
	var worn := resort.lift_care.waiting().filter(func(l: Dictionary) -> bool: return resort.lift_care.condition(l) < Balance.LIFT_SOUND)
	if worn:
		return "%s a repair before winter. Click %s." % [("%s needs" % worn[0].name) if worn.size() == 1 else "%d lifts need" % worn.size(), "it" if worn.size() == 1 else "one, or open the Office and press Lifts"]
	var spent := resort.lift_care.worn_out()
	if spent:
		return "%s worn out, and repairs won't help any more. Upgrade or rebuild %s." % [("%s is" % spent[0].name) if spent.size() == 1 else "%d lifts are" % spent.size(), "it" if spent.size() == 1 else "them"]
	if resort.weather.outlook:
		return ("Ready for winter. " if is_ready else "") + "The snow outlook: %s." % Balance.OUTLOOKS[resort.weather.outlook].to_lower()
	return "Ready for winter." if is_ready else ""

## What patrol is busy with, in one line.
func _patrol_news() -> String:
	var a := resort.avalanches
	var waiting := a.count("clear")
	if waiting and resort.net.is_early(part):
		return "Patrol is clearing %d run%s. %s late this morning." % [waiting, "" if waiting == 1 else "s", "It opens" if waiting == 1 else "They open"]
	var shut := a.count("closed")
	return "%d run%s closed because of avalanche danger." % [shut, " is" if shut == 1 else "s are"] if shut else _lift_news()

## Lifts that have broken down, or are close to it.
func _lift_news() -> String:
	var care := resort.lift_care
	var down := resort.lifts.filter(func(l: Dictionary) -> bool: return care.is_broken(l.id))
	if down:
		return "%s broken down. Click %s to see the repairs." % [("%s has" % down[0].name) if down.size() == 1 else "%d lifts have" % down.size(), "it" if down.size() == 1 else "one"]
	var shaky := care.waiting().filter(func(l: Dictionary) -> bool: return care.condition(l) < Balance.LIFT_WARNS)
	if shaky:
		return "%s could break down. Click %s to repair it." % [shaky[0].name if shaky.size() == 1 else "%d worn lifts" % shaky.size(), "it" if shaky.size() == 1 else "one"]
	return ""

# ---------------------------------------------------------------- input

## While the button is down, drawing keeps going even over the menus.
func _input(e: InputEvent) -> void:
	if _drawing and (e is InputEventMouseMotion or e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) and _draw_input(e):
		get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if shows.is_on or hud.country_picker.visible or hud.resorts.visible or hud.tutorial.visible or hud.storm.visible or hud.loan.visible:
		return
	if tool in ["run", "tow", "double"] and _draw_input(e):
		# Otherwise the camera would scroll as well.
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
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
				if tool == "" and not hud.build.visible and not hud.card.visible and not hud.office.visible:
					if village.is_open:
						village.leave()
					elif park.is_open:
						park.leave()
					else:
						back.turn(Vector2.INF)
				pick_tool("")
				hud.close_card()
				hud.office.close()
			KEY_SPACE:
				speed = 0 if speed else 1

func _picture(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p

func pick_tool(t: String) -> void:
	tool = "" if t == tool and not resort.plots.is_empty() else t
	first = Vector2.INF
	village.moving = {}
	park.moving = {}
	_forget_drawing()
	plan = {}
	world.draft = {}
	world.picked = {}
	hud.office.close()
	world.show_land = tool == "land"
	world.show_circles = tool == "snowmaker"
	world.show_falls = tool in ["run", "tow", "double"]
	hud.card.visible = false
	hud.build.close()
	_light_buttons()
	world.redraw()
	_refresh_bar()

## Land and Build are gold while you use them.
func _light_buttons() -> void:
	hud.land.set_pressed_no_signal(tool == "land")
	hud.build_button.set_pressed_no_signal(hud.build.visible or tool not in ["", "land"])

## Opens the list of what you can build here, or puts it away.
func _toggle_build() -> void:
	var was: bool = hud.build.visible
	if resort.plots.is_empty():
		_light_buttons()
		hud.say("Buy some land first, so you have a place to build.")
		return
	pick_tool("")
	if not was:
		hud.open_build("village" if village.is_open else "park" if park.is_open else "mountain", resort.cash, village.main_chalet().size() > 0, park.park if park.is_open else {})

## Something was picked in the bar or the build list. A shop takes you to the village first.
func _pick_from_bar(t: String) -> void:
	if Balance.SHOPS.has(t) and not village.is_open:
		hud.build.close()
		await village.enter(village.main_chalet())
		if not village.is_open or tool != "":
			return
	pick_tool(t)

func hover(at: Vector2) -> void:
	if tool == "" or plan:
		return
	var p := Terrain.to_world(at)
	if p == Vector2.INF:
		return
	if tool == "land":
		var plot := Land.at_world(p)
		if plot != world.hover_plot:
			world.hover_plot = plot
			world.redraw()
	elif tool in ["chalet", "parking", "hut", "snowmaker"]:
		var b := resort.plan_snowmaker(p) if tool == "snowmaker" else resort.plan_building(tool, p)
		world.draft = {"item": b.item, "ok": b.ok} if b.has("item") else {"pts": [p], "ok": false}
		if tool != "snowmaker" and not b.ok:
			hud.show_tip(_brief(b.why), get_viewport().get_mouse_position(), Look.BAD)
		else:
			hud.tip.visible = false
	elif tool == "park":
		var b := resort.plan_park(p, true)
		world.draft = {"item": b.item, "ok": b.ok, "joins": b.joins}
		if b.why:
			hud.show_tip(_brief(b.why), get_viewport().get_mouse_position(), Look.BAD)
		else:
			hud.tip.visible = false

# ---------------------------------------------------------------- drawing runs and lifts

## True when the event was part of drawing, so nothing else should use it.
func _draw_input(e: InputEvent) -> bool:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_pen_down(e.position)
		elif _drawing:
			_pen_up(e.position)
		return true
	if e is InputEventMouseMotion and not e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		if _drawing:
			_drag = maxf(_drag, _press.distance_to(e.position))
			_pen_move(e.position)
		elif not plan:
			_aim(e.position)
		return true
	# One finger draws, a second one still scrolls.
	return _drawing and (e is InputEventScreenTouch or e is InputEventScreenDrag) and e.index == 0

func _pen_down(at: Vector2) -> void:
	var p := Terrain.to_world(_picture(at))
	if p == Vector2.INF:
		return
	if not resort.owns(p):
		hud.say("That isn't your land. Buy it first with the Buy land button.")
		return
	# Pressing on the loose end of a drawn run carries on from there.
	var carry := tool == "run" and _stroke.size() > 1 and world.nearest_seen(_stroke[-1]).distance_to(_picture(at)) < 30.0 / world.zoom
	var why := "" if carry or tool != "run" and first != Vector2.INF and not plan else resort.start_blocked(tool, _snapped(p))
	if why:
		hud.say(why)
		return
	_press = at
	_pen_spot = at
	_drag = 0.0
	_drawing = true
	hud.card.visible = false
	if tool == "run":
		_bridging = carry
		plan = {}
		if not carry:
			_stroke = PackedVector2Array([resort.snap_run_end(p)])
			world.draft = {"pts": [_stroke[0]], "ok": true}
	elif first == Vector2.INF or plan:
		plan = {}
		first = p
		world.draft = {"pts": [first], "ok": true}
		_refresh_bar()
	else:
		# A finger doesn't hover, so the lift stretches to it here.
		_stretch_lift(p, at)

func _pen_move(at: Vector2) -> void:
	_pen_spot = at
	var p := Terrain.to_world(_picture(at))
	if p == Vector2.INF:
		return
	if tool != "run":
		_stretch_lift(p, at)
		return
	if _stroke[-1].distance_to(p) < 5.0:
		return
	# Carrying on from the other side may have to cross a strip neither view shows well.
	if not _bridging and _drops_out_of_sight(_stroke[-1], p):
		# Without this the line would leap from the ridge to the next slope you can see.
		back.hidden_edge = Vector2.INF if Terrain.from_behind else _stroke[-1]
		hud.show_tip("The ground is hidden past here.\n" + _other_side(), at, Look.GOLD)
		return
	back.hidden_edge = Vector2.INF
	_bridging = false
	_stroke.append(p)
	_pen_at = at
	if Time.get_ticks_msec() - _read_at < 60 or _stroke.size() < 3:
		var pen: PackedVector2Array = world.draft.get("pen", PackedVector2Array([_stroke[-2]]))
		pen.append(p)
		world.draft.pen = pen
	else:
		_read_drawn()

## True if a line would cross hidden ground that the other side shows.
func _drops_out_of_sight(a: Vector2, b: Vector2) -> bool:
	return Terrain.hidden_between(a, b) >= 40.0 and maxf(a.y, b.y) > BackSide.start_y(b.x)

func _other_side() -> String:
	return "Let go and press Back to front view." if Terrain.from_behind else "Let go and press Show back runs."

## Where the half-drawn run or lift got to, or Vector2.INF.
func loose_end() -> Vector2:
	if tool == "run" and _stroke.size() > 1:
		return _stroke[-1]
	return first if tool in ["tow", "double"] else Vector2.INF

func is_drawing() -> bool:
	return _drawing

## The mountain is now seen from the other side. A half-drawn run or lift stays,
## so you can draw to a ridge, turn, and carry on.
func view_turned() -> void:
	world.turned()
	if world.draft.has("trace"):
		world.draft.trace = world.path_of(world.draft.item)
	_refresh_bar()

## Works out the slope, length and price of the run so far.
func _read_drawn() -> void:
	_read_at = Time.get_ticks_msec()
	var at := _pen_at
	var look := resort.plan_run(_stroke, true)
	if look.has("item"):
		_show_drawn(look)
		var item: Dictionary = look.item
		var tone := Look.BAD if look.why else Look.GOLD if look.uphill else Color.WHITE
		var note: String = "\nCan't be built. " + _brief(look.why) if look.why else ""
		if look.uphill and not look.why:
			note = "\nRed is uphill. Still fine to build:\nskiers can coast up %d ft in all, and this is %d." % [look.uphill_limit, look.uphill]
		hud.show_tip("%s ft   %s\n%s\n%s coins\nOpens with %s of snow%s" % [Resort.coins(item.length_ft), _rating(item.rating), RunShape.rating_note(item), Resort.coins(look.cost), Balance.feet(item.needs), note], at, tone)

func _pen_up(at: Vector2) -> void:
	_drawing = false
	_press = Vector2.INF
	hud.tip.visible = false
	_refresh_bar.call_deferred()
	if tool == "run":
		var edge := back.hidden_edge
		if _stroke.size() < 3:
			if not world.draft.has("item"):
				hud.say("Press and drag to draw the run.")
				_forget_drawing()
				world.draft = {}
		else:
			plan = resort.plan_run(_stroke)
			_show_plan()
		if edge != Vector2.INF and not plan:
			# Only a stub was drawn before the ridge, so point to the other side instead.
			back.hidden_edge = edge
			_stroke = PackedVector2Array()
			world.draft = {}
			hud.say("The ground behind this ridge is hidden. Press Show back runs to draw there.")
	elif world.draft.get("pts", []).size() == 2 and (_drag >= TAP_SLOP or _picked_first(at)):
		_finish_lift()

## A second tap ends a lift that was started with a first tap.
func _picked_first(at: Vector2) -> bool:
	return Terrain.to_picture(first).distance_to(_picture(at)) > 12.0 / world.zoom

func _finish_lift() -> void:
	plan = resort.plan_lift(tool, first, world.draft.pts[1])
	_show_plan()
	if not plan:
		first = Vector2.INF
		world.draft = {}

## Before the button goes down: show where a run would start, or stretch a lift begun with a tap.
func _aim(at: Vector2) -> void:
	var p := Terrain.to_world(_picture(at))
	if p == Vector2.INF:
		return
	if first != Vector2.INF:
		_stretch_lift(p, at)
	else:
		var why := resort.start_blocked(tool, _snapped(p))
		world.draft = {"pts": [_snapped(p)], "ok": resort.owns(p) and not why}
		if why:
			hud.show_tip(_brief(why), at, Look.BAD)
		else:
			hud.tip.visible = false

## The line stops growing at the longest that lift can be.
func _stretch_lift(p: Vector2, at: Vector2) -> void:
	if not _picked_first(at):
		world.draft = {"pts": [first], "ok": true}
		hud.tip.visible = false
		return
	var spec: Dictionary = Balance.LIFTS[tool]
	var most: float = spec.max_ft / Balance.FT_PER_PX
	var at_limit := first.distance_to(p) >= most
	if at_limit:
		p = first + (p - first).limit_length(most - 0.05)
	var ft: int = spec.max_ft if at_limit else roundi(first.distance_to(p) * Balance.FT_PER_PX)
	var look := resort.plan_lift(tool, first, p, true)
	world.draft = {"pts": [first, p], "ok": look.ok}
	var text := "%s of %s ft" % [Resort.coins(ft), Resort.coins(spec.max_ft)]
	if at_limit:
		text += "   Longest it can be"
	elif ft > spec.max_ft * 0.85:
		text += "   Nearly at the limit"
	if look.has("cost"):
		text += "\n%s coins" % Resort.coins(look.cost)
	if look.why:
		text += "\n" + _brief(look.why)
	hud.show_tip(text, at, Look.BAD if look.why else Look.GOLD if ft > spec.max_ft * 0.85 else Color.WHITE)

func _brief(why: String) -> String:
	return why.replace(". ", ".\n")

func _show_drawn(look: Dictionary) -> void:
	world.draft = {"item": look.item, "ok": look.ok, "marks": look.marks, "trace": world.path_of(look.item)}
	if not _drawing and _stroke.size() > 1:
		world.draft.end = _stroke[-1]

func _forget_drawing() -> void:
	_drawing = false
	back.hidden_edge = Vector2.INF
	_stroke = PackedVector2Array()
	hud.tip.visible = false

## Drawing towards the edge of the screen scrolls the map along.
func _scroll_at_edge(dt: float) -> void:
	var at := _pen_spot     # Not the mouse: a finger doesn't move it.
	var size := get_viewport_rect().size
	var push := Vector2(float(at.x < 40) - float(at.x > size.x - 40), float(at.y < 100) - float(at.y > size.y - 90))
	if push and _drag > 40.0:
		(get_viewport().get_camera_2d() as MapCamera).scroll_by(push * 420.0 * dt)
		_pen_move(at)

## Glides the camera to a spot on the ground.
func fly_to(p: Vector2, zoom: float) -> void:
	var cam := get_viewport().get_camera_2d()
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(cam, "position", Terrain.to_picture(p), 0.9)
	t.tween_property(cam, "zoom", Vector2.ONE * zoom, 0.9)

func _snapped(p: Vector2) -> Vector2:
	return resort.snap_run_end(p) if tool == "run" else p

func tap(at: Vector2) -> void:
	if hud.build.visible:
		hud.build.close()
		return
	if slide.is_on:
		return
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
	if tool == "land":
		show_plot(Land.at_world(p))
	else:
		hud.tip.visible = false
		plan = resort.plan_park(p) if tool == "park" else resort.plan_snowmaker(p) if tool == "snowmaker" else resort.plan_building(tool, p)
		_show_plan()

var _day_turned := false
var _slid := {}                 ## what the last avalanche did
var _watched := -1              ## the day whose event scene has been played
var _pen_at := Vector2.ZERO
var _pen_spot := Vector2.ZERO   ## where the pointer or finger is while drawing

func _show_plan() -> void:
	if not plan.has("item"):
		hud.say(plan.why)
		plan = {}
		_forget_drawing()
		if tool in ["chalet", "parking", "hut", "snowmaker"]:
			world.draft = {}
		return
	var item: Dictionary = plan.item
	world.draft = {"item": item, "ok": plan.ok}
	var rows := []
	match "park" if Resort.is_park(item) else item.type:
		"park":
			world.draft.joins = plan.joins
			rows.append(["Slope", "%d ft down over %s ft" % [item.drop_ft, Resort.coins(item.length_ft)]])
			rows.append(["Opens with", "%s of snow" % Balance.feet(item.needs)])
			rows.append(["Running cost", "%d a day, plus its features" % (Balance.PARK_LEVELS[0].daily + Balance.RUN_CARE.normal.cost)])
			rows.append(_link_text(plan.joins))
		"run":
			_show_drawn(plan)
			rows.append(["Rating", _rating(item.rating)])
			rows.append_array(RunShape.rating_rows(item))
			var easier := RunShape.why_easier(resort.terrain, item)
			if easier:
				rows.append(easier)
			rows.append(["Length", "%s ft" % Resort.coins(item.length_ft)])
			rows.append(["Opens with", "%s of snow%s" % [Balance.feet(item.needs), ", rocky ground" if item.rocky >= Balance.PART_ROCKY else ""]])
			if plan.uphill and plan.ok:
				rows.append(["Uphill (red)", "%d of %d ft allowed" % [plan.uphill, plan.uphill_limit]])
			if plan.joins.top and plan.joins.bottom:
				rows.append("Starts at %s, ends at %s." % [plan.joins.top, plan.joins.bottom])
			elif plan.joins.top:
				rows.append("The bottom doesn't reach a lift or another run yet, so skiers would be stuck.")
			else:
				rows.append("The top doesn't touch a lift or another run yet, so nobody can get to it.")
		"lift":
			world.draft.pts = [item.bottom, item.top]
			rows.append(["Length", "%s ft, climbs %d ft" % [Resort.coins(item.length_ft), item.drop_ft]])
			rows.append(["Carries", "%s riders an hour" % Resort.coins(Balance.LIFTS[item.kind].per_hour)])
			rows.append(["Running cost", "%d a day" % Balance.LIFTS[item.kind].daily])
			if not resort.buildings_near(item.bottom):
				rows.append("Too far to walk from a chalet, so it can only open once another open lift gets skiers here, by dropping them off nearby or with a run down to it.")
		"building":
			rows.append(["Running cost", "%d a day" % Balance.BUILDINGS[item.kind].daily])
			if item.kind == "chalet":
				var near := resort.lifts_near(item.at)
				rows.append("Skiers can walk to %s." % ", ".join(near) if near else "No lift starts within %s ft, so skiers here have nothing to walk to." % Resort.coins(int(Balance.WALK * Balance.FT_PER_PX)))
			if item.kind == "hut" or item.kind == "chalet" and resort.is_up_high(item.at):
				rows.append(["Keeps warm", _warmth(item)])
				rows.append(resort.warm_text())
		"snowmaker":
			rows.append(["Covers part of", ", ".join(plan.runs)])
			rows.append(["Running cost", "%d a night it runs" % Balance.SNOWMAKER.nightly])
	rows.append(["Cost", "%s coins" % Resort.coins(plan.cost), Look.INK if plan.ok else Look.BAD])
	rows.append(["Work takes", "%d days, starting tomorrow" % plan.days])
	if plan.closes:
		var names: Array = plan.closes.map(func(i: Dictionary) -> String: return i.name)
		rows.append("Closed while you build: %s." % ", ".join(names))
	if not plan.ok:
		rows.append(plan.why)
	var buttons := []
	if item.type == "run" and not Resort.is_park(item):
		buttons.append(["Draw again", func() -> void:
			hud.close_card()])
	buttons.append(["Build", _build, not plan.ok])
	var details: Array = plan.lines.map(func(l: Array) -> Array: return [l[0], Resort.coins(l[1])])
	_refresh_card = Callable()
	hud.show_card(item.name, rows, buttons, details)

func _build() -> void:
	var why := resort.build(plan)
	if why:
		hud.say(why)
		return
	hud.say("%s: work starts tomorrow. Click it to finish right away." % plan.item.name)
	pick_tool("")

func _card_closed() -> void:
	plan = {}
	village.moving = {}
	park.moving = {}
	_forget_drawing()
	first = Vector2.INF
	world.draft = {}
	world.picked = {}
	world.redraw()

# ---------------------------------------------------------------- cards

func show_plot(plot: Vector2i) -> void:
	_refresh_card = Callable()
	if not Land.exists(plot):
		return
	world.picked = {"plot": plot}
	world.redraw()
	var s := resort.survey(plot)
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
		var price := resort.land_price(plot)
		if not why and price > resort.cash:
			why = "You are %s coins short." % Resort.coins(price - resort.cash)
		rows.append(["The ground itself", Resort.coins(s.ground)])
		if s.height > 1.0:
			rows.append(["Higher up the mountain", "x %.1f" % s.height])
		if resort.land_demand() > 1.0:
			rows.append(["Your resort's success", "x %.2f" % resort.land_demand()])
		rows.append(["Price", "%s coins" % Resort.coins(price)])
		if resort.land_demand() > 1.0:
			rows.append("Owners ask more as you buy more land and earn more in winter.")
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

## Price, limits and running cost, before you commit to a tool.
func _show_facts(t: String) -> void:
	if t == "":
		hud.facts.visible = false
		return
	if Balance.SHOPS.has(t):
		village.show_facts(t)
		return
	if Balance.FEATURES.has(t):
		park.show_facts(t)
		return
	match t:
		"park":
			var spec: Dictionary = Balance.PARK_LEVELS[0]
			hud.show_facts(t, "Terrain park", [["Price", "%s plus clearing" % Resort.coins(spec.cost)], ["Size", "%s by %d ft" % [Resort.coins(int(Balance.PARK.length * Balance.FT_PER_PX)), Balance.PARK.half_width * 2.0 * Balance.FT_PER_PX]],
				["Slope", "%d%% to %d%%" % [roundi(Balance.PARK.least_slope * 100), roundi(Balance.PARK.most_slope * 100)]], ["Running cost", "%d a day" % (spec.daily + Balance.RUN_CARE.normal.cost)], ["Takes", "%d days to build" % spec.days],
				"Jumps and rails for riders. Link its top and bottom to your trails, then go inside to fill it. Upgrades unlock bigger features."])
		"snowmaker":
			var spec: Dictionary = Balance.SNOWMAKER
			hud.show_facts(t, "Snowmaker", [["Price", "%s coins" % Resort.coins(spec.cost)], ["Covers", "%d ft each way, yellow circle" % (spec.radius * Balance.FT_PER_PX)], ["Running cost", "%d a night it runs" % spec.nightly],
				["Needs", "%d°F wet bulb or colder" % spec.warmest], ["Works best at", "%d°F or colder" % spec.best], ["Takes", "%d days to install" % spec.days],
				"Wet bulb is temperature and dryness together. Dry air can make snow at 35°F, damp air can't at 32°F."])
		"land":
			hud.show_facts(t, "Land", [["Price", "Set by slope, height and boulders"], ["Land tax", "%d a day per plot" % Balance.LAND_DAILY], ["Sells back at", "90%"],
				"Your first plot has to touch the valley road. After that, buy next to land you own."])
		"run":
			hud.show_facts(t, "Run", [["Price", "about %d a foot, %d through forest" % [BuildPanel.run_foot(0.0), BuildPanel.run_foot(0.85)]], ["Boulders", "%s extra for each one" % Resort.coins(Balance.BOULDER_COST)], ["Snow to open", "1.5 ft, up to 5.5 if steep and rocky"],
				["Length", "No limit"], ["Running cost", "%d a day" % Balance.RUN_CARE.normal.cost], "Has to go downhill and stay on your land."])
		"tow", "double":
			var spec: Dictionary = Balance.LIFTS[t]
			hud.show_facts(t, spec.name, [["Price", "%s + %d a foot" % [Resort.coins(spec.base), spec.per_ft]],
				["Length", "%s to %s ft" % [Resort.coins(spec.min_ft), Resort.coins(spec.max_ft)]],
				["Steepest ground", "%d%%" % roundi(spec.max_slope * 100) if spec.max_slope < 2 else "Any"],
				["Carries", "%s riders an hour" % Resort.coins(spec.per_hour)], ["Running cost", "%s a day" % Resort.coins(spec.daily)],
				["Closes in wind over", "%d mph" % spec.wind if spec.wind < 900 else "Never"], ["Takes", "%d days to build" % spec.days]])
		_:
			var spec: Dictionary = Balance.BUILDINGS[t]
			hud.show_facts(t, spec.name, [["Price", "%s plus clearing" % Resort.coins(spec.cost)],
				["Seats", "%d, filled about twice a day" % spec.seats] if t == "chalet" else ["Keeps warm", "%d acres of runs" % spec.warms] if t == "hut" else ["Room for", "%d skiers a day" % spec.skiers],
				["Size", "%d by %d ft" % [spec.size.x * 80, spec.size.y * 80]], ["Steepest ground", "%d%%" % roundi(spec.get("steepest", Balance.BUILD_STEEPEST) * 100)],
				["Running cost", "%d a day" % spec.daily], ["Takes", "%d days to build" % spec.days]] + _hut_facts(t))

func _hut_facts(t: String) -> Array:
	if t == "hut":
		return ["Skiers on a big mountain get cold and upset without enough of these. Goes beside a run, at least %d ft above the valley floor. Chalets up there count too." % Balance.HUT_HEIGHT]
	if t == "chalet":
		return ["Beside a run and at least %d ft above the valley floor, it also keeps %d acres of skiers warm." % [Balance.HUT_HEIGHT, Balance.BUILDINGS.chalet.warms]]
	return []

func open_office(tab: String) -> void:
	var again: bool = hud.office.visible and hud.office.tab == tab
	pick_tool("land" if resort.plots.is_empty() else "")
	hud.close_card()
	if not again:
		hud.office.open(tab)

func show_item(item: Dictionary) -> void:
	world.picked = {"item": item}
	world.redraw()
	for p in resort.projects:
		if p.item == item:
			_refresh_card = show_item.bind(item)
			_show_project(p)
			return
	if resort.find(item.id).is_empty():
		hud.close_card()
		return
	if item.type == "shop":
		village.show_shop(item)
		_refresh_card = show_item.bind(item)
		return
	if item.type == "feature":
		park.show_feature(item)
		return
	var rows := []
	var details := []
	var buttons := []
	var open: bool = resort.in_season() and (item.type == "building" and resort.today.get("open", false) or resort.net.is_open(item.id))
	var t: Dictionary = resort.today.get("items", {}).get(item.id, {}) if open else {}
	var s: Dictionary = (resort.season if resort.season.days_open or not resort.last_season else resort.last_season).items.get(item.id, {})
	var job := resort.avalanches.job_on(item.id)
	var care := resort.lift_care.job_on(item.id) if item.type == "lift" else {}
	# Work under way shows all year, everything else only matters in winter.
	if job or care:
		var days: int = job.days_left if job else care.days_left
		var broken: bool = care.get("kind", "") == "broken"
		rows.append(["Now", "Buried by an avalanche" if job.get("kind", "") == "dig" else "Hit by an avalanche" if job else "Broken down" if broken else "Being repaired", Look.BAD if job or broken else Look.INK])
		rows.append(["Runs again in" if broken and not care.get("full", false) else "Done in", "%d day%s" % [days, "" if days == 1 else "s"]])
	elif item.type in ["run", "lift"] and resort.in_season():
		var trouble: String = resort.net.problems.get(item.id, "")
		rows.append(["Today", trouble if trouble else "Open", Look.BAD if trouble else Look.GOOD])
	if job:
		var price := resort.avalanches.rush_price(job)
		rows.append(["Finish it now", Balance.tokens(price), Look.INK if price <= resort.tokens else Look.BAD])
		buttons.append(["Finish now", func() -> void:
			var why := resort.avalanches.rush(job)
			if why:
				hud.say(why)
			show_item(item)])
	if care:
		_repair_rows(item, care, rows, buttons)
	var set_to := func(key: String, value: Variant) -> void:
		resort.adjust(item, key, value)
		show_item(item)
	match item.get("kind", "run"):
		"park":
			rows.append(["Level", "%s, %d of %d" % [Balance.PARK_LEVELS[item.level].name, item.level + 1, Balance.PARK_LEVELS.size()]])
			rows.append(["Park rating", "%d out of 100" % roundi(Resort.park_rating(item))])
			rows.append(["Features", _count_features(item)])
			var joins := resort._run_joins(item.path, item)
			if not (joins.top and joins.bottom):
				rows.append(_link_text(joins))
			rows.append(["Snow", "%s, opens with %s" % [Balance.feet(item.depth), Balance.feet(item.needs)], Look.BAD if item.depth < item.needs else Look.INK])
			if t:
				rows.append(["Riders today", Resort.coins(t.skiers)])
			rows.append(_choice("Care", Balance.RUN_CARE, item.care, func(v: String) -> void: set_to.call("care", v)))
			rows.append(["Costs", "%s a day" % Resort.coins(SkiDay.run_cost(item))])
			var all := resort.parks_rating() / 100.0
			if all > 0.0:
				rows.append("Your parks bring in %s%% more skiers and add %s to happiness." % [String.num(Balance.PARK_PULL * all * 100.0, 1), String.num(Balance.PARK_CHARM * all, 1)])
			details = [["Steepest part", "%d%%" % (item.steepest * 100)], ["Length", "%s ft" % Resort.coins(item.length_ft)],
				["Snowmakers cover", "%d%%" % roundi(resort.share_covered(item) * 100)], ["Riders this winter", Resort.coins(s.get("skiers", 0))], ["Cost this winter", Resort.coins(-s.get("cost", 0))]]
			if not park.is_open:
				buttons.append(["Go inside", park.enter.bind(item)])
		"run":
			rows.append(["Rating", _rating(item.rating)])
			rows.append(["Snow", "%s, %s" % [Balance.feet(item.mean), Resort.snow_word(item.surface)]])
			rows.append(["Thinnest part", Balance.feet(item.depth), Look.BAD if item.depth < item.needs else Look.INK])
			rows.append(["Opens with", Balance.feet(item.needs)])
			rows.append(RunShape.why_needs(item))
			if Avalanches.can_slide(item) and resort.in_season():
				var d := resort.avalanches.danger(item)
				rows.append(["Avalanche danger", "Cleared today" if resort.avalanches.is_late(item.id) else Avalanches.danger_name(d), Look.GOOD if resort.avalanches.is_late(item.id) else StormPanel.tone(d)])
			if resort.snowmakers:
				rows.append(["Snowmakers cover", "%d%%" % roundi(resort.share_covered(item) * 100)])
			if t:
				rows.append(["Skiers today", t.skiers])
			rows.append(_choice("Care", Balance.RUN_CARE, item.care, func(v: String) -> void: set_to.call("care", v)))
			rows.append(["Costs", "%d a day" % Balance.RUN_CARE[item.care].cost])
			rows.append("More care keeps the snow smoother, so skiers leave happier.")
			details = [["Steepest part", "%d%%" % (item.steepest * 100)], ["Length", "%s ft" % Resort.coins(item.length_ft)],
				["Top to bottom", "%s ft" % Resort.coins(item.drop_ft)], ["Skiers this winter", Resort.coins(s.get("skiers", 0))],
				["Care this winter", Resort.coins(-s.get("cost", 0))]]
		"tow", "double", "quad", "six":
			var most := SkiDay.per_hour(item)
			if t:
				rows.append(["Average wait", "%d min" % roundi(resort.today.waits.get(item.id, 0.0))])
				rows.append(["Rides today", "%s, %d%% full" % [Resort.coins(t.rides), 100.0 * t.rides / (most * 6.0)]])
			rows.append(_choice("Speed", Balance.LIFT_SPEEDS, item.speed, func(v: String) -> void: set_to.call("speed", v)))
			rows.append(["Carries", "%s riders an hour" % Resort.coins(most)])
			rows.append(["Costs", "%s a day" % Resort.coins(SkiDay.lift_cost(item))])
			var shape := resort.lift_care.condition(item)
			rows.append(["Condition", "%d, %s" % [int(shape), LiftCare.condition_name(shape).to_lower()], LiftsPage.tone(shape)])
			if resort.lift_care.wants_service(item) or resort.lift_care.can_add_service(item):
				rows.append(["A repair brings it to", "%d" % int(resort.lift_care.best(item))])
			elif item in resort.lift_care.worn_out():
				rows.append("Repaired too often to get any better. Upgrade it, or remove it and build a new one." if not resort.plan_upgrade(item) or not _is_rebuild(item, resort.plan_upgrade(item)) else "Repaired too often to get any better. Rebuild it to start again at 100.")
			if resort.lift_care.wants_service(item):
				var price := resort.lift_care.service_price(item)
				buttons.push_front(["Repair, %s" % Resort.coins(price), func() -> void:
					var why := resort.lift_care.service(item)
					if why:
						hud.say(why)
					show_item(item), price > resort.cash])
			var spec: Dictionary = Balance.LIFTS[item.kind]
			details = [["Length", "%s ft" % Resort.coins(item.length_ft)], ["Climbs", "%s ft" % Resort.coins(item.drop_ft)],
				["Age", "%d years" % int(resort.lift_care.age(item)) if resort.lift_care.age(item) >= 1.0 else "New"], ["Repairs so far", resort.lift_care.repairs(item)], ["Closes in wind over", "%d mph" % spec.wind if spec.wind < 900 else "Never"], ["Rides this winter", Resort.coins(s.get("rides", 0))],
				["Cost this winter", Resort.coins(-s.get("cost", 0))]]
		"chalet":
			for k: String in Balance.MENU:
				rows.append(_stepper(Balance.MENU[k].name + " price", resort.menu[k], func(by: int) -> void: set_to.call(k, resort.menu[k] + by)))
			rows.append("Skiers say: food is %s, drinks are %s." % [Office.verdict(resort.menu.food / float(Balance.MENU.food.fair)), Office.verdict(resort.menu.drink / float(Balance.MENU.drink.fair))])
			rows.append("Every chalet on your resort uses these prices.")
			if t:
				rows.append(["Food sales today", _signed(t.food), Look.GOOD])
				rows.append(["Drink sales today", _signed(t.drink), Look.GOOD])
				rows.append(["Staff and supplies", _signed(-t.cost), Look.BAD])
				rows.append(["Chalet profit today", _signed(t.food + t.drink - t.cost), Look.GOOD if t.food + t.drink >= t.cost else Look.BAD])
				details = [["Guests today", "%d of %d places" % [t.guests, Balance.building(item).seats * Balance.SEATINGS]], ["Meals sold", t.food_sold], ["Drinks sold", t.drink_sold]]
			details += [["Food this winter", _signed(s.get("food", 0))], ["Drinks this winter", _signed(s.get("drink", 0))],
				["Costs this winter", _signed(-s.get("cost", 0))]]
			if not t:
				rows.append("Sales show here once the resort is open.")
			if resort.is_up_high(item.at):
				rows.append(["Keeps warm", _warmth(item)])
		"hut":
			rows.append(["Keeps warm", _warmth(item)])
			rows.append(resort.warm_text())
			rows.append(["Costs", "%d a day" % Balance.building(item).daily])
			details = [["Cost this winter", Resort.coins(-s.get("cost", 0))]]
		"parking":
			rows.append(_stepper("Price per car", item.fee, func(by: int) -> void: set_to.call("fee", item.fee + by)))
			rows.append("Skiers don't mind free parking. A fee earns money, but some stay home and others grumble.")
			if t:
				rows.append(["Cars today", "%d of %d" % [t.cars, Balance.building(item).skiers / Balance.PER_CAR]])
				rows.append(["Fees today", _signed(t.fees)])
			rows.append(["Costs", "%d a day" % Balance.building(item).daily])
			details = [["Cars this winter", Resort.coins(s.get("cars", 0))], ["Fees this winter", _signed(s.get("fees", 0))]]
		"snowmaker":
			var least := INF
			var names: Array[String] = []
			for part: Array in resort.covered_by(item.at):
				names.append(part[0].name)
				for k: int in part[1]:
					least = minf(least, part[0].sections[k])
			rows.append(["Covers part of", ", ".join(names) if names else "No run"])
			if names:
				rows.append(["Snow in the circle", "%s at the thinnest" % Balance.feet(least)])
			rows.append(["Last night", "Made %.1f in" % item.made if item.made > 0.0 else item.why if item.why else "Just installed", Look.GOOD if item.made > 0.0 else Look.INK])
			rows.append(["Wet bulb last night", "%d°F, needs %d°F" % [roundi(resort.wet_bulb_at(item.at, resort.weather.today())), Balance.SNOWMAKER.warmest]])
			rows.append(_choice("Make snow to", Balance.SNOW_TARGETS, item.target, func(v: String) -> void: set_to.call("target", v)))
			rows.append(["Costs", "%d a night it runs" % Balance.SNOWMAKER.nightly])
			rows.append("Just open is what each run here needs, plus a little to spare. A deeper base costs more nights but lasts longer into spring.")
			details = [["Nights run this winter", s.get("nights", 0)], ["Snow made this winter", Balance.feet(s.get("made", 0.0))], ["Cost this winter", Resort.coins(-s.get("cost", 0))]]
	if t and item.type == "building":
		rows.append(["Resort today", "%d skiers, %d / 100 happy" % [resort.today.visitors, resort.today.happy]])
	var up := resort.plan_upgrade(item)
	if up:
		buttons.append(["Rebuild" if _is_rebuild(item, up) else "Upgrade", show_upgrade.bind(item)])
	if item.get("kind", "") == "chalet" and not village.is_open:
		buttons.append(["Show Village", village.enter.bind(item)])
	if item.type in ["run", "lift"]:
		buttons.append(["Close" if item.enabled else "Open", func() -> void:
			resort.set_enabled(item, not item.enabled)
			show_item(item)])
	buttons.append(["Remove", ask_remove.bind(item)])
	hud.show_card(item.name, rows, buttons, details)
	_refresh_card = show_item.bind(item)

## The acres a hut or chalet looks after, or why it doesn't.
func _warmth(item: Dictionary) -> String:
	if resort.cold_spot(item.at):
		return "Nobody. " + resort.cold_spot(item.at)
	return "%d acres of runs" % Balance.building(item).warms

func _link_text(joins: Dictionary) -> String:
	if joins.top and joins.bottom:
		return "Starts at %s, ends at %s." % [joins.top, joins.bottom]
	if joins.top:
		return "Starts at %s. The bottom isn't linked yet, so draw a run from it to a lift or another trail." % joins.top
	if joins.bottom:
		return "Ends at %s. The top isn't linked yet, so draw a run that leads to it." % joins.bottom
	return "Neither end is linked yet. Draw one run that leads to its top, and one from its bottom to a lift or another trail."

func _count_features(item: Dictionary) -> String:
	return str(item.features.size()) if item.features else "None yet"

func ask_remove(item: Dictionary) -> void:
	_refresh_card = Callable()
	hud.show_card("Remove %s?" % item.name, ["You get %s coins back. This can't be undone." % Resort.coins(resort.salvage(item))],
		[["Remove it", func() -> void:
			resort.remove(item)
			hud.close_card()], ["Keep it", func() -> void: show_item(item)]])

func show_upgrade(item: Dictionary) -> void:
	_refresh_card = Callable()
	var up := resort.plan_upgrade(item)
	var spec: Dictionary = up.spec
	var rows := []
	if _is_rebuild(item, up):
		rows.append("The same lift again with everything new, so its condition is 100 again and repairs work well.")
		rows.append(["Age now", "%d years" % int(resort.lift_care.age(item))])
	elif item.type == "lift":
		var old: Dictionary = Balance.LIFTS[item.kind]
		rows.append(["Riders an hour", "%s, now %s" % [Resort.coins(spec.per_hour), Resort.coins(old.per_hour)]])
		rows.append(["Running cost", "%s a day, now %s" % [Resort.coins(spec.daily), Resort.coins(old.daily)]])
	elif Resort.is_park(item):
		rows.append(["Unlocks", ", ".join(Balance.FEATURES.values().filter(func(f: Dictionary) -> bool: return f.level == up.to).map(func(f: Dictionary) -> String: return f.name.to_lower()))])
		rows.append(["Park crew", "%s a day, now %s" % [Resort.coins(spec.daily), Resort.coins(Balance.PARK_LEVELS[item.level].daily)]])
	elif item.type == "shop":
		var old := Balance.shop(item)
		if spec.has("beds"):
			rows.append(["Beds", "%s, now %s" % [Resort.coins(spec.beds), Resort.coins(old.beds)]])
		elif spec.has("rooms"):
			rows.append(["Rooms", "%s, now %s" % [Resort.coins(spec.rooms), Resort.coins(old.rooms)]])
		else:
			rows.append(["Looks after", "%s skiers a day, now %s" % [Resort.coins(spec.enough), Resort.coins(old.enough)]])
		rows.append(["Running cost", "%s a day, now %s" % [Resort.coins(spec.daily), Resort.coins(old.daily)]])
	else:
		var old := Balance.building(item)
		var key: String = {"chalet": "seats", "hut": "warms", "parking": "skiers"}[item.kind]
		rows.append([{"seats": "Seats", "warms": "Acres kept warm", "skiers": "Room for skiers"}[key], "%d, now %d" % [spec[key], old[key]]])
		if item.kind == "chalet" and resort.is_up_high(item.at):
			rows.append(["Acres kept warm", "%d, now %d" % [spec.warms, old.warms]])
		rows.append(["Running cost", "%s a day, now %s" % [Resort.coins(spec.daily), Resort.coins(old.daily)]])
		if spec.get("charm", 0.0) > old.get("charm", 0.0):
			rows.append("A nicer building makes every skier a little happier.")
	rows.append(["Cost", "%s coins" % Resort.coins(up.cost), Look.INK if up.ok else Look.BAD])
	rows.append(["Work takes", "%d days, starting tomorrow" % up.days])
	rows.append("It stays closed until the work is done.")
	var chalets := resort.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "chalet")
	if item.get("kind", "") == "chalet" and chalets.size() == 1:
		rows.append("This is your only chalet, so the resort can't open during the work. Summer is the best time.")
	if not up.ok:
		rows.append(up.why)
	hud.show_card("Rebuild %s" % item.name if _is_rebuild(item, up) else "Upgrade to %s" % spec.name.to_lower(), rows, [["Rebuild" if _is_rebuild(item, up) else "Upgrade", func() -> void:
		var why := resort.upgrade(item)
		hud.say(why if why else "Work on %s starts tomorrow." % item.name)
		show_item(item), not up.ok], ["Back", show_item.bind(item)]])

func _is_rebuild(item: Dictionary, up: Dictionary) -> bool:
	return item.type == "lift" and up.to == item.kind

## What you can do about a lift that is being repaired.
func _repair_rows(item: Dictionary, job: Dictionary, rows: Array, buttons: Array) -> void:
	var price := resort.lift_care.rush_price(job)
	rows.append(["Finish it now", Balance.tokens(price), Look.INK if price <= resort.tokens else Look.BAD])
	var act := func(why: String) -> void:
		if why:
			hud.say(why)
		show_item(item)
	buttons.append(["Finish now", func() -> void: act.call(resort.lift_care.rush(job)), price > resort.tokens])
	if job.rush and job.days_left > 1:
		rows.append(["Parts by helicopter", "%s coins, half the days" % Resort.coins(job.rush)])
		buttons.append(["Fly in parts", func() -> void: act.call(resort.lift_care.rush_parts(job)), job.rush > resort.cash])
	if resort.lift_care.can_add_service(item):
		var full := resort.lift_care.service_price(item)
		rows.append("The crew is only patching it up. A full repair takes %d more days." % Balance.SERVICE_DAYS)
		buttons.push_front(["Full repair, %s" % Resort.coins(full), func() -> void: act.call(resort.lift_care.add_service(item)), full > resort.cash])

func _stepper(label: String, value: int, change: Callable) -> Dictionary:
	return {"step": label, "value": value, "down": change.bind(-1), "up": change.bind(1)}

func _choice(label: String, from: Dictionary, now: String, set_to: Callable) -> Dictionary:
	return {"pick": label, "options": from.keys().map(func(k: String) -> Array: return [k, from[k].name]), "now": now, "set": set_to}

func _show_project(p: Dictionary) -> void:
	var rows := [["Status", "%d days of work left" % p.days_left if p.started else "Starts tomorrow"]]
	var closes: Array = resort.net.closed_by(p).map(func(i: Dictionary) -> String: return i.name)
	if closes:
		rows.append("Keeps closed: %s." % ", ".join(closes))
	var price := resort.rush_price(p)
	rows.append(["Finish it now", Balance.tokens(price), Look.INK if price <= resort.tokens else Look.BAD])
	rows.append(["You have", Balance.tokens(resort.tokens)])
	var now := ["Finish now", func() -> void:
		var why := resort.rush(p)
		if why:
			hud.say(why)
		else:
			show_item(p.item)]
	if price > resort.tokens:
		now = ["Get " + Balance.TOKEN.many, show_shop]
	hud.show_card(("%s" if not p.has("to") else "Rebuilding %s" if _is_rebuild(p.item, p) else "Upgrading %s") % p.item.name, rows, [now, ["Cancel work, get %s back" % Resort.coins(resort.cancel_refund(p)), func() -> void:
		if resort.projects.has(p):
			resort.cancel(p)
		hud.close_card()]])

## Real payments come much later. For now this explains the tokens and shows what will be here.
func show_shop() -> void:
	_refresh_card = Callable()
	pick_tool("land" if resort.plots.is_empty() else "")
	var many: String = Balance.TOKEN.many
	var rows := [["You have", Balance.tokens(resort.tokens)],
		"%s finish building work right away. One skips %d days. Click anything under construction to use them." % [many, Balance.DAYS_PER_TOKEN]]
	rows.append("Earn them")
	rows.append(["   Achievements", "%d of %d done" % [resort.goals_done.size(), Goals.LIST.size()]])
	rows.append(["   The hardest winter goal", "+%d" % Balance.GOAL_TOKENS])
	rows.append({"heads": ["Buy them", Balance.TOKEN.many, "Price"], "lines": Balance.TOKEN_PACKS.map(func(p: Dictionary) -> Array:
		return [p.name, Resort.coins(p.tokens), "Coming later"])})
	hud.show_card("%s shop" % Balance.TOKEN.one, rows, [["See the goals", open_office.bind("Goals")]])

func show_forecast() -> void:
	_refresh_card = Callable()
	world.picked = {}
	var lines := []
	var names := ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
	var i := 1
	for f in resort.weather.forecast():
		var text := "%d°F, %s" % [f.temp, "rain" if f.rain > 0.05 else "%s of snow" % _snowfall(f) if f.snow >= 1.0 else "windy" if f.wind > 30 else "clear"]
		lines.append([names[(resort.weekday() + i) % 7], text])
		if resort.snowmakers:
			var wet := resort.wet_bulb_at(resort.snowmakers[0].at, f)
			var power := Resort.snow_output(wet)
			lines.append(["   Snowmaking", "%d°F wet bulb, %s" % [roundi(wet), "too warm" if power == 0.0 else "slow" if power < 0.45 else "good" if power < 0.85 else "great"], Look.BAD if power == 0.0 else Look.GOOD])
		if i == 1 and resort.avalanches.gear.forecaster and resort.in_season():
			var risky := resort.avalanches.risky_tomorrow().size()
			lines.append(["   Avalanche danger", "On %d black run%s" % [risky, "" if risky == 1 else "s"] if risky else "Low", Look.BAD if risky else Look.GOOD])
		i += 1
	var rows := [{"heads": ["Day", "Weather"], "lines": lines}, "The third day is the least certain. The bigger number is at your highest lift."]
	if resort.weather.outlook:
		rows.append(["Outlook for this winter", Balance.OUTLOOKS[resort.weather.outlook]])
	hud.show_card("Next three days", rows)

## Snow on every run, the ones furthest from opening first.
func show_snow() -> void:
	_refresh_card = show_snow
	world.picked = {}
	var rows := [["Average", Balance.feet(resort.average_snow())], "A run opens once its thinnest part has enough. Steep and rocky runs need the most."]
	if resort.runs:
		var by_height := resort.snow_by_height()
		rows.append({"heads": ["Height", "Average snow"], "lines": [2, 1, 0].map(func(i: int) -> Array:
			return [["Low runs", "Middle", "High runs"][i], Balance.feet(by_height[i])])})
		if resort.season.get("fell", {}).get("base", 0.0) > 0.0:
			rows.append(["Fallen this winter, top", "%d in" % roundi(resort.season.fell.top)])
			rows.append(["Fallen this winter, base", "%d in" % roundi(resort.season.fell.base)])
	var by_depth := resort.runs.duplicate()
	by_depth.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth - a.needs < b.depth - b.needs)
	if by_depth:
		rows.append({"heads": ["Run", "Snow", "Needs"], "lines": by_depth.slice(0, 8).map(func(run: Dictionary) -> Array:
			return [run.name, Balance.feet(run.depth), Balance.feet(run.needs), Look.INK if run.depth >= run.needs else Look.BAD])})
	if by_depth.size() > 8:
		rows.append("And %d more runs with snow to spare." % (by_depth.size() - 8))
	hud.show_card("Snow on your runs", rows)

func show_reputation() -> void:
	_refresh_card = show_reputation
	world.picked = {}
	var rows := [["Reputation", "%d out of 100" % roundi(resort.buzz)], ["What people say", resort.fame_name()]]
	if resort.in_season() and resort.today.get("open", false):
		var heading := resort.fame_target(resort.today.care)
		rows.append(["Heading toward", str(roundi(heading)), Look.GOOD if heading >= resort.buzz else Look.BAD])
	rows.append(["Best your runs allow", str(roundi(resort.fame_limit()))])
	var known := resort.known_runs()
	var fits := SkiDay.tastes(known)
	var lines := []
	for level: String in fits:
		var color: String = Balance.WANTS[level][0]
		var n := known.filter(func(run: Dictionary) -> bool: return run.rating == color).size()
		lines.append([level.capitalize() + "s", "%d %s" % [n, color], "%d%%" % roundi(fits[level] * 100.0)])
	rows.append({"heads": ["Skier level", "Runs for them", "Happy"], "lines": lines})
	rows.append_array(village.fame_rows())
	rows.append("More runs of each color raise the best you can reach. Lines, poor snow and high prices pull you below it.")
	var size := SkiDay.capacity(resort)
	var goal := resort.pool_heading() * Balance.CROWD
	var pool := resort.market * Balance.CROWD
	rows.append(["Resort size", resort.size_name()])
	rows.append(["Comfortable with", "%s skiers a day" % Resort.coins(size.total)])
	rows.append(["Would come on a typical day", Resort.coins(int(pool))])
	if goal < pool * 0.97:
		rows.append("That is falling toward %s, because people go home unhappy and don't come back." % Resort.coins(int(goal)))
	else:
		rows.append("That is growing toward %s as word spreads." % Resort.coins(int(goal)) if goal > pool * 1.03 else "That is about right for your size. Build more to draw more people.")
	if size.total > 0:
		rows.append("Runs are what limits your size. Cut more of them." if size.runs < size.lifts else "Lifts are what limits your size. Add or upgrade one.")
	hud.show_card("Your reputation", rows)

func show_season(s: Dictionary) -> void:
	speed = 0
	pick_tool("")
	var words := {"drought": "A very dry winter", "dry": "A dry winter", "normal": "A normal winter", "big": "A huge snow year"}
	var rows := [["Profit from skiing", _signed(s.profit), Look.GOOD if s.profit >= 0 else Look.BAD], ["Coins in the bank", Resort.coins(s.cash)],
		["Skiers", Resort.coins(s.visitors)], ["Days open", "%d, %s to %s" % [s.days_open, s.get("first_day", ""), s.get("final_day", "")] if s.get("first_day", "") else str(s.days_open)], ["Average happiness", "%d out of 100" % s.happy], ["Reputation", str(roundi(s.reputation))]]
	if resort.bank.loans:
		rows.insert(2, ["You owe the bank", Resort.coins(resort.bank.debt()), Look.BAD])
	if s.worst:
		rows.append("What held you back: %s." % SkiDay.loss_text(s.worst).to_lower())
	if s.get("goal", {}):
		rows.insert(2, ["Goal: " + resort.winter_goals.text(s.goal), "Reached" if s.goal.won else "Missed", Look.GOOD if s.goal.won else Look.BAD])
	if s.turned_away > 50:
		rows.append("%s people were turned away because parking was full." % Resort.coins(s.turned_away))
	if s.winter == "drought":
		rows.append("It was a very dry winter. The next one won't be as bad.")
	var sold := resort.passes.past.filter(func(p: Dictionary) -> bool: return p.year == s.year)
	if sold and sold[0].refund:
		rows.append("You were only open for %d days, so pass holders got %s coins back." % [s.days_open, Resort.coins(sold[0].refund)])
	_refresh_card = Callable()
	hud.show_card("Season %d report" % s.year, rows, [["Sell season passes", func() -> void:
		speed = 1
		open_office("Tickets")], ["See the office", func() -> void:
		speed = 1
		open_office("Money")], ["Past years", func() -> void:
		speed = 1
		open_office("Years")], ["On to summer", func() -> void:
		speed = 1
		hud.close_card()]], [words[s.winter], {"heads": ["Coins in and out", "This winter"], "lines": [["Tickets", _signed(s.income.tickets)], ["Season passes", _signed(s.income.get("passes", 0))], ["Food and drinks", _signed(s.income.food + s.income.drink)],
		["Parking", _signed(s.income.parking)], ["Village shops", _signed(s.income.get("shops", 0))], ["Hotel rooms", _signed(s.income.get("hotels", 0))], ["Snowmaking", _signed(-s.costs.get("snowmaking", 0))], ["Running costs", _signed(-Resort.sum(s.costs) + s.costs.get("snowmaking", 0))], ["Spent on building", _signed(-s.building)], ["Spent on land", _signed(-s.land)]]},
		["Avalanches", str(s.get("avalanches", {}).get("slides", 0))], ["Lift breakdowns", str(s.get("breakdowns", 0))], ["Busiest day", "%s, %d skiers" % [s.best_date, s.best_day]]])

## The committee has voted. Everything stops for it if you were in the race.
func show_vote(result: Dictionary, event: String) -> void:
	if not result.bid:
		return
	skipping = false
	part = 0.0
	_open_vote.call_deferred(event)

func _open_vote(event: String) -> void:
	pick_tool("")
	hud.close_card()
	EventsPage.picked = event
	EventsPage.show_vote = true
	hud.office.open("Events")
	_refresh_bar()

## Stops the clock and opens a page of the office, for something you should see today.
func _stop_for(tab: String) -> void:
	skipping = false
	part = 0.0
	(func() -> void:
		pick_tool("")
		hud.close_card()
		hud.office.open(tab)
		_refresh_bar()).call_deferred()

## A crew is about to strike, or has. The clock waits until you answer.
func _strike_card(crew: String, warning: bool) -> void:
	skipping = false
	part = 0.0
	(func() -> void:
		var before := speed if speed else 1
		pick_tool("")
		hud.office.close()
		speed = 0
		_refresh_card = Callable()
		var s := resort.staff
		var c: Dictionary = s.crews[crew]
		var spec: Dictionary = Balance.CREWS[crew]
		var go_on := func() -> void:
			speed = before
			hud.close_card()
		var rows := [["Mood", "%s, %d" % [Staff.mood_name(c.mood), floori(c.mood)], Look.BAD], ["Pay", "%d a day, going rate %d" % [c.pay, s.rates[crew]]], ["They ask for", "%d a day" % s.demand(crew)]]
		if warning:
			rows.push_front("They will stop work on %s, unless things get better." % resort.date_text(c.notice))
			rows.append("In a strike, managers do about a quarter of the work. %s Fewer skiers come, and your reputation drops each day." % spec.short)
			rows.append("You can also raise pay or build staff housing yourself. If their mood is heading up enough, they call it off.")
		else:
			rows.push_front("They will be back by %s, or as soon as you make a deal." % resort.date_text(c.strike))
			rows.append(spec.short)
		hud.show_card("%s %s" % [spec.name, "plans a strike" if warning else "is on strike"], rows, [["Agree to %d a day" % s.demand(crew), func() -> void:
			s.make_deal(crew)
			hud.say("You have a deal. %s is happy to work." % spec.name)
			go_on.call()], ["See the crews", func() -> void:
			go_on.call()
			open_office("Crews")], ["Risk it" if warning else "Wait it out", go_on]])
		_refresh_bar()).call_deferred()

## Which steep runs open today? The clock waits for the answer.
func _storm_morning() -> void:
	part = 0.0
	(func() -> void:
		pick_tool("")
		hud.close_card()
		hud.storm.ask(resort)).call_deferred()

## Runs that patrol clears look closed until they open.
func _watch_patrol() -> void:
	world.calm = pace() <= 2 and not is_skipping()
	var early := resort.in_season() and resort.net.is_early(part)
	if early != world.early:
		world.early = early
		world.redraw()
		_refresh_bar()

## An avalanche. Everything stops, and you see it come down if it is on this side of the mountain.
func _avalanche(what: Dictionary) -> void:
	skipping = false
	_slid = what
	(func() -> void:
		pick_tool("")
		hud.close_card()
		var run := resort.find(what.run)
		var p := world.path_of(run)
		var seen := 0
		for i in range(what.from, what.to):
			seen += int(not p.hid[i])
		if is_inside() or back.turning or seen < (what.to - what.from) * 0.5:
			_after_avalanche()
			return
		fly_to(run.path[(what.from + what.to) / 2], 2.8)
		slide.play(world, what)
		world.redraw()
		_refresh_bar()).call_deferred()

func _after_avalanche() -> void:
	skipping = false
	var what := _slid
	var run := resort.find(what.run)
	var before := speed if speed else 1
	speed = 0
	world.redraw()
	_refresh_card = Callable()
	var go_on := func() -> void:
		speed = before
		hud.close_card()
	var people := "Nobody was caught in it."
	if what.caught:
		people = "%d skier%s caught. Patrol got everyone out." % [what.caught, " was" if what.caught == 1 else "s were"]
		people += " Nobody is hurt." if not what.hurt else " %d %s hurt and will get better." % [what.hurt, "is" if what.hurt == 1 else "are"]
	var rows := [people, ["Digging it out", "%d days" % what.days]]
	if what.lift >= 0:
		rows.append(["%s is damaged" % resort.find(what.lift).name, "%d days" % what.lift_days, Look.BAD])
	rows.append(["Rescue and repairs", _signed(-what.cost), Look.BAD])
	rows.append(["Reputation", "-%s" % String.num(what.fame, 1), Look.BAD])
	rows.append("Fewer people will come for the next %d days or so. Your reputation grows back as you run the resort well." % int(Balance.SCARE_DAYS))
	hud.show_card("Avalanche on %s" % run.name, rows, [["Carry on", go_on], ["See the run", func() -> void:
		go_on.call()
		if village.is_open:
			await village.leave()
		elif park.is_open:
			await park.leave()
		else:
			back.turn(Vector2.INF)
		fly_to(run.path[(what.from + what.to) / 2], 2.0)
		show_item(run)]])
	_refresh_bar()

## A lift has broken down. Everything stops, also while skipping, and waits while you choose what to do about it.
func _lift_broke(what: Dictionary) -> void:
	var l := resort.find(what.lift)
	what.said = resort.complaints.about_breakdown(l)
	what.before = [speed if speed else 1, skipping]
	speed = 0
	skipping = false
	(func() -> void:
		pick_tool("")
		hud.office.close()
		if not is_inside() and not back.turning and not world._out_of_sight("station", l.bottom):
			fly_to(l.bottom.lerp(l.top, 0.25), 2.2)
		_show_breakdown(what)
		_refresh_bar()).call_deferred()

## what is from LiftCare.broke, with what somebody said and how fast the game ran before.
func _show_breakdown(what: Dictionary) -> void:
	_refresh_card = Callable()
	var care := resort.lift_care
	var l := resort.find(what.lift)
	var job := care.job_on(what.lift)
	var go_on := func() -> void:
		speed = what.before[0]
		skipping = what.before[1]
		hud.close_card()
		_refresh_bar()
	if job.is_empty():
		go_on.call()
		return
	var act := func(why: String) -> void:
		if why:
			hud.say(why)
		_show_breakdown(what)
	var rows := [{"picture": BreakdownPicture.new(l.kind)},
		"%d %s stuck on it. Patrol got everyone down, cold but safe." % [what.stuck, "person was" if what.stuck == 1 else "people were"],
		"People are saying: \"%s\"" % what.said,
		["Reputation", "-%s, now %s" % [String.num(what.fame, 1), String.num(resort.buzz, 1)], Look.BAD],
		["Price to get it running", _signed(-what.rush), Look.BAD], ["Free tickets", _signed(what.rush - what.cost), Look.BAD],
		["Fully repaired in" if job.get("full", false) else "Time until it runs", "%d day%s" % [job.days_left, "" if job.days_left == 1 else "s"]]]
	if resort.net.open_lifts.is_empty():
		rows.append("No other lift can open, so the resort is closed.")
	var buttons := [["Carry on", go_on]]
	if care.can_add_service(l):
		var full := care.service_price(l)
		rows.append("This only patches it up. A full repair takes %d more days and brings it to %d." % [Balance.SERVICE_DAYS, int(care.best(l))])
		buttons.append(["Full repair, %s" % Resort.coins(full), func() -> void: act.call(care.add_service(l)), full > resort.cash])
	if job.rush and job.days_left > 1:
		buttons.append(["Half the days, %s" % Resort.coins(job.rush), func() -> void: act.call(care.rush_parts(job)), job.rush > resort.cash])
	var price := care.rush_price(job)
	buttons.append(["Finish now, %s" % Balance.tokens(price), func() -> void: act.call(care.rush(job)), price > resort.tokens])
	hud.show_card("%s broke down" % l.name, rows, buttons)

## No coins left. The clock waits until you have picked a loan.
func _ask_for_loan() -> void:
	skipping = false
	pick_tool("")
	hud.close_card()
	hud.loan.ask(resort)
	_refresh_bar()

## No coins left, and the bank has had enough.
func _bank_refused() -> void:
	skipping = false
	part = 0.0
	(func() -> void:
		var before := speed if speed else 1
		pick_tool("")
		hud.office.close()
		speed = 0
		_refresh_card = Callable()
		var bank := resort.bank
		var go_on := func() -> void:
			speed = before
			hud.close_card()
		hud.show_card("The bank says no", ["You are out of coins, and the bank won't lend you what you need.",
			["You have", Resort.coins(resort.cash), Look.BAD], ["You owe the bank", Resort.coins(bank.debt())], ["Credit score", "%d, %s" % [roundi(bank.score), Bank.score_name(bank.score).to_lower()], CreditGauge.color_of(bank.score)],
			"Get above 0 coins again. After %d ski days below it, the bank closes the resort. You can sell land, lifts and buildings, or earn your way out." % (Balance.BROKE_DAYS - resort.broke_days)],
			[["Carry on", go_on], ["See the bank", func() -> void:
			go_on.call()
			open_office("Bank")]])
		_refresh_bar()).call_deferred()

func show_broke() -> void:
	_refresh_card = Callable()
	hud.show_card("Out of money", ["The resort was out of coins for %d ski days and no bank would lend it more, so it had to close." % Balance.BROKE_DAYS, "Starting again puts a new resort in its place."], [["Start again", delete_resort.bind(slot)], ["My resorts", show_resorts]])

func show_menu() -> void:
	_refresh_card = Callable()
	hud.office.close()
	world.picked = {}
	hud.show_card("Menu", ([["Country", resort.country]] if resort.country else []) + [["You have", Balance.tokens(resort.tokens)], "The game saves by itself. To start a new game or switch, press My resorts."], [["How to play", func() -> void:
			hud.close_card()
			hud.tutorial.open(false)], ["%s shop" % Balance.TOKEN.one, show_shop], ["My resorts", show_resorts],
		["Save and quit", func() -> void:
			save()
			get_tree().quit()]])

## The three resorts, to open, start or delete one.
func show_resorts() -> void:
	hud.office.close()
	hud.close_card()
	var resorts := {}
	for s in range(1, SaveSlots.COUNT + 1):
		if s == slot:
			if cant_open:
				resorts[s] = {}
			elif not _is_untouched():
				resorts[s] = SaveSlots.sum_up(resort.save())
		elif SaveSlots.is_used(s):
			var saved := SaveSlots.read(s)
			resorts[s] = SaveSlots.sum_up(saved) if saved else {}
	hud.resorts.ask(slot, resorts)

## Saves this resort and opens another one. A free slot starts a new game.
func open_resort(s: int) -> void:
	if not resort.over:
		save()
	SaveSlots.set_current(s)
	get_tree().reload_current_scene()

## Deleting the one being played starts a new game in its place.
func delete_resort(s: int) -> void:
	SaveSlots.erase(s)
	if s == slot:
		get_tree().reload_current_scene()
	else:
		show_resorts()

func _has_other_resorts() -> bool:
	return range(1, SaveSlots.COUNT + 1).any(func(s: int) -> bool: return s != slot and SaveSlots.is_used(s))

## A new game where nothing has been picked or bought.
func _is_untouched() -> bool:
	return resort.day == 0 and resort.country == "" and resort.plots.is_empty()

func _signed(n: int) -> String:
	return ("+" if n > 0 else "") + Resort.coins(n)

func _rating(r: String) -> String:
	return {"green": "Green circle", "blue": "Blue square", "black": "Black diamond", "park": "Terrain park"}[r]

# ---------------------------------------------------------------- saving

func save() -> void:
	if not cant_open and not _is_untouched():
		SaveSlots.write(slot, resort.save())

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and resort and not resort.over:
		save()
