class_name Undersea
## Things that happen while you're underwater (director.gd's third clock runs only while you're well
## below the surface, every few minutes):
##   mermaid    a mermaid seeks you out, circles you, leaves you a gift and tells you the way to
##              Atlantis (or, once you've found it, to a sea cave you haven't been in)
##   baitball   a whirling ball of sardines turns up beside you, with tuna darting through it; swim
##              into the middle of it for a reward
##   goldfish   a golden fish: chase it down (it's quick, but you're quicker) before it gets away
##   bloom      the water lights up: glowing motes drift all round you; collect them, and all of them
##              for a bonus
## Everything it builds hangs under data.node, so Events.end() clears it up.

const KINDS := ["mermaid", "baitball", "goldfish", "bloom"]
const NAMES := {"mermaid": "Mermaid", "baitball": "Bait Ball", "goldfish": "Golden Fish", "bloom": "Glow Bloom"}

## the water you can swim in at (x, z): (floor + margin, surface - margin)
static func band(x: float, z: float, m := 2.0) -> Vector2:
	var gy := G.ground_at(x, z)
	var w := G.surface_at(x, z)
	var top: float = float(w[0]) - m if w.size() else gy + m
	return Vector2(gy + m, maxf(gy + m, top))

static func clamp_y(p: Vector3, m := 2.0) -> Vector3:
	var b := band(p.x, p.z, m)
	return Vector3(p.x, clampf(p.y, b.x, b.y), p.z)

static var _fishmat: ShaderMaterial
## a plain vertex-coloured, wiggling fish material (for the sardines and the tuna)
static func fish_mat() -> ShaderMaterial:
	if _fishmat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode cull_disabled;\ninstance uniform vec3 tint = vec3(1.0);\nuniform float glint = 0.0;\nvoid vertex() {\n\tVERTEX.x += sin(TIME * 9.0 + VERTEX.z * 5.0 + float(INSTANCE_ID)) * UV2.x * 0.08;\n}\nvoid fragment() {\n\tALBEDO = COLOR.rgb * tint;\n\tEMISSION = COLOR.rgb * tint * 0.18;\n\tROUGHNESS = 0.4;\n\tSPECULAR = 0.6;\n\tMETALLIC = glint;\n}\n"
		_fishmat = ShaderMaterial.new()
		_fishmat.shader = sh
	return _fishmat

static func _speech(E: Events, text: String) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = G.ui_fonts.baloo800 if G.ui_fonts else null
	l.font_size = 40
	l.pixel_size = .01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 16
	l.outline_modulate = Color(0.05, .1, .2, .85)
	l.visible = false
	E.add_child(l)
	E.data.speech = l
	return l

static func _say_as(E: Events, text: String, at: Node3D) -> void:
	if E.data.has("speech") and is_instance_valid(E.data.speech): E.data.speech.text = text
	G.sfx.babble("mermaid", text, at)
	G.say("Mermaid: \"%s\"" % text, 7) # (the bubble over her fades in murky water: this you can always read)

static func start(E: Events, k: String, P) -> void:
	var root := Node3D.new()
	E.add_child(root)
	E.data.node = root
	match k:
		"mermaid": _start_mermaid(E, P, root)
		"baitball": _start_ball(E, P, root)
		"goldfish": _start_gold(E, P, root)
		"bloom": _start_bloom(E, P, root)

static func update(E: Events, dt: float, P) -> void:
	match E.kind:
		"mermaid": _mermaid(E, dt, P)
		"baitball": _ball(E, dt, P)
		"goldfish": _gold(E, dt, P)
		"bloom": _bloom(E, dt, P)

static func finish(E: Events) -> void:
	if E.kind == "goldfish" and not E.data.get("caught", false): G.say("The golden fish got away! Maybe next time.", 4)
	if E.kind == "bloom" and int(E.data.get("got", 0)) > 0 and not E.data.get("all", false): G.say("The glow fades. You caught %d of %d motes." % [int(E.data.got), int(E.data.n)], 4)

static func marker(E: Events, P):
	match E.kind:
		"mermaid":
			if E.data.get("phase", "") == "in" and E.data.has("m"): return [E.data.m.global_position + Vector3(0, 1.5, 0), "Mermaid"]
			if E.data.get("lead", Vector3.INF) != Vector3.INF: return [E.data.lead, E.data.get("lead_n", "")]
		"baitball":
			if not E.data.get("paid", false) and E.data.has("c"): return [E.data.c + Vector3(0, 2, 0), "Bait ball"]
		"goldfish":
			if not E.data.get("caught", false) and E.data.has("gp"): return [E.data.gp + Vector3(0, 1, 0), "Golden fish"]
	return null

# ---------------------------------------------------------------- the mermaid
const HELLO := ["Hello, little diver!", "Oh! A tin fish! Hello there!", "You're far from the shore, aren't you?", "I've been watching you swim. You're good at it!"]
const CHAT := ["The sea is getting lower… is that you? It's tickly.", "Mind the anglerfish. They're all mouth.", "We sing to the whales at night. They sing back, mostly.", "Shiny things sink, you know. The deep is full of them."]

static func _start_mermaid(E: Events, P, root: Node3D) -> void:
	E.length = 90.0
	var m := Mermaid.make(randi() % 3)
	root.add_child(m)
	var a := randf() * TAU
	var p := clamp_y(Vector3(P.x + cos(a) * 55, P.y + randf_range(-6, 6), P.z + sin(a) * 55))
	m.position = p
	E.data.m = m
	E.data.mv = Vector3.ZERO
	E.data.phase = "in"
	E.data.pt = 0.0
	_speech(E, HELLO[randi() % HELLO.size()])
	G.say("Something is swimming toward you… a mermaid!", 6)

static func _mermaid(E: Events, dt: float, P) -> void:
	var d: Dictionary = E.data
	var m: Node3D = d.m
	var pp := Vector3(P.x, P.y + .6, P.z)
	var to_p: Vector3 = pp - m.position
	d.pt += dt
	var want := Vector3.ZERO
	match d.phase:
		"in":
			var spd := 11.0 if to_p.length() > 25 else 5.5
			want = to_p.normalized() * spd
			if to_p.length() < 4.5:
				d.phase = "circle"; d.pt = 0.0
				d.orb = atan2(-to_p.z, -to_p.x)
		"circle", "linger":
			d.orb += dt * (1.0 if d.phase == "circle" else .7)
			var tgt := pp + Vector3(cos(d.orb) * 3.8, .4 + sin(d.pt * 1.3) * .4, sin(d.orb) * 3.8)
			want = (tgt - m.position) * 2.2
			if d.phase == "circle" and d.pt > 3.5:
				d.phase = "linger"; d.pt = 0.0
				_mermaid_gift(E, P)
			elif d.phase == "linger" and d.pt > 9.0:
				d.phase = "bye"; d.pt = 0.0
				_say_as(E, "Swim safe, little diver!", m)
		"bye":
			var away := -to_p.normalized()
			want = (away + Vector3(0, .35, 0)).normalized() * 10.0
			if d.pt > 7.0: E.length = minf(E.length, E.t)
	d.mv = (d.mv as Vector3).lerp(want, 1 - exp(-3 * dt))
	m.position = clamp_y(m.position + d.mv * dt, 1.5)
	Mermaid.swim(m, d.mv, dt)
	if randf() < dt * 6: G.fx.emit(m.position + Vector3(randf_range(-.3, .3), 0, randf_range(-.3, .3)), Vector3(0, 1.2, 0), 1.2, .08, Fx.FOAM, 2, .4)
	if d.has("speech") and is_instance_valid(d.speech):
		d.speech.global_position = m.position + Vector3(0, 1.6, 0)
		d.speech.visible = to_p.length() < 30
		if not d.get("greeted", false) and to_p.length() < 20:
			d.greeted = true
			_say_as(E, d.speech.text, m)

static func _sight(k: String) -> void:
	var s: Array = G.S.get("sights", [])
	if not s.has(k):
		s.append(k)
		G.S.sights = s

static func _mermaid_gift(E: Events, P) -> void:
	var S: Dictionary = G.S
	_sight("mermaid")
	var v := 10.0 + G.ref_income() * 25
	G.earn(v, "events")
	G.earn_gems(2, "events")
	G.robot.AN.happy = 2.5
	G.sfx.play("secret")
	G.popup("A gift from the mermaid · +%s%s · +%s2" % [G.RD, G.money(v), G.GM])
	for q in 30: G.fx.emit(Vector3(P.x, P.y + 1, P.z), Vector3(randf_range(-2, 2), 1 + randf() * 3, randf_range(-2, 2)), 1.0, .14, [1, .9, .95], -1, 1)
	var m: Node3D = E.data.m
	if not S.get("atlFound", false):
		S.atlHint = true
		var at := Vector3(G.ATLANTIS.x, -2560, G.ATLANTIS.y)
		var dist := Vector2(G.wrap_d(G.ATLANTIS.x - P.x), G.wrap_d(G.ATLANTIS.y - P.z)).length()
		E.data.lead = at + Vector3(0, 40, 0)
		E.data.lead_n = "Atlantis"
		_say_as(E, "Take this! And if you're brave: Atlantis, our city, lies %s from here, %s m down. I've marked the way." % [Notebook._far(dist), G.fmt_int(2600)], m)
		G.say("The mermaid marked the way to Atlantis on your screen (it's in your Field Notebook now, too).", 7)
		return
	var cave = Caves.nearest_unvisited(P) if G.caves else null
	if cave != null:
		E.data.lead = Vector3(cave.x, cave.y + 4, cave.z)
		E.data.lead_n = "Sea cave"
		S.caveHint = true
		_say_as(E, "Here! And there's a cave %s from here with treasure in it. I've marked it for you." % Notebook._far(Vector2(G.wrap_d(cave.x - P.x), G.wrap_d(cave.z - P.z)).length()), m)
		return
	_say_as(E, CHAT[randi() % CHAT.size()], m)

# ---------------------------------------------------------------- the bait ball
const BALL_N := 420
static func _start_ball(E: Events, P, root: Node3D) -> void:
	E.length = 55.0
	var f := Vector3(sin(P.face), 0, cos(P.face))
	var c := clamp_y(Vector3(P.x, P.y, P.z) + f * 16 + Vector3(0, 1, 0), 6.0)
	E.data.c = c
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Life._fish_mesh("reef")
	mm.instance_count = BALL_N
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = fish_mat()
	mi.set_instance_shader_parameter("tint", Vector3(1.9, 2.0, 2.2))
	mi.extra_cull_margin = 200
	root.add_child(mi)
	E.data.mm = mm
	var fish: Array = []
	for i in BALL_N:
		var n := Vector3(randf_range(-.5, .5), 1, randf_range(-.5, .5)).normalized()
		var u := n.cross(Vector3(1, 0, 0)).normalized()
		fish.append([n, u, n.cross(u), randf_range(2.2, 6.5), randf() * TAU, randf_range(.9, 1.4) * (1 if randf() < .85 else -1), randf() * TAU])
	E.data.fish = fish
	E.data.burst = 0.0
	# three tuna that dart through it
	var tm := Life._fish_mesh("fish_tuna", true)
	var tunas: Array = []
	for q in 3:
		var t := MeshInstance3D.new()
		t.mesh = tm
		t.material_override = fish_mat()
		t.scale = Vector3.ONE * randf_range(2.0, 2.6)
		root.add_child(t)
		t.visible = false
		tunas.append({"n": t, "t": -3.0 - q, "a": Vector3.ZERO, "b": Vector3.ZERO}) # (each picks its first pass right away)
	E.data.tunas = tunas
	G.say("A bait ball! Thousands of sardines… swim right into the middle of it!", 6)

static func _ball(E: Events, dt: float, P) -> void:
	var d: Dictionary = E.data
	var c: Vector3 = d.c
	# the ball drifts slowly, and shies a little away from you
	var pp := Vector3(P.x, P.y + .6, P.z)
	var away := c - pp
	if away.length() < 10: c += away.normalized() * dt * .8
	c = clamp_y(c, 6.0)
	d.c = c
	d.burst = maxf(0.0, float(d.burst) - dt * .6)
	var mm: MultiMesh = d.mm
	var t := G.time
	var fade := clampf(minf(E.t, E.length - E.t) / 2.0, 0.0, 1.0) # (they gather at the start and scatter at the end)
	var grow := 1.0 + float(d.burst) * 1.8 + (1.0 - fade) * 4.0
	for i in BALL_N:
		var f: Array = d.fish[i]
		var a: float = f[4] + t * f[5]
		var r: float = f[3] * grow
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var n: Vector3 = f[0]
		var p: Vector3 = c + (u * cos(a) + v * sin(a)) * r + n * sin(t * .7 + f[6]) * 1.2
		var tan: Vector3 = (-u * sin(a) + v * cos(a)) * signf(f[5])
		var b := Basis.looking_at(-tan, n).scaled(Vector3.ONE * .55 * (fade * .6 + .4))
		mm.set_instance_transform(i, Transform3D(b, p))
	# the tuna: each makes a pass straight through, then circles back for another
	for tu in d.tunas:
		tu.t -= dt
		var node: MeshInstance3D = tu.n
		if tu.t <= 0 and tu.t > -2.6:
			var k: float = clampf(-tu.t / 2.6, 0, 1)
			var p: Vector3 = (tu.a as Vector3).lerp(tu.b, k)
			node.visible = true
			node.position = p
			if (tu.b as Vector3).distance_to(tu.a) > .1: node.look_at(p + ((tu.b as Vector3) - (tu.a as Vector3)), Vector3.UP, true)
			if k > .45 and k < .55 and float(d.burst) < .3: d.burst = .5
		elif tu.t <= -2.6:
			var dir := Vector3(randf_range(-1, 1), randf_range(-.2, .2), randf_range(-1, 1)).normalized()
			tu.a = c - dir * 30
			tu.b = c + dir * 30
			tu.t = randf_range(.5, 3.5)
			node.visible = false
	if not d.get("paid", false) and pp.distance_to(c) < 2.8 + float(d.burst):
		d.paid = true
		d.burst = 1.0
		var val := 8.0 + G.ref_income() * 25
		G.earn(val, "events")
		G.sfx.play("secret")
		G.robot.AN.happy = 2
		G.popup("Inside the bait ball! · +%s%s" % [G.RD, G.money(val)])
		for q in 40: G.fx.emit(c, Vector3(randf_range(-4, 4), randf_range(-2, 4), randf_range(-4, 4)), 1.0, .12, Fx.FOAM, 0, 1)

# ---------------------------------------------------------------- the golden fish
static func _start_gold(E: Events, P, root: Node3D) -> void:
	E.length = 60.0
	var g := MeshInstance3D.new()
	g.mesh = Life._fish_mesh("reef")
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, .78, .2)
	m.metallic = .8
	m.roughness = .25
	m.emission_enabled = true
	m.emission = Color(1, .65, .15)
	m.emission_energy_multiplier = 1.6
	g.material_override = m
	g.scale = Vector3.ONE * 1.4
	root.add_child(g)
	Highlight.add(g)
	var L := OmniLight3D.new()
	L.light_color = Color(1, .8, .4)
	L.omni_range = 7
	L.light_energy = 1.5
	g.add_child(L)
	var a := randf() * TAU
	E.data.gp = clamp_y(Vector3(P.x + cos(a) * 14, P.y + 1, P.z + sin(a) * 14), 1.5)
	E.data.gv = Vector3.ZERO
	E.data.g = g
	E.data.jit = Vector3.ZERO
	E.data.jt = 0.0
	G.say("A golden fish! Catch it before it gets away!", 6)

static func _gold(E: Events, dt: float, P) -> void:
	var d: Dictionary = E.data
	if d.get("caught", false): return
	var gp: Vector3 = d.gp
	var pp := Vector3(P.x, P.y + .6, P.z)
	var away := gp - pp
	var dist := away.length()
	var ps: float = P.speed() * G.swim_mult()
	d.jt -= dt
	if d.jt <= 0:
		d.jt = randf_range(.6, 1.4)
		d.jit = Vector3(randf_range(-1, 1), randf_range(-.4, .4), randf_range(-1, 1)) * 1.2
	var want: Vector3
	if dist < 14: want = (away.normalized() + d.jit).normalized() * ps * (.8 if dist < 6 else .55)
	elif dist > 28: want = -away.normalized() * 3.0 # (it never gets too far: it's teasing you)
	else: want = d.jit * 2.0
	# it turns away from the floor and the surface
	var b := band(gp.x, gp.z, 1.5)
	if gp.y < b.x + 2: want.y = absf(want.y) + 2
	if gp.y > b.y - 2: want.y = -absf(want.y) - 2
	d.gv = (d.gv as Vector3).lerp(want, 1 - exp(-4 * dt))
	gp = clamp_y(gp + d.gv * dt, 1.5)
	d.gp = gp
	var g: MeshInstance3D = d.g
	g.position = gp
	if (d.gv as Vector3).length() > .1: g.look_at(gp + d.gv, Vector3.UP, true)
	if randf() < dt * 12: G.fx.emit(gp, Vector3(randf_range(-.5, .5), .5, randf_range(-.5, .5)), .7, .1, Fx.GOLD, 0, 1)
	if dist < 1.8:
		d.caught = true
		_sight("goldfish")
		g.visible = false
		var val := 15.0 + G.ref_income() * 45
		G.earn(val, "events")
		G.earn_gems(2, "events")
		G.sfx.play("level")
		G.sfx.fanfare(false)
		G.robot.AN.happy = 3
		G.popup("You caught the golden fish! · +%s%s · +%s2" % [G.RD, G.money(val), G.GM])
		G.say("Got it! It wriggles free in a shower of gold… and leaves you its treasure.", 5)
		for q in 50: G.fx.emit(gp, Vector3(randf_range(-3, 3), randf_range(0, 4), randf_range(-3, 3)), 1.2, .16, Fx.GOLD, -2, 1)
		E.length = minf(E.length, E.t + 3)

# ---------------------------------------------------------------- the glow bloom
const BLOOM_COLS := [Color(.3, 1, .9), Color(.5, 1, .45), Color(1, .5, .9), Color(.55, .7, 1)]
static func _start_bloom(E: Events, P, root: Node3D) -> void:
	E.length = 75.0
	var orbs: Array = []
	var n := 24
	for i in n:
		var p := Vector3.INF
		for tries in 20:
			var q := Vector3(P.x, P.y, P.z) + Vector3(randf_range(-1, 1), randf_range(-.6, .6), randf_range(-1, 1)).normalized() * randf_range(6, 34)
			var bb := band(q.x, q.z, 1.5)
			if bb.y - bb.x < 1: continue
			p = clamp_y(q, 1.5)
			break
		if p == Vector3.INF: continue
		var o := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = .3; s.height = .6; s.radial_segments = 10; s.rings = 5
		o.mesh = s
		var m := StandardMaterial3D.new()
		var col: Color = BLOOM_COLS[i % BLOOM_COLS.size()]
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col * 1.6
		m.disable_fog = true
		o.material_override = m
		var halo := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = .9; hs.height = 1.8; hs.radial_segments = 10; hs.rings = 5
		halo.mesh = hs
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		hm.albedo_color = Color(col.r, col.g, col.b, .22)
		hm.disable_fog = true
		halo.material_override = hm
		o.add_child(halo)
		o.position = p
		root.add_child(o)
		orbs.append({"n": o, "p": p, "ph": randf() * TAU})
	var L := OmniLight3D.new()
	L.light_color = Color(.4, 1, .85)
	L.omni_range = 40
	L.light_energy = .8
	root.add_child(L)
	E.data.light = L
	E.data.orbs = orbs
	E.data.n = orbs.size()
	E.data.got = 0
	G.say("The water's lighting up! A bloom of glowing motes: collect them before they fade.", 6)

static func _bloom(E: Events, dt: float, P) -> void:
	var d: Dictionary = E.data
	var pp := Vector3(P.x, P.y + .6, P.z)
	var t := G.time
	var fade := clampf((E.length - E.t) / 4.0, 0, 1)
	(d.light as OmniLight3D).position = pp + Vector3(0, 3, 0)
	(d.light as OmniLight3D).light_energy = .8 * fade
	if randf() < dt * 30: G.fx.emit(pp + Vector3(randf_range(-15, 15), randf_range(-8, 8), randf_range(-15, 15)), Vector3(0, .2, 0), 2.0, .07, [.4, 1, .9], 0, 1, 2, 1)
	var r := 1.6 + float(G.S.get("magnet", 0)) * .4
	for o in d.orbs.duplicate():
		var node: MeshInstance3D = o.n
		node.position = o.p + Vector3(sin(t * .8 + o.ph) * .4, sin(t * 1.1 + o.ph) * .5, cos(t * .7 + o.ph) * .4)
		node.scale = Vector3.ONE * (fade * (1 + .15 * sin(t * 4 + o.ph)))
		if node.position.distance_to(pp) < r:
			d.orbs.erase(o)
			node.queue_free()
			d.got = int(d.got) + 1
			var val := 1.0 + G.ref_income() * 2.5
			G.earn(val, "events")
			G.sfx.play_at("blip", 1.0, 1.0 + .04 * int(d.got))
			G.popup("Glow mote %d / %d · +%s%s" % [int(d.got), int(d.n), G.RD, G.money(val)])
			for q in 10: G.fx.emit(node.position, Vector3(randf_range(-1.5, 1.5), randf_range(-1, 2), randf_range(-1.5, 1.5)), .8, .1, [.4, 1, .9], 0, 1, 2, 1)
			if d.orbs.is_empty():
				d.all = true
				G.earn_gems(3, "events")
				G.sfx.play("level")
				G.say("Every last mote! The bloom leaves you +%s3." % G.GM, 5)
				E.length = minf(E.length, E.t + 4)
