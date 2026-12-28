class_name Weather
extends RefCounted
## Rolls one day at a time. Cold snaps and storms last a few days, and each winter
## is secretly drier or snowier than average.

## Real odds by month for the town of Vail, 1991 to 2020: [first day of the year, days with snow, inches].
## Vail's 189 in a year is what the bottom of the mountain gets. Resort.falls_at adds the snow higher up.
const MONTHS := [[122, 31, 3.5, 8.6], [153, 30, 8.9, 25.9], [183, 31, 10.7, 28.0], [214, 31, 12.0, 35.3], [245, 28, 11.7, 35.7],
	[273, 31, 9.2, 28.2], [304, 30, 7.9, 21.2], [334, 31, 2.4, 4.8]]
const STORMS_LAST := 0.35   ## how much likelier snow is the day after snow
const SPREAD := 0.8         ## most snow days are small and a few are huge. Vail gets 10 in or more about twice a winter
## How far whole winters stray from average. Steamboat, Vail, Winter Park, Breckenridge and Alta since 2012
## mostly land between 70% and 140% of their own average.
const YEAR_SPREAD := 0.17

var rng := RandomNumberGenerator.new()
var drift := 0.0
var power := 1.0          ## this winter's snow, against an average one
var winter := "normal"    ## or a key of Balance.WINTERS
var outlook := ""         ## a key of Balance.OUTLOOKS from Sept 9 until winter is over
var very_dry_from := Balance.VERY_DRY_FROM   ## the first year that can have a very dry winter
var days: Array[Dictionary] = []   ## today, then the next three

func start(seed_value: int, day: int) -> void:
	rng.seed = seed_value
	roll_winter()
	for i in 4:
		days.append(_roll(day + i))

func roll_winter() -> void:
	power = exp(rng.randfn(0.0, YEAR_SPREAD))
	winter = "dry" if power < 0.87 else "normal" if power < 1.14 else "big"

## In fall the outlook comes out, which is often right. Some winters turn out very dry.
## Has its own luck, so the days themselves are rolled as before.
func look_ahead(year: int, had_one: bool) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([rng.seed, year, "outlook"])
	if luck.randf() < Balance.VERY_DRY and year >= very_dry_from and not had_one:
		power = luck.randf_range(Balance.VERY_DRY_SNOW[0], Balance.VERY_DRY_SNOW[1])
		winter = "drought"
	var guess := log(power) / YEAR_SPREAD + luck.randfn(0.0, Balance.OUTLOOK_MISSES)
	outlook = "dry" if guess < -0.9 else "snowy" if guess > 0.9 else "unsure"

func advance(day: int) -> void:
	days.pop_front()
	days.append(_roll(day + 3))

func today() -> Dictionary:
	return days[0]

## The next three days. Further out is less certain, so the guess is fuzzed when rolled.
func forecast() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, 4):
		var d := days[i]
		out.append({"temp": roundi(d.temp + d.guess_temp * i), "snow": maxf(0.0, d.snow * (1.0 + d.guess_snow * i)),
			"rain": d.rain, "wind": d.wind, "humid": d.humid, "sure": 1.0 - i * 0.2})
	return out

func _roll(day: int) -> Dictionary:
	var t := day % Balance.YEAR
	# Coldest around Jan 15 (day 228).
	var cold := cos((t - 228) / float(Balance.YEAR) * TAU)
	drift = drift * 0.78 + rng.randfn(0.0, 4.2)
	var temp := 46.0 - 25.0 * cold + drift
	var snow := _roll_snow(t)
	var rain := 0.0
	if snow > 0.0:
		temp = minf(temp, 33.0) - 2.0
	elif temp > 38.0 and rng.randf() < 0.07:
		rain = rng.randf_range(0.1, 0.7)
	var wet := snow + rain
	var wind := maxf(2.0, rng.randfn(12.0, 6.0) + (9.0 if wet > 0.0 else 0.0))
	# Colorado nights are dry unless something is falling.
	var humid := clampf(rng.randfn(90.0, 4.0) if wet > 0.0 else rng.randfn(50.0, 14.0), 20.0, 100.0)
	return {"day": day, "humid": roundi(humid), "temp": roundi(temp), "snow": snappedf(snow, 0.5), "rain": snappedf(rain, 0.01),
		"wind": roundi(wind), "guess_temp": rng.randfn(0.0, 1.6), "guess_snow": rng.randf_range(-0.25, 0.25)}

func _roll_snow(t: int) -> float:
	for m: Array in MONTHS:
		if t < m[0] or t >= m[0] + m[1]:
			continue
		# A big winter has both more storms and bigger ones.
		var share: float = m[2] / m[1] * sqrt(power)
		var after_snow: bool = not days.is_empty() and days[-1].snow > 0.0
		var chance := (1.0 - STORMS_LAST) * share + (STORMS_LAST if after_snow else 0.0)
		if rng.randf() >= chance:
			return 0.0
		var average: float = m[3] / m[2] * sqrt(power) * Balance.SNOWIER
		return maxf(0.5, average * exp(rng.randfn(-SPREAD * SPREAD / 2.0, SPREAD)))
	return 0.0

## How cold it gets overnight. Dry, clear nights cool off the most.
static func night_low(d: Dictionary) -> float:
	return d.temp - lerpf(15.0, 5.0, clampf((d.humid - 35.0) / 55.0, 0.0, 1.0))

## The temperature a drop of water cools to in the air, from Stull's 2011 formula. Degrees F, humidity in percent.
static func wet_bulb(temp: float, humid: float) -> float:
	var c := (temp - 32.0) / 1.8
	var w := c * atan(0.151977 * sqrt(humid + 8.313659)) + atan(c + humid) - atan(humid - 1.676331) \
		+ 0.00391838 * pow(humid, 1.5) * atan(0.023101 * humid) - 4.686035
	return w * 1.8 + 32.0

func save() -> Dictionary:
	return {"seed": rng.seed, "state": rng.state, "drift": drift, "power": power, "winter": winter, "days": days.duplicate(true),
		"outlook": outlook, "very_dry_from": very_dry_from}

## False when it stopped on an error, which gives back false by itself.
func restore(d: Dictionary) -> bool:
	rng.seed = d.seed
	rng.state = d.state
	drift = d.drift
	winter = d.winter
	# The oldest saves only know the kind of winter.
	power = d.power if d.has("power") else {"dry": 0.78, "normal": 1.0, "big": 1.3}[winter]
	days.assign(d.days)
	outlook = d.get("outlook", "")
	very_dry_from = d.get("very_dry_from", Balance.VERY_DRY_FROM)
	for x in days:
		# Saves from before snowmaking have no humidity.
		x.get_or_add("humid", 90 if x.snow + x.rain > 0.0 else 50)
	return true
