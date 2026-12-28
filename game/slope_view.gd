class_name SlopeView
extends Node
## The "Slope difficulty" button: colors the bare ground by how hard it would be to ski,
## with lines of equal height, a legend, and a readout of the ground you point at.

const NAMES := ["Green", "Blue", "Black", "Extreme"]
const RANGES := ["under 25%", "25 to 40%", "40 to 60%", "over 60%"]

var game: Game
var button: Button
var on := false

var _legend := PanelContainer.new()
var _lines := Label.new()
var _here := Label.new()

func setup(g: Game) -> void:
	game = g
	button = game.hud.button("Slope difficulty", func() -> void: show_slopes(not on))
	button.toggle_mode = true
	_build_legend()
	game.hud.root.add_child(_legend)
	game.hud.root.move_child(_legend, 0)     # Menus and cards stay on top.

func show_slopes(yes: bool) -> void:
	on = yes
	button.set_pressed_no_signal(on)
	for side: MountainView in [game.mountain, game.back_of_mountain, game.mountain_from_above]:
		side.set_slopes(on)
	game.world.labels = _labels if on else Callable()
	game.world.redraw()

func _process(_dt: float) -> void:
	_legend.visible = on and not game.is_inside()
	if not _legend.visible:
		return
	var hint := game.hud.hint_box
	_legend.position = Vector2(12, hint.position.y + hint.size.y + 8 if hint.visible else 66.0)
	_lines.text = "Lines are %d ft of height apart" % _side().line_feet()
	var p := Terrain.to_world(game._picture(get_viewport().get_mouse_position()))
	_here.text = "Point at the ground to read it" if p == Vector2.INF else read(p)

## What the ground is like at a spot, in words.
static func read(p: Vector2) -> String:
	var slope := Terrain.slope_pct_at(p) / 100.0
	return "Here: %s, %d%%, %s ft up" % [NAMES[SlopePainter.kind(slope)] if slope >= SlopePainter.FLAT else "Flat", roundi(slope * 100), Resort.coins(int(Terrain.height_at(p) * SlopePainter.FT_PER_PX))]

func _side() -> MountainView:
	return game.back_of_mountain if Terrain.from_behind else game.mountain_from_above if Terrain.from_above else game.mountain

func _labels() -> Array[Vector3]:
	return _side().height_labels()

func _build_legend() -> void:
	_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	_legend.add_child(col)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	col.add_child(grid)
	Look.heads(grid, ["Sign", "Ground", "Slope"])
	for i in NAMES.size():
		grid.add_child(_swatch(i))
		for text: String in [NAMES[i], RANGES[i]]:
			var l := Label.new()
			l.text = text
			l.add_theme_font_size_override("font_size", 21)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT     # Under the headers.
			grid.add_child(l)
	for l: Label in [_lines, _here]:
		l.add_theme_font_size_override("font_size", 21)
		col.add_child(l)
	_lines.add_theme_color_override("font_color", Look.SOFT)
	_here.custom_minimum_size.x = 250     # So the box keeps its size as you point around.

## A patch of the ground's color with its trail sign on it, drawn like on the mountain.
func _swatch(kind: int) -> Control:
	var fill: Color = MountainView.SLOPE_COLORS[["easy", "middling", "hard", "extreme"][kind]]
	var img := Image.create_empty(19, 11, false, Image.FORMAT_RGBA8)
	img.fill(MountainView.SLOPE_COLORS.edge if kind == 3 else Look.INK)
	img.fill_rect(Rect2i(1, 1, 17, 9), fill)
	var rows := SlopePainter.sign_for(kind)
	for y in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] != ".":
				img.set_pixel(x + (19 - rows[y].length()) / 2, y + 2, Color.WHITE if rows[y][x] == "#" else Look.INK)
	var out := TextureRect.new()
	out.texture = ImageTexture.create_from_image(img)
	out.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.custom_minimum_size = Vector2(38, 22)
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return out
