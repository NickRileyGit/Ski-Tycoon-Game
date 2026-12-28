class_name WinterGoals
extends RefCounted
## Each fall you are offered three goals and pick one. The second is harder than the first, and the third is
## harder still and pays the most. They are sized from last winter, so they stay a challenge as you grow.
## To add a kind, put a line in KINDS and, if it needs one, a line in _now, _start and text.

signal offered

## steps: how far each of the three goals goes past last winter. add means points on top, otherwise it multiplies.
## at_once: reaching it counts right away. The others are judged when winter ends.
const KINDS := {
	"early": {"steps": [172, 157, 146], "at_once": true},
	"crowd": {"steps": [1.03, 1.12, 1.25]},
	"record": {"steps": [1.08, 1.22, 1.4], "at_once": true},
	"happy": {"steps": [2, 5, 9], "add": true},
	"profit": {"steps": [1.05, 1.2, 1.4]},
	"fame": {"steps": [1, 3, 6], "add": true},
	"runs": {"steps": [0.04, 0.08, 0.15], "at_once": true},
	"days": {"steps": [3, 8, 15], "add": true, "at_once": true},
	"crews": {"steps": [56, 65, 75]},
	"unbroken": {"steps": [1, 1, 1]},
}
const HARD := ["Within reach", "A real push", "Hard"]

var resort: Resort
var seed_value := 0
var offers: Array[Dictionary] = []   ## {kind, target, coins, tokens}
var year := 0                        ## the winter they are for
var picked := -1
var done := false                    ## the goal was reached and paid
var past: Array[Dictionary] = []     ## the goals you picked, each with {year, won}

func _init(r: Resort, seed_: int) -> void:
	resort = r
	seed_value = seed_

## You can pick from Sept 1 until winter starts.
func can_pick() -> bool:
	return offers.size() > 0 and year == resort.year() and picked < 0 and not resort.in_season() and resort.day_of_year() < Balance.EARLIEST_OPEN + 60

func pick(i: int) -> void:
	if can_pick():
		picked = i
		resort.changed.emit()

func current() -> Dictionary:
	return offers[picked] if picked >= 0 and year == resort.year() else {}

func new_day() -> void:
	var t := resort.day_of_year()
	if t >= Balance.FALL and t < Balance.EARLIEST_OPEN and year != resort.year() and resort.runs and resort.lifts and not resort.in_season():
		_offer()
	var g := current()
	if g and not done and KINDS[g.kind].get("at_once", false) and _now(g) >= _aim(g):
		_win(g)

## Winter is over. Returns how it went, for the report, or {} if you had no goal.
func finish() -> Dictionary:
	var g := current()
	if g.is_empty():
		return {}
	if not done and _now(g) >= _aim(g):
		_win(g)
	# The goal itself is kept, not its words, because the dates in them depend on the country.
	var out := g.duplicate()
	out.merge({"year": year, "won": done})
	past.append(out)
	return out

func _win(g: Dictionary) -> void:
	done = true
	if g.tokens:
		resort.earn_tokens(g.tokens)
	else:
		resort.cash += g.coins
		resort.season.income.goals = g.coins
	resort.news.emit("Winter goal reached! You earned %s." % prize(g))

static func prize(g: Dictionary) -> String:
	return Balance.tokens(g.tokens) if g.tokens else "%s coins" % Resort.coins(g.coins)

func times_won() -> int:
	return past.filter(func(p: Dictionary) -> bool: return p.won).size() + int(done and (past.is_empty() or past[-1].year != year))

# ---------------------------------------------------------------- the goals

func text(g: Dictionary) -> String:
	var n := Resort.coins(g.target)
	match g.kind:
		"early": return "Open by %s" % resort.date_text(g.target)
		"crowd": return "Average %s skiers a day" % n
		"record": return "Welcome %s skiers in one day" % n
		"happy": return "Average %s happiness" % n
		"profit": return "Earn %s coins of profit" % n
		"fame": return "End winter with a reputation of %s" % n
		"runs": return "Own %s runs" % n
		"days": return "Be open for %s days" % n
		"unbroken": return "Get through winter without a lift breaking down"
		"crews": return "End winter with every crew's mood at %s or more" % n
	return ""

## How it is going, in words.
func progress(g: Dictionary) -> String:
	if done:
		return "Reached"
	if g.kind == "early":
		return "Waiting for opening day" if resort.season.days_open == 0 else "Opened %s" % resort.season.first_day
	if g.kind == "unbroken":
		var n: int = resort.season.get("breakdowns", 0)
		return "No breakdowns so far" if n == 0 else "%d breakdown%s" % [n, "" if n == 1 else "s"]
	return "%s of %s so far" % [Resort.coins(int(_now(g))), Resort.coins(g.target)]

## 0 to 1.
func share(g: Dictionary) -> float:
	return 1.0 if done else clampf(_now(g) / maxf(1.0, _aim(g)), 0.0, 1.0)

func _aim(g: Dictionary) -> float:
	return 1.0 if g.kind == "early" else float(g.target)

func _now(g: Dictionary) -> float:
	var s := resort.season
	match g.kind:
		# Yesterday is the last day that was counted.
		"early": return float(s.days_open > 0 and resort.day_of_year() - s.days_open <= g.target)
		"crowd": return floorf(s.visitors / float(maxi(1, s.days_open)))
		"record": return s.best_day
		"happy": return floorf(s.happy_sum / maxi(1, s.visitors))
		"profit": return Resort.profit(s)
		"fame": return roundf(resort.buzz)
		"runs": return resort.runs.filter(func(r: Dictionary) -> bool: return not Resort.is_park(r)).size()
		"days": return s.days_open
		"crews": return resort.staff.lowest_mood()
		"unbroken": return float(not resort.season.has("breakdowns"))
	return 0.0

## Winters from before the game got harder brought more skiers and money than the same resort does now.
const EASED := {"crowd": 0.85, "record": 0.85, "profit": 0.8}

## For a save from back then: the goals on offer, or already picked, are brought into line.
func ease() -> void:
	for o in offers:
		o.target = ceili(o.target * EASED.get(o.kind, 1.0))

## What last winter managed, which is where each goal starts from. Below 0 means it makes no sense now.
func _start(kind: String) -> float:
	var l := resort.last_season
	var any: bool = l.size() > 0 and l.days_open > 30
	match kind:
		"early": return 0.0
		"crowd": return l.visitors / float(l.days_open) if any else 75.0
		"record": return l.best_day if any else 150.0
		"happy": return (l.happy if l.happy < 86.0 else -1.0) if any else 50.0
		"profit": return (l.profit - l.income.get("games", 0) - l.income.get("goals", 0) if l.profit > 50_000 else -1) if any else 200_000.0
		"fame": return resort.buzz if any and resort.buzz < 90.0 else -1.0
		"runs": return resort.all_of("run").filter(func(r: Dictionary) -> bool: return not Resort.is_park(r)).size()
		"days": return (l.days_open if l.days_open < 185 else -1) if any else 140.0
		"unbroken": return 0.0 if resort.lifts.size() >= 3 else -1.0
		"crews": return 0.0 if resort.staff.total(resort.staff.needed) >= 15 else -1.0
	return -1.0

func _target(kind: String, level: int) -> int:
	var from := _start(kind)
	if from > 0.0 and resort.last_season and not resort.last_season.has("harder"):
		from *= EASED.get(kind, 1.0)
	var step: float = KINDS[kind].steps[level]
	match kind:
		"early", "crews", "unbroken": return int(step)
		"runs": return int(from) + maxi(level + 1, roundi(from * step))
	var n := from + step if KINDS[kind].get("add", false) else from * step
	if kind == "profit":
		return ceili(n / 10_000.0) * 10_000
	if kind in ["crowd", "record"] and n > 500.0:
		return ceili(n / 50.0) * 50
	return ceili(n)

func _offer() -> void:
	year = resort.year()
	picked = -1
	done = false
	offers.clear()
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([seed_value, year])
	var kinds := KINDS.keys().filter(func(k: String) -> bool: return _start(k) >= 0.0)
	var last := resort.last_season
	var coins: float = maxf(Balance.GOAL_COINS, last.get("profit", 0) * Balance.GOAL_SHARE)
	for level in 3:
		var fits := kinds.filter(func(k: String) -> bool: return level == 0 or k != "unbroken" and (k != "early" or not resort.snowmakers.is_empty()))
		var kind: String = fits[luck.randi() % fits.size()]
		kinds.erase(kind)
		offers.append({"kind": kind, "target": _target(kind, level), "coins": int(coins * Balance.GOAL_PAYS[level] / 5000.0) * 5000 if level < 2 else 0, "tokens": Balance.GOAL_TOKENS if level == 2 else 0})
	offered.emit()

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"seed": seed_value, "offers": offers.duplicate(true), "year": year, "picked": picked, "done": done, "past": past.duplicate(true)}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	seed_value = d.seed
	offers.assign(d.offers)
	year = d.year
	picked = d.picked
	done = d.done
	past.assign(d.past)
	return true
