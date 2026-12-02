extends Node
## Save integrity tests (the director's brief, Phase E), headless and against the real save code:
##   godot --headless --path . res://tools/savetest.tscn
## Uses its own save file (user://savetest.json), never your game's. Exits with code 1 if anything fails.

var G
var fails := 0
var passes := 0

func _ready() -> void:
	G = get_node("/root/G")
	G.save_path = "user://savetest.json"
	G.load_world()
	_fresh()
	_test("fresh save round-trips every key", _t_roundtrip)
	_test("every save key is shared or personal (exactly one)", _t_classified)
	_test("partly drained world reloads to the same water and ledger", _t_drained)
	_test("old (version 1) save migrates to the water ledger", _t_migrate)
	_test("beach-world (version 2) save moves to the island world", _t_island)
	_test("machines over their new cap become upgrades (about the same output)", _t_machcap)
	_test("offline machine time is capped at an hour and paid as machine water", _t_offline)
	_test("the encounter clocks stop in the Workshop and in a beach chair", _t_pause)
	_test("everything maxed out stays finite", _t_maxed)
	_test("overflow and a smaller tank never make or lose water", _t_overflow)
	_test("a finished game reloads as finished", _t_ended)
	_test("supply crates left on the beach come back", _t_crates)
	_test("starter orders and chapters resume where they were", _t_orders)
	_test("one-off rewards pay once, and the books add up", _t_gateway)
	_test("a pre-chapter save credits the chapters its machines need", _t_chapter_migrate)
	if FileAccess.file_exists(G.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(G.save_path))
	print("== save tests: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails else 0)

func _fresh() -> void:
	G.apply_profile("expedition")
	G.S = G.fresh()
	G.S.started = true
	G.reset_lakes()

func _test(name: String, fn: Callable) -> void:
	_fresh()
	var msg: String = fn.call()
	if msg == "":
		passes += 1
		print("  PASS  ", name)
	else:
		fails += 1
		print("  FAIL  ", name, ": ", msg)

func _reload() -> bool:
	G.save_game(G.S.x, G.S.z)
	G.S = G.fresh()
	G.lakes.clear()
	return G.load_game()

func _same(a, b) -> bool:
	if (typeof(a) in [TYPE_INT, TYPE_FLOAT]) and (typeof(b) in [TYPE_INT, TYPE_FLOAT]): return absf(float(a) - float(b)) <= 1e-9 * maxf(1.0, absf(float(a)))
	if a is Array and b is Array:
		if a.size() != b.size(): return false
		for i in a.size():
			if not _same(a[i], b[i]): return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size(): return false
		for k in a:
			if not b.has(k) or not _same(a[k], b[k]): return false
		return true
	return str(a) == str(b)

# ---------------------------------------------------------------- the tests (each returns "" or what went wrong)
func _t_roundtrip() -> String:
	var S: Dictionary = G.S
	S.coins = 1234.5; S.gems = 7; S.order = 4; S.chDone = 2; S.chSeen = 2; S.pin = "task:chests"
	S.regions = {"g1_1": {"n": "Kelp Hollow", "x": 10.0, "z": 20.0, "d": 150.0, "v": 900.0, "sv": true, "done": false}}
	S.pinBuy = {"n": "Heli-brella", "c": 40.0, "gems": false}
	S.boat = 1; S.boatPos = [1.0, 2.0, .5]; S.evLast = {"rain": 12.0}; S.missed = ["prof"]
	var before: Dictionary = S.duplicate(true)
	if not _reload(): return "load_game returned false"
	for k in before:
		if k == "saved": continue
		if not G.S.has(k): return "lost key " + k
		if not _same(before[k], G.S[k]): return "%s changed: %s -> %s" % [k, str(before[k]), str(G.S[k])]
	return ""

func _t_classified() -> String:
	for k in G.SHARED_KEYS:
		if G.PERSONAL_KEYS.has(k): return "%s is in both lists" % k
	G.S.migrated = true
	var sp: Dictionary = G.state_split()
	if not sp.unknown.is_empty(): return "unclassified keys: " + ", ".join(sp.unknown)
	return ""

func _t_drained() -> String:
	for i in 6: G.credit(G.take_liters(G.sea, 2e11), "machine")
	G.refresh_sea()
	var R: float = G.S.R
	var D: float = G.S.D
	var wl: float = G.water_left()
	var n: int = G.lakes.size()
	var L: float = G.sea.L
	if not _reload(): return "load failed"
	if G.lakes.size() != n: return "lakes %d -> %d" % [n, G.lakes.size()]
	if absf(G.water_left() - wl) > wl * 1e-6: return "water left %f -> %f" % [wl, G.water_left()]
	if not _same(R, G.S.R) or not _same(D, G.S.D): return "ledger changed"
	if absf(G.sea.L - L) > 1e-3: return "sea level %f -> %f" % [L, G.sea.L]
	return ""

func _t_migrate() -> String:
	for i in 4: G.credit(G.take_liters(G.sea, 2e11), "machine")
	G.save_game(0, 0)
	# turn it into a version-1 save: no version, no ledger, and a depot total behind the world
	var o = JSON.parse_string(FileAccess.get_file_as_string(G.save_path))
	o.S.erase("ver"); o.S.erase("R"); o.S.erase("chDone"); o.S.erase("profile")
	o.S.D = 10.0
	var f := FileAccess.open(G.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(o))
	f.close()
	G.S = G.fresh()
	if not G.load_game(): return "load failed"
	if int(G.S.ver) != G.WORLD_VER: return "ver is %s" % str(G.S.ver)
	if not G.S.get("migrated", false): return "not flagged as migrated"
	if G.S.R <= 0 or G.S.R > G.TOTAL: return "R out of range: %s" % str(G.S.R)
	if G.S.D < G.S.R - G.S.carry - 1: return "depot (%s) behind the water gone (%s)" % [str(G.S.D), str(G.S.R)]
	if G.profile != "expedition": return "profile defaulted to " + G.profile
	return ""

func _t_island() -> String:
	for i in 3: G.credit(G.take_liters(G.sea, 3e11), "machine")
	var R0: float = G.S.R
	G.save_game(0, 0)
	# a version-2 save from the old beach world: the bought boat, no boat upgrades, standing on the old beach
	var o = JSON.parse_string(FileAccess.get_file_as_string(G.save_path))
	o.S.ver = 2
	for k in ["boatHull", "boatEng", "boatTank", "boatWater", "boatIntake", "boatDriven", "lakes"]: o.S.erase(k)
	o.S.boat = 2
	o.S.x = 6.0; o.S.z = 3030.0
	var f := FileAccess.open(G.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(o))
	f.close()
	G.S = G.fresh()
	if not G.load_game(): return "load failed"
	if int(G.S.ver) != G.WORLD_VER: return "ver is %s" % str(G.S.ver)
	if not G.S.get("migratedIsland", false): return "not flagged"
	if absf(G.S.R - R0) > R0 * 1e-6: return "drained total %f -> %f" % [R0, G.S.R]
	if G.water_left() >= G.V0 * .999999: return "the new world's sea wasn't drained to match the ledger"
	if G.ground_at(G.S.x, G.S.z) < 0.5: return "player put at (%f, %f), not on the island" % [G.S.x, G.S.z]
	if int(G.S.boatHull) != 0 or not G.S.boatDriven: return "boat upgrades not set up from the old boat"
	return ""

func _t_machcap() -> String:
	G.save_game(0, 0)
	var o = JSON.parse_string(FileAccess.get_file_as_string(G.save_path))
	o.S.erase("mUp"); o.S.erase("gulp")
	var own: Array = o.S.own
	own[0] = 120; own[1] = 30
	o.S.armUp = [{"imp": 2, "crit": 3}]
	var f := FileAccess.open(G.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(o))
	f.close()
	G.S = G.fresh()
	if not G.load_game(): return "load failed"
	if int(G.S.own[0]) != 16 or int(G.S.own[1]) != 1: return "not capped: %s" % str(G.S.own.slice(0, 2))
	var old0: float = G.AUTO[0].r * 120 * 1.5 * 1.5 * 1.5 * 1.5 # (100+ interns had four 1.5× milestones)
	if G.auto_out(0) < old0 * .99: return "interns pump %f, used to pump %f" % [G.auto_out(0), old0]
	if int(G.S.gulp) != 3: return "Lucky Gulp level %d, expected 3 (from the pump part)" % int(G.S.gulp)
	return ""

func _t_offline() -> String:
	G.S.own[0] = 20
	G.S.own[1] = 5
	var rate: float = G.auto_rate()
	var R0: float = G.S.R
	var c0: float = G.S.coins
	var got: float = G.apply_offline(7200)
	if absf(got - rate * 3600) > rate * 3600 * 1e-6: return "2 h away gave %f L, expected an hour's %f" % [got, rate * 3600]
	if absf(G.S.R - R0 - got) > got * 1e-6: return "ledger didn't move by what was credited"
	if absf(G.S.coins - c0 - got * G.machine_mult()) > 1e-6 * maxf(1, got): return "paid at the wrong rate"
	if G.apply_offline(-50) != 0.0: return "negative time away paid out"
	return ""

func _t_pause() -> String:
	var P := Player.new()
	G.state = "play"
	if not Director.active(P): return "not active while playing"
	G.menu_open = true
	var a: bool = Director.active(P)
	G.menu_open = false
	if a: return "still active in the Workshop"
	P.relax = {"x": 0}
	if Director.active(P): return "still active in a beach chair"
	P.relax = null
	var t0 := Director.clock()
	G.menu_open = true
	Director.update(5.0, P)
	G.menu_open = false
	if Director.clock() != t0: return "the clock ran in the Workshop"
	return ""

func _t_maxed() -> String:
	var S: Dictionary = G.S
	S.armMax = G.ARMS.size() - 1; S.arm = S.armMax
	S.tankMax = G.TANKS.size() - 1; S.tank = S.tankMax
	for u in G.ROBOT_UP + G.JET_UP + G.DEPOT_UP + G.FUN_UP + G.RANGE_UP: S[u.k] = u.max
	for i in G.AUTO.size(): S.own[i] = 400
	G.parts_of("arm", S.arm).imp = 5
	G.parts_of("arm", S.arm).filt = 4
	G.parts_of("tank", S.tank).liner = 4
	for v in [G.cap(), G.fill_rate(), G.auto_rate(), G.coin_mult(), G.machine_mult(), G.income(), G.ref_income()]:
		if is_nan(v) or is_inf(v) or v <= 0: return "a rate is %s" % str(v)
	if G.part_cost("arm", S.arm, "imp", 5) != INF: return "a maxed part still has a price"
	var got: float = G.take_liters(G.sea, G.auto_rate() * 3600)
	if is_nan(got) or got < 0: return "maxed machines drained %s" % str(got)
	return ""

func _t_overflow() -> String:
	var S: Dictionary = G.S
	S.tank = 2; S.tankMax = 2
	S.carry = G.take_liters(G.sea, G.cap())
	var held: float = S.D + S.carry
	var R0: float = S.R
	S.tank = 0 # a smaller tank: what doesn't fit goes to the depot
	G.spill_excess()
	if absf(S.D + S.carry - held) > 1e-9 * maxf(1, held): return "water made or lost: %f -> %f" % [held, S.D + S.carry]
	if S.carry > G.cap() + 1e-9: return "carrying more than the tank holds"
	if S.R != R0: return "the ledger moved (the water was already out of the sea)"
	var c0: float = S.coins
	G.overflow(2.0, 2.0)
	if absf(S.coins - c0 - 2.0 * G.coin_mult() * 2) > 1e-6: return "double overflow paid %f" % (S.coins - c0)
	return ""

func _t_ended() -> String:
	G.S.won = true
	G.S.dry = true
	if not _reload(): return "load failed"
	if not G.S.won or not G.S.dry: return "the ending was forgotten"
	return ""

func _t_crates() -> String:
	G.S.drops = [[12.0, 2990.0, 40.0], [-30.0, 2980.0, 15.0]]
	if not _reload(): return "load failed"
	if not _same(G.S.drops, [[12.0, 2990.0, 40.0], [-30.0, 2980.0, 15.0]]): return "crates: %s" % str(G.S.drops)
	return ""

func _t_orders() -> String:
	G.S.order = 5; G.S.orderAt = 321.0; G.S.chDone = 3; G.S.chSeen = 3; G.S.taskPaid = ["2:0", "2:1"]
	if not _reload(): return "load failed"
	if Orders.idx() != 5: return "order %d" % Orders.idx()
	if Chapters.done() != 3: return "chapters done %d" % Chapters.done()
	if not (G.S.taskPaid as Array).has("2:1"): return "task rewards forgotten"
	return ""

func _t_gateway() -> String:
	var c0: float = G.S.coins
	if not G.earn(50, "treasure", "chest:7"): return "first claim refused"
	if G.earn(50, "treasure", "chest:7"): return "second claim paid"
	if G.S.coins != c0 + 50: return "coins %f" % G.S.coins
	if not G.spend(20, "tools") or G.spend(1e9, "tools"): return "spending is wrong"
	if G.earn(-5, "x") or G.earn(NAN, "x"): return "accepted a bad amount"
	var b: Dictionary = G.S.books
	if not _same(b.earned.treasure, 50.0) or not _same(b.spent.tools, 20.0): return "books: %s" % str(b)
	G.earn_gems(2, "regions", "region:k")
	if G.earn_gems(2, "regions", "region:k") or int(G.S.gems) != 2: return "gems paid twice"
	if not _reload(): return "load failed"
	if G.earn(50, "treasure", "chest:7"): return "a claimed reward paid again after reloading"
	return ""

func _t_chapter_migrate() -> String:
	G.S.own[5] = 3
	G.S.order = 7
	G.save_game(0, 0)
	var o = JSON.parse_string(FileAccess.get_file_as_string(G.save_path))
	o.S.erase("chDone")
	var f := FileAccess.open(G.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(o))
	f.close()
	G.S = G.fresh()
	if not G.load_game(): return "load failed"
	if Chapters.done() != Chapters.tier_chapter(5) + 1: return "chapters done %d, expected %d" % [Chapters.done(), Chapters.tier_chapter(5) + 1]
	if not Chapters.tier_open(5): return "an owned machine is locked"
	return ""
