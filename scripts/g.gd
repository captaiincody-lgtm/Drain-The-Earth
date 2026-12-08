extends Node
## Drain the Earth: shared state, the numbers, world sampling, lakes and the economy.
## Autoloaded as "G" so every system can reach it.

signal toast(text: String, secs: float)
signal pop(text: String)
signal lakes_changed

# =====================================================================
# helpers
# =====================================================================
func smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func damp(a: float, b: float, k: float, dt: float) -> float:
	return lerpf(a, b, 1.0 - exp(-k * dt))

func ang_lerp(a: float, b: float, t: float) -> float:
	var d := b - a
	d = atan2(sin(d), cos(d))
	return a + d * t

const WORDS := ["", "thousand", "million", "billion", "trillion", "quadrillion", "quintillion", "sextillion"]
const SHORT := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc"]

func fmt_int(n: float) -> String:
	var s := str(int(floor(n)))
	var neg := s.begins_with("-")
	if neg: s = s.substr(1)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out

func fixed(n: float, d: int) -> String:
	return ("%." + str(d) + "f") % n

func big(n: float) -> String:
	if n < 10: return str(snappedf(n, 0.01))
	if n < 100: return fixed(n, 1)
	if n < 1e6: return fmt_int(n)
	var e := mini(7, int(floor(log(n) / log(10.0) / 3.0)))
	return fixed(n / pow(10.0, 3 * e), 2) + " " + WORDS[e]

func money(n: float) -> String:
	if n < 10: return fixed(n, 2)
	if n < 100: return fixed(n, 1)
	if n < 1e6: return fmt_int(n)
	var e := mini(9, int(floor(log(n) / log(10.0) / 3.0)))
	return fixed(n / pow(10.0, 3 * e), 2) + SHORT[e]

func vol(l: float) -> String:
	return big(l) + " L"

## "1.335 quintillion": three decimals of the biggest word that fits; small amounts are written out
func big_words(n: float) -> String:
	if n < 1e6: return fixed(n, 2) if n < 10 else fmt_int(n)
	var e := mini(7, int(floor(log(n) / log(10.0) / 3.0)))
	return fixed(floor(n / pow(10.0, 3 * e) * 1000.0) / 1000.0, 3) + " " + WORDS[e]

func nice(x: float) -> float:
	var p := pow(10.0, floor(log(x) / log(10.0)) - 1.0)
	return round(x / p) * p

var seed_v: int = 1
## the same little LCG as the web version, so seeded layouts match
func rnd() -> float:
	seed_v = (seed_v * 1664525 + 1013904223) & 0xFFFFFFFF
	return float(seed_v) / 4294967296.0

func pick(a: Array):
	return a[int(rnd() * a.size()) % a.size()]

## integer hash, bit-for-bit the web version's
func hash2(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263 + 1013) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFFFFFF) / 4294967295.0

func lin(c: Array) -> Color:
	return Color(pow(c[0], 2.2), pow(c[1], 2.2), pow(c[2], 2.2))

func srgb(c: Array) -> Color:
	return Color(c[0], c[1], c[2])

# =====================================================================
# the numbers (tuned for roughly a six-hour run)
# =====================================================================
const TOTAL := 1.335e21 # liters (1.335 quintillion m³)
const LOGK := 1e5
var LOGT := log(1.0 + TOTAL / LOGK) / log(10.0)

func _mk(rows: Array, keys: Array) -> Array:
	var out := []
	for r in rows:
		var d := {}
		for i in keys.size(): d[keys[i]] = r[i]
		out.append(d)
	return out

## pump arms: how fast you pull water in (liters per second)
var ARMS := _mk([["Cupped Hand", .2, 0, "A hand, cupped. Honest work."], ["Squeeze Bulb", .6, 6, "A rubber bulb. Squish, slurp."], ["Crank Pump", 1.5, 60, "Turn the handle. Feel the burn."], ["Bilge Pump", 12, 1000, "Proper marine hardware."], ["Fire Nozzle", 120, 15000, "A fire hose, running backwards."], ["Turbine Intake", 3000, 5e5, "A jet-engine fan pointed at the sea."], ["Vortex Nozzle", 1e5, 2.5e7, "Makes a little whirlpool, then drinks it."], ["Hydro-Vac", 1e7, 5e9, "Industrial vacuum. Very loud."], ["Gravity Gauntlet", 1e11, 2.5e13, "Bends the water toward you."]], ["n", "r", "c", "d"])
## back tanks: how much you carry (liters)
var TANKS := _mk([["Water Bottle", 1, 0, "One liter. A start."], ["Canteen", 3, 4, "Army surplus."], ["Jerry Can", 20, 150, "Sturdy, red, slightly dented."], ["Scuba Tank", 100, 1500, "Twin cylinders. Now holding water instead of air."], ["Keg", 500, 2e4, "Do not ask what it held before."], ["Barrel Pack", 5000, 5e5, "A whole drum, strapped on."], ["Tanker Pack", 1e6, 2.5e8, "A backpack the size of a decision."], ["Pocket Dimension Tank", 1e13, 2.5e15, "Small on the outside. Very not on the inside."]], ["n", "cap", "c", "d"])
## each pump arm has its own four parts, and each part does something different
## (part prices are fractions of the NEXT pump's price: four impellers cost well under the next pump,
## and the next pump matches this one at about four impellers, so you upgrade, then move up)
var ARM_PARTS := [["imp", "Impeller", "Spins faster, pumps more.", 5, [.05, .08, .12, .18, .28]],
	["wide", "Wide Mouth", "A wider intake: a thicker stream, and your tank holds more while this pump is on.", 4, [.06, .1, .16, .24]],
	["filt", "Mineral Filter", "Filters out the good stuff: more Robo-Dollars for every liter this pump brings in.", 4, [.08, .13, .2, .3]]]
var TANK_PARTS := [["liner", "Stretch Liner", "Holds more.", 4, [.04, .07, .11, .17]], ["comp", "Compressor", "Squeezes even more in.", 4, [.05, .08, .13, .2]], ["valve", "Release Valve", "Empties into the depot faster.", 2, [.06, .12]]]
const JETPACK_COST := 40.0
## the Heli-brella: hold it up and it spins like a helicopter
var JET_UP := [
	{"k": "jThrust", "n": "Bigger Rotor", "d": "Lifts you up faster.", "max": 5, "cost": func(n): return 30 * pow(6, n), "eff": func(n): return "%d m/s climb" % (9 + 7 * n)},
	{"k": "jVec", "n": "Tilt Gears", "d": "Fly faster sideways.", "max": 5, "cost": func(n): return 30 * pow(6, n), "eff": func(n): return "%d%% flight speed" % roundi((1.25 + .45 * n) * 100)},
	{"k": "jFuel", "n": "Battery", "d": "Spin for longer before it needs a recharge.", "max": 5, "cost": func(n): return 40 * pow(6, n), "eff": func(n): return "%.1f s of flight" % (2.5 * (1 + .5 * n))},
	{"k": "jRech", "n": "Fast Charger", "d": "Recharges faster on the ground or while you climb.", "max": 4, "cost": func(n): return 50 * pow(7, n), "eff": func(n): return "%d%% of a charge per second" % roundi((.35 + .25 * n) * 100)},
]
## range: pump from farther away, and pour into the depot from farther away
var RANGE_UP := [
	{"k": "reach", "n": "Long Intake", "d": "Your pump arm reaches water farther ahead of you and farther below you.", "max": 6, "cost": func(n): return 8 * pow(5, n), "eff": func(n): return "%.1f m ahead · %.1f m down" % [1.4 + 1.1 * n, 1.8 + 1.6 * n]},
	{"k": "spout", "n": "Depot Sprayer", "d": "Pour into the depot from farther away. The stream arcs over to it.", "max": 6, "cost": func(n): return 25 * pow(6, n), "eff": func(n): return ("pour from %d m farther away" % (3 * n)) if n > 0 else "pour from right next to it"},
]
var AUTO := []
const BONUS := [10, 25, 50, 100, 200]
var ROBOT_UP := [
	{"k": "servo", "n": "Servo Motors", "d": "Walk and run faster.", "max": 8, "cost": func(n): return 15 * pow(6, n), "eff": func(n): return "%d%% speed" % roundi(pow(1.2, n) * 100)},
	{"k": "spring", "n": "Spring Legs", "d": "Jump higher.", "max": 5, "cost": func(n): return 40 * pow(9, n), "eff": func(n): return "%d%% jump height" % (100 + n * 15)},
	{"k": "dbl", "n": "Double Jump", "d": "Press Space again in mid-air. Comes with a flip.", "max": 1, "cost": func(_n): return 600.0},
	{"k": "turbo", "n": "Turbo Treads", "d": "Shift sprints. Treads make the sprint faster.", "max": 3, "cost": func(n): return 300 * pow(25, n), "eff": func(n): return "sprint %d%% speed" % [145, 165, 185, 210][n]},
	{"k": "jets", "n": "Dive Jets", "d": "Air dives (E in the air) go farther and faster.", "max": 4, "cost": func(n): return 150 * pow(14, n), "eff": func(n): return "%d%% dive speed" % (100 + n * 20)},
	{"k": "slick", "n": "Slick Belly", "d": "Belly-slides last longer and pick up speed downhill.", "max": 3, "cost": func(n): return 400 * pow(20, n), "eff": func(n): return ["normal", "slippery", "very slippery", "frictionless-ish"][n]},
	{"k": "prop", "n": "Propellers", "d": "A little propeller on your tank. Swim faster.", "max": 5, "cost": func(n): return 120 * pow(10, n), "eff": func(n): return "%d%% swim speed" % (100 + n * 30)},
	{"k": "ballast", "n": "Ballast Tanks", "d": "Flood a little tank to sink faster when you swim down (C).", "max": 4, "cost": func(n): return 90 * pow(9, n), "eff": func(n): return "%d%% dive speed" % (100 + 35 * n)},
	{"k": "floaty", "n": "Float Bladder", "d": "Puff up to rise faster when you swim up (Space).", "max": 4, "cost": func(n): return 90 * pow(9, n), "eff": func(n): return "%d%% rise speed" % (100 + 35 * n)},
	{"k": "skim", "n": "Skimmer Plating", "d": "Fast belly-slides skip across water instead of sinking.", "max": 1, "cost": func(_n): return 8000.0},
	{"k": "cannon", "n": "Cannonball Scoop", "d": "Jump into water from high up and the splash fills your tank. The harder you land, the more you scoop.", "max": 4, "cost": func(n): return 250 * pow(12, n), "eff": func(n): return ("up to %d%% of your tank per splash" % [0, 15, 30, 50, 75][n]) if n else "no scoop yet"},
	{"k": "claws", "n": "Climbing Claws", "d": "Push into a cliff to climb it. Claws climb faster.", "max": 5, "cost": func(n): return 60 * pow(8, n), "eff": func(n): return "%.1f m/s climbing" % (2.4 * (1 + .5 * n))},
	{"k": "wallrun", "n": "Wall Run", "d": "Sprint straight up cliffs instead of climbing them, three times as fast as fully upgraded claws. Hold Shift into a cliff.", "max": 1, "cost": func(_n): return 1.5e6, "lock": func(): return "" if S.claws >= 5 else "Fully upgrade the Climbing Claws first"},
	{"k": "gulp", "n": "Lucky Gulp", "d": "Now and then, whatever pump you're using takes a lucky gulp: five seconds' worth of water shoots straight to the depot, paid double. Your tank keeps filling as normal.", "max": 5, "cost": func(n): return 150 * pow(9, n), "eff": func(n): return "%d%% chance each second you pump" % (2 * n)},
]
## fun things: lucky bubbles, Quackers the duck
var FUN_UP := [
	{"k": "luck", "n": "Lucky Bubbles", "d": "Bubbles drift up to the sea surface near you. Each gives a short boost when you pop it. This makes them come more often.", "max": 5, "cost": func(n): return 120 * pow(8, n), "eff": func(n): return "a bubble about every %d s" % BUBBLE_EVERY[n]},
	{"k": "compound", "n": "Compound Interest", "d": "Pop the same boost while it's running and it doubles again: Double Cash + Double Cash = 4× cash (pump and tank too), and the times add up (to 90 s at most).", "max": 2, "cost": func(n): return 2500 * pow(12, n), "eff": func(n): return "boosts stack up to %d×" % int(minf(8, pow(2, n + 1))) if n > 0 else "boosts add time only"},
	{"k": "bubbleVal", "n": "Long-Lasting Boosts", "d": "Bubble boosts last longer.", "max": 5, "cost": func(n): return 200 * pow(10, n), "eff": func(n): return "boosts last %d s" % BOOST_SECS[n]},
	{"k": "rainbow", "n": "Rainbow Bubbles", "d": "Some bubbles shine every colour. Popping one starts a Frenzy: every boost at once.", "max": 3, "cost": func(n): return 2000 * pow(25, n), "eff": func(n): return ("%d%% of bubbles are rainbow" % [0, 6, 10, 15][n]) if n else "no rainbows yet"},
	{"k": "petCrab", "n": "Clawdia the Crab", "d": "A crab who scuttles sideways after you, walks along the sea floor when you swim, and does the crab rave if you bounce up and down (jump or crouch a few times).", "max": 1, "cost": func(_n): return 300.0},
	{"k": "petSlug", "n": "Slimothy the Slug", "d": "A slug who glides after you leaving a little slime trail, swims like a sea slug, and busts a move if you bounce up and down (jump or crouch a few times).", "max": 1, "cost": func(_n): return 300.0},
	{"k": "duckPaddle", "n": "Paddle Power", "d": "Your pet helps you pump: while it's in the water with you, your pump arm is faster.", "max": 5, "cost": func(n): return 400 * pow(9, n), "eff": func(n): return "+%d%% pump speed" % (10 * n), "need": "pet"},
	{"k": "duckNose", "n": "Treasure Sniffer", "d": "Your pet runs off to fetch treasure on dry ground and brings it back to you.", "max": 3, "cost": func(n): return 1500 * pow(20, n), "eff": func(n): return ("fetches from %d m away" % [0, 15, 30, 50][n]) if n else "doesn't fetch yet", "need": "pet"},
]
const BUBBLE_EVERY := [45, 36, 28, 22, 18, 14] # (a bubble turns up at a random moment in each window this long)
const BOOST_SECS := [20, 30, 40, 50, 60, 75]
## bubble boosts: [key, name, colour]
const BOOSTS := [["cash", "Double Cash", Color(1, .8, .2)], ["pump", "Double Pump", Color(.3, .9, 1)], ["speed", "Turbo Legs", Color(1, .35, .3)], ["jump", "Moon Jump", Color(.75, .5, 1)], ["tank", "Big Gulp", Color(.3, .5, 1)]]
var boosts := {} # key -> seconds left (not saved)
func boost(k: String) -> bool: return boosts.get(k, 0.0) > 0
## boosts that compound: picking up the same one again doubles it (with Compound Interest)
var boost_x := {}
func bx(k: String) -> float: return boost_x.get(k, 2.0) if boost(k) else 1.0
const BOOST_DESC := {"cash": "Robo-Dollars per liter", "pump": "Pump speed", "speed": "Double walking speed", "jump": "Jump much higher", "tank": "Tank size (extra water goes to the depot when it ends)"}
## looks: bought once, worn any time
const HATS := [["", "No hat", 0.0], ["party", "Party Hat", 25.0], ["flower", "Flower Crown", 150.0], ["captain", "Captain's Hat", 800.0], ["beanie", "Propeller Beanie", 4000.0], ["crown", "Royal Crown", 2.5e5], ["knit", "Granny's Beanie", INF]]
## Granny Gears' knits: gifts only (never sold). [key, name, description, slot]
const KNITS := [
	["knit", "Granny's Beanie", "A striped knitted beanie with a fluffy pompom.", "hat"],
	["mitten", "Antenna Mitten", "A tiny red mitten for your antenna, so it doesn't get cold.", "ant"],
	["scarf", "Cozy Scarf", "A long striped scarf. The ends flap about when you run.", "scarf"],
	["heart", "Knitted Heart Charm", "A little knitted heart on a string, hanging from your hip.", "charm"],
	["fish", "Knitted Fish Charm", "A knitted fish that swings about when you move.", "charm"],
	["star", "Knitted Star Charm", "A yellow knitted star on a string.", "charm"],
	["warmers", "Leg Warmers", "Stripy leg warmers. Very retro.", "warmers"],
]
const TRAILS := [["", "No trail", 0.0], ["sparkle", "Sparkles", 100.0], ["bubbles", "Bubbles", 600.0], ["rainbow", "Rainbow", 5000.0]]

var DEPOT_UP := [
	{"k": "ref", "n": "Salt Refinery", "d": "Earn more Robo-Dollars per liter.", "max": 10, "cost": func(n): return 500 * pow(40, n), "eff": func(n): return "%d%% Robo-Dollars per liter" % (100 + n * 25)},
	{"k": "relay", "n": "Drain Cart", "d": "A drain grate on wheels, hosed back to the depot. Park it near where you're pumping, step onto the grate, and your tank drains into the depot through the hose: no walk home. Drag it: hold E at its handle with an empty tank and walk.", "max": 1, "cost": func(_n): return 300.0},
	{"k": "relayLen", "n": "Longer Hose", "d": "More hose on the Drain Cart's reel: park it farther from the depot.", "max": 6, "cost": func(n): return 250 * pow(5.5, n), "eff": func(n): return "%d m of hose" % int(Relay.LEN[n]), "lock": func(): return "" if S.get("relay", 0) else "Buy the Drain Cart first"},
	{"k": "relayPump", "n": "Hose Pump", "d": "A stronger pump on the Drain Cart: your tank empties through its grate faster, so you spend less time standing on it and more time pumping.", "max": 5, "cost": func(n): return 300 * pow(6.5, n), "eff": func(n): return "a full tank drains in %s s" % _secs(1.0 / Relay.FLOW[n]), "lock": func(): return "" if S.get("relay", 0) else "Buy the Drain Cart first"},
	{"k": "portal", "n": "Pocket Portal", "d": "Press Q to send what's in your tank to the depot from anywhere (once it's at least half full).", "max": 1, "cost": func(_n): return 2e8, "lock": func(): return "" if Chapters.sea_depth() >= 500 else "Opens up once the sea is down to −500 m"},
]
const FP_MAX := 12
func _secs(x: float) -> String: return ("%.1f" % x) if x < 10 else str(roundi(x))
func fp_cost(n: int) -> float: return round(300 * pow(6, n))
const RD := "Ɍ" # Robo-Dollars (fonts/icons.ttf draws it as the coin: tools/make_icons.py)
const GM := "\uE000" # gems (drawn as the gem by the same font)
const STAGES := [[1.0, "Water Bottle"], [10.0, "Bucket"], [150.0, "Bathtub"], [1500.0, "Hot Tub"], [5e4, "Backyard Pool"], [2.5e6, "Olympic Pool"], [1e9, "Reservoir Tank"], [7.4e12, "Loch Ness Dome"], [1.51e14, "Lake Tahoe Tank"], [1.21e16, "Lake Superior Silo"], [3.75e18, "Mediterranean Silo"], [1.875e19, "Arctic Ocean Silo"], [3.1e20, "Atlantic Ocean Silo"], [7.14e20, "Pacific Ocean Silo"], [1.335e21, "Every Ocean on Earth"]]
const NEWS := [[30, "Coastal towns report the tide is \"extremely out.\""], [200, "The continental shelf is now one very large beach."], [1000, "Sunlight zone drained. Fish request sunscreen."], [2300, "Atlantis is above water. Residents say they were fine, actually."], [4000, "The abyssal plain is open for picnics."], [6000, "Hadal zone exposed. It is very, very far down."], [9000, "The sea is now one deep, narrow trench."]]
const LEVELMAP := [[0.0, 0.0], [.1, 200.0], [.45, 3800.0], [.82, 5300.0], [1.0, 10935.0]]
const ZONES := [[200, "200 m"], [1000, "1,000"], [4000, "4,000"], [6000, "6,000"], [10935, "10,935"]]
const LOOK0 := {"body": "#ff8a3d", "accent": "#f5f4ef", "eye": "#8ffbff", "ant": "#ffd23c", "face": "classic"}
const FACES := [["classic", "Classic"], ["happy", "Happy"], ["cat", ":3"], ["angry", "Grumpy"], ["sad", "Sad"], ["sleepy", "Sleepy"], ["star", "Starstruck"], ["heart", "Smitten"], ["wink", "Wink"], ["shades", "Cool"]]
const PAL := ["#ff8a3d", "#e8463c", "#ff5b7a", "#ff6fb5", "#c86bff", "#7d5cff", "#4f6bff", "#2aa3e6", "#2ad1c9", "#3fbf7f", "#8ed14b", "#ffd23c", "#ffae2b", "#a0703c", "#f5f4ef", "#d8dde3", "#8a94a3", "#3a3f4a", "#222630"]
const FACEC := ["#8ffbff", "#5fd4ff", "#7aa8ff", "#c58cff", "#ff8ad8", "#ff6b6b", "#ffb35c", "#ffe066", "#9dff8a", "#ffffff"]

func _init() -> void:
	var autos := [["Intern Bot", "Unpaid. Very enthusiastic. Carries a cup."], ["Garden Hose", "Gravity does the rest. Somehow."], ["Fire Engine", "Running in reverse."], ["Pump Station", "Industrial suction."], ["Pipeline to the Desert", "Nevada has questions."], ["Tanker Fleet", "Fill up, sail off, don't come back."], ["River Reverser", "Rivers now flow out of the sea."], ["Cloud Factory", "Mass-produced evaporation."], ["Orbital Straw", "A very long straw. From orbit."], ["Comet Cannon", "Fires frozen water into deep space."], ["Black Hole Drain", "Tiny, tame, terrifyingly thirsty."], ["Siphon to Mars", "Mars wanted oceans anyway."]]
	for k in autos.size():
		AUTO.append({"n": autos[k][0], "d": autos[k][1], "r": nice(AUTO_R0 * pow(AUTO_RX, k)), "c": nice(AUTO_C0 * pow(AUTO_CX, k)), "cap": AUTO_CAP[k] if k < AUTO_CAP.size() else 1})
	apply_profile("expedition")

## opening balance profiles: the first few tools and helpers, switchable per save (Settings) and in
## the simulator (profile=classic). "expedition" is the director's brief; "classic" is how the game
## opened before it (a slower, grindier start).
const PROFILES := {
	"expedition": {"hand": .2, "bulb": .6, "bulb_c": 15.0, "bottle": 1.0, "canteen": 3.0, "canteen_c": 10.0, "intern": .04, "imp_cheap": 1.6, "first_drop": 15.0, "chest_floor": 6.0},
	"classic": {"hand": .05, "bulb": .25, "bulb_c": 25.0, "bottle": .5, "canteen": 2.0, "canteen_c": 8.0, "intern": .1, "imp_cheap": .3, "first_drop": 40.0, "chest_floor": 40.0},
}
var profile := "expedition"
func prof(k: String) -> float: return float(PROFILES[profile][k])
func apply_profile(name: String) -> void:
	profile = name if PROFILES.has(name) else "expedition"
	ARMS[0].r = prof("hand")
	ARMS[1].r = prof("bulb")
	ARMS[1].c = prof("bulb_c")
	TANKS[0].cap = prof("bottle")
	TANKS[1].cap = prof("canteen")
	TANKS[1].c = prof("canteen_c")
	if AUTO.size(): AUTO[0].r = prof("intern")

## machine tuning (see tools/sim.gd): each tier pumps AUTO_RX× more and costs AUTO_CX× more;
## each unit costs AUTO_GROWTH× the last; owning 10/25/50/100/200 of one multiplies its output
var AUTO_R0 := .1
var AUTO_RX := 30.0
var AUTO_C0 := 12.0
var AUTO_CX := 32.0
var AUTO_GROWTH := 1.15
## light automation: a handful of interns and one of each big machine; upgrades do the rest
const AUTO_CAP := [16, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
func auto_cap(k: int) -> int: return int(AUTO[k].cap)
func auto_cost(k: int) -> float: return INF if S.own[k] >= auto_cap(k) else AUTO[k].c * pow(AUTO_GROWTH, S.own[k])
## each machine's upgrades: [key, name, description, levels, output × per level, first price (× the
## machine's price), price × per level]
var MACH_PARTS := [["motor", "Overclock", "Runs it harder.", 8, 2.0, 2.0, 3.3], ["intake", "Wider Intake", "Pulls in more per stroke.", 6, 1.5, 3.0, 2.7]]
var MACH_CAPX := .5 # (upgrades for a machine you can own lots of cost a bit more: √cap × the price)
func mparts(k: int) -> Dictionary:
	var arr: Array = S.mUp
	while arr.size() <= k: arr.append({})
	var d: Dictionary = arr[k] if arr[k] is Dictionary else {}
	var base := {"motor": 0, "intake": 0}
	for q in base: base[q] = int(d.get(q, 0))
	arr[k] = base
	return base
func mpart_cost(k: int, q: String, n: int) -> float:
	for d in MACH_PARTS:
		if d[0] == q: return INF if n >= int(d[3]) else float(AUTO[k].c) * pow(auto_cap(k), MACH_CAPX) * float(d[5]) * pow(float(d[6]), n) # (priced for all the units it upgrades)
	return INF
## one unit's output multiplier from its upgrades
func mult_of(k: int) -> float:
	var p := mparts(k)
	var m := 1.0
	for d in MACH_PARTS: m *= pow(float(d[4]), int(p[d[0]]))
	return m
## litres a second from machine k (all its units)
func auto_out(k: int) -> float: return AUTO[k].r * S.own[k] * mult_of(k)
func mult(_n: int) -> float: return 1.0 # (the old 10/25/50/100/200 milestones are gone)

# =====================================================================
# the world: a real-scale basin (1 unit = 1 meter)
# =====================================================================
const GN := 256
const CELL := 24.0
const NV := GN * GN
const HALF := (GN - 1) * CELL / 2.0
const A := CELL * CELL
const MAXD_M := 10935.0
const EPS := 0.02
const STEEP := 1.1 # steeper than this (about 48°) is a cliff: you slide off it, or climb it
var h := PackedFloat32Array()
var land := PackedByteArray()
var rock := PackedFloat32Array()
var noise := PackedFloat32Array()
var color_bytes := PackedByteArray()
var TRENCH := 0
var V0 := 1.0
var hypF := PackedFloat32Array()

## The world loops: walk, swim or sail off one edge and you're at the other (the grid's last row and
## column are the same place as its first). Everything that looks at the ground or water wraps.
const WIDE := HALF * 2.0
## the island's south beach, where the shack is: EZ(d) is d metres inland from it (EZ(44) is the
## waterline, the depot pad is EZ(36) to EZ(-40))
const SHORE_Z := 60.0
func EZ(d: float) -> float: return SHORE_Z - d
func wrap_c(v: float) -> float: return fposmod(v + HALF, WIDE) - HALF
## the shortest way from a to b along one axis, on the loop
func wrap_d(d: float) -> float: return d - WIDE * roundf(d / WIDE)
func vX(v: int) -> float: return (v % GN) * CELL - HALF
func vZ(v: int) -> float: return floor(v / GN) * CELL - HALF
func _gf(v: float) -> float: return fposmod((v + HALF) / CELL, GN - 1.0) # grid coordinate, wrapped
func vAt(x: float, z: float) -> int:
	return clampi(roundi(_gf(z)), 0, GN - 1) * GN + clampi(roundi(_gf(x)), 0, GN - 1)

func load_world() -> void:
	h = FileAccess.get_file_as_bytes("res://data/h.f32").to_float32_array()
	color_bytes = FileAccess.get_file_as_bytes("res://data/color.rgba8")
	var nb := FileAccess.get_file_as_bytes("res://data/noise.r8")
	noise.resize(nb.size())
	for i in nb.size(): noise[i] = nb[i] / 255.0
	land.resize(NV)
	rock.resize(NV)
	for k in NV:
		land[k] = 1 if h[k] >= 0 else 0
		rock[k] = color_bytes[4 * k + 3] / 255.0
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	TRENCH = int(meta.trench)
	V0 = float(meta.V0)
	hypF = PackedFloat32Array(meta.hypF)
	_load_lake_tree(meta.initialLakes)
	_build_ledger()
	_pick_sites()

# ---------------------------------------------------------------- Atlantis and the sea caves: where they are
## Atlantis sits on a platform the terrain bake levels for it (tools/bake.js: keep the two in step)
const ATLANTIS := Vector2(-1900, -700)
const ATL_R := 430.0
## the sea caves: one in each depth band, on gentle ground, picked the same way every time
const CAVE_BANDS := [[25.0, 80.0], [80.0, 300.0], [300.0, 900.0], [900.0, 1800.0], [1800.0, 3200.0], [3200.0, 5000.0]]
var cave_sites: Array = []  # {x, y, z, yaw, depth, id}
## inside a sea cave's walls, or inside one of Atlantis's buildings (where no rock, coral or trinket should grow)
func in_site(x: float, z: float) -> bool:
	for c in cave_sites:
		if absf(x - c.x) < 25 and absf(z - c.z) < 25 and Vector2(x - c.x, z - c.z).length() < 25.0: return true # (big sea fans would lean in through the walls)
	if absf(wrap_d(x - ATLANTIS.x)) < ATL_R + 40 and absf(wrap_d(z - ATLANTIS.y)) < ATL_R + 40:
		for c in col_static.get(col_key(floori(x / CG), floori(z / CG)), []):
			if c.get("atl", false) and col_dist(c, x, z) < .5: return true
	return false
## places where the sea floor's fine relief is smoothed away (x, z, inner radius, outer radius): Atlantis and the caves
var flat_sites: Array = []
func _pick_sites() -> void:
	cave_sites = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4477
	for bi in CAVE_BANDS.size():
		var band: Array = CAVE_BANDS[bi]
		for tries in 12000:
			var x := rng.randf_range(-HALF + 60, HALF - 60)
			var z := rng.randf_range(-HALF + 60, HALF - 120)
			var d := -base_at(x, z)
			if d < band[0] or d > band[1]: continue
			if Vector2(x, z).distance_to(ATLANTIS) < ATL_R + 300 or Vector2(x, z).distance_to(Vector2(-456, 2328)) < 800 or Vector2(x - 6, z - EZ(0)).length() < 260: continue
			var ok := true
			for c in cave_sites:
				if Vector2(x - c.x, z - c.z).length() < 600: ok = false
			if not ok: continue
			var e := 14.0
			var sl := maxf(absf(base_at(x + e, z) - base_at(x - e, z)), absf(base_at(x, z + e) - base_at(x, z - e))) / (2 * e)
			if sl > (.22 if tries < 6000 else .35): continue
			# face the mouth downhill (or anywhere, on the flat)
			var gx := base_at(x + e, z) - base_at(x - e, z)
			var gz := base_at(x, z + e) - base_at(x, z - e)
			var yaw := atan2(-gx, -gz) if Vector2(gx, gz).length() > .5 else rng.randf() * TAU
			cave_sites.append({"id": bi, "x": x, "z": z, "y": 0.0, "yaw": yaw, "depth": d})
			break
	flat_sites = [Vector4(ATLANTIS.x, ATLANTIS.y, ATL_R, ATL_R + 90)]
	for c in cave_sites: flat_sites.append(Vector4(c.x, c.z, 22, 40))
	for c in cave_sites: c.y = ground_at(c.x, c.z)

## the 24 m grid, interpolated over the same triangles the terrain mesh uses
func base_at(x: float, z: float) -> float:
	var fx := _gf(x)
	var fz := _gf(z)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * GN + i
	if tx + tz <= 1.0:
		return h[k] + (h[k + 1] - h[k]) * tx + (h[k + GN] - h[k]) * tz
	return h[k + GN + 1] + (h[k + GN] - h[k + GN + 1]) * (1 - tx) + (h[k + 1] - h[k + GN + 1]) * (1 - tz)

## value noise on a 256-wide tileable lattice (the GPU samples the very same lattice)
func vn(x: float, z: float) -> float:
	var xi := floori(x)
	var zi := floori(z)
	var fx := x - xi
	var fz := z - zi
	var u := fx * fx * (3 - 2 * fx)
	var v := fz * fz * (3 - 2 * fz)
	var i0 := xi & 255
	var i1 := (xi + 1) & 255
	var j0 := (zi & 255) * 256
	var j1 := ((zi + 1) & 255) * 256
	return lerpf(lerpf(noise[j0 + i0], noise[j0 + i1], u), lerpf(noise[j1 + i0], noise[j1 + i1], u), v) * 2.0 - 1.0

func rock_at(x: float, z: float) -> float:
	var fx := _gf(x)
	var fz := _gf(z)
	var i := int(fx)
	var j := int(fz)
	var k := j * GN + i
	return lerpf(lerpf(rock[k], rock[k + 1], fx - i), lerpf(rock[k + GN], rock[k + GN + 1], fx - i), fz - j)

## small-scale relief: sand ripples on gentle ground, broken rock on slopes (the shader draws the same thing)
func detail_at(x: float, z: float) -> float:
	var m := 1.0
	for fs in flat_sites: # (smoothed away round Atlantis and the caves)
		var f: Vector4 = fs
		if absf(x - f.x) > f.w or absf(z - f.y) > f.w: continue
		m *= smooth((Vector2(x - f.x, z - f.y).length() - f.z) / (f.w - f.z))
	if z > EZ(74) and z < EZ(-60): m *= 1.0 - smooth((z - EZ(74)) / 12.0) * smooth((EZ(-60) - z) / 12.0) * smooth((x + 80) / 12.0) * smooth((112 - x) / 12.0)
	if m <= 0: return 0.0
	var r := rock_at(x, z)
	var b := base_at(x, z)
	var d := sin((x * .8 + z * .6) * 1.9 + vn(x * .05, z * .05) * 5) * .045 + vn(x * .13 + 17, z * .13 + 5) * .2 + vn(x * .5 + 3, z * .5 + 1) * .05
	if b > 0: d *= .5
	if r > .01:
		var n := vn(x * .08 + 3, z * .08 + 9)
		var rk := pow(1 - absf(n), 2) - .3 + vn(x * .3 + 1, z * .3 + 2) * .24 + vn(x * .9 + 5, z * .9) * .06
		d = lerpf(d, rk, r)
	# the sea floor's own relief (as in common.gdshaderinc): dunes and megaripples on sediment; ridged
	# outcrops broken into ledges, with boulder lumps, on rock
	var A := smooth((-b - 2.5) / 10.0)
	if A > 0:
		var dun := vn(x * .035 + 31, z * .035 + 7) * .7 + sin((x * .6 + z * .8) * .12 + vn(x * .02, z * .02) * 4) * .35 * smooth(vn(x * .012 + 5, z * .012 + 2) * 1.6 + .2)
		var n2 := vn(x * .022 + 40, z * .022 + 11)
		var q := (pow(1 - absf(n2), 3) * 5 + vn(x * .07 + 9, z * .07 + 3) * 1.2) / 1.4
		var led := (floorf(q) + smooth((q - floorf(q) - .35) / .3)) * 1.4
		var lump := vn(x * .18 + 2, z * .18 + 8) * .55 + vn(x * .45, z * .45 + 4) * .18
		d += A * lerpf(dun, led + lump - 2.0, smooth((r - .05) / .5))
	# below the shallows, knobbly ground at the 10-50 m scale: warped ridges, hummocks and hollows, stronger
	# the deeper it gets and on rock, patchy from place to place, so no stretch of floor is a smooth ramp
	var A2 := smooth((-b - 25.0) / 120.0)
	if A2 > 0:
		var wx := vn(x * .006 + 11, z * .006 + 3) * 30.0
		var wz := vn(x * .006 + 7, z * .006 + 19) * 30.0
		var rr := 1.0 - absf(vn((x + wx) * .02 + 5, (z + wz) * .02 + 1))
		var hum := vn((x + wx) * .045 + 2, (z + wz) * .045 + 9) * .6 + vn(x * .09 + 4, z * .09 + 7) * .25
		var amp := (1.5 + 6.0 * smooth((-b - 200.0) / 1500.0)) * (.45 + .55 * smooth(vn(x * .004 + 1, z * .004 + 2) * 1.5 + .3)) * (1.0 + .6 * r)
		d += A2 * (rr * rr * 1.6 - .55 + hum) * amp
	return d * m

## the sea floor between grid points, rounded off (a cubic B-spline over the 4 × 4 points round it) instead
## of flat triangles, so slopes, benches and canyons read as landforms and not as facets. Only under water:
## the beach and the island keep exactly the shape they always had. (common.gdshaderinc does the same.)
func _hw(i: int, j: int) -> float: return h[posmod(j, GN - 1) * GN + posmod(i, GN - 1)]
static func _bs(t: float) -> Vector4:
	var t2 := t * t
	var t3 := t2 * t
	return Vector4((1 - t) * (1 - t) * (1 - t), 3 * t3 - 6 * t2 + 4, -3 * t3 + 3 * t2 + 3 * t + 1, t3) / 6.0
func seabed_at(x: float, z: float) -> float:
	var lin := base_at(x, z)
	var k := smooth((-lin - 3.0) / 6.0)
	if k <= 0: return lin
	var fx := _gf(x)
	var fz := _gf(z)
	var i := floori(fx)
	var j := floori(fz)
	var wx := _bs(fx - i)
	var wz := _bs(fz - j)
	var sum := 0.0
	for b in 4:
		var row := _hw(i - 1, j - 1 + b) * wx.x + _hw(i, j - 1 + b) * wx.y + _hw(i + 1, j - 1 + b) * wx.z + _hw(i + 2, j - 1 + b) * wx.w
		sum += row * wz[b]
	return lerpf(lin, sum, k)

func ground_at(x: float, z: float) -> float:
	return seabed_at(x, z) + detail_at(x, z)

## props sit on the plain grid but never above it, so nothing floats where the far terrain has no relief drawn
func prop_y(x: float, z: float) -> float:
	return base_at(x, z) + minf(0.0, detail_at(x, z))

func grad_at(x: float, z: float) -> Vector2:
	var e := 0.5
	return Vector2((ground_at(x + e, z) - ground_at(x - e, z)) / (2 * e), (ground_at(x, z + e) - ground_at(x, z - e)) / (2 * e))

func slope_at(x: float, z: float) -> float:
	return grad_at(x, z).length()

# =====================================================================
# lakes: a drainage tree baked offline (tools/bake.js).
# Each node is a basin; its vertices are one contiguous run of `dfs`. A lake is a node with a level.
# Draining past the node's merge height splits it into its child basins.
# =====================================================================
class Lake:
	var node: int
	var L: float
	var vol: float
	var slot: int
	var ocean := false # the connected ocean (a stable lineage: only the ocean's own largest child inherits it)

var t_parent := PackedInt32Array()
var t_merge := PackedFloat64Array()
var t_lo := PackedInt32Array()
var t_hi := PackedInt32Array()
var t_own := PackedInt32Array()
var dfs := PackedInt32Array()
var cell_node := PackedInt32Array()
var pre := PackedFloat64Array()
var hD := PackedFloat32Array()
var lakes: Array = []
var sea: Lake = null
var lake_owner := PackedInt32Array() # per vertex: the slot of the lake whose basin holds it, or -1
var slot_lake: Array = [] # slot -> Lake (or null)
const MAX_SLOTS := 1024
var levels := PackedFloat32Array() # slot -> water level (the water shader reads this)
var lake_struct_dirty := true
var _init_lakes := []

func _load_lake_tree(init: Array) -> void:
	var b := FileAccess.get_file_as_bytes("res://data/lakes.bin")
	var hdr := b.slice(0, 8).to_int32_array()
	var n := hdr[0]
	var o := 8
	t_parent = b.slice(o, o + 4 * n).to_int32_array(); o += 4 * n
	t_merge = b.slice(o, o + 8 * n).to_float64_array(); o += 8 * n
	t_lo = b.slice(o, o + 4 * n).to_int32_array(); o += 4 * n
	t_hi = b.slice(o, o + 4 * n).to_int32_array(); o += 4 * n
	t_own = b.slice(o, o + 4 * n).to_int32_array(); o += 4 * n
	dfs = b.slice(o, o + 4 * NV).to_int32_array(); o += 4 * NV
	cell_node = b.slice(o, o + 4 * NV).to_int32_array(); o += 4 * NV
	pre = b.slice(o, o + 8 * (NV + 1)).to_float64_array()
	hD.resize(NV)
	for p in NV: hD[p] = h[dfs[p]]
	_init_lakes = init
	lake_owner.resize(NV)
	levels.resize(MAX_SLOTS)
	slot_lake.resize(MAX_SLOTS)

## water volume (m³) of basin `node` filled to level L (valid for L >= its merge height)
func basin_volume(node: int, L: float) -> float:
	var lo := t_lo[node]
	var ow := t_own[node]
	var cnt := ow - lo
	var sum := pre[ow] - pre[lo]
	var a := ow
	var b := t_hi[node]
	while a < b:
		var m := (a + b) >> 1
		if hD[m] < L: a = m + 1
		else: b = m
	cnt += a - ow
	sum += pre[a] - pre[ow]
	return (cnt * L - sum) * A

func _level_for(node: int, vol_target: float, hi: float) -> float:
	var lo := t_merge[node]
	for _i in 48:
		var m := (lo + hi) * .5
		if basin_volume(node, m) < vol_target: lo = m
		else: hi = m
	return (lo + hi) * .5

func _new_lake(node: int, L: float) -> Lake:
	var lk := Lake.new()
	lk.node = node
	lk.L = L
	lk.vol = basin_volume(node, L)
	lk.slot = -1
	return lk

func reset_lakes() -> void:
	lakes.clear()
	for nd in _init_lakes: lakes.append(_new_lake(int(nd), 0.0))
	_mark_ocean_largest()
	_rebuild_lake_index()

func _mark_ocean_largest() -> void:
	var best: Lake = null
	for lk in lakes:
		lk.ocean = false
		if best == null or lk.vol > best.vol: best = lk
	if best: best.ocean = true

func lakes_to_save() -> Array:
	var out := []
	for lk in lakes: out.append([lk.node, lk.L, 1 if lk.ocean else 0])
	return out

func lakes_from_save(a: Array) -> void:
	lakes.clear()
	var flagged := false
	for e in a:
		var lk := _new_lake(int(e[0]), float(e[1]))
		if e.size() > 2 and int(e[2]) == 1:
			lk.ocean = true
			flagged = true
		if lk.vol >= A * .3: lakes.append(lk)
	if not flagged and a.size() > 0 and not S.get("oceanGone", false): _mark_ocean_largest() # older saves: the biggest body is the ocean
	_rebuild_lake_index()

## physical water left in the basin (m³), and the logical liters that physical removal corresponds to
func water_left() -> float:
	var v := 0.0
	for lk in lakes: v += lk.vol
	return v

func _rebuild_lake_index() -> void:
	lake_owner.fill(-1)
	slot_lake.fill(null)
	var s := 0
	for lk in lakes:
		lk.slot = s
		slot_lake[s] = lk
		levels[s] = lk.L
		for p in range(t_lo[lk.node], t_hi[lk.node]): lake_owner[dfs[p]] = s
		s += 1
		if s >= MAX_SLOTS: break
	_pick_sea()
	lake_struct_dirty = true
	lakes_changed.emit()

func _pick_sea() -> void:
	sea = null
	for lk in lakes:
		if lk.ocean: sea = lk

func is_wet(k: int) -> bool:
	var s := lake_owner[k]
	return s >= 0 and levels[s] > h[k] + EPS

func lake_of(k: int) -> Lake:
	var s := lake_owner[k]
	if s < 0 or levels[s] <= h[k] + EPS: return null
	return slot_lake[s]

func level_at(k: int) -> float:
	return levels[lake_owner[k]]

## take dV m³ out of a lake; splits it at saddles. Returns what actually came out.
func drain_lake(lk: Lake, dV: float) -> float:
	if lk == null or dV <= 0 or lk.vol <= 0: return 0.0
	var before := lk.vol
	var target := before - dV
	var floor_vol := basin_volume(lk.node, t_merge[lk.node])
	if target > floor_vol:
		lk.L = _level_for(lk.node, target, lk.L)
		lk.vol = target
		levels[lk.slot] = lk.L
		return dV
	# drained down to the saddle: this lake becomes its child basins (or dries up)
	var mh := t_merge[lk.node]
	lakes.erase(lk)
	var got := before
	var biggest: Lake = null
	for c in _children_of(lk.node):
		var nl := _new_lake(c, mh)
		if nl.vol >= A * .3:
			lakes.append(nl)
			got -= nl.vol
			if biggest == null or nl.vol > biggest.vol: biggest = nl
	# the ocean keeps its identity: the part that leads down to the Mariana Trench is still the ocean
	# (or, once the trench has its own basin, the biggest part); the rest are trapped lakes
	if lk.ocean:
		var heir: Lake = null
		for nl in lakes:
			if nl.node != lk.node and _children_of(lk.node).has(nl.node) and basin_has(nl.node, TRENCH): heir = nl
		if heir == null: heir = biggest
		if heir: heir.ocean = true
		else: S.oceanGone = true
	_rebuild_lake_index()
	return got

var dfs_pos := PackedInt32Array()
func basin_has(node: int, v: int) -> bool:
	if dfs_pos.is_empty():
		dfs_pos.resize(NV)
		for p in NV: dfs_pos[dfs[p]] = p
	var p := dfs_pos[v]
	return p >= t_lo[node] and p < t_hi[node]

var _kids_cache := {}
func _children_of(node: int) -> Array:
	if _kids_cache.is_empty():
		for i in t_parent.size():
			var p := t_parent[i]
			if p >= 0:
				if not _kids_cache.has(p): _kids_cache[p] = []
				_kids_cache[p].append(i)
	return _kids_cache.get(node, [])

## (the ocean is a fixed lineage now; this just re-finds it after changes)
func refresh_sea() -> void:
	var old := sea
	_pick_sea()
	if sea != old: lakes_changed.emit()

func trapped_count() -> int:
	var c := 0
	for lk in lakes:
		if lk != sea and lk.vol > A * 4: c += 1
	return c

func lake_deep_cell(lk: Lake) -> int:
	return dfs[t_lo[lk.node]] # the lowest vertex of the basin

func level_for_m(D: float) -> float:
	var p := clampf(log(1.0 + D / LOGK) / log(10.0) / LOGT, 0, 1)
	for k in range(1, LEVELMAP.size()):
		var p1: float = LEVELMAP[k][0]
		var d1: float = LEVELMAP[k][1]
		var p0: float = LEVELMAP[k - 1][0]
		var d0: float = LEVELMAP[k - 1][1]
		if p <= p1: return lerpf(d0, d1, (p - p0) / (p1 - p0))
	return MAXD_M

func phi(D: float) -> float:
	var hn := hypF.size()
	var q := clampf(level_for_m(D) / MAXD_M, 0, 1) * (hn - 1)
	var i := int(q)
	if i >= hn - 1: return 1.0
	return lerpf(hypF[i], hypF[i + 1], q - i)

## The water ledger. Every cubic metre of water in the basin is worth a fixed number of liters,
## set by how deep it sits: shallow water is cheap, trench water is worth astronomically more
## (the log curve that gives every depth its share of the game). Because the value belongs to the
## water itself, the total of everything is exactly TOTAL whatever order it's drained in: the
## ocean, the trapped lakes and the depot always agree, and the Earth is dry when R reaches TOTAL.
## S.R counts every liter physically taken out (banked, in a tank, or in flight); S.D is banked.
var ld_R := PackedFloat64Array() # by depth step: liters represented by all the water above it
var ld_V := PackedFloat64Array() # by depth step: basin volume above it (m³)
func _build_ledger() -> void:
	var hn := hypF.size()
	ld_R.resize(hn)
	ld_V.resize(hn)
	for i in hn:
		var d := float(i) / (hn - 1) * MAXD_M
		ld_V[i] = V0 * hypF[i]
		# the liters at which the curve reaches depth d (level_for_m is monotone in D)
		var lo := 0.0
		var hi := TOTAL
		if i == 0: hi = 0.0
		elif i == hn - 1: lo = TOTAL
		else:
			for _k in 90:
				var m := sqrt(maxf(lo, 1.0) * hi) if lo > 0 else hi * 1e-12
				if level_for_m(m) < d: lo = m
				else: hi = m
				if hi - lo <= hi * 1e-9: break
		ld_R[i] = hi
	ld_R[hn - 1] = TOTAL

## liters per m³ for water between depths da and db: the cumulative tables are interpolated, so
## this is continuous in both ends (a lake's level can be solved for exactly); a range too thin to
## hold any basin volume uses the local slab, widened until there's water to average over
func _ledger_at(f: float, tab: PackedFloat64Array) -> float:
	var i := clampi(int(f), 0, tab.size() - 2)
	return lerpf(tab[i], tab[i + 1], clampf(f - i, 0, 1))
func ledger_density(da: float, db: float) -> float:
	var hn := ld_R.size()
	var fa := clampf(minf(da, db) / MAXD_M, 0, 1) * (hn - 1)
	var fb := clampf(maxf(da, db) / MAXD_M, 0, 1) * (hn - 1)
	var dv := _ledger_at(fb, ld_V) - _ledger_at(fa, ld_V)
	if dv >= A: return (_ledger_at(fb, ld_R) - _ledger_at(fa, ld_R)) / dv
	var ia := clampi(int(fa), 0, hn - 2)
	var ib := ia + 1
	dv = ld_V[ib] - ld_V[ia]
	while dv < A and (ia > 0 or ib < hn - 1):
		ia = maxi(0, ia - 1)
		ib = mini(hn - 1, ib + 1)
		dv = ld_V[ib] - ld_V[ia]
	return (ld_R[ib] - ld_R[ia]) / maxf(dv, 1e-6)

static func depth_of(L: float) -> float: return maxf(0.0, -L)

## take x liters out of a lake (or as much as it holds). Returns the liters actually taken.
## The level it drops to is solved for exactly (by bisection on the lake's own volume curve), so a
## big request near the surface (where water is cheap and a few liters is metres of sea) is worth
## exactly what was asked, never more. If the lake splits on the way down, the ocean carries on in
## its own lineage; a trapped lake stops at the split (its parts are separate lakes now).
func take_liters(lk: Lake, x: float) -> float:
	if clean: return 0.0 # (Clean the Earth: the sea stays where it is)
	if lk == null or x <= 0 or lk.vol <= 0: return 0.0
	x = minf(x, TOTAL - S.R)
	if x <= 0: return 0.0
	var credited := 0.0
	for _i in 400: # (each split near the surface is a step; there are many small saddles up there)
		if lk == null or not lakes.has(lk) or credited >= x * .99999: break
		var need := x - credited
		var L0 := lk.L
		var fl: float = t_merge[lk.node]
		var d0 := depth_of(L0)
		var v_all: float = lk.vol - basin_volume(lk.node, fl)
		var c_all := v_all * ledger_density(d0, depth_of(fl))
		if c_all <= need:
			var ocean: bool = lk.ocean
			var part := drain_lake(lk, lk.vol + 1.0) # down to the saddle: it splits (or dries up)
			credited += minf(part, v_all) * ledger_density(d0, depth_of(fl))
			if not ocean or sea == null: break
			lk = sea
			continue
		var lo := fl
		var hi := L0
		for _k in 48:
			var m := (lo + hi) * .5
			if (lk.vol - basin_volume(lk.node, m)) * ledger_density(d0, depth_of(m)) > need: lo = m
			else: hi = m
		var dv := lk.vol - basin_volume(lk.node, hi)
		if dv <= 0:
			credited = x # less than a sliver of water: it's accounted, there's nothing to move
			break
		var part2 := drain_lake(lk, dv)
		credited += part2 * ledger_density(d0, depth_of(hi))
		break
	credited = minf(credited, TOTAL - S.R)
	S.R += credited
	return credited

## how many logical liters, starting at R0, remove a physical fraction dphi of the basin (at most xmax)
func liters_for(R0: float, dphi: float, xmax: float) -> float:
	if dphi <= 0: return 0.0
	var p0 := phi(R0)
	if phi(R0 + xmax) - p0 <= dphi: return xmax
	var lo := 0.0
	var hi := xmax
	for _i in 60:
		var m := (lo + hi) * .5
		if phi(R0 + m) - p0 < dphi: lo = m
		else: hi = m
	return hi

## drain a whole (small) lake and return the liters it was worth
func clear_lake(lk: Lake) -> float:
	var total := 0.0
	for _i in 8:
		if lk == null or not lakes.has(lk): break
		var bottom := depth_of(h[lake_deep_cell(lk)])
		total += take_liters(lk, lk.vol * ledger_density(depth_of(lk.L), bottom) * 1.1 + 1.0)
	return total

## logical liters that the physical state corresponds to (used to reconcile old saves)
func R_from_world() -> float:
	var removed := clampf(1.0 - water_left() / V0, 0, 1)
	return liters_for(0.0, removed, TOTAL)

# =====================================================================
# state + save
# =====================================================================
const SAVE_PATH := "user://drain_the_earth.json"
var save_path := SAVE_PATH # (the save tests point this somewhere else, so they never touch your game)

# ---------------------------------------------------------------- the two games
## Drain the Earth (empty the oceans) and Clean the Earth (clean them up: scripts/clean.gd). You pick
## one when you start a new world; each keeps its own save, and nothing carries between them.
## user://mode.cfg remembers which one you were playing.
const CLEAN_SAVE := "user://clean_the_earth.json"
const MODE_CFG := "user://mode.cfg"
var mode := "drain"
var clean: Clean = null
var sick := 0.0 # (Clean the Earth) how filthy it is where you are, 0..1
func is_clean() -> bool: return mode == "clean"
static func save_of(m: String) -> String: return CLEAN_SAVE if m == "clean" else SAVE_PATH
func has_save(m: String) -> bool:
	var p := save_of(m)
	if not FileAccess.file_exists(p): return false
	var o = JSON.parse_string(FileAccess.get_file_as_string(p))
	return typeof(o) == TYPE_DICTIONARY and o.has("S") and o.S.get("started", false)
## which game to boot into: --mode=clean on the command line, else the one you last played
var boot_action := "" # (what the title menu asked for before a restart: "play" a save, or start a "new" world)
func load_mode() -> void:
	var m := "drain"
	var cf := ConfigFile.new()
	if cf.load(MODE_CFG) == OK:
		m = String(cf.get_value("game", "mode", "drain"))
		boot_action = String(cf.get_value("game", "boot", ""))
		if boot_action != "":
			cf.set_value("game", "boot", "")
			cf.save(MODE_CFG)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): m = a.substr(7)
	set_mode(m, false)
func _cfg_set(key: String, v) -> void:
	var cf := ConfigFile.new()
	cf.load(MODE_CFG) # (keep what else is in there)
	cf.set_value("game", key, v)
	cf.save(MODE_CFG)
func set_mode(m: String, remember := true) -> void:
	mode = "clean" if m == "clean" else "drain"
	save_path = save_of(mode)
	if remember: _cfg_set("mode", mode)
## what the next launch should do without stopping at the title menu (see load_mode)
func set_boot(action: String) -> void: _cfg_set("boot", action)
## Clean the Earth opens up once you've finished Drain the Earth (or if you've already a Clean world going)
func clean_unlocked() -> bool:
	var cf := ConfigFile.new()
	if cf.load(MODE_CFG) == OK and bool(cf.get_value("game", "cleanUnlocked", false)): return true
	if has_save("clean"): return true
	return bool(save_info("drain").get("won", false))
func unlock_clean() -> void: _cfg_set("cleanUnlocked", true)
## a save's headline numbers, for the title menu's Load Game list ({} when there's no game there)
func save_info(m: String) -> Dictionary:
	var p := save_of(m)
	if not FileAccess.file_exists(p): return {}
	var o = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(o) != TYPE_DICTIONARY or not o.has("S") or not o.S.get("started", false): return {}
	var s: Dictionary = o.S
	var D := float(s.get("D", 0.0))
	var st := STAGES.size() - 1
	for i in STAGES.size():
		if D < float(STAGES[i][0]):
			st = i
			break
	return {"played": float(s.get("played", 0.0)), "saved": float(s.get("saved", 0.0)), "won": bool(s.get("won", false)), "D": D,
		"stage": String(STAGES[st][1]), "coins": float(s.get("coins", 0.0)), "kg": float(s.get("cleanKg", 0.0)), "pcs": int(s.get("cleanPcs", 0))}
var S := {}

func fresh() -> Dictionary:
	var own := []
	for _i in AUTO.size(): own.append(0)
	return {"ver": WORLD_VER, "profile": profile, "D": 0.0, "R": 0.0, "oceanGone": false, "order": 0, "bubblePopped": false, "chDone": 0, "chSeen": -1, "taskPaid": [], "regions": {}, "regionsCleared": 0, "boat": 1, "boatPos": [], "boatHull": 0, "boatEng": 0, "boatTank": 0, "boatWater": 0.0, "boatIntake": false, "boatDriven": false, "pin": "", "zipRides": 0, "slideRides": 0, "fpCleared": 0, "pumpNet": false, "firstWreck": false, "coins": 0.0, "carry": 0.0, "arm": 0, "armMax": 0, "tank": 0, "tankMax": 0, "armUp": [], "tankUp": [],
		"jet": 0, "jThrust": 0, "jVec": 0, "jFuel": 0, "jRech": 0, "claws": 0, "reach": 0, "spout": 0,
		"subTab": "arm:0", "toolCat": "arm", "robCat": "move", "funCat": "luck", "machCat": 0, "recCat": "stats", "song": 0, "maxDepth": 0.0, "tapes": [], "own": own, "mUp": [],
		"servo": 0, "spring": 0, "dbl": 0, "turbo": 0, "jets": 0, "slick": 0, "prop": 0, "skim": 0, "magnet": 0, "wallrun": 0, "gulp": 0, "ballast": 0, "floaty": 0, "cannon": 0, "luck": 0, "compound": 0, "bubbleVal": 0, "rainbow": 0, "duck": 0, "petCrab": 0, "petSlug": 0, "pet": "", "duckPaddle": 0, "duckNose": 0, "hats": [""], "hat": "", "trails": [""], "trail": "", "drops": [], "nextDrop": 0.0, "nextEvent": 0.0, "tod": .32, "gems": 0, "fins": 0, "aqjet": 0, "lamp": 0, "sonar": 0, "relics": [], "chests": [], "pearls": [], "trinkets": [], "sights": [], "pinged": [], "knits": [], "ach": [], "wear": {"ant": false, "scarf": false, "charm": "", "warmers": false}, "bottles": 0,
		"drain": 0, "ref": 0, "portal": 0, "relay": 0, "relayLen": 0, "relayPump": 0, "relayPos": [], "relayBuf": 0.0, "found": [], "fp": 0, "pumps": [], "x": 6.0, "z": EZ(30), "news": 0,
		"played": 0.0, "started": false, "won": false, "saved": 0, "maxTrap": -1, "music": true, "sfx": true,
		"vol": {"master": .8, "music": .6, "sfx": .8}, "autoCam": true, "shadows": true, "look": LOOK0.duplicate(), "tab": "tools",
		"orderAt": 0.0, "firstBubble": false, "day": 0, "dry": false, "dropWin": 0.0, "firstDropPaid": false, "encT": 0.0, "evLast": {}, "missed": [], "firstVisit": false, "welcome": false, "quietUntil": 0.0,
		"claimed": {}, "books": {}, "partied": false, "pinBuy": {}, "showProject": true, "reduceMotion": false,
		"mode": mode, "cleanGot": {}, "cleanPay": 0.0, "cleanKg": 0.0, "cleanPcs": 0, "cleanFacts": [], "cleanMile": [], "crew": {}, "cleanFreed": [], "cleanSpill": {}, "cleanTap": [], "cleanBack": []}

## Who owns what, for co-op later (the director's brief, Phase E): shared state is the world and the
## crew's joint project (one copy, owned by the host); personal state belongs to each robot (its own
## tools, upgrades, look and settings). Every key in a save must be in exactly one of these lists:
## tools/savetest.gd fails if a new key turns up unclassified.
const SHARED_KEYS := ["ver", "profile", "D", "R", "oceanGone", "order", "orderAt", "bubblePopped", "firstBubble", "chDone", "chSeen", "taskPaid",
	"regions", "regionsCleared", "boat", "boatPos", "boatHull", "boatEng", "boatTank", "boatWater", "boatIntake", "boatDriven", "zipRides", "slideRides", "fpCleared", "pumpNet", "firstWreck", "coins", "gems", "own",
	"drops", "nextDrop", "dropWin", "firstDropPaid", "nextEvent", "encT", "nextVisit", "nextWeather", "evLast", "missed", "firstVisit", "welcome", "quietUntil",
	"mUp", "tod", "day", "relics", "chests", "pearls", "trinkets", "sights", "pinged", "found", "drain", "ref", "relay", "relayLen", "relayPump", "relayPos", "relayBuf", "fp", "pumps", "news", "played", "started", "won", "dry", "saved", "maxTrap",
	"claimed", "books", "mode", "cleanGot", "cleanKg", "cleanPcs", "cleanFacts", "cleanMile", "crew", "cleanFreed", "cleanSpill", "cleanTap", "cleanBack"]
const PERSONAL_KEYS := ["carry", "arm", "armMax", "tank", "tankMax", "armUp", "tankUp", "jet", "jThrust", "jVec", "jFuel", "jRech", "claws", "reach", "spout",
	"subTab", "toolCat", "robCat", "funCat", "machCat", "recCat", "song", "maxDepth", "tapes", "servo", "spring", "dbl", "turbo", "jets", "slick", "prop", "skim", "magnet", "wallrun", "gulp",
	"ballast", "floaty", "cannon", "luck", "compound", "bubbleVal", "rainbow", "duck", "petCrab", "petSlug", "pet", "duckPaddle", "duckNose", "hats", "hat",
	"trails", "trail", "fins", "aqjet", "lamp", "sonar", "knits", "ach", "wear", "bottles", "portal", "x", "z", "music", "sfx", "vol", "autoCam", "shadows",
	"look", "tab", "pin", "partied", "pinBuy", "showProject", "reduceMotion", "cleanPay"]
const TRANSIENT_KEYS := ["migrated", "migratedIsland", "migratedFloor", "migratedDrain"]

## the save, split the way a host and its crew would hold it
func state_split() -> Dictionary:
	var out := {"shared": {}, "personal": {}, "unknown": []}
	for k in S:
		if SHARED_KEYS.has(k): out.shared[k] = S[k]
		elif PERSONAL_KEYS.has(k): out.personal[k] = S[k]
		elif not TRANSIENT_KEYS.has(k): out.unknown.append(k)
	return out

## machine time while you were away: at most an hour, from the open ocean, paid as machine water
func apply_offline(away_secs: float) -> float:
	var away := clampf(away_secs, 0, 3600)
	var gain := away * auto_rate()
	if gain <= 1 or sea == null: return 0.0
	var c := take_liters(sea, gain)
	credit(c, "machine")
	return c

func save_game(px: float, pz: float) -> void:
	if not S.started: return
	S.saved = Time.get_unix_time_from_system()
	S.x = px
	S.z = pz
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"S": S, "lakes": lakes_to_save()}))

func load_game() -> bool:
	if not FileAccess.file_exists(save_path): return false
	var o = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(o) != TYPE_DICTIONARY or not o.has("S") or not o.S.get("started", false): return false
	var f := fresh()
	for k in o.S: f[k] = o.S[k]
	var own: Array = []
	for i in AUTO.size(): own.append(int(o.S.own[i]) if o.S.has("own") and i < o.S.own.size() else 0)
	f.own = own
	if not o.S.has("mUp"):
		var mu: Array = []
		for i in AUTO.size():
			var capk: int = AUTO_CAP[i] if i < AUTO_CAP.size() else 1
			var n: int = own[i]
			var lv := 0
			if n > capk:
				var old_m := 1.0
				for b in BONUS.size():
					if n >= BONUS[b]: old_m *= [1.5, 1.5, 1.5, 1.5, 2.0][b]
				lv = clampi(ceili(log(n * old_m / capk) / log(2.0)), 0, 8)
				own[i] = capk
			mu.append({"motor": lv, "intake": 0})
		f.mUp = mu
	if not o.S.has("gulp"): # Lucky Gulp was a part on each pump: it's one robot upgrade now
		var best := 0
		for d in o.S.get("armUp", []):
			if d is Dictionary: best = maxi(best, int(d.get("crit", 0)))
		f.gulp = mini(best, 5)
	var v: Dictionary = fresh().vol
	for k in f.vol: v[k] = f.vol[k]
	f.vol = v
	var lk := LOOK0.duplicate()
	for k in f.look: lk[k] = f.look[k]
	f.look = lk
	for k in ["armMax", "arm", "tank", "tankMax", "jet", "jThrust", "jVec", "jFuel", "jRech", "claws", "reach", "spout", "song", "servo", "spring", "dbl", "turbo", "jets", "slick", "prop", "skim", "magnet", "wallrun", "gulp", "ballast", "floaty", "cannon", "luck", "bubbleVal", "rainbow", "duck", "compound", "petCrab", "petSlug", "duckPaddle", "duckNose", "gems", "fins", "aqjet", "lamp", "sonar", "drain", "ref", "portal", "relay", "relayLen", "relayPump", "fp", "news", "maxTrap"]:
		f[k] = int(f[k])
	for k in ["boatHull", "boatEng", "boatTank"]: f[k] = int(f[k])
	if not o.S.has("boatHull"): # the boat used to cost money: everyone has one now
		f.boatDriven = int(o.S.get("boat", 0)) > 0
		f.boat = 1
	if f.drain > 0: # the fixed Intake Drain became the Drain Cart: get the cart for it, or your money back
		f.drain = 0
		if f.relay > 0: f.coins = float(f.coins) + 150.0
		else: f.relay = 1
		f.migratedDrain = true
	if f.duck > 0 and f.petCrab == 0 and f.petSlug == 0: # Quackers retired; he's been replaced by a crab
		f.petCrab = 1
		f.pet = "crab"
	S = f
	apply_profile(String(S.get("profile", "expedition")))
	if not o.S.has("order") and float(S.D) >= 150: S.order = Orders.LIST.size() # past the starter orders already
	Chapters.migrate(S, o.S.has("chDone"))
	var ver := int(o.S.get("ver", 1))
	var fits := true # (a save from a different sea floor names lake basins this one hasn't got)
	for e in o.get("lakes", []):
		if not (e is Array) or int(e[0]) < 0 or int(e[0]) >= t_lo.size(): fits = false
	if not fits and ver >= WORLD_VER: ver = 3
	S.ver = ver
	if ver >= WORLD_VER: lakes_from_save(o.get("lakes", []))
	else: reset_lakes() # (an older world's lakes don't fit this one: migrate_island rebuilds them)
	# saves from before the water ledger: count everything banked or carried as gone
	if ver < 2:
		S.R = clampf(float(S.D) + float(S.carry), 0, TOTAL)
		S.D = clampf(maxf(float(S.D), S.R - float(S.carry)), 0, TOTAL)
		S.ver = 2
		S.migrated = true
	# version 3 is the island world: the old basin's lakes and places don't exist any more. Keep
	# everything you've earned; rebuild the water from your ledger (the same liters gone, from the new
	# sea), and put you, the boat and your field pumps back at the shack
	if int(S.get("ver", 2)) < 3: migrate_island()
	elif int(S.get("ver", 2)) < WORLD_VER: # versions 4 and 5 reshaped the sea floor: same rebuild, its own note
		migrate_island()
		S.erase("migratedIsland")
		S.migratedFloor = true
	return true

const WORLD_VER := 5

## the Speed Boat is free; these make it bigger, faster, and give it tanks to haul water in
var BOAT_UP := [
	{"k": "boatHull", "n": "Bigger Hull", "d": "A longer, wider hull: more deck to walk on, steadier in big swells, and room for more tanks.", "max": 3, "cost": func(n): return 250 * pow(14, n), "eff": func(n): return "%d%% size" % roundi(BOAT_SCALE[n] * 100)},
	{"k": "boatEng", "n": "Bigger Outboard", "d": "More horsepower: a higher top speed and harder acceleration.", "max": 5, "cost": func(n): return 120 * pow(9, n), "eff": func(n): return "top speed %d m/s" % roundi(30 * (1 + .22 * n))},
	{"k": "boatTank", "n": "Water Tanks", "d": "Drums on deck you can fill straight from the sea (F while you're driving turns the intake on), then unload at the depot: sail within 60 m of it and they empty themselves.", "max": 5, "cost": func(n): return 150 * pow(10, n), "eff": func(n): return ("holds %s× your own tank" % str(BOAT_TANK_X[n])) if n > 0 else "no tanks"},
]
const BOAT_SCALE := [1.0, 1.2, 1.42, 1.7]
const BOAT_TANK_X := [0, 4, 10, 25, 60, 150]
func boat_cap() -> float: return cap() * BOAT_TANK_X[clampi(int(S.get("boatTank", 0)), 0, 5)]
func migrate_island() -> void:
	var R: float = S.R
	S.R = 0.0
	reset_lakes()
	for _i in 2000:
		if S.R >= R * .999999 or sea == null: break
		take_liters(sea, R - S.R)
		refresh_sea()
	S.R = R
	S.pumps = []
	S.boatPos = []
	S.regions = {}
	S.x = 6.0
	S.z = EZ(30)
	S.drops = []
	S.ver = WORLD_VER
	S.migratedIsland = true

func delete_save() -> void:
	if FileAccess.file_exists(save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func auto_rate() -> float:
	var r := 0.0
	for k in AUTO.size(): r += auto_out(k)
	return r

func coin_mult() -> float: return relic("cash") * (1.0 + .25 * S.ref) * (1 + .1 * parts_of("arm", S.arm).filt) * bx("cash")

## each pump arm and each tank keeps its own parts
func parts_of(line: String, i: int) -> Dictionary:
	var arr: Array = S.armUp if line == "arm" else S.tankUp
	while arr.size() <= i: arr.append({})
	var d: Dictionary = arr[i] if arr[i] is Dictionary else {}
	var base := {"imp": 0, "wide": 0, "filt": 0} if line == "arm" else {"liner": 0, "comp": 0, "valve": 0}
	for k in base:
		base[k] = int(d.get(k, 0))
	arr[i] = base
	return base

## each part level multiplies by a step sized so the next pump (or tank) beats this one at about 80%
## of its upgrades: the next pump's rate ÷ 1.1 is four impellers' worth
func imp_step(i: int) -> float:
	var ratio: float = float(ARMS[i + 1].r) / float(ARMS[i].r) if i + 1 < ARMS.size() else pow(1.5, 4) * 1.1
	return pow(maxf(ratio, 1.2) / 1.1, .25)
## tanks: liner + compressor are 8 levels; six of them reach the next tank
func tank_step(i: int) -> float:
	var ratio: float = float(TANKS[i + 1].cap) / float(TANKS[i].cap) if i + 1 < TANKS.size() else pow(1.25, 6) * 1.1
	return pow(maxf(ratio, 1.2) / 1.1, 1.0 / 6)
func cap_of(i: int) -> float:
	var p := parts_of("tank", i)
	return TANKS[i].cap * pow(tank_step(i), int(p.liner) + int(p.comp))

func rate_of(i: int) -> float:
	var p := parts_of("arm", i)
	return ARMS[i].r * pow(imp_step(i), p.imp)

func cap() -> float: return relic("tank") * cap_of(S.tank) * (1 + .12 * parts_of("arm", S.arm).wide) * bx("tank")
func crit_chance() -> float: return .02 * clampi(int(S.get("gulp", 0)), 0, 5) # per second of pumping, any pump (10% at most)
var duck_helping := false # Quackers is paddling beside you (set by Fun)
func fill_rate() -> float: return relic("pump") * rate_of(S.arm) * bx("pump") * (1 + .1 * S.duckPaddle if duck_helping else 1.0)
func pour_time() -> float: return .6 * (1 - .3 * parts_of("tank", S.tank).valve)
func reach_fwd() -> float: return 1.4 + 1.1 * S.reach
func reach_down() -> float: return 1.8 + 1.6 * S.reach
func pour_range() -> float: return 3.0 * S.spout

func part_base(line: String, i: int) -> float:
	var L: Array = ARMS if line == "arm" else TANKS
	var c: float = L[i + 1].c if i + 1 < L.size() else L[i].c * 20
	return c if c > 0 else 2.0

## the cupped hand's parts are cheap, so they're worth buying before the bulb
func part_cost(line: String, i: int, k: String, n: int) -> float:
	var defs: Array = ARM_PARTS if line == "arm" else TANK_PARTS
	var fr := 0.0
	for d in defs:
		if d[0] == k:
			if n >= d[4].size(): return INF # already maxed: nothing left to buy
			fr = d[4][n]
	var cheap := line == "arm" and i == 0
	if cheap: return maxf(1.0, roundf(part_base(line, i) * fr * prof("imp_cheap")))
	return maxf(1.0, part_base(line, i) * fr)

func base_speed() -> float: return relic("move") * 7.0 * pow(1.2, S.servo) * (2.0 if boost("speed") else 1.0)
func jump_v() -> float: return sqrt(relic("jump")) * 9.5 * sqrt(1 + .15 * S.spring) * (1.45 if boost("jump") else 1.0) # jump height grows 15% per level
func swim_mult() -> float: return .62 * (1 + .3 * S.prop) * (1 + .15 * S.fins) * relic("swim")
func climb_speed() -> float: return 2.4 * (1 + .5 * S.claws) * relic("climb")
func j_fuel_max() -> float: return 2.5 * (1 + .5 * S.jFuel) * relic("fuel")
func j_thrust() -> float: return 18.0 + 10 * S.jThrust
func j_up_max() -> float: return 9.0 + 7 * S.jThrust
func j_h_mult() -> float: return 1.25 + .45 * S.jVec
func j_recharge() -> float: return j_fuel_max() * (.35 + .25 * S.jRech)
func pump_rate() -> float: return maxf(3.0, .25 * auto_rate())
## a field pump empties its lake in a quarter of an hour or so, whatever stage of the game it is
const FIELD_SECS := 750.0
func field_pump_liters(lk: Lake, dt: float) -> float:
	var m3 := maxf(lk.vol / FIELD_SECS, A * 1.5) * dt
	return m3 * ledger_density(depth_of(lk.L), depth_of(lk.L) + 1.0)

func stage_idx() -> int:
	for i in STAGES.size():
		if S.D < STAGES[i][0]: return i
	return STAGES.size() - 1

## where liters came from matters for pay: water you carry gets your pump's Mineral Filter and any
## cash boost; machine water only gets the depot-wide bonuses (relics, the refinery)
## water (or, in Clean the Earth, trash) handed in at the depot: returns what it paid
func credit(c: float, src := "hand") -> float:
	if c <= 0: return 0.0
	if clean: return clean.recycle(c, float(S.carry))
	S.D = minf(TOTAL, S.D + c)
	_book("liters", "machine" if src == "machine" else "hand", c)
	var pay := c * (machine_mult() if src == "machine" else coin_mult())
	earn(pay, "machines" if src == "machine" else "water")
	return pay
## a load in the tank, as text: liters of water, or kilograms of trash
func load_txt(c: float) -> String: return Clean.kg_txt(c) if clean else vol(c)

# ---------------------------------------------------------------- the money gateway
## Every change to your Robo-Dollars and gems goes through here, so every payout has a source (for
## the books and the balance tools) and one-off rewards have a stable id: claiming the same id twice
## pays nothing the second time (a chest, a region, a task, a parcel can never pay out twice, even
## if two robots reach it in the same moment one day).
func earn(amount: float, source: String, id := "") -> bool:
	if amount <= 0 or is_nan(amount): return false
	if id != "" and not claim(id): return false
	S.coins += amount
	_book("earned", source, amount)
	return true

func spend(cost: float, category: String) -> bool:
	if cost < 0 or S.coins < cost: return false
	S.coins -= cost
	_book("spent", category, cost)
	return true

## taken (a seagull): it may come back later as a normal earning
func lose(amount: float, why: String) -> float:
	var a := clampf(amount, 0, S.coins)
	S.coins -= a
	_book("lost", why, a)
	return a

func earn_gems(n: int, source: String, id := "") -> bool:
	if n <= 0: return false
	if id != "" and not claim(id): return false
	S.gems = int(S.get("gems", 0)) + n
	_book("gems", source, n)
	return true

func spend_gems(n: int, category: String) -> bool:
	if n < 0 or int(S.gems) < n: return false
	S.gems = int(S.gems) - n
	_book("gemsSpent", category, n)
	return true

## one-off reward ids already paid (true the first time, false ever after)
func claim(id: String) -> bool:
	var c: Dictionary = S.get("claimed", {})
	if c.has(id): return false
	c[id] = true
	S.claimed = c
	return true

func _book(ledger: String, key: String, v: float) -> void:
	var b: Dictionary = S.get("books", {})
	var d: Dictionary = b.get(ledger, {})
	d[key] = float(d.get(key, 0.0)) + v
	b[ledger] = d
	S.books = b
## is there a lake cut off from the ocean worth a field pump? (field pumps stay hidden until then)
func has_trapped_lake() -> bool:
	for lk in lakes:
		if not lk.ocean and lk.vol > A * 20: return true
	return false

func machine_mult() -> float: return relic("cash") * (1.0 + .25 * S.ref)

func income() -> float: return maxf(auto_rate(), .2) * machine_mult()

## what a find (a chest, a bottle, a drop) is worth: a fixed reference for how far along the depot
## is, not your own income, so buying machines never makes treasure worth more or less
const REF_INCOME := [.05, .06, .1, .2, 3.0, 250.0, 1e4, 3e6, 1.5e10, 3e11, 2.5e13, 8e15, 3e16, 1e17, 1.5e17]
func ref_income() -> float:
	var i := stage_idx()
	var lo: float = STAGES[i - 1][0] if i > 0 else 0.0
	var hi: float = STAGES[i][0]
	var f := clampf(log(maxf(S.D, 1.0) / maxf(lo, 1.0)) / maxf(log(hi / maxf(lo, 1.0)), 1e-6), 0, 1) if i > 0 else 0.0
	var a: float = REF_INCOME[i]
	var b: float = REF_INCOME[mini(i + 1, REF_INCOME.size() - 1)]
	return a * pow(b / a, f)

## the tank got smaller (a different tank, a boost ran out): what no longer fits goes to the depot
func spill_excess() -> void:
	if S.carry > cap():
		var extra: float = S.carry - cap()
		S.carry = cap()
		overflow(extra)

## water that didn't fit in the tank: it arcs from your tank straight into the depot
## (the water was already taken from the sea; this counts it as drained and pays for it, at `pay`×)
func overflow(liters: float, pay := 1.0) -> void:
	if liters <= 0: return
	credit(liters)
	earn(liters * coin_mult() * (pay - 1), "overflow bonus")
	popup("%s! +%s to the depot · +%s%s" % ["Lucky gulp" if pay > 1 else "Overflow", vol(liters), RD, money(liters * coin_mult() * pay)])
	if depot: depot.money_pop(liters * coin_mult() * pay)
	if fx: fx.siphon(liters)

## ---------------------------------------------------------------- exploring
## Gems (the spinning diamonds, pearls from clams) buy explorer gear in the Workshop's Explorer tab.
var EXPLORE_UP := [
	{"k": "fins", "n": "Fin Kit", "d": "Bolt-on flippers: swim faster.", "max": 5, "cost": [3, 6, 10, 16, 25], "eff": func(n): return "+%d%% swim speed" % (15 * n)},
	{"k": "aqjet", "n": "Aqua Jet", "d": "Press R under water to jet forward in the direction you're looking.", "max": 3, "cost": [5, 12, 25], "eff": func(n): return "unlocked · %.1f s recharge" % [3.0, 3.0, 2.0, 1.2][n] if n > 0 else "locked"},
	{"k": "lamp", "n": "Brighter Lamps", "d": "Stronger headlamps: see further in the deep and the dark.", "max": 4, "cost": [4, 8, 14, 22], "eff": func(n): return "+%d%% lamp range" % (40 * n)},
	{"k": "sonar", "n": "Treasure Sonar", "d": "A tool: press T to send out a ping. Treasure in range lights up for a while and goes on your map, and a marker points to the nearest chest. Upgrade it to reach further, recharge faster and find more kinds of treasure.", "max": 5, "cost": [6, 15, 25, 40, 60], "eff": func(n): return ["not owned", "chests · 80 m · 8 s", "+ relics · 150 m · 7 s", "+ pearls · 220 m · 6 s", "320 m · 4 s", "500 m · 3 s"][n]},
]
## Relics: rare collectibles lying in the deep. Each one is a small, permanent boost.
const RELICS := [
	{"n": "Golden Ladle", "d": "+10% Robo-Dollars per liter", "k": "cash", "v": .10},
	{"n": "Captain's Boots", "d": "+6% walking speed", "k": "move", "v": .06},
	{"n": "Spring of Atlantis", "d": "+10% jump height", "k": "jump", "v": .10},
	{"n": "Mermaid's Fin", "d": "+12% swim speed", "k": "swim", "v": .12},
	{"n": "Kraken Sucker", "d": "+8% pump speed", "k": "pump", "v": .08},
	{"n": "Bottomless Flask", "d": "+8% tank size", "k": "tank", "v": .08},
	{"n": "Pirate's Doubloon", "d": "+8% Robo-Dollars per liter", "k": "cash", "v": .08},
	{"n": "Seahorse Saddle", "d": "+10% swim speed", "k": "swim", "v": .10},
	{"n": "Coral Crown", "d": "+10% tank size", "k": "tank", "v": .10},
	{"n": "Anchor Spring", "d": "+8% jump height", "k": "jump", "v": .08},
	{"n": "Tidewalker Sandals", "d": "+6% walking speed", "k": "move", "v": .06},
	{"n": "Trident Tip", "d": "+10% pump speed", "k": "pump", "v": .10},
	{"n": "Sunken Sextant", "d": "+12% Robo-Dollars per liter", "k": "cash", "v": .12},
	{"n": "Abyssal Pearl", "d": "+15% swim speed", "k": "swim", "v": .15},
	{"n": "Leviathan Scale", "d": "+12% tank size", "k": "tank", "v": .12},
	{"n": "Old Diving Bell", "d": "+12% pump speed", "k": "pump", "v": .12},
	{"n": "Siren's Shell", "d": "+15% Robo-Dollars per liter", "k": "cash", "v": .15},
	{"n": "Comet Shard", "d": "+10% walking speed and jump", "k": "move", "v": .10},
]
var _relic_cache := {}
var _relic_n := -1
func relic(k: String) -> float:
	var got: Array = S.get("relics", [])
	if got.size() != _relic_n:
		_relic_n = got.size()
		_relic_cache = {}
		for i in got:
			var r: Dictionary = RELICS[int(i)]
			_relic_cache[r.k] = _relic_cache.get(r.k, 0.0) + r.v
			if r.n == "Comet Shard": _relic_cache.jump = _relic_cache.get("jump", 0.0) + r.v
	return 1.0 + _relic_cache.get(k, 0.0) + Achievements.bonus(k) # (relics and achievements both)

func has_pet() -> bool: return S.petCrab > 0 or S.petSlug > 0

func say(t: String, secs := 6.0) -> void: toast.emit(t, secs)
func popup(t: String) -> void: pop.emit(t)

func hex(c: String) -> Color: return Color.html(c)

# =====================================================================
# collision: circles and boxes for things you shouldn't walk through
# {x,z,r} or {x,z,hx,hz}, with y0 (bottom) and top. You can stand on top of anything you get above.
# =====================================================================
const CG := 16.0
var col_static := {}
var col_dyn := {}
var col_stage: Array = []

func col_key(i: int, j: int) -> int: return (i + 2048) * 4096 + (j + 2048)

func add_col(c: Dictionary, map: Dictionary) -> void:
	var r: float = c.r if c.has("r") else Vector2(c.hx, c.hz).length()
	for i in range(floori((c.x - r) / CG), floori((c.x + r) / CG) + 1):
		for j in range(floori((c.z - r) / CG), floori((c.z + r) / CG) + 1):
			var k := col_key(i, j)
			if not map.has(k): map[k] = []
			map[k].append(c)

func cols_at(x: float, z: float) -> Array:
	var k := col_key(floori(x / CG), floori(z / CG))
	var out: Array = []
	if col_static.has(k): out.append_array(col_static[k])
	if col_dyn.has(k): out.append_array(col_dyn[k])
	if col_deck.has(k): out.append_array(col_deck[k])
	if col_mob.has(k): out.append_array(col_mob[k])
	out.append_array(col_stage)
	return out

## how far (x,z) is from the collider's edge (negative = inside)
func col_dist(c: Dictionary, x: float, z: float) -> float:
	if c.has("r"): return Vector2(x - c.x, z - c.z).length() - c.r
	var dx: float = absf(x - c.x) - c.hx
	var dz: float = absf(z - c.z) - c.hz
	if dx > 0 or dz > 0: return Vector2(maxf(dx, 0), maxf(dz, 0)).length()
	return maxf(dx, dz)

## the highest thing you're standing over: terrain, or the top of a rock/counter/etc. you're above
func floor_at(x: float, z: float, y: float) -> float:
	var g := ground_at(x, z)
	for c in cols_at(x, z):
		if c.top > g and c.top <= y + .4 and col_dist(c, x, z) < 0: g = c.top
	return g

# =====================================================================
# water queries (what the player and the creatures see)
# =====================================================================
## the water surface as it's drawn: the highest wet corner of the grid cell you're in. Returns [level, vertex] or [].
func water_at(x: float, z: float) -> Array:
	var fx := _gf(x)
	var fz := _gf(z)
	var k := int(fz) * GN + int(fx)
	var L := -1e9
	var kk := -1
	for c in [k, k + 1, k + GN, k + GN + 1]:
		if lake_owner[c] >= 0:
			var lv := levels[lake_owner[c]]
			if lv > h[c] + EPS and lv > L:
				L = lv
				kk = c
	if kk < 0 or L <= ground_at(x, z) + .03: return []
	return [L, kk]

func lake_cells(lk) -> PackedInt32Array:
	return dfs.slice(t_lo[lk.node], t_hi[lk.node])

# ---- waves (the same formulas as shaders/waves.gdshaderinc, so the robot floats on what you see)
var wave_patch := Vector3(0, 0, -1)
var splashes: Array = [] # [x, z, start time, strength]

func add_splash(x: float, z: float, strength: float) -> void:
	splashes.append([x, z, time, strength])
	while splashes.size() > 8: splashes.pop_front()

func splash_uniform() -> PackedVector4Array:
	var a := PackedVector4Array()
	a.resize(8)
	var i := 0
	for s in splashes:
		if time - s[2] < 5.0:
			a[i] = Vector4(s[0], s[1], s[2], s[3])
			i += 1
	return a

func _crest(f: float) -> float: return smooth((f - .88) / .12) if f > .88 else pow(1 - f / .88, 2.2)

func _open_h(x: float, z: float, t: float) -> float:
	var s := sin(x * .05 + z * .11 - t * .9) * .3 + sin(-x * .13 + z * .08 - t * 1.25) * .18 + sin(x * .21 + z * .17 - t * 1.7) * .1 + sin(-x * .31 - z * .26 - t * 2.3) * .05
	s += vn(x * .09 + t * .2, z * .09 - t * .15) * .18
	return s * 1.5 * (.65 + .35 * vn(x * .012 + t * .02, z * .012))

func _shore_h(x: float, z: float, t: float, depth: float) -> float:
	var n := vn(x * .03, z * .03) * 3.0 + vn(x * .11, z * .11) * .6
	var st := .55 + .45 * vn(x * .015 + t * .025, z * .015 - t * .02)
	var f := fposmod((sqrt(maxf(depth, 0)) * 2.4 + t * 1.15 + n) / 6.2832, 1.0)
	var A := .42 * st * smooth((5.0 - depth) / 3.4) * smooth((depth + .05) / .75)
	var h := A * (_crest(f) - .35)
	var f0 := fposmod((t * 1.15 + n - .35) / 6.2832, 1.0)
	var run := smooth(f0 / .12) if f0 < .12 else pow(1 - (f0 - .12) / .88, 1.6)
	h += .45 * st * run * smooth((1.2 - depth) / 1.1)
	return h

func _splash_h(x: float, z: float, t: float) -> float:
	var h := 0.0
	for s in splashes:
		var age: float = t - s[2]
		if age < 0 or age > 5: continue
		var r := Vector2(x - s[0], z - s[1]).length()
		var rc := age * 3.2
		var w := 1.0 + age * .7
		h += s[3] * .28 * exp(-age * .9) * exp(-pow((r - rc) / w, 2)) * cos((r - rc) * 2.8)
		h -= s[3] * .35 * exp(-r * r / 1.5) * exp(-age * 4)
	return h

## height of the water surface above the lake's level at (x, z)
func wave_at(x: float, z: float, level: float, is_sea: bool) -> float:
	var t := time
	var depth := level - base_at(x, z)
	var h := (sin(x * .06 + t * .9) * .5 + sin(z * .05 - t * .7) * .35 + sin((x + z) * .11 + t * 1.3) * .15) * .28 * clampf((depth - 1) / 10, 0, 1)
	var big := sin(x * .045 + z * .028 - t * .55) + sin(-x * .03 + z * .05 - t * .43) * .7 + sin(x * .064 - z * .02 - t * .7) * .45
	big *= .7 + .3 * vn(x * .004 + t * .01, z * .004)
	h = (h + big * smooth((depth - 3) / 42) * 1.25) * (1.0 if is_sea else .15)
	var fade := 0.0
	if wave_patch.z > 0:
		var e := maxf(absf(x - wave_patch.x), absf(z - wave_patch.y))
		fade = smooth((wave_patch.z - e) / 48.0)
	if fade > 0:
		var o := _open_h(x, z, t) * smooth((depth - 1.5) / 8.5) * (1 + 1.2 * smooth((depth - 10) / 70)) * (1.0 if is_sea else .25)
		var sh := _shore_h(x, z, t, depth) * (1.0 if is_sea else .15)
		h += (o + sh + _splash_h(x, z, t)) * fade
	return h

## the moving surface: [height, vertex] where there's water, or []
func surface_at(x: float, z: float) -> Array:
	var w := water_at(x, z)
	if w.is_empty(): return w
	var lk = slot_lake[lake_owner[w[1]]]
	return [w[0] + wave_at(x, z, w[0], lk == sea), w[1]]

## kept for the ripples: the long swell only
func swell_at(x: float, z: float, depth: float, t: float) -> float:
	var a := .28 * clampf((depth - 1) / 10, 0, 1)
	if a == 0: return 0.0
	return (sin(x * .06 + t * .9) * .5 + sin(z * .05 - t * .7) * .35 + sin((x + z) * .11 + t * 1.3) * .15) * a

const CSTOPS := [[-300, [.5, .68, .36]], [-35, [.62, .72, .4]], [-8, [.93, .85, .63]], [0, [.95, .87, .66]], [200, [.88, .74, .5]], [1000, [.78, .6, .42]], [2500, [.64, .48, .38]], [4000, [.5, .4, .38]], [5000, [.42, .36, .42]], [6500, [.32, .28, .42]], [11000, [.16, .13, .28]]]
func depth_color(d: float) -> Array:
	for k in range(1, CSTOPS.size()):
		if d <= CSTOPS[k][0]:
			var d0: float = CSTOPS[k - 1][0]
			var d1: float = CSTOPS[k][0]
			var c0: Array = CSTOPS[k - 1][1]
			var c1: Array = CSTOPS[k][1]
			var t := clampf((d - d0) / (d1 - d0), 0, 1)
			return [lerpf(c0[0], c1[0], t), lerpf(c0[1], c1[1], t), lerpf(c0[2], c1[2], t)]
	return CSTOPS[CSTOPS.size() - 1][1]

var keys := {} # named models from the scene export (flames, radio, the robot's parts, ...)
var models = null

# =====================================================================
# runtime shared by the systems
# =====================================================================
var time := 0.0
var menu_open := false
var state := "intro"
var fx = null      # Fx
var sfx = null     # Audio
var depot = null   # Depot
var world = null   # World
var robot = null   # Robot
var player = null  # Player
var life = null    # Life
var cam_shake := 0.0
var fov_kick := 0.0 # a short widening of the view (dives, fast slides)
var ride_fov := 0.0 # extra view width while riding something fast (zip lines, chutes, the boat)
var cam_extra := 0.0 # the camera pulls back this much further while riding
var rides = null   # Rides: zip lines and cliff slides
var boat = null    # Boat
var giants = null  # Giants (whales, dolphins, the leviathan)
var beach: Node3D
var finale: Node3D
var world_life: Node3D # crabs, gulls, ambience, wind, fireworks, weather moods
var wind_dir := Vector3(.9, 0, .43).normalized()
var rainbow := 0.0
var mist := 0.0
var col_deck := {} # the boardwalk's rails, posts, planters and benches (rebuilt as it upgrades)
## creatures near you, rebuilt every frame (life.gd and giants.gd queue them with add_mob; giants.gd files
## them with mobs_done): circles with y0/top like the rest, and "mob" (the creature, for riding) on some
var col_mob := {}
var mob_queue: Array = []
func add_mob(c: Dictionary) -> void: mob_queue.append(c)
func mobs_done() -> void:
	col_mob = {}
	for c in mob_queue: add_col(c, col_mob)
	mob_queue = []
var boardwalk: MultiMeshInstance3D # the planks from the shack to the depot
var sea_extras: Node3D
var caves: Node3D     # (caves.gd)
var atlantis: Node3D  # (atlantis.gd)
var night := 0.0 # 0 by day, 1 at night (set by World)
var dusk := 0.0

func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)
var ui_fonts = null
var fun = null
var drops = null
var relay = null  # Relay
var events = null
var main = null

## four significant digits, like JavaScript's toPrecision(4)
func sig4(x: float) -> String:
	if x <= 0: return "0"
	var d := clampi(3 - floori(log(x) / log(10.0)), 0, 10)
	return ("%." + str(d) + "f") % x
