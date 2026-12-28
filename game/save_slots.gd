class_name SaveSlots
extends RefCounted
## Where each resort is saved, and which one is open. A player can have three.

const COUNT := 3

static var folder := "user://"   ## the checks use another one

## The first keeps the name from when there was only one save, so older games carry on in it.
static func path(slot: int) -> String:
	return folder.path_join("resort.save" if slot == 1 else "resort_%d.save" % slot)

## The slot played last, which opens when the game starts.
static func current() -> int:
	var f := ConfigFile.new()
	f.load(folder.path_join("resorts.cfg"))
	return clampi(int(f.get_value("resorts", "open", 1)), 1, COUNT)

static func set_current(slot: int) -> void:
	var f := ConfigFile.new()
	f.set_value("resorts", "open", slot)
	f.save(folder.path_join("resorts.cfg"))

static func is_used(slot: int) -> bool:
	return FileAccess.file_exists(path(slot))

## Writes next to the old save and swaps them at the end, so stopping halfway leaves the old one whole.
static func write(slot: int, saved: Dictionary) -> void:
	var fresh := path(slot) + ".new"
	var f := FileAccess.open(fresh, FileAccess.WRITE)
	if not f:
		return
	var ok := f.store_var(saved)
	f.close()
	if ok:
		DirAccess.rename_absolute(fresh, path(slot))

## Empty when there is no save, or it can't be read.
static func read(slot: int) -> Dictionary:
	if not is_used(slot):
		return {}
	var f := FileAccess.open(path(slot), FileAccess.READ)
	var d: Variant = f.get_var() if f else null
	return d if d is Dictionary else {}

static func erase(slot: int) -> void:
	DirAccess.remove_absolute(path(slot))

## What the list of resorts shows about a save, from any version of the game.
static func sum_up(saved: Dictionary) -> Dictionary:
	var runs: Array = saved.get("runs", [])
	var country: String = saved.get("country", "")
	var day: int = saved.get("day", 0)
	return {
		"country": country,
		"date": "Year %d, %s" % [day / Balance.YEAR + 1, Resort.date_in(day % Balance.YEAR, Countries.is_southern(country))],
		"runs": runs.filter(func(r: Dictionary) -> bool: return not Resort.is_park(r)).size(),
		"lifts": saved.get("lifts", []).size(),
		"reputation": roundi(saved.get("buzz", Balance.UNKNOWN)),
		"coins": saved.get("cash", 0),
		"over": saved.get("over", false),
	}
