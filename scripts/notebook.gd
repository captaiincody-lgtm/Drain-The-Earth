class_name Notebook
## The Field Notebook: the card on the left of the HUD. It shows the chapter you're in, one
## recommended project (the next commissioning task, or a starter work order), one optional lead
## (things worth a detour nearby), and the next upgrade worth buying. N cycles which one is pinned:
## the pinned one gets a marker on screen that stays while you explore.

## the checklist: [{key, t, sub, done, check, target (or null), kind}]. The chapter's tasks (or the
## starter work orders) come first with checkboxes; then up to two optional leads nearby.
static func entries(P) -> Array:
	if G.clean: return G.clean.entries(P) # (Clean the Earth keeps its own list: the zones to restore)
	var out: Array = []
	if Orders.idx() < Orders.LIST.size():
		var oi := Orders.idx()
		for i in range(maxi(0, oi - 1), mini(Orders.LIST.size(), oi + 3)):
			var o: Dictionary = Orders.LIST[i]
			out.append({"key": "order:" + String(o.id), "t": String(o.t), "sub": ("reward %s%s" % [G.RD, G.money(o.pay)]) if i == oi else "", "done": i < oi, "check": true,
				"target": Orders.marker(P) if i == oi else null, "kind": "order", "dim": i > oi})
	elif Chapters.done() < Chapters.LIST.size():
		var ch: Dictionary = Chapters.LIST[Chapters.done()]
		if not Chapters.opened():
			out.append({"key": "wait", "t": "Drain the sea to −%s m to open this chapter" % G.fmt_int(ch.sea), "sub": "Now −%s m" % G.fmt_int(Chapters.sea_depth()), "done": false, "check": true, "target": null, "kind": "wait", "bar": clampf(Chapters.sea_depth() / maxf(float(ch.sea), 1), 0, 1)})
		for t in ch.tasks:
			var p := Chapters.progress(t)
			var dn := Chapters.task_done(t)
			var sub := ("%s / %s" % [_num(p[0]), _num(p[1])]) if float(p[1]) > 1 and not dn else ""
			out.append({"key": "task:" + String(t.k), "t": String(t.t), "sub": sub, "done": dn, "check": true,
				"target": Chapters.target(t, P) if Chapters.opened() and not dn else null, "kind": String(t.k), "dim": not Chapters.opened()})
	var main_kind := ""
	for e in out:
		if not e.done and e.kind != "wait":
			main_kind = e.kind
			break
	for l in leads(P, main_kind):
		l["key"] = "lead:" + String(l.t).get_slice(" ", 0) + String(l.t).get_slice(" ", 1)
		l["done"] = false
		l["check"] = false
		out.append(l)
	return out

## which entry gets the waypoint: the one you starred, or (by default) the first unfinished task
static func pin_key(P, es: Array = []) -> String:
	var pk = G.S.get("pin", "")
	if es.is_empty(): es = entries(P)
	if pk is String and pk == "none": return ""
	if pk is String and pk != "":
		for e in es:
			if e.key == pk and not e.done: return pk
	for e in es:
		if e.check and not e.done and e.target != null: return e.key
	for e in es:
		if e.check and not e.done: return e.key
	return ""

static func _num(v) -> String: return G.fmt_int(roundi(float(v)))

static func task_reward() -> float: return roundf(maxf(10.0, G.ref_income() * 60))

## up to two optional detours, nearest and most interesting first
static func leads(P, skip_kind: String) -> Array:
	var c: Array = []
	var S: Dictionary = G.S
	var sx = G.sea_extras
	if skip_kind != "surveyed":
		var k := Regions.nearest(P, true)
		if k != "":
			var r: Dictionary = Regions.all()[k]
			c.append([_dist(P, r.x, r.z) * .6, {"t": "Survey %s" % r.n, "sub": "Unsurveyed lakes · %s away" % _far(_dist(P, r.x, r.z)), "target": [Vector3(float(r.x), -float(r.d) + 8, float(r.z)), String(r.n)], "kind": "lead"}])
	if skip_kind != "chests" and sx:
		var ch = sx.nearest_chest(P)
		if ch and _dist(P, ch[0].x, ch[0].z) < 300:
			c.append([_dist(P, ch[0].x, ch[0].z), {"t": "Treasure chest nearby", "sub": "%s away" % _far(_dist(P, ch[0].x, ch[0].z)), "target": ch, "kind": "lead"}])
	if sx and sx.lookout != Vector3.INF and not S.chests.has(2002) and not S.chests.has(2002.0) and S.jet:
		c.append([_dist(P, sx.lookout.x, sx.lookout.z) * .8, {"t": "A chest on top of Lookout Rock", "sub": "Jump, then press and hold Space again", "target": [sx.lookout + Vector3(0, 3, 0), "Lookout Rock"], "kind": "lead"}])
	if G.rides and skip_kind != "zip" and int(S.get("zipRides", 0)) == 0:
		var z = G.rides.nearest_start(P, "zip")
		if z: c.append([_dist(P, z[0].x, z[0].z) * .5, {"t": "Ride the new zip line", "sub": "The fast way down", "target": z, "kind": "lead"}])
	if G.rides and skip_kind != "slide" and int(S.get("slideRides", 0)) == 0:
		var z = G.rides.nearest_start(P, "slide")
		if z: c.append([_dist(P, z[0].x, z[0].z) * .5, {"t": "Try the cliff slide", "sub": "Lean into the turns", "target": z, "kind": "lead"}])
	if skip_kind != "relic" and sx and int(S.get("sonar", 0)) >= 2:
		var rl = sx.relic_lead(P)
		if rl and _dist(P, rl[0].x, rl[0].z) < 900:
			c.append([_dist(P, rl[0].x, rl[0].z) * 1.2, {"t": "A relic is somewhere close", "sub": "%s away" % _far(_dist(P, rl[0].x, rl[0].z)), "target": rl, "kind": "lead"}])
	# the deep: Atlantis, once a mermaid has told you the way; a sea cave, once you've been told of one (or you're close)
	if S.get("atlHint", false) and not S.get("atlFound", false) and G.atlantis:
		var al: Vector3 = G.atlantis.lead()
		var dd := Vector2(G.wrap_d(al.x - P.x), G.wrap_d(al.z - P.z)).length()
		c.append([dd * .3, {"t": "Find the lost city of Atlantis", "sub": "%s away · %s m down · follow the lamps' glow" % [_far(dd), G.fmt_int(2600)], "target": [al, "Atlantis"], "kind": "lead"}])
	var cv = Caves.nearest_unvisited(P)
	if cv != null:
		var dd := Vector2(G.wrap_d(cv.x - P.x), G.wrap_d(cv.z - P.z)).length()
		if S.get("caveHint", false) or dd < 400:
			c.append([dd * .7, {"t": "A sea cave with treasure", "sub": "%s away · %s m down" % [_far(dd), G.fmt_int(roundi(float(cv.depth)))], "target": [Vector3(cv.x, cv.y + 4, cv.z), "Sea cave"], "kind": "lead"}])
	c.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for e in c:
		if out.size() >= 1: break # (one lead at a time: the notebook is for main goals)
		out.append(e[1])
	return out

static func _dist(P, x, z) -> float: return Vector2(float(x) - P.x, float(z) - P.z).length()
static func _far(d: float) -> String: return "%d m" % roundi(d) if d < 1000 else "%.1f km" % (d / 1000)

## the pinned entry's target (for the on-screen marker)
static var _pt = null
static var _pt_t := -9.0
static func pinned_target(P):
	if absf(G.time - _pt_t) < .4: return _pt # (worked out a couple of times a second, not every frame)
	_pt_t = G.time
	_pt = null
	var e := entries(P)
	var k := pin_key(P, e)
	for x in e:
		if x.key == k: _pt = x.target
	return _pt

## the card: [chapter line, entries..., upgrade line]
static func card(P) -> Dictionary:
	if G.clean: return G.clean.card(P)
	var c := Chapters.cur()
	var ch: Dictionary = Chapters.LIST[c]
	var head := ("Chapter %d · %s" if Chapters.opened() else "Up next: Chapter %d · %s") % [c + 1, ch.n] if Chapters.done() < Chapters.LIST.size() else "The Earth is dry"
	var up := ""
	var pb: Dictionary = G.S.get("pinBuy", {})
	if not pb.is_empty():
		var have: float = float(G.S.gems) if pb.gems else float(G.S.coins)
		var need: float = float(pb.c)
		var cur := ("%s%d / %d" % [G.GM, int(have), int(need)]) if pb.gems else ("%s%s / %s%s" % [G.RD, G.money(minf(have, need)), G.RD, G.money(need)])
		up = "Saving for: %s · %s" % [pb.n, cur] + (" · ready now! (Tab)" if have >= need else " · %d%%" % floori(have / maxf(need, 1e-9) * 100))
	elif Orders.active().is_empty():
		var s := Orders.suggestion()
		if not s.is_empty():
			up = "Next upgrade: %s · %s%s" % [s.n, G.RD, G.money(s.c)] + (" · ready now" if float(s.wait) <= 0 else "")
	var es := entries(P)
	return {"head": head, "entries": es, "up": up, "pin": pin_key(P, es)}
