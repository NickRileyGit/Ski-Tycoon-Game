class_name EventEvening
extends CanvasLayer
## The evening of an event's first and last day: it gets dark over the resort and fireworks go up. Bigger events
## get more and bigger ones, the X Games add searchlights, and the Olympics light up the rings in the sky.

## How much of the day has passed when each scene plays: the opening, then the final. Night scenes wait for the dark.
const SHOW_AT := {"regional": [0.56, 0.4], "national": [0.6, 0.4], "xgames": [0.6, 0.6], "olympics": [0.6, 0.6]}
const DARK := {"regional": "686cb4", "national": "5d6ab0", "xgames": "6a4fb0", "olympics": "4c58a4"}
const EVERY := [0.75, 0.42, 0.28, 0.17]    ## seconds from one firework to the next, by step on the ladder
const SIZE := [30.0, 40.0, 48.0, 60.0]
const STARTS := 0.62
const ENDS := 0.92

var game: Game
var _dark := ColorRect.new()
var _stage := Stage.new()
var _clock := 0.0
var _next := 0.0
var _up: Array[Dictionary] = []    ## {born, at, r, col, kind}. at is a place on the mountain's picture, or on the screen inside
var _inside := false
var _rings: Array[Texture2D] = []

func setup(g: Game) -> void:
	game = g
	_dark.material = CanvasItemMaterial.new()
	_dark.material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark)
	_stage.tall = 400.0
	_stage.hide_people()
	add_child(_stage)
	visible = false

## 0 in daylight, 1 at night.
static func dark(part: float) -> float:
	return smoothstep(0.48, 0.6, part) * (1.0 - smoothstep(0.94, 1.0, part))

func _process(dt: float) -> void:
	var event: Contest = game.big_day() if game.resort else null
	var night := dark(game.part) if event else 0.0
	visible = night > 0.0
	if not visible:
		_up.clear()
		return
	layer = VillageView.LAYER if game.is_inside() else 1     # Over the picture, under the menus.
	if _inside != game.is_inside():
		_inside = game.is_inside()
		_up.clear()
	_dark.color = Color.WHITE.lerp(Color(DARK[event.key]), night)
	if game.pace() > 0 and not game.is_busy():
		dt = minf(dt, 0.1)
		_clock += dt
		_next -= dt
		if _next <= 0.0 and game.part > STARTS and game.part < ENDS:
			_send_up(EventDressing.step(event.key))
	_draw_sky(event.key, night)

## One more on its way. The last stretch is twice as busy.
func _send_up(step: int) -> void:
	var last := game.part > lerpf(STARTS, ENDS, 0.7)
	_next = EVERY[step] * randf_range(0.6, 1.4) * (0.5 if last else 1.0)
	var size := _stage.size
	var spot := Vector2(randf_range(0.08, 0.92) * size.x, (randf_range(0.12, 0.3) if _inside else randf_range(0.16, 0.5)) * size.y)
	var kinds := ["ball", "ball", "ring", "willow", "crackle"].slice(0, step + 2)
	_up.append({"born": _clock + 0.8, "at": spot if _inside else game._picture(spot), "r": SIZE[step] * randf_range(0.7, 1.2),
		"col": Color(Stage.SPARKS[randi() % Stage.SPARKS.size()]), "kind": kinds.pick_random()})

func _draw_sky(key: String, night: float) -> void:
	var s := _stage
	s.begin()
	var step := EventDressing.step(key)
	s.on(Stage.SHINE, 0.0)
	if step >= 2:
		var cols: Array = EventDressing.COLORS.xgames if key == "xgames" else ["ffffff"]
		for k in 6:
			var x := lerpf(s.left, s.right, (k + 0.5) / 6.0)
			# From behind the village, or from the foot of the mountain.
			s.beam(Vector2(x, lerpf(s.top, s.bottom, 0.36) if _inside else s.bottom), sin(_clock * 0.7 + k * 1.9) * 0.07, 340.0, 26.0, Color(Color(cols[k % cols.size()]), 0.3 * night))
	if key == "olympics":
		_draw_rings(s, smoothstep(STARTS, STARTS + 0.06, game.part) * (1.0 - smoothstep(ENDS, 0.96, game.part)))
	for at in _lamps():
		var spot := (at - s.size / 2.0) / s.scale_by
		if absf(spot.x) < s.right + 30.0 and absf(spot.y) < s.bottom + 30.0:
			s.glow(spot, 34.0, Color(1.0, 0.72, 0.35, 0.55 * night))
	_up = _up.filter(func(f: Dictionary) -> bool: return _clock - f.born < 3.0)
	for sparks: bool in [false, true]:
		s.on(Stage.FAR if sparks else Stage.SHINE, 0.0)
		for f in _up:
			var spot: Vector2 = f.at if _inside else get_viewport().get_canvas_transform() * f.at
			spot = (spot - s.size / 2.0) / s.scale_by
			s.burst(sparks, _clock, f.born, spot, f.r, f.col, f.kind, spot.y + 130.0)

## Places on the screen that are lit at night: street lamps and signs in the village, buildings and lifts on the mountain.
func _lamps() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if game.village.is_open:
		return game.village.lamps()
	if game.is_inside():
		return out
	var to_screen := get_viewport().get_canvas_transform()
	for b in game.resort.buildings:
		if b.kind != "parking" and not Terrain.is_hidden(b.at):
			out.append(to_screen * Terrain.to_picture(b.at))
			if b == game.village.main_chalet():
				out.append(to_screen * (Terrain.to_picture(b.at) + Vector2(0, 34)))     # The gate.
	for l in game.resort.lifts:
		for at: Vector2 in [l.bottom, l.top]:
			if not Terrain.is_hidden(at):
				out.append(to_screen * Terrain.to_picture(at))
	return out

func _draw_rings(s: Stage, bright: float) -> void:
	if bright <= 0.0:
		return
	if _rings.is_empty():
		for im in Scenery.rings(20.0, 4.0, Color.TRANSPARENT, "b9c4e6"):
			_rings.append(ImageTexture.create_from_image(im))
	var at := Vector2(-_rings[0].get_width() / 2.0, s.top + 44.0)
	s.glow(Vector2(0, at.y + 30.0), 110.0, Color(0.5, 0.6, 1.0, 0.25 * bright))
	s.on(Stage.NEAR, 0.0)
	for i in 5:
		s.pic(_rings[i], at, Color(1, 1, 1, clampf(bright * 5.0 - i, 0.0, 1.0) * (0.9 + 0.1 * sin(_clock * 3.0 + i))))
	s.on(Stage.SHINE, 0.0)
