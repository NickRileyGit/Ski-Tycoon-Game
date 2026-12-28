class_name CreditGauge
extends Control
## The credit score on a bar from bad to excellent, in square pixels. The gap in the bar marks each step.

const PX := 4.0
const COLORS := [Color("c8322a"), Color("e8823a"), Color("ffd23f"), Color("7cc25a"), Color("1f8a45")]

var score := 0.0

func _init(score_: float) -> void:
	score = score_
	custom_minimum_size = Vector2(300, 62)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func color_of(x: float) -> Color:
	return Look.BAD if x < Balance.CREDIT_NAMES[1][0] else Color("b06a00") if x < Balance.CREDIT_NAMES[2][0] else Look.INK if x < Balance.CREDIT_NAMES[3][0] else Look.GOOD

func _at(x: float) -> float:
	return snappedf(remap(x, Balance.CREDIT_LEAST, Balance.CREDIT_MOST, 0.0, size.x), PX)

func _draw() -> void:
	var names := Balance.CREDIT_NAMES
	var f := get_theme_default_font()
	draw_rect(Rect2(0, 16, size.x, 20), Look.INK)
	for i in names.size():
		var from := _at(names[i][0]) + PX
		var to := (_at(names[i + 1][0]) if i + 1 < names.size() else size.x - PX)
		draw_rect(Rect2(from, 20, to - from, 12), COLORS[i])
		draw_string(f, Vector2(from, 56), names[i][1], HORIZONTAL_ALIGNMENT_CENTER, to - from, 19, Look.INK if names[i][1] == Bank.score_name(score) else Look.SOFT)
	var x := clampf(_at(score), PX * 3, size.x - PX * 3)
	for i in 3:
		draw_rect(Rect2(x - PX * (2.5 - i), 4 + PX * i, PX * (5 - i * 2), PX), Look.INK)
	draw_rect(Rect2(x - PX / 2, 16, PX, 20), Look.INK)
