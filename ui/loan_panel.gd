class_name LoanPanel
extends Control
## Out of coins: pick a loan. It covers the whole screen, and the game waits until you have one.

signal signed(loan: Dictionary)

var _panel := PanelContainer.new()

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(Look.INK, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	middle.add_child(_panel)

func ask(r: Resort) -> void:
	for c in _panel.get_children():
		_panel.remove_child(c)
		c.queue_free()
	var bank := r.bank
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)
	col.add_child(BankBanner.new("You're out of coins", "Take out a loan to keep the resort running." if r.cash == 0 else "You are %s coins below 0. Take out a loan to carry on." % Resort.coins(-r.cash)))
	var score := HBoxContainer.new()
	score.add_theme_constant_override("separation", 20)
	col.add_child(score)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -4)
	words.add_child(_label("Your credit score", 20, Look.SOFT))
	words.add_child(_label("%d, %s" % [roundi(bank.score), Bank.score_name(bank.score).to_lower()], 34, CreditGauge.color_of(bank.score)))
	score.add_child(words)
	score.add_child(CreditGauge.new(bank.score))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	Look.heads(grid, ["Loan", "You get", "Interest a year", "Due %s" % r.date_text(bank.next_payment_day()), "You pay back in all", ""])
	for o in bank.offers():
		var first := bank.next_payment({"owed": o.amount, "rate": o.rate, "paid_to": r.day, "slices": Balance.LOAN_SLICES})
		var i := 0
		for text: String in [o.name, Resort.coins(o.amount), percent(o.rate), Resort.coins(first), Resort.coins(bank.total_cost(o))]:
			var l := _label(text, 24, Look.BAD if i == 2 and o.rate >= Balance.LOAN_DEAR else Look.INK)
			if i:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(l)
			i += 1
		var b := Button.new()
		b.text = "Take this one"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 42
		b.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Look.INK))
		b.pressed.connect(func() -> void:
			visible = false
			signed.emit(bank.borrow(o)))
		grid.add_child(b)
	var after := maxf(Balance.CREDIT_LEAST, bank.score - bank.loan_hit())
	col.add_child(_label("Interest is due on the 1st of every month. In the ski months you also pay back part of the loan.", 21, Look.SOFT))
	col.add_child(_label("A new loan takes your credit score to %d. If you ran out again then, interest would start at %s." % [roundi(after), percent(Bank.rate_at(after))], 21, Look.SOFT))
	move_to_front()
	visible = true

static func percent(x: float) -> String:
	return "%d%%" % roundi(x * 100.0)

func _label(text: String, font_size: int, color := Look.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
