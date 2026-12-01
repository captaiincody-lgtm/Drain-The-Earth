class_name Regions
## Trapped lakes, grouped into regions you can survey and clear.
##
## When the ocean drops below a ridge, the water behind it is cut off. Each cut-off basin of any
## size is its own region; small ones (shelf terraces, rock pools) are grouped by area and depth so
## you never have to hunt hundreds of puddles. Visiting a region surveys it: the tiny puddles in it
## finish on their own (their water still counts), and the lakes that matter are marked on the map.
## A region is cleared when its last lake is gone.

const BIG := 20000.0     # m³: a basin this big when it's cut off is a region of its own
const RESIDUAL := 20.0   # × G.A: smaller than this, a surveyed puddle finishes on its own
const SURVEY_R := 170.0  # m: get this close to any lake in a region to survey it
const BANDS := [0.0, 150.0, 400.0, 800.0, 1400.0, 2200.0, 3500.0, 5500.0, 8000.0, 11000.0]

const NAMES := ["Tide Pool Terraces", "Gull's Bathtub", "The Sunken Steps", "Kelp Hollow", "Turtle Basin", "Barnacle Bowl",
	"Crab Court", "The Teacups", "Shell Shelf Pools", "Starfish Saucers", "Sandbar Sinks", "The Salty Stairs",
	"Seal Rock Puddles", "Lantern Pools", "Coral Cups", "Old Anchor Hole", "The Soup Bowls", "Urchin Gully",
	"Eel Alley", "The Echo Wells", "Squid Ink Pools", "Moray Mews", "The Long Drop", "Whalebone Basin",
	"Blackwater Basin", "The Cold Cellar", "Pressure Pots", "The Deep Dishes", "Gloomfish Grotto", "Hadal Hollow",
	"The Great Sink", "Lost Lagoon", "Ghost Light Pools", "Midnight Mere", "The Abyssal Tubs", "Last Light Lake"]

static var _key_cache := {}
static var _t := 0.0

## which region a trapped lake belongs to
static func key_of(lk) -> String:
	if _key_cache.has(lk.node): return _key_cache[lk.node]
	var r: int = lk.node
	while G.t_parent[r] >= 0 and not G.basin_has(G.t_parent[r], G.TRENCH): r = G.t_parent[r]
	var pr: int = G.t_parent[r]
	var full: float = G.basin_volume(r, G.t_merge[pr]) if pr >= 0 else lk.vol
	var k := ""
	if full >= BIG: k = "r%d" % r
	else:
		var v: int = G.dfs[G.t_lo[r]]
		var d := -G.h[v]
		var band := 0
		for i in BANDS.size():
			if d >= BANDS[i]: band = i
		k = "g%d_%d" % [clampi(floori((G.vX(v) + G.HALF) / 1020.0), 0, 5), band]
	_key_cache[lk.node] = k
	return k

static func all() -> Dictionary:
	if not G.S.has("regions") or not G.S.regions is Dictionary: G.S.regions = {}
	return G.S.regions

## the trapped lakes, by region
static func lakes_by_region() -> Dictionary:
	var out := {}
	for lk in G.lakes:
		if lk.ocean: continue
		var k := key_of(lk)
		if not out.has(k): out[k] = []
		out[k].append(lk)
	return out

static func _name_for(k: String, d: float) -> String:
	var used := {}
	for r in all().values(): used[r.n] = true
	# deeper regions get the gloomier names
	var start := clampi(int(d / 11000.0 * NAMES.size() * 1.15), 0, NAMES.size() - 1)
	var h := absi(hash(k)) % 5
	for i in NAMES.size():
		var n: String = NAMES[(start + h + i) % NAMES.size()]
		if not used.has(n): return n
	return "Basin %s" % k

## called a couple of times a second: new regions, surveys, finished regions
static func update(dt: float, P) -> void:
	_t -= dt
	if _t > 0: return
	_t = .5
	var R := all()
	var by := lakes_by_region()
	for k in by:
		var list: Array = by[k]
		var big = list[0]
		var vol := 0.0
		for lk in list:
			vol += lk.vol
			if lk.vol > big.vol: big = lk
		var v: int = G.lake_deep_cell(big)
		if not R.has(k):
			R[k] = {"n": _name_for(k, -G.h[v]), "x": G.vX(v), "z": G.vZ(v), "d": -G.h[v], "v": vol, "sv": false, "done": false}
		var r: Dictionary = R[k]
		r.x = G.vX(v); r.z = G.vZ(v); r.d = -G.h[v]
		r.v = maxf(float(r.v), vol)
		r.left = vol
		r.n_lakes = list.size()
		if r.done: # more water pooled up in a region you'd finished: it's open again
			r.done = false
		if not r.sv and P != null:
			for lk in list:
				var c: int = G.lake_deep_cell(lk)
				if Vector2(G.vX(c) - P.x, G.vZ(c) - P.z).length() < SURVEY_R + sqrt(lk.vol / maxf(1, G.level_at(c) - G.h[c] + 1)) * .5:
					survey(k)
					break
		elif r.sv:
			_finish_residuals(list)
	for k in R:
		var r: Dictionary = R[k]
		if not r.done and not by.has(k):
			r.done = true
			r.left = 0.0
			_cleared(k, r)

static func survey(k: String, quiet := false) -> void:
	var r: Dictionary = all().get(k, {})
	if r.is_empty() or r.sv: return
	r.sv = true
	var list: Array = lakes_by_region().get(k, [])
	var big := 0
	for lk in list:
		if lk.vol >= G.A * RESIDUAL: big += 1
	_finish_residuals(list)
	if quiet: return
	G.sfx.play("level")
	var small := list.size() - big
	G.popup("Surveyed: %s · %s" % [r.n, ("%d lake%s to clear" % [big, "" if big == 1 else "s"]) if big else "the puddles dried up"] + (" (%d puddle%s drained)" % [small, "" if small == 1 else "s"] if small and big else ""))

## (a couple at a time: each one that goes reshapes the lake map, so doing dozens in one frame
## made a hitch; the rest follow over the next few updates)
static func _finish_residuals(list: Array) -> void:
	var n := 0
	for lk in list:
		if n >= 2: return
		if lk.vol < G.A * RESIDUAL and G.lakes.has(lk):
			G.credit(G.clear_lake(lk))
			n += 1

static func _cleared(k: String, r: Dictionary) -> void:
	if not r.sv: # finished by the receding sea or by hand before you ever surveyed it
		r.sv = true
	var gems := 1 + int(float(r.v) > 1e6) + int(float(r.v) > 1e8)
	var cash := roundf(G.ref_income() * (60 + 40 * gems))
	G.earn(cash, "regions", "region:" + k)
	G.earn_gems(gems, "regions", "region-gems:" + k)
	G.S.regionsCleared = int(G.S.get("regionsCleared", 0)) + 1
	var nxt := nearest(G.player, false)
	var lead: String = ("Next nearest: %s" % all()[nxt].n) if nxt != "" else "That was the last open region."
	G.main.ui.reward(3, "Region cleared: %s! +%s%s · +%d gem%s" % [r.n, G.RD, G.money(cash), gems, "" if gems == 1 else "s"], lead)

# ---------------------------------------------------------------- queries for the HUD, map and notebook
static func counts() -> Dictionary:
	var c := {"open": 0, "unsurveyed": 0, "done": 0, "left": 0.0}
	for r in all().values():
		if r.done: c.done += 1
		else:
			c.open += 1
			c.left += float(r.get("left", 0.0))
			if not r.sv: c.unsurveyed += 1
	return c

static func pumped_keys() -> Dictionary:
	var out := {}
	for p in G.S.pumps:
		var lk = G.depot.pump_lake(p)
		if lk != null: out[key_of(lk)] = true
	return out

## 0 unsurveyed, 1 surveyed (lakes to clear), 2 a pump is working on it, 3 cleared
static func state_of(k: String, pumped: Dictionary) -> int:
	var r: Dictionary = all()[k]
	if r.done: return 3
	if pumped.has(k): return 2
	return 1 if r.sv else 0

## the nearest open region (unsurveyed first if asked)
static func nearest(P, unsurveyed_only := false) -> String:
	var best := ""
	var bd := INF
	for k in all():
		var r: Dictionary = all()[k]
		if r.done or (unsurveyed_only and r.sv): continue
		var d := Vector2(float(r.x) - P.x, float(r.z) - P.z).length()
		if d < bd:
			bd = d
			best = k
	return best

## after a field pump empties a lake: with the Pump Network, it walks on to the next lake in the region
static func next_lake_in_region(k: String, from: Vector2):
	var best = null
	var bd := INF
	for lk in lakes_by_region().get(k, []):
		var c: int = G.lake_deep_cell(lk)
		var d := Vector2(G.vX(c), G.vZ(c)).distance_to(from)
		if d < bd:
			bd = d
			best = lk
	return best
