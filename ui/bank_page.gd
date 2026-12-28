class_name BankPage
extends RefCounted
## The bank, opened from the Money tab of the Office: your credit score, your loans and paying them back.

static func fill(office: Office, into: VBoxContainer) -> void:
	var r := office.resort
	var bank := r.bank
	var head := HBoxContainer.new()
	into.add_child(head)
	var title := office._label("The bank", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(office._button("Back to money", office.open.bind("Money")))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	into.add_child(tiles)
	tiles.add_child(office._tile("Credit score", str(roundi(bank.score)), Bank.score_name(bank.score).to_lower() + ", out of %d" % int(Balance.CREDIT_MOST), CreditGauge.color_of(bank.score)))
	var debt := bank.debt()
	tiles.add_child(office._tile("You owe", Resort.coins(debt), "coins" if debt else "no loans", Look.BAD if debt else Look.INK))
	tiles.add_child(office._tile("A new loan would cost", LoanPanel.percent(Bank.rate_at(bank.score)), "interest a year, or a bit more"))
	tiles.add_child(office._tile("The bank would lend", Resort.coins(maxi(0, bank.limit() - debt)), "coins more, if you run out"))
	into.add_child(CreditGauge.new(bank.score))
	if bank.loans.is_empty():
		into.add_child(office._label("You have no loans. If you run out of coins you have to take one, and each loan makes the next one dearer.", 23, Look.INK, true))
	else:
		_loans(office, into)
	if bank.log:
		var grid := office._grid(3, into)
		Look.heads(grid, ["What changed your score", "Date", "Points"])
		for x: Dictionary in bank.log.slice(0, 5):
			office._cells(grid, [x.text, "%s, year %d" % [r.date_text(x.day), x.day / Balance.YEAR + 1], "%+d" % x.by], Look.GOOD if x.by > 0 else Look.BAD)
	into.add_child(office._label("Paying on time and staying out of debt raise your score. New loans and missed payments lower it, and loans close together lower it most.", 21, Look.SOFT, true))

static func _loans(office: Office, into: Container) -> void:
	var r := office.resort
	var bank := r.bank
	var grid := office._grid(6, into)
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	Look.heads(grid, ["Loan", "Still owed", "Interest a year", "Due %s" % r.date_text(bank.next_payment_day()), "Payments missed", "Pay back now"])
	for l in bank.loans.slice(0, 5):
		office._cells(grid, ["%s in year %d" % [Resort.coins(l.borrowed), l.taken / Balance.YEAR + 1], Resort.coins(l.owed), LoanPanel.percent(l.rate), Resort.coins(bank.next_payment(l)), str(l.missed) if l.missed else "None"], Look.BAD if l.missed else Look.INK)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.alignment = BoxContainer.ALIGNMENT_END
		grid.add_child(row)
		for part: Array in [["A quarter", ceili(l.borrowed / 4.0)], ["All, %s" % Resort.coins(bank.pay_all_price(l)), l.owed]]:
			if part[1] >= l.owed and part[0] == "A quarter":
				continue
			var b := office._button(part[0], func() -> void:
				bank.pay_back(l, part[1])
				office.open())
			b.disabled = part[1] + bank.interest_due(l) >= r.cash
			row.add_child(b)
	if bank.loans.size() > 5:
		into.add_child(office._label("And %d more loans. They show here as you pay these off." % (bank.loans.size() - 5), 21, Look.SOFT))
