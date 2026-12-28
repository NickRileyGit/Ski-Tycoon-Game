class_name Bank
extends RefCounted
## The bank: loans for a resort that runs out of coins, and the credit score that sets what they cost.
##
## How it works:
## 1. At 0 coins or less you have to take out a loan before the next day can start. You choose how big.
## 2. Interest is due on the 1st of every month. In the ski months you also pay back a slice of the loan.
## 3. Every new loan lowers your credit score, more so if you had others lately. So does a missed payment.
##    Paying on time, paying a loan off and staying out of debt raise it.
## 4. The lower your score, the higher the interest on the next loan and the less the bank will lend.
## 5. Once it won't lend more, you can be below 0 coins for Balance.BROKE_DAYS ski days. Then the resort closes.
## Every number is in Balance.

signal refused                        ## out of coins, and the bank won't lend

const LOG_LENGTH := 8

var resort: Resort
var score := Balance.CREDIT_START
var loans: Array[Dictionary] = []     ## {id, borrowed, owed, rate, taken, paid_to, slices, missed}. paid_to: the day interest is paid up to. slices: payments left
var taken: Array[int] = []            ## the days loans were taken, for how often you needed one lately
var log: Array[Dictionary] = []       ## the latest changes to the score: {day, text, by}
var told := false                     ## the player knows the bank said no

func _init(r: Resort) -> void:
	resort = r

## A save from before there was a bank. Good winters in the past count for something.
func move_in() -> void:
	var good := resort.seasons.filter(func(s: Dictionary) -> bool: return s.get("profit", 0) > 0).size()
	score = minf(Balance.CREDIT_MOVE_IN, Balance.CREDIT_START + good * 20.0)

# ---------------------------------------------------------------- what a loan costs

static func score_name(x: float) -> String:
	var out := ""
	for s: Array in Balance.CREDIT_NAMES:
		if x >= s[0]:
			out = s[1]
	return out

## Interest a year at a credit score, as a share of the loan.
static func rate_at(x: float) -> float:
	var steps := Balance.CREDIT_RATES
	for i in range(1, steps.size()):
		if x <= steps[i][0]:
			return lerpf(steps[i - 1][1], steps[i][1], clampf(inverse_lerp(steps[i - 1][0], steps[i][0], x), 0.0, 1.0))
	return steps[-1][1]

func debt() -> int:
	return loans.reduce(func(n: int, l: Dictionary) -> int: return n + int(l.owed), 0)

## What was paid for the land and everything on it.
func worth() -> int:
	var n := 0
	for plot: Vector2i in resort.plots:
		n += resort.plots[plot]
	for part: Array in [resort.runs, resort.lifts, resort.buildings, resort.snowmakers, resort.shops]:
		for item: Dictionary in part:
			n += int(item.get("paid", 0) * Balance.LOAN_BUILT)
	return n

## The most the bank lets you owe.
func limit() -> int:
	var trust := remap(score, Balance.CREDIT_LEAST, Balance.CREDIT_MOST, Balance.LOAN_TRUST[0], Balance.LOAN_TRUST[1])
	return int((Balance.LOAN_BASE + worth() * Balance.LOAN_SHARE) * trust)

func recent() -> int:
	return taken.filter(func(d: int) -> bool: return resort.day - d < Balance.CREDIT_MEMORY).size()

## What taking a loan today does to the score.
func loan_hit() -> int:
	return mini(Balance.CREDIT_LOAN + recent() * Balance.CREDIT_LOAN_AGAIN, Balance.CREDIT_LOAN_MOST)

## Up to three sizes: {name, amount, rate}. Bigger loans cost a little more. Empty if the bank won't lend enough.
func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var room := limit() - debt()
	var short := maxi(0, -resort.cash)
	var spare := maxf(Balance.LOAN_SPARE, worth() * Balance.LOAN_SPARE_SHARE)
	for o: Array in Balance.LOAN_SIZES:
		var amount := _round_up(short + spare * o[1])
		if amount <= room:
			out.append({"name": o[0], "amount": amount, "rate": rate_at(score) + o[2]})
	return out

static func _round_up(n: float) -> int:
	var step := 1000
	while n > step * 100:
		step *= 10
	return ceili(n / step) * step

## Out of coins, and the bank will help. The next day has to wait until you have picked a loan.
func is_asking() -> bool:
	return resort.cash <= 0 and not resort.over and not resort.plots.is_empty() and not offers().is_empty()

func is_refusing() -> bool:
	return resort.cash <= 0 and not resort.over and not resort.plots.is_empty() and offers().is_empty()

func borrow(offer: Dictionary) -> Dictionary:
	var l := {"id": resort.next_id, "borrowed": offer.amount, "owed": offer.amount, "rate": offer.rate, "taken": resort.day, "paid_to": resort.day,
		"slices": Balance.LOAN_SLICES, "missed": 0}
	resort.next_id += 1
	_change(-loan_hit(), "New loan of %s coins" % Resort.coins(offer.amount))
	loans.append(l)
	taken.append(resort.day)
	resort.cash += offer.amount
	resort.changed.emit()
	return l

# ---------------------------------------------------------------- paying back

func interest_due(l: Dictionary, day := resort.day) -> int:
	return ceili(l.owed * l.rate * (day - l.paid_to) / float(Balance.YEAR))

## The part of the loan itself that is due on a day. Nothing in summer, when no coins come in.
static func slice_due(l: Dictionary, day: int) -> int:
	var t := day % Balance.YEAR
	return ceili(l.owed / float(l.slices)) if t >= Balance.SEASON_START and t <= Balance.SEASON_END else 0

func next_payment_day(from := resort.day) -> int:
	var d := from + 1
	while not _is_first(d):
		d += 1
	return d

func _is_first(day: int) -> bool:
	return resort.date_text(day).ends_with(" 1")

func next_payment(l: Dictionary) -> int:
	var d := next_payment_day()
	return interest_due(l, d) + slice_due(l, d)

## Everything a loan taken today would cost by the time it is paid off, if no payment is missed.
func total_cost(offer: Dictionary) -> int:
	var l := {"owed": offer.amount, "rate": offer.rate, "paid_to": resort.day, "slices": Balance.LOAN_SLICES}
	var total := 0
	var d := resort.day
	while l.owed > 0:
		d = next_payment_day(d)
		var part := slice_due(l, d)
		total += interest_due(l, d) + part
		l.owed -= part
		l.paid_to = d
		l.slices -= int(part > 0)
	return total

func pay_all_price(l: Dictionary) -> int:
	return l.owed + interest_due(l)

## Pays back early: the interest so far, and this much of the loan. Paying it off saves the rest of the interest.
func pay_back(l: Dictionary, amount: int) -> String:
	amount = mini(amount, l.owed)
	var interest := interest_due(l)
	# With nothing left, you would need another loan at once.
	if amount + interest >= resort.cash:
		return "You need %s coins for that, and a few to spare." % Resort.coins(amount + interest)
	_pay(l, interest, amount)
	resort.changed.emit()
	return ""

func _pay(l: Dictionary, interest: int, part: int) -> void:
	resort.cash -= interest + part
	if interest:
		resort.book("costs", "interest", interest)
	l.paid_to = resort.day
	l.owed -= part
	if l.owed <= 0:
		loans.erase(l)
		# Borrowing and paying straight back is no way to look reliable.
		if resort.day - l.taken >= Balance.CREDIT_PROVEN:
			_change(Balance.CREDIT_PAID_OFF, "Loan paid off")
		resort.news.emit("You paid off a loan of %s coins." % Resort.coins(l.borrowed))

func new_day() -> void:
	taken.assign(taken.filter(func(d: int) -> bool: return resort.day - d < Balance.CREDIT_MEMORY))
	if _is_first(resort.day):
		_monthly()
	if resort.cash > 0:
		told = false
	elif is_refusing() and not told:
		told = true
		refused.emit()

func _monthly() -> void:
	if loans.is_empty():
		if resort.cash > 0 and resort.plots:
			_change(Balance.CREDIT_NO_DEBT, "A month without debt")
		return
	var missed := 0
	# The dearest loan first.
	var order := loans.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rate > b.rate)
	for l: Dictionary in order:
		var interest := interest_due(l)
		var part := slice_due(l, resort.day)
		if interest + part <= resort.cash:
			l.slices = maxi(1, l.slices - int(part > 0))
			_pay(l, interest, part)
			continue
		# Interest you don't pay is added to the loan, so it earns interest too.
		l.owed += interest
		l.paid_to = resort.day
		l.missed += 1
		missed += 1
	if missed:
		_change(-Balance.CREDIT_MISSED * missed, "Missed %s" % ("a payment" if missed == 1 else "%d payments" % missed))
		resort.news.emit("You couldn't pay the bank this month. The interest was added to your loan%s." % ("" if missed == 1 else "s"))
	else:
		_change(Balance.CREDIT_ON_TIME, "Paid on time")

func _change(by: int, text: String) -> void:
	var was := roundi(score)
	score = clampf(score + by, Balance.CREDIT_LEAST, Balance.CREDIT_MOST)
	if roundi(score) == was:
		return
	log.push_front({"day": resort.day, "text": text, "by": roundi(score) - was})
	if log.size() > LOG_LENGTH:
		log.pop_back()

# ---------------------------------------------------------------- saving

func save() -> Dictionary:
	return {"score": score, "loans": loans.duplicate(true), "taken": taken.duplicate(), "log": log.duplicate(true), "told": told}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	score = d.score
	loans.assign(d.loans.duplicate(true))
	taken.assign(d.taken)
	log.assign(d.log.duplicate(true))
	told = d.told
	return true
