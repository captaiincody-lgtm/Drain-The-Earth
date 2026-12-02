class_name Orders
## The project card: a short list of starter work orders ("get the shack running"), then, once the
## shack is running, a recommendation for the next thing worth buying, with what it changes.

const LIST := [
	{"id": "pour", "t": "Fill your bottle at the water's edge, then pour it into the depot", "pay": 3.0},
	{"id": "imp", "t": "Fit an Impeller to your Cupped Hand (Tab → Upgrades)", "pay": 2.0},
	{"id": "canteen", "t": "Buy the Canteen: three times the water per trip", "pay": 3.0},
	{"id": "intern", "t": "Hire an Intern Bot to pump while you're out (Tab → Machines)", "pay": 5.0},
	{"id": "bulb", "t": "Buy the Squeeze Bulb", "pay": 8.0},
	{"id": "bubble", "t": "Pop a bubble offshore (one floats up near the depot)", "pay": 3.0},
	{"id": "bathtub", "t": "Fill the depot up to a Bathtub (150 L)", "pay": 25.0},
]

## the bubble order never holds you up: if no bubble has reached you after this long, it lets itself go
const BUBBLE_WAIT := 60.0
static func idx() -> int: return int(G.S.get("order", 0))
static func active() -> Dictionary: return LIST[idx()] if idx() < LIST.size() else {}

static func is_done(o: Dictionary) -> bool:
	var S: Dictionary = G.S
	match String(o.id):
		"pour": return S.D >= .5
		"imp": return int(G.parts_of("arm", 0).imp) >= 1 or S.armMax >= 1
		"canteen": return S.tankMax >= 1
		"bubble": return bool(S.get("bubblePopped", false)) or float(S.played) - float(S.get("orderAt", S.played)) > BUBBLE_WAIT
		"intern": return S.own[0] >= 1
		"bulb": return S.armMax >= 1
		"bathtub": return S.D >= 150
	return true

## called a few times a second: tick off finished orders and pay for them
static func update() -> void:
	var S: Dictionary = G.S
	while idx() < LIST.size() and is_done(active()):
		var o := active()
		G.earn(float(o.pay), "work orders", "order:" + String(o.id))
		S.order = idx() + 1
		S.orderAt = float(S.played)
		G.sfx.play("level")
		if idx() >= LIST.size():
			G.say("The shack is running! The Field Notebook on the left will point you at what to do next (N pins a different entry).", 8)
			G.sfx.fanfare(false)
		else:
			G.main.ui.reward(2, "Work order done · +%s%s" % [G.RD, G.money(o.pay)])

## where the current order wants you to go (for the on-screen marker), or null
static func marker(P) -> Variant:
	var o := active()
	if o.is_empty(): return null
	match String(o.id):
		"pour", "bathtub":
			if G.S.carry >= G.cap() * .99:
				var dp: Vector2 = G.depot.dump_point()
				return [Vector3(dp.x, G.depot.depot_y + 4, dp.y), "Depot"]
		"bubble":
			for b in G.fun.bubbles:
				if b.get("first", false): return [Vector3(b.x, b.y + 1.2, b.z), "Bubble"]
	return null

# ---------------------------------------------------------------- what to buy next
## money per minute from carrying water by hand, for a given pump rate and tank size: a trip is
## filling the tank plus a walk back and forth (about 25 s early on)
static func hand_per_min(rate: float, cap: float) -> float:
	var trip := cap / maxf(rate, 1e-6) + 25.0
	return cap / trip * 60.0 * G.coin_mult()

static func suggestion() -> Dictionary:
	var S: Dictionary = G.S
	var rate := G.rate_of(S.arm)
	var cap := G.cap()
	var now := hand_per_min(rate, cap) + G.auto_rate() * G.machine_mult() * 60
	var opts: Array = []
	# the next pump
	if S.armMax + 1 < G.ARMS.size():
		var r2: float = G.ARMS[S.armMax + 1].r
		opts.append({"n": G.ARMS[S.armMax + 1].n, "c": float(G.ARMS[S.armMax + 1].c), "buy": ["arm", S.armMax + 1], "who": "your water", "gain": hand_per_min(r2, cap) - hand_per_min(rate, cap),
			"line": "Fills in %s → %s" % [_secs(cap / rate), _secs(cap / r2)]})
	# the next impeller on this pump
	var imp: int = G.parts_of("arm", S.arm).imp
	if imp < 5:
		var r3 := rate * G.imp_step(S.arm)
		opts.append({"n": "Impeller %d on the %s" % [imp + 1, G.ARMS[S.arm].n], "c": G.part_cost("arm", S.arm, "imp", imp), "buy": ["imp", S.arm], "who": "your water", "gain": hand_per_min(r3, cap) - hand_per_min(rate, cap),
			"line": "Fills in %s → %s" % [_secs(cap / rate), _secs(cap / r3)]})
	# the next tank
	if S.tankMax + 1 < G.TANKS.size():
		var c2: float = cap * G.TANKS[S.tankMax + 1].cap / maxf(G.TANKS[S.tank].cap, 1e-9)
		opts.append({"n": G.TANKS[S.tankMax + 1].n, "c": float(G.TANKS[S.tankMax + 1].c), "buy": ["tank", S.tankMax + 1], "who": "your water", "gain": hand_per_min(rate, c2) - hand_per_min(rate, cap),
			"line": "Carries %s → %s a trip" % [G.vol(cap), G.vol(c2)]})
	# the newest machine: another unit (up to its cap) or its cheapest upgrade
	var k := 0
	for i in G.AUTO.size():
		if S.own[i] > 0: k = i
	if k + 1 < G.AUTO.size() and S.own[k] >= G.auto_cap(k) and Chapters.tier_open(k + 1): k += 1
	if not Chapters.tier_open(k): k -= 1
	# the next machine, once it's commissioned
	var nk := k + 1
	if nk < G.AUTO.size() and S.own[nk] == 0 and Chapters.tier_open(nk) and S.own[k] > 0:
		var u2: float = G.AUTO[nk].r
		opts.append({"n": G.AUTO[nk].n, "c": G.auto_cost(nk), "buy": ["auto", nk], "who": "machines", "gain": u2 * G.machine_mult() * 60,
			"line": "Machines %s → %s" % [lps(G.auto_rate()), lps(G.auto_rate() + u2)]})
	if k >= 0:
		var unit: float = G.AUTO[k].r * G.mult_of(k)
		if S.own[k] < G.auto_cap(k):
			var n: int = S.own[k]
			opts.append({"n": G.AUTO[k].n + (" #%d" % (n + 1) if n else ""), "c": G.auto_cost(k), "buy": ["auto", k], "who": "machines", "gain": unit * G.machine_mult() * 60,
				"line": "Machines %s → %s" % [lps(G.auto_rate()), lps(G.auto_rate() + unit)]})
		for d in G.MACH_PARTS:
			var q: String = d[0]
			var lv: int = G.mparts(k)[q]
			var c := G.mpart_cost(k, q, lv)
			if c == INF or S.own[k] <= 0: continue
			var add: float = G.auto_out(k) * (float(d[4]) - 1)
			opts.append({"n": "%s %d on the %s" % [d[1], lv + 1, G.AUTO[k].n], "c": c, "buy": ["mpart", k, q], "who": "machines", "gain": add * G.machine_mult() * 60,
				"line": "Machines %s → %s" % [lps(G.auto_rate()), lps(G.auto_rate() + add)]})
	# best value: the most extra money per minute for each coin spent
	var best: Dictionary = {}
	var bv := -1.0
	for o in opts:
		if o.gain <= 0 or o.c == INF: continue
		var v: float = o.gain / maxf(o.c, 1e-6)
		if v > bv:
			bv = v
			best = o
	if best.is_empty(): return {}
	best["now"] = now
	best["after"] = now + float(best.gain)
	best["wait"] = maxf(0, (float(best.c) - S.coins) / maxf(now / 60, 1e-6))
	return best

static func lps(r: float) -> String: return G.big(r) + " L/s"
static func _secs(s: float) -> String:
	if s < 10: return "%.1f s" % s
	if s < 120: return "%d s" % roundi(s)
	return "%d min" % roundi(s / 60)

## the text for the card: a title line and a few detail lines
static func card_text() -> Array:
	var o := active()
	if not o.is_empty():
		return ["Work order %d of %d · get the shack running" % [idx() + 1, LIST.size()], String(o.t), "Reward: %s%s" % [G.RD, G.money(o.pay)]]
	var s := suggestion()
	if s.is_empty(): return []
	var wait: float = s.wait
	return ["Next up: %s · %s%s" % [s.n, G.RD, G.money(s.c)], String(s.line),
		"≈ %s%s/min → %s%s/min" % [G.RD, G.money(s.now), G.RD, G.money(s.after)] + ("  · ready now" if wait <= 0 else "  · about %s away" % _secs(wait))]
