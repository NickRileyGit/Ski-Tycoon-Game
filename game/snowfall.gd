class_name Snowfall
extends CanvasLayer
## Snow falling on the mountain and the village on days when it snows. Only at normal speed, where a day
## lasts long enough to see it. Pausing stops the flakes in the air.

const LEAST := 0.5           ## inches where you are looking, for any to show
const STORM := 14.0          ## inches that fill the air
const FADES := 3.0           ## how fast it starts and stops

var game: Game
var _air := ColorRect.new()
var _look := ShaderMaterial.new()
var _clock := 0.0
var _shown := 0.0
var _heavy := 0.0
var _moved := Vector2.ZERO
var _last := Vector2.INF     ## where the camera was

func setup(g: Game) -> void:
	game = g
	_look.shader = preload("res://game/snowfall.gdshader")
	_air.material = _look
	_air.set_anchors_preset(Control.PRESET_FULL_RECT)
	_air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_air.visible = false
	add_child(_air)

## Whether days pass slowly enough to show today's weather.
static func fits(speed: int, skipping: bool) -> bool:
	return speed <= 1 and not skipping

## Inches today on the ground in the middle of the screen. A storm can be rain at the
## bottom of the mountain and snow at the top.
func inches() -> float:
	if game.park.is_open:
		return Resort.falls_at(Terrain.height_at(game.park.park.at), game.resort.weather.today()).snow
	if game.village.is_open:
		return game.resort.weather.today().snow
	return Resort.falls_at(Terrain.height_at(game.world.centre()), game.resort.weather.today()).snow

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if not game.resort or not cam:
		return
	var here := cam.get_screen_center_position()
	if _last != Vector2.INF:
		_moved += (here - _last) * cam.zoom.x
	_last = here
	var on := fits(game.pace(), game.is_skipping())
	if game.slopes.on and not game.is_inside():
		on = false     # Flakes would look like more trail signs.
	layer = VillageView.LAYER if game.is_inside() else 1     # Over the picture, under the menus.
	var falling := inches() if on else 0.0
	# It clears at once when time speeds up, and drifts in and out otherwise.
	_shown = move_toward(_shown, 1.0 if falling >= LEAST else 0.0, dt * FADES) if on else 0.0
	_air.visible = _shown > 0.0
	if not _air.visible:
		return
	if falling >= LEAST:
		_heavy = lerpf(_heavy, clampf(sqrt(falling / STORM), 0.0, 1.0), 1.0 - exp(-dt * FADES))
	if game.pace() > 0 and not game.is_busy():
		_clock += minf(dt, 0.1)
	_look.set_shader_parameter("size", _air.size)
	_look.set_shader_parameter("moved", _moved)
	_look.set_shader_parameter("clock", _clock)
	_look.set_shader_parameter("heavy", _heavy)
	_look.set_shader_parameter("wind", game.resort.weather.today().wind * 1.6)
	_look.set_shader_parameter("shown", _shown)
