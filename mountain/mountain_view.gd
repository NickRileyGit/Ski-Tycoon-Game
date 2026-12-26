class_name MountainView
extends Node2D
## Shows the mountain as a row of painted slices. Slices near the camera are
## painted in the background as you scroll, and far ones are dropped, so the
## land can go on forever without filling up memory.

signal first_view_ready

const AHEAD := 3             ## Slices to paint beyond each edge of the screen.
const KEEP := 8              ## Slices to keep beyond each edge of the screen.
const MAX_JOBS := 6

@export var camera: MapCamera
@export var behind := false  ## Paints the mountain as seen from the back.
@export var above := false   ## Paints it as seen from high up.

var _shown := {}             ## index -> Sprite2D
var _surveys := {}           ## index -> SlicePainter.Slice, for quick repaints
var _jobs := {}              ## index -> worker task id
var _stale := {}             ## Slices whose trees changed since they were painted.
var _done := []              ## [index, Slice, Image] waiting to go on screen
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


## Only the side being looked at paints. The other keeps its pictures for later.
func show_side(on: bool) -> void:
	visible = on
	set_process(on)


## True once everything on screen has been painted.
func is_painted() -> bool:
	var view := camera.view_rect()
	return range(floori(view.position.x / SlicePainter.WIDTH), floori(view.end.x / SlicePainter.WIDTH) + 1).all(
		func(i: int) -> bool: return _shown.has(i) and not _stale.has(i))


func is_busy() -> bool:
	return not _jobs.is_empty()


func _process(_delta: float) -> void:
	var view := camera.view_rect()
	var first := floori(view.position.x / SlicePainter.WIDTH)
	var last := floori(view.end.x / SlicePainter.WIDTH)
	_show_finished()
	_drop_far(first - KEEP, last + KEEP)
	_start_jobs(first, last)
	# Smooth when small, crisp square pixels up close.
	texture_filter = TEXTURE_FILTER_NEAREST if camera.pixel_scale() >= 1.5 else TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not _ready_sent and range(first, last + 1).all(func(i: int) -> bool: return _shown.has(i)):
		_ready_sent = true
		first_view_ready.emit()


func _exit_tree() -> void:
	for index: int in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[index])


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
	var img := SlicePainter.compose(survey, cleared)
	_lock.lock()
	_done.append([index, survey, img])
	_lock.unlock()


func _show_finished() -> void:
	_lock.lock()
	var done := _done
	_done = []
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
			add_child(sprite)
			_shown[index] = sprite
		_shown[index].texture = ImageTexture.create_from_image(item[2])


func _drop_far(first: int, last: int) -> void:
	for index: int in _shown.keys():
		if (index < first or index > last) and not _jobs.has(index):
			_shown[index].queue_free()
			_shown.erase(index)
			_surveys.erase(index)
			_stale.erase(index)
