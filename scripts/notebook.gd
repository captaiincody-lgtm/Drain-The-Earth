class_name Notebook
## The Field Notebook: the card on the left of the HUD. It shows the chapter you're in, one
## recommended project (the next commissioning task, or a starter work order), two optional leads
## (things worth a detour nearby), and the next upgrade worth buying. N cycles which one is pinned:
## the pinned one gets a marker on screen that stays while you explore.

## the three entries: [{t, sub, target (or null), kind}] (recommended first)
static func entries(P) -> Array:
	var out: Array = []
	var o := Orders.active()
	if not o.is_empty():
		out.append({"t": String(o.t), "sub": "Starter order %d of %d · reward %s%s" % [Orders.idx() + 1, Orders.LIST.size(), G.RD, G.money(o.pay)], "target": Orders.marker(P), "kind": "order"})
	else:
		var t := Chapters.next_task()
		if not t.is_empty():
			var p := Chapters.progress(t)
			var sub := "%s / %s" % [_num(p[0]), _num(p[1])] if float(p[1]) > 1 else "Commissioning task"
			out.append({"t": String(t.t), "sub": sub + " · reward %s%s + a gem" % [G.RD, G.money(task_reward())], "target": Chapters.target(t, P), "kind": String(t.k)})
		else:
			var w := Chapters.waiting_text()
			if w != "": out.append({"t": w, "sub": "Meanwhile: clear trapped lakes, dive for treasure, explore", "target": null, "kind": "wait"})
	var main_kind: String = out[0].kind if out.size() else ""
	out.append_array(leads(P, main_kind))
	return out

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
	c.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	for e in c:
		if out.size() >= 2: break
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
	var pin := int(G.S.get("pin", 0))
	if pin < 0: return null
	var e := entries(P)
	if pin < e.size(): _pt = e[pin].target
	return _pt

## the card: [chapter line, entries..., upgrade line]
static func card(P) -> Dictionary:
	var c := Chapters.cur()
	var ch: Dictionary = Chapters.LIST[c]
	var head := ("Chapter %d · %s" if Chapters.opened() else "Up next: Chapter %d · %s") % [c + 1, ch.n] if Chapters.done() < Chapters.LIST.size() else "The Earth is dry"
	var up := ""
	var pb: Dictionary = G.S.get("pinBuy", {})
	if not pb.is_empty():
		var have: float = float(G.S.gems) if pb.gems else float(G.S.coins)
		var need: float = float(pb.c)
		var cur := ("%d/%d gems" % [int(have), int(need)]) if pb.gems else ("%s%s / %s%s" % [G.RD, G.money(minf(have, need)), G.RD, G.money(need)])
		up = "Saving for: %s · %s" % [pb.n, cur] + (" · ready now! (Tab)" if have >= need else " · %d%%" % floori(have / maxf(need, 1e-9) * 100))
	elif Orders.active().is_empty():
		var s := Orders.suggestion()
		if not s.is_empty():
			up = "Next upgrade: %s · %s%s · %s" % [s.n, G.RD, G.money(s.c), s.line] + (" · ready now" if float(s.wait) <= 0 else "")
	return {"head": head, "entries": entries(P), "up": up, "pin": int(G.S.get("pin", 0))}
