class_name Balance
extends RefCounted
## Every number you might want to tune by playing lives here.
## Coins, feet, inches of snow and degrees F.

const TILE := 8.0            ## world px per tile
const FT_PER_PX := 10.0      ## one tile is 80 ft
const SLOPE_SCALE := 0.37    ## heights are exaggerated for looks; this undoes it

# --- Calendar (day 0 is June 1) ---
const YEAR := 365
const SNOW_START := 122      ## Oct 1, when snow can start to stay on the ground
const EARLIEST_OPEN := 136   ## Oct 15, if there is enough snow
const SEASON_START := 167    ## Nov 15, when winter starts with or without snow
const SEASON_END := 318      ## Apr 15. After this the resort stays open as long as the snow lasts
const LATEST_CLOSE := 357    ## May 24
const MELT := 0.09            ## inches a day for each degree over 33 F in midwinter
const SPRING_MELT := 0.30     ## the same by May 1, when the sun is high
const IDLE_DAYS := 3         ## closed days in a row that end a spring season
const SKI_DAY_SECONDS := 15.0
const SUMMER_DAY_SECONDS := 1.5

# --- Money ---
const START_CASH := 500_000
const DEFAULT_TICKET := 32
const SELL_BACK := 0.9       ## land
const SALVAGE := 0.2         ## lifts and buildings
const CANCEL_REFUND := 0.5   ## once work has started
const BROKE_DAYS := 60       ## ski days in debt before the bank closes the resort

const LAND_BASE := 215_000
const TREE_COST := 200       ## per tile
const BOULDER_COST := 1_800  ## per tile
const GRADE_COST := 250      ## per tile

const LIFTS := {
	"tow": {"name": "Rope tow", "base": 40_000, "per_ft": 25, "per_hour": 500, "ft_per_min": 450.0,
		"min_ft": 300, "max_ft": 1500, "max_slope": 0.27, "days": 10, "daily": 560, "comfort": 0.0, "wind": 999.0},
	"double": {"name": "Double chair", "base": 240_000, "per_ft": 85, "per_hour": 1000, "ft_per_min": 450.0,
		"min_ft": 600, "max_ft": 6000, "max_slope": 9.0, "days": 35, "daily": 1150, "comfort": 0.12, "wind": 38.0},
}
const BUILDINGS := {
	"chalet": {"name": "Chalet", "cost": 90_000, "size": Vector2i(5, 3), "days": 20, "daily": 420, "seats": 60},
	"parking": {"name": "Parking lot", "cost": 20_000, "size": Vector2i(9, 3), "days": 5, "daily": 60, "skiers": 150},
}
## A fan gun. Wet bulb is the temperature that counts: air that is dry can be warmer and still work.
## Real machines start at about 28 F wet bulb and make the most at about 15 F and below.
const SNOWMAKER := {"name": "Snowmaker", "cost": 28_000, "days": 3, "nightly": 260,
	"warmest": 28.0, "best": 15.0, "least": 0.15, "feet": 24_000.0}   ## feet: cubic feet of snow on the best night
const SNOW_TARGETS := {"off": {"name": "Off", "depth": 0.0}, "thin": {"name": "18 in", "depth": 18.0},
	"deep": {"name": "36 in", "depth": 36.0}, "most": {"name": "60 in", "depth": 60.0}}
const SNOWMAKER_REACH := 40.0  ## px from a run

const LAND_DAILY := 60       ## tax per plot, all year
const OFFICE_DAILY := 260    ## insurance and bookkeeping, once something is built
const ROADSIDE_SKIERS := 40  ## who can park along the road with no lot

# --- Skiers ---
const MARKET := 250.0

## What people think is fair, how many buy at that price, and what each sale costs you.
const MENU := {
	"food": {"name": "Food", "fair": 14, "buyers": 0.7, "supplies": 5},
	"drink": {"name": "Drinks", "fair": 5, "buyers": 0.85, "supplies": 1},
}
const SEATINGS := 2.2          ## how many times a seat fills in a day
const PER_CAR := 2.5
const LIFT_SPEEDS := {
	"slow": {"name": "Slow", "riders": 0.8, "cost": 0.8},
	"normal": {"name": "Normal", "riders": 1.0, "cost": 1.0},
	"fast": {"name": "Fast", "riders": 1.25, "cost": 1.5},
}
## Raking and shovelling by hand. rest is the surface a run settles to.
const RUN_CARE := {
	"light": {"name": "Light", "cost": 40, "rest": 0.45},
	"normal": {"name": "Normal", "cost": 90, "rest": 0.6},
	"extra": {"name": "Extra", "cost": 220, "rest": 0.78},
}
const MIX := {"beginner": 0.3, "intermediate": 0.5, "expert": 0.2}
const SUITS := {
	"beginner": {"green": 1.0, "blue": 0.35, "black": 0.0},
	"intermediate": {"green": 0.5, "blue": 1.0, "black": 0.4},
	"expert": {"green": 0.2, "blue": 0.6, "black": 1.0},
}
const MIN_DEPTH := 12.0      ## inches a run needs to open

const RUN_HALF_WIDTH := 5.5  ## px
const JOIN := 26.0           ## px: how close ends must be to connect
const ZONE := 14.0           ## px of work area around a project
