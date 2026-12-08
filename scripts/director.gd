class_name Director
## The encounter director: decides when something happens, and what. It runs two clocks over the
## same events, visitors and drops the game already has:
##   visitors (Uncle Bolt, Granny Gears, Professor Sprocket, DJ Woofer, Postbot, the Robot Squad)
##     every 4–8 minutes of active play
##   weather and sky (rain, waterspout, tsunami, meteors, a falling star, bottles washing up)
##     every 8–15 minutes
##   the undersea (a mermaid, a bait ball, a golden fish, a glow bloom: undersea.gd) every 2½–5
##     minutes, only while you're swimming well below the surface (the other two wait till you're up)
## Only one of them runs at a time. "Active" means you're playing: the clocks stop while you're in
## the Workshop, lounging in a beach chair, or paused, so resting never costs you anything.
## Each kind has a 15-minute cooldown, the least-recently-seen kinds come first, and anything that
## couldn't reach you is skipped (no bubbles at a surface you can't get to, no beach bottles when
## you're on the sea floor). A visitor you missed comes back next time. The opening has fixed beats:
## the first supply drop at two minutes (drops.gd), the first bubble offshore (fun.gd), and Postbot
## with a welcome parcel once you're a few starter orders in.

const VISIT := ["uncle", "grandma", "prof", "dj", "mail", "squad"]
const WEATHER := ["rain", "spout", "tsunami", "meteors", "starfall", "bottles"]
const SEA := ["mermaid", "baitball", "goldfish", "bloom"] # (undersea.gd: only while you're well under the water)
const SEA_EVERY := [150.0, 300.0]
const VISIT_EVERY := [240.0, 480.0]
const WEATHER_EVERY := [480.0, 900.0]
const COOLDOWN := 900.0
const QUIET := 25.0 # seconds to leave alone after a big moment (a chapter, a cleared region)

static func clock() -> float: return float(G.S.get("encT", 0.0))

## is the player actually playing right now (for the clocks)?
static func active(P) -> bool:
	return not G.menu_open and P.relax == null and G.state == "play" and not (G.main and G.main.ui.paused)

static func update(dt: float, P) -> void:
	var S: Dictionary = G.S
	if not active(P): return
	S.encT = clock() + dt
	var now := clock()
	if not S.has("nextVisit"): S.nextVisit = now + randf_range(VISIT_EVERY[0], VISIT_EVERY[1])
	if not S.has("nextWeather"): S.nextWeather = now + randf_range(WEATHER_EVERY[0], WEATHER_EVERY[1])
	if not S.has("nextSea"): S.nextSea = now + randf_range(60.0, 120.0)
	var E = G.events
	if E == null or E.kind != "": return # one thing at a time
	if now < float(S.get("quietUntil", 0.0)): return
	if P.ride != null: return # not while you're mid-zip or driving
	# the opening's guaranteed visitor: Postbot with a welcome parcel
	if not S.get("firstVisit", false) and (Orders.idx() >= 3 or now > 360) and _reachable("mail", P):
		S.firstVisit = true
		S.welcome = true
		_mark("mail")
		E.start("mail")
		return
	# under the water, the sea has its own things to show you (the other clocks only fire above it)
	if _under(P):
		if now >= float(S.nextSea):
			var k := _pick(SEA, P)
			S.nextSea = now + (randf_range(SEA_EVERY[0], SEA_EVERY[1]) if k != "" else 30.0)
			if k != "": E.start(k)
		return
	if now >= float(S.nextVisit):
		var k := _pick(VISIT, P)
		S.nextVisit = now + (randf_range(VISIT_EVERY[0], VISIT_EVERY[1]) if k != "" else 30.0)
		if k != "":
			if (S.get("missed", []) as Array).has(k):
				S.missed.erase(k)
				G.say("%s is back! They missed you last time." % NAMES_OF(k), 5)
			E.start(k)
			return
	if now >= float(S.nextWeather):
		var k := _pick(WEATHER, P)
		S.nextWeather = now + (randf_range(WEATHER_EVERY[0], WEATHER_EVERY[1]) if k != "" else 30.0)
		if k != "": E.start(k)

static func NAMES_OF(k: String) -> String: return String(Events.NAMES.get(k, k))

## a pause after something big, so nothing tramples on it
static func quiet(secs := QUIET) -> void:
	G.S.quietUntil = maxf(float(G.S.get("quietUntil", 0.0)), clock() + secs)

static func _mark(k: String) -> void:
	var last: Dictionary = G.S.get("evLast", {})
	last[k] = clock()
	G.S.evLast = last

## what to start: a visitor you missed first; otherwise whichever has gone longest without
## happening (a little random among the top two), skipping anything on cooldown or out of reach
static func _pick(list: Array, P) -> String:
	var S: Dictionary = G.S
	var last: Dictionary = S.get("evLast", {})
	var now := clock()
	var ok: Array = []
	for k in list:
		if not _reachable(k, P): continue
		if last.has(k) and now - float(last[k]) < COOLDOWN: continue
		ok.append(k)
	if ok.is_empty(): return ""
	for k in S.get("missed", []):
		if ok.has(k):
			_mark(k)
			return k
	if list == WEATHER and G.night > .5 and ok.has("starfall") and randf() < .5:
		_mark("starfall")
		return "starfall"
	ok.sort_custom(func(a, b): return float(last.get(a, -1e9)) < float(last.get(b, -1e9)))
	var k: String = ok[0] if ok.size() == 1 or randf() < .65 else ok[1]
	_mark(k)
	return k

## swimming well below the surface (where the undersea encounters happen)
static func _under(P) -> bool:
	var surf := G.surface_at(P.x, P.z)
	return P.swim and surf.size() > 0 and float(surf[0]) - P.y > 12.0

## can this encounter actually reach you where you are?
static func _reachable(k: String, P) -> bool:
	var surf := G.surface_at(P.x, P.z)
	var deep: bool = surf.size() > 0 and float(surf[0]) - P.y > 12.0
	var near_sea := false
	if G.sea:
		var sc: int = G.depot.nearest_sea_cell()
		var dp: Vector2 = G.depot.dump_point()
		near_sea = sc >= 0 and Vector2(G.vX(sc), G.vZ(sc)).distance_to(dp) < 900
	match k:
		"mermaid", "baitball", "goldfish", "bloom": return _under(P)
		"rain": return G.sea != null
		"spout", "tsunami", "squad": return near_sea and not deep and Vector2(P.x, P.z).distance_to(G.depot.dump_point()) < 1500
		"meteors", "starfall": return not deep
		"bottles":
			if deep: return false
			for a in 12:
				var ang := a / 12.0 * TAU
				for r in [10.0, 25.0, 45.0]:
					if G.surface_at(P.x + cos(ang) * r, P.z + sin(ang) * r).size(): return true
			return false
		"uncle": return not deep and G.S.coins > 30
		_: return not deep

## can a bubble reach you here? (fun.gd asks before it spawns one)
static func bubble_ok(P) -> bool:
	if not active(P) or P.ride != null: return false
	var surf := G.surface_at(P.x, P.z)
	if surf.size() and float(surf[0]) - P.y > 8.0: return false # deep under: you'd never see it
	return true
