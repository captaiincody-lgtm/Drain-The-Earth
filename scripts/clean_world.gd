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
## [kind, zone, how many]: turtles in ghost nets on the sea floor, gulls in six-pack rings and seals
## with net round their necks on the beach, dolphins caught in nets at the surface
const RESCUE_PLAN := [["turtle", 1, 2], ["turtle", 2, 3], ["turtle", 3, 2], ["turtle", 4, 3],
	["gull", 0, 3], ["seal", 0, 3], ["dolphin", 3, 1], ["dolphin", 4, 1]]
const RESCUE_NAMES := {"turtle": "A sea turtle, tangled in a ghost net", "gull": "A gull with six-pack rings round its neck", "seal": "A seal with a loop of net cutting into its neck", "dolphin": "A dolphin caught in a drifting net"}
const RESCUE_LEAD := {"turtle": "A sea turtle is tangled in a net", "gull": "A gull is caught in plastic rings", "seal": "A seal is caught in a net", "dolphin": "A dolphin is caught in a net"}
var rescues: Array = [] # [{id, kind, pos, node, body, flips, net, zi, free_t, done}]
var cut_t := 0.0

func _rescue_spot(kind: String, zi: int, r: int) -> Vector3:
	var C: Clean = G.clean
	var cells: PackedInt32Array = C.zone_cells[zi]
	for t in 40:
		var k := Clean.unpack(cells[int(G.hash2(zi * 17 + r * 5 + t * 101, 31 + absi(kind.hash()) % 997) * cells.size()) % cells.size()])
		var x := (k.x + .5) * Clean.TC
		var z := (k.y + .5) * Clean.TC
		var g := G.ground_at(x, z)
		var w := G.surface_at(x, z)
		var sea: float = float(w[0]) if w.size() else 0.0
		match kind:
			"turtle": if zi != 3: return Vector3(x, g + 1.3, z)
			"dolphin": if sea - g > 6: return Vector3(x, sea - .4, z)
			_: # on the sand, near the water's edge
				for q in 12:
					var x2 := x + (G.hash2(t, q) - .5) * 44
					var z2 := z + (G.hash2(q, t + 3) - .5) * 44
					var g2 := G.ground_at(x2, z2)
					if g2 > .4 and g2 < 1.6 and G.slope_at(x2, z2) < .3 and not Props.near_depot(x2, z2): return Vector3(x2, g2, z2)
		if kind == "turtle" and zi == 3: return Vector3(x, sea - .5, z)
	return Vector3.INF

func _build_rescues() -> void:
	var C: Clean = G.clean
	var freed: Array = G.S.get("cleanFreed", [])
	for pl in RESCUE_PLAN:
		var kind: String = pl[0]
		var zi: int = pl[1]
		if C.zone_cells[zi].is_empty(): continue
		for r in int(pl[2]):
			var id := ("turtle:%d:%d" if kind == "turtle" else kind + ":%d:%d") % [zi, r]
			var pos := _rescue_spot(kind, zi, r)
			if pos == Vector3.INF: continue
			var root := Node3D.new()
			root.position = pos
			root.rotation.y = G.hash2(zi + kind.length(), r) * TAU
			add_child(root)
			var body := Node3D.new()
			root.add_child(body)
			var fl := []
			var net := Node3D.new()
			match kind:
				"turtle":
					body.add_child(Assets.instance("turtle_body"))
					for sd in [-1, 1]:
						for fwd in [1, -1]:
							var f := Node3D.new()
							f.position = Vector3(sd * .42, .04, .3 * fwd)
							body.add_child(f)
							var fm := Assets.instance("turtle_fin_f" if fwd > 0 else "turtle_fin_b")
							fm.scale.x = sd
							fm.rotation.y = sd * (.4 if fwd > 0 else .9)
							f.add_child(fm)
							fl.append([f, sd, fwd])
					net.add_child(Assets.instance("trash_net"))
					net.scale = Vector3(.85, .6, .85)
					net.position = Vector3(0, -.3, 0)
				"gull":
					body.add_child(Assets.instance("gull_body"))
					var head := Node3D.new()
					head.position = Vector3(0, .4, .26)
					head.add_child(Assets.instance("gull_head"))
					body.add_child(head)
					for sd in [-1, 1]:
						var wg := Node3D.new()
						wg.position = Vector3(sd * .1, .32, 0)
						var wm := Assets.instance("gull_wing")
						wm.scale.x = sd
						wg.add_child(wm)
						body.add_child(wg)
						fl.append([wg, sd, 0])
					net.add_child(Assets.instance("trash_rings"))
					net.position = Vector3(0, .42, .2)
					net.rotation.x = 1.2
					net.scale = Vector3.ONE * 1.3
				"seal":
					body.add_child(Assets.instance("seal"))
					net.add_child(Assets.instance("trash_line"))
					net.position = Vector3(0, .5, .62)
					net.rotation.x = 1.3
					net.scale = Vector3.ONE * 1.4
				"dolphin":
					var dm := MeshInstance3D.new()
					dm.mesh = Life._fish_mesh("dolphin", true)
					var mat := StandardMaterial3D.new()
					mat.vertex_color_use_as_albedo = true
					mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					dm.material_override = mat
					body.add_child(dm)
					net.add_child(Assets.instance("trash_net"))
					net.scale = Vector3(1.2, .7, 1.6)
					net.position = Vector3(0, -.5, 0)
			root.add_child(net)
			var done := freed.has(id)
			root.visible = not done
			rescues.append({"id": id, "kind": kind, "pos": pos, "node": root, "body": body, "flips": fl, "net": net, "zi": zi, "free_t": -1.0, "done": done})

func _rescue_tick(dt: float, P: Player) -> void:
	var t := G.time
	var near_one = null
	for r in rescues:
		var nd: Node3D = r.node
		if r.done and r.free_t < 0: continue
		var d := Vector3(P.x - r.pos.x, P.y + .5 - r.pos.y, P.z - r.pos.z).length()
		if d > 160: continue
		var body: Node3D = r.body
		if r.free_t >= 0: # off it goes, free
			r.free_t += dt
			var fwd := Vector3(sin(nd.rotation.y), 0, cos(nd.rotation.y))
			match String(r.kind):
				"gull":
					nd.position += (fwd * 5.0 + Vector3(0, 3.0, 0)) * dt
					for f in r.flips: f[0].rotation.z = sin(t * 14) * .8 * f[1]
				"seal":
					nd.position += fwd * 1.4 * dt
					nd.position.y = G.ground_at(nd.position.x, nd.position.z) + absf(sin(t * 4)) * .08
					var w := G.surface_at(nd.position.x, nd.position.z)
					if w.size() and float(w[0]) > nd.position.y + .3: nd.position.y = float(w[0]) - .3
				"dolphin":
					nd.position += fwd * 8.0 * dt
					nd.position.y = r.pos.y + sin(r.free_t * 3) * 1.2
					body.rotation.x = -cos(r.free_t * 3) * .5
				_:
					nd.position += (fwd * 3.0 + Vector3(0, .75, 0)) * dt
					for f in r.flips: f[0].rotation = Vector3(0, sin(t * 6) * .5 * f[2], sin(t * 6 + (0.0 if f[2] > 0 else 1.5)) * .7 * f[1])
			if r.free_t > 7:
				nd.visible = false
				r.free_t = -1.0
			continue
		# struggling
		match String(r.kind):
			"gull":
				body.rotation = Vector3(sin(t * 3.1) * .15, sin(t * .9) * .4, sin(t * 2.3) * .1)
				for f in r.flips: f[0].rotation.z = (.3 + sin(t * 11) * .5) * f[1] if fmod(t, 3.0) < 1.0 else .1 * f[1]
			"seal":
				body.rotation = Vector3(sin(t * 1.3) * .08, sin(t * .7) * .25, 0)
			"dolphin":
				body.rotation = Vector3(sin(t * 2.0) * .15, sin(t * 1.3) * .3, sin(t * 2.7) * .2)
				nd.position.y = r.pos.y + sin(t * 1.7) * .15
			_:
				body.rotation = Vector3(sin(t * 2.3) * .12, sin(t * 1.1) * .2, sin(t * 3.1) * .1)
				for f in r.flips: f[0].rotation = Vector3(0, sin(t * 7 + f[1]) * .25 * f[2], sin(t * 7) * .35 * f[1])
		if d < (4.5 if r.kind == "dolphin" else 3.6): near_one = r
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
	var what := {"turtle": "a sea turtle", "gull": "a gull", "seal": "a seal", "dolphin": "a dolphin"}
	G.main.ui.reward(2, "You cut %s free!" % what[r.kind], "+%s%s · +%s1" % [G.RD, G.money(pay), G.GM])
	G.sfx.fanfare(false)
	for q in 20: G.fx.emit(r.pos + Vector3(0, .5, 0), Vector3(randf_range(-2, 2), 1 + randf() * 2, randf_range(-2, 2)), 1.0, .16, Fx.BUBBLE if r.kind in ["turtle", "dolphin"] else Fx.GOLD, 1.0 if r.kind in ["turtle", "dolphin"] else -4.0, 1.0)
	G.clean.fact("rescue" if r.kind == "turtle" else "rescue:" + String(r.kind))

func rescue_hint(P) -> String:
	for r in rescues:
		if r.done: continue
		if Vector3(P.x - r.pos.x, P.y + .5 - r.pos.y, P.z - r.pos.z).length() < (4.5 if r.kind == "dolphin" else 3.6):
			return ("Cutting it free… keep holding E" if cut_t > 0 else RESCUE_NAMES[r.kind] + "! Hold E to cut it free")
	return ""

# ---------------------------------------------------------------- leaking wrecks
## Each wreck leaks from a gash in its hull, with a plume rising and a slick spreading on the surface.
## Hold E at the leak to fit a hot tap (the way it's really done: a valve drilled into the hull); a
## hose runs up from it to a recovery barge on the surface, which pumps it out on its own, and the
## fluid goes into its own tank by the depot (oil black, chemicals green), sold as it comes in.
const WRECKS := [
	{"id": "tanker1", "model": "wreck_tanker", "zi": 4, "d": [60.0, 180.0], "kg": 3000.0, "leak": Vector3(6, 4.5, 5.6), "col": [.04, .035, .03], "what": "fuel oil", "ws": "fuel oil", "sn": "The tanker", "n": "a coastal tanker, sunk in a storm"},
	{"id": "freighter", "model": "wreck_freighter", "zi": 5, "d": [250.0, 900.0], "kg": 8000.0, "leak": Vector3(10, 3.5, 6.2), "col": [.55, .7, .12], "what": "chemicals from its cargo of drums", "ws": "chemicals", "sn": "The cargo ship", "n": "a cargo ship, her holds full of corroding drums"},
	{"id": "tanker2", "model": "wreck_tanker", "zi": 6, "d": [1100.0, 3500.0], "kg": 20000.0, "leak": Vector3(6, 4.5, 5.6), "col": [.04, .035, .03], "what": "fuel oil", "ws": "fuel oil", "sn": "The wartime tanker", "n": "a wartime tanker, torpedoed"},
]
const WRECK_HARM := .12 # each wreck is worth this share of its zone's harm, on top of the trash
const PUMP_SECS := 150.0 # a tapped wreck is pumped dry in about this long
var wrecks: Array = [] # [{w, pos, leak, node, slick, zi, sea, hose, barge, tank}]
var tap_t := 0.0

## where each wreck lies: the flattest spot near the depot in its depth band (the same every game)
static func wreck_spots() -> Array:
	var out: Array = []
	var dp := Vector2(6.0, G.EZ(30))
	for w in WRECKS:
		var best := Vector2.ZERO
		var bs := 1e18
		var minr: float = 300.0 if int(w.zi) == 4 else 600.0
		for ci in range(-64, 64):
			for cj in range(-64, 64):
				var x := (ci + .5) * 48.0
				var z := (cj + .5) * 48.0
				var r := Vector2(x, z).distance_to(dp)
				if r < minr: continue
				var d := -G.base_at(x, z)
				if d < w.d[0] or d > w.d[1]: continue
				var sc := r / 1000.0 + Vector2(G.base_at(x + 12, z) - G.base_at(x - 12, z), G.base_at(x, z + 12) - G.base_at(x, z - 12)).length() / 24.0 * 3.0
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
		for k in 7:
			var t := (k / 6.0 - .5) * L * .9
			G.add_col({"x": s.x + cos(yaw) * t, "z": s.y - sin(yaw) * t, "r": 5.5, "y0": g - 2, "top": g + 6.0}, G.col_static)
		var leak := root.transform * (w.leak as Vector3)
		var ws := G.surface_at(s.x, s.y)
		var sea_y: float = float(ws[0]) if ws.size() else 0.0
		var sl := Assets.instance("oil_patch")
		sl.position = Vector3(s.x, sea_y + .03, s.y)
		add_child(sl)
		_set_mat(sl, _fluid_mat(w.col, .82))
		# the recovery barge (once tapped) floats over the leak, the hose between them
		var barge := Node3D.new()
		barge.add_child(Assets.instance("recovery_barge"))
		barge.position = Vector3(leak.x + 6, sea_y - .1, leak.z)
		barge.visible = false
		add_child(barge)
		var hose := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = .18
		cyl.bottom_radius = .18
		cyl.height = 1.0
		cyl.radial_segments = 8
		hose.mesh = cyl
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color("ff8a1f")
		hose.material_override = hm
		var top := barge.position + Vector3(-1.6, .4, 1.2)
		hose.position = (leak + top) * .5
		hose.look_at_from_position(hose.position, top, Vector3.RIGHT if absf((top - leak).normalized().y) > .99 else Vector3.UP)
		hose.rotate_object_local(Vector3.RIGHT, PI / 2)
		hose.scale = Vector3(1, (top - leak).length(), 1)
		hose.visible = false
		add_child(hose)
		wrecks.append({"w": w, "pos": Vector3(s.x, g, s.y), "leak": leak, "node": root, "slick": sl, "zi": int(w.zi), "sea": sea_y, "hose": hose, "barge": barge})
	_build_tanks()
	_update_slicks()

func _fluid_mat(col: Array, a: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col[0], col[1], col[2], a)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = .15
	mat.metallic = .4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _set_mat(n: Node, m: Material) -> void:
	if n is MeshInstance3D: (n as MeshInstance3D).material_override = m
	for c in n.get_children(): _set_mat(c, m)

## the recovery tanks by the depot: one per wreck, glass, filling with what came out of it
var tanks: Array = [] # [fluid MeshInstance3D, height]
func _build_tanks() -> void:
	var dp: Vector2 = G.depot.dump_point()
	var spot := dp + Vector2(16, -4)
	for t in 80:
		var x := dp.x + (G.hash2(t, 71) - .5) * 60
		var z := dp.y + (G.hash2(t, 72) - .5) * 40
		var g := G.ground_at(x, z)
		if g > .8 and g < 4 and G.slope_at(x, z) < .12 and Vector2(x, z).distance_to(dp) > 12 and not Props.near_depot(x, z) and not Fx.on_boardwalk(x, z):
			spot = Vector2(x, z)
			break
	var gy := G.ground_at(spot.x, spot.y)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.8, .95, 1, .22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = .05
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("6c7785")
	for i in WRECKS.size():
		var w: Dictionary = WRECKS[i]
		var base := Vector3(spot.x + (i - 1) * 3.4, gy, spot.y)
		var H := 3.6
		var shell := MeshInstance3D.new()
		var c1 := CylinderMesh.new()
		c1.top_radius = 1.3; c1.bottom_radius = 1.3; c1.height = H
		shell.mesh = c1
		shell.material_override = glass
		shell.position = base + Vector3(0, H * .5 + .3, 0)
		add_child(shell)
		for yy in [.15, H + .4]:
			var ring := MeshInstance3D.new()
			var c2 := CylinderMesh.new()
			c2.top_radius = 1.4; c2.bottom_radius = 1.4; c2.height = .3
			ring.mesh = c2
			ring.material_override = steel
			ring.position = base + Vector3(0, yy, 0)
			add_child(ring)
		var fl := MeshInstance3D.new()
		var c3 := CylinderMesh.new()
		c3.top_radius = 1.22; c3.bottom_radius = 1.22; c3.height = 1.0
		fl.mesh = c3
		fl.material_override = _fluid_mat(w.col, .92)
		add_child(fl)
		var lb := Label3D.new()
		lb.text = "%s\n%s" % [String(w.ws).capitalize(), String(w.sn).substr(4)]
		lb.font_size = 40
		lb.pixel_size = .006
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.outline_size = 10
		lb.position = base + Vector3(0, H + 1.2, 0)
		add_child(lb)
		G.add_col({"x": base.x, "z": base.z, "r": 1.4, "y0": gy - 1, "top": gy + H + .5}, G.col_static)
		tanks.append([fl, H, base])

func pumped(id: String) -> float: return float(G.S.get("cleanSpill", {}).get(id, 0.0))
func left_kg(w: Dictionary) -> float: return maxf(0.0, float(w.kg) - pumped(String(w.id)))
func tapped(id: String) -> bool: return G.S.get("cleanTap", []).has(id)

func _update_slicks() -> void:
	for i in wrecks.size():
		var wr: Dictionary = wrecks[i]
		var f := left_kg(wr.w) / float(wr.w.kg)
		var sl: Node3D = wr.slick
		sl.visible = f > .01
		sl.scale = Vector3(1, 1, 1) * (8.0 + 32.0 * f)
		var on := tapped(String(wr.w.id)) and f > 0
		(wr.hose as Node3D).visible = on
		(wr.barge as Node3D).visible = tapped(String(wr.w.id))
		if i < tanks.size():
			var fl: MeshInstance3D = tanks[i][0]
			var H: float = tanks[i][1]
			var h := maxf(.02, (1.0 - f) * H)
			fl.scale = Vector3(1, h, 1)
			fl.position = tanks[i][2] + Vector3(0, .3 + h * .5, 0)
			fl.visible = f < .999

func _wreck_tick(dt: float, P: Player) -> void:
	var near = null
	var C: Clean = G.clean
	for wr in wrecks:
		var w: Dictionary = wr.w
		if left_kg(w) <= 0: continue
		var lk: Vector3 = wr.leak
		var dh := Vector2(P.x - lk.x, P.z - lk.z).length()
		var d := dh if absf(P.y + .5 - lk.y) < 7 else 99.0
		var on := tapped(String(w.id))
		# the plume (thinner once it's tapped: what's left drips out of the gash)
		if dh < 180 and randf() < dt * (3.0 if on else 10.0):
			G.fx.emit(lk + Vector3(randf_range(-1, 1), randf_range(-.5, .5), randf_range(-1, 1)), Vector3(randf_range(-.2, .2), 1.6 + randf(), randf_range(-.2, .2)), 6.0, .35 + randf() * .3, w.col, .2, .3)
		if on:
			# the barge pumps it out on its own, wherever you are; it's sold as it reaches the tank
			var a := minf(float(w.kg) / PUMP_SECS * dt, left_kg(w))
			var sp: Dictionary = G.S.get("cleanSpill", {})
			sp[w.id] = pumped(String(w.id)) + a
			G.S.cleanSpill = sp
			G.S.cleanKg = float(G.S.get("cleanKg", 0.0)) + a
			G.earn(a * .25 * (1 + (-float(wr.pos.y)) / 200.0) * G.coin_mult(), "wrecks")
			C.spill_progress(int(wr.zi), a / float(w.kg) * C.spill_harm(int(wr.zi)))
			var bg: Node3D = wr.barge
			bg.position.y = float(wr.sea) - .1 + sin(G.time * 1.2) * .08
			bg.rotation.z = sin(G.time * .9) * .03
			if left_kg(w) <= 0:
				var pay := 40.0 * pow(4.0, int(wr.zi) - 3)
				G.earn(pay, "wrecks", "wreck:" + String(w.id))
				G.S.gems = int(G.S.gems) + 3
				G.main.ui.reward(3, "%s is empty and sealed!" % w.sn, "No more %s leaking from %s. +%s%s · +%s3" % [w.ws, w.n, G.RD, G.money(pay), G.GM])
			_slick_t -= dt
			if _slick_t <= 0:
				_slick_t = .5
				_update_slicks()
		elif d < 7.0: near = wr
	if near == null:
		tap_t = 0.0
		return
	if G.key(KEY_E) and not G.menu_open:
		tap_t += dt
		if randf() < dt * 10: G.sfx.play_at("click", .6, .7 + randf() * .3)
		if randf() < dt * 20: G.fx.emit(near.leak, Vector3(randf_range(-2, 2), randf_range(-1, 2), randf_range(-2, 2)), .4, .1, Fx.GOLD, 0, 1)
		if tap_t >= 2.5:
			tap_t = 0.0
			var tl: Array = G.S.get("cleanTap", [])
			tl.append(near.w.id)
			G.S.cleanTap = tl
			G.sfx.play("buy")
			G.main.ui.reward(2, "Hot tap fitted!", "The recovery barge is pumping it out. It goes into its own tank by the depot.")
			G.clean.fact("wreck")
			_update_slicks()
	else: tap_t = 0.0
var _slick_t := 0.0

func wreck_hint(P) -> String:
	for wr in wrecks:
		var w: Dictionary = wr.w
		if left_kg(w) <= 0: continue
		var lk: Vector3 = wr.leak
		if Vector2(P.x - lk.x, P.z - lk.z).length() < 7.0 and absf(P.y + .5 - lk.y) < 7:
			if tapped(String(w.id)): return "%s is being pumped out: %s left" % [w.sn, Clean.kg_txt(left_kg(w))]
			if tap_t > 0: return "Drilling in the hot tap… keep holding E"
			return "%s is leaking %s · hold E to fit a hot tap and pump it out (%s inside)" % [w.sn, w.ws, Clean.kg_txt(left_kg(w))]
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
		out.append({"key": "lead:rescue", "t": RESCUE_LEAD[best.kind], "sub": Notebook._far(bd) + " away", "done": false, "check": false, "target": [best.pos + Vector3(0, 1.5, 0), String(best.kind).capitalize()], "kind": "lead"})
	var C: Clean = G.clean
	var cz := C.current_zone()
	for wr in wrecks:
		if left_kg(wr.w) <= 0 or tapped(String(wr.w.id)): continue
		var d := Vector2(P.x - wr.pos.x, P.z - wr.pos.z).length()
		if d > 1500 and absi(int(wr.zi) - cz) > 1: continue
		out.append({"key": "lead:" + String(wr.w.id), "t": "A wreck is leaking " + String(wr.w.ws), "sub": "%s down · %s away" % [G.fmt_int(roundi(-float(wr.pos.y))), Notebook._far(d)], "done": false, "check": false, "target": [wr.leak + Vector3(0, 2, 0), "Leak"], "kind": "lead"})
		break
	return out

# ---------------------------------------------------------------- (for the test scripts)
func debug_rescue(kind: String) -> Vector3:
	for r in rescues:
		if r.kind == kind and not r.done: return r.pos
	return Vector3.ZERO
func debug_tanks() -> Vector3: return tanks[1][2] if tanks.size() > 1 else Vector3.ZERO

# ---------------------------------------------------------------- the end
func finale() -> void:
	if G.S.get("won", false): return
	G.S.won = true
	G.sfx.ending_theme(true)
	G.say("Every zone of the ocean is restored. Look who's come back.", 8)
	# the beach puts on a show
	var fw = G.world_life.get("fw") if G.world_life else null
	if fw:
		for i in 14: fw.launch_ahead(150, 260, 60, 110, 1.0 + i * .6 + randf() * .3)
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
