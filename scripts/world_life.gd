class_name WorldLife
extends Node3D
## Making the world feel alive: ambient sound (surf by the shore, wind up high, gulls by day,
## crickets and the crackle of the torches at night, creaking wrecks and far-off whales in the deep),
## crabs that scuttle into their burrows, gulls that land, hop and fly off (one of them is a thief),
## fireworks, Wind Waker-style wind streaks, and the day's mood: misty dawns, pink sunsets, and a
## double rainbow after the rain.

var amb_t := 0.0
var g_surf := 0.0
var g_wind := 0.0
var g_crick := 0.0
var g_fire := 0.0
var t_gull := 6.0
var t_creak := 8.0
var t_whale := 30.0
var prox := 0.0

func _ready() -> void:
	G.world_life = self
	_build_crabs()
	_build_gulls()
	_build_wind()

func _process(dt: float) -> void:
	if G.state != "play" or G.player == null: return
	var P: Player = G.player
	_ambience(dt, P)
	_update_crabs(dt, P)
	_update_gulls(dt, P)
	_update_rockets(dt)
	_update_wind(dt)
	_moods(dt)

# ---------------------------------------------------------------- ambience
func _ambience(dt: float, P: Player) -> void:
	var head: Vector3 = G.robot.part("head").global_position
	var ws := G.surface_at(head.x, head.z)
	var uw: bool = ws.size() > 0 and ws[0] > head.y
	var depth: float = ws[0] - head.y if uw else 0.0
	amb_t -= dt
	if amb_t <= 0:
		amb_t = .4
		# how close the open sea is: look around for water at a few distances
		var best := 999.0
		for r in [0.0, 8.0, 18.0, 35.0, 70.0]:
			for k in (1 if r == 0 else 8):
				var a := k * TAU / 8
				var x: float = head.x + cos(a) * r
				var z: float = head.z + sin(a) * r
				var w := G.water_at(x, z)
				if w.size() and G.lake_of(int(w[1])) == G.sea:
					best = minf(best, r)
			if best < 999: break
		prox = clampf(1 - best / 80.0, 0, 1)
	var storm: float = G.events.storm if G.events else 0.0
	var above := 0.0 if uw else 1.0
	var sea_y: float = G.sea.L if G.sea else 0.0
	var high := clampf((head.y - maxf(sea_y, 0) - 6) / 60, 0, 1)
	g_surf = G.damp(g_surf, above * .5 * pow(prox, 1.3) * (1 + .4 * storm), 2, dt)
	g_wind = G.damp(g_wind, above * (.05 + .3 * high + .25 * storm), 1.5, dt)
	g_crick = G.damp(g_crick, above * .2 * clampf(G.night * 1.4 - .2, 0, 1) * (1 - .6 * prox), 1, dt)
	var fd := 999.0
	if G.depot:
		for f in G.depot.fires: fd = minf(fd, head.distance_to(f))
	g_fire = G.damp(g_fire, above * .45 * clampf(1 - fd / 14, 0, 1), 3, dt)
	G.sfx.set_loop("surf", g_surf)
	G.sfx.set_loop("wind", g_wind)
	G.sfx.set_loop("crickets", g_crick)
	G.sfx.set_loop("fire", g_fire)
	# now and then: gulls by day near the shore; creaks near a wreck; whales in the deep
	t_gull -= dt
	if t_gull <= 0:
		t_gull = 5 + randf() * 12
		if above > 0 and G.night < .3 and prox > .15: G.sfx.play_at("gull", .3 + .3 * prox, .9 + randf() * .25)
	t_creak -= dt
	if t_creak <= 0:
		t_creak = 6 + randf() * 9
		if uw and G.sea_extras:
			for w in G.sea_extras.wrecks:
				if Vector2(w.x - head.x, w.z - head.z).length() < 45:
					G.sfx.play_at("creak", .55, .8 + randf() * .3)
					break
	t_whale -= dt
	if t_whale <= 0:
		t_whale = 35 + randf() * 50
		if uw and depth > 120: G.sfx.play_at("whale", .7, .8 + randf() * .3)

# ---------------------------------------------------------------- crabs
var crabs: Array = []
func _mat(c: Color, rough := .6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _ball(p: Node3D, r: float, pos: Vector3, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r; s.height = 2 * r; s.radial_segments = 10; s.rings = 5
	mi.mesh = s
	mi.material_override = m
	mi.position = pos
	mi.scale = sc
	p.add_child(mi)
	return mi

func _beach_spot(rng: RandomNumberGenerator, dmin := 5.0, dmax := 30.0):
	for k in 60:
		var x := rng.randf_range(-220, 260)
		var z := G.EZ(rng.randf_range(dmin, dmax))
		var gy := G.ground_at(x, z)
		if gy < .5 or gy > 6 or G.slope_at(x, z) > .3 or Props.near_depot(x, z): continue
		if G.depot.on_boardwalk(x, z): continue
		return Vector3(x, gy, z)
	return null

func _build_crabs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var shell := _mat(Color("e8603a"), .45)
	var claw := _mat(Color("f2784a"), .45)
	var hole := _mat(Color("6b5638"), 1.0)
	for i in 12:
		var p = _beach_spot(rng, 4, 26)
		if p == null: continue
		var burrow := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = .16; cm.bottom_radius = .16; cm.height = .02; cm.radial_segments = 12
		burrow.mesh = cm
		burrow.material_override = hole
		burrow.position = p + Vector3(0, .01, 0)
		add_child(burrow)
		var g := Node3D.new()
		add_child(g)
		var body := Node3D.new()
		g.add_child(body)
		_ball(body, .13, Vector3(0, .1, 0), shell, Vector3(1.3, .55, 1))
		for s in [-1, 1]:
			_ball(body, .055, Vector3(s * .15, .1, .12), claw, Vector3(1, 1.2, .9))
			_ball(body, .02, Vector3(s * .05, .19, .08), _mat(Color("15181e"), .3))
			for l in 3:
				var leg := MeshInstance3D.new()
				var lm := CylinderMesh.new()
				lm.top_radius = .012; lm.bottom_radius = .012; lm.height = .14; lm.radial_segments = 4
				leg.mesh = lm
				leg.material_override = claw
				leg.position = Vector3(s * .16, .05, -.06 + l * .06)
				leg.rotation.z = s * 1.1
				body.add_child(leg)
		g.scale = Vector3.ONE * (.8 + rng.randf() * .5)
		crabs.append({"g": g, "body": body, "home": p, "pos": p + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), "face": rng.randf() * TAU, "state": "wander", "t": 0.0, "goal": p, "hide": 0.0})

func _update_crabs(dt: float, P: Player) -> void:
	for c in crabs:
		var dP := Vector2(P.x - c.pos.x, P.z - c.pos.z).length()
		c.g.visible = dP < 140
		if not c.g.visible: continue
		var home: Vector3 = c.home
		match c.state:
			"wander":
				c.t -= dt
				if c.t <= 0:
					c.t = 1 + randf() * 3
					c.goal = home + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
				if dP < 6 and not P.swim: c.state = "flee"
				_crab_move(c, c.goal, 1.2, dt)
			"flee":
				if _crab_move(c, home, 5.0, dt):
					c.state = "hidden"
					c.hide = 8 + randf() * 12
			"hidden":
				c.body.position.y = G.damp(c.body.position.y, -.35, 8, dt)
				c.hide -= dt
				if c.hide <= 0 and dP > 10:
					c.state = "wander"
			_: pass
		if c.state != "hidden": c.body.position.y = G.damp(c.body.position.y, 0.0, 8, dt)
		c.g.position = Vector3(c.pos.x, G.ground_at(c.pos.x, c.pos.z), c.pos.z)
		c.g.rotation.y = c.face

## scuttle sideways toward a point; true when there
func _crab_move(c: Dictionary, to: Vector3, sp: float, dt: float) -> bool:
	var d := Vector2(to.x - c.pos.x, to.z - c.pos.z)
	if d.length() < .08: return true
	var step := d.normalized() * minf(d.length(), sp * dt)
	c.pos += Vector3(step.x, 0, step.y)
	c.face = G.ang_lerp(c.face, atan2(d.x, d.y) + PI / 2, 1 - exp(-8 * dt)) # crabs walk sideways
	c.body.rotation.z = sin(G.time * 30) * .08
	return false

# ---------------------------------------------------------------- gulls
var gulls: Array = []
func _build_gulls() -> void:
	var white := _mat(Color("f4f4f0"), .7)
	var grey := _mat(Color("9aa3ad"), .7)
	var tip := _mat(Color("2a2d33"), .7)
	var beak := _mat(Color("f2b233"), .5)
	var coin := StandardMaterial3D.new()
	coin.albedo_color = Color("f2c14e")
	coin.emission_enabled = true
	coin.emission = Color("f2c14e")
	coin.emission_energy_multiplier = .8
	for i in 5:
		var g := Node3D.new()
		add_child(g)
		_ball(g, .16, Vector3(0, .25, 0), white, Vector3(1, .85, 1.8))
		var head := Node3D.new()
		head.position = Vector3(0, .4, .26)
		g.add_child(head)
		_ball(head, .09, Vector3.ZERO, white)
		_ball(head, .018, Vector3(.06, .03, .04), tip)
		_ball(head, .018, Vector3(-.06, .03, .04), tip)
		var bk := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0; bm.bottom_radius = .03; bm.height = .14; bm.radial_segments = 6
		bk.mesh = bm
		bk.material_override = beak
		bk.position = Vector3(0, -.01, .13)
		bk.rotation.x = PI / 2
		head.add_child(bk)
		var cn := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = .05; cyl.bottom_radius = .05; cyl.height = .012
		cn.mesh = cyl
		cn.material_override = coin
		cn.position = Vector3(0, -.03, .2)
		cn.rotation.x = PI / 2
		cn.visible = false
		head.add_child(cn)
		var wings: Array = []
		for s in [-1, 1]:
			var w := Node3D.new()
			w.position = Vector3(s * .1, .32, 0)
			g.add_child(w)
			var wm := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(.5, .02, .22)
			wm.mesh = b
			wm.material_override = grey
			wm.position = Vector3(s * .25, 0, 0)
			w.add_child(wm)
			var wt := MeshInstance3D.new()
			var bt := BoxMesh.new()
			bt.size = Vector3(.14, .021, .18)
			wt.mesh = bt
			wt.material_override = tip
			wt.position = Vector3(s * .48, 0, -.01)
			w.add_child(wt)
			wings.append([w, s])
		for s in [-1, 1]:
			var leg := MeshInstance3D.new()
			var lm := CylinderMesh.new()
			lm.top_radius = .012; lm.bottom_radius = .012; lm.height = .14
			leg.mesh = lm
			leg.material_override = beak
			leg.position = Vector3(s * .05, .08, 0)
			g.add_child(leg)
		var a := randf() * TAU
		gulls.append({"g": g, "head": head, "coin": cn, "wings": wings, "state": "fly", "c": Vector3(randf_range(-150, 200), 0, G.EZ(randf_range(20, 80))), "a": a, "r": 20 + randf() * 25, "h": 14 + randf() * 12, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "t": 10 + randf() * 30, "hop": 0.0, "spot": Vector3.ZERO, "loot": 0.0})

func _update_gulls(dt: float, P: Player) -> void:
	var day := G.night < .5
	for b in gulls:
		var g: Node3D = b.g
		var flap := 0.0
		b.t -= dt
		match b.state:
			"fly":
				b.a += dt * 7.0 / b.r
				var tgt: Vector3 = b.c + Vector3(cos(b.a) * b.r, b.h + maxf(G.sea.L if G.sea else 0.0, 0.0), sin(b.a) * b.r)
				b.vel = (tgt - b.pos) * 1.5 if b.pos != Vector3.ZERO else Vector3.ZERO
				if b.pos == Vector3.ZERO: b.pos = tgt
				b.pos += b.vel * dt
				flap = sin(G.time * 9 + b.a * 3) if fmod(G.time + b.a, 6.0) < 2.0 else .25 # flap, then glide
				if b.t <= 0 and day:
					var spot = _beach_spot(RandomNumberGenerator.new(), 3, 30)
					b.t = 20 + randf() * 30
					if spot != null and Vector2(spot.x - P.x, spot.z - P.z).length() > 18:
						b.spot = spot
						b.state = "land"
			"land":
				var to: Vector3 = b.spot + Vector3(0, .02, 0) - b.pos
				var d := to.length()
				b.vel = to.normalized() * minf(9.0, d * 1.2 + 1)
				b.pos += b.vel * dt
				flap = .2 if d > 5 else sin(G.time * 14)
				if d < .15:
					b.pos = b.spot
					b.state = "ground"
					b.t = 8 + randf() * 20
			"ground":
				b.hop -= dt
				if b.hop <= 0:
					b.hop = 1 + randf() * 2.5
					var step := Vector3(randf_range(-.6, .6), 0, randf_range(-.6, .6))
					b.spot = b.pos + step
					b.vel = Vector3(step.x * 2, 0, step.z * 2)
				var hv := Vector3(b.spot.x - b.pos.x, 0, b.spot.z - b.pos.z)
				b.pos += hv * minf(1, dt * 4)
				b.pos.y = G.ground_at(b.pos.x, b.pos.z) + (absf(sin(b.hop * PI)) * .12 if hv.length() > .05 else 0.0)
				b.head.rotation.x = sin(G.time * 3 + b.a) * .2
				var dP := Vector2(P.x - b.pos.x, P.z - b.pos.z).length()
				# the thief: now and then a gull waddles up and helps itself to a Robo-Dollar or two
				if day and G.S.coins > 20 and dP < 22 and dP > 4 and randf() < dt * .01 and not _thief_active():
					b.state = "steal"
				elif dP < 6 or b.t <= 0:
					_takeoff(b, P)
			"steal":
				var to := Vector3(P.x - b.pos.x, 0, P.z - b.pos.z)
				if to.length() > 1.1:
					b.pos += to.normalized() * 2.6 * dt
					b.pos.y = G.ground_at(b.pos.x, b.pos.z) + absf(sin(G.time * 12)) * .08
					b.vel = to.normalized()
				else:
					var amt := minf(G.S.coins * .02, maxf(1.0, G.ref_income() * 20))
					amt = maxf(1.0, floorf(amt))
					amt = G.lose(amt, "seagull")
					b.loot = amt
					b.coin.visible = true
					G.sfx.play_at("gull", .9, 1.1)
					G.popup("Hey! A seagull stole %s%s! Catch it before it gets away!" % [G.RD, G.money(amt)])
					_takeoff(b, P)
					b.slow = 2.5
			"takeoff":
				b.vel.y = minf(b.vel.y + 14 * dt, 7.0 if b.get("slow", 0.0) <= 0 else 1.5)
				b.slow = maxf(0, b.get("slow", 0.0) - dt)
				b.pos += b.vel * dt
				flap = sin(G.time * 22)
				# catch the thief while it's still low and you get your money back, with interest
				if b.loot > 0 and Vector3(P.x - b.pos.x, P.y + 1 - b.pos.y, P.z - b.pos.z).length() < 1.8:
					G.earn(b.loot * 2, "seagull returned")
					G.popup("Got it back! +%s%s" % [G.RD, G.money(b.loot * 2)])
					G.sfx.coin()
					G.robot.AN.happy = 2
					b.loot = 0.0
					b.coin.visible = false
				if b.pos.y > (G.sea.L if G.sea else 0.0) + b.h:
					b.state = "fly"
					b.c = b.pos + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
					b.c.y = 0
					b.a = atan2(b.pos.z - b.c.z, b.pos.x - b.c.x)
					b.t = 20 + randf() * 30
					b.loot = 0.0
					b.coin.visible = false
		g.position = b.pos
		var hv2 := Vector2(b.vel.x, b.vel.z)
		if hv2.length() > .1: g.rotation.y = G.ang_lerp(g.rotation.y, atan2(hv2.x, hv2.y), 1 - exp(-6 * dt))
		var on_ground: bool = b.state in ["ground", "steal"]
		for w in b.wings:
			w[0].rotation.z = (w[1] * (.5 + flap * .7)) if not on_ground else w[1] * -1.35
			w[0].rotation.y = 0.0 if not on_ground else w[1] * -.25

func _takeoff(b: Dictionary, P: Player) -> void:
	var away := Vector3(b.pos.x - P.x, 0, b.pos.z - P.z).normalized()
	if away == Vector3.ZERO: away = Vector3.FORWARD
	b.vel = away * 5 + Vector3(0, 2, 0)
	b.state = "takeoff"
	G.sfx.play_at("whoosh", .35, 1.4)

func _thief_active() -> bool:
	for b in gulls:
		if b.state == "steal" or b.loot > 0: return true
	return false

# ---------------------------------------------------------------- fireworks
var rockets: Array = []
func fireworks(at: Vector3, n: int) -> void:
	for i in n:
		rockets.append({"p": at + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), "v": Vector3(randf_range(-2, 2), 22 + randf() * 8, randf_range(-2, 2)), "t": -i * .35, "fuse": .9 + randf() * .5, "col": [Fx.CONF[randi() % 5], [1, .85, .4], [.6, .8, 1]][randi() % 3]})

func _update_rockets(dt: float) -> void:
	for i in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[i]
		r.t += dt
		if r.t < 0: continue
		if r.t < r.fuse:
			if r.t - dt < 0: G.sfx.play_at("whoosh", .5, 1.6)
			r.v.y -= 9 * dt
			r.p += r.v * dt
			G.fx.emit(r.p, Vector3((randf() - .5), -1, (randf() - .5)), .5, .12, [1, .8, .5], -2, 1)
		else:
			G.sfx.play_at("boom", .7, .8 + randf() * .4)
			var col = r.col
			for q in 70:
				var d := Vector3(randf() - .5, randf() - .5, randf() - .5).normalized()
				G.fx.emit(r.p, d * (9 + randf() * 3), 1.5 + randf() * .5, .3, col, -3, 1.2)
			for q in 20:
				var d := Vector3(randf() - .5, randf() - .5, randf() - .5).normalized()
				G.fx.emit(r.p, d * 4, 1.0, .22, [1, 1, 1], -2, 1)
			rockets.remove_at(i)

# ---------------------------------------------------------------- wind streaks (like Wind Waker)
var wind_mm: MultiMesh
var wind_mat: ShaderMaterial
var streaks: Array = []
var wind_spawn := 0.0
func _build_wind() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 48
	for i in N:
		var s0 := float(i) / N
		var s1 := float(i + 1) / N
		for v in [Vector3(s0, -1, 0), Vector3(s1, -1, 0), Vector3(s1, 1, 0), Vector3(s0, -1, 0), Vector3(s1, 1, 0), Vector3(s0, 1, 0)]:
			st.add_vertex(v)
	var mesh := st.commit()
	wind_mm = MultiMesh.new()
	wind_mm.transform_format = MultiMesh.TRANSFORM_3D
	wind_mm.use_custom_data = true
	wind_mm.mesh = mesh
	wind_mm.instance_count = 16
	wind_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = wind_mm
	mi.extra_cull_margin = 16384
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wind_mat = ShaderMaterial.new()
	wind_mat.shader = preload("res://shaders/wind.gdshader")
	mi.material_override = wind_mat
	add_child(mi)
	for i in 16: streaks.append({"on": false})

func _update_wind(dt: float) -> void:
	var cam: Camera3D = G.main.cam
	var cp := cam.global_position
	var ws := G.surface_at(cp.x, cp.z)
	var uw: bool = ws.size() > 0 and ws[0] > cp.y
	var storm: float = G.events.storm if G.events else 0.0
	wind_spawn -= dt
	if wind_spawn <= 0 and not uw:
		wind_spawn = (.35 if storm > .3 else .9) + randf() * .8
		for s in streaks:
			if s.on: continue
			var fwd := -cam.global_transform.basis.z
			fwd.y = 0
			fwd = fwd.normalized()
			var a := randf_range(-.9, .9)
			var dist := randf_range(10, 45)
			var p := cp + fwd.rotated(Vector3.UP, a) * dist
			var floor_y := G.ground_at(p.x, p.z)
			var w := G.surface_at(p.x, p.z)
			if w.size(): floor_y = maxf(floor_y, w[0])
			p.y = floor_y + randf_range(1.2, 7)
			s.on = true
			s.p = p - G.wind_dir * 3
			s.age = 0.0
			s.life = randf_range(2.2, 3.4)
			s.len = randf_range(6, 12)
			s.loop = 1.0 if randf() < .35 else 0.0
			s.seed = randf()
			break
	var n := 0
	var a_k := (.55 - .35 * G.night) * (1.0 + storm)
	wind_mat.set_shader_parameter("alpha_k", a_k)
	var basis := Basis(G.wind_dir, Vector3.UP, G.wind_dir.cross(Vector3.UP).normalized())
	for s in streaks:
		if not s.on: continue
		s.age += dt
		s.p += G.wind_dir * dt * 3.0
		if s.age >= s.life:
			s.on = false
			continue
		wind_mm.set_instance_transform(n, Transform3D(basis, s.p))
		wind_mm.set_instance_custom_data(n, Color(s.age / s.life, s.len, s.loop, s.seed))
		n += 1
	wind_mm.visible_instance_count = n

# ---------------------------------------------------------------- the day's mood: misty dawns, pink sunsets, rainbows
func _moods(dt: float) -> void:
	var S: Dictionary = G.S
	var day: int = S.get("day", 0)
	var hm := fposmod(sin(day * 12.9898) * 43758.5453, 1.0)
	var hp := fposmod(sin(day * 78.233 + 1.3) * 43758.5453, 1.0)
	var tod: float = S.get("tod", .3)
	# about half the mornings start misty; it burns off as the sun climbs
	var dawn := clampf(1 - absf(tod - .265) / .06, 0, 1)
	G.mist = G.damp(G.mist, (dawn if hm < .5 else 0.0), .5, dt)
	# about a third of the evenings have a pink and purple sunset
	G.world.sky_mat.set_shader_parameter("pink", 1.0 if hp < .35 else 0.0)
	G.rainbow = maxf(0, G.rainbow - dt / 150)
	G.world.sky_mat.set_shader_parameter("rainbow", minf(1, G.rainbow * 3) * (1 - G.night))
