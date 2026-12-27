class_name EventShow
extends CanvasLayer
## Plays the scenes of an event over the whole screen, between black bars. Time in the resort waits for it.

signal finished

const FADE := 0.4

var is_on := false
var show_: Show
var part := 0
var t := 0.0

var _root := Control.new()
var _stage: Stage
var _bars: Array[ColorRect] = [ColorRect.new(), ColorRect.new()]
var _dark := ColorRect.new()
var _skip := Button.new()
var _ready_ := {}            ## event -> its Show, with the pictures painted
var _painting := {}          ## event -> [task, images]
var _wanted := []            ## [event, year], while its pictures are being painted

func _ready() -> void:
	layer = 40               # Over the menus too.
	visible = false
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = Look.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP     # Nothing behind can be clicked.
	add_child(_root)
	Sprites.load_all()
	VillageArt.load_all()
	for b in _bars + [_dark]:
		b.color = Color("0b0d1c")
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dark)
	_root.add_child(_bars[0])
	_root.add_child(_bars[1])
	_skip.text = "Skip"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(_end)
	_root.add_child(_skip)

## Paints an event's pictures ahead of time, on another thread. Doing it twice is harmless.
func prepare(event: String) -> void:
	if _ready_.has(event) or _painting.has(event):
		return
	var made := Show.make(event)
	var job := [0, {}, made]
	job[0] = WorkerThreadPool.add_task(func() -> void: job[1] = made.paint())
	_painting[event] = job

func _collect() -> void:
	for event: String in _painting.keys():
		var job: Array = _painting[event]
		if WorkerThreadPool.is_task_completed(job[0]):
			WorkerThreadPool.wait_for_task_completion(job[0])
			for k: String in job[1]:
				job[2].art[k] = ImageTexture.create_from_image(job[1][k])
			_ready_[event] = job[2]
			_painting.erase(event)

func _exit_tree() -> void:
	for event: String in _painting:
		WorkerThreadPool.wait_for_task_completion(_painting[event][0])

## can_skip shows a button to leave early, for scenes you have seen before.
func play(event: String, part_: int, year: int, can_skip := false) -> void:
	if is_on:
		return
	prepare(event)
	is_on = true
	visible = true
	part = part_
	t = -FADE
	_wanted = [event, year]
	_skip.visible = can_skip
	_dark.color.a = 0.0

func _end() -> void:
	if is_on:
		is_on = false
		visible = false
		_wanted = []
		show_ = null
		if _stage:
			_stage.queue_free()     # It would go on drawing its hidden sheet.
			_stage = null
		finished.emit()

func _process(dt: float) -> void:
	if _painting:
		_collect()
	if not is_on:
		return
	if not show_:
		# Fade out while the last pictures are painted.
		_dark.color.a = move_toward(_dark.color.a, 1.0, dt / FADE)
		if _dark.color.a >= 1.0 and _ready_.has(_wanted[0]):
			show_ = _ready_[_wanted[0]]
			show_.about(_wanted[0], _wanted[1])
			_stage = Stage.new()
			_root.add_child(_stage)
			_root.move_child(_stage, 0)
			t = 0.0
		_place_bars()
		return
	# A slow frame holds the scene up for a moment instead of skipping part of it.
	t += minf(dt, 0.05)
	var long: float = show_.long[part]
	if t >= long + FADE:
		_end()
		return
	_place_bars()
	_dark.color.a = clampf(maxf(1.0 - t / FADE, (t - long) / FADE), 0.0, 1.0)
	_stage.begin()
	show_.scene(_stage, part, t)
	_caption()

func _place_bars() -> void:
	var size := _root.size
	var high := size.y * 0.08
	if _stage:
		high = maxf(high, (size.y - Stage.TALL * _stage.scale_by) / 2.0 + 1.0)
	high = ceilf(high)
	_bars[0].size = Vector2(size.x, high)
	_bars[1].size = Vector2(size.x, high)
	_bars[1].position.y = size.y - high
	_skip.position = size - _skip.size - Vector2(16, 10)

## The name of the event slides in at the left, and out again. It keeps to the snow in a race and to the sky otherwise.
func _caption() -> void:
	var s := _stage
	var here := clampf((t - 0.3) / 0.35, 0.0, 1.0) * clampf((2.7 - t) / 0.3, 0.0, 1.0)
	if here <= 0.0:
		return
	here = 1.0 - pow(1.0 - here, 3.0)
	s.cam = Vector2.ZERO
	s.zoom = 1.0
	s.on(Stage.WORDS, 0.0)
	var title: String = show_.spec.name
	var note: String = "%s, year %d" % [["Opening ceremony", show_.spec.final][part], show_.year]
	var wide := maxf(Look.font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x * 0.3, Look.font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x * 0.2) + 16.0
	var x := s.left + 9.0 - (1.0 - here) * (wide + 20.0)
	var y := 42.0 if part else -80.0
	s.rect(x - 2, y, wide + 7, 36, Sprites.INK)
	s.rect(x, y + 2, 3, 32, show_.tint)
	s.rect(x + 3, y + 2, wide, 32, Color.WHITE)
	s.words(title, Vector2(x + 3 + wide / 2.0, y + 12), 18.0, Sprites.INK)
	s.words(note, Vector2(x + 3 + wide / 2.0, y + 26), 12.0, Look.SOFT)
