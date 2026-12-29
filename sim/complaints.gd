class_name Complaints
extends RefCounted
## What skiers grumble about out loud. Picks the complaint that hurts reputation most and hasn't been heard lately.
## It only reports: the points come from SkiDay.losses. Too few runs is left out, because that caps reputation
## at every small resort and would come up all the time.

## [when it starts, when it is bad, a detail for when it starts]
const WORDS := {
	"cold": ["Skiers are getting cold!", "Skiers are freezing!", "They have nowhere to warm up."],
	"lines": ["Skiers are tired of waiting in line", "Skiers are mad about long lift lines!", ""],
	"snow": ["Skiers say the snow is rough", "Skiers are mad about the poor snow!", ""],
	"crowds": ["Skiers say the runs are crowded", "Skiers are mad about crowded runs!", ""],
	"food": ["Skiers can't find a seat for lunch", "Hungry skiers are mad: the chalet is full!", ""],
	"price": ["Skiers say tickets cost too much", "Skiers are mad about the ticket price!", ""],
	"menu": ["Skiers say lunch costs too much", "Skiers are mad about food and drink prices!", ""],
	"parking": ["Skiers don't like paying to park", "Skiers are mad about the parking fee!", ""],
	"shop_prices": ["Skiers say the village is expensive", "Skiers are mad about prices in the village!", ""],
	"staff": ["Skiers say your staff are grumpy", "Skiers are mad about rude staff!", ""],
	"storm": ["Skiers want the steep runs open", "Skiers are mad that steep runs are closed!", ""],
	"rental": ["Skiers can't find gear to rent", "Skiers are mad: there's no gear to rent!", ""],
	"help": ["Skiers have nobody to ask for help", "Skiers are mad: nobody is there to help!", ""],
	"school": ["Beginners can't get a ski lesson", "Beginners are mad: there are no lessons!", ""],
	"coffee": ["Skiers can't get a coffee", "Skiers are mad: there's no coffee!", ""],
	"pools": ["Skiers have nowhere to relax", "Skiers are mad: there's nowhere to relax!", ""],
	"gift": ["Skiers have nowhere to buy gifts", "Skiers are mad: there's no gift shop!", ""],
}

var resort: Resort
var _told := {}        ## complaint -> [day, whether it was bad]. Not saved: after loading you hear them again

func _init(r: Resort) -> void:
	resort = r

## The complaint to show today, or {} when nobody has anything new to say: about, title, detail, bad.
func hear() -> Dictionary:
	if not resort.in_season() or not resort.today.get("open", false):
		return {}
	for crew: String in resort.staff.crews:
		if resort.staff.on_strike(crew) and _is_new("strike", true):
			_told.strike = [resort.day, true]
			return {"about": "strike", "title": "Skiers are mad about the strike!", "detail": "It costs you reputation every day.", "bad": true}
	var losses: Dictionary = resort.today.losses
	var worst := ""
	for k: String in WORDS:
		if losses.get(k, 0.0) >= Balance.GRUMBLE and _is_new(k, losses[k] >= Balance.ANGRY) and losses[k] > losses.get(worst, 0.0):
			worst = k
	if worst == "":
		return {}
	var bad: bool = losses[worst] >= Balance.ANGRY
	_told[worst] = [resort.day, bad]
	return {"about": worst, "title": WORDS[worst][int(bad)], "detail": _detail(worst, bad), "bad": bad}

## Bad reviews about one thing today: more when it is worse and when more people were there to see it.
func reviews(k: String) -> int:
	return ceili(sqrt(resort.today.visitors) * resort.today.losses[k] * Balance.REVIEWS)

## The same complaint waits a while, unless it has turned from a grumble into anger.
func _is_new(k: String, bad: bool) -> bool:
	return not _told.has(k) or resort.day - _told[k][0] >= Balance.GRUMBLE_AGAIN or bad and not _told[k][1]

func _detail(k: String, bad: bool) -> String:
	if bad:
		var n := reviews(k)
		return "You got %d bad review%s today." % [n, "" if n == 1 else "s"]
	if k == "lines":
		var minutes := roundi(resort.today.wait)
		return "The wait is about %d minute%s." % [minutes, "" if minutes == 1 else "s"]
	return WORDS[k][2]
