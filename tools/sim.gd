extends SceneTree
## Headless balance runner: drives the real economy and lake code in G with the baked world data.
##   godot --headless --path . --script res://tools/sim.gd -- [strategy] [minutes] [seed coins]
## strategies:
##   machine  — buy the next machine tier when affordable, otherwise the unit with the best payback
##   naive    — only ever buy the next tier, then keep buying the top tier
## No manual pumping, travel, events, bubbles or field pumps. Prints a summary and writes
## user://sim_<strategy>.json (stage times, lake counts, money and water by source).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var strategy: String = args[0] if args.size() > 0 else "machine"
	var minutes: float = float(args[1]) if args.size() > 1 else 480.0
	var seed_coins: float = float(args[2]) if args.size() > 2 else 50.0
	var G = root.get_node("G")
	# optional tuning overrides: rx= cx= growth= ms=a,b,c,d,e
	for a in args:
		if a.begins_with("cx="): G.AUTO_CX = float(a.substr(3))
		if a.begins_with("rx="): G.AUTO_RX = float(a.substr(3))
		if a.begins_with("growth="): G.AUTO_GROWTH = float(a.substr(7))
		if a.begins_with("ms="): G.MILESTONE_X = Array(a.substr(3).split(",")).map(func(v): return float(v))
	G.AUTO.clear()
	G._init()
	G.load_world()
	G.S = G.fresh()
	G.S.started = true
	G.reset_lakes()
	G.S.coins = seed_coins
	var dt := 2.0
	var t := 0.0
	var log := {"strategy": strategy, "seed": seed_coins, "stages": [], "tiers": [], "end": {}}
	var stage: int = G.stage_idx()
	var tier_seen := -1
	var stall := 0.0
	var last_R := 0.0
	var v_start: float = G.water_left()
	while t < minutes * 60:
		t += dt
		var ar: float = G.auto_rate()
		if ar > 0 and G.sea: G.credit(G.take_liters(G.sea, ar * dt))
		G.refresh_sea()
		_buy(G, strategy)
		var top := -1
		for k in G.AUTO.size():
			if G.S.own[k] > 0: top = k
		if top > tier_seen:
			tier_seen = top
			log.tiers.append([snappedf(t / 60, .1), G.AUTO[top].n])
		var si: int = G.stage_idx()
		while stage < si:
			stage += 1
			log.stages.append([snappedf(t / 60, .1), G.STAGES[stage][1], G.S.D, G.auto_rate() * G.coin_mult()])
		if G.S.R - last_R < 1e-12 * G.TOTAL: stall += dt
		else: stall = 0.0
		last_R = G.S.R
		if G.sea == null and stall > 120: break
	var trapped := 0
	var trapped_vol := 0.0
	for lk in G.lakes:
		trapped_vol += lk.vol
		if lk.vol > G.A * 20: trapped += 1
	log.end = {"minutes": snappedf(t / 60, .1), "D": G.S.D, "R": G.S.R, "fraction_banked": G.S.D / G.TOTAL,
		"ocean_left": G.sea != null, "lakes": G.lakes.size(), "meaningful_lakes": trapped,
		"water_left_m3": trapped_vol, "water_left_fraction": trapped_vol / v_start, "stage": G.STAGES[G.stage_idx()][1]}
	print("== ", strategy, " (seed Ɍ", seed_coins, ")")
	for tr in log.tiers: print("  tier  %6.1f min  %s" % [tr[0], tr[1]])
	for st in log.stages: print("  stage %6.1f min  %s  income Ɍ%s/s" % [st[0], st[1], String.num_scientific(st[3])])
	print("  end: ", JSON.stringify(log.end))
	var f := FileAccess.open("user://sim_%s.json" % strategy, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(log, "  "))
	quit()

func _cost(G, k: int) -> float: return G.auto_cost(k)

func _buy(G, strategy: String) -> void:
	for _i in 50:
		var top := -1
		for k in G.AUTO.size():
			if G.S.own[k] > 0: top = k
		var nxt := top + 1
		if nxt < G.AUTO.size() and G.S.coins >= _cost(G, nxt):
			G.S.coins -= _cost(G, nxt)
			G.S.own[nxt] += 1
			continue
		if strategy == "naive":
			if top >= 0 and nxt >= G.AUTO.size() and G.S.coins >= _cost(G, top):
				G.S.coins -= _cost(G, top)
				G.S.own[top] += 1
				continue
			return
		# best payback among owned tiers, if it beats waiting for the next tier
		var income: float = maxf(G.auto_rate() * G.coin_mult(), 1e-9)
		var wait := INF
		if nxt < G.AUTO.size(): wait = maxf(0, _cost(G, nxt) - G.S.coins) / income
		var best := -1
		var best_pb := INF
		for k in range(0, top + 1):
			var n: int = G.S.own[k]
			var gain: float = G.AUTO[k].r * ((n + 1) * G.mult(n + 1) - n * G.mult(n)) * G.coin_mult()
			var pb := _cost(G, k) / maxf(gain, 1e-12)
			if pb < best_pb:
				best_pb = pb
				best = k
		if best >= 0 and G.S.coins >= _cost(G, best) and best_pb < maxf(wait, 60):
			G.S.coins -= _cost(G, best)
			G.S.own[best] += 1
			continue
		return
