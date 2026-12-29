class_name Balance
extends RefCounted
## Every number you might want to tune by playing lives here.
## Coins, feet, inches of snow and degrees F.

const TILE := 8.0            ## world px per tile
const FT_PER_PX := 10.0      ## one tile is 80 ft
const SLOPE_SCALE := 0.37    ## heights are exaggerated for looks; this undoes it

# --- Calendar (day 0 is June 1, or December 1 in southern countries. The dates below are the northern ones) ---
const YEAR := 365
const SNOW_START := 122      ## Oct 1, when snow can start to stay on the ground
const EARLIEST_OPEN := 136   ## Oct 15, if there is enough snow
const SEASON_START := 167    ## Nov 15, when winter starts with or without snow
const SEASON_END := 318      ## Apr 15. After this the resort stays open as long as the snow lasts
const LATEST_CLOSE := 357    ## May 24
const SNOWIER := 1.1          ## against the real odds in Weather.MONTHS, for fun
## How much more snow falls higher up: [height in px, times the snow at the bottom].
## Jackson Hole gets 162 in at the base, 390 in halfway and 464 in near the top. The towns of Steamboat Springs
## and Vail get about 185 and 189 in, and their mountains about 400 and 335.
const SNOW_BY_HEIGHT := [[40.0, 1.0], [250.0, 2.1], [500.0, 2.5]]
const PACK_FROM := 90.0       ## inches. Deeper snow packs down under its own weight
const PACKING := 0.035        ## of anything deeper, each day
const WEAR := 0.0012          ## inches a day for each skier on a run
const MOST_WEAR := 0.3        ## grooming keeps a busy run from being skied bare
const MELT := 0.09            ## inches a day for each degree over 33 F in midwinter
const SPRING_MELT := 0.30     ## the same by May 1, when the sun is high
const WHITE_AT := 12.0        ## inches that whiten all the ground. Grass shows through less, so the valley turns white last
const DRIFTS_FROM := 45.0     ## in spring, bare patches start to show below this depth
const IDLE_DAYS := 3         ## closed days in a row that end a spring season
const SKI_DAY_SECONDS := 15.0
const SUMMER_DAY_SECONDS := 1.5
const EVENT_DAY_SECONDS := 30.0       ## the first and last day of an event, which can't be sped up

# --- Money ---
const START_CASH := 500_000
## The second currency, which finishes work right away. This is the only place its name is written.
const TOKEN := {"one": "Snowflake", "many": "Snowflakes"}
const START_TOKENS := 50     ## a gift, so everyone can try them
const DAYS_PER_TOKEN := 3.0  ## of work one token skips
## What the shop will sell once real payments exist. The buttons don't work until then.
const TOKEN_PACKS := [{"name": "Handful", "tokens": 50}, {"name": "Bucket", "tokens": 300}, {"name": "Avalanche", "tokens": 1000}]
const DEFAULT_TICKET := 32
const SELL_BACK := 0.9       ## land
const SALVAGE := 0.2         ## lifts and buildings
const CANCEL_REFUND := 0.5   ## once work has started
const BROKE_DAYS := 60       ## ski days below 0 coins, with no loan to be had, before the bank closes the resort

# --- The bank ---
const CREDIT_LEAST := 300.0
const CREDIT_MOST := 850.0
const CREDIT_START := 650.0
const CREDIT_MOVE_IN := 750.0         ## the most for a resort from before there was a bank
const CREDIT_NAMES := [[300.0, "Bad"], [500.0, "Poor"], [600.0, "Fair"], [700.0, "Good"], [780.0, "Excellent"]]
const CREDIT_RATES := [[300.0, 0.60], [450.0, 0.38], [550.0, 0.24], [650.0, 0.12], [750.0, 0.07], [850.0, 0.04]]   ## interest a year at each score
const CREDIT_LOAN := 30               ## points lost for a loan
const CREDIT_LOAN_AGAIN := 20         ## and for each other one taken lately
const CREDIT_LOAN_MOST := 110
const CREDIT_MEMORY := YEAR * 3       ## how long a loan counts as lately
const CREDIT_MISSED := 40             ## for each payment missed
const CREDIT_ON_TIME := 4             ## points a month
const CREDIT_NO_DEBT := 3             ## points a month
const CREDIT_PAID_OFF := 20
const CREDIT_PROVEN := 90             ## days you need to have had a loan for paying it off to count
const LOAN_SIZES := [["Small", 1.0, 0.0], ["Medium", 2.5, 0.02], ["Large", 5.0, 0.04]]   ## spare coins against the smallest, and extra interest
const LOAN_SPARE := 20_000.0          ## what the smallest loan leaves you with, at least
const LOAN_SPARE_SHARE := 0.03        ## of what the resort is worth, for bigger ones
const LOAN_SLICES := 10               ## payments that clear a loan. There are 5 each winter
const LOAN_DEAR := 0.2                ## interest shown in red
## The most you can owe: a base and a share of what the resort is worth, times how far the bank trusts you
## at the lowest and the highest score.
const LOAN_BASE := 75_000
const LOAN_SHARE := 0.35
const LOAN_BUILT := 0.5               ## what buildings, lifts and runs count for, against their price
const LOAN_TRUST := [0.4, 1.3]

const LAND_BASE := 215_000
const LAND_HEIGHT := [2.3, 1.8, 1.4, 1.0]   ## price by band, from the summit down to the valley road
## Owners ask more as you grow, so the next plot always takes a bite out of your savings.
const LAND_PER_PLOT := 0.1   ## for each plot you own
const LAND_PROFIT := 0.2     ## of a good winter's profit, for an ordinary valley plot
const LAND_WINTERS := 3      ## the best of this many past winters counts, so one bad year won't make land cheap
const TREE_COST := 200       ## per tile
const BOULDER_COST := 1_800  ## per tile
const GRADE_COST := 250      ## per tile

const LIFTS := {
	"tow": {"name": "Rope tow", "base": 40_000, "per_ft": 25, "per_hour": 500, "ft_per_min": 450.0,
		"min_ft": 300, "max_ft": 1500, "max_slope": 0.27, "days": 10, "daily": 560, "fix": [1, 3], "comfort": 0.0, "wind": 999.0},
	"double": {"name": "Double chair", "base": 240_000, "per_ft": 85, "per_hour": 1000, "ft_per_min": 450.0,
		"min_ft": 600, "max_ft": 6000, "max_slope": 9.0, "days": 35, "daily": 1150, "fix": [2, 5], "comfort": 0.12, "wind": 38.0},
	"quad": {"name": "Quad chair", "base": 420_000, "per_ft": 130, "per_hour": 2000, "ft_per_min": 450.0,
		"min_ft": 600, "max_ft": 6000, "max_slope": 9.0, "days": 30, "daily": 1700, "fix": [3, 6], "comfort": 0.17, "wind": 40.0},
	"six": {"name": "Fast six chair", "base": 900_000, "per_ft": 240, "per_hour": 3400, "ft_per_min": 900.0,
		"min_ft": 600, "max_ft": 6000, "max_slope": 9.0, "days": 40, "daily": 3200, "fix": [3, 8], "comfort": 0.22, "wind": 40.0},
}
const LIFT_UPGRADES := {"tow": "double", "double": "quad", "quad": "six"}
const TRADE_IN := 0.5        ## of the old lift's list price, off the new one
const REBUILD := 0.5         ## of the list price, to make an old lift new when there is no better kind
const REBUILD_FROM := 8.0    ## years old
const BUILDINGS := {
	"chalet": {"name": "Chalet", "cost": 90_000, "size": Vector2i(5, 3), "days": 20, "daily": 420, "seats": 60, "charm": 0.0, "warms": 40},
	"parking": {"name": "Parking lot", "cost": 20_000, "size": Vector2i(9, 3), "days": 5, "daily": 60, "skiers": 150},
	"hut": {"name": "Warming hut", "cost": 45_000, "size": Vector2i(2, 2), "days": 8, "daily": 160, "warms": 30, "steepest": 0.45},
}
const BUILD_STEEPEST := 0.3   ## slope a building can stand on, when it has none of its own
## A fan gun. Wet bulb is the temperature that counts: air that is dry can be warmer and still work.
## Real machines start at about 28 F wet bulb and make the most at about 15 F and below.
const SNOWMAKER := {"name": "Snowmaker", "cost": 18_000, "days": 3, "nightly": 170,
	"warmest": 28.0, "best": 15.0, "least": 0.15, "feet": 16_000.0, "radius": 48.0}   ## feet: cubic feet of snow on the best night
## extra: inches on top of what each run needs to open.
const SNOW_TARGETS := {"off": {"name": "Off"}, "thin": {"name": "Just open", "extra": 4.0},
	"deep": {"name": "+1 ft", "extra": 12.0}, "most": {"name": "+3 ft", "extra": 36.0}}
const SNOWMAKER_REACH := 40.0  ## px from a run
const SECTION := 5             ## points of a run that share one snow depth, 200 ft

## What each building can be made into, in order. Changes only what is listed. Charm is happiness points.
const BUILDING_UPGRADES := {
	"chalet": [
		{"name": "Lodge", "cost": 140_000, "days": 25, "daily": 900, "seats": 150, "charm": 2.0, "warms": 70},
		{"name": "Grand lodge", "cost": 320_000, "days": 40, "daily": 1900, "seats": 340, "charm": 4.0, "warms": 120},
		{"name": "Alpine village", "cost": 850_000, "days": 60, "daily": 4600, "seats": 900, "charm": 6.0, "warms": 220}],
	"hut": [
		{"name": "Big warming hut", "cost": 70_000, "days": 12, "daily": 320, "warms": 70},
		{"name": "Fireside lodge", "cost": 180_000, "days": 20, "daily": 700, "warms": 160}],
	"parking": [
		{"name": "Parking deck", "cost": 60_000, "days": 15, "daily": 140, "skiers": 350},
		{"name": "Parking garage", "cost": 220_000, "days": 30, "daily": 360, "skiers": 900},
		{"name": "Bus terminal", "cost": 650_000, "days": 45, "daily": 1500, "skiers": 2500}],
}

# --- Keeping warm ---
## Skiers get cold when there are too few warming huts and chalets up on the mountain for its size.
## warms, above, is the skiable acres each one looks after. Only those high enough and close to a run count.
const HUT_HEIGHT := 250.0    ## feet above the valley floor, at least. By the road doesn't count
const HUT_REACH := 40.0      ## px from a run
const COLD := 12.0           ## happiness points lost on the coldest days with nowhere to warm up
const COLD_TEMPS := [45.0, 5.0]    ## degrees F where nobody is cold, and where everyone is. Midwinter days are mostly near 20
const COLD_EXPECTED := [30.0, 100.0]   ## acres. Nobody minds at a smaller hill, and everybody at a bigger one

# --- The village ---
## What you can build in the village, in the order of the buttons. One price for each kind, whatever you own.
## buyers: the share of skiers who buy at a fair price. supplies: what each sale costs you.
## misses: happiness points a resort of full size loses with none. text: how the Office puts it.
const SHOPS := {
	"rental": {"name": "Rental shop", "cost": 140_000, "days": 18, "daily": 950, "sells": "Rental", "fair": 24, "buyers": 0.22, "supplies": 5,
		"misses": 5.0, "text": "Not enough rental gear", "about": "Skis, boards and boots for people who don't own any."},
	"help": {"name": "Guest services", "cost": 90_000, "days": 14, "daily": 560, "sells": "Locker", "fair": 5, "buyers": 0.15, "supplies": 0,
		"misses": 4.0, "text": "Nobody to ask for help", "about": "Answers, lost gloves and lockers. It barely pays for itself, but people hate a resort without it."},
	"school": {"name": "Ski school", "cost": 120_000, "days": 16, "daily": 1050, "sells": "Lesson", "fair": 55, "buyers": 0.06, "supplies": 20,
		"misses": 3.0, "text": "Not enough ski lessons", "about": "Lessons for beginners. Few people buy one, but they pay well."},
	"coffee": {"name": "Coffee shop", "cost": 70_000, "days": 12, "daily": 420, "sells": "Coffee", "fair": 6, "buyers": 0.35, "supplies": 1,
		"misses": 3.0, "text": "Not enough coffee", "about": "Something hot before the first lift. Cheap, and lots of people want one."},
	"gift": {"name": "Gift shop", "cost": 80_000, "days": 12, "daily": 480, "sells": "Gift", "fair": 22, "buyers": 0.12, "supplies": 10,
		"misses": 1.0, "text": "Nowhere to buy gifts", "about": "Hats, mugs and postcards. Nobody goes home angry without one."},
	"pools": {"name": "Hot pools", "cost": 240_000, "days": 30, "daily": 1350, "sells": "Swim", "fair": 28, "buyers": 0.14, "supplies": 5,
		"misses": 2.0, "text": "Nowhere to relax", "about": "Steaming pools for sore legs. Expensive to build."},
	"hotel": {"name": "Hotel", "cost": 600_000, "days": 45, "daily": 2800, "sells": "Room", "fair": 95, "buyers": 0.15, "supplies": 20,
		"misses": 0.0, "text": "Nowhere to stay", "about": "Guests need no parking, and some only come because they can stay."},
	## Not for skiers, so it sells nothing.
	"housing": {"name": "Staff housing", "cost": 220_000, "days": 25, "daily": 650, "sells": "", "fair": 1, "buyers": 0.0, "supplies": 0,
		"misses": 0.0, "text": "", "about": "Rooms your crews can afford. They like living close to work, and big crews can't all find a place in town.", "for_staff": true},
}
## Each level up, for every kind. enough: the skiers a day one can look after. cost and daily multiply the numbers above.
const SHOP_LEVELS := [{"enough": 600, "cost": 1.0, "daily": 1.0}, {"enough": 2500, "cost": 3.2, "daily": 3.8}, {"enough": 10_000, "cost": 10.0, "daily": 14.0}]
## A hotel is counted in rooms instead. buyers is the rooms each skier would book: about a third stay, two to a room.
const HOTEL_ROOMS := [80, 250, 800]
## Staff housing is counted in beds.
const HOUSING_BEDS := [60, 200, 650]
const PER_ROOM := 2          ## guests
const FROM_AFAR := 0.3       ## of the guests would not have come without a bed
const SHOP_NAMES := {"hotel": ["Hotel", "Resort hotel", "Grand hotel"], "rental": ["Rental shop", "Rental center", "Rental hall"], "help": ["Guest services", "Welcome center", "Visitor hall"],
	"school": ["Ski school", "Ski academy", "Mountain academy"], "coffee": ["Coffee shop", "Cafe", "Grand cafe"],
	"gift": ["Gift shop", "Souvenir store", "Gift emporium"], "pools": ["Hot pools", "Hot springs", "Grand spa"], "housing": ["Staff housing", "Staff lodge", "Staff quarters"]}
const LOTS := 12             ## places to build in the village
const SHOP_CHARM := 0.5      ## happiness points for each kind of shop that looks after everyone
## Nobody expects shops at a tiny hill. They do more and more as the usual crowd grows between these two.
const VILLAGE_EXPECTED := [200.0, 1500.0]

# --- Terrain parks ---
## A park is a wide, straight run with places for features: LANES side by side and ROWS from top to bottom.
const PARK := {"length": 100.0, "half_width": 18.0, "least_slope": 0.1, "most_slope": 0.4, "extra_snow": 12.0}   ## px, px, slopes, inches for shaping
const PARK_LANES := 3
const PARK_ROWS := 4
## What a park is at each level. The first one is what you build. daily is the park crew.
const PARK_LEVELS := [
	{"name": "Starter park", "cost": 120_000, "days": 12, "daily": 350},
	{"name": "Freestyle park", "cost": 260_000, "days": 18, "daily": 700},
	{"name": "Slopestyle park", "cost": 650_000, "days": 25, "daily": 1400},
	{"name": "Halfpipe park", "cost": 1_800_000, "days": 35, "daily": 2800},
	{"name": "World-class park", "cost": 5_000_000, "days": 50, "daily": 5500}]
## What goes in a park, in the order of the buttons. level: the park level that unlocks it. rows: places it takes up, downhill.
## thrill: points toward the park's rating. The second of a kind adds half as much, the third a quarter.
## snow: built out of snow, so it is gone in summer.
const FEATURES := {
	"box": {"name": "Box", "level": 0, "rows": 1, "cost": 8_000, "days": 2, "daily": 20, "thrill": 4.0, "about": "Wide and flat. The first thing most people learn to slide on."},
	"rail": {"name": "Rail", "level": 0, "rows": 1, "cost": 10_000, "days": 2, "daily": 25, "thrill": 5.0, "about": "A straight steel rail. Narrower than a box, so harder to stay on."},
	"kicker": {"name": "Small jump", "snow": true, "level": 0, "rows": 1, "cost": 15_000, "days": 3, "daily": 45, "thrill": 6.0, "about": "A gentle ramp for a first bit of air."},
	"rainbow": {"name": "Rainbow rail", "level": 1, "rows": 1, "cost": 28_000, "days": 3, "daily": 40, "thrill": 7.0, "about": "A rail bent into an arch. Slide up, over and down."},
	"table": {"name": "Tabletop jump", "snow": true, "level": 1, "rows": 1, "cost": 45_000, "days": 4, "daily": 110, "thrill": 10.0, "about": "A bigger ramp with a flat top, so a short jump still lands safely."},
	"stairs": {"name": "Stair set", "snow": true, "level": 2, "rows": 1, "cost": 80_000, "days": 5, "daily": 90, "thrill": 10.0, "about": "City stairs with handrails to slide."},
	"jump": {"name": "Pro jump", "snow": true, "level": 2, "rows": 1, "cost": 160_000, "days": 6, "daily": 260, "thrill": 16.0, "about": "A steep ramp and a long gap, for spins and flips."},
	"halfpipe": {"name": "Halfpipe", "snow": true, "level": 3, "rows": 2, "cost": 600_000, "days": 14, "daily": 900, "thrill": 24.0, "about": "Two walls of snow, 13 ft high. It takes a special machine to cut."},
	"superpipe": {"name": "Superpipe", "snow": true, "level": 4, "rows": 3, "cost": 2_000_000, "days": 25, "daily": 2400, "thrill": 40.0, "about": "Walls 22 ft high, the size the Olympics use."},
	"bigair": {"name": "Big air", "snow": true, "level": 4, "rows": 3, "cost": 2_500_000, "days": 25, "daily": 2200, "thrill": 40.0, "about": "One giant jump off a tower. Crowds come just to watch."},
}
const FULL_THRILL := 125.0   ## points for a rating of 100. It takes the biggest features and a good mix of the rest
const PARK_SHARES := [1.0, 0.4, 0.2]   ## how much your best, second and third park count together
const PARK_PULL := 0.1       ## more skiers with parks rated 100
const PARK_CHARM := 5.0      ## happiness points, the same way
const PARK_RIDERS := [0.08, 0.3]   ## share of skiers who ride a park rated 0 and 100

const LAND_DAILY := 60       ## tax per plot, all year
const OFFICE_DAILY := 260    ## insurance and bookkeeping, once something is built
const ROADSIDE_SKIERS := 40  ## who can park along the road with no lot

# --- Crews. sim/staff.gd explains how they work ---
## pay: coins a day at an ordinary resort. share: how much of the running costs in its care is people's pay.
## services: the same for the cost of looking after a crowd. short: what happens when there are too few.
const CREWS := {
	"lifts": {"name": "Lift crew", "pay": 150, "share": 0.55, "services": 0.0, "short": "Lifts run slower, so lines grow."},
	"patrol": {"name": "Ski patrol", "pay": 180, "share": 0.0, "services": 0.25, "short": "Some runs stay roped off, steepest first."},
	"grooming": {"name": "Grooming crew", "pay": 165, "share": 0.5, "services": 0.0, "short": "Runs get rough and icy."},
	"snowmaking": {"name": "Snowmaking crew", "pay": 155, "share": 0.35, "services": 0.0, "short": "Snowmakers make less."},
	"village": {"name": "Village crew", "pay": 135, "share": 0.45, "services": 0.4, "short": "Shops and chalets serve fewer people."},
}
const CREW_HARM := 1.0       ## how much a missing crew hurts. 0.5 is half as much, 0 is not at all
const EXPERIENCE := 0.15     ## more work done by a crew where everyone has been here for years
const LEARNS := 0.003        ## of that, each winter day
const FIRST_MOOD := 60.0
const FAIR_MOOD := 54.0      ## with the going rate, enough people and somewhere to live
const MOOD_MOVES := 0.025    ## of the way each winter day
const MOODS := [[0, "Furious"], [25, "Unhappy"], [45, "Grumbling"], [55, "Content"], [72, "Happy"], [85, "Proud"]]
const LEAVE_BELOW := 45.0    ## people start to quit
const FEWEST_STAY := 0.45    ## of a crew, at a mood of 0
const RATES_MOVE := [0.95, 1.09]   ## the going rate each year, against the ordinary one
const FAMOUS_PAY := 0.25     ## higher rates around a legendary resort
const FALL := 92             ## Sept 1, when rates change, crews come back and winter goals are offered
const TOWN_BEDS := 40        ## people who find a home without your help
const NEED_BEDS := 0.5       ## of the rest who can't
const HOUSED := 8.0          ## mood points when everyone has a bed
const UNHOUSED := 18.0       ## and lost when nobody does
const STRIKE_BELOW := 28.0   ## mood that starts talk of a strike
const STRIKE_OFF := 45.0     ## they drop it once things are heading here
const STRIKE_SIZE := 12      ## smaller crews just quit
const STRIKE_WARNING := 14   ## days
const STRIKE_LASTS := 13     ## days. Park City's patrol was out for 13 in 2024
const STRIKE_COVER := 0.25   ## of the work managers can do. Park City had about a quarter of its runs open
const STRIKE_FAME := 0.25    ## reputation lost each day
const STRIKE_ASKS := 1.1     ## times the going rate to settle
const STRIKE_REST := 45      ## days before they would do it again
const STRIKE_CROWD := 0.7    ## of the usual skiers come while a crew is out
const OVERTIME := 1.25       ## times the pay, for each job nobody fills
const GLOOM_BELOW := 52.0    ## average mood. Skiers notice when it is lower
const GLOOM := 14.0          ## happiness points, at a mood of 0
const GLOOM_CROWD := 0.35    ## fewer skiers, the same way

# --- Avalanches. sim/avalanches.gd explains how they work ---
## Only black runs slide. Danger is inches of loose snow, times more the steeper the run is.
const SLIDE_STEEP := [0.4, 0.6]      ## slopes
const SLIDE_EASE := [0.75, 1.15]     ## and what the snow on them is multiplied by
const SETTLES := 0.55                ## of the loose snow is still loose a day later
const WIND_FROM := [22.0, 40.0]      ## mph. Wind piles snow onto steep slopes
const WIND_LOADS := 0.6              ## more snow, at the top of that
const WARM_UP := {"from": 30.0, "to": 36.0, "depth": 24.0, "adds": 14.0}   ## a day this warm after one this cold loosens a deep base
const RISKY := 22.0                  ## danger at which someone has to decide
const WORST := 50.0
const DANGERS := [[22.0, "High"], [30.0, "Very high"], [40.0, "Extreme"]]
const NEW_STORM := 8.0               ## inches more loose snow that make it a new decision
const SLIDE_CHANCE := [0.015, 0.25]   ## of an avalanche in a day on a run you open anyway
const SLIDE_GENTLE := 0.5            ## times that in the first winter
const PATROL_PER_RUN := 40.0         ## people to clear one more run each morning. The first few clear one
const CLEAR_COST := 900              ## explosives for one run
const CLEARED_BY := [0.36, 0.3, 0.24, 0.18]   ## of the day has passed, by how many blasters you have
const BLASTERS_CLEAR := 2            ## more runs a morning for each step
const FORECASTER_CLEARS := 2         ## the forecasting team helps patrol
const GEAR := {
	"forecaster": {"name": "Forecasting team", "about": "Four experts who test the snow every morning. They warn you the day before, work out the exact chance on each run, and help patrol clear two more.",
		"steps": [{"cost": 900_000, "days": 15, "daily": 3500}]},
	"blasters": {"name": "Remote blasters", "about": "Towers on the steep runs that patrol fires from the office. Each step clears two more runs, and they open earlier.",
		"steps": [{"cost": 250_000, "days": 20, "daily": 300}, {"cost": 600_000, "days": 25, "daily": 700}, {"cost": 1_400_000, "days": 30, "daily": 1500}]},
}
const POWDER_LOST := 0.45    ## of the skiers stay away when every steep run is closed
const POWDER_ANGER := 12.0   ## happiness points, the same way
const DIG_DAYS := [3.0, 8.0]
const DIG_COST := 9_000      ## a day
const LIFT_REACH := 45.0     ## px from the avalanche
const LIFT_HIT := 0.4        ## chance that a lift this close is damaged
const REPAIR_DAYS := [4.0, 10.0]
const REPAIR_COST := 0.08    ## of what the lift cost
const RESCUE_COST := 20_000  ## for each person hurt. Everyone always gets better
const SLIDE_FAME := 2.0      ## reputation lost
const HURT_FAME := 0.7       ## and for each person hurt
const SCARE_DAYS := 12.0     ## until people stop thinking about it
const SCARE_CROWD := 0.15    ## fewer skiers right after

# --- Lift care. sim/lift_care.gd explains how it works ---
const CONDITIONS := [[0, "Failing"], [20, "Rattling"], [40, "Worn"], [60, "Good"], [80, "Like new"]]
const LIFT_WEAR := 0.22      ## condition points on an ordinary day, about 35 in a winter
const LIFT_OLD_WEAR := 0.07  ## more for each year of age
const REPAIRS_TO := [96.0, 92.0, 85.0, 77.0, 68.0, 58.0, 50.0]   ## condition after the first repair, the second and so on. The last one repeats
const WORN_OUT := 3          ## repairs after which a lift can be rebuilt, however young it is
const LIFT_SOUND := 65.0     ## no breakdowns above this
const LIFT_BREAKS := 0.045   ## chance of a breakdown each day at a condition of 0
const SERVICE_COST := 0.035   ## of the list price
const LIFT_OLD_COST := 0.08  ## more for each year of age. Repairs too
const SERVICE_IN_WINTER := 1.5   ## times the price
const SERVICE_DAYS := 2
const SERVICE_FROM := 8.0    ## points below its best before a service is worth it
const BREAK_COST := 0.08     ## of the list price
const BREAK_FAME := 0.4      ## reputation lost
const BREAK_REST := 4        ## days between two breakdowns, at least
const PATCHED := 45.0        ## condition after a repair
const LIFT_WARNS := 40.0     ## a wrench shows over lifts below this

# --- Dry winters and season passes. sim/season_passes.gd explains how passes work ---
const OUTLOOK_DAY := 100     ## Sept 9, when the outlook for the winter comes out
const VERY_DRY := 0.15       ## chance of one, never two in a row
const VERY_DRY_SNOW := [0.5, 0.62]   ## of an ordinary winter's
const VERY_DRY_FROM := 3     ## the first winter of a new game that can be one
const OUTLOOK_MISSES := 0.9  ## how far off the outlook can be. 0 is always right
const OUTLOOKS := {"dry": "Likely dry", "unsure": "Could go either way", "snowy": "Likely snowy"}
const WINTERS := {"drought": "Very dry", "dry": "Dry", "normal": "Normal", "big": "Very snowy"}
const DRY_CROWD := {"drought": 0.85, "dry": 0.95}   ## of the usual skiers come. Vail Resorts lost nearly 15% in 2025-26
const OUTLOOK_BUYERS := {"dry": 0.65, "snowy": 1.15}   ## times as many pass buyers, once people know
const PASS_WORTH := 8.0      ## a fair pass costs this many day tickets
const PASS_VISITS := 9.0     ## and the holder comes this often
const PASS_DAYS := 165.0     ## days open in an ordinary winter
const AVERAGE_DAY := 0.82    ## skiers on an average day, against the most a fine midwinter one would bring
const PASS_BUYERS := 0.3     ## share of all visits made with a pass, at a fair price
const PASS_PRICE_PULL := 1.3 ## how much that moves with the price
const PASS_MOST := 0.6
const PASS_PACE := 40.0      ## days until about two thirds of the buyers have bought
const PASS_EXTRA := 0.05     ## more visits from people who already paid
const PASS_PROMISE := 80     ## days open. Below this holders get part of their money back

# --- Winter goals. sim/winter_goals.gd has the list ---
const GOAL_COINS := 60_000.0 ## the least a goal is worth
const GOAL_SHARE := 0.05     ## of last winter's profit, when that is more
const GOAL_PAYS := [1.0, 2.5]    ## times that, for the first and second goal
const GOAL_TOKENS := 25      ## for the third

# --- Skiers ---
## How many would come on an ordinary day. It follows the size of the resort with no ceiling.
## Copper Mountain is comfortable with 12,230 skiers a day and averages about 5,900, so the pool
## is a bit under half of what the lifts and runs can take. Snowmass is near 12,500 and Vail 23,260.
const MARKET := 250.0        ## when you first open
const MARKET_BASE := 200.0
const MARKET_SHARE := 0.4   ## weekends and storms bring well over this
const WORD_SPREADS := 0.01   ## of the gap closed each open day, at a reputation of 40
const SERVICES := 26.0       ## patrol, tickets and cleaning per skier at a giant resort. Small ones need far less
const SERVICES_HALF := 3000.0
const SIZES := [[0, "Local hill"], [600, "Town mountain"], [2000, "Regional favorite"], [4300, "Famous mountain"],
	[12000, "World-class resort"], [23000, "Giant of the ski world"], [35000, "Bigger than anywhere real"]]

## What people think is fair, how many buy at that price, and what each sale costs you.
const MENU := {
	"food": {"name": "Food", "fair": 14, "buyers": 0.7, "supplies": 5},
	"drink": {"name": "Drinks", "fair": 5, "buyers": 0.85, "supplies": 1},
}
const SEATINGS := 2.2          ## how many times a seat fills in a day
const PER_CAR := 2.5
const LIFT_SPEEDS := {
	"slow": {"name": "Slow", "riders": 0.8, "cost": 0.8, "wear": 0.75},
	"normal": {"name": "Normal", "riders": 1.0, "cost": 1.0, "wear": 1.0},
	"fast": {"name": "Fast", "riders": 1.25, "cost": 1.5, "wear": 1.45},
}
## Raking and shovelling by hand. rest is the surface a run settles to.
const RUN_CARE := {
	"light": {"name": "Light", "cost": 40, "rest": 0.45},
	"normal": {"name": "Normal", "cost": 90, "rest": 0.6},
	"extra": {"name": "Extra", "cost": 220, "rest": 0.78},
}
const CROWD := 0.85          ## of the people a good name would bring really come. The main knob for how hard the game is
const CHEER := 97.0          ## happiness on a day when nothing goes wrong
const PICKY := 1.2           ## how much skiers mind every complaint except the cold, which has its own knob, and too few runs, which only land can fix
## Skiers who go home unhappy don't come back, and tell their friends. How well run a day has to be [happiness, leaving
## out the choice of runs] for nobody or for all of them to come again, and the share of the pool that is left at worst.
const COME_BACK := {"none": 50.0, "all": 82.0, "least": 0.25}
const MIX := {"beginner": 0.3, "intermediate": 0.5, "expert": 0.2}
const SUITS := {
	"beginner": {"green": 1.0, "blue": 0.35, "black": 0.0, "park": 0.1},
	"intermediate": {"green": 0.5, "blue": 1.0, "black": 0.4, "park": 0.5},
	"expert": {"green": 0.2, "blue": 0.6, "black": 1.0, "park": 0.7},
}
## How many runs of its own color each kind of skier wants before a resort can't get any better for them.
## The first few help the most. Big resorts have 50 or more black runs open at their peak.
const WANTS := {"beginner": ["green", 30.0], "intermediate": ["blue", 50.0], "expert": ["black", 50.0]}
const FULL_RUN := 1500.0     ## feet. Shorter runs count for less, so a pile of tiny ones won't do

# --- Complaints, the notices at the top right ---
const GRUMBLE := 2.5         ## happiness points lost to one thing before skiers say so
const ANGRY := 6.0           ## and before they are mad and write bad reviews
const GRUMBLE_AGAIN := 30    ## days before the same complaint comes up again
const REVIEWS := 0.03        ## bad reviews for each point lost, times the square root of the skiers that day
const HEARD_AT := 0.3        ## how far into the day a complaint comes up
const THAW_SHOWS := 7        ## days that rough snow is blamed on the last thaw, if no fresh snow has fallen
const NOTICE_GAP := 8.0      ## seconds between two of them, however fast time goes

# --- Reputation ---
const UNKNOWN := 40.0        ## where everyone starts
const FAME_LEAST := 38.0     ## the most a well-run resort can have with hardly any runs
const GREAT_DAY := 95.0      ## happiness, leaving out the choice of runs, that earns all the reputation your runs allow
const FAME_UP := 0.02        ## of the gap closed each open day
const FAME_DOWN := 0.04      ## it is easier to lose
const FAMES := [[0, "Poor"], [25, "Shaky"], [35, "Unknown"], [48, "Known nearby"], [60, "Well liked"],
	[72, "Known across the country"], [84, "Famous"], [94, "Legendary"]]
## Feet of snow a run needs to open, by how steep its steepest stretch is. A smooth, gentle run opens on
## the 18 inch base Breckenridge and Loveland start with. Mammoth's steeps open at about 3 ft and Arapahoe
## Basin's steepest ground at 4 or more, because machines can't smooth it and skiers scrape it bare.
const NEEDS := [[0.15, 1.5], [0.25, 2.0], [0.40, 3.0], [0.60, 4.5]]
const ROCK_NEEDS := 1.0      ## more feet on the rockiest ground, to bury the boulders
const PART_ROCKY := 0.25     ## of the way to solid rock, enough to say so

# --- Events to host. sim/contest.gd explains how a vote works ---
## The things a committee can look at. step: what rivals' numbers are rounded to.
const MEASURES := {
	"acres": {"name": "Skiable acres", "step": 10},
	"black": {"name": "Black runs, 1,500 ft or longer", "step": 1},
	"drop": {"name": "Biggest drop on one black run", "step": 10, "unit": " ft"},
	"room": {"name": "Skiers a day your slopes can take", "step": 100},
	"village": {"name": "Skiers a day every kind of shop can serve", "step": 100},
	"rooms": {"name": "Hotel rooms", "step": 10},
	"parks": {"name": "Terrain park rating", "step": 1},
	"park1": {"name": "Rating of your best terrain park", "step": 1},
	"park2": {"name": "Rating of your second terrain park", "step": 1},
	"snow": {"name": "Runs covered by snowmakers", "step": 1, "unit": "%"},
	"fame": {"name": "Reputation", "step": 1},
}
## The ladder, from the bottom up. Hosting one lets you bid for the next.
## every: years between votes. closes and vote: days of the year. days: when it is held, the first time after the vote.
## cost: to apply, win or lose. pay: from the organizers, each day. crowd: times the usual crowd while it lasts.
## fame: times the people who would come, afterwards. tokens: a gift the first time you win.
## rivals: how good each one is, 0 to 1. grow: how much better they get at each vote, up to a limit.
## needs: what counts. [needed to apply, more than this adds nothing, how much it counts in an ordinary vote].
const EVENTS := {
	"regional": {"name": "Regional Championships", "final": "Slalom final", "short": "Regionals", "every": 1, "closes": 122, "vote": 153, "days": [223, 225],
		"cost": 50_000, "pay": 40_000, "crowd": 1.25, "fame": 1.05, "tokens": 20,
		"rivals": [[0.50, 0.66], [0.40, 0.55], [0.35, 0.50]], "grow": [0.0, 0.0],
		"needs": {"acres": [80, 300, 1.0], "black": [2, 8, 1.0], "drop": [500, 1200, 1.0], "room": [1200, 4000, 1.0], "fame": [42, 62, 1.0]}},
	"national": {"name": "National Championships", "final": "Downhill final", "short": "Nationals", "every": 1, "closes": 122, "vote": 160, "days": [292, 298],
		"cost": 250_000, "pay": 120_000, "crowd": 1.35, "fame": 1.1, "tokens": 50,
		"rivals": [[0.50, 0.62], [0.42, 0.55], [0.36, 0.48], [0.36, 0.48]], "grow": [0.0, 0.0],
		"needs": {"acres": [250, 700, 1.0], "black": [5, 24, 1.0], "drop": [1000, 1700, 1.0], "room": [4000, 10_000, 1.0],
			"village": [600, 2500, 0.8], "rooms": [80, 1000, 0.8], "fame": [50, 80, 1.0]}},
	"xgames": {"name": "X Games", "final": "Big air final", "short": "X Games", "every": 2, "closes": 122, "vote": 167, "days": [235, 238],
		"cost": 750_000, "pay": 500_000, "crowd": 1.6, "fame": 1.15, "tokens": 80,
		"rivals": [[0.66, 0.78], [0.55, 0.68], [0.42, 0.56], [0.42, 0.56]], "grow": [0.01, 0.03],
		"needs": {"park1": [75, 100, 2.0], "park2": [60, 95, 1.6], "room": [5000, 12_000, 0.6], "rooms": [330, 1600, 0.6], "fame": [58, 85, 0.6]}},
	"olympics": {"name": "Winter Olympics", "final": "Ski jumping final", "short": "Olympics", "every": 4, "closes": 245, "vote": 273, "days": [250, 266],
		"cost": 3_000_000, "pay": 1_000_000, "crowd": 1.5, "fame": 1.2, "tokens": 150,
		"rivals": [[0.80, 0.88], [0.70, 0.80], [0.52, 0.66], [0.52, 0.66]], "grow": [0.01, 0.05],
		"needs": {"acres": [700, 1400, 1.0], "black": [30, 65, 1.0], "drop": [1450, 1750, 0.8], "room": [10_000, 24_000, 1.0], "village": [5000, 10_000, 1.0],
			"rooms": [1600, 4000, 1.0], "parks": [80, 100, 1.0], "snow": [50, 95, 0.8], "fame": [80, 97, 1.2]}},
}
const LEAST_WORTH := 0.35    ## what the minimum is worth, from 0 to 1
const WEAK_POINT := 0.2      ## how much of a bid's score is its weakest point
const VOTE_LUCK := 2.5       ## points a score can move on the day
const COMMITTEE := 99        ## votes

const RUN_HALF_WIDTH := 5.5  ## px
const JOIN := 26.0           ## px: how close ends must be to connect
const WALK := 100.0          ## px skiers will walk from a chalet to a lift
const WALK_CLIMB := 25.0     ## px of height they will climb on the way
const ZONE := 14.0           ## px of work area around a project

## A building's numbers at its current level.
static func building(b: Dictionary, level := -1) -> Dictionary:
	var spec: Dictionary = BUILDINGS[b.kind].duplicate()
	if level < 0:
		level = b.get("level", 0)
	if level > 0:
		spec.merge(BUILDING_UPGRADES[b.kind][level - 1], true)
	return spec

## A village shop's numbers at its current level.
static func shop(s: Dictionary, level := -1) -> Dictionary:
	if level < 0:
		level = s.level
	var spec: Dictionary = SHOPS[s.kind].duplicate()
	var step: Dictionary = SHOP_LEVELS[level]
	spec.merge({"name": SHOP_NAMES[s.kind][level], "cost": roundi(spec.cost * step.cost), "daily": roundi(spec.daily * step.daily),
		"enough": step.enough, "days": spec.days + level * 12}, true)
	if s.kind == "hotel":
		spec.rooms = HOTEL_ROOMS[level]
		spec.enough = int(spec.rooms / spec.buyers)
	elif s.kind == "housing":
		spec.beds = HOUSING_BEDS[level]
		spec.enough = 0
	return spec

## Snow on the ground in feet. Rounds down, so a run just short of enough never looks ready.
static func feet(inches: float) -> String:
	return "%s ft" % String.num(floorf(inches / 12.0 * 10.0 + 0.001) / 10.0, 1).trim_suffix(".0")

static func tokens(n: int) -> String:
	return "%d %s" % [n, TOKEN.one if n == 1 else TOKEN.many]
