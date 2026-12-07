class_name CleanWorld
extends Node3D
## Clean the Earth, the world around the trash (clean.gd is the trash itself):
##
##   People    come back to the beach as it gets cleaner: sunbathers on towels, people paddling and
##             swimming, kids with buckets. They wave at the robot, and thank him.
##   The crew  cleanup machines you buy in the Workshop (the Cleanup Crew tab): each works its zones,
##             picking up real pieces from the same finite pool you do (so it never goes on forever),
##             and recycles them for you. The Beach Rakes and Skimmers can be seen at work near you.
##   Rescues   sea turtles tangled in ghost nets, in fixed places from the shallows to the shelf: hold E
##             beside one to cut it free.
##   Wrecks    old ships on the sea floor still leaking their fuel (and one its cargo of chemicals), with
##             a slick spreading on the surface above. Hold E at the leak to pump it into your tank; it
##             counts toward the zone's health, and the slick shrinks as you go.
##   The end   when every zone is restored: the beach fills up, fireworks, and the credits.

# ---------------------------------------------------------------- the crew
const CREW := [
	{"id": "rake", "n": "Beach Rake", "d": "A little tracked robot that sifts the sand with a sieve rake. Works the beach.", "zones": [0], "lift": 1.0, "rate": 8.0, "cost": 25.0, "model": "crew_rake"},
	{"id": "skimmer", "n": "Skimmer", "d": "A small catamaran that scoops floating trash up a conveyor. Works the garbage patch and the shallows.", "zones": [3, 1], "lift": 5.0, "rate": 10.0, "cost": 300.0, "model": "crew_skimmer"},
	{"id": "diver", "n": "Reef Diver", "d": "A small drone that picks line and litter off the coral without touching it. Works the reef and the shallows.", "zones": [2, 1], "lift": 2.0, "rate": 8.0, "cost": 900.0},
	{"id": "crawler", "n": "Shelf Crawler", "d": "A tracked sea-floor robot with a grab. Works the continental shelf, tyres and all.", "zones": [4], "lift": 20.0, "rate": 8.0, "cost": 3000.0},
	{"id": "sub", "n": "Twilight Sub", "d": "A two-person research sub, refitted with a cargo basket. Works the twilight zone.", "zones": [5], "lift": 50.0, "rate": 10.0, "cost": 12000.0},
	{"id": "rov", "n": "Deep ROV", "d": "A remotely operated vehicle on a 6 km tether, built for the dark. Works the midnight zone and the abyss.", "zones": [6, 7], "lift": 60.0, "rate": 12.0, "cost": 45000.0},
	{"id": "lander", "n": "Trench Lander", "d": "A free-falling lander that drops to the trench floor, fills its basket and floats back up. Works the trench.", "zones": [8], "lift": 60.0, "rate": 8.0, "cost": 150000.0},
]
const CREW_MAX := 5
const CREW_SHARE := .6 # the crew's pay, as a share of what you'd get by hand

static func crew_n(id: String) -> int: return int(G.S.get("crew", {}).get(id, 0))
static func crew_cost(c: Dictionary) -> float: return float(c.cost) * pow(2.2, crew_n(c.id))

var acc := {}
var crew_pay_min := 0.0 # (for the HUD) what the crew earned over the last minute
var _pay_log: Array = []

func buy_crew(c: Dictionary) -> bool:
	if crew_n(c.id) >= CREW_MAX: return false
	var cost := crew_cost(c)
	if not G.spend(cost, "crew"): return false
	var cr: Dictionary = G.S.get("crew", {})
	cr[c.id] = crew_n(c.id) + 1
	G.S.crew = cr
	G.sfx.play("buy")
	_sync_crew_nodes()
	return true

func _crew_tick(dt: float) -> void:
	var C: Clean = G.clean
	for c in CREW:
		var n := crew_n(c.id)
		if n <= 0: continue
		var a: float = acc.get(c.id, 0.0) + float(c.rate) * n * dt / 60.0
		var guard := 0
		while a >= 1.0 and guard < 50:
			guard += 1
			a -= 1.0
			var paid := C.crew_take(c.zones, float(c.lift), CREW_SHARE)
			if paid < 0:
				a = 0.0
				break
			_pay_log.append([G.time, paid])
		acc[c.id] = a
	while _pay_log.size() and G.time - float(_pay_log[0][0]) > 60: _pay_log.pop_front()
	var s := 0.0
	for e in _pay_log: s += float(e[1])
	crew_pay_min = s

## the crew you can see: up to three rakes on the beach and three skimmers off it, near the depot
var crew_nodes: Array = [] # [{node, kind, x, z, tx, tz, h}]
func _sync_crew_nodes() -> void:
	var want := {"rake": mini(crew_n("rake"), 3), "skimmer": mini(crew_n("skimmer"), 3)}
	var have := {"rake": 0, "skimmer": 0}
	for cn in crew_nodes: have[cn.kind] += 1
	for k in want:
		for i in range(have[k], want[k]):
			var node := Assets.instance("crew_" + k)
			add_child(node)
			var p := _crew_spot(k, i * 13 + 1)
			crew_nodes.append({"node": node, "kind": k, "x": p.x, "z": p.y, "tx": p.x, "tz": p.y, "h": 0.0, "i": i, "seed": i * 13 + 1})

func _crew_spot(kind: String, s: int) -> Vector2:
	var dp: Vector2 = G.depot.dump_point()
	for t in 60:
		var x := dp.x + (G.hash2(s, t * 3 + 1) - .5) * 260
		var z := dp.y + (G.hash2(s, t * 3 + 2) - .5) * 220
		var g := G.ground_at(x, z)
		if kind == "rake" and g > .4 and g < 2.5 and G.slope_at(x, z) < .25 and not Props.near_depot(x, z): return Vector2(x, z)
		if kind == "skimmer" and g < -3 and g > -40: return Vector2(x, z)
	return dp

func _crew_move(dt: float) -> void:
	for cn in crew_nodes:
		var d := Vector2(cn.tx - cn.x, cn.tz - cn.z)
		if d.length() < 1.5:
			cn.seed += 7
			var p := _crew_spot(cn.kind, cn.seed)
			cn.tx = p.x; cn.tz = p.y
			continue
		var sp := 1.6 if cn.kind == "rake" else 3.0
		var h := atan2(d.x, d.y)
		cn.h = G.ang_lerp(cn.h, h, 1 - exp(-2 * dt))
		cn.x += sin(cn.h) * sp * dt
		cn.z += cos(cn.h) * sp * dt
		var y := G.ground_at(cn.x, cn.z)
		if cn.kind == "skimmer":
			var w := G.surface_at(cn.x, cn.z)
			y = (float(w[0]) if w.size() else 0.0) - .15 + sin(G.time * 1.3 + cn.i) * .08
		var node: Node3D = cn.node
		node.position = Vector3(cn.x, y, cn.z)
		node.rotation = Vector3(0, cn.h, sin(G.time * 1.1 + cn.i) * (.04 if cn.kind == "skimmer" else 0.0))
		if cn.kind == "rake" and randf() < dt * 6:
			G.fx.emit(node.position + Vector3(-sin(cn.h), .1, -cos(cn.h)) * .8, Vector3(randf_range(-.4, .4), .8, randf_range(-.4, .4)), .5, .08, Fx.SAND, -6, 1)

# ---------------------------------------------------------------- people on the beach
const PEOPLE_MAX := 36
const HELLO := ["Thanks, little robot!", "It's so clean!", "Look, a turtle!", "Best beach day ever.", "You're doing great!", "I can see the fish again!", "Hi, robot!", "Is that a recycling robot? Cute.", "We haven't swum here in years.", "Want a sandwich? Oh, right. Robot."]
var people: Array = [] # [{node, kind, arms, x, y, z, yaw, hi, ph}]
var people_on := 0

func _build_people() -> void:
	var dp: Vector2 = G.depot.dump_point()
	var spots: Array = []
	var kinds := ["lie", "stand", "swim", "lie", "stand", "kid", "swim", "stand", "lie", "swim"]
	for t in 1500:
		if spots.size() >= PEOPLE_MAX: break
		var kind: String = kinds[spots.size() % kinds.size()]
		var x := dp.x + (G.hash2(t, 501) - .5) * 280
		var z := dp.y + (G.hash2(t, 502) - .5) * 150
		var g := G.ground_at(x, z)
		var ok := false
		if kind == "swim": ok = g < -.6 and g > -1.4
		else: ok = g > .5 and g < 3.0 and G.slope_at(x, z) < .2 and not Props.near_depot(x, z) and not Fx.on_boardwalk(x, z)
		if not ok: continue
		var far := true
		for s in spots:
			if Vector2(s.x - x, s.z - z).length() < 5: far = false
		if not far: continue
		spots.append({"x": x, "z": z, "kind": kind, "v": int(G.hash2(t, 503) * 1000)})
	for s in spots:
		var root := Node3D.new()
		var arms: Array = []
		var v: int = s.v
		match String(s.kind):
			"lie":
				root.add_child(Assets.instance("person_lie_%d" % (v % 4)))
			"swim":
				root.add_child(Assets.instance("person_swim_%d" % (v % 4)))
			_:
				var body := Assets.instance("person_stand_%d" % (v % 8))
				root.add_child(body)
				for sd in [-1, 1]:
					var arm := Node3D.new()
					arm.position = Vector3(sd * .25, 1.43, 0)
					arm.add_child(Assets.instance("person_arm_%d" % (v % 8 % 4)))
					root.add_child(arm)
					arms.append(arm)
				if s.kind == "kid":
					root.scale = Vector3.ONE * .62
					var b := Assets.instance("person_bucket")
					b.position = Vector3(.35, 0, .3)
					b.scale = Vector3.ONE / .62
					root.add_child(b)
		var y := G.ground_at(s.x, s.z)
		if s.kind == "swim": y = -.05
		root.position = Vector3(s.x, y, s.z)
		root.rotation.y = G.hash2(v, 7) * TAU
		root.visible = false
		add_child(root)
		people.append({"node": root, "kind": s.kind, "arms": arms, "x": s.x, "y": y, "z": s.z, "yaw": root.rotation.y, "hi": false, "ph": G.hash2(v, 9) * 9})

func _people(dt: float, P: Player) -> void:
	var C: Clean = G.clean
	var h := (C.health(0) + C.health(1)) * .5
	var want := PEOPLE_MAX if G.S.get("won", false) else roundi(PEOPLE_MAX * clampf((h - .2) / .75, 0, 1))
	want = mini(want, people.size())
	if want != people_on:
		for i in people.size():
			var on := i < want
			var nd: Node3D = people[i].node
			if on and not nd.visible:
				nd.visible = true
				for q in 10: G.fx.emit(nd.position + Vector3(0, 1, 0), Vector3(randf_range(-1, 1), 1 + randf(), randf_range(-1, 1)), .8, .14, Fx.GOLD, -4, 1)
			nd.visible = on
		if want > people_on and people_on > 0: G.say("More people are coming back to the beach.", 4)
		people_on = want
	var t := G.time
	for i in people_on:
		var p: Dictionary = people[i]
		var nd: Node3D = p.node
		var d := Vector2(P.x - p.x, P.z - p.z).length()
		if d > 140: continue
		match String(p.kind):
			"swim":
				nd.position.y = p.y + sin(t * 1.4 + p.ph) * .08
				nd.rotation.y = p.yaw + sin(t * .3 + p.ph) * .4
			"lie": pass
			_:
				var near := d < 9
				var yaw: float = p.yaw
				if near: yaw = atan2(P.x - p.x, P.z - p.z)
				nd.rotation.y = G.ang_lerp(nd.rotation.y, yaw, 1 - exp(-3 * dt))
				if p.kind == "kid": nd.position.y = p.y + absf(sin(t * 3 + p.ph)) * .12
				var arms: Array = p.arms
				if arms.size() == 2:
					arms[0].rotation = Vector3(sin(t * 1.2 + p.ph) * .08, 0, -.08)
					if near: arms[1].rotation = Vector3(0, 0, 2.6 + sin(t * 9 + p.ph) * .35) # waving
					else: arms[1].rotation = Vector3(-sin(t * 1.2 + p.ph) * .08, 0, .08)
		if d < 4.5 and not p.hi:
			p.hi = true
			G.popup(HELLO[(i * 7 + int(p.ph * 10)) % HELLO.size()])

# ---------------------------------------------------------------- rescues
const RESCUE_PLAN := [[1, 2], [2, 3], [3, 2], [4, 3]] # [zone, how many]
var rescues: Array = [] # [{id, pos, node, body, flips, net, zi, free_t}]
var cut_t := 0.0
var cut_id := ""

func _build_rescues() -> void:
	var C: Clean = G.clean
	for pl in RESCUE_PLAN:
		var zi: int = pl[0]
		var cells: PackedInt32Array = C.zone_cells[zi]
		if cells.is_empty(): continue
		for r in int(pl[1]):
			var id := "turtle:%d:%d" % [zi, r]
			var k := Clean.unpack(cells[int(G.hash2(zi * 17 + r, 31) * cells.size()) % cells.size()])
			var x := (k.x + .5) * Clean.TC
			var z := (k.y + .5) * Clean.TC
			var g := G.ground_at(x, z)
			var y := g + 1.3
			if zi == 3:
				var w := G.surface_at(x, z)
				y = (float(w[0]) if w.size() else 0.0) - .5
			var root := Node3D.new()
			root.position = Vector3(x, y, z)
			root.rotation.y = G.hash2(zi, r) * TAU
			add_child(root)
			var body := Node3D.new()
			root.add_child(body)
			body.add_child(Assets.instance("turtle_body"))
			var fl := []
			for s in [-1, 1]:
				for fwd in [1, -1]:
					var f := Node3D.new()
					f.position = Vector3(s * .42, .04, .3 * fwd)
					body.add_child(f)
					var fm := Assets.instance("turtle_fin_f" if fwd > 0 else "turtle_fin_b")
					fm.scale.x = s
					fm.rotation.y = s * (.4 if fwd > 0 else .9)
					f.add_child(fm)
					fl.append([f, s, fwd])
			var net := Node3D.new()
			net.add_child(Assets.instance("trash_net"))
			net.scale = Vector3(.85, .6, .85)
			net.position = Vector3(0, -.3, 0)
			root.add_child(net)
			var done: bool = G.S.get("cleanFreed", []).has(id)
			root.visible = not done
			rescues.append({"id": id, "pos": Vector3(x, y, z), "node": root, "body": body, "flips": fl, "net": net, "zi": zi, "free_t": -1.0, "done": done})

func _rescue_tick(dt: float, P: Player) -> void:
	var t := G.time
	var near_one = null
	for r in rescues:
		var nd: Node3D = r.node
		if r.done and r.free_t < 0: continue
		var d := Vector3(P.x - r.pos.x, P.y + .5 - r.pos.y, P.z - r.pos.z).length()
		if d > 160: continue
		if r.free_t >= 0: # swimming off, free
			r.free_t += dt
			nd.position += Vector3(sin(nd.rotation.y), .25, cos(nd.rotation.y)) * 3.0 * dt
			for f in r.flips: f[0].rotation = Vector3(0, sin(t * 6) * .5 * f[2], sin(t * 6 + (0.0 if f[2] > 0 else 1.5)) * .7 * f[1])
			if r.free_t > 6:
				nd.visible = false
				r.free_t = -1.0
			continue
		# struggling in the net
		var body: Node3D = r.body
		body.rotation = Vector3(sin(t * 2.3) * .12, sin(t * 1.1) * .2, sin(t * 3.1) * .1)
		for f in r.flips: f[0].rotation = Vector3(0, sin(t * 7 + f[1]) * .25 * f[2], sin(t * 7) * .35 * f[1])
		if d < 3.6: near_one = r
	if near_one == null:
		cut_t = 0.0
		return
	if G.key(KEY_E) and not G.menu_open:
		cut_t += dt
		if randf() < dt * 8: G.sfx.play_at("click", .5, 1.4 + randf() * .4)
		if cut_t >= 1.6: _free(near_one)
	else: cut_t = 0.0

func _free(r: Dictionary) -> void:
	cut_t = 0.0
	r.done = true
	r.free_t = 0.0
	(r.net as Node3D).visible = false
	var freed: Array = G.S.get("cleanFreed", [])
	freed.append(r.id)
	G.S.cleanFreed = freed
	var pay := 15.0 * pow(2.5, int(r.zi))
	G.earn(pay, "rescues", "rescue:" + String(r.id))
	G.S.gems = int(G.S.gems) + 1
	G.sfx.fanfare(false)
	G.main.ui.reward(2, "You cut a sea turtle free!", "+%s%s · +%s1" % [G.RD, G.money(pay), G.GM])
	for q in 20: G.fx.emit(r.pos + Vector3(0, .5, 0), Vector3(randf_range(-2, 2), 1 + randf() * 2, randf_range(-2, 2)), 1.0, .16, Fx.BUBBLE, 1.0, 1.0)
	G.clean.fact("rescue")

func rescue_hint(P) -> String:
	for r in rescues:
		if r.done: continue
		if Vector3(P.x - r.pos.x, P.y + .5 - r.pos.y, P.z - r.pos.z).length() < 3.6:
			return ("Cutting the net… keep holding E" if cut_t > 0 else "A sea turtle, tangled in a ghost net! Hold E to cut it free")
	return ""

# ---------------------------------------------------------------- leaking wrecks
## [id, model, zone, depth range, kg in it, leak (local), colour, what's leaking, what it was]
const WRECKS := [
	{"id": "tanker1", "model": "wreck_tanker", "zi": 4, "d": [60.0, 180.0], "kg": 300.0, "leak": Vector3(6, 4.5, 5.6), "col": [.04, .035, .03], "what": "fuel oil", "ws": "fuel oil", "sn": "The tanker", "n": "a coastal tanker, sunk in a storm"},
	{"id": "freighter", "model": "wreck_freighter", "zi": 5, "d": [250.0, 900.0], "kg": 800.0, "leak": Vector3(10, 3.5, 6.2), "col": [.55, .7, .12], "what": "chemicals from its cargo of drums", "ws": "chemicals", "sn": "The cargo ship", "n": "a cargo ship, her holds full of corroding drums"},
	{"id": "tanker2", "model": "wreck_tanker", "zi": 6, "d": [1100.0, 3500.0], "kg": 2000.0, "leak": Vector3(6, 4.5, 5.6), "col": [.04, .035, .03], "what": "fuel oil", "ws": "fuel oil", "sn": "The wartime tanker", "n": "a wartime tanker, torpedoed"},
]
const WRECK_HARM := .12 # each wreck is worth this share of its zone's harm, on top of the trash
var wrecks: Array = [] # [{w, pos, leak, node, slick, zi}]
var pump_t := 0.0

## where each wreck lies: the nearest spot to the depot in its depth band (the same every game)
static func wreck_spots() -> Array:
	var out: Array = []
	var dp := Vector2(6.0, G.EZ(30))
	for w in WRECKS:
		# the flattest spot it can find near the depot (a ship needs somewhere to lie)
		var best := Vector2.ZERO
		var bs := 1e18
		var minr: float = 300.0 if int(w.zi) == 4 else 600.0
		for ci in range(-64, 64):
			for cj in range(-64, 64):
				var x := (ci + .5) * 48.0
				var z := (cj + .5) * 48.0
				var r := Vector2(x, z).distance_to(dp)
				if r < minr: continue
				var d := -G.ground_at(x, z)
				if d < w.d[0] or d > w.d[1]: continue
				var sc := r / 1000.0 + G.slope_at(x, z) * 3.0
				if sc < bs:
					bs = sc
					best = Vector2(x, z)
		out.append(best)
	return out

func _build_wrecks(spots: Array) -> void:
	for i in WRECKS.size():
		var w: Dictionary = WRECKS[i]
		var s: Vector2 = spots[i]
		var g := G.ground_at(s.x, s.y)
		var root := Node3D.new()
		root.position = Vector3(s.x, g - 1.2, s.y)
		root.rotation = Vector3(.03, G.hash2(i, 41) * TAU, .12)
		root.add_child(Assets.instance(String(w.model)))
		add_child(root)
		var yaw := root.rotation.y
		var L := 60.0 if w.model == "wreck_tanker" else 70.0
		# colliders: the hull as boxes along its length
		for k in 7:
			var t := (k / 6.0 - .5) * L * .9
			G.add_col({"x": s.x + cos(yaw) * t, "z": s.y - sin(yaw) * t, "r": 5.5, "y0": g - 2, "top": g + 6.0}, G.col_static)
		var leak := root.transform * (w.leak as Vector3)
		var ws := G.surface_at(s.x, s.y)
		var sea_y: float = float(ws[0]) if ws.size() else 0.0
		var sl := Assets.instance("oil_patch")
		sl.position = Vector3(s.x, sea_y + .03, s.y)
		add_child(sl)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(w.col[0], w.col[1], w.col[2], .82)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = .15
		mat.metallic = .4
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_set_mat(sl, mat)
		wrecks.append({"w": w, "pos": Vector3(s.x, g, s.y), "leak": leak, "node": root, "slick": sl, "zi": int(w.zi), "sea": sea_y})
	_update_slicks()

func _set_mat(n: Node, m: Material) -> void:
	if n is MeshInstance3D: (n as MeshInstance3D).material_override = m
	for c in n.get_children(): _set_mat(c, m)

func pumped(id: String) -> float: return float(G.S.get("cleanSpill", {}).get(id, 0.0))
func left_kg(w: Dictionary) -> float: return maxf(0.0, float(w.kg) - pumped(String(w.id)))

func _update_slicks() -> void:
	for wr in wrecks:
		var f := left_kg(wr.w) / float(wr.w.kg)
		var sl: Node3D = wr.slick
		sl.visible = f > .01
		sl.scale = Vector3(1, 1, 1) * (8.0 + 32.0 * f)

func _wreck_tick(dt: float, P: Player) -> void:
	var near = null
	for wr in wrecks:
		var w: Dictionary = wr.w
		if left_kg(w) <= 0: continue
		var lk: Vector3 = wr.leak
		var dh := Vector2(P.x - lk.x, P.z - lk.z).length()
		var d := dh if absf(P.y + .5 - lk.y) < 7 else 99.0
		# the plume: blobs rising from the gash (seen from nearby), and sheen on the surface above
		if dh < 180 and randf() < dt * 10:
			G.fx.emit(lk + Vector3(randf_range(-1, 1), randf_range(-.5, .5), randf_range(-1, 1)), Vector3(randf_range(-.2, .2), 1.6 + randf(), randf_range(-.2, .2)), 6.0, .35 + randf() * .3, w.col, .2, .3)
		if d < 7.0: near = wr
	if near == null:
		pump_t = 0.0
		return
	if G.key(KEY_E) and not G.menu_open:
		var room := G.cap() - float(G.S.carry)
		if room <= 1e-6:
			if pump_t >= 0: G.say("Your tank's full. Take it back to the depot to recycle it, then come back for the rest.", 4)
			pump_t = -1.0
			return
		var w: Dictionary = near.w
		var rate := maxf(5.0, G.fill_rate())
		var a := minf(minf(rate * dt, room), left_kg(w))
		G.S.carry = float(G.S.carry) + a
		G.S.cleanPay = float(G.S.get("cleanPay", 0.0)) + a * .8 * (1 + (-float(near.pos.y)) / 40.0)
		var sp: Dictionary = G.S.get("cleanSpill", {})
		sp[w.id] = pumped(String(w.id)) + a
		G.S.cleanSpill = sp
		G.clean.spill_progress(int(near.zi), a / float(w.kg) * G.clean.spill_harm(int(near.zi)))
		pump_t += dt
		if randf() < dt * 6: G.sfx.play_at("scoop", .5, .6 + randf() * .2)
		if randf() < dt * 20: G.fx.emit(near.leak, (Vector3(P.x, P.y + .6, P.z) - near.leak) * 2.0, .5, .2, w.col, 0, .5)
		_update_slicks()
		if left_kg(w) <= 0:
			var pay := 40.0 * pow(4.0, near.zi - 3)
			G.earn(pay, "wrecks", "wreck:" + String(w.id))
			G.S.gems = int(G.S.gems) + 3
			G.main.ui.reward(3, "Wreck emptied and sealed!", "No more %s leaking from %s. +%s%s · +%s3" % [w.what, w.n, G.RD, G.money(pay), G.GM])
			G.clean.fact("wreck")
	else: pump_t = 0.0

func wreck_hint(P) -> String:
	for wr in wrecks:
		var w: Dictionary = wr.w
		if left_kg(w) <= 0: continue
		var lk: Vector3 = wr.leak
		if Vector2(P.x - lk.x, P.z - lk.z).length() < 7.0 and absf(P.y + .5 - lk.y) < 7:
			return "%s is leaking %s · hold E to pump it out (%s left)" % [w.sn, w.ws, Clean.kg_txt(left_kg(w))]
	return ""

# ---------------------------------------------------------------- Notebook leads
func leads(P) -> Array:
	var out: Array = []
	var best = null
	var bd := 700.0
	for r in rescues:
		if r.done: continue
		var d := Vector2(P.x - r.pos.x, P.z - r.pos.z).length()
		if d < bd:
			bd = d
			best = r
	if best != null:
		out.append({"key": "lead:rescue", "t": "A sea turtle is tangled in a net", "sub": Notebook._far(bd) + " away", "done": false, "check": false, "target": [best.pos + Vector3(0, 1.5, 0), "Turtle"], "kind": "lead"})
	var C: Clean = G.clean
	var cz := C.current_zone()
	for wr in wrecks:
		if left_kg(wr.w) <= 0: continue
		var d := Vector2(P.x - wr.pos.x, P.z - wr.pos.z).length()
		if d > 1500 and absi(int(wr.zi) - cz) > 1: continue
		out.append({"key": "lead:" + String(wr.w.id), "t": "A wreck is leaking " + String(wr.w.ws), "sub": "%s down · %s away" % [G.fmt_int(roundi(-float(wr.pos.y))), Notebook._far(d)], "done": false, "check": false, "target": [wr.leak + Vector3(0, 2, 0), "Leak"], "kind": "lead"})
		break
	return out

# ---------------------------------------------------------------- the end
func finale() -> void:
	if G.S.get("won", false): return
	G.S.won = true
	G.sfx.ending_theme(true)
	G.say("Every zone of the ocean is restored. Look who's come back.", 8)
	var tw := get_tree().create_timer(6.0)
	tw.timeout.connect(func():
		G.state = "end"
		G.main.ui.show_ending(true))

## after a load or a new world: everything back in step with the save
func refresh() -> void:
	var freed: Array = G.S.get("cleanFreed", [])
	for r in rescues:
		r.done = freed.has(r.id)
		r.free_t = -1.0
		(r.node as Node3D).visible = not r.done
		(r.net as Node3D).visible = true
		(r.node as Node3D).position = r.pos
	for p in people: p.hi = false
	people_on = -1
	_update_slicks()
	for cn in crew_nodes: (cn.node as Node3D).queue_free()
	crew_nodes.clear()
	_sync_crew_nodes()

# ----------------------------------------------------------------
func setup(wreck_spots_: Array) -> void:
	_build_people()
	_build_rescues()
	_build_wrecks(wreck_spots_)
	_sync_crew_nodes()

func _process(dt: float) -> void:
	var P: Player = G.player
	if P == null or G.clean == null: return
	_people(dt, P)
	_crew_move(dt)
	if G.state == "play" and not G.main.ui.paused:
		_crew_tick(dt)
		_rescue_tick(dt, P)
		_wreck_tick(dt, P)
