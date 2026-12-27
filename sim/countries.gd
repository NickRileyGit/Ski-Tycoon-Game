class_name Countries
extends RefCounted
## Every country with an outdoor ski area on real snow, for choosing where a new resort is.
## Indoor ski halls and dry slopes alone don't count. The list follows Laurent Vanat's International Report
## on Snow and Mountain Tourism, which counts the ski areas in each country. Small hills count too.
## Saves store these names, and rival resorts use the same spelling, so don't change one once it has shipped.

const BY_CONTINENT := {
	"Europe": ["Albania", "Andorra", "Austria", "Belarus", "Belgium", "Bosnia and Herzegovina", "Bulgaria", "Croatia", "Cyprus",
		"Czech Republic", "Denmark", "Estonia", "Finland", "France", "Germany", "Greece", "Hungary", "Iceland", "Italy", "Kosovo",
		"Latvia", "Liechtenstein", "Lithuania", "Montenegro", "North Macedonia", "Norway", "Poland", "Portugal", "Romania",
		"Russia", "Serbia", "Slovakia", "Slovenia", "Spain", "Sweden", "Switzerland", "Ukraine", "United Kingdom"],
	"Asia": ["Armenia", "Azerbaijan", "China", "Georgia", "India", "Iran", "Iraq", "Israel", "Japan", "Kazakhstan", "Kyrgyzstan",
		"Lebanon", "Mongolia", "North Korea", "Pakistan", "South Korea", "Tajikistan", "Turkey", "Uzbekistan"],
	"North America": ["Canada", "Greenland", "United States"],
	"South America": ["Argentina", "Chile"],
	"Africa": ["Lesotho", "Morocco", "South Africa"],
	"Oceania": ["Australia", "New Zealand"],
}

## Where winter comes in the middle of the year, so the calendar is half a year ahead.
const SOUTHERN := ["Argentina", "Australia", "Chile", "Lesotho", "New Zealand", "South Africa"]

static var NAMES: Array = BY_CONTINENT.values().reduce(func(all: Array, some: Array) -> Array: return all + some, [])

static func is_southern(country: String) -> bool:
	return country in SOUTHERN

## The name as it reads in the middle of a sentence: "the United States", "Canada".
static func in_sentence(country: String) -> String:
	return "the " + country if country in ["Czech Republic", "United Kingdom", "United States"] else country
