class_name Achievements
## Achievements: milestones across the whole game, each with a small permanent bonus to one of the
## robot's stats (they stack with relics through G.relic). Checked a few times a second (ui.gd, beside
## the work orders); unlocked ones are kept in S.ach. The Records tab lists them all.
##
## c = what to check: [kind, amount]; b = [stat, bonus]. Stats: pump (pump speed), tank (tank size),
## cash (Robo-Dollars earned), move (walking), swim, jump, climb, fuel (jetpack fuel).

const STAT_NAMES := {"pump": "pump speed", "tank": "tank size", "cash": "Robo-Dollars", "move": "walking speed",
	"swim": "swim speed", "jump": "jump height", "climb": "climbing speed", "fuel": "jetpack fuel"}

const LIST := [
	# draining
	{"id": "first_drop", "n": "First Drop", "d": "Pour your first bottle into the depot", "c": ["depot", .5], "b": ["pump", .02]},
	{"id": "bath_time", "n": "Bath Time", "d": "Fill the depot to a Bathtub", "c": ["depot", 150.0], "b": ["tank", .02]},
	{"id": "cubic_metre", "n": "A Cubic Metre", "d": "Drain 1,000 litres", "c": ["drained", 1e3], "b": ["pump", .02]},
	{"id": "olympic", "n": "Olympic Effort", "d": "Drain an Olympic pool (2.5 million litres)", "c": ["drained", 2.5e6], "b": ["tank", .03]},
	{"id": "billion", "n": "A Billion Litres", "d": "Drain a billion litres", "c": ["drained", 1e9], "b": ["cash", .03]},
	{"id": "cubic_km", "n": "Cubic Kilometre", "d": "Drain a cubic kilometre", "c": ["drained", 1e12], "b": ["pump", .04]},
	{"id": "inland_sea", "n": "Inland Sea", "d": "Drain a thousand cubic kilometres", "c": ["drained", 1e15], "b": ["tank", .04]},
	{"id": "quintillion", "n": "Quintillion", "d": "Drain a quintillion litres", "c": ["drained", 1e18], "b": ["cash", .05]},
	{"id": "half_ocean", "n": "Half an Ocean", "d": "Drain half the world's ocean", "c": ["drained", 6.7e20], "b": ["move", .05]},
	# money
	{"id": "pocket_money", "n": "Pocket Money", "d": "Earn 100 Robo-Dollars", "c": ["earned", 100.0], "b": ["cash", .02]},
	{"id": "nest_egg", "n": "Nest Egg", "d": "Earn 10,000 Robo-Dollars", "c": ["earned", 1e4], "b": ["cash", .03]},
	{"id": "millionaire", "n": "Robo-Millionaire", "d": "Earn a million Robo-Dollars", "c": ["earned", 1e6], "b": ["cash", .04]},
	{"id": "tycoon", "n": "Tycoon", "d": "Earn a billion Robo-Dollars", "c": ["earned", 1e9], "b": ["cash", .05]},
	# depth
	{"id": "toes_wet", "n": "Toes Wet", "d": "Go 10 m below sea level", "c": ["depth", 10.0], "b": ["swim", .02]},
	{"id": "diver", "n": "Diver", "d": "Go 100 m down", "c": ["depth", 100.0], "b": ["swim", .03]},
	{"id": "twilight", "n": "Twilight Zone", "d": "Go 1,000 m down, where the light runs out", "c": ["depth", 1000.0], "b": ["swim", .03]},
	{"id": "abyssal", "n": "Abyssal", "d": "Go 4,000 m down", "c": ["depth", 4000.0], "b": ["swim", .04]},
	{"id": "hadal", "n": "Hadal", "d": "Go 6,000 m down", "c": ["depth", 6000.0], "b": ["move", .04]},
	{"id": "challenger", "n": "Challenger Deep", "d": "Reach the very bottom of the trench", "c": ["depth", 10900.0], "b": ["swim", .05]},
	# treasure
	{"id": "x_marks", "n": "X Marks the Spot", "d": "Open a treasure chest", "c": ["chests", 1.0], "b": ["tank", .02]},
	{"id": "treasure_hunter", "n": "Treasure Hunter", "d": "Open 10 treasure chests", "c": ["chests", 10.0], "b": ["cash", .03]},
	{"id": "pirate_king", "n": "Pirate King", "d": "Open 25 treasure chests", "c": ["chests", 25.0], "b": ["tank", .04]},
	{"id": "relic_hunter", "n": "Relic Hunter", "d": "Recover a relic", "c": ["relics", 1.0], "b": ["jump", .03]},
	{"id": "curator", "n": "Curator", "d": "Recover every relic", "c": ["relics", -1.0], "b": ["jump", .05]},
	{"id": "pearls", "n": "String of Pearls", "d": "Find 5 pearls", "c": ["pearls", 5.0], "b": ["swim", .03]},
	{"id": "finders_keepers", "n": "Finders Keepers", "d": "Find a trinket on the sea floor", "c": ["trinkets", 1.0], "b": ["cash", .02]},
	{"id": "beachcomber", "n": "Beachcomber", "d": "Find 25 trinkets", "c": ["trinkets", 25.0], "b": ["cash", .03]},
	{"id": "magpie", "n": "Magpie", "d": "Find 100 trinkets", "c": ["trinkets", 100.0], "b": ["move", .03]},
	{"id": "curious", "n": "Curious", "d": "Find 10 secrets", "c": ["secrets", 10.0], "b": ["climb", .05]},
	{"id": "explorer", "n": "Explorer", "d": "Find 50 secrets", "c": ["secrets", 50.0], "b": ["move", .03]},
	# sights and friends
	{"id": "unsinkable", "n": "The Unsinkable", "d": "Find the wreck of the Titanic", "c": ["sight", "titanic"], "b": ["tank", .05]},
	{"id": "dragons", "n": "Here Be Dragons", "d": "Meet the leviathan", "c": ["sight", "leviathan"], "b": ["swim", .05]},
	{"id": "dragon_rider", "n": "Dragon Rider", "d": "Stand on the leviathan's back", "c": ["sight", "lev_ride"], "b": ["jump", .05]},
	{"id": "whale_rider", "n": "Whale Rider", "d": "Stand on a whale's back", "c": ["sight", "whale_ride"], "b": ["jump", .04]},
	{"id": "fin_friend", "n": "Fin Friend", "d": "Hitch a ride on a dolphin", "c": ["sight", "dolphin_ride"], "b": ["swim", .04]},
	{"id": "poked", "n": "A Curious Poke", "d": "Let an octopus touch you", "c": ["sight", "octo_poke"], "b": ["climb", .04]},
	{"id": "mermaid_friend", "n": "Mermaid's Friend", "d": "Meet a mermaid", "c": ["sight", "mermaid"], "b": ["swim", .03]},
	{"id": "lost_city", "n": "The Lost City", "d": "Find Atlantis", "c": ["atlantis", 1.0], "b": ["swim", .05]},
	{"id": "spelunker", "n": "Spelunker", "d": "Find a sea cave", "c": ["caves", 1.0], "b": ["climb", .03]},
	{"id": "caver", "n": "Deep Caver", "d": "Explore all six sea caves", "c": ["caves", -1.0], "b": ["tank", .04]},
	{"id": "gold_rush", "n": "Gold Rush", "d": "Catch a golden fish", "c": ["sight", "goldfish"], "b": ["cash", .03]},
	# getting about
	{"id": "zip_it", "n": "Zip It", "d": "Ride the zip lines 5 times", "c": ["zip", 5.0], "b": ["move", .03]},
	{"id": "wheee", "n": "Wheee", "d": "Take the cliff slides 5 times", "c": ["slide", 5.0], "b": ["move", .03]},
	{"id": "sea_legs", "n": "Sea Legs", "d": "Take the Speed Boat for a spin", "c": ["boat", 1.0], "b": ["move", .02]},
	{"id": "liftoff", "n": "Liftoff", "d": "Get a jetpack", "c": ["jet", 1.0], "b": ["fuel", .1]},
	# lakes and the campaign
	{"id": "surveyor", "n": "Surveyor", "d": "Survey 5 lake regions", "c": ["surveyed", 5.0], "b": ["move", .02]},
	{"id": "plug_pulled", "n": "Plug Pulled", "d": "Clear a lake region", "c": ["cleared", 1.0], "b": ["pump", .03]},
	{"id": "dry_spell", "n": "Dry Spell", "d": "Clear 10 lake regions", "c": ["cleared", 10.0], "b": ["pump", .05]},
	{"id": "shack_running", "n": "Open for Business", "d": "Finish the first chapter", "c": ["chapter", 1.0], "b": ["pump", .03]},
	{"id": "halfway", "n": "Halfway Down", "d": "Finish three chapters", "c": ["chapter", 3.0], "b": ["tank", .03]},
	{"id": "dry_earth", "n": "The Earth Is Dry", "d": "Finish the game", "c": ["won", 1.0], "b": ["cash", .1]},
	{"id": "dedicated", "n": "Dedicated", "d": "Play for an hour", "c": ["played", 3600.0], "b": ["cash", .02]},
	{"id": "lifer", "n": "Lifer", "d": "Play for ten hours", "c": ["played", 36000.0], "b": ["cash", .03]},
	# Clean the Earth only
	{"id": "c_first", "mode": "clean", "n": "Every Little Bit", "d": "Pick up your first piece of trash", "c": ["cleanPcs", 1.0], "b": ["move", .02]},
	{"id": "c_100", "mode": "clean", "n": "Bag Full", "d": "Pick up 100 pieces", "c": ["cleanPcs", 100.0], "b": ["tank", .03]},
	{"id": "c_1000", "mode": "clean", "n": "Beachcomber", "d": "Pick up 1,000 pieces", "c": ["cleanPcs", 1000.0], "b": ["cash", .04]},
	{"id": "c_10000", "mode": "clean", "n": "Tide Turner", "d": "Pick up 10,000 pieces", "c": ["cleanPcs", 10000.0], "b": ["cash", .06]},
	{"id": "c_kg100", "mode": "clean", "n": "A Hundredweight", "d": "Recycle 100 kg", "c": ["cleanKg", 100.0], "b": ["tank", .04]},
	{"id": "c_kg10t", "mode": "clean", "n": "Ten Tonnes", "d": "Recycle 10 tonnes", "c": ["cleanKg", 10000.0], "b": ["tank", .06]},
	{"id": "c_zone", "mode": "clean", "n": "Breathing Room", "d": "Restore a zone of the ocean", "c": ["zones", 1.0], "b": ["swim", .03]},
	{"id": "c_zone5", "mode": "clean", "n": "Halfway Home", "d": "Restore five zones", "c": ["zones", 5.0], "b": ["swim", .05]},
	{"id": "c_free1", "mode": "clean", "n": "Snip", "d": "Cut a trapped animal free", "c": ["freed", 1.0], "b": ["climb", .04]},
	{"id": "c_freeall", "mode": "clean", "n": "Nobody Left Behind", "d": "Free every trapped animal", "c": ["freed", -1.0], "b": ["jump", .06]},
	{"id": "c_tap", "mode": "clean", "n": "Hot Tap", "d": "Fit a hot tap to a leaking wreck", "c": ["tapped", 1.0], "b": ["pump", .05]},
	{"id": "c_tapall", "mode": "clean", "n": "Sealed for Good", "d": "Empty every leaking wreck", "c": ["sealed", 3.0], "b": ["fuel", .06]},
	{"id": "c_crew", "mode": "clean", "n": "Hired Help", "d": "Hire your first cleanup machine", "c": ["crew", 1.0], "b": ["cash", .03]},
	{"id": "c_crew7", "mode": "clean", "n": "Full Crew", "d": "Have one of every cleanup machine", "c": ["crewkinds", 7.0], "b": ["cash", .05]},
	{"id": "c_back", "mode": "clean", "n": "Welcome Back", "d": "See the first whale come home", "c": ["back", 1.0], "b": ["swim", .04]},
	{"id": "c_facts", "mode": "clean", "n": "Did You Know", "d": "Find every real fact", "c": ["facts", -1.0], "b": ["jump", .04]},
]

## [have, need] for one achievement
static func progress(a: Dictionary) -> Array:
	var S: Dictionary = G.S
	var c: Array = a.c
	var need: float = float(c[1]) if not c[1] is String else 1.0
	match String(c[0]):
		"depot": return [float(S.D), need]
		"drained": return [float(S.R), need]
		"earned":
			var tot := 0.0
			for v in S.get("books", {}).get("earned", {}).values(): tot += float(v)
			return [tot, need]
		"depth": return [float(S.maxDepth), need]
		"chests": return [float(S.chests.size()), need]
		"relics": return [float(S.relics.size()), float(G.RELICS.size()) if need < 0 else need]
		"pearls": return [float(S.pearls.size()), need]
		"atlantis": return [1.0 if S.get("atlFound", false) else 0.0, 1.0]
		"caves": return [float(S.get("caves", []).size()), float(G.cave_sites.size()) if need < 0 else need]
		"trinkets": return [float(S.get("trinkets", []).size()), need]
		"secrets": return [float(S.found.size()), need]
		"sight": return [1.0 if S.get("sights", []).has(c[1]) else 0.0, 1.0]
		"zip": return [float(S.get("zipRides", 0)), need]
		"slide": return [float(S.get("slideRides", 0)), need]
		"boat": return [1.0 if S.get("boatDriven", false) else 0.0, 1.0]
		"jet": return [float(S.get("jet", 0)), need]
		"surveyed":
			var n := 0
			for r in Regions.all().values():
				if r.sv: n += 1
			return [float(n), need]
		"cleared": return [float(S.get("regionsCleared", 0)), need]
		"chapter": return [float(S.get("chDone", 0)), need]
		"won": return [1.0 if S.get("won", false) else 0.0, 1.0]
		"played": return [float(S.played), need]
		"cleanPcs": return [float(S.get("cleanPcs", 0)), need]
		"cleanKg": return [float(S.get("cleanKg", 0.0)), need]
		"zones":
			var n := 0
			if G.clean:
				for zi in Clean.ZONES.size(): if G.clean.restored(zi): n += 1
			return [float(n), need]
		"freed":
			var tot := float(G.clean.world.rescues.size()) if G.clean and G.clean.world else 18.0
			return [float(S.get("cleanFreed", []).size()), tot if need < 0 else need]
		"tapped": return [float(S.get("cleanTap", []).size()), need]
		"sealed":
			var n := 0
			for w in CleanWorld.WRECKS: if float(S.get("cleanSpill", {}).get(w.id, 0.0)) >= float(w.kg): n += 1
			return [float(n), need]
		"crew":
			var n := 0
			for v in S.get("crew", {}).values(): n += int(v)
			return [float(n), need]
		"crewkinds": return [float(S.get("crew", {}).values().filter(func(v): return int(v) > 0).size()), need]
		"back": return [float(S.get("cleanBack", []).filter(func(b): return String(b).begins_with("whale")).size()), need]
		"facts": return [float(S.get("cleanFacts", []).filter(func(f): return Clean.FACTS.has(f)).size()), float(Clean.FACTS.size())]
	return [0.0, 1.0]

## the ones that belong to the game you're playing (Clean the Earth has no water to drain)
const DRAIN_ONLY := ["depot", "drained", "surveyed", "cleared", "chapter"]
static func available(a: Dictionary) -> bool:
	if a.has("mode"): return String(a.mode) == G.mode
	return not (G.clean and String(a.c[0]) in DRAIN_ONLY)
static func list() -> Array: return LIST.filter(func(a): return available(a))

static func has(id: String) -> bool: return G.S.get("ach", []).has(id)

static var _cache := {}
static var _cache_n := -1
## the total bonus achievements give a stat (0.05 = +5%)
static func bonus(k: String) -> float:
	var got: Array = G.S.get("ach", [])
	if got.size() != _cache_n:
		_cache_n = got.size()
		_cache = {}
		for a in LIST:
			if got.has(a.id): _cache[a.b[0]] = _cache.get(a.b[0], 0.0) + float(a.b[1])
	return _cache.get(k, 0.0)

static var _i := 0
## a few a call: anything newly reached is unlocked, with a fanfare
static func update() -> void:
	var S: Dictionary = G.S
	if S.is_empty() or not S.get("started", false): return
	if not S.has("ach"): S.ach = []
	for q in 6:
		_i = (_i + 1) % LIST.size()
		var a: Dictionary = LIST[_i]
		if S.ach.has(a.id) or not available(a): continue
		var p := progress(a)
		if float(p[0]) >= float(p[1]):
			S.ach.append(a.id)
			G.sfx.play("secret")
			G.main.ui.reward(2, "Achievement: %s" % a.n, "+%d%% %s" % [roundi(float(a.b[1]) * 100), STAT_NAMES[a.b[0]]])
