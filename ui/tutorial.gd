class_name Tutorial
extends Control
## How to play, in short pages that each show a clip of the game. It opens with every new resort, and from the menu.
## It covers the whole screen, and the game waits while it is open.
## The clips are filmed by tests/record_tutorial.gd. Film them again when a menu in one of them changes.

signal closed

const CLIP := Vector2i(1008, 560)     ## px. The video needs multiples of 16
const LONGEST := 180.0                ## seconds for the whole tutorial, which the tests check
const WORDS_A_SECOND := 3.3           ## for someone who reads at a normal pace
const TURN := 0.7                     ## seconds to find and press Next
## Words between stars are buttons and other things to look for, and get a gold background.
const PAGES := [
	{"clip": "move", "title": "Look around", "text": "Drag to move. Pinch or use the mouse wheel to zoom. *All* shows the whole mountain."},
	{"clip": "land", "title": "Buy land", "text": "Click a plot to see what it's like, then press *Buy*. Boulders make land cheaper, but clearing them costs coins."},
	{"clip": "lift", "title": "Build a lift", "text": "Press *Build*, pick a lift and drag from its bottom to its top. A *Rope tow* is cheap but short. Chairlifts go further and cost more."},
	{"clip": "run", "title": "Draw a run", "text": "Press *Build*, then *Run*. Hold the button down and draw from the top of the lift to its bottom. Steeper ground makes a harder run."},
	{"clip": "buildings", "title": "Place buildings", "text": "A lift only opens if skiers can reach it from a *Chalet*. *Parking* limits how many can come. *Snowmakers* add snow on cold nights, and *Warming huts* up high keep skiers warm."},
	{"clip": "time", "title": "Control time", "text": "Skiers come in winter, and *Skip to opening day* takes you there. Pick a speed at the top right, or press Space to pause."},
	{"clip": "difficulty", "title": "See how steep it is", "text": "*Run difficulty* colors your runs. *Slope difficulty* colors the ground, to help you plan. Green is easy, blue is harder and black is for experts."},
	{"clip": "behind", "title": "Look behind the ridges", "text": "*View from above* shows both sides of a ridge. Or point at a ridge and press *Show back runs* to build behind it."},
	{"clip": "bar", "title": "Read the top bar", "text": "Click the *weather* for a forecast, the *snow* to see which runs can open, and your *reputation* to see what holds it back."},
	{"clip": "click", "title": "Click anything you own", "text": "Change its price, speed or care, or press *Upgrade*. Work takes days, but *{tokens}* finish it right away."},
	{"clip": "office", "title": "Run it from the Office", "text": "See what skiers think and where your coins go. Set the ticket price under *Tickets*. If you run out of coins, you can borrow from the bank."},
	{"clip": "crews", "title": "Look after crews and lifts", "text": "Fair pay keeps your *Crews* happy. Unhappy ones can go on strike. *Lifts* wear out and can break down, and a repair fixes that, a bit less each time."},
	{"clip": "storm", "title": "Get through storms", "text": "After a big storm, black runs can have avalanches. Patrol can *Clear first*, or you can *Keep closed*. If you *Open anyway*, you take a risk."},
	{"clip": "village", "title": "Grow the village", "text": "Press *Village* to add shops, hotels and staff housing around your chalet. A big resort without enough shops loses reputation."},
	{"clip": "park", "title": "Fill a terrain park", "text": "Build a *Terrain park* on a slope and link it to your runs. Go inside to add rails and jumps. Upgrades unlock bigger ones."},
	{"clip": "goals", "title": "Aim high", "text": "Pick one of three *Goals* every fall and get paid for reaching it. Under *Events*, you can bid to host competitions, from the Regionals up to the Olympics."},
	{"title": "It's your mountain", "text": "What you build, and when, is up to you. To see this again, press *Menu*, then *How to play*."},
]
## The last page: what each button in the bottom bar is for. It explains and never advises, because strategy is the player's.
const BUTTONS := [
	["Buy land", "Buy plots, or sell them back"],
	["Build", "Lifts, runs, buildings and terrain parks"],
	["Village", "Shops, hotels and staff housing"],
	["Office", "Skiers, money, tickets, crews, goals and events"],
	["Run difficulty", "Colors your runs by how hard they are"],
	["Slope difficulty", "Colors the ground by how steep it is"],
	["Menu", "This guide, your resorts, and save and quit"],
]

var page := 0
var _is_new := true          ## opened with a new resort, not from the menu
var _panel := PanelContainer.new()
var _title := Label.new()
var _count := Label.new()
var _skip := _button("Skip tutorial", close)
var _screen := Control.new()
var _film := VideoStreamPlayer.new()
var _buttons := PanelContainer.new()
var _text := RichTextLabel.new()
var _back := _button("Back", turn.bind(-1))
var _next := _button("Next", turn.bind(1))
var _marks: Array[Button] = []

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit)
	var shade := ColorRect.new()
	shade.color = Color(Look.INK, 0.6)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	add_child(_panel)
	_panel.resized.connect(_fit)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	_title.add_theme_font_size_override("font_size", 36)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_count.add_theme_color_override("font_color", Look.SOFT)
	head.add_child(_count)
	head.add_child(_skip)
	_screen.custom_minimum_size = CLIP
	col.add_child(_screen)
	var dark := ColorRect.new()     # Shows for a moment before a clip starts.
	dark.color = Look.INK
	_film.expand = true
	_film.loop = true
	_build_buttons()
	for c: Control in [dark, _film, _buttons]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		_screen.add_child(c)
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.custom_minimum_size = Vector2(CLIP.x, 62)     # Two lines, so the buttons stay put.
	_text.add_theme_font_size_override("normal_font_size", 26)
	_text.add_theme_color_override("default_color", Look.INK)
	col.add_child(_text)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	col.add_child(foot)
	_back.custom_minimum_size.x = 110
	foot.add_child(_back)
	foot.add_child(_page_marks())
	_next.custom_minimum_size.x = 170
	_next.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
	foot.add_child(_next)

## is_new: a resort that was just started. Otherwise the player asked for it in the menu.
func open(is_new: bool) -> void:
	_is_new = is_new
	_skip.text = "Skip tutorial" if is_new else "Close"
	move_to_front()     # Other buttons are added after it.
	visible = true
	show_page(0)

func close() -> void:
	if visible:
		visible = false
		_film.stop()
		_film.stream = null
		closed.emit()

## One page on or back. After the last one the game starts.
func turn(by: int) -> void:
	if page + by >= PAGES.size():
		close()
	else:
		show_page(maxi(0, page + by))

func show_page(n: int) -> void:
	page = n
	var p: Dictionary = PAGES[n]
	_title.text = p.title
	_count.text = "%d of %d" % [n + 1, PAGES.size()]
	_text.text = _marked(p.text)
	_back.disabled = n == 0
	_next.text = "Next" if n < PAGES.size() - 1 else "Start building" if _is_new else "Back to the game"
	for i in _marks.size():
		_marks[i].add_theme_stylebox_override("normal", _mark_box(Look.GOLD if i == n else Look.INK if i < n else Color("d5dae8")))
	_film.stop()
	_film.visible = p.has("clip")
	_buttons.visible = not _film.visible
	if _film.visible:
		_film.stream = load(clip_path(p.clip))
		if is_inside_tree():
			_film.play()

static func clip_path(clip: String) -> String:
	return "res://tutorial/%s.ogv" % clip

## Seconds a page takes someone who reads it and watches its clip once.
static func time_for(p: Dictionary, clip_seconds: float) -> float:
	var words: int = p.text.split(" ", false).size() + p.title.split(" ", false).size()
	if not p.has("clip"):
		words += " ".join(BUTTONS.map(func(b: Array) -> String: return " ".join(b))).split(" ", false).size()
	return maxf(words / WORDS_A_SECOND, clip_seconds) + TURN

## Arrow keys, Enter and Space turn the pages, and Esc skips. No key gets through to the game behind.
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not e is InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if e.pressed and not e.echo:
		match e.keycode:
			KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: turn(1)
			KEY_LEFT: turn(-1)
			KEY_ESCAPE: close()

## In the middle, and smaller when the window has no room for it.
func _fit() -> void:
	_panel.reset_size()
	var k := minf(1.0, minf((size.x - 16.0) / _panel.size.x, (size.y - 16.0) / _panel.size.y))
	_panel.scale = Vector2(k, k)
	_panel.position = ((size - _panel.size * k) / 2.0).round()
	_film.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if k == 1.0 else CanvasItem.TEXTURE_FILTER_LINEAR

func _marked(text: String) -> String:
	var parts := text.replace("{tokens}", Balance.TOKEN.many).split("*")
	for i in range(1, parts.size(), 2):
		parts[i] = "[bgcolor=#%s]%s[/bgcolor]" % [Look.GOLD.to_html(false), parts[i]]
	return "".join(parts)

## A block for each page. Press one to jump there.
func _page_marks() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in PAGES.size():
		var b := _button("", show_page.bind(i))
		b.custom_minimum_size = Vector2(10, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.tooltip_text = PAGES[i].title
		b.add_theme_stylebox_override("hover", _mark_box(Color("eaf2fd")))
		row.add_child(b)
		_marks.append(b)
	return row

func _mark_box(fill: Color) -> StyleBoxFlat:
	var s := Look.box(fill, Look.INK, 0)
	s.set_border_width_all(2)
	return s

## The last page has no clip, but a list of the buttons in the bottom bar.
func _build_buttons() -> void:
	_buttons.add_theme_stylebox_override("panel", Look.box(Color("eef3fb"), Look.INK, 24))
	var middle := CenterContainer.new()
	_buttons.add_child(middle)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	middle.add_child(col)
	var head := Label.new()
	head.text = "What the buttons do"
	head.add_theme_font_size_override("font_size", 40)
	col.add_child(head)
	var rows := GridContainer.new()
	rows.columns = 2
	rows.add_theme_constant_override("h_separation", 20)
	rows.add_theme_constant_override("v_separation", 10)
	col.add_child(rows)
	for b: Array in BUTTONS:
		var name_ := Label.new()
		name_.text = b[0]
		name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK, 6))
		var use := Label.new()
		use.text = b[1]
		for l: Label in [name_, use]:
			l.add_theme_font_size_override("font_size", 28)
			rows.add_child(l)

func _button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 42)
	b.pressed.connect(act)
	return b
