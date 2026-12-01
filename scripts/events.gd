class_name Events
extends Node3D
## Every twelve minutes something happens: a rainstorm that fills the depot, a waterspout or a tsunami
## that carries water in, a squad of helper robots, a meteor shower, or bottles washing up on the beach.

const EVERY := 720.0
const KINDS := ["rain", "spout", "tsunami", "squad", "meteors", "bottles"]
const NAMES := {"rain": "Rainstorm", "spout": "Waterspout", "tsunami": "Tsunami", "squad": "Robot Squad", "meteors": "Meteor Shower", "bottles": "Bottles Ashore"}
var kind := ""
var t := 0.0
var length := 0.0
var last := ""
var storm := 0.0 # 0..1, how dark and wet it is (World reads this)
var data := {}
# rain
var rain: MultiMeshInstance3D
var rain_mat: ShaderMaterial
var rain_paid := 0.0
var rain_pay_t := 0.0
var flash := 0.0
# things to pick up (meteor fragments, bottles)
var pickups: Array = []

const NOTES := ["\"If found, please keep draining.\"", "\"Day 40. Still wet.\"", "\"The ocean called. It wants to know where it's going.\"",
	"\"Don't forget to hydrate. Wait, no.\"", "\"I owe you one ocean. — Mars\"", "\"Have you tried turning the sea off and on again?\"",
	"\"This bottle was full when I sent it. Make of that what you will.\"", "\"Sincerely, a fish who would like a word.\"",
	"\"Roses are red, the sea was blue, now it's mostly sand, and that's thanks to you.\"", "\"Help! I'm trapped in a bottle factory.\""]

func _ready() -> void:
	G.events = self
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	mm.instance_count = 1600
	for i in 1600:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf(), randf(), randf())))
		mm.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	rain = MultiMeshInstance3D.new()
	rain.multimesh = mm
	rain_mat = ShaderMaterial.new()
	rain_mat.shader = load("res://shaders/rain.gdshader")
	rain_mat.set_shader_parameter("on", 0.0)
	rain_mat.render_priority = 6
	rain.material_override = rain_mat
	rain.extra_cull_margin = 16384
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.visible = false
	add_child(rain)

func active_text() -> String:
	if kind == "": return ""
	return "%s · %d s" % [NAMES[kind], ceili(maxf(0, length - t))]

## how much water a big event brings in: a share of everything drained so far
static func scale_l(share: float) -> float:
	return G.S.D * share + G.auto_rate() * 60 * share * 10 + 50

func _take(liters: float) -> float:
	if G.sea == null: return 0.0
	var got := G.take_liters(G.sea, liters)
	G.credit(got)
	return got

func start(k := "") -> void:
	if k == "":
		var opts: Array = KINDS.filter(func(x): return x != last)
		k = opts[randi() % opts.size()]
	if G.sea == null and k in ["rain", "spout", "tsunami", "squad"]: k = "meteors"
	end()
	kind = k
	last = k
	t = 0.0
	data = {}
	G.sfx.play("trapped" if k == "tsunami" else "level")
	match k:
		"rain":
			length = 60.0
			rain_paid = 0.0
			rain_pay_t = 0.0
			G.say("A rainstorm rolls in! Every drop that falls is going into the depot.", 6)
		"spout":
			length = 30.0
			var sc: int = G.depot.nearest_sea_cell()
			var dp: Vector2 = G.depot.dump_point()
			var sx := G.vX(sc) if sc >= 0 else dp.x
			var sz := G.vZ(sc) if sc >= 0 else dp.y - 50
			var away := Vector2(sx - dp.x, sz - dp.y).normalized()
			data.from = Vector2(sx, sz) + away * 120
			data.to = dp
			var m := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 11; c.bottom_radius = 1.6; c.height = 60; c.radial_segments = 24; c.rings = 12
			m.mesh = c
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/spout.gdshader")
			mat.render_priority = 3
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			data.node = m
			data.mat = mat
			data.paid = false
			G.say("A waterspout! It's heading for the depot with a load of sea.", 6)
		"tsunami":
			length = 26.0
			var sc: int = G.depot.nearest_sea_cell()
			var dp: Vector2 = G.depot.dump_point()
			var shore := Vector2(G.vX(sc), G.vZ(sc)) if sc >= 0 else dp
			var dir := (dp - shore).normalized() if (dp - shore).length() > 1 else Vector2(0, 1)
			data.shore = shore
			data.dir = dir
			data.paid = false
			var g := Node3D.new()
			add_child(g)
			var wave := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 1; cy.bottom_radius = 1; cy.height = 220; cy.radial_segments = 20
			wave.mesh = cy
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(.12, .55, .62, .85)
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wm.roughness = .1
			wm.metallic = .2
			wave.material_override = wm
			wave.rotation.z = PI / 2
			g.add_child(wave)
			var crest := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = .45; cc.bottom_radius = .45; cc.height = 222; cc.radial_segments = 10
			crest.mesh = cc
			var fm := StandardMaterial3D.new()
			fm.albedo_color = Color(.95, .98, 1)
			fm.roughness = .9
			crest.material_override = fm
			crest.rotation.z = PI / 2
			g.add_child(crest)
			data.node = g
			data.wave = wave
			data.crest = crest
			G.say("TSUNAMI! A huge wave is rolling in. The depot is going to catch it.", 6)
		"squad":
			length = 45.0
			_start_squad()
			G.say("Here comes the Robot Squad! They've heard about your work.", 6)
		"meteors":
			length = 40.0
			data.next = 0.5
			data.left = 10
			data.falling = []
			G.say("A meteor shower! Grab the glowing fragments where they land.", 6)
		"bottles":
			length = 90.0
			_wash_up_bottles()
			G.say("Bottles are washing up on the beach! There are messages inside.", 6)

func end() -> void:
	if data.has("node") and is_instance_valid(data.node): data.node.queue_free()
	for r in data.get("bots", []):
		if is_instance_valid(r.g): r.g.queue_free()
	if data.has("speech") and is_instance_valid(data.speech): data.speech.queue_free()
	kind = ""
	data = {}

func update(dt: float, P) -> void:
	var S: Dictionary = G.S
	if not S.has("nextEvent") or S.nextEvent <= 0: S.nextEvent = S.played + EVERY
	if kind == "" and S.played >= S.nextEvent:
		S.nextEvent = S.played + EVERY
		start()
	storm = G.damp(storm, 1.0 if kind == "rain" and t < length - 4 else 0.0, .8, dt)
	rain.visible = storm > .01
	rain_mat.set_shader_parameter("on", storm)
	rain_mat.set_shader_parameter("t_game", G.time)
	rain_mat.set_shader_parameter("cam", G.main.cam.global_position)
	G.sfx.set_loop("rain", storm * .5)
	flash = maxf(0, flash - dt * 3)
	_update_pickups(dt, P)
	if kind == "": return
	t += dt
	match kind:
		"rain": _rain(dt, P)
		"spout": _spout(dt)
		"tsunami": _tsunami(dt)
		"squad": _squad(dt, P)
		"meteors": _meteors(dt, P)
	if t >= length and not (kind == "squad" and data.get("busy", false)): end()

# ---------------------------------------------------------------- rain
func _rain(dt: float, P) -> void:
	var rate := scale_l(.0012) / 60.0 # about 7% of everything drained so far, over the storm
	var got := _take(rate * dt * storm)
	rain_paid += got
	rain_pay_t += dt
	if rain_pay_t > 10:
		rain_pay_t = 0
		G.popup("The rain brought in " + G.vol(rain_paid))
		rain_paid = 0.0
	# drops on the water around you
	for i in 3:
		if randf() < dt * 12 * storm:
			var x: float = P.x + (randf() - .5) * 30
			var z: float = P.z + (randf() - .5) * 30
			var w := G.surface_at(x, z)
			if w.size(): G.fx.ripple(Vector3(x, w[0], z), .6, .6, .35, .05)
	if randf() < dt * .07 and t > 5 and t < length - 8:
		flash = 1.0
		G.sfx.play("thunder")

# ---------------------------------------------------------------- waterspout
func _spout(dt: float) -> void:
	var travel := 22.0
	var u := clampf(t / travel, 0, 1)
	var p: Vector2 = data.from.lerp(data.to, G.smooth(u))
	var gy := G.ground_at(p.x, p.y)
	var w := G.surface_at(p.x, p.y)
	var base: float = w[0] if w.size() else gy
	var grow := minf(1, t / 2.5) * (1.0 - clampf((t - travel - 1) / 3.0, 0, 1))
	data.node.position = Vector3(p.x, base + 30 * grow, p.y)
	data.node.scale = Vector3(grow, maxf(.01, grow), grow)
	data.node.rotation.y += dt * 2
	if grow > .1 and randf() < dt * 40:
		var a := randf() * TAU
		G.fx.emit(Vector3(p.x + cos(a) * 2, base + .2, p.y + sin(a) * 2), Vector3(-sin(a) * 6, 3 + randf() * 6, cos(a) * 6), 1.2, .35, Fx.FOAM if w.size() else Fx.SAND, -4, .5)
	if w.size() and randf() < dt * 3: G.fx.ripple(Vector3(p.x, w[0], p.y), 6, 1.5, .5, 1)
	if u >= 1 and not data.paid:
		data.paid = true
		var got := _take(scale_l(.04))
		var pr: Vector3 = G.depot.pour_point()
		G.fx.big_splash(pr, 14)
		for q in 80: G.fx.emit(pr + Vector3(0, 3, 0), Vector3((randf() - .5) * 10, 2 + randf() * 8, (randf() - .5) * 10), 1.4, .3, Fx.WATER, -14, .4)
		G.sfx.splash(1)
		G.popup("The waterspout dumped " + G.vol(got) + " into the depot!")
	if t > travel + 4: length = minf(length, t)

# ---------------------------------------------------------------- tsunami
func _tsunami(dt: float) -> void:
	var travel := 20.0
	var u := clampf(t / travel, 0, 1)
	var shore: Vector2 = data.shore
	var dir: Vector2 = data.dir
	var p := shore - dir * (260 * (1 - u))
	var L: float = G.sea.L if G.sea else 0.0
	var r := lerpf(1.5, 7.0, G.smooth(u))
	var g: Node3D = data.node
	g.position = Vector3(p.x, L + r * .35, p.y)
	g.rotation.y = atan2(dir.x, dir.y)
	data.wave.scale = Vector3(r * 1.4, 1, r * 1.6) # tall, and stretched toward the shore: a steep front
	data.crest.position = Vector3(0, r * 1.3, r * .5)
	data.crest.scale = Vector3(1 + r * .25, 1, 1 + r * .25)
	for sprays in 3:
		if u >= 1 or randf() > dt * 30: continue
		var side := (randf() - .5) * 200
		var perp := Vector2(dir.y, -dir.x)
		var q := p + perp * side
		G.fx.emit(Vector3(q.x, L + r * 1.6, q.y), Vector3(dir.x * 7, 2 + randf() * 4, dir.y * 7), 1.2, .8, Fx.FOAM, -6, .5)
	if u >= 1 and not data.paid:
		data.paid = true
		var got := _take(scale_l(.05))
		var perp := Vector2(dir.y, -dir.x)
		for i in 14:
			var q := shore + perp * (i - 7) * 14
			var w := G.surface_at(q.x, q.y)
			G.fx.big_splash(Vector3(q.x, (w[0] if w.size() else G.ground_at(q.x, q.y)) + .2, q.y), 12)
			G.add_splash(q.x, q.y, 1.4)
		G.cam_shake = .6
		G.sfx.splash(1)
		G.popup("The tsunami washed " + G.vol(got) + " into the depot!")
		g.visible = false
		length = minf(length, t + 3)

# ---------------------------------------------------------------- the robot squad
func _start_squad() -> void:
	var M: Models = G.models
	var dp: Vector2 = G.depot.dump_point()
	var sc: int = G.depot.nearest_sea_cell()
	var shore := Vector2(G.vX(sc), G.vZ(sc)) if sc >= 0 else dp + Vector2(0, -40)
	var inland := dp + (dp - shore).normalized() * 45
	var bots: Array = []
	var cols := [Color("ff5b7a"), Color("ffd23c"), Color("3fbf7f"), Color("c86bff"), Color("2aa3e6")]
	for i in 5:
		var keys := {}
		var g := M.build(M.D.intern, keys)
		g.scale = Vector3.ONE * 1.3
		add_child(g)
		var r := {"g": g, "i": i, "phase": "in", "t": 0.0, "carry": 0.0}
		for k in keys: r[k.substr(2)] = keys[k]
		r["scoop"].visible = false
		# each squad member gets their own colour
		var body := StandardMaterial3D.new()
		body.albedo_color = cols[i]
		body.roughness = .32
		body.metallic = .3
		r.torso.get_child(0).material_override = body
		var off := Vector2((i - 2) * 1.6, 0)
		r.home = inland + off
		r.water = shore + off.rotated(atan2(shore.x - dp.x, shore.y - dp.y)) - (shore - dp).normalized() * 2
		r.depot = dp + off * .6
		r.pos = r.home + (inland - dp).normalized() * 20
		bots.append(r)
	data.bots = bots
	data.busy = true

func _walk(r: Dictionary, to: Vector2, dt: float, spd := 6.0) -> bool:
	var d: Vector2 = to - r.pos
	var arrived := d.length() < .4
	if not arrived:
		r.pos += d.normalized() * minf(d.length(), spd * dt)
		r.g.rotation.y = atan2(d.x, d.y)
	var tt = G.time * 10 + r.i
	r["legs.0"].rotation.x = sin(tt) * .7 if not arrived else 0.0
	r["legs.1"].rotation.x = -sin(tt) * .7 if not arrived else 0.0
	r.rig.position.y = absf(sin(tt)) * .06 if not arrived else 0.0
	return arrived

func _squad(dt: float, P) -> void:
	var all_gone := true
	for r in data.bots:
		var gy := G.ground_at(r.pos.x, r.pos.y)
		var w := G.surface_at(r.pos.x, r.pos.y)
		r.t += dt
		match r.phase:
			"in":
				if r.t > r.i * .4 and _walk(r, r.water, dt): r.phase = "scoop"; r.t = 0
			"scoop":
				r["arms.0"].rotation.x = -1.0 + sin(G.time * 16) * .15
				if randf() < dt * 20: G.fx.emit(Vector3(r.pos.x, (w[0] if w.size() else gy) + .1, r.pos.y) + Vector3(sin(r.g.rotation.y), 0, cos(r.g.rotation.y)), Vector3(0, 2, 0), .3, .12, Fx.WATER, -8)
				if r.t > 2.5:
					r.carry = _take_only(G.cap())
					r.phase = "back"; r.t = 0
			"back":
				r["arms.0"].rotation.x = -.6
				if _walk(r, r.depot, dt): r.phase = "pour"; r.t = 0
			"pour":
				r["arms.0"].rotation.x = -2.2
				if randf() < dt * 30: G.fx.emit(r.g.global_position + Vector3(0, 1.6, 0), Vector3((randf() - .5), 3, (randf() - .5)), .5, .15, Fx.WATER, -14)
				if r.t > 1.0:
					G.credit(r.carry)
					G.popup("+" + G.vol(r.carry) + " from the Robot Squad")
					G.sfx.play("coin")
					r.phase = "wave"; r.t = 0
			"wave":
				var to_p := Vector2(P.x - r.pos.x, P.z - r.pos.y)
				r.g.rotation.y = atan2(to_p.x, to_p.y)
				r["arms.1"].rotation.x = -2.8
				r["arms.1"].rotation.z = -.4 + sin(G.time * 9 + r.i) * .5
				r["legs.0"].rotation.x = 0; r["legs.1"].rotation.x = 0
				if r.t > 4.5: r.phase = "out"; r.t = 0
			"out":
				r["arms.1"].rotation.x = 0
				r["arms.1"].rotation.z = 0
				if _walk(r, r.home + (r.home - r.depot).normalized() * 40, dt, 7.0): r.phase = "gone"; r.g.visible = false
		if r.phase != "gone": all_gone = false
		r.g.position = Vector3(r.pos.x, maxf(gy, w[0] - .9 if w.size() else gy), r.pos.y)
	# once they've all poured, one speaks for the squad
	var waving: Array = data.bots.filter(func(r): return r.phase == "wave")
	if waving.size() and not data.has("speech"):
		var l := Label3D.new()
		l.text = "Thanks for all the hard work!"
		l.font = G.ui_fonts.baloo800
		l.font_size = 64
		l.pixel_size = .01
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color.WHITE
		l.outline_size = 18
		l.outline_modulate = Color(0.05, .1, .2, .85)
		add_child(l)
		data.speech = l
		G.sfx.play("buy")
	if data.has("speech") and is_instance_valid(data.speech):
		var c: Dictionary = data.bots[2]
		data.speech.global_position = c.g.global_position + Vector3(0, 3.4, 0)
		data.speech.visible = waving.size() > 0
	if all_gone:
		data.busy = false
		length = minf(length, t)

func _take_only(liters: float) -> float:
	return G.take_liters(G.sea, liters) if G.sea else 0.0

# ---------------------------------------------------------------- meteors and bottles: things to collect
func _meteors(dt: float, P) -> void:
	data.next -= dt
	if data.next <= 0 and data.left > 0:
		data.left -= 1
		data.next = 2.5 + randf() * 2.5
		var a := randf() * TAU
		var r := 15 + randf() * 65
		var x: float = P.x + cos(a) * r
		var z: float = P.z + sin(a) * r
		var w := G.surface_at(x, z)
		var y: float = w[0] if w.size() else G.ground_at(x, z)
		var from := Vector3(x + 120, y + 160, z - 60)
		data.falling.append({"from": from, "to": Vector3(x, y, z), "t": 0.0})
	var i: int = data.falling.size() - 1
	while i >= 0:
		var m: Dictionary = data.falling[i]
		m.t += dt / 1.6
		var p: Vector3 = m.from.lerp(m.to, m.t)
		for q in 3: G.fx.emit(p + Vector3((randf() - .5) * .4, (randf() - .5) * .4, (randf() - .5) * .4), Vector3(0, 0, 0), .5, .5 - q * .1, [1, .7 + randf() * .3, .3], 0, 1, 2)
		if m.t >= 1:
			data.falling.remove_at(i)
			var to: Vector3 = m.to
			for q in 40:
				var a := randf() * TAU
				G.fx.emit(to + Vector3(0, .3, 0), Vector3(cos(a) * 5, 2 + randf() * 5, sin(a) * 5), .8, .25, [1, .8, .35], -8, .8)
			G.sfx.play("land_3")
			_pickup(to, "star", 10 + G.income() * 15)
		i -= 1

func _wash_up_bottles() -> void:
	var P = G.player
	var placed := 0
	for tries in 200:
		if placed >= 8: break
		var a := randf() * TAU
		var r := 6 + randf() * 60
		var x: float = P.x + cos(a) * r
		var z: float = P.z + sin(a) * r
		if not G.surface_at(x, z).is_empty(): continue
		# on dry sand, but right by the water
		var near := false
		for d in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
			if G.surface_at(x + d.x, z + d.y).size(): near = true
		if not near: continue
		_pickup(Vector3(x, G.ground_at(x, z), z), "bottle", 5 + G.income() * 10)
		placed += 1
	if placed == 0: # no beach nearby: they bob up right next to you
		for i in 5: _pickup(Vector3(P.x + (randf() - .5) * 16, G.ground_at(P.x, P.z), P.z + (randf() - .5) * 16), "bottle", 5 + G.income() * 10)

func _pickup(at: Vector3, what: String, value: float) -> void:
	var n := Node3D.new()
	add_child(n)
	if what == "star":
		var m := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(.5, .7, .5)
		m.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1, .85, .4)
		mat.emission_enabled = true
		mat.emission = Color(1, .75, .3)
		mat.emission_energy_multiplier = 2.0
		m.material_override = mat
		n.add_child(m)
		var m2 := m.duplicate()
		m2.rotation.x = PI
		m2.position.y = -.35
		n.add_child(m2)
	else:
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(.4, .75, .5, .55)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = .1
		var b := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = .1; c.bottom_radius = .1; c.height = .42
		b.mesh = c
		b.material_override = glass
		n.add_child(b)
		var neck := MeshInstance3D.new()
		var nc := CylinderMesh.new()
		nc.top_radius = .04; nc.bottom_radius = .1; nc.height = .16
		neck.mesh = nc
		neck.material_override = glass
		neck.position.y = .29
		n.add_child(neck)
		var cork := MeshInstance3D.new()
		var ck := CylinderMesh.new()
		ck.top_radius = .045; ck.bottom_radius = .04; ck.height = .07
		cork.mesh = ck
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color("a0703c")
		cork.material_override = cm
		cork.position.y = .4
		n.add_child(cork)
		var paper := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = .05; pc.bottom_radius = .05; pc.height = .3
		paper.mesh = pc
		var pmm := StandardMaterial3D.new()
		pmm.albedo_color = Color("f1e3c0")
		paper.material_override = pmm
		n.add_child(paper)
		n.rotation = Vector3(PI / 2 - .2, randf() * TAU, 0)
	pickups.append({"node": n, "pos": at, "what": what, "value": value, "t": 0.0})

func _update_pickups(dt: float, P) -> void:
	var i := pickups.size() - 1
	while i >= 0:
		var p: Dictionary = pickups[i]
		p.t += dt
		var at: Vector3 = p.pos
		var w := G.surface_at(at.x, at.z)
		var y = (w[0] + .1) if w.size() else G.ground_at(at.x, at.z) + (.6 if p.what == "star" else .1)
		p.node.position = Vector3(at.x, y + (sin(G.time * 2 + at.x) * .15 if p.what == "star" else 0.0), at.z)
		if p.what == "star":
			p.node.rotation.y += dt * 2
			if randf() < dt * 4: G.fx.emit(p.node.position, Vector3(0, .8, 0), .8, .12, [1, .85, .4], 0, 1, 2)
		elif randf() < dt * .8: G.fx.emit(p.node.position + Vector3(0, .3, 0), Vector3(0, .5, 0), .7, .1, Fx.GOLD, 0, 1, 2)
		var near: bool = Vector2(P.x - at.x, P.z - at.z).length() < 1.8 and absf(P.y - y) < 3
		if near or p.t > 240:
			if near:
				G.S.coins += p.value
				G.sfx.play("secret")
				if p.what == "bottle": G.say("A message in a bottle: " + NOTES[randi() % NOTES.size()], 5)
				G.popup(("Star fragment" if p.what == "star" else "Message in a bottle") + " · +" + G.RD + G.money(p.value))
			p.node.queue_free()
			pickups.remove_at(i)
		i -= 1
