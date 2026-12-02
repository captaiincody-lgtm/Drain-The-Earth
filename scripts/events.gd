class_name Events
extends Node3D
## Every few minutes something happens (scripts/director.gd decides when, and what): a rainstorm that fills the depot, a waterspout or a tsunami
## that carries water in, a squad of helper robots, a meteor shower, or bottles washing up on the beach.

const EVERY := 720.0
const EVERY_MIN := 240.0 # something happens every 4–8 minutes of play
const EVERY_MAX := 480.0
var recent: Array = []
const KINDS := ["rain", "spout", "tsunami", "squad", "meteors", "bottles", "uncle", "starfall", "grandma", "prof", "dj", "mail"]
const NAMES := {"rain": "Rainstorm", "spout": "Waterspout", "tsunami": "Tsunami", "squad": "Robot Squad", "meteors": "Meteor Shower", "bottles": "Bottles Ashore", "uncle": "Uncle Bolt", "starfall": "Fallen Star", "grandma": "Granny Gears", "prof": "Professor Sprocket", "dj": "DJ Woofer", "mail": "Postbot"}
## robot visitors who walk up to you and want a word (Uncle Bolt has his own, fancier arrival)
const VISITORS := {
	"grandma": {"name": "Granny Gears", "hi": "Yoo-hoo! Come here, sweetie, I made you something!", "body": "b48fd8", "limb": "9a76c2", "speed": 2.6},
	"prof": {"name": "Professor Sprocket", "hi": "Fascinating! Young robot, a moment of your time!", "body": "f2f4f6", "limb": "c9d1da", "speed": 4.0},
	"dj": {"name": "DJ Woofer", "hi": "Yo yo yo! Who's ready to PARTY?", "body": "2b2d42", "limb": "ff4fa0", "speed": 5.0},
	"mail": {"name": "Postbot", "hi": "Special delivery! Sign here, please!", "body": "2a6fdb", "limb": "f2c14e", "speed": 6.0},
}
var alien_carry := false # carrying the alien bottle to the depot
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

## how much water an event brings in: worth about `secs` of play at this point in the game (the
## fixed reference in G.ref_income, not your own income), so events are a treat, not the economy
static func ev_liters(secs: float) -> float:
	return maxf(20.0, G.ref_income() * secs / maxf(G.machine_mult(), 1e-6))

func _take(liters: float) -> float:
	if G.sea == null: return 0.0
	var got := G.take_liters(G.sea, liters)
	G.credit(got, "machine")
	return got

func start(k := "") -> void:
	if k == "":
		var opts: Array = KINDS.filter(func(x): return x != last and not recent.has(x))
		if opts.is_empty(): opts = KINDS.filter(func(x): return x != last)
		k = opts[randi() % opts.size()]
		if G.night > .5 and last != "starfall" and randf() < .35: k = "starfall" # stars fall at night
	if G.sea == null and k in ["rain", "spout", "tsunami", "squad"]: k = "meteors"
	end()
	kind = k
	last = k
	recent.append(k)
	if recent.size() > 3: recent.pop_front()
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
		"uncle":
			length = 150.0
			_start_uncle()
		"grandma", "prof", "dj", "mail":
			length = 150.0
			_start_visitor(k)
		"starfall":
			length = 240.0
			_start_starfall()
		"bottles":
			length = 90.0
			_wash_up_bottles()
			G.say("Bottles are washing up on the beach! There are messages inside.", 6)

## DJ Woofer's party is on: everybody dances
func partying() -> bool: return kind == "dj" and data.has("vis") and String(data.vis.phase) == "party"

func end() -> void:
	if kind == "rain" and G.night < .5: G.rainbow = 1.0 # the sun comes out: a double rainbow
	var who = data.get("uncle", data.get("vis"))
	if who != null and who.phase in ["drop", "in"] and not data.get("offered", true) and kind != "":
		var m: Array = G.S.get("missed", [])
		if not m.has(kind): m.append(kind)
		G.S.missed = m
		G.say("%s couldn't find you, and will come back another time." % NAMES[kind], 5)
	if data.has("node") and is_instance_valid(data.node): data.node.queue_free()
	for r in data.get("bots", []):
		if is_instance_valid(r.g): r.g.queue_free()
	if data.has("speech") and is_instance_valid(data.speech): data.speech.queue_free()
	if data.has("uncle") and is_instance_valid(data.uncle.g): data.uncle.g.queue_free()
	if data.has("vis") and is_instance_valid(data.vis.g): data.vis.g.queue_free()
	if data.has("bottle") and is_instance_valid(data.bottle): data.bottle.queue_free()
	alien_carry = false
	if kind == "dj": G.sfx.party(false)
	kind = ""
	data = {}

func update(dt: float, P) -> void:
	var S: Dictionary = G.S
	Director.update(dt, P)
	if G.menu_open: dt = 0.0 # nothing runs out while you're shopping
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
		"uncle": _uncle(dt, P)
		"grandma", "prof", "dj", "mail": _visitor(dt, P)
		"starfall": _starfall(dt, P)
	if t >= length and not (kind == "squad" and data.get("busy", false)): end()

# ---------------------------------------------------------------- rain
func _rain(dt: float, P) -> void:
	var rate := ev_liters(90) / 60.0 # about a minute and a half of play, over the storm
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
		var got := _take(ev_liters(120))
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
		var got := _take(ev_liters(150))
		var perp := Vector2(dir.y, -dir.x)
		_surf(P_ref(), shore, dir)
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

func P_ref(): return G.player

## if you're in the water (or on the beach right by it) when the tsunami arrives, you ride it in
func _surf(P, shore: Vector2, dir: Vector2) -> void:
	if P == null or P.ride != null: return
	var L: float = G.sea.L if G.sea else 0.0
	var d := Vector2(P.x, P.z).distance_to(shore)
	if d > 70 or P.y > L + 3: return
	P.vx = dir.x * 30; P.vz = dir.y * 30; P.vy = 11
	P.onG = false; P.swim = false
	G.robot.AN.flip = 1
	G.robot.AN.happy = 3
	G.earn_gems(1, "events")
	G.popup("Surf's up! You rode the tsunami in · +1 gem")

# ---------------------------------------------------------------- the robot squad
## E near one of them: join in. They haul three times as much and pump you up for a while
func squad_near(P) -> bool:
	if kind != "squad" or data.get("joined", false): return false
	for r in data.get("bots", []):
		if r.phase in ["in", "scoop", "back"] and Vector2(P.x - r.pos.x, P.z - r.pos.y).length() < 4.0: return true
	return false

func join_squad() -> void:
	data.joined = true
	Fun.add_boost("pump", 45)
	G.sfx.play("buy")
	G.robot.AN.happy = 2.5
	G.say("You joined the Robot Squad! They work three times harder with you along (and your pump gets a boost).", 6)
	for r in data.bots:
		for q in 8: G.fx.emit(r.g.global_position + Vector3(0, 2.2, 0), Vector3((randf() - .5) * 3, 2 + randf() * 2, (randf() - .5) * 3), .8, .16, Fx.CONF[randi() % 5], -6, 1)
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
		g.visible = true # (the intern template is built hidden: the squad was invisible)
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
					r.carry = _take_only(maxf(G.cap(), ev_liters(6)))
					r.phase = "back"; r.t = 0
			"back":
				r["arms.0"].rotation.x = -.6
				if _walk(r, r.depot, dt): r.phase = "pour"; r.t = 0
			"pour":
				r["arms.0"].rotation.x = -2.2
				if randf() < dt * 30: G.fx.emit(r.g.global_position + Vector3(0, 1.6, 0), Vector3((randf() - .5), 3, (randf() - .5)), .5, .15, Fx.WATER, -14)
				if r.t > 1.0:
					if data.get("joined", false):
						r.carry += _take_only(r.carry * 2)
					G.credit(r.carry, "machine")
					G.popup("+" + G.vol(r.carry) + " from the Robot Squad")
					G.sfx.coin()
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

# ---------------------------------------------------------------- Uncle Bolt: suit, sunglasses, money
func _start_uncle() -> void:
	var M: Models = G.models
	var P = G.player
	var keys := {}
	var g := M.build(M.D.intern, keys)
	g.scale = Vector3.ONE * 1.35
	g.visible = true
	add_child(g)
	var r := {"g": g, "i": 0, "phase": "drop", "t": 0.0, "talked": false, "alt": 38.0}
	for k in keys: r[k.substr(2)] = keys[k]
	r["scoop"].visible = false
	# the suit: charcoal, with a white shirt, a red tie and gold cufflinks
	var suit := StandardMaterial3D.new()
	suit.albedo_color = Color("2a2d36")
	suit.roughness = .5
	r.torso.get_child(0).material_override = suit
	for a in ["arms.0", "arms.1", "legs.0", "legs.1"]:
		for c in r[a].find_children("*", "MeshInstance3D", true, false): (c as MeshInstance3D).material_override = suit
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f4f4f0")
	var shirt := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(.26, .34, .02)
	shirt.mesh = sm
	shirt.material_override = white
	r.torso.add_child(shirt)
	var aabb: AABB = (r.torso.get_child(0) as MeshInstance3D).get_aabb()
	shirt.position = Vector3(0, aabb.get_center().y + aabb.size.y * .2, aabb.end.z + .005)
	var tie := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(.07, .28, .025)
	tie.mesh = tm
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("d4243a")
	tie.material_override = red
	tie.position = shirt.position + Vector3(0, -.02, .01)
	r.torso.add_child(tie)
	# sunglasses on his face screen
	var head: Node3D = r.head
	var habb := AABB()
	var first := true
	for c in head.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var bb: AABB = (head.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		habb = bb if first else habb.merge(bb)
		first = false
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("0b0b0e")
	black.roughness = .1
	black.metallic = .5
	var fz := habb.end.z + .02
	var fy := habb.get_center().y - habb.size.y * .02
	for s in [-1, 1]:
		var lens := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(habb.size.x * .34, habb.size.y * .22, .03)
		lens.mesh = lm
		lens.material_override = black
		lens.position = Vector3(s * habb.size.x * .2, fy, fz)
		head.add_child(lens)
	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(habb.size.x * .9, .03, .03)
	bridge.mesh = bm
	bridge.material_override = black
	bridge.position = Vector3(0, fy + habb.size.y * .08, fz)
	head.add_child(bridge)
	# his own Heli-brella: gold and black, naturally
	var br := Node3D.new()
	r["arms.1"].add_child(br)
	br.position = Vector3(0, -.45, 0)
	br.rotation.x = PI
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = .025; pm.bottom_radius = .025; pm.height = 1.4
	pole.mesh = pm
	pole.material_override = black
	pole.position.y = .7
	br.add_child(pole)
	var rotor := Node3D.new()
	rotor.position.y = 1.4
	br.add_child(rotor)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("f2c14e")
	gold.metallic = .6
	gold.roughness = .3
	for k in 8:
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0; cm.bottom_radius = .5; cm.height = .35; cm.radial_segments = 3
		seg.mesh = cm
		seg.material_override = gold if k % 2 == 0 else black
		seg.rotation.y = k * TAU / 8
		seg.position = Vector3(sin(k * TAU / 8) * .45, 0, cos(k * TAU / 8) * .45)
		seg.scale = Vector3(1, 1, 1.6)
		rotor.add_child(seg)
	r.brella = br
	r.rotor = rotor
	# he lands a few steps from you
	var a := randf() * TAU
	r.pos = Vector2(P.x + cos(a) * 5, P.z + sin(a) * 5)
	if not G.surface_at(r.pos.x, r.pos.y).is_empty(): r.pos = Vector2(P.x, P.z) + Vector2(0, 5)
	data.uncle = r
	data.offered = false
	var l := Label3D.new()
	l.text = "Hey kiddo! Come say hi to your favorite uncle."
	l.font = G.ui_fonts.baloo800 if G.ui_fonts else null
	l.font_size = 40
	l.pixel_size = .01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 16
	l.outline_modulate = Color(0.05, .1, .2, .85)
	add_child(l)
	data.speech = l
	G.say("Your rich robot uncle, Uncle Bolt, is dropping in! Go say hi (walk up to him and press E).", 7)

func _uncle(dt: float, P) -> void:
	var r: Dictionary = data.uncle
	r.t += dt
	var gy := G.ground_at(r.pos.x, r.pos.y)
	var w := G.surface_at(r.pos.x, r.pos.y)
	var to_p := Vector2(P.x - r.pos.x, P.z - r.pos.y)
	var fly := 0.0 # how high above the ground he is, under his Heli-brella
	match r.phase:
		"drop":
			r.alt = maxf(0, r.alt - dt * (6.0 if r.alt > 4 else 3.0))
			fly = r.alt
			r.brella.visible = true
			r.rotor.rotation.y += dt * 22
			r["arms.1"].rotation.x = -3.0
			r["legs.0"].rotation.x = sin(G.time * 3) * .2
			r["legs.1"].rotation.x = -sin(G.time * 3) * .2
			r.g.rotation.y = atan2(to_p.x, to_p.y)
			if randf() < dt * 20: G.fx.emit(r.g.global_position + Vector3((randf() - .5) * 1.4, 2.5, (randf() - .5) * 1.4), Vector3(0, -5, 0), .4, .1, Fx.FOAM, 0, 1)
			if r.alt <= 0:
				r.phase = "in"
				r.brella.visible = false
				G.sfx.play("land_1")
				for q in 16: G.fx.emit(r.g.global_position + Vector3(0, .1, 0), Vector3((randf() - .5) * 5, .5 + randf(), (randf() - .5) * 5), .6, .25, Fx.SAND, -1, 2)
		"in":
			# he follows you around (at a dignified stroll) until you talk to him
			if to_p.length() > 3.2: _walk(r, Vector2(P.x, P.z) - to_p.normalized() * 3.0, dt, 5.5 if to_p.length() < 30 else 12.0)
			else:
				r.g.rotation.y = atan2(to_p.x, to_p.y)
				r["legs.0"].rotation.x = 0; r["legs.1"].rotation.x = 0
				r["arms.1"].rotation.x = -2.6 + sin(G.time * 8) * .2 # a big wave
		"bye":
			# a wave goodbye, then up and away under his Heli-brella
			if r.t < 2.5:
				r["arms.0"].rotation.x = -2.6 + sin(G.time * 8) * .3
			else:
				r["arms.0"].rotation.x = 0
				r.brella.visible = true
				r["arms.1"].rotation.x = -3.0
				r.rotor.rotation.y += dt * 26
				r.alt += dt * minf(10.0, (r.t - 2.5) * 4)
				r.pos += Vector2(.6, .3) * dt * minf(6.0, r.t - 2.5)
				if randf() < dt * 20 and r.alt < 6: G.fx.emit(r.g.global_position + Vector3((randf() - .5) * 2, .1, (randf() - .5) * 2), Vector3((randf() - .5) * 5, .6, (randf() - .5) * 5), .6, .24, Fx.SAND, -1, 2)
				if r.alt > 60: length = minf(length, t)
			fly = r.alt
	r.g.position = Vector3(r.pos.x, maxf(gy, w[0] - .9 if w.size() else gy) + fly, r.pos.y)
	if data.has("speech") and is_instance_valid(data.speech):
		data.speech.global_position = r.g.global_position + Vector3(0, 3.3, 0)
		data.speech.visible = to_p.length() < 40

func talk_uncle() -> void:
	if data.get("offered", true): return
	data.offered = true
	if VISITORS.has(kind): _visitor_talk()
	else: _uncle_offer()

## someone's waiting to talk to you (Uncle Bolt or another visitor)
func uncle_near(P) -> bool:
	var r = data.get("uncle", data.get("vis"))
	if r == null or r.phase != "in" or data.get("offered", true): return false
	return Vector2(P.x - r.pos.x, P.z - r.pos.y).length() < 3.6

func visitor_name() -> String:
	return String(VISITORS[kind].name) if VISITORS.has(kind) else "Uncle Bolt"

# ---------------------------------------------------------------- the other visitors
func _vmat(c: String, rough := .45, metal := .2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c)
	m.roughness = rough
	m.metallic = metal
	return m

func _vbox(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi

func _vsph(p: Node3D, r: float, pos: Vector3, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r; s.height = 2 * r; s.radial_segments = 12; s.rings = 6
	mi.mesh = s
	mi.material_override = m
	mi.position = pos
	mi.scale = sc
	p.add_child(mi)
	return mi

func _start_visitor(k: String) -> void:
	var V: Dictionary = VISITORS[k]
	var M: Models = G.models
	var P = G.player
	var keys := {}
	var g := M.build(M.D.intern, keys)
	g.scale = Vector3.ONE * (1.2 if k == "grandma" else 1.3)
	g.visible = true
	add_child(g)
	var r := {"g": g, "i": 0, "phase": "in", "t": 0.0}
	for kk in keys: r[kk.substr(2)] = keys[kk]
	r["scoop"].visible = false
	r.torso.get_child(0).material_override = _vmat(V.body)
	for a in ["arms.0", "arms.1", "legs.0", "legs.1"]:
		for c in r[a].find_children("*", "MeshInstance3D", true, false): (c as MeshInstance3D).material_override = _vmat(V.limb)
	var head: Node3D = r.head
	var hb := AABB()
	var first := true
	for c in head.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var bb: AABB = (head.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		hb = bb if first else hb.merge(bb)
		first = false
	var top := hb.end.y
	var fz := hb.end.z + .02
	var cy := hb.get_center().y
	var torso: Node3D = r.torso
	var tb: AABB = (r.torso.get_child(0) as MeshInstance3D).get_aabb()
	match k:
		"grandma":
			var hair := _vmat("d9d9df", .9, 0)
			_vsph(head, .2, Vector3(0, top + .1, -.05), hair, Vector3(1, .8, 1))
			_vsph(head, .14, Vector3(0, top + .1, -.25), hair) # the bun
			var rim := _vmat("c9a24a", .3, .7)
			for s in [-1, 1]:
				var gl := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = .07; tm.outer_radius = .09
				gl.mesh = tm
				gl.material_override = rim
				gl.rotation.x = PI / 2
				gl.position = Vector3(s * hb.size.x * .2, cy + .02, fz)
				head.add_child(gl)
			# a shawl over the shoulders, and a ball of yarn with needles in one hand
			var shawl := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = tb.size.x * .35; cm.bottom_radius = tb.size.x * .75; cm.height = tb.size.y * .45
			shawl.mesh = cm
			shawl.material_override = _vmat("e86aa2", 1, 0)
			shawl.position = Vector3(0, tb.end.y - tb.size.y * .2, 0)
			torso.add_child(shawl)
			var yarn := _vsph(r["arms.0"], .12, Vector3(0, -.62, .05), _vmat("ff9ab8", 1, 0))
			for s in [-1, 1]:
				var nd := MeshInstance3D.new()
				var nm := CylinderMesh.new()
				nm.top_radius = .01; nm.bottom_radius = .01; nm.height = .35
				nd.mesh = nm
				nd.material_override = _vmat("c9a24a", .3, .7)
				nd.position = Vector3(s * .03, .05, 0)
				nd.rotation.z = s * .5
				yarn.add_child(nd)
			var cane := MeshInstance3D.new()
			var ccm := CylinderMesh.new()
			ccm.top_radius = .025; ccm.bottom_radius = .025; ccm.height = .9
			cane.mesh = ccm
			cane.material_override = _vmat("7a4a2a", .6, 0)
			cane.position = Vector3(0, -.95, .05)
			r["arms.1"].add_child(cane)
		"prof":
			_vbox(torso, Vector3(tb.size.x * 1.08, tb.size.y * 1.02, tb.size.z * 1.08), tb.get_center() + Vector3(0, -.02, 0), _vmat("ffffff", .8, 0)) # lab coat
			_vbox(torso, Vector3(.05, tb.size.y * .9, .02), tb.get_center() + Vector3(0, 0, tb.end.z * 1.09 + .005), _vmat("3d8bd8", .5, 0)) # tie
			var gog := _vmat("ffb43c", .1, .4)
			for s in [-1, 1]: _vsph(head, .09, Vector3(s * hb.size.x * .2, cy + .03, fz + .02), gog, Vector3(1, 1, .5))
			_vbox(head, Vector3(hb.size.x * 1.02, .05, hb.size.z * 1.02), Vector3(0, cy + .03, hb.get_center().z), _vmat("3a3a3a", .7, 0))
			var hair := _vmat("f4f4f4", .9, 0)
			for s in [-1, 1]: _vsph(head, .14, Vector3(s * hb.size.x * .5, top - .05, -.05), hair, Vector3(.8, 1.2, 1)) # wild sideburns
		"dj":
			var ph := _vmat("1a1a1a", .3, .5)
			for s in [-1, 1]: _vsph(head, .12, Vector3(s * hb.size.x * .55, cy, 0), ph, Vector3(.6, 1, 1)) # headphones
			var band := MeshInstance3D.new()
			var tm2 := TorusMesh.new()
			tm2.inner_radius = hb.size.x * .52; tm2.outer_radius = hb.size.x * .58
			band.mesh = tm2
			band.material_override = ph
			band.rotation.z = PI / 2
			band.position.y = cy
			head.add_child(band)
			var bx := _vbox(r["arms.1"], Vector3(.5, .3, .18), Vector3(0, -.68, .05), _vmat("ff4fa0", .4, .2)) # the boombox
			for s in [-1, 1]: _vsph(bx, .09, Vector3(s * .14, 0, .09), _vmat("1a1a1a", .3, .3), Vector3(1, 1, .4))
			_vbox(head, Vector3(hb.size.x * .9, .08, .04), Vector3(0, cy + .05, fz), _vmat("111111", .1, .5)) # shades
		"mail":
			var cap := _vmat("2a6fdb", .5, 0)
			var hat := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = hb.size.x * .45; hm.bottom_radius = hb.size.x * .5; hm.height = .16
			hat.mesh = hm
			hat.material_override = cap
			hat.position = Vector3(0, top + .08, 0)
			head.add_child(hat)
			_vbox(head, Vector3(hb.size.x * .6, .03, .2), Vector3(0, top + .01, hb.end.z), _vmat("1a1a1a", .3, 0)) # the peak
			var bag := _vbox(torso, Vector3(.22, .26, .12), Vector3(tb.end.x + .08, tb.get_center().y - .05, .05), _vmat("8a5a2b", .8, 0))
			_vbox(bag, Vector3(.18, .02, .1), Vector3(0, .1, .02), _vmat("f4f4f0", .8, 0)) # letters poking out
	# they walk in from a little way off
	var a := randf() * TAU
	r.pos = Vector2(P.x + cos(a) * 22, P.z + sin(a) * 22)
	if not G.surface_at(r.pos.x, r.pos.y).is_empty(): r.pos = Vector2(P.x, P.z) + Vector2(0, 22)
	data.vis = r
	data.offered = false
	var l := Label3D.new()
	l.text = String(V.hi)
	l.font = G.ui_fonts.baloo800 if G.ui_fonts else null
	l.font_size = 40
	l.pixel_size = .01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 16
	l.outline_modulate = Color(0.05, .1, .2, .85)
	add_child(l)
	data.speech = l
	G.say("%s has come to visit! Walk up and press E to say hi." % V.name, 7)

func _visitor(dt: float, P) -> void:
	var r: Dictionary = data.vis
	var V: Dictionary = VISITORS[kind]
	r.t += dt
	var to_p := Vector2(P.x - r.pos.x, P.z - r.pos.y)
	match r.phase:
		"in":
			if to_p.length() > 3.0: _walk(r, Vector2(P.x, P.z) - to_p.normalized() * 2.8, dt, float(V.speed) * (1.0 if to_p.length() < 30 else 3.0))
			else:
				r.g.rotation.y = atan2(to_p.x, to_p.y)
				r["legs.0"].rotation.x = 0; r["legs.1"].rotation.x = 0
				if kind != "dj": r["arms.1"].rotation.x = -2.6 + sin(G.time * 6) * .2
			if kind == "dj": # always dancing
				r.rig.position.y = absf(sin(G.time * 8)) * .12
				r["arms.0"].rotation.x = -2.4 + sin(G.time * 8) * .5
				r.g.rotation.y += sin(G.time * 4) * dt * 2
		"party":
			var beat := G.time * TAU * 124.0 / 60.0 / 2 # (in time with the party song)
			r.rig.position.y = absf(sin(beat)) * .18
			r["arms.0"].rotation.x = -2.6 + sin(beat) * .6
			r["arms.1"].rotation.x = -2.6 - sin(beat) * .6
			r.g.rotation.y += dt * 2.5
			if randf() < dt * 6: G.fx.emit(r.g.global_position + Vector3(randf_range(-3, 3), 3 + randf() * 2, randf_range(-3, 3)), Vector3((randf() - .5) * 2, 1, (randf() - .5) * 2), 1.6, .2, Fx.CONF[randi() % 5], -2, .6)
			# fireworks the whole way through, high over the island (a big finale at the end)
			data.fw_t = float(data.get("fw_t", 0.0)) - dt
			if data.fw_t <= 0 and G.world_life:
				var finale: bool = r.t > 52
				for q in (3 if finale else (2 if randf() < .25 else 1)): G.world_life.fw.launch_ahead(230, 360, 60, 110, q * .15)
				data.fw_t = randf_range(.25, .5) if finale else randf_range(.55, 1.2)
			if r.t > 60:
				r.phase = "bye"; r.t = 0
				data.speech.text = "Peace out, little buddy!"
				G.sfx.party(false)
		"bye":
			r["arms.1"].rotation.x = -2.6 + sin(G.time * 8) * .3 if r.t < 2 else 0.0
			if r.t > 2:
				var away := Vector2(r.pos.x - P.x, r.pos.y - P.z).normalized()
				_walk(r, r.pos + away * 5, dt, float(V.speed) * 1.5)
			if r.t > 9: length = minf(length, t)
	var gy := G.ground_at(r.pos.x, r.pos.y)
	var w := G.surface_at(r.pos.x, r.pos.y)
	r.g.position = Vector3(r.pos.x, maxf(gy, w[0] - .9 if w.size() else gy), r.pos.y)
	if data.has("speech") and is_instance_valid(data.speech):
		data.speech.global_position = r.g.global_position + Vector3(0, 3.2, 0)
		data.speech.visible = to_p.length() < 40

const FACTS := [
	"The deepest point in the ocean is about 10,935 metres down. You could stack 24 Empire State Buildings in it!",
	"About 97% of all the water on Earth is in the oceans.",
	"Sea water is about 3.5% salt. Your refinery has noticed.",
	"The Pacific is bigger than all the land on Earth put together.",
	"Some deep-sea creatures make their own light. It's called bioluminescence!",
	"Sound travels about four times faster in water than in air.",
	"The average depth of the ocean is about 3,700 metres.",
]
func _visitor_talk() -> void:
	var r: Dictionary = data.vis
	var S: Dictionary = G.S
	G.sfx.play("level")
	G.robot.AN.happy = 2.5
	match kind:
		"grandma":
			# a knitted gift you don't have yet (and cookies if you've got them all)
			var have: Array = S.get("knits", [])
			var left := G.KNITS.filter(func(it): return not have.has(it[0]))
			if left.is_empty():
				G.earn_gems(5, "visitors")
				data.speech.text = "I baked you some oil cookies, dear!"
				G.say("Granny Gears gave you a tin of oil cookies: +5 gems.", 6)
			else:
				var it: Array = left[randi() % left.size()]
				have.append(it[0])
				S.knits = have
				match String(it[3]):
					"hat":
						if not S.hats.has("knit"): S.hats.append("knit")
						S.hat = "knit"
					"charm": S.wear.charm = it[0]
					_: S.wear[it[3]] = true
				data.speech.text = "There! Don't you look cozy."
				G.say("Granny Gears knitted you a %s! %s (Take it off or put it on in Workshop › Customize.)" % [it[1], it[2]], 8)
				for q in 30: G.fx.emit(G.robot.global_position + Vector3(0, 2, 0), Vector3((randf() - .5) * 3, 2 + randf() * 2, (randf() - .5) * 3), 1.0, .2, [1, .6, .8], -4, 1)
		"prof":
			var gems := 3 + randi() % 4
			G.earn_gems(gems, "visitors")
			data.speech.text = "Remarkable! Take these samples, for science!"
			G.say("Professor Sprocket: \"%s\" He hands you %d gems for your trouble." % [FACTS[randi() % FACTS.size()], gems], 9)
		"dj":
			r.phase = "party"
			r.t = 0
			Fun.add_boost("cash", 60)
			data.speech.text = "DROP THE BASS!"
			G.say("DJ Woofer is throwing a beach party! Double cash for a minute. Everybody dance!", 6)
			G.sfx.party(true)
			data.fw_t = 1.5
			return
		"mail":
			# he's dropped the parcel somewhere on the way: go and find it
			var welcome: bool = S.get("welcome", false)
			S.welcome = false
			var v := 20.0 if welcome else roundf(maxf(20.0, G.ref_income() * 90))
			var at := _parcel_spot(G.player)
			_pickup(at, "parcel", v)
			pickups[pickups.size() - 1]["welcome"] = welcome
			data.speech.text = "Oops! It fell off my cart back there!"
			G.say(("Postbot: \"Welcome to the beach! The neighbours sent you a parcel... which I dropped on the way. It's just over there!\"" if welcome else "Postbot: \"Parcel for you! It, uh, fell off the cart. It's somewhere back there.\"") + " Follow the marker.", 8)
	G.main.save()
	r.phase = "bye"
	r.t = 0

## the two most expensive things you could buy right now (picked from the top few, at random)
func _uncle_offer() -> void:
	var S: Dictionary = G.S
	var c: Array = []
	if S.armMax + 1 < G.ARMS.size():
		var i: int = S.armMax + 1
		c.append({"n": String(G.ARMS[i].n), "d": "A whole new pump arm.", "cost": float(G.ARMS[i].c), "do": func(): S.armMax = i; S.arm = i})
	if S.tankMax + 1 < G.TANKS.size():
		var i: int = S.tankMax + 1
		c.append({"n": String(G.TANKS[i].n), "d": "A whole new back tank.", "cost": float(G.TANKS[i].c), "do": func(): S.tankMax = i; S.tank = i})
	for line in ["arm", "tank"]:
		var ix: int = S.arm if line == "arm" else S.tank
		var p := G.parts_of(line, ix)
		for d in (G.ARM_PARTS if line == "arm" else G.TANK_PARTS):
			var k: String = d[0]
			if p[k] >= d[3]: continue
			c.append({"n": String(d[1]) + " (level %d)" % (p[k] + 1), "d": String(d[2]), "cost": G.part_cost(line, ix, k, p[k]), "do": func(): G.parts_of(line, ix)[k] += 1})
	var lists: Array = G.ROBOT_UP + G.DEPOT_UP + G.RANGE_UP + G.FUN_UP
	if S.jet: lists += G.JET_UP
	for u in lists:
		var k: String = u.k
		if S[k] >= u.max or (u.has("need") and not G.has_pet()) or k in ["portal", "jet", "drain"]: continue
		c.append({"n": String(u.n) + (" (level %d)" % (S[k] + 1) if u.max > 1 else ""), "d": String(u.d), "cost": float(u.cost.call(S[k])), "do": func():
			S[k] += 1
			if k == "petCrab": S.pet = "crab"
			if k == "petSlug": S.pet = "slug"})
	# nothing game-breaking: no Pocket Portal or Heli-brella, and nothing far beyond what you could
	# save up for yourself soon (a few times your money, or about fifteen minutes of income)
	var limit := maxf(maxf(S.coins * 4, G.ref_income() * 900), 600.0)
	c = c.filter(func(o): return o.cost < INF and o.cost <= limit and not o.get("op", false))
	c.sort_custom(func(a, b): return a.cost > b.cost)
	var top := c.slice(0, 5)
	top.shuffle()
	var opts := top.slice(0, 2)
	if opts.is_empty():
		data.uncle.phase = "bye"; data.uncle.t = 0
		G.say("Uncle Bolt: \"You've got everything already?! That's my kiddo.\"", 5)
		return
	data.speech.text = "So, what'll it be?"
	G.main.ui.uncle_dialog(opts, func(o):
		if o == null:
			data.speech.text = "Suit yourself, kiddo!"
		else:
			o.do.call()
			G.spill_excess()
			G.sfx.play("buy")
			G.robot.AN.happy = 3
			G.popup("Uncle Bolt bought you: " + String(o.n) + "!")
			data.speech.text = "Don't spend it all in one place!"
			for q in 50: G.fx.emit(data.uncle.g.global_position + Vector3(0, 2.5, 0), Vector3((randf() - .5) * 6, 3 + randf() * 5, (randf() - .5) * 6), 1.2, .2, Fx.GOLD, -8, 1)
		G.main.save()
		data.uncle.phase = "bye"
		data.uncle.t = 0)

# ---------------------------------------------------------------- a shooting star falls: an alien water bottle
func on_shooting_star(_a: Vector3, _b: Vector3) -> void:
	pass # (the sky shows it; the starfall event is the one that lands)

func _start_starfall() -> void:
	var P = G.player
	var a := randf() * TAU
	var to := Vector3.ZERO
	for k in 30:
		var r := 30 + randf() * 50
		var x: float = P.x + cos(a) * r
		var z: float = P.z + sin(a) * r
		to = Vector3(x, G.ground_at(x, z), z)
		if G.surface_at(x, z).is_empty(): break
		a += .7
	data.from = to + Vector3(260, 320, -140)
	data.to = to
	data.ft = 0.0
	data.landed = false
	G.say("A shooting star… it's coming down! It landed nearby. Go see what it is.", 7)

func _starfall(dt: float, P) -> void:
	if not data.landed:
		data.ft += dt / 3.0
		var p: Vector3 = data.from.lerp(data.to, data.ft)
		for q in 4: G.fx.emit(p + Vector3((randf() - .5), (randf() - .5), (randf() - .5)) * .6, Vector3.ZERO, .8, .9 - q * .15, [.7 + randf() * .3, .9, 1], 0, 1, 2)
		if data.ft >= 1:
			data.landed = true
			G.sfx.play("land_3")
			G.cam_shake = maxf(G.cam_shake, .5)
			for q in 70:
				var aa := randf() * TAU
				G.fx.emit(data.to + Vector3(0, .3, 0), Vector3(cos(aa) * 7, 3 + randf() * 6, sin(aa) * 7), 1.0, .3, [.6, 1, .8], -8, .8)
			data.bottle = _alien_bottle()
			add_child(data.bottle)
			data.bottle.position = data.to + Vector3(0, .5, 0)
			for q in 3: # star fragments scattered around the crater
				var aa := randf() * TAU
				var rr := 5 + randf() * 7
				var fx: float = data.to.x + cos(aa) * rr
				var fz: float = data.to.z + sin(aa) * rr
				_pickup(Vector3(fx, G.ground_at(fx, fz), fz), "star", roundf(maxf(3.0, G.ref_income() * 12)))
		return
	var b: Node3D = data.bottle
	b.rotation.y += dt * 1.5
	if randf() < dt * 6: G.fx.emit(b.global_position + Vector3(0, .5, 0), Vector3((randf() - .5) * .5, .8, (randf() - .5) * .5), .8, .12, [.5, 1, .7], 0, 1, 2)
	if not alien_carry:
		var gp: Vector3 = data.to
		var w := G.surface_at(gp.x, gp.z)
		b.position = Vector3(gp.x, (w[0] if w.size() else G.ground_at(gp.x, gp.z)) + .5 + sin(G.time * 2) * .1, gp.z)
		if Vector2(P.x - gp.x, P.z - gp.z).length() < 1.8 and absf(P.y - gp.y) < 4:
			alien_carry = true
			G.sfx.play("secret")
			G.say("An alien water bottle?! It sloshes with water from another world. Take it to the depot!", 6)
			length = maxf(length, t + 240)
	else:
		b.position = Vector3(P.x, P.y + 2.9 + sin(G.time * 3) * .1, P.z)
		if P.at_depot():
			var liters := ev_liters(60)
			var v := liters * G.machine_mult()
			G.earn(v, "events")
			G.S.bottles = int(G.S.get("bottles", 0)) + 1
			G.sfx.play("level")
			G.robot.AN.happy = 3
			G.popup("Alien water: %s from another world · +%s%s" % [G.vol(liters), G.RD, G.money(v)])
			for q in 60: G.fx.emit(b.global_position, Vector3((randf() - .5) * 5, 2 + randf() * 5, (randf() - .5) * 5), 1.2, .22, [.6, 1, .8], -8, 1)
			alien_carry = false
			length = minf(length, t)

func _alien_bottle() -> Node3D:
	var n := Node3D.new()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.55, 1, .75, .55)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.emission_enabled = true
	glass.emission = Color(.3, 1, .6)
	glass.emission_energy_multiplier = 1.4
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = .26; sm.height = .62
	body.mesh = sm
	body.material_override = glass
	n.add_child(body)
	var neck := MeshInstance3D.new()
	var nc := CylinderMesh.new()
	nc.top_radius = .05; nc.bottom_radius = .09; nc.height = .25
	neck.mesh = nc
	neck.material_override = glass
	neck.position.y = .38
	n.add_child(neck)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("b7c3d6")
	metal.metallic = .8
	metal.roughness = .25
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = .27; tm.outer_radius = .32
	ring.mesh = tm
	ring.material_override = metal
	n.add_child(ring)
	for s in [-1, 1]: # two little antennae
		var ant := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = .008; am.bottom_radius = .012; am.height = .3
		ant.mesh = am
		ant.material_override = metal
		ant.position = Vector3(s * .06, .6, 0)
		ant.rotation.z = -s * .4
		n.add_child(ant)
		var tip := MeshInstance3D.new()
		var tsm := SphereMesh.new()
		tsm.radius = .03; tsm.height = .06
		tip.mesh = tsm
		tip.material_override = glass
		tip.position = Vector3(s * .12, .73, 0)
		n.add_child(tip)
	var L := OmniLight3D.new()
	L.light_color = Color(.4, 1, .65)
	L.omni_range = 6
	L.light_energy = 1.2
	n.add_child(L)
	return n

## a HUD marker for something you can walk to
func marker(P):
	for p in pickups:
		if p.what == "parcel": return [p.pos + Vector3(0, 1.5, 0), "Parcel"]
	if VISITORS.has(kind) and data.has("vis") and data.vis.phase == "in" and not data.get("offered", true): return [data.vis.g.global_position + Vector3(0, 3, 0), VISITORS[kind].name]
	if kind == "uncle" and data.has("uncle") and data.uncle.phase in ["drop", "in"] and not data.get("offered", true): return [data.uncle.g.global_position + Vector3(0, 3, 0), "Uncle Bolt"]
	if kind == "starfall" and data.get("landed", false) and not alien_carry: return [data.to + Vector3(0, 1.5, 0), "Fallen star"]
	if kind == "starfall" and alien_carry:
		var dp: Vector2 = G.depot.dump_point()
		return [Vector3(dp.x, G.depot.depot_y + 4, dp.y), "Alien bottle → depot"]
	return null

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
			_pickup(to, "star", 10 + G.ref_income() * 15)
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
		_pickup(Vector3(x, G.ground_at(x, z), z), "bottle", 5 + G.ref_income() * 10)
		placed += 1
	if placed == 0: # no beach nearby: they bob up right next to you
		for i in 5: _pickup(Vector3(P.x + (randf() - .5) * 16, G.ground_at(P.x, P.z), P.z + (randf() - .5) * 16), "bottle", 5 + G.ref_income() * 10)

func _pickup(at: Vector3, what: String, value: float) -> void:
	var n := Node3D.new()
	add_child(n)
	if what == "parcel":
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(.7, .5, .55)
		box.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color("c8935a")
		box.material_override = bmat
		box.position.y = .25
		n.add_child(box)
		for r in [0.0, PI / 2]:
			var tape := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(.74, .52, .1)
			tape.mesh = tm
			var tmat := StandardMaterial3D.new()
			tmat.albedo_color = Color("ff5b7a")
			tape.material_override = tmat
			tape.position.y = .25
			tape.rotation.y = r
			n.add_child(tape)
	elif what == "star":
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

## somewhere 20–45 m away on dry ground (or right by you if there isn't any)
func _parcel_spot(P) -> Vector3:
	for k in 40:
		var a := randf() * TAU
		var r := 20 + randf() * 25
		var x: float = P.x + cos(a) * r
		var z: float = P.z + sin(a) * r
		if absf(x) > G.HALF - 10 or absf(z) > G.HALF - 10: continue
		if G.surface_at(x, z).is_empty() and G.slope_at(x, z) < .6: return Vector3(x, G.ground_at(x, z), z)
	return Vector3(P.x + 4, G.ground_at(P.x + 4, P.z), P.z)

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
		if near or (p.t > 240 and p.what != "parcel"):
			if near:
				G.earn(p.value, "events")
				G.sfx.play("secret")
				if p.what == "bottle": G.say("A message in a bottle: " + NOTES[randi() % NOTES.size()], 5)
				if p.what == "parcel":
					G.robot.AN.happy = 2
					G.say("The parcel had %s%s inside%s" % [G.RD, G.money(p.value), (", and a note: \"Welcome to the beach. Drain it all! — the neighbours\"" if p.get("welcome", false) else ".")], 7)
				else: G.popup(("Star fragment" if p.what == "star" else "Message in a bottle") + " · +" + G.RD + G.money(p.value))
			p.node.queue_free()
			pickups.remove_at(i)
		i -= 1
