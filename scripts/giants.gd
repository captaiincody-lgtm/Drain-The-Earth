class_name Giants
extends Node3D
## The big ones (models: tools/blender/build_giants.py; shader: shaders/creature.gdshader).
##   Whales: humpbacks, a blue whale, a sperm whale and a pair of orcas, cruising big loops offshore. They
##   surface to blow and dive now and then; swim into one's side at the surface and you haul yourself up onto
##   its back, where you can walk about while it carries you (it stays up while you're aboard).
##   Dolphins: two pods near the island, porpoising and leaping. Swim up to one and press E to grab its dorsal
##   fin: it tows you, you steer with the move keys, E or Space lets go.
##   The leviathan: one, harmless, 180 m long, glowing, in the deep trench. It just goes about its business.
## Everything near you is solid (circles queued with G.add_mob; the whales' carry "climb" and "mob").

const WHALES := [
	["whale_humpback", Vector2(-350, -560), 190.0], ["whale_humpback", Vector2(480, -720), 230.0],
	["whale_blue", Vector2(250, -1000), 320.0], ["whale_sperm", Vector2(-520, -1150), 260.0],
	["whale_orca", Vector2(120, -420), 140.0], ["whale_orca", Vector2(120, -420), 140.0],
]
const WHALE_SWIM := {"whale_humpback": [.035, .32, .45], "whale_blue": [.025, .22, .4], "whale_sperm": [.035, .28, .45], "whale_orca": [.05, .55, .5]} # amp, beats/s, wave
const WHALE_SPEED := {"whale_humpback": 3.0, "whale_blue": 4.0, "whale_sperm": 3.2, "whale_orca": 5.5}
const WHALE_NAMES := {"whale_humpback": "a humpback whale", "whale_blue": "a blue whale", "whale_sperm": "a sperm whale", "whale_orca": "an orca"}
const PODS := [[Vector2(-40, -220), 120.0, 5], [Vector2(-330, -330), 150.0, 4]]

var prof := {}
var whales: Array = []
var dolphins: Array = []
var pods: Array = []
var lev := {}
var ride = null          # the dolphin you're holding on to
var ride_in := Vector2.ZERO
var told := {}

func _ready() -> void:
	G.giants = self
	prof = JSON.parse_string(FileAccess.get_file_as_string("res://data/giants.json"))
	for i in WHALES.size():
		var w: Array = WHALES[i]
		var k: String = w[0]
		var L: float = prof[k].len
		var sw: Array = WHALE_SWIM[k]
		var n := _node(k, _mat(L, sw[0], sw[1], sw[2], randf() * 6))
		var wh := {"node": n, "k": k, "L": L, "id": i, "c": w[1], "R": w[2] * (.75 if i == 5 else 1.0), "a": randf() * TAU, "dir": 1.0 if i % 2 == 0 else -1.0,
			"v": WHALE_SPEED[k], "dive": 0.0, "phase": "surf", "t": 40 + randf() * 40, "spout": 3 + randf() * 8, "song": 10 + randf() * 20,
			"pitch": 0.0, "xf": Transform3D(), "prev": Transform3D(), "crest": _crest(k), "hh": _maxhh(k), "rider_t": 0.0}
		if i == 5: wh.a = whales[4].a + .08 # the second orca keeps close to the first
		whales.append(wh)
	var di := 0
	for p in PODS:
		var pod := {"c": p[0], "R": p[1], "a": randf() * TAU, "dir": 1.0, "v": 5.5, "chat": 4.0}
		pods.append(pod)
		for m in int(p[2]):
			var n := _node("dolphin", _mat(2.6, .07, 1.6, .5, randf() * 6))
			var off := Vector3(((m % 3) - 1) * 2.2, 0, -float(m / 3) * 3.0 - (m % 2) * 1.2)
			dolphins.append({"node": n, "id": 50 + di, "pod": pod, "off": off, "x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "pitch": 0.0,
				"leap": -1.0, "next": 2 + randf() * 8, "ridden": false, "ph": randf() * 6, "was_under": true})
			di += 1
	_build_leviathan()

func _node(model: String, m: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = Life._fish_mesh(model, true)
	n.material_override = m
	add_child(n)
	return n

func _mat(L: float, amp: float, freq: float, wave: float, ph: float, lateral := false, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/creature.gdshader")
	m.set_shader_parameter("len", L)
	m.set_shader_parameter("amp", amp)
	m.set_shader_parameter("freq", freq)
	m.set_shader_parameter("wave", wave)
	m.set_shader_parameter("phase", ph)
	m.set_shader_parameter("lateral", 1.0 if lateral else 0.0)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("big", 1.0 if L >= 8.0 else 0.0) # (whales, giant squid, the leviathan: seen from far off)
	return m

## how high its back rises above its middle (so a surfaced whale shows just its back)
func _crest(k: String) -> float:
	var best := 0.0
	for r in prof[k].rings: best = maxf(best, float(r[3]) + float(r[2]))
	return best

func _maxhh(k: String) -> float:
	var best := 0.0
	for r in prof[k].rings: best = maxf(best, float(r[2]))
	return best

func update(dt: float, P: Player) -> void:
	for w in whales:
		if not _back("whale%d" % w.id, .2 + .1 * w.id, WHALE_NAMES[w.k]):
			w.node.visible = false
			continue
		_whale(w, dt, P)
	for pi in pods.size():
		pods[pi].off = not _back("pod%d" % pi, .3 + .3 * pi, "a pod of dolphins")
		if not pods[pi].off: _pod(pods[pi], dt, P)
	for d in dolphins:
		if d.pod.get("off", false) and ride != d:
			d.node.visible = false
			continue
		d.node.visible = true
		_dolphin(d, dt, P)
	_leviathan(dt, P)
	G.mobs_done()

## (Clean the Earth) the big animals come back as the ocean recovers: each one once the ocean's
## health passes its mark (in Drain the Earth they're always here)
func _back(id: String, need: float, nm: String) -> bool:
	if G.clean == null: return true
	var back: Array = G.S.get("cleanBack", [])
	if back.has(id): return true
	if G.clean.overall() < need: return false
	back.append(id)
	G.S.cleanBack = back
	if G.state == "play": G.main.ui.reward(2, "Wildlife's back: %s!" % nm, "The ocean is %d%% healthy, and it's noticed." % floori(G.clean.overall() * 100))
	return true

# ---------------------------------------------------------------- whales
func _whale(w: Dictionary, dt: float, P: Player) -> void:
	var rider: bool = P.on_mob != null and int(P.on_mob) == w.id
	var near := Vector2(P.x - w.node.position.x, P.z - w.node.position.z).length() < 250
	w.rider_t = 8.0 if rider else maxf(0.0, w.rider_t - dt)
	var v: float = w.v * (.6 if w.rider_t > 0 else 1.0)
	w.a += w.dir * v / w.R * dt
	var c: Vector2 = w.c
	var x: float = c.x + cos(w.a) * w.R
	var z: float = c.y + sin(w.a) * w.R
	var wa := G.water_at(x, z)
	var gy := G.ground_at(x, z)
	var need: float = w.hh * 2 + 3
	if wa.is_empty() or wa[0] - gy < need:
		if not near: # the sea's gone from here: move on to deep water somewhere else
			var np = _deep_spot(need + 10)
			if np == null:
				w.node.visible = false
				return
			w.c = np
			return
		w.dir = -w.dir # (turn back the way it came)
		w.a += w.dir * v / w.R * dt * 2
		return
	w.node.visible = true
	var surf: float = wa[0]
	# surface and blow, then dive for a while (not with you aboard)
	w.t -= dt
	if w.t <= 0:
		if w.phase == "surf" and w.rider_t <= 0:
			w.phase = "dive"; w.t = 25 + randf() * 25
		else:
			w.phase = "surf"; w.t = 50 + randf() * 50
	if w.rider_t > 0: w.phase = "surf"
	var want := 0.0 if w.phase == "surf" else minf(28.0, wa[0] - gy - w.hh - 3)
	var old_dive: float = w.dive
	w.dive = G.damp(w.dive, want, .25, dt)
	var y: float = surf + .9 - w.crest - w.dive + sin(G.time * .4 + w.id) * .12
	var yaw := atan2(-sin(w.a) * w.dir, cos(w.a) * w.dir)
	w.pitch = G.damp(w.pitch, clampf(-(w.dive - old_dive) / maxf(dt, .001) / v, -.35, .35), 1.5, dt)
	w.prev = w.xf
	w.xf = Transform3D(Basis.from_euler(Vector3(w.pitch, yaw, 0)), Vector3(x, y, z))
	w.node.transform = w.xf
	if rider and w.prev != Transform3D(): # carry you along
		var d: Transform3D = w.xf * w.prev.affine_inverse()
		var p := d * Vector3(P.x, P.y, P.z)
		P.x = p.x; P.y = p.y; P.z = p.z
		var dy: float = yaw - w.prev.basis.get_euler().y
		P.face += atan2(sin(dy), cos(dy))
		if not G.S.sights.has("whale_ride"): G.S.sights.append("whale_ride")
		if not told.has("whale"):
			told.whale = true
			G.popup("You're riding %s!" % WHALE_NAMES[w.k])
			G.robot.AN.happy = 2.0
	# a blow at the surface
	if w.phase == "surf" and w.dive < 1.0:
		w.spout -= dt
		if w.spout <= 0:
			w.spout = 9 + randf() * 12
			_spout(w, P)
	var dp := Vector3(P.x, P.y, P.z).distance_to(w.xf.origin)
	if P.swim and dp < 160:
		w.song -= dt
		if w.song <= 0:
			w.song = 18 + randf() * 25
			G.sfx.play_at("whale", clampf(1.2 - dp / 160, .15, 1.0), .8 if w.k == "whale_blue" else (1.25 if w.k == "whale_orca" else 1.0))
	if dp < w.L + 30: _whale_cols(w)

func _spout(w: Dictionary, P: Player) -> void:
	var L: float = w.L
	var p: Vector3 = w.xf * Vector3(0, w.crest, L * .3)
	for q in 40:
		G.fx.emit(p + Vector3(randf_range(-.3, .3), 0, randf_range(-.3, .3)), Vector3(randf_range(-1.2, 1.2), 6 + randf() * 6 * L / 15, randf_range(-1.2, 1.2)), 1.4, randf_range(.25, .6) * minf(1.5, L / 12), Fx.FOAM, -6, 1.2)
	var dp := Vector3(P.x, P.y, P.z).distance_to(p)
	if dp < 140: G.sfx.play_at("spout", clampf(1.1 - dp / 140, .1, 1.0), 1.0 if L > 10 else 1.3)

## circles down its body, tops at its back (walkable), queued as solid things near you
func _whale_cols(w: Dictionary) -> void:
	var rings: Array = prof[w.k].rings
	for k in rings.size() - 1:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		var steps := maxi(1, int(ceil(absf(float(b[0]) - float(a[0])) / 1.4)))
		for q in steps:
			var u := float(q) / steps
			var hw := lerpf(a[1], b[1], u)
			if hw < .25: continue
			var hh := lerpf(a[2], b[2], u)
			var p: Vector3 = w.xf * Vector3(0, lerpf(a[3], b[3], u), lerpf(a[0], b[0], u))
			G.add_mob({"x": p.x, "z": p.z, "r": hw * .92, "y0": p.y - hh, "top": p.y + hh * .9, "mob": w.id, "climb": true})

## somewhere with at least `need` metres of water, out to sea
func _deep_spot(need: float):
	for tries in 60:
		var c := Vector2(randf_range(-2500, 2500), randf_range(-2600, -200))
		var wa := G.water_at(c.x, c.y)
		if wa.size() and wa[0] - G.ground_at(c.x, c.y) > need: return c
	return null

# ---------------------------------------------------------------- dolphins
func _pod(pod: Dictionary, dt: float, P: Player) -> void:
	pod.a += pod.dir * pod.v / pod.R * dt
	var c: Vector2 = pod.c
	var lead := Vector2(c.x + cos(pod.a) * pod.R, c.y + sin(pod.a) * pod.R)
	var wa := G.water_at(lead.x, lead.y)
	if wa.is_empty() or wa[0] - G.ground_at(lead.x, lead.y) < 4:
		pod.dir = -pod.dir
		var np = _deep_spot(15) if Vector2(P.x - lead.x, P.z - lead.y).length() > 200 else null
		if np != null: pod.c = np
	pod.lead = lead
	pod.yaw = atan2(-sin(pod.a) * pod.dir, cos(pod.a) * pod.dir)
	pod.chat -= dt
	var dp := Vector2(P.x - lead.x, P.z - lead.y).length()
	if pod.chat <= 0 and P.swim and dp < 45:
		pod.chat = 5 + randf() * 8
		G.sfx.play_at("dolphin", clampf(1.0 - dp / 45, .15, .8), randf_range(.9, 1.1))

func _dolphin(d: Dictionary, dt: float, P: Player) -> void:
	var pod: Dictionary = d.pod
	if not pod.has("lead"): return
	var sp := 6.0
	var want_yaw: float
	if d.ridden: # you're steering
		sp = 8.5
		want_yaw = d.yaw
		if ride_in.length() > .1: want_yaw = atan2(ride_in.x, ride_in.y)
		var ax: float = d.x + sin(d.yaw) * 6
		var az: float = d.z + cos(d.yaw) * 6
		var aw := G.water_at(ax, az)
		if aw.is_empty() or aw[0] - G.ground_at(ax, az) < 3.5: want_yaw = d.yaw + PI * .5 # shallows ahead: veer off
		d.yaw = G.ang_lerp(d.yaw, want_yaw, 1 - exp(-1.8 * dt))
		d.x += sin(d.yaw) * sp * dt
		d.z += cos(d.yaw) * sp * dt
	else: # keep station in the pod
		var lead: Vector2 = pod.lead
		var yaw: float = pod.yaw
		var o: Vector3 = d.off
		var tx := lead.x + cos(yaw) * o.x + sin(yaw) * o.z
		var tz := lead.y - sin(yaw) * o.x + cos(yaw) * o.z
		var to := Vector2(tx - d.x, tz - d.z)
		if to.length() > 120: # (far behind: catch up out of sight)
			d.x = tx; d.z = tz
		else:
			var spd := clampf(to.length() * 1.2, 2.0, 11.0)
			if to.length() > .3:
				d.yaw = G.ang_lerp(d.yaw, atan2(to.x, to.y), 1 - exp(-3 * dt))
			d.x += sin(d.yaw) * spd * dt
			d.z += cos(d.yaw) * spd * dt
	var wa := G.water_at(d.x, d.z)
	if wa.is_empty():
		d.node.visible = false
		if d.ridden: d.ridden = false
		return
	d.node.visible = true
	var surf: float = wa[0]
	var gy := G.ground_at(d.x, d.z)
	var base := maxf(surf - 1.3 + sin(G.time * 1.3 + d.ph) * .35, gy + .8)
	var y := base
	d.next -= dt
	if d.leap < 0 and d.next <= 0 and surf - gy > 4:
		d.leap = 0.0
		d.next = (6.0 if d.ridden else 3.0) + randf() * 8
	var pitch := 0.0
	if d.leap >= 0:
		d.leap += dt / 1.3
		var u: float = d.leap
		y = lerpf(base, surf - .3, u) + 2.6 * sin(PI * u)
		pitch = -cos(PI * u) * .7
		if d.leap >= 1: d.leap = -1.0
	var under := y < surf - .2
	if under != d.was_under: # out of, or back into, the water: a splash
		d.was_under = under
		var dp := Vector2(P.x - d.x, P.z - d.z).length()
		if dp < 90:
			G.fx.small_splash(Vector3(d.x, surf, d.z))
			if dp < 40: G.sfx.splash(.2 if d.ridden else .12)
	d.y = y
	d.pitch = G.damp(d.pitch, pitch, 6, dt)
	d.node.transform = Transform3D(Basis.from_euler(Vector3(d.pitch, d.yaw, 0)), Vector3(d.x, d.y, d.z))
	if Vector2(P.x - d.x, P.z - d.z).length() < 20 and not d.ridden:
		G.add_mob({"x": d.x, "z": d.z, "r": .32, "y0": d.y - .3, "top": d.y + .3})

## E pressed while swimming: grab the nearest dolphin's fin if one's in reach
func try_grab(P: Player) -> bool:
	if not P.swim or ride != null: return false
	var best = null
	var bd := 3.0
	for d in dolphins:
		if not d.node.visible: continue
		var dd := Vector3(P.x - d.x, P.y + .9 - d.y, P.z - d.z).length()
		if dd < bd:
			bd = dd
			best = d
	if best == null: return false
	ride = best
	best.ridden = true
	ride_in = Vector2.ZERO
	P.hold = self
	G.sfx.play("grab")
	G.sfx.play_at("dolphin", .8, 1.0)
	if not G.S.sights.has("dolphin_ride"): G.S.sights.append("dolphin_ride")
	if not told.has("dolphin"):
		told.dolphin = true
		G.popup("Hold on! Steer with the move keys · E or Space to let go")
	return true

# (the "hold" interface the player calls while you hang on)
func holding() -> bool: return ride != null and ride.ridden and ride.node.visible
func let_go() -> void:
	if ride != null: ride.ridden = false
	ride = null
func steer(mx: float, mz: float, _dt: float) -> void: ride_in = Vector2(mx, mz)
func hold_point() -> Vector3:
	var d: Dictionary = ride
	var b := Basis.from_euler(Vector3(d.pitch, d.yaw, 0))
	return Vector3(d.x, d.y, d.z) + b * Vector3(.3, -.95, -.25) # beside the fin, hanging on
func hold_face() -> float: return ride.yaw

func hint(P: Player) -> String:
	if P.hold != null: return "Steer with the move keys · E or Space to let go"
	if P.swim:
		for d in dolphins:
			if d.node.visible and Vector3(P.x - d.x, P.y + .9 - d.y, P.z - d.z).length() < 5: return "A dolphin! Press E to grab its fin and hitch a ride"
	for w in whales:
		if not w.node.visible: continue
		var dp := Vector2(P.x - w.xf.origin.x, P.z - w.xf.origin.z).length()
		if dp < w.L * .7 and w.phase == "surf" and w.dive < 1 and P.on_mob == null:
			return "A whale! Swim into its side at the surface to climb onto its back"
		if P.on_mob != null and int(P.on_mob) == w.id: return "You're on %s's back. Jump off when you like" % WHALE_NAMES[w.k]
	if lev.has("placed") and lev.head.position.distance_to(Vector3(P.x, P.y, P.z)) < 220: return "Something enormous is moving in the dark…"
	return ""

# ---------------------------------------------------------------- the leviathan
const LEV_SEGS := 28
const LEV_GAP := 6.0
func _build_leviathan() -> void:
	# a loop in the trench where even its highest floor is deepest; it swims a level course 35 m above that
	# (kept inside the map's edges, where it wraps)
	var c := Vector2(2600, -1870)
	var best := c
	var best_top := 1e9
	for q in 80:
		var p := c + Vector2(randf_range(-600, 600), randf_range(-600, 600))
		p = p.clamp(Vector2(-2800, -2800), Vector2(2800, 2800))
		var top := _loop_top(p, 150.0)
		if top < best_top:
			best_top = top; best = p
	var m := _mat(14.0, .0, .2, 0.0, 0.0, true, 2.5)
	lev = {"c": best, "R": 150.0, "a": 0.0, "v": 5.0, "trail": PackedVector3Array(), "moan": 6.0, "seen": false, "y0": best_top + 35}
	lev.head = _node("lev_head", m)
	lev.tail = _node("lev_tail", _mat(14.0, .06, .25, .4, 0.0, true, 2.5))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Life._fish_mesh("lev_seg", true)
	mm.instance_count = LEV_SEGS
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.extra_cull_margin = 16384
	add_child(mi)
	lev.mm = mm
	# lay its body out behind it along the loop
	var pts := PackedVector3Array()
	for k in 220:
		var a: float = -k * 1.2 / lev.R
		pts.append(_lev_at(a))
	pts.reverse()
	lev.trail = pts

func _lev_at(a: float) -> Vector3:
	var c: Vector2 = lev.c
	var x: float = c.x + cos(a) * lev.R
	var z: float = c.y + sin(a) * lev.R * .7
	return Vector3(x, lev.y0 + 12 * sin(a * 3), z)

## the highest floor on a loop round c (with a little room either side for its body)
func _loop_top(c: Vector2, R: float) -> float:
	var top := -1e9
	for k in 40:
		var a := k / 40.0 * TAU
		for o in [-8.0, 0.0, 8.0]:
			top = maxf(top, G.ground_at(c.x + cos(a) * (R + o), c.y + sin(a) * (R + o) * .7))
	return top

func _leviathan(dt: float, P: Player) -> void:
	var dp: float = lev.head.position.distance_to(Vector3(P.x, P.y, P.z)) if lev.has("placed") else 1e9
	var step: float = lev.v * dt * (1.0 if dp < 2500 else 0.0)
	if step <= 0 and lev.has("placed"): return # (far off: it waits for you)
	lev.placed = true
	lev.a += step / lev.R
	var hp := _lev_at(lev.a)
	var tr: PackedVector3Array = lev.trail
	if tr[tr.size() - 1].distance_to(hp) > 1.2:
		tr.append(hp)
		if tr.size() > 240: tr = tr.slice(tr.size() - 240)
		lev.trail = tr
	var ahead := _lev_at(lev.a + .02)
	lev.head.transform = Transform3D(Basis.looking_at(ahead - hp, Vector3.UP, true), hp)
	# the body follows the head's path, a segment every 6 m
	var walked := 0.0
	var k := tr.size() - 1
	var prev := hp
	var placed := 0
	var want := 6.0
	var buf := PackedFloat32Array()
	var xfs: Array = []
	var near: bool = dp < 260
	while k > 0 and placed <= LEV_SEGS:
		var a := tr[k]
		var b := tr[k - 1]
		var l := a.distance_to(b)
		if walked + l >= want:
			var u := (want - walked) / l
			var p := a.lerp(b, u)
			var f := (prev - p).normalized()
			var xf := Transform3D(Basis.looking_at(f, Vector3.UP, true), p)
			if placed < LEV_SEGS:
				var bb := xf.basis
				buf.append_array([bb.x.x, bb.y.x, bb.z.x, p.x, bb.x.y, bb.y.y, bb.z.y, p.y, bb.x.z, bb.y.z, bb.z.z, p.z])
				xfs.append(xf)
				if near and p.distance_to(Vector3(P.x, P.y, P.z)) < 30: # solid, and you can stand on its back (ids 300+)
					G.add_mob({"x": p.x, "z": p.z, "r": 2.9, "y0": p.y - 3.0, "top": p.y + 3.0, "mob": 300 + placed, "climb": true})
			else:
				lev.tail.transform = Transform3D(xf.basis, p)
			placed += 1
			prev = p
			want += LEV_GAP
		else:
			walked += l
			k -= 1
			continue
	if buf.size() == LEV_SEGS * 12: lev.mm.buffer = buf
	# standing on its back: it carries you along with the segment you're on
	var on = P.on_mob
	if on != null and int(on) >= 300 and int(on) < 300 + LEV_SEGS and lev.has("xfs") and int(on) - 300 < xfs.size():
		var i := int(on) - 300
		var d: Transform3D = xfs[i] * (lev.xfs[i] as Transform3D).affine_inverse()
		var np := d * Vector3(P.x, P.y, P.z)
		P.x = np.x; P.y = np.y; P.z = np.z
		if not G.S.sights.has("lev_ride"):
			G.S.sights.append("lev_ride")
			G.popup("You're riding the leviathan!")
	lev.xfs = xfs
	if near and hp.distance_to(Vector3(P.x, P.y, P.z)) < 14:
		G.add_mob({"x": hp.x, "z": hp.z, "r": 3.2, "y0": hp.y - 3.2, "top": hp.y + 3.2})
	# a groan from the deep now and then, and the water shakes when it's close
	dp = hp.distance_to(Vector3(P.x, P.y, P.z))
	if dp < 500:
		lev.moan -= dt
		if lev.moan <= 0:
			lev.moan = 14 + randf() * 16
			G.sfx.play_at("leviathan", clampf(1.3 - dp / 500, .2, 1.0), 1.0)
			if dp < 120: G.cam_shake = .35
		if dp < 160 and not lev.seen:
			lev.seen = true
			if not G.S.sights.has("leviathan"):
				G.S.sights.append("leviathan")
				G.earn_gems(3, "sights", "sight-gems:leviathan")
				G.main.ui.reward(2, "The Leviathan… +" + G.GM + "3")
				G.sfx.play("secret")

## (for the test scripts) stand on whale i's back / put yourself in the water beside a pod / by the leviathan
func debug_board(P: Player, i: int) -> Array:
	var w: Dictionary = whales[i]
	var top: Vector3 = w.xf * Vector3(0, w.crest, 0)
	P.x = top.x; P.y = top.y + .3; P.z = top.z
	P.vx = 0; P.vy = 0; P.vz = 0
	return [w.k, top, w.phase, w.dive]

func debug_pod(P: Player, i: int) -> Vector3:
	var d: Dictionary = dolphins[i]
	P.x = d.x + 1.0; P.y = d.y - .9; P.z = d.z
	P.vx = 0; P.vy = 0; P.vz = 0
	return Vector3(d.x, d.y, d.z)

func debug_lev(P: Player, back := 30.0) -> Vector3:
	var tr: PackedVector3Array = lev.trail
	var p: Vector3 = tr[maxi(0, tr.size() - 1 - int(back / 1.2))]
	P.x = p.x; P.y = p.y + 14; P.z = p.z
	P.vx = 0; P.vy = 0; P.vz = 0
	return p

## (for the test scripts) stand on the leviathan's back, segment i
func debug_lev_board(P: Player, i := 8) -> Vector3:
	var xf: Transform3D = lev.xfs[i]
	P.x = xf.origin.x; P.y = xf.origin.y + 3.1; P.z = xf.origin.z
	P.vx = 0; P.vy = 0; P.vz = 0
	return xf.origin
