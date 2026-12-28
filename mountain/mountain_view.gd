class_name MountainView
extends Node2D
## Shows the mountain as a row of painted slices. Slices near the camera are
## painted in the background as you scroll, and far ones are dropped, so the
## land can go on forever without filling up memory.

signal first_view_ready

const AHEAD := 3             ## Slices to paint beyond each edge of the screen.
const KEEP := 8              ## Slices to keep beyond each edge of the screen.
const MAX_JOBS := 6
const SETTLES := 5.0         ## How fast the snow on screen catches up with a new day.
const FADE := 5.0            ## How fast the slope difficulty view comes and goes.
const NEAR_LINES := 50.0     ## Feet between height lines close up,
const FAR_LINES := 125.0     ## and far out, where they would run together.
const SLOPE_COLORS := {"easy": Color("4fb85a"), "middling": Color("4a83e0"), "hard": Color("3d4468"), "extreme": Color("20233d"),
	"edge": Color("ff5a4f"), "ink": Color("1b1f3a"), "backdrop": Color("a9c6e8")}
const SNOW := preload("res://mountain/snow.gdshader")

@export var camera: MapCamera
@export var behind := false  ## Paints the mountain as seen from the back.
@export var above := false   ## Paints it as seen from high up.

var _shown := {}             ## index -> Sprite2D
var _surveys := {}           ## index -> SlicePainter.Slice, for quick repaints
var _jobs := {}              ## index -> worker task id
var _stale := {}             ## Slices whose trees changed since they were painted.
var _cover := _bare()         ## The snow being shown, by height. See snow.gdshader.
var _cover_goal := _bare()
var _lays := {}               ## index -> SlopePainter.Lay, kept while the slice is
var _lay_jobs := {}
var _lays_done := []         ## [index, Lay]
var _slopes := false         ## Show how difficult the ground is instead of the snow.
var _slopes_shown := 0.0
var _lines_shown := 0.0
var _done := []              ## [index, Slice, images] waiting to go on screen
var _lock := Mutex.new()
var _ready_sent := false


## Remove the trees and boulders on these tiles. Adds to what is already
## cleared, and repaints only the slices that changed.
func set_cleared(tiles: Array[Vector2i]) -> void:
	LandCover.clear(tiles)
	for tile in tiles:
		# A tree near an edge is also painted by the slice next door.
		for col in [tile.x - 1, tile.x + 1]:
			var x := float(col * LandCover.TILE)
			_stale[floori((-x - 1.0 if behind else x) / SlicePainter.WIDTH)] = true


## How white the ground is at each height, 0 to 1, from the bottom up. It changes over a
## moment unless at_once.
func set_snow(cover: PackedFloat32Array, at_once := false) -> void:
	_cover_goal = cover
	if at_once or not visible:
		_cover = cover.duplicate()
		_show_snow()


## Colors the ground by how steep it is, with lines of equal height.
func set_slopes(on: bool) -> void:
	_slopes = on
	if not visible:
		_slopes_shown = float(on)
	_show_slopes()


## Feet between two height lines right now.
func line_feet() -> float:
	return FAR_LINES if camera.zoom.x < 0.8 else NEAR_LINES


## Heights to write on the thick lines in view: picture x and y, and feet.
func height_labels() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var view := camera.view_rect()
	var every := 1 if SlicePainter.WIDTH * camera.zoom.x > 200.0 else 2
	for index in range(floori(view.position.x / SlicePainter.WIDTH), floori(view.end.x / SlicePainter.WIDTH) + 1):
		if _lays.has(index) and posmod(index, every) == 0:
			out.append_array(_lays[index].labels)
	return out


## Only the side being looked at paints. The other keeps its pictures for later.
func show_side(on: bool) -> void:
	visible = on
	set_process(on)


## True once everything on screen has been painted.
func is_painted() -> bool:
	var view := camera.view_rect()
	return range(floori(view.position.x / SlicePainter.WIDTH), floori(view.end.x / SlicePainter.WIDTH) + 1).all(
		func(i: int) -> bool: return _shown.has(i) and not _stale.has(i) and (_lays.has(i) or not _slopes))


func is_busy() -> bool:
	return not (_jobs.is_empty() and _lay_jobs.is_empty())


func _process(delta: float) -> void:
	var view := camera.view_rect()
	var first := floori(view.position.x / SlicePainter.WIDTH)
	var last := floori(view.end.x / SlicePainter.WIDTH)
	_show_finished()
	_drop_far(first - KEEP, last + KEEP)
	if _slopes:
		_start_lays(first, last)
	_start_jobs(first, last)
	if _slopes_shown != float(_slopes):
		_slopes_shown = move_toward(_slopes_shown, float(_slopes), delta * FADE)
		_show_slopes()
	elif _slopes and line_feet() != _lines_shown:
		_show_slopes()
	# Smooth when small, crisp square pixels up close.
	var filter := TEXTURE_FILTER_NEAREST if camera.pixel_scale() >= 1.5 else TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if filter != texture_filter:
		texture_filter = filter
		_show_snow()
	if _cover != _cover_goal:
		_settle_snow(delta)
	if not _ready_sent and range(first, last + 1).all(func(i: int) -> bool: return _shown.has(i)):
		_ready_sent = true
		first_view_ready.emit()


func _exit_tree() -> void:
	for index: int in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[index])
	for index: int in _lay_jobs:
		WorkerThreadPool.wait_for_task_completion(_lay_jobs[index])


static func _bare() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(13)
	return out


func _settle_snow(delta: float) -> void:
	var step := 1.0 - exp(-delta * SETTLES)
	var left := 0.0
	for i in _cover.size():
		_cover[i] = lerpf(_cover[i], _cover_goal[i], step)
		left = maxf(left, absf(_cover[i] - _cover_goal[i]))
	if left < 0.003:
		_cover = _cover_goal.duplicate()
	_show_snow()


func _show_snow() -> void:
	for index: int in _shown:
		_dress(_shown[index].material)


func _dress(material_: ShaderMaterial) -> void:
	material_.set_shader_parameter("cover", _cover)
	material_.set_shader_parameter("crisp", texture_filter == TEXTURE_FILTER_NEAREST)


func _show_slopes() -> void:
	_lines_shown = line_feet()
	for index: int in _shown:
		_dress_slopes(index)


func _dress_slopes(index: int) -> void:
	var material_: ShaderMaterial = _shown[index].material
	material_.set_shader_parameter("lay_shown", _slopes_shown if _lays.has(index) else 0.0)
	material_.set_shader_parameter("line_every", line_feet() / SlopePainter.FT_PER_PX)
	material_.set_shader_parameter("thick_every", roundf(SlopePainter.LABEL_FT / line_feet()))
	material_.set_shader_parameter("line_width", 1.4 * get_window().content_scale_factor)


## Slope pictures are only made once somebody asks for them.
func _start_lays(first: int, last: int) -> void:
	for index in range(first - 1, last + 2):
		if _shown.has(index) and not _lays.has(index) and not _lay_jobs.has(index) and _lay_jobs.size() < MAX_JOBS:
			_lay_jobs[index] = WorkerThreadPool.add_task(_paint_lay.bind(index))


func _paint_lay(index: int) -> void:
	var lay := SlopePainter.survey(index, behind, above)
	_lock.lock()
	_lays_done.append([index, lay])
	_lock.unlock()


func _start_jobs(first: int, last: int) -> void:
	var wanted := range(first - AHEAD, last + AHEAD + 1).filter(func(i: int) -> bool:
		return not _jobs.has(i) and (_stale.has(i) or not _shown.has(i)))
	var middle := (first + last) / 2.0
	wanted.sort_custom(func(a: int, b: int) -> bool: return absf(a - middle) < absf(b - middle))
	for index: int in wanted:
		if _jobs.size() >= MAX_JOBS:
			return
		_stale.erase(index)
		_jobs[index] = WorkerThreadPool.add_task(_paint.bind(index, _surveys.get(index), LandCover.cleared))


func _paint(index: int, survey: SlicePainter.Slice, cleared: Dictionary) -> void:
	if survey == null:
		survey = SlicePainter.survey(index, behind, above)
	var images := SlicePainter.compose(survey, cleared)
	_lock.lock()
	_done.append([index, survey, images])
	_lock.unlock()


func _show_finished() -> void:
	_lock.lock()
	var done := _done
	_done = []
	var lays := _lays_done
	_lays_done = []
	_lock.unlock()
	for item: Array in done:
		var index: int = item[0]
		WorkerThreadPool.wait_for_task_completion(_jobs[index])
		_jobs.erase(index)
		_surveys[index] = item[1]
		if not _shown.has(index):
			var sprite := Sprite2D.new()
			sprite.centered = false
			sprite.position.x = index * SlicePainter.WIDTH
			sprite.material = ShaderMaterial.new()
			sprite.material.shader = SNOW
			for part: String in SLOPE_COLORS:
				sprite.material.set_shader_parameter(part, SLOPE_COLORS[part])
			_dress(sprite.material)
			add_child(sprite)
			_shown[index] = sprite
		var images: Array[Image] = item[2]
		_shown[index].texture = ImageTexture.create_from_image(images[0])
		_shown[index].material.set_shader_parameter("summer", ImageTexture.create_from_image(images[1]))
		_shown[index].material.set_shader_parameter("marks", ImageTexture.create_from_image(images[2]))
	for item: Array in lays:
		var index: int = item[0]
		WorkerThreadPool.wait_for_task_completion(_lay_jobs[index])
		_lay_jobs.erase(index)
		_lays[index] = item[1]
		_shown[index].material.set_shader_parameter("lay", ImageTexture.create_from_image(item[1].image))
		_dress_slopes(index)


func _drop_far(first: int, last: int) -> void:
	for index: int in _shown.keys():
		if (index < first or index > last) and not _jobs.has(index) and not _lay_jobs.has(index):
			_shown[index].queue_free()
			_shown.erase(index)
			_surveys.erase(index)
			_lays.erase(index)
			_stale.erase(index)
