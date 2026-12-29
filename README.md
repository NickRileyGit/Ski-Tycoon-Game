# Ski Tycoon

A retro-style game about buying a mountain and building a ski resort on it.
Made with [Godot 4.8](https://godotengine.org/download) (the standard version, not .NET).

## Run it on a Mac

1. Get the code: on the GitHub page, click the green **Code** button, then **Download ZIP**, and double-click the file to unzip it.
2. Open Godot. In the project list, click **Import**.
3. Pick the unzipped folder, choose `project.godot`, and click **Import** again.
4. Press the **Play** button at the top right (or Command+B).

After pulling an update with Godot open, choose **Project > Reload Current Project** before you press Play. Otherwise Godot can mix old and new scripts and show errors.

## Playing

1. Pick the country your resort is in. The list is in `sim/countries.gd`.
2. Tap a plot by the valley road and buy it. Rocky land is cheaper, but boulders cost money to clear. Land costs more higher up, and all land costs more as your resort grows and earns.
3. Build a rope tow, a run back down to its bottom, a chalet and parking. The hint at the top says what's next.
4. Skip to opening day, set the price of a day ticket under **Office > Tickets**, and watch the season. Space pauses.
5. In spring you get a report. Spend the profit on a chairlift, more runs or the land next door.

**The tutorial** opens with every new resort, right after you pick a country. It has 17 short pages, 16 of them with a clip of the game, and takes under 3 minutes. **Skip tutorial** or Esc closes it, the arrow keys turn its pages, and **Menu > How to play** opens it again. The words are `Tutorial.PAGES` in `ui/tutorial.gd`. The clips are in `tutorial/`. When a menu changes, film the ones it is in again with `tests/record_tutorial.gd`, which plays the real game with a pretend pointer. The top of that script says how.

Press **Build** for everything you can build, on the mountain and in the village. Inside the village or a terrain park it lists what fits there. Point at one to see its price and limits. Drag from bottom to top for a lift. Draw runs freehand: the line turns green, blue or black as you go, and red where skiers would have to climb. To carry on a drawn run, press on its loose end.

While you hold a building tool, a red edge around each building marks the ground where you can't start or place that thing. For lifts it is wider above and beside a building, because skiers need room to line up at the bottom. Once a lift has its first end, the edge shows where the other end can't go.

**Getting around.** A lift opens only if skiers can walk to it from a chalet (1,000 ft) step off another open lift close by, or ski down to it. Click a lift, chalet or parking lot to upgrade it.

**Growing.** The number of people who might come follows how many skiers your lifts and runs can take, with no ceiling, and word spreads faster with a better reputation. Reputation starts at 40, and near 100 takes about 30 green, 50 blue and 50 black runs that are all run well. Click Reputation on the top bar to see where it is heading. You also need parking and chalet seats for them.

**The calendar** follows the country. In Argentina, Australia, Chile, Lesotho, New Zealand and South Africa every date is half a year away from the ones below, with winter in the middle of the year and the busiest weeks in July.

**The mountain** is different for every new resort. The game invents it from a number kept in the save, so the same resort always has the same land. It is split into areas five plots wide, and each is one of five kinds: gentle slopes, a bit of everything, steep ridges, extreme peaks or big back bowls. You always start in an area with a bit of everything, and each side has one of every kind in the next five areas. The game doesn't say which is which, so look at the land, or press **Slope difficulty**, before you buy. The kinds are `Regions.KINDS` in `mountain/regions.gd`. Resorts from before this are on mountain 0, the first one, which must never change.

**Snowmakers** go beside a run and cover the yellow circle around them, so long runs need several. They only work when the wet bulb temperature (temperature and dryness together) is 28°F or colder, and make more as it gets colder. The resort opens as soon as a run has enough snow from top to bottom, from Oct 15, or on Nov 15 at the latest. After Apr 15 it stays open while the snow lasts, or until you close for summer.

**Snow a run needs.** Gentle, smooth runs open on 1.5 ft. Steeper ones need up to 4.5 ft, and rocky ground or bare rock above the trees adds up to another foot. The thinnest 200 ft decides. You see the figure while you draw a run, on its card, and under Snow on the top bar. The numbers are `Balance.NEEDS` and come from real resorts.

**Snow.** The odds of snow and how much falls each month are Vail's real averages, plus 10%, and whole winters vary as much as real ones do. The top of the mountain gets about two and a half times the snow of the valley, like real resorts, and rain at the bottom can be snow at the top. Click Snow on the top bar to compare.

**Seasons.** What is white on screen follows the snow the game has on the ground at each height. It piles up from the summits down in fall, and melts from the valley up in spring until the mountain is green, with a few patches left by the peaks. On days when it snows you see it fall, harder in bigger storms, at 1x speed. Pausing stops the flakes in the air, and faster speeds don't show them. `Balance.WHITE_AT` and `Balance.DRIFTS_FROM` set how much snow hides the ground.

**Snowflakes** finish building work right away. Everyone starts with 50. Winning the vote for an event earns more. The shop is in the **Menu**, but buying them comes later. Their name is `Balance.TOKEN`, and goals that pay them go in `sim/goals.gd`.

**The village.** Point at a chalet and press **Show Village**, or press **Village** in the bottom bar. There are 12 lots for rental shops, guest services, ski schools, coffee shops, gift shops and hot pools. Click one to see its sales, change its price, upgrade it or move it. A big resort that lacks shops, or has too few for its crowd, loses happiness and reputation. The numbers are `Balance.SHOPS`. **Hotels** take a lot too. They have 80, 250 or 800 rooms, their guests need no parking, and some people only come because they can stay. `Resort.hotel_rooms()` is the total. In summer it is nearly empty and nothing is sold. A resort has one village, however many chalets it has.

**Warming huts.** Skiers on a big mountain get cold. Each warming hut looks after 30 acres of runs, or up to 160 with upgrades, and a chalet up on the slopes counts for 40 to 220. Only those at least 250 ft above the valley floor and within 400 ft of a run count, so the ones by the road don't. **Office > Skiers** shows how many of your acres are looked after. With too few, skiers lose up to 12 points of happiness, most on the coldest days, and reputation follows. Hills under 30 acres don't need any, and it counts in full from 100 acres. A resort from before this has until its next June 1. The numbers start at `Balance.HUT_HEIGHT`.

**Complaints.** When something costs you happiness, and so reputation, a notice slides in at the top right, like "Skiers are getting cold!" When it gets bad they are mad and it says how many bad reviews you got that day. Click a notice and the clock waits while a card shows what caused it today, the numbers behind it and a hint. The hint points toward something that helps, without saying exactly what to do. What it says is in `sim/complaint_story.gd`. The same complaint comes back after 30 days, or sooner if it gets worse, and none show while you skip ahead. The bad reviews show how bad it is and don't cost anything extra. The words are in `sim/complaints.gd`, the notices in `ui/notices.gd`, and the numbers start at `Balance.GRUMBLE`.

**Terrain parks.** Press **Build**, pick **Terrain park** and tap a slope of 10 to 40%. Then link it up: one run has to lead to its top, and one from its bottom to a lift or another trail. Point at it and press **Show park** to go inside, where there are 12 spots for boxes, rails and jumps. Click it on the mountain to upgrade it. Each of the four upgrades unlocks more, up to a halfpipe, a superpipe and big air. A park is rated out of 100, and a mix of features rates higher than many of the same. Boxes and rails stand all year. Everything built of snow melts in summer and comes back, already paid for, once the park has enough snow to open. Good parks draw more skiers and make them happier. The numbers are `Balance.PARK_LEVELS` and `Balance.FEATURES`.

**How hard it is.** `Balance.CROWD` is the main knob: the share of skiers who come, at any reputation. `Balance.PICKY` is how much they mind lines, poor snow, high prices and missing shops. When days are badly run, unhappy skiers stop coming back (`Balance.COME_BACK`) and the pool shrinks until things improve. `Balance.FAIR_MOOD` is how content crews are with only the going rate. To see what a change does, `tests/play_styles.gd` runs the same growing resort for 8 winters in four ways, from careful to greedy.

**Crews.** Five crews run the resort: lifts, ski patrol, grooming, snowmaking and village. **Office > Crews** shows how many people each has, what you pay and how they feel. Hiring follows what you need unless you change it. Mood depends on pay against the going rate, on having enough people, and on **staff housing**, which goes in the village. Going rates change every Sept 1. Happy crews come back in the fall with experience, so you need fewer of them. Unhappy ones quit, and a crew with gaps does its job worse: lines grow, runs stay roped off, snow gets rough. A big crew that is very unhappy gives two weeks' notice of a strike. You can make a deal, fix the cause or risk it. The numbers are `Balance.CREWS` and the lines below it, and `Balance.CREW_HARM` sets how much it hurts to be short of people. `sim/staff.gd` explains how it works.

**Avalanches.** Loose snow builds up at the top of black runs after big storms and strong wind, and settles by itself in a few days. On a morning when it is dangerous the clock stops and you choose for each run: patrol clears it first and it opens late, you keep it closed, or you open it anyway. Powder draws people, so closing has a price. An avalanche buries the run for days, can damage a lift and costs reputation, and skiers can get hurt but always recover. How many runs patrol can clear depends on the patrol crew. **Office > Patrol** sells a forecasting team and remote blasters that clear more, and lets patrol decide by itself, always safely. Patrol also decides while you skip ahead and on the first and last day of an event. Snowflakes finish the digging and repairs, but never remove the danger. The rules are in `sim/avalanches.gd`, and the numbers start at `Balance.RISKY`: `SLIDE_CHANCE` is how often runs slide, and `POWDER_LOST` how much closing costs.

**Lift care.** Lifts wear a little every day they run, faster when they are busy, run fast or are old. **Office > Lifts** shows the condition of each and sells a repair, which is cheapest in summer. So does the card of a lift. The first repair brings it back to 96, then 92, 85 and so on down (`Balance.REPAIRS_TO`), until you upgrade or rebuild it and it starts again at 100. Below 65 a lift can break down, and the worse it is the likelier. A breakdown stops the clock at any speed, also while skipping, closes the lift for days and costs coins and a little reputation, but everyone on it gets down safely. Pay double to fly in parts, or use Snowflakes. That only gets it running, unless you add a full repair. A gold wrench on the mountain means a lift is close to failing, and a red one that it has. The rules are in `sim/lift_care.gd`, and `Balance.LIFT_WEAR` and `Balance.LIFT_BREAKS` set how fast lifts wear and how often they fail.

**Dry winters.** From the third year on about one winter in nine is very dry, with half to 60% of the usual snow. It is never two in a row. An outlook on Sept 9 says whether winter looks dry, snowy or could go either way. It is often right, and nearly always when a very dry one is coming. `Balance.VERY_DRY` sets how often they come.

**Season passes.** After your first winter you can sell passes for the next one from spring on, under **Office > Tickets**. The money comes in at once, and pass holders then ski without a day ticket. In a good winter day tickets would have earned a little more, and in a dry one you already have the money. If you are open for fewer than 80 days, holders get part of it back. The rules are in `sim/season_passes.gd`, and the numbers start at `Balance.PASS_WORTH`.

**Winter goals.** On Sept 1 you are offered three goals, sized from your last winter, and can pick one. **Office > Goals** shows it, with achievements that pay Snowflakes once. Winter goals are in `sim/winter_goals.gd` and achievements in `sim/goals.gd`.

**Office** shows how happy skiers are, how many come, and each stream of income and expenses. **Years** keeps every past winter's report. Food and drink prices are the same at every chalet. Click a chalet, parking lot, lift or run to see its numbers and change its prices, speed or care. The game saves by itself.

**My resorts.** You can have three resorts. **Menu > My resorts** opens, starts or deletes one, and the game starts with the one you played last. Each has its own coins and Snowflakes. The files are `resort.save`, `resort_2.save` and `resort_3.save` in Godot's user folder (**Project > Open User Data Folder**), and `game/save_slots.gd` reads and writes them.

**Events.** A long goal with four steps: Regional Championships, National Championships, X Games and Winter Olympics. Hosting one lets you bid for the next. **Office > Events** lists what each one needs. After you apply you see made-up rival resorts and what each has, and you can keep building until the vote. The committee hints at what it wants this time, and that changes with every vote. It compares everything, and one weak spot drags a bid down. Regionals and nationals are voted on every fall, the X Games every second fall and the Olympics every fourth March. An event brings bigger crowds, pay from the organizers and a gift of Snowflakes the first time. The numbers are `Balance.EVENTS`, and `sim/contest.gd` explains how a vote works.

**The bank.** Run out of coins and you have to take out a loan before the next day starts. You pick the size. Interest is due on the 1st of each month, and in the ski months you also pay back part of the loan. Your credit score runs from 300 to 850 and starts at 650. Every loan lowers it, more so if you had others lately, and so does a missed payment. A low score means high interest, up to about 60% a year, and a smaller limit. Paying on time and staying out of debt bring it back. Once the bank won't lend more, you have 60 ski days to get above 0 coins, or it closes the resort. Everything is under **Office > Money > The bank**. The rules are in `sim/bank.gd` and the numbers in `sim/balance.gd`.

**Event days.** The first and last day of an event always pass at normal speed, and skipping waits for them too. The first day has an opening scene and the last day a final, both 8 to 13 seconds, then it gets dark and fireworks go up. A gate and flags stand on the mountain while it lasts. Each step up the ladder gets more. After an event, its sign stays in the village: click it for every year you hosted, who won, and both scenes again. The scenes are drawn by the scripts in `game/shows/`, the evenings by `game/event_evening.gd`, and the gates and signs by `game/event_dressing.gd`. The rings (`Scenery.rings`) and the X (`EventDressing._big_x` and `XGamesShow._big_x`) are each drawn in one place, so they can be swapped for made-up emblems.

**Behind a ridge.** Point at a ridge top for a **Show back runs** button (they all show while a build tool is picked). It turns the view round so you can build on the back slopes. It is the same resort, so a run can start on the front and end on the back.

**From one side to the other.** **View from above** shows both sides of every ridge at once, with arrows pointing downhill while you draw. Or start a lift or run on one side, change the view, and finish it on the other.

**Slope difficulty.** The button beside **Run difficulty** colors the ground by how steep it is, with the trees out of the way: green under 25%, blue to 40%, black above that, and a red edge around anything over 60%, which still counts as a black run but needs the most snow. Trail signs show the same thing. The lines join ground of equal height, so close together means steep, and the thick ones say how many feet above the valley floor they are. The box on the left reads out the spot you point at. It works from the front, from behind and from above, and while you build. A run is rated by its steepest 440 ft, so one that winds across a black slope can still be blue. While you draw, the box by the pointer shows that figure and where the next rating starts, and the card says why a run is easier than the ground it crosses.

## Moving around

| | Scroll | Zoom |
|---|---|---|
| Trackpad | two fingers | pinch |
| Mouse | drag | wheel |
| Touch | drag | pinch |
| Keyboard | arrows or WASD | + and - |

The land goes on forever to the left and right. It stops at the sky and the valley floor.

## Where things are

- `main.tscn` is the scene that runs.
- `mountain/terrain.gd` is the shape of the land.
- `mountain/land_cover.gd` decides where trees and boulders stand, and tracks cleared tiles.
- `mountain/slice_painter.gd` and `mountain/mountain_view.gd` draw it, one slice at a time, in the background. Each slice is painted in snow and in summer, and `mountain/snow.gdshader` mixes the two, so a new day needs no repainting.
- `mountain/slope_painter.gd` works out the slope difficulty view, and `game/slope_view.gd` is its button and legend.
- `mountain/back_side.gd` finds the slopes that ridges hide, and where the view from behind starts. `Terrain.from_behind` says which side is showing.
- `mountain/map_camera.gd` is scrolling and zooming.

- `sim/` is the rules, with no drawing: land, building, weather, skiers, money and saving. `sim/balance.gd` holds every price and number to tune.
- `game/` runs the clock, handles taps, and draws runs, lifts and skiers on the mountain.
- `game/village_view.gd`, `game/villagers.gd` and `game/village_art.gd` are the village screen, the people in it and its pictures.
- `game/park_view.gd`, `game/park_riders.gd` and `game/park_art.gd` are the inside of a terrain park, the people riding it and its pictures. In the rules a park is a run with `kind` "park".
- `game/run_edges.gd` works out where runs meet, so that they join without lines across them.
- `game/snowfall.gd` is the falling snow.
- `game/avalanche_scene.gd` is an avalanche coming down, patrol's blasts and the buried run. `ui/storm_panel.gd` is the choice after a storm and `ui/patrol_page.gd` the page in the office.
- `ui/` is the menus.

One tile is 8 by 8 art pixels, about 80 feet. Row 0 is at the summit and row 186 at the valley floor. Columns run left (negative) and right with no limit.

Check the mountain rules with:

    godot --headless --script res://mountain/tests/test_mountain.gd

Check the game rules, or print how two years of money go on different plots:

    godot --headless --script res://tests/test_rules.gd
    godot --headless --script res://tests/balance_report.gd

To run only some of the rule checks, name them: `godot --headless --script res://tests/test_rules.gd -- village tokens`

The menus use Jersey 10 (`ui/fonts/JERSEY10_LICENSE.txt`). The other font is Pixelify Sans, under the SIL Open Font License (`fonts/PIXELIFY_SANS_LICENSE.txt`).
