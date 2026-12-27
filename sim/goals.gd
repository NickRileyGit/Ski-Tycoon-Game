class_name Goals
extends RefCounted
## Things to achieve that pay tokens. None are in the game yet. To add one, put a line in LIST:
##   {"id": "fame_90", "name": "Reach a reputation of 90", "tokens": 40, "reached": func(r: Resort) -> bool: return r.buzz >= 90.0}
## Never change an id once it has shipped, because saves remember which goals were paid.

static var LIST: Array[Dictionary] = []

## Pays for every goal reached for the first time. Looked at once a day.
static func check(r: Resort) -> void:
	for g in LIST:
		if not r.goals_done.has(g.id) and g.reached.call(r):
			r.goals_done[g.id] = r.day
			r.earn_tokens(g.tokens)
			r.news.emit("%s! You earned %s." % [g.name, Balance.tokens(g.tokens)])
