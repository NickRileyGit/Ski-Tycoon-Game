class_name BuildPanel
extends PanelContainer
## Everything you can build, opened by the Build button. What it lists depends on where you are:
## the mountain, the village or inside a terrain park.

signal picked(tool: String)
signal hovered(tool: String)   ## empty when the pointer leaves
signal toggled(on: bool)

const MOUNTAIN := {"run": "Run", "tow": "Rope tow", "double": "Chairlift", "chalet": "Chalet", "parking": "Parking", "hut": "Warming hut", "snowmaker": "Snowmaker", "park": "Terrain park"}
const COLUMNS := 4

var tiles := {}
var _heads := {}
var _grids := {}

func _init() -> void:
	visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	for part: String in ["mountain", "village", "park"]:
		var head := Label.new()
		head.add_theme_font_size_override("font_size", 25)
		col.add_child(head)
		_heads[part] = head
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		col.add_child(grid)
		_grids[part] = grid
	for t: String in MOUNTAIN:
		_grids.mountain.add_child(_tile(t, MOUNTAIN[t]))
	for t: String in Balance.SHOPS:
		_grids.village.add_child(_tile(t, Balance.SHOPS[t].name))
	for t: String in Balance.FEATURES:
		_grids.park.add_child(_tile(t, Balance.FEATURES[t].name))

## where: "mountain", "village" or "park". The mountain lists the village's shops too.
## park is the one you are in, and has_village says whether there is a chalet to build shops around.
func open(where: String, cash: int, has_village: bool, park := {}) -> void:
	for part: String in _grids:
		_grids[part].visible = part == where or where == "mountain" and part == "village"
		_heads[part].visible = _grids[part].visible
	_heads.mountain.text = "On the mountain"
	_heads.village.text = "In the village" if has_village else "In the village, once you have a chalet"
	_heads.park.text = "In this park"
	for t: String in tiles:
		var locked: bool = Balance.SHOPS.has(t) and not has_village
		var note := _price(t)
		if where == "park" and Balance.FEATURES.has(t) and park.level < Balance.FEATURES[t].level:
			locked = true
			note = "Needs an upgrade"
		var label: Label = tiles[t].get_meta("note")
		tiles[t].disabled = locked
		label.text = note
		label.add_theme_color_override("font_color", Color("8a91b0") if locked else Look.BAD if _least(t) > cash else Look.SOFT)
		tiles[t].get_meta("name").add_theme_color_override("font_color", Color("8a91b0") if locked else Look.INK)
	visible = true
	reset_size()
	toggled.emit(true)

func close() -> void:
	if visible:
		visible = false
		hovered.emit("")
		toggled.emit(false)

func _tile(t: String, title: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(156, 60)
	b.pressed.connect(func() -> void: picked.emit(t))
	b.mouse_entered.connect(func() -> void: hovered.emit(t))
	b.mouse_exited.connect(func() -> void: hovered.emit(""))
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", -3)
	b.add_child(col)
	for part: Array in [["name", title, 23], ["note", "", 19]]:
		var l := Label.new()
		l.text = part[1]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", part[2])
		col.add_child(l)
		b.set_meta(part[0], l)
	tiles[t] = b
	return b

## Coins for the smallest one you could build. A run has no set price.
func _least(t: String) -> int:
	match t:
		"run": return 0
		"tow", "double": return Balance.LIFTS[t].base + Balance.LIFTS[t].per_ft * Balance.LIFTS[t].min_ft
		"snowmaker": return Balance.SNOWMAKER.cost
		"park": return Balance.PARK_LEVELS[0].cost
	return (Balance.BUILDINGS.get(t, Balance.SHOPS.get(t, Balance.FEATURES.get(t)))).cost

func _price(t: String) -> String:
	if t == "run":
		return "From %d a foot" % run_foot(0.0)
	return ("From %s" if t in ["tow", "double"] else "%s") % Resort.coins(_least(t))

## Coins for a foot of run. trees is the share of it that goes through forest.
static func run_foot(trees: float) -> int:
	return roundi((Balance.GRADE_COST + Balance.TREE_COST * trees) * 2.4 / 8.0 / Balance.FT_PER_PX)
