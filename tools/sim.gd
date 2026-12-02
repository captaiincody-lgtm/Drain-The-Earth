extends Node
## Headless balance runner: drives the real economy and lake code in G with the baked world data.
##   godot --headless --path . res://tools/sim.tscn -- [strategy] [minutes] [seed coins]
## strategies:
##   machine  — buy the next machine tier when affordable, otherwise the unit with the best payback
##   naive    — only ever buy the next tier, then keep buying the top tier
##   hybrid   — like machine, and the chapters' field tasks get done (each takes FIELD_MIN minutes
##              of play once its chapter opens), so new machine tiers get commissioned
## Machine tiers are hard-locked behind chapters (Chapters.tier_open); "machine" and "naive" only
## ever finish the first chapter (the starter orders, assumed done at 8 min), so they stall.
## No manual pumping, travel, events, bubbles or field pumps. Prints a summary and writes
## user://sim_<strategy>.json (stage times, lake counts, money and water by source).

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var strategy: String = args[0] if args.size() > 0 else "machine"
	var minutes: float = float(args[1]) if args.size() > 1 else 480.0
	var seed_coins: float = float(args[2]) if args.size() > 2 else 50.0
	var G = get_node("/root/G")
	var prof_name := "expedition"
	# optional tuning overrides: rx= cx= growth= ms=a,b,c,d,e
	for a in args:
		if a.begins_with("cx="): G.AUTO_CX = float(a.substr(3))
		if a.begins_with("rx="): G.AUTO_RX = float(a.substr(3))
		if a.begins_with("growth="): G.AUTO_GROWTH = float(a.substr(7))
		if a.begins_with("profile="): prof_name = a.substr(8)
		if a.begins_with("capx="): G.MACH_CAPX = float(a.substr(5))
		if a.begins_with("mp="): # motor start,growth,intake start,growth
			var v := Array(a.substr(3).split(",")).map(func(x): return float(x))
			G.MACH_PARTS[0][5] = v[0]; G.MACH_PARTS[0][6] = v[1]; G.MACH_PARTS[1][5] = v[2]; G.MACH_PARTS[1][6] = v[3]
		if a.begins_with("ms="): G.MILESTONE_X = Array(a.substr(3).split(",")).map(func(v): return float(v))
	G.AUTO.clear()
	G._init()
	G.load_world()
	G.apply_profile(prof_name)
	G.S = G.fresh()
	G.S.started = true
	G.reset_lakes()
	G.S.coins = seed_coins
	var dt := 2.0
	var t := 0.0
	const FIELD_MIN := [8.0, 14.0, 16.0, 18.0, 20.0, 15.0]
	var ch_open_t := -1.0
	var ch_log: Array = []
	var log := {"strategy": strategy, "seed": seed_coins, "stages": [], "tiers": [], "end": {}}
	var stage: int = G.stage_idx()
	var tier_seen := -1
	var stall := 0.0
	var last_R := 0.0
	var v_start: float = G.water_left()
	while t < minutes * 60:
		t += dt
		var ar: float = G.auto_rate()
		if ar > 0 and G.sea: G.credit(G.take_liters(G.sea, ar * dt), "machine")
		G.refresh_sea()
		# the chapters: open when the sea is deep enough, done after their field time
		var cd: int = G.S.chDone
		if cd < Chapters.LIST.size():
			var open := Chapters.opened()
			if open and ch_open_t < 0: ch_open_t = t
			if not open: ch_open_t = -1.0
			var may: bool = strategy == "hybrid" or cd == 0
			if may and open and ch_open_t >= 0 and t - ch_open_t >= FIELD_MIN[cd] * 60 and cd < Chapters.LIST.size() - 1:
				G.S.chDone = cd + 1
				ch_open_t = -1.0
				ch_log.append([snappedf(t / 60, .1), Chapters.LIST[cd].n])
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
			log.stages.append([snappedf(t / 60, .1), G.STAGES[stage][1], G.S.D, G.auto_rate() * G.machine_mult()])
		if fmod(t, 600.0) < dt:
			var tl := 0
			for lk in G.lakes:
				if not lk.ocean and lk.vol > G.A * 20: tl += 1
			var line := "  t %5.0f min  sea %s m  stage %s  trapped %d  top %s" % [t / 60, str(roundi(-G.sea.L)) if G.sea else "gone", G.STAGES[G.stage_idx()][1], tl, G.AUTO[maxi(0, tier_seen)].n]
			if "timeline" in args: print(line)
		if G.S.R - last_R < 1e-12 * G.TOTAL: stall += dt
		else: stall = 0.0
		last_R = G.S.R
		if G.sea == null and stall > 120: break
		if strategy != "hybrid" and t > 60 * 60 * 8: break
	if "regions" in args:
		var groups := {}
		for lk in G.lakes:
			var r: int = lk.node
			while G.t_parent[r] >= 0 and not G.basin_has(G.t_parent[r], G.TRENCH): r = G.t_parent[r]
			if not groups.has(r): groups[r] = [0, 0.0, 0.0]
			groups[r][0] += 1
			groups[r][1] += lk.vol
			var pr: int = G.t_parent[r]
			groups[r][2] = G.basin_volume(r, G.t_merge[pr]) if pr >= 0 else 0.0
		var ks := groups.keys()
		ks.sort_custom(func(a, b): return groups[a][2] > groups[b][2])
		for r in ks:
			var v: int = G.dfs[G.t_lo[r]]
			print("  region %d  lakes %d  now %.0f m3  full %.0f m3  at (%d, %d)  bottom %d m" % [r, groups[r][0], groups[r][1], groups[r][2], G.vX(v), G.vZ(v), G.h[v]])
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
	for c in ch_log: print("  chapter done %6.1f min  %s" % [c[0], c[1]])
	print("  sea at end: %s m" % (str(roundi(-G.sea.L)) if G.sea else "gone"))
	print("  end: ", JSON.stringify(log.end))
	var f := FileAccess.open("user://sim_%s.json" % strategy, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(log, "  "))
	get_tree().quit()

func _cost(G, k: int) -> float: return G.auto_cost(k)

## buys by payback: the next machine tier, more units (up to the cap), or machine upgrades
func _buy(G, strategy: String) -> void:
	for _i in 60:
		var top := -1
		for k in G.AUTO.size():
			if G.S.own[k] > 0: top = k
		var nxt := top + 1
		if nxt < G.AUTO.size() and not Chapters.tier_open(nxt): nxt = G.AUTO.size() + 1 # locked: not yet commissioned
		if nxt < G.AUTO.size() and G.S.coins >= _cost(G, nxt):
			G.S.coins -= _cost(G, nxt)
			G.S.own[nxt] += 1
			continue
		if strategy == "naive": return
		var income: float = maxf(G.auto_rate() * G.machine_mult(), 1e-9)
		var wait := INF
		if nxt < G.AUTO.size(): wait = maxf(0, _cost(G, nxt) - G.S.coins) / income
		var best = null
		var best_pb := INF
		for k in range(0, top + 1):
			var unit_gain: float = G.AUTO[k].r * G.mult_of(k) * G.machine_mult()
			if G.S.own[k] < G.auto_cap(k):
				var pb: float = _cost(G, k) / maxf(unit_gain, 1e-12)
				if pb < best_pb: best_pb = pb; best = ["unit", k, _cost(G, k)]
			for d in G.MACH_PARTS:
				var q: String = d[0]
				var lv: int = G.mparts(k)[q]
				var c: float = G.mpart_cost(k, q, lv)
				if c == INF: continue
				var gain: float = G.auto_out(k) * (float(d[4]) - 1) * G.machine_mult()
				var pb2: float = c / maxf(gain, 1e-12)
				if pb2 < best_pb: best_pb = pb2; best = ["part", k, c, q]
		if best != null and G.S.coins >= float(best[2]) and best_pb < maxf(wait * 1.5, 90):
			G.S.coins -= float(best[2])
			if best[0] == "unit": G.S.own[best[1]] += 1
			else: G.mparts(best[1])[best[3]] += 1
			continue
		return
