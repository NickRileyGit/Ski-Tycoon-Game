extends SceneTree
## godot --headless --path . -s tests/balance_report.gd
## Plays two years on several plots and winters, and prints how the money goes.

func _init() -> void:
	var t: Object = LandSource.new()
	for x in range(-4, 13):
		var s := Land.survey(t, Vector2i(x, 3))
		print("plot ", x, " ", s.ground, " drop ", s.drop_ft, " rocky ", snappedf(s.rocky, 0.01), " g/b/k ", snappedf(s.gentle, 0.01), " ", snappedf(s.steady, 0.01), " ", snappedf(s.steep, 0.01))
	for seed_value in range(1, 9):
		var plot := Vector2i([2, 3, 4, 5, -3, 8, -2, 11][seed_value - 1], 3)
		for second: bool in [true, false]:
			var r := Resort.new(t, seed_value)
			var why := Autopilot.open_first_hill(r, plot, "tow", second)
			var left := r.cash
			Autopilot.run_days(r, Balance.LATEST_CLOSE + 1)
			tell("plot %d %s %s left %d" % [plot.x, "2 runs" if second else "1 run", why, left], r)
			# Second summer: a chairlift, a run under it, and more parking.
			var chair := Autopilot.best_lift(r, plot, "double")
			if chair.is_empty():
				print("    no chairlift: ", r.cash)
				continue
			r.build(chair)
			why = r.build(Autopilot.draw_run(r, chair.item.top, chair.item.bottom, "steady"))
			why += Autopilot.place(r, "parking", chair.item.bottom)
			left = r.cash
			Autopilot.run_days(r, Balance.YEAR)
			tell("    + chair %d ft for %d %s left %d" % [chair.item.length_ft, chair.cost, why, left], r)
	quit()

func tell(head: String, r: Resort) -> void:
	var l := r.last_season
	print("%s | %s open %d skiers %d best %d away %d happy %d worst %s | profit %d cash %d%s" % [head, l.winter + " " + l.first_day + "-" + l.final_day, l.days_open,
		l.visitors, l.best_day, l.turned_away, l.happy, l.worst, l.profit, r.cash, " BROKE" if r.over else ""])
