extends Node
## The opening, played three ways (the director's brief, Phase B step 5): a headless robot works
## through the first minutes with the real economy, ledger and starter orders, and a simple travel
## model measured in the game (the depot is 31 m from the water; you sprint at about 9 m/s and
## swim at about 4.3 m/s). Lucky bubbles are switched off: nothing in the opening may depend on them.
##   godot --headless --path . res://tools/opening.tscn -- [manual|explorer|machine] [minutes] [profile=classic]
## Prints a timeline and the brief's exit checks, and writes user://opening_<route>.json.

const DEPOT := Vector2(6, 42.5)
const SHORE_WALK := 28.0          # depot to the water's edge and back is twice this
const RUN := 9.0                  # sprinting
const SWIM := 4.3
const TURN := 2.0                 # turning round, lining up at the depot, the pour itself
const STARTER_CHEST := [Vector2(-34, -12), 2.2]
const WRECK_CHEST := [Vector2(78, -78), 11.0]
const LOOKOUT := Vector2(-110, -32)

var G
var route := "manual"
var t := 0.0
var log: Array = []
var firsts := {}
var gems_spent := {}
var trips := 0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	route = args[0] if args.size() > 0 else "manual"
	var minutes: float = float(args[1]) if args.size() > 1 else 20.0
	var prof_name := "expedition"
	for a in args:
		if a.begins_with("profile="): prof_name = a.substr(8)
	G = get_node("/root/G")
	G.load_world()
	G.apply_profile(prof_name)
	G.S = G.fresh()
	G.S.started = true
	G.reset_lakes()
	var drop_at := 120.0
	var drop_done := false
	var parcel_done := false
	while t < minutes * 60:
		# what this route does next
		_shop()
		if route == "explorer" and trips > 0 and not G.S.chests.has(2000): _fetch_chest(2000, STARTER_CHEST, false)
		elif route == "explorer" and G.S.chests.has(2000) and not G.S.chests.has(2001) and t > 60: _fetch_chest(2001, WRECK_CHEST, true)
		elif route == "explorer" and G.S.jet and not G.S.chests.has(2002): _fetch_chest(2002, [LOOKOUT, 0.0], false, true)
		else: _trip()
		# the scheduled beats: the first supply drop, Postbot's parcel (no bubbles)
		if not drop_done and t >= drop_at:
			drop_done = true
			_spend_time(25.0) # walk to where it lands, open it
			G.S.coins += G.prof("first_drop")
			_note("supply drop", "+%s%s" % [G.RD, G.money(G.prof("first_drop"))])
		if not parcel_done and (Orders.idx() >= 3 or t > 360):
			parcel_done = true
			_spend_time(30.0) # Postbot walks up, you talk, you fetch the parcel
			G.S.coins += 20.0
			_note("Postbot's parcel", "+%s20" % G.RD)
		# the starter orders (the bubble order lets itself go if no bubble ever came)
		while Orders.idx() < Orders.LIST.size() and Orders.is_done(Orders.active()):
			var od := Orders.active()
			G.S.coins += float(od.pay)
			G.S.order = Orders.idx() + 1
			G.S.orderAt = t
			_note("order done", String(od.id))
		if Orders.idx() >= Orders.LIST.size() and not firsts.has("shack running"): _first("shack running")
		if G.stage_idx() >= 3 and not firsts.has("Bathtub filled"): _first("Bathtub filled")
	_report(minutes)
	get_tree().quit()

# ---------------------------------------------------------------- the clock and the economy
func _spend_time(secs: float) -> void:
	t += secs
	G.S.played = t
	var ar: float = G.auto_rate()
	if ar > 0 and G.sea: G.credit(G.take_liters(G.sea, ar * secs), "machine")

func _trip() -> void:
	var fill: float = G.cap() / maxf(G.fill_rate(), 1e-6)
	_spend_time(SHORE_WALK * 2 / RUN + fill + TURN)
	var got: float = G.take_liters(G.sea, G.cap())
	G.credit(got)
	trips += 1
	if not firsts.has("first payout"): _first("first payout", "+%s" % G.vol(got))

func _fetch_chest(id: int, site: Array, big: bool, fly := false) -> void:
	var p: Vector2 = site[0]
	var depth: float = site[1]
	var d := p.distance_to(DEPOT)
	_spend_time(d / RUN * 2 * .6 + d / SWIM * 2 * .4 + depth / 2.0 * 2 + (6.0 if fly else 0.0))
	var v: float = roundf(G.prof("chest_floor") * (1 + depth / 20) * (3.0 if big else 1.0))
	G.S.coins += v
	var gems := 2 if big else (1 if G.S.chests.is_empty() else 0)
	G.S.gems = int(G.S.gems) + gems
	G.S.chests.append(id)
	_note("chest %d" % id, "+%s%s +%d gem%s" % [G.RD, G.money(v), gems, "" if gems == 1 else "s"])
	if not firsts.has("first chest"): _first("first chest")

# ---------------------------------------------------------------- shopping, by route
func _buy(what: String, cost: float, fn: Callable) -> bool:
	if G.S.coins < cost: return false
	G.S.coins -= cost
	fn.call()
	_note("bought", "%s for %s%s" % [what, G.RD, G.money(cost)])
	if not firsts.has("first purchase"): _first("first purchase", what)
	# the starter tools each change a trip by half or more: they count as worthwhile
	if what in ["Impeller", "Canteen", "Squeeze Bulb"] and not firsts.has("first worthwhile purchase"): _first("first worthwhile purchase", what)
	if what.begins_with("Intern Bot") and not firsts.has("first machine"): _first("first machine", what)
	return true

func _shop() -> void:
	var S: Dictionary = G.S
	for _i in 6:
		var o := Orders.active()
		var id: String = o.get("id", "")
		# what the starter orders ask for comes first, on every route
		# (once each: the order ticks off on the next pass)
		if id == "imp" and not Orders.is_done(o) and _buy("Impeller", G.part_cost("arm", 0, "imp", G.parts_of("arm", 0).imp), func(): G.parts_of("arm", 0).imp += 1): continue
		if id == "canteen" and not Orders.is_done(o) and _buy("Canteen", G.TANKS[1].c, func(): S.tankMax = 1; S.tank = 1): continue
		if id == "intern" and not Orders.is_done(o) and _buy("Intern Bot", G.auto_cost(0), func(): S.own[0] += 1): continue
		if id == "bulb" and not Orders.is_done(o) and _buy("Squeeze Bulb", G.ARMS[1].c, func(): S.armMax = 1; S.arm = 1): continue
		match route:
			"machine":
				var k := 0
				for i in G.AUTO.size():
					if S.own[i] > 0 and i + 1 < G.AUTO.size() and Chapters.tier_open(i + 1): k = i + 1
				if _buy(String(G.AUTO[k].n), G.auto_cost(k), func(): S.own[k] += 1):
					if not firsts.has("first machine"): _first("first machine", String(G.AUTO[k].n))
					continue
			"explorer":
				if not S.jet and S.coins >= G.JETPACK_COST and t > 120:
					_buy("Heli-brella", G.JETPACK_COST, func(): S.jet = 1)
					_first("Heli-brella")
					continue
				if S.fins == 0 and S.gems >= 3:
					S.gems -= 3; S.fins = 1
					_note("bought", "Fin Kit for 3 gems")
					continue
				if _sugg(): continue
			_:
				if not S.jet and S.coins >= G.JETPACK_COST and Orders.idx() >= 5:
					_buy("Heli-brella", G.JETPACK_COST, func(): S.jet = 1)
					_first("Heli-brella")
					continue
				if _sugg(): continue
		return

## buy the "next upgrade" the Field Notebook suggests, when it's affordable
func _sugg() -> bool:
	var s := Orders.suggestion()
	if s.is_empty() or G.S.coins < float(s.c): return false
	var b: Array = s.buy
	var S: Dictionary = G.S
	var ok := false
	match String(b[0]):
		"arm": ok = _buy(String(s.n), s.c, func(): S.armMax = int(b[1]); S.arm = int(b[1]))
		"tank": ok = _buy(String(s.n), s.c, func(): S.tankMax = int(b[1]); S.tank = int(b[1]))
		"imp": ok = _buy(String(s.n), s.c, func(): G.parts_of("arm", int(b[1])).imp += 1)
		"auto": ok = _buy(String(s.n), s.c, func(): S.own[int(b[1])] += 1)
		"mpart": ok = _buy(String(s.n), s.c, func(): G.mparts(int(b[1]))[String(b[2])] += 1)
	if ok and not firsts.has("first worthwhile purchase") and float(s.after) >= float(s.now) * 1.25: _first("first worthwhile purchase", String(s.n))
	if ok and String(b[0]) == "auto" and not firsts.has("first machine"): _first("first machine", String(s.n))
	return ok

# ---------------------------------------------------------------- the record
func _note(what: String, detail := "") -> void:
	log.append([snappedf(t, .1), what, detail])

func _first(what: String, detail := "") -> void:
	firsts[what] = snappedf(t, .1)
	_note("FIRST " + what, detail)

func _report(minutes: float) -> void:
	print("== opening: %s route, %s profile, %d min, no bubbles" % [route, G.profile, int(minutes)])
	for e in log: print("  %6.1f s  %-28s %s" % [e[0], e[1], e[2]])
	print("  firsts: ", JSON.stringify(firsts))
	# the brief's exit checks (Phase B): first payout ~20 s, first worthwhile purchase ~50 s,
	# a strong new behaviour (Heli-brella or first machine) within 4–7 min, nothing needs RNG
	var checks := {
		"first payout <= 25 s": firsts.get("first payout", INF) <= 25,
		"first purchase <= 60 s": firsts.get("first purchase", INF) <= 60,
		"first worthwhile purchase <= 90 s": firsts.get("first worthwhile purchase", firsts.get("first purchase", INF)) <= 90,
		"new behaviour by 7 min": minf(firsts.get("Heli-brella", INF), firsts.get("first machine", INF)) <= 420,
		"shack running by 15 min": firsts.get("shack running", INF) <= 900,
	}
	for k in checks: print("  %s  %s" % ["PASS" if checks[k] else "FAIL", k])
	print("  end: %d trips, depot %s, Ɍ%s, %d gems, order %d/%d" % [trips, G.vol(G.S.D), G.money(G.S.coins), G.S.gems, Orders.idx(), Orders.LIST.size()])
	var f := FileAccess.open("user://opening_%s.json" % route, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"route": route, "profile": G.profile, "log": log, "firsts": firsts, "checks": checks}, "  "))
