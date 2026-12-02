class_name Chapters
## The campaign: six chapters, one for each part of the descent. Each chapter has a few
## commissioning tasks; finishing them commissions the next machines (they can't be bought before)
## and anything else the chapter unlocks. The next chapter opens once the ocean has dropped far
## enough. Everything here is data; the Field Notebook, the HUD and the Workshop read it.

const LIST := [
	{"id": "shack", "n": "The Salt Shack", "sea": 0.0, "tiers": [1, 2],
		"blurb": "A hand, a bottle, and a very big ocean. Get the shack running.",
		"reward": "Garden Hose and Fire Engine commissioned",
		"tasks": [{"k": "orders", "t": "Get the shack running (the starter work orders)"}]},
	{"id": "shallows", "n": "The Shallows", "sea": 25.0, "tiers": [3, 4],
		"blurb": "The sea is 25 m down. Reefs and the first wreck are poking out of the water: time to see what's down there.",
		"reward": "Pump Station and Pipeline to the Desert commissioned",
		"tasks": [{"k": "wreck", "t": "Survey the shallow wreck"},
			{"k": "chests", "n": 3, "t": "Open 3 treasure chests"},
			{"k": "boat", "t": "Take the Speed Boat for a spin"}]},
	{"id": "shelf", "n": "Continental Shelf", "sea": 100.0, "tiers": [5, 6],
		"blurb": "The sea is 100 m down and the shelf is dry land. The first lakes are getting cut off from the ocean.",
		"reward": "Tanker Fleet and River Reverser commissioned · field pumps are networked",
		"tasks": [{"k": "zip", "t": "Ride a zip line down the shelf"},
			{"k": "surveyed", "n": 2, "t": "Survey 2 lake regions"},
			{"k": "fieldpump", "t": "Empty a trapped lake with a field pump"}]},
	{"id": "deep", "n": "The Deep", "sea": 3000.0, "tiers": [7, 8, 9],
		"blurb": "The sea is 3 km down. Below the slope the light gives up. The water doesn't.",
		"reward": "Cloud Factory, Orbital Straw and Comet Cannon commissioned",
		"tasks": [{"k": "relic", "n": 1, "t": "Recover a relic"},
			{"k": "cleared", "n": 3, "t": "Clear 3 lake regions"},
			{"k": "slide", "t": "Take a cliff slide"}]},
	{"id": "abyss", "n": "The Abyss", "sea": 5000.0, "tiers": [10, 11],
		"blurb": "The sea is 5 km down: hadal country. Something down here is humming.",
		"reward": "Black Hole Drain and Siphon to Mars commissioned",
		"tasks": [{"k": "depth", "n": 6000, "t": "Stand 6,000 m below sea level"},
			{"k": "surveyed", "n": 8, "t": "Survey 8 lake regions"},
			{"k": "cleared", "n": 6, "t": "Clear 6 lake regions"}]},
	{"id": "last", "n": "Last Drop", "sea": 10000.0, "tiers": [],
		"blurb": "The last of the ocean is pooling in the trench, 10 km down. Finish the job.",
		"reward": "The Earth is dry",
		"tasks": [{"k": "allclear", "t": "Clear every last lake"},
			{"k": "button", "t": "Press the button at the bottom of the trench"}]},
]

## chapters finished so far; the current one is index done() (if it has opened)
static func done() -> int: return int(G.S.get("chDone", 0))
static func cur() -> int: return mini(done(), LIST.size() - 1)
static func opened() -> bool: return done() < LIST.size() and sea_depth() >= float(LIST[done()].sea) - .5
static func sea_depth() -> float: return -G.sea.L if G.sea else G.MAXD_M

## machine tier k can be bought once the chapter that commissions it is finished
static func tier_chapter(k: int) -> int:
	for i in LIST.size():
		if (LIST[i].tiers as Array).has(k): return i
	return -1
static func tier_open(k: int) -> bool:
	var c := tier_chapter(k)
	return c < 0 or done() > c

# ---------------------------------------------------------------- tasks
static func progress(t: Dictionary) -> Array: # [have, need]
	var S: Dictionary = G.S
	var n: float = float(t.get("n", 1))
	match String(t.k):
		"orders": return [mini(Orders.idx(), Orders.LIST.size()), Orders.LIST.size()]
		"wreck": return [1 if S.get("firstWreck", false) else 0, 1]
		"chests": return [S.chests.size(), n]
		"boat": return [1 if S.get("boatDriven", false) else 0, 1]
		"zip": return [mini(int(S.get("zipRides", 0)), 1), 1]
		"slide": return [mini(int(S.get("slideRides", 0)), 1), 1]
		"surveyed":
			var c := 0
			for r in Regions.all().values():
				if r.sv: c += 1
			return [c, n]
		"cleared": return [int(S.get("regionsCleared", 0)), n]
		"fieldpump": return [mini(int(S.get("fpCleared", 0)), 1), 1]
		"relic": return [S.relics.size(), n]
		"depth": return [roundi(float(S.maxDepth)), n]
		"allclear": return [1 if G.lakes.is_empty() else 0, 1]
		"button": return [1 if S.get("won", false) else 0, 1]
	return [1, 1]

static func task_done(t: Dictionary) -> bool:
	var p := progress(t)
	return float(p[0]) >= float(p[1])

static func next_task() -> Dictionary:
	if done() >= LIST.size() or not opened(): return {}
	for t in LIST[done()].tasks:
		if not task_done(t): return t
	return {}

## where a task wants you to go: [position, label] or null
static func target(t: Dictionary, P):
	var S: Dictionary = G.S
	match String(t.get("k", "")):
		"orders": return Orders.marker(P)
		"wreck":
			var w = G.sea_extras.first_wreck if G.sea_extras else null
			if w: return [Vector3(w.x, w.y + 3, w.z), "Shallow wreck"]
		"chests": return G.sea_extras.nearest_chest(P) if G.sea_extras else null
		"boat":
			if S.get("boat", 0) and G.boat: return [G.boat.global_position + Vector3(0, 2, 0), "Speed Boat"]
		"zip":
			if G.rides: return G.rides.nearest_start(P, "zip")
		"slide":
			if G.rides: return G.rides.nearest_start(P, "slide")
		"surveyed":
			var k := Regions.nearest(P, true)
			if k != "": return _region_mark(k)
		"cleared", "allclear", "fieldpump":
			var k := Regions.nearest(P, false)
			if k != "": return _region_mark(k)
		"relic": return G.sea_extras.relic_lead(P) if G.sea_extras else null
		"depth", "button":
			var tv := G.TRENCH
			return [Vector3(G.vX(tv), G.h[tv] + 6, G.vZ(tv)), "Mariana Trench"]
	return null

static func _region_mark(k: String) -> Array:
	var r: Dictionary = Regions.all()[k]
	return [Vector3(float(r.x), -float(r.d) + 8, float(r.z)), String(r.n)]

# ---------------------------------------------------------------- each frame (a few times a second)
static var _t := 0.0
static var _was_open := -1
static func update(dt: float) -> void:
	_t -= dt
	if _t > 0: return
	_t = .5
	var S: Dictionary = G.S
	if done() >= LIST.size(): return
	var c: Dictionary = LIST[done()]
	var open := opened()
	if open and int(S.get("chSeen", -1)) < done():
		S.chSeen = done()
		_title_card(done())
	if not open: return
	var all_done := true
	var paid: Array = S.get("taskPaid", [])
	for i in c.tasks.size():
		var t: Dictionary = c.tasks[i]
		if not task_done(t):
			all_done = false
			continue
		var key := "%d:%d" % [done(), i]
		if t.k != "orders" and not paid.has(key):
			paid.append(key)
			S.taskPaid = paid
			var cash := Notebook.task_reward()
			G.earn(cash, "chapter tasks", "task:" + key)
			G.earn_gems(1, "chapter tasks", "task-gem:" + key)
			var nt := next_task()
			G.main.ui.reward(3, "Task done: %s · +%s%s · +1 gem" % [t.t, G.RD, G.money(cash)], ("Next: " + String(nt.t)) if not nt.is_empty() else "That's every task: the chapter is complete!")
	if all_done: _commission(done())

static func _title_card(i: int) -> void:
	var c: Dictionary = LIST[i]
	G.sfx.fanfare(i > 0)
	if G.main: G.main.ui.chapter_card(i + 1, String(c.n), String(c.blurb))
	if c.id == "shelf" and G.rides: G.rides.announce()

static func _commission(i: int) -> void:
	var S: Dictionary = G.S
	var c: Dictionary = LIST[i]
	S.chDone = i + 1
	Director.quiet(40)
	G.sfx.fanfare(true)
	if G.depot and G.player and (G.player.onG or G.player.swim): # never mid-jump
		var dp: Vector2 = G.depot.dump_point()
		G.main.swoop(Vector3(dp.x, G.depot.depot_y + 6, dp.y), 24.0)
	if c.id == "shelf": S.pumpNet = true
	var nxt := ""
	if i + 1 < LIST.size():
		var n: Dictionary = LIST[i + 1]
		nxt = (" Next: %s, when the sea drops to −%s m." % [n.n, G.fmt_int(n.sea)]) if sea_depth() < float(n.sea) else (" Next: %s." % n.n)
	G.say("Chapter complete: %s! %s.%s" % [c.n, c.reward, nxt], 10)
	if G.depot: G.depot.update_machines()

## saves from before chapters: credit the chapters your machines show you'd already got through
static func migrate(S: Dictionary, had_key: bool) -> void:
	if had_key: return
	var top := -1
	for k in G.AUTO.size():
		if int(S.own[k]) > 0: top = k
	var need := 0
	if top >= 0: need = tier_chapter(top) + 1
	if Orders.idx() >= Orders.LIST.size(): need = maxi(need, 1)
	S.chDone = need
	S.chSeen = need - 1

## for the HUD card when nothing is in progress: what opens the next chapter
static func waiting_text() -> String:
	if done() >= LIST.size(): return ""
	var n: Dictionary = LIST[done()]
	if opened(): return ""
	return "Next chapter: %s · opens when the sea is down to −%s m (now −%s m)" % [n.n, G.fmt_int(n.sea), G.fmt_int(sea_depth())]
