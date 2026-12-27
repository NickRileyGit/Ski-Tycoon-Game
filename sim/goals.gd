class_name Goals
extends RefCounted
## Things to achieve that pay tokens. To add one, put a line in LIST:
##   {"id": "fame_90", "name": "Reach a reputation of 90", "tokens": 40, "reached": func(r: Resort) -> bool: return r.buzz >= 90.0}
## Never change an id once it has shipped, because saves remember which goals were paid.

static var LIST: Array[Dictionary] = _events()

## One for the first win of each event.
static func _events() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: String in Balance.EVENTS:
		out.append({"id": k, "name": "Win the vote for the " + Balance.EVENTS[k].name, "done": "You won the vote for the " + Balance.EVENTS[k].name, "tokens": Balance.EVENTS[k].tokens,
			"reached": func(r: Resort) -> bool: return r.events[k].times_won() > 0})
	return out

## Pays for every goal reached for the first time. Looked at once a day.
static func check(r: Resort) -> void:
	for g in LIST:
		if not r.goals_done.has(g.id) and g.reached.call(r):
			r.goals_done[g.id] = r.day
			r.earn_tokens(g.tokens)
			r.news.emit("%s! You earned %s." % [g.get("done", g.name), Balance.tokens(g.tokens)])
