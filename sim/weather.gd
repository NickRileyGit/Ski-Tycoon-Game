class_name Weather
extends RefCounted
## Rolls one day at a time. Cold snaps and storms last a few days, and each winter
## is secretly a dry, normal or big one.

const KINDS := {"dry": 0.72, "normal": 1.0, "big": 1.35}

var rng := RandomNumberGenerator.new()
var drift := 0.0
var storm_days := 0
var storm_power := 0.0
var winter := "normal"
var days: Array[Dictionary] = []   ## today, then the next three

func start(seed_value: int, day: int) -> void:
	rng.seed = seed_value
	roll_winter()
	for i in 4:
		days.append(_roll(day + i))

func roll_winter() -> void:
	var r := rng.randf()
	winter = "dry" if r < 0.25 else "normal" if r < 0.75 else "big"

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
	var chance := lerpf(0.06, 0.17, clampf(cold, 0.0, 1.0)) * sqrt(KINDS[winter])
	if storm_days == 0 and rng.randf() < chance:
		storm_days = rng.randi_range(1, 3)
		storm_power = rng.randf_range(1.5, 7.5) * KINDS[winter]
	var wet := 0.0
	if storm_days > 0:
		storm_days -= 1
		wet = storm_power * rng.randf_range(0.5, 1.4)
		temp -= 2.0
	var snowy := clampf((36.0 - temp) / 5.0, 0.0, 1.0)
	var wind := maxf(2.0, rng.randfn(12.0, 6.0) + (9.0 if wet > 0.0 else 0.0))
	# Colorado nights are dry unless something is falling.
	var humid := clampf(rng.randfn(90.0, 4.0) if wet > 0.0 else rng.randfn(50.0, 14.0), 20.0, 100.0)
	return {"day": day, "humid": roundi(humid), "temp": roundi(temp), "snow": snappedf(wet * snowy, 0.5), "rain": snappedf(wet * (1.0 - snowy) * 0.1, 0.01),
		"wind": roundi(wind), "guess_temp": rng.randfn(0.0, 1.6), "guess_snow": rng.randf_range(-0.25, 0.25)}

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
	return {"seed": rng.seed, "state": rng.state, "drift": drift, "storm_days": storm_days,
		"storm_power": storm_power, "winter": winter, "days": days.duplicate(true)}

func restore(d: Dictionary) -> void:
	rng.seed = d.seed
	rng.state = d.state
	drift = d.drift
	storm_days = d.storm_days
	storm_power = d.storm_power
	winter = d.winter
	days.assign(d.days)
	for x in days:
		# Saves from before snowmaking have no humidity.
		x.get_or_add("humid", 90 if x.snow + x.rain > 0.0 else 50)
