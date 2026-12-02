class_name Robot
extends Node3D
## The player's robot: built from the exported model; tools and tanks swap in; animation as in the web version.

const ARM_L := .54
var K := {} # parts by name: rig, torso, legs, arms, head, ant, ...
var face: Face
var face_vp: SubViewport
var tool_node: Node3D
var tank_node: Node3D
var hose_node: Node3D
var TK := {}
var TL := {}
var built_arm := -1
var built_tank := -1
var AN := {"sq": 0.0, "sqV": 0.0, "lean": 0.0, "roll": 0.0, "antX": 0.0, "antZ": 0.0, "avX": 0.0, "avZ": 0.0, "blink": 2.5, "bl": 0.0, "idle": 0.0, "happy": 0.0,
	"lastStepI": 0, "prevFace": 0.0, "crouch": 0.0, "dumpArm": 0.0, "flip": 0.0, "ouch": 0.0, "pitch": 0.0, "beep": 0.0, "slideSnd": 0.0, "wallOff": 0.0, "wdx": 0.0, "wdz": 1.0,
	"lift": 0.0, "jetSnd": 0.0, "climbSnd": 0.0, "brOpen": 0.0, "pvx": 0.0, "pvy": 0.0, "pvz": 0.0, "steepT": 0.0, "wakeT": 0.0, "skimT": 0.0, "ripT": 0.0}
var halo_mat: ShaderMaterial
var lamp_on := false
var shadow_blob: MeshInstance3D

func _init() -> void:
	var M: Models = G.models
	var fv := Face.make_viewport(self)
	face_vp = fv[0]
	face = fv[1]
	M.textures["face"] = face_vp.get_texture()
	var keys := {}
	var g := M.build(M.D.robot, keys)
	add_child(g)
	for k in keys:
		K[k.substr(2)] = keys[k] # "R.torso" -> "torso"
	# the exported root group is the robot's own node; we drive this node instead
	g.transform = Transform3D()
	# the export carries whatever tool and tank were equipped at the time: those get swapped in below
	for n in ["tankG", "hoseT", "tool"]:
		K[n].free()
		K.erase(n)
	halo_mat = K["halo"].material_override
	halo_mat.set_shader_parameter("opacity", 0.0)
	K["halo"].scale = Vector3.ONE * .7
	_build_lamps()
	_refine_arms()
	shadow_blob = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = .55; disc.bottom_radius = .55; disc.height = .001; disc.radial_segments = 20
	shadow_blob.mesh = disc
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0, 0, 0, .22)
	sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_blob.material_override = sm
	shadow_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow_blob.top_level = true

# ---------------------------------------------------------------- headlamps
## two little lamps in the top corners of his face screen, for the deep and the dark
var lamps: Array = []
var lamp_bulb: StandardMaterial3D
var lamp_k := 0.0
# ---------------------------------------------------------------- arms
## Proper arms: the shoulder ball sits in a socket cup bolted to the torso, then a tapered upper arm,
## an elbow joint, a forearm with an orange guard, and a wrist cuff above the hand.
func _refine_arms() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("c9d1da")
	metal.metallic = .55
	metal.roughness = .3
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("3a4048")
	dark.metallic = .5
	dark.roughness = .45
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color("ff8a3c")
	accent.roughness = .35
	accent.metallic = .25
	var torso := part("torso")
	for s in [-1, 1]:
		var arm := part("arms.0" if s < 0 else "arms.1")
		arm.position.x = s * .46 # tuck the shoulder ball into its socket
		# the socket: a dark cup on the side of the torso, with a rim and four bolts
		var cup := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = .15; cm.bottom_radius = .17; cm.height = .1; cm.radial_segments = 20
		cup.mesh = cm
		cup.material_override = dark
		cup.position = arm.position - torso.position + Vector3(-s * .07, 0, 0)
		cup.rotation.z = PI / 2
		torso.add_child(cup)
		var rim := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = .12; tm.outer_radius = .16; tm.rings = 20; tm.ring_segments = 8
		rim.mesh = tm
		rim.material_override = metal
		rim.position = cup.position + Vector3(s * .05, 0, 0)
		rim.rotation.z = PI / 2
		torso.add_child(rim)
		for b in 4:
			var a := b * TAU / 4 + PI / 4
			var bolt := MeshInstance3D.new()
			var bm := SphereMesh.new()
			bm.radius = .02; bm.height = .04; bm.radial_segments = 6; bm.rings = 3
			bolt.mesh = bm
			bolt.material_override = metal
			bolt.position = cup.position + Vector3(s * .052, cos(a) * .14, sin(a) * .14)
			torso.add_child(bolt)
		# replace the plain tube with a jointed arm
		var tube := arm.get_child(1) as MeshInstance3D
		if tube: tube.visible = false
		var upper := MeshInstance3D.new()
		var um := CylinderMesh.new()
		um.top_radius = .085; um.bottom_radius = .07; um.height = .2; um.radial_segments = 14
		upper.mesh = um
		upper.material_override = metal
		upper.position.y = -.17
		arm.add_child(upper)
		for ry in [-.1, -.22]:
			var band := MeshInstance3D.new()
			var bm2 := CylinderMesh.new()
			bm2.top_radius = .09 if ry > -.15 else .078; bm2.bottom_radius = bm2.top_radius; bm2.height = .025; bm2.radial_segments = 14
			band.mesh = bm2
			band.material_override = dark
			band.position.y = ry
			arm.add_child(band)
		var elbow := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = .075; em.height = .15; em.radial_segments = 12; em.rings = 6
		elbow.mesh = em
		elbow.material_override = dark
		elbow.position.y = -.29
		arm.add_child(elbow)
		var fore := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = .07; fm.bottom_radius = .085; fm.height = .17; fm.radial_segments = 14
		fore.mesh = fm
		fore.material_override = metal
		fore.position.y = -.38
		arm.add_child(fore)
		var guard := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(.1, .14, .05)
		guard.mesh = gm
		guard.material_override = accent
		guard.position = Vector3(s * .06, -.38, .04)
		guard.rotation.y = s * .6
		arm.add_child(guard)
		var cuff := MeshInstance3D.new()
		var cfm := CylinderMesh.new()
		cfm.top_radius = .1; cfm.bottom_radius = .095; cfm.height = .05; cfm.radial_segments = 16
		cuff.mesh = cfm
		cuff.material_override = dark
		cuff.position.y = -.47
		arm.add_child(cuff)
		for m in [cup, rim, upper, elbow, fore, guard, cuff]: (m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## make him pop: a slightly bigger head, a stronger rim of light, and a punchier orange
func pop() -> void:
	part("head").scale = Vector3.ONE * 1.08
	var seen := {}
	for g in find_children("*", "MeshInstance3D", true, false):
		var m = (g as MeshInstance3D).material_override
		if m is StandardMaterial3D and not seen.has(m):
			seen[m] = true
			var s := m as StandardMaterial3D
			if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue
			s.next_pass = Toon.outline_mat(true)
			s.rim_enabled = true
			s.rim = .75
			s.rim_tint = .2
			var c := s.albedo_color
			if c.r > .6 and c.g < .6 and c.b < .4: # the orange body panels
				s.albedo_color = Color.from_hsv(c.h, minf(1, c.s * 1.12), minf(1, c.v * 1.06))

func _build_lamps() -> void:
	lamp_bulb = StandardMaterial3D.new()
	lamp_bulb.albedo_color = Color("3a4048")
	lamp_bulb.emission_enabled = true
	lamp_bulb.emission = Color("fff4d8")
	lamp_bulb.emission_energy_multiplier = 0.0
	for s in [-1, 1]:
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = .045; sm.height = .07; sm.radial_segments = 10; sm.rings = 5
		b.mesh = sm
		b.material_override = lamp_bulb
		b.position = Vector3(s * .25, .49, .33)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part("head").add_child(b)
		var L := SpotLight3D.new()
		L.light_color = Color("fff1d6")
		L.spot_angle = 30
		L.spot_angle_attenuation = .8
		L.spot_attenuation = 1.2
		L.shadow_enabled = false
		L.light_energy = 0
		L.visible = false
		L.position = Vector3(s * .25, .49, .36)
		L.rotation = Vector3(-.12, PI + s * -.06, 0) # facing out of his face (+z), a touch down and outward
		part("head").add_child(L)
		lamps.append(L)

func _update_lamps(dt: float, P: Player) -> void:
	var head := part("head").global_position
	var w := G.surface_at(head.x, head.z)
	var deep: float = w[0] - head.y if w.size() > 0 else 0.0
	var on := deep > 18 or G.night > .55
	lamp_on = on
	lamp_k = G.damp(lamp_k, 1.0 if on else 0.0, 3, dt)
	var lvl: int = G.S.get("lamp", 0)
	var rng := (26.0 if deep > 0 else 34.0) * (1 + .4 * lvl)
	for L in lamps:
		L.visible = lamp_k > .02
		L.light_energy = lamp_k * (2.2 + .4 * lvl) * .4 # (Forward+ lights in linear space: much brighter)
		L.spot_range = rng
	lamp_bulb.emission_energy_multiplier = lamp_k * 3.0

func _ready() -> void:
	add_child(shadow_blob)

func part(n: String) -> Node3D: return K[n]

func mat(k: String) -> BaseMaterial3D:
	return G.models.mat_by_index[int(G.models.D.matKeys[k])]

func apply_look() -> void:
	mat("body").albedo_color = Color(G.S.look.body)
	mat("acc").albedo_color = Color(G.S.look.accent)
	mat("eye").albedo_color = Color(G.S.look.eye)
	mat("tip").albedo_color = Color(G.S.look.ant)

# ---------------------------------------------------------------- hats
# Every hat sits a little left of centre on the head: the antenna stands at x = +0.18, so nothing
# reaches past x = +0.12, and the antenna's sway toward the hat is limited while one is worn.
var hat_node: Node3D
var built_hat := "-"
var hat_spin: Node3D

static func _m(mesh: Mesh, col: Color, pos: Vector3, rough := .5, metal := 0.0, emit := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mt := StandardMaterial3D.new()
	mt.albedo_color = col
	mt.roughness = rough
	mt.metallic = metal
	if emit:
		mt.emission_enabled = true
		mt.emission = col
		mt.emission_energy_multiplier = .6
	mi.material_override = mt
	mi.position = pos
	return mi

static func _cyl(rt: float, rb: float, h: float, seg := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = seg; c.rings = 1
	return c

static func _sph(r: float, half := false) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r; s.height = r if half else 2 * r; s.is_hemisphere = half; s.radial_segments = 16; s.rings = 8
	return s

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

# ---------------------------------------------------------------- Granny's knits
var knit_sig := "-"
var knit_node: Node3D
var danglers: Array = [] # {anchor: Node3D, local: Vector3, len, p, pp, str: MeshInstance3D, bob: Node3D}
func _knits(dt: float) -> void:
	var w: Dictionary = G.S.get("wear", {})
	var sig := JSON.stringify(w)
	if sig != knit_sig:
		knit_sig = sig
		_build_knits(w)
	# the danglers swing: a point on a string, pulled by gravity, dragged along as he moves
	for d in danglers:
		var a: Vector3 = (d.anchor as Node3D).to_global(d.local)
		var p: Vector3 = d.p
		var v: Vector3 = (p - d.pp) * .96
		d.pp = p
		p += v + Vector3(0, -9.8, 0) * dt * dt
		var dir := p - a
		if dir.length() < 1e-4: dir = Vector3.DOWN
		p = a + dir.normalized() * d.len
		d.p = p
		var mid := (a + p) / 2
		var sm: MeshInstance3D = d.str
		sm.global_position = mid
		var up := (a - p).normalized()
		sm.global_basis = Basis(_perp(up), up, _perp(up).cross(up)).scaled(Vector3(1, d.len, 1))
		var bob: Node3D = d.bob
		bob.global_position = p
		bob.global_basis = Basis(_perp(up), up, _perp(up).cross(up))

static func _perp(v: Vector3) -> Vector3:
	var o := Vector3.RIGHT if absf(v.x) < .9 else Vector3.FORWARD
	return o.cross(v).normalized()

func _yarn(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

func _dangle(anchor: Node3D, local: Vector3, ln: float, bob: Node3D, col: Color) -> void:
	add_child(bob)
	var s := MeshInstance3D.new()
	s.mesh = _cyl(.008, .008, 1.0, 5)
	s.material_override = _yarn(col)
	add_child(s)
	var a := anchor.to_global(local) if anchor.is_inside_tree() else Vector3.ZERO
	danglers.append({"anchor": anchor, "local": local, "len": ln, "p": a + Vector3(0, -ln, 0), "pp": a + Vector3(0, -ln, 0), "str": s, "bob": bob})

func _build_knits(w: Dictionary) -> void:
	if knit_node: knit_node.queue_free()
	for d in danglers:
		d.str.queue_free()
		d.bob.queue_free()
	danglers.clear()
	knit_node = Node3D.new()
	add_child(knit_node)
	var red := Color("e8465a")
	var cream := Color("f4efe6")
	var blue := Color("3d8bd8")
	if w.get("ant", false): # a tiny mitten on the antenna tip
		var tip := part("tip")
		var mit := Node3D.new()
		tip.add_child(mit)
		mit.scale = Vector3.ONE / maxf(tip.scale.x, .01) # (the tip blinks and scales; the mitten shouldn't)
		var hand := _m(_sph(.085), red, Vector3(0, .07, 0), 1.0)
		hand.scale = Vector3(1, 1.4, .8)
		mit.add_child(hand)
		mit.add_child(_m(_sph(.04), red, Vector3(.08, .04, 0), 1.0))
		mit.add_child(_m(_cyl(.075, .08, .05, 12), cream, Vector3(0, -.04, 0), 1.0))
	if w.get("scarf", false): # a striped scarf around the neck, two ends hanging and flapping
		var torso := part("torso")
		var sc := Node3D.new()
		sc.position = Vector3(0, .7, 0)
		torso.add_child(sc)
		for i in 3:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = .34; tm.outer_radius = .46; tm.rings = 16; tm.ring_segments = 6
			ring.mesh = tm
			ring.material_override = _yarn([red, cream, blue][i])
			ring.scale = Vector3(1.1, .75, 1.0)
			ring.position.y = -.035 + i * .035
			sc.add_child(ring)
		for s in [-1, 1]:
			var end := Node3D.new()
			var cloth := _m(BoxMesh.new(), red, Vector3(0, -.12, 0), 1.0)
			(cloth.mesh as BoxMesh).size = Vector3(.12, .26, .03)
			end.add_child(cloth)
			var stripe := _m(BoxMesh.new(), cream, Vector3(0, -.2, .001), 1.0)
			(stripe.mesh as BoxMesh).size = Vector3(.125, .04, .032)
			end.add_child(stripe)
			_dangle(torso, Vector3(.14 * s, .7, .38), .06, end, red)
	var charm: String = w.get("charm", "")
	if charm != "": # a knitted charm on a string, hanging from his hip
		var bob := Node3D.new()
		match charm:
			"heart":
				for s in [-1, 1]: bob.add_child(_m(_sph(.05), red, Vector3(s * .035, -.02, 0), 1.0))
				var tipm := _m(_cyl(0, .07, .09, 8), red, Vector3(0, -.075, 0), 1.0)
				tipm.rotation.z = PI
				bob.add_child(tipm)
			"fish":
				var body := _m(_sph(.06), blue, Vector3(0, -.06, 0), 1.0)
				body.scale = Vector3(1.6, .9, .6)
				bob.add_child(body)
				var tail := _m(_cyl(0, .05, .06, 3), blue.lightened(.2), Vector3(-.12, -.06, 0), 1.0)
				tail.rotation.z = PI / 2
				bob.add_child(tail)
				bob.add_child(_m(_sph(.012), Color("15181e"), Vector3(.06, -.045, .03), .4))
			_:
				for k in 5:
					var a := k * TAU / 5
					var arm := _m(_cyl(0, .035, .07, 6), Color("ffd23c"), Vector3(sin(a) * .04, -.07 + cos(a) * .04, 0), 1.0)
					arm.rotation.z = -a
					bob.add_child(arm)
				bob.add_child(_m(_sph(.035), Color("ffd23c"), Vector3(0, -.07, 0), 1.0))
		_dangle(part("torso"), Vector3(.39, .2, .2), .2, bob, cream)
	if w.get("warmers", false): # stripy leg warmers
		for lg in ["legs.0", "legs.1"]:
			var L := part(lg)
			for i in 4:
				L.add_child(_m(_cyl(.105, .105, .045, 14), [red, cream][i % 2], Vector3(0, -.22 - i * .045, 0), 1.0))

func build_hat() -> void:
	var h: String = G.S.hat
	if h == built_hat: return
	built_hat = h
	if hat_node: hat_node.queue_free()
	hat_node = null
	hat_spin = null
	if h == "": return
	var g := Node3D.new()
	g.position = Vector3(-.08, .66, 0)
	part("head").add_child(g)
	hat_node = g
	match h:
		"party":
			var cone := Node3D.new()
			cone.rotation.z = .12 # tipped away from the antenna
			g.add_child(cone)
			cone.add_child(_m(_cyl(.004, .16, .4), Color("ff5b7a"), Vector3(0, .2, 0), .6))
			cone.add_child(_m(_cyl(.163, .165, .04), Color("ffd23c"), Vector3(0, .02, 0), .5))
			for i in 5:
				var a := i / 5.0 * TAU
				var y := .1 + (i % 2) * .1
				var r := .16 * (1 - y / .4) + .004
				cone.add_child(_m(_sph(.025), [Color("4f6bff"), Color("3fbf7f"), Color("ffd23c")][i % 3], Vector3(cos(a) * r, y, sin(a) * r), .6))
			cone.add_child(_m(_sph(.05), Color("ffd23c"), Vector3(0, .41, 0), .8))
		"flower":
			var cols := [Color("ff6fb5"), Color("ffffff"), Color("ffd23c"), Color("c86bff"), Color("ff8a3d"), Color("7aa8ff"), Color("ff5b7a")]
			for i in 7:
				var a := i / 7.0 * TAU
				var c := Vector3(cos(a) * .17, .03, sin(a) * .17)
				g.add_child(_m(_sph(.03), Color("3fbf7f"), c + Vector3(0, -.01, 0), .7))
				for k in 5:
					var b := k / 5.0 * TAU + a
					g.add_child(_m(_sph(.028), cols[i], c + Vector3(cos(b) * .035, .02, sin(b) * .035), .7))
				g.add_child(_m(_sph(.02), Color("ffd23c"), c + Vector3(0, .035, 0), .7))
		"knit": # Granny's beanie: stripes and a pompom
			var cols := [Color("e8465a"), Color("f4efe6"), Color("3d8bd8")]
			for i in 4:
				var y := .02 + i * .06
				var rr := .2 - i * i * .012
				g.add_child(_m(_cyl(rr - .01, rr, .065, 16), cols[i % 3], Vector3(0, y, 0), .95))
			g.add_child(_m(_cyl(.205, .205, .05, 16), Color("f4efe6"), Vector3(0, .0, 0), .95)) # the turned-up brim
			var pom := _m(_sph(.075), Color("f4efe6"), Vector3(0, .3, 0), 1.0)
			g.add_child(pom)
		"captain":
			g.add_child(_m(_cyl(.2, .2, .025), Color("1d2533"), Vector3(0, .013, .02), .5))
			g.add_child(_m(_cyl(.17, .16, .07), Color("1d2533"), Vector3(0, .06, 0), .5))
			g.add_child(_m(_cyl(.19, .17, .1), Color("f4f1ea"), Vector3(0, .14, 0), .55))
			g.add_child(_m(_cyl(.19, .19, .02), Color("f4f1ea"), Vector3(0, .2, 0), .55))
			g.add_child(_m(_sph(.035), Color("ffc93c"), Vector3(0, .09, .165), .25, .9))
			g.add_child(_m(_box(.12, .015, .02), Color("ffc93c"), Vector3(0, .045, .17), .25, .9))
		"beanie":
			var segs := [Color("e8463c"), Color("ffd23c"), Color("2aa3e6"), Color("3fbf7f")]
			var dome := _m(_sph(.19, true), segs[0], Vector3(0, .0, 0), .7)
			g.add_child(dome)
			for i in 4: # coloured panels
				var a := i / 4.0 * TAU + PI / 4
				var pnl := _m(_sph(.03), segs[i], Vector3(cos(a) * .13, .1, sin(a) * .13), .7)
				pnl.scale = Vector3(1.6, .6, 1.6)
				g.add_child(pnl)
			g.add_child(_m(_cyl(.192, .192, .03), Color("f4f1ea"), Vector3(0, .015, 0), .6))
			g.add_child(_m(_cyl(.012, .012, .08), Color("d8dde3"), Vector3(0, .22, 0), .3, .7))
			hat_spin = Node3D.new()
			hat_spin.position = Vector3(0, .265, 0)
			g.add_child(hat_spin)
			hat_spin.add_child(_m(_sph(.022), Color("ffd23c"), Vector3.ZERO, .4))
			for s2 in [-1, 1]:
				var bl := _m(_box(.17, .006, .045), Color("e8463c") if s2 > 0 else Color("2aa3e6"), Vector3(s2 * .095, 0, 0), .5)
				bl.rotation.x = .25 * s2
				hat_spin.add_child(bl)
		"crown":
			g.add_child(_m(_cyl(.17, .16, .1, 24), Color("ffc93c"), Vector3(0, .05, 0), .2, .95))
			for i in 6:
				var a := i / 6.0 * TAU
				g.add_child(_m(_cyl(.002, .035, .1, 8), Color("ffc93c"), Vector3(cos(a) * .15, .15, sin(a) * .15), .2, .95))
				g.add_child(_m(_sph(.018), Color("ffe680"), Vector3(cos(a) * .15, .2, sin(a) * .15), .2, .8))
				g.add_child(_m(_sph(.022), [Color("e8463c"), Color("2aa3e6"), Color("3fbf7f")][i % 3], Vector3(cos(a + .5) * .168, .05, sin(a + .5) * .168), .1, .3, true))
	for c in g.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# ---------------------------------------------------------------- equipment
func build_tools() -> void:
	var M: Models = G.models
	if built_tank != G.S.tank:
		built_tank = G.S.tank
		var d: Dictionary = M.D.tanks[built_tank]
		var keys := {}
		var torso := part("torso")
		if tank_node: tank_node.queue_free()
		if hose_node: hose_node.queue_free()
		tank_node = M.build(d.tank, keys)
		hose_node = M.build(d.hose, keys)
		torso.add_child(tank_node)
		torso.add_child(hose_node)
		TK = {"fill": keys.get("TK.fill"), "fmax": float(d.fmax), "axis": d.axis, "swirl": keys.get("TK.swirl")}
		if TK.swirl: TK.swirl.material_override = TK.swirl.material_override.duplicate()
		part("prop").position = Vector3(d.prop[0], d.prop[1], d.prop[2])
	if built_arm != G.S.arm:
		built_arm = G.S.arm
		var d: Dictionary = M.D.arms[built_arm]
		var keys := {}
		if tool_node: tool_node.queue_free()
		tool_node = M.build(d.tool, keys)
		part("arms.0").add_child(tool_node)
		TL = {"spin": keys.get("TL.spin"), "squash": keys.get("TL.squash"), "crank": keys.get("TL.crank")}
		part("nozzle").position = Vector3(d.nozzle[0], d.nozzle[1], d.nozzle[2])
		part("scoop").visible = d.scoop

func hand_pos() -> Vector3:
	return part("nozzle").global_position

# ---------------------------------------------------------------- animation
func animate(dt: float, P: Player) -> void:
	var S: Dictionary = G.S
	var t_ := G.time
	if built_arm != S.arm or built_tank != S.tank: build_tools()
	var hs := Vector2(P.vx, P.vz).length()
	var norm := clampf(hs / G.base_speed(), 0, 1.6)
	var moving := hs > .4 and not P.climb
	# on a wall, hang a little out from the face so no part of him sinks into it
	AN.steepT = .3 if P.steep else maxf(0, AN.steepT - dt)
	var steepV: bool = AN.steepT > 0 and not P.climb and not P.swim
	var onWall: bool = P.climb or steepV
	AN.wallOff = G.damp(AN.wallOff, .45 if onWall else 0.0, 10, dt)
	AN.wdx = G.damp(AN.wdx, P.wx, 10, dt)
	AN.wdz = G.damp(AN.wdz, P.wz, 10, dt)
	# on ordinary slopes, lift him so the toes of his feet never dip into the hill
	var lift := 0.0
	if P.onG and not P.swim and not onWall and not P.slide:
		var fx := sin(P.face); var fz := cos(P.face); var cx := cos(P.face); var cz := -sin(P.face)
		for s in [-.19, .19]:
			lift = maxf(lift, maxf(G.ground_at(P.x + fx * .26 + cx * s, P.z + fz * .26 + cz * s) - P.y, G.ground_at(P.x - fx * .14 + cx * s, P.z - fz * .14 + cz * s) - P.y))
	AN.lift = G.damp(AN.lift, clampf(lift, 0, .6), 18, dt)
	position = Vector3(P.x - AN.wdx * AN.wallOff, P.y + AN.lift, P.z - AN.wdz * AN.wallOff)
	rotation = Vector3(0, P.face, 0)
	var dFace: float = P.face - AN.prevFace
	dFace = atan2(sin(dFace), cos(dFace))
	AN.prevFace = P.face
	AN.roll = G.damp(AN.roll, clampf(-dFace / maxf(dt, 1e-3) * .05 * minf(norm, 1), -.3, .3), 8, dt)
	var swimming: bool = P.swim and not P.rest
	var vSwim: bool = swimming and not G.menu_open and (G.key(KEY_SPACE) or G.key(KEY_C) or G.key(KEY_CTRL)) and absf(P.vy) > maxf(1, hs * .7)
	AN.brOpen = G.damp(AN.brOpen, 1.0 if P.jetting or (AN.brOpen > .5 and not P.onG and not P.swim and not P.climb and P.vy > -12) else 0.0, 9.0 if P.jetting else 5.0, dt)
	var flying: bool = AN.brOpen > .3
	var leanT := (-1.05 if P.wall_run else .1) if P.climb else (-.22 if steepV else (.12 if flying else ((.95 if P.vy < 0 else -.12) if vSwim else .62 * minf(norm, 1.15)) if swimming else minf(norm, 1.3) * .16 + maxf(0, norm - 1.05) * .35 + (0.0 if P.onG else -.1)))
	AN.lean = G.damp(AN.lean, leanT, 6, dt)
	AN.pitch = G.damp(AN.pitch, 1.38 if P.dive or P.slide else 0.0, 14.0 if P.dive or P.slide else 9.0, dt)
	if AN.flip > 0: AN.flip = maxf(0, AN.flip - dt / .42)
	AN.sqV += (-AN.sq * 170 - AN.sqV * 13) * dt
	AN.sq += AN.sqV * dt
	var s := clampf(AN.sq, -.35, .4)
	var rig := part("rig")
	rig.scale = Vector3(1 - s * .45, 1 + s, 1 - s * .45)
	AN.crouch = G.damp(AN.crouch, .17 if P.crouch else (.1 if P.scoop else (.03 if P.dump > 0 else 0.0)), 14.0 if P.crouch else 10.0, dt)
	part("torso").position.y = .42 - AN.crouch
	# DJ Woofer's party: everybody dances (walking or standing still), in time with the song
	var dancing: bool = G.events != null and G.events.partying() and P.onG and not P.swim and not P.climb and not P.slide and not P.dive and not P.scoop and P.dump <= 0 and AN.sitk < .01
	var beat := G.time * TAU * 124.0 / 60.0 / 2
	rig.position.y = ((absf(sin(P.walk)) * .07 * minf(norm, 1) * (.4 if P.crouch else 1.0)) if P.onG and moving and not P.swim and not P.slide else 0.0) + (sin(t_ * 3) * .05 if swimming else 0.0) + (sin(t_ * 2.2) * .012 if not moving and P.onG and not P.slide and not steepV else 0.0) + AN.pitch * .28 + (absf(sin(P.climbPh)) * .05 if P.climb else 0.0)
	rig.rotation = Vector3(AN.lean + (.35 if P.scoop else 0.0) + AN.pitch + ((1 - AN.flip) * PI * 2 if AN.flip > 0 else 0.0), 0, AN.roll + (sin(t_ * 3) * .08 if swimming else 0.0))
	if dancing: # bounce on the beat and sway the hips
		rig.position.y += absf(sin(beat)) * .12
		rig.rotation.z += sin(beat) * .16
		rig.rotation.y = sin(beat * .5) * .3
	# ---- idle moments: sit and watch the sunset, stretch, wave at a passing fish
	var calm: bool = P.onG and not P.swim and not moving and not P.scoop and P.dump <= 0 and P.relax == null and not P.crouch and not P.slide and not steepV
	var dusky: bool = G.dusk > .25 or G.night > .4
	AN.sitk = G.damp(AN.get("sitk", 0.0), 1.0 if calm and dusky and AN.idle > 10 else 0.0, 3.0, dt)
	if AN.sitk > .5 and P.relax == null:
		var sky: Vector3 = G.world.sun_d if G.world.sun_d.y > -.15 else G.world.moon_d
		P.face = G.ang_lerp(P.face, atan2(sky.x, sky.z), 1 - exp(-1.5 * dt))
	AN.stretch = maxf(0, AN.get("stretch", 0.0) - dt)
	AN.stretch_cd = maxf(0, AN.get("stretch_cd", 4.0) - dt)
	if calm and not dusky and AN.idle > 9 and AN.stretch_cd <= 0:
		AN.stretch = 2.2
		AN.stretch_cd = 14 + randf() * 8
	AN.wave = maxf(0, AN.get("wave", 0.0) - dt)
	AN.wave_cd = maxf(0, AN.get("wave_cd", 3.0) - dt)
	if swimming and hs < .6 and AN.idle > 2 and AN.wave_cd <= 0 and G.life:
		var f = G.life.nearest_fish(part("head").global_position, 9.0)
		AN.wave_cd = 2.0
		if f != null:
			AN.wave = 2.6
			AN.wave_cd = 10 + randf() * 8
			AN.wave_at = f
			AN.happy = maxf(AN.happy, 1.2)
	if AN.sitk > .01:
		rig.position.y -= .44 * AN.sitk
		rig.rotation.x -= .22 * AN.sitk
	# legs
	var amp := .8 * minf(1, norm * 1.3)
	var lA := 0.0
	var lB := 0.0
	if P.dive or P.slide:
		var w := 6.0 if P.slide else 14.0
		lA = .35 + sin(t_ * w) * .12; lB = .35 - sin(t_ * w) * .12
	elif P.climb and P.wall_run: lA = -.2 + sin(P.climbPh) * 1.1; lB = -.2 - sin(P.climbPh) * 1.1 # (running up the wall)
	elif P.climb: lA = -.35 + sin(P.climbPh) * .45; lB = -.35 - sin(P.climbPh) * .45
	elif steepV: lA = -.35; lB = .15
	elif flying: lA = .18 + sin(t_ * 5) * .12; lB = .1 - sin(t_ * 5) * .12
	elif swimming:
		if vSwim: lA = .25 + sin(t_ * 6) * .45; lB = lA
		else: lA = sin(t_ * 10) * .6; lB = -lA
	elif P.rest: lA = 0; lB = 0
	elif not P.onG and not P.swim: lA = -.5 if P.vy > 0 else .25; lB = .3 if P.vy > 0 else -.15
	elif moving: lA = sin(P.walk) * amp; lB = -lA
	elif dancing: lA = maxf(0, sin(beat)) * -.55; lB = maxf(0, -sin(beat)) * -.55 # (a side-to-side two-step)
	var snapLeg: bool = moving and P.onG and not P.slide and not P.swim and not steepV
	var L0 := part("legs.0"); var L1 := part("legs.1")
	L0.rotation.x = lA if snapLeg else G.damp(L0.rotation.x, lA, 12, dt)
	L1.rotation.x = lB if snapLeg else G.damp(L1.rotation.x, lB, 12, dt)
	if AN.sitk > .01: # sitting: legs out in front
		L0.rotation.x = lerpf(L0.rotation.x, -1.45, AN.sitk)
		L1.rotation.x = lerpf(L1.rotation.x, -1.4, AN.sitk)
	L0.position.y = .46 + (maxf(0, -cos(P.walk)) * .05 if snapLeg else 0.0)
	L1.position.y = .46 + (maxf(0, cos(P.walk)) * .05 if snapLeg else 0.0)
	# arms: a = swing out from the body, b = swing forward/back. arms[0] (on -x) is the pump; arms[1] is free.
	var t: int = S.arm
	var aF := 0.0; var aP := 0.0; var bF := 0.0; var bP := 0.0
	AN.dumpArm = G.damp(AN.dumpArm, 1.0 if P.dump > 0 else 0.0, 10.0 if P.dump > 0 else 8.0, dt)
	if P.dive or P.slide: aF = .3; aP = .3; bF = -2.95; bP = -2.95
	elif P.climb and P.wall_run: aF = .25; aP = .25; bF = -sin(P.climbPh) * 1.0; bP = sin(P.climbPh) * 1.0
	elif P.climb: aF = .24; aP = .3; bF = -2.55 + sin(P.climbPh) * .4; bP = -2.55 - sin(P.climbPh) * .4
	elif steepV: aF = .5; aP = .55; bF = -2.4 + sin(t_ * 9) * .25; bP = -2.4 - sin(t_ * 9) * .25
	elif flying: aF = .2; bF = -3.02; aP = .42; bP = .3 + sin(t_ * 4) * .08
	else:
		if t == 0:
			aP = .02 if P.scoop else -.22
			bP = -1.02 + sin(t_ * 16) * .14 if P.scoop else -1.25 - AN.dumpArm * .7 + (sin(P.walk * 2) * .05 if moving else 0.0)
		else:
			aP = .26
			bP = -1.05 + sin(t_ * 16) * .05 if P.scoop else -.58 - AN.dumpArm * .85 + (sin(P.walk) * .25 * minf(norm, 1) if moving else sin(t_ * 2) * .03)
			if swimming: bP = -2.2 if vSwim else -1.5
		if swimming: aF = .35; bF = sin(t_ * 5) * 1.3 - .6
		elif P.rest: aF = .1; bF = 0
		else: aF = .1; bF = -sin(P.walk) * .7 * minf(norm, 1.4) if moving else sin(t_ * 2) * .04
	if vSwim and P.dump <= 0 and not P.climb: # breaststroke
		var s2 := (sin(t_ * 6) + 1) / 2
		var w := sin(PI * s2)
		bF = lerpf(-2.9, -.35, s2); aF = .1 + .8 * w
		if t == 0: bP = bF; aP = aF
	var fs := .12 + .18 * maxf(0, sin(t_ * 6)) if vSwim else 0.0
	L0.rotation.z = G.damp(L0.rotation.z, -fs, 10, dt)
	L1.rotation.z = G.damp(L1.rotation.z, fs, 10, dt)
	if t > 0: aP = maxf(aP, .2) # a pump always angles out enough to clear the body
	if AN.sitk > .01: # leaning back on his hands
		aF = lerpf(aF, .3, AN.sitk); bF = lerpf(bF, .55, AN.sitk)
		aP = lerpf(aP, .3, AN.sitk); bP = lerpf(bP, .55, AN.sitk)
	if AN.stretch > 0: # a big stretch, both arms up
		var k := G.smooth(minf(1, minf(AN.stretch, 2.2 - AN.stretch) / .45))
		bF = lerpf(bF, -3.0, k); aF = lerpf(aF, .25, k)
		bP = lerpf(bP, -3.0, k); aP = lerpf(aP, .3, k)
	if dancing: # arms up, pumping in turn; a raise-the-roof shuffle while you walk
		var k := 1.0
		bF = lerpf(bF, -2.75 + sin(beat) * .55, k); aF = .35 + sin(beat * .5) * .25
		bP = lerpf(bP, -2.75 - sin(beat) * .55, k); aP = maxf(aP, .35 - sin(beat * .5) * .25)
	if AN.wave > 0: # waving at a fish
		var k := G.smooth(minf(1, minf(AN.wave, 2.6 - AN.wave) / .3))
		bF = lerpf(bF, -2.7, k); aF = lerpf(aF, .45 + sin(t_ * 12) * .35, k)
	var A0 := part("arms.0"); var A1 := part("arms.1")
	A0.rotation.z = G.damp(A0.rotation.z, -aP, 16, dt)
	A1.rotation.z = G.damp(A1.rotation.z, aF, 16, dt)
	A0.rotation.x = G.damp(A0.rotation.x, bP, 16, dt)
	A1.rotation.x = G.damp(A1.rotation.x, bF, 16, dt)
	# the scoop hand stays level so water doesn't spill; tips forward to pour
	var scoop := part("scoop")
	scoop.rotation.x = -A0.rotation.x - AN.lean - (.35 if P.scoop else 0.0) + AN.dumpArm * 1.5
	scoop.rotation.z = -A0.rotation.z
	# pump parts move while pumping
	var pumping: bool = P.scoop or P.dump > 0
	if TL.get("spin"): TL.spin.rotation.y += dt * ((38.0 if t >= 5 else 14.0) if pumping else (2.0 if t == 8 else 1.2))
	if TL.get("crank"): TL.crank.rotation.x += dt * (14.0 if pumping else 0.0)
	if TL.get("squash"):
		var q := sin(t_ * (14.0 if t == 1 else 6.0)) if pumping else 0.0
		if t == 1: TL.squash.scale = Vector3(1 + q * .08, 1.2 - q * .16, 1 + q * .08)
		else: TL.squash.scale = Vector3.ONE * (1 + .25 * maxf(0, q) + .06 * sin(t_ * 3))
	_update_lamps(dt, P)
	# face
	AN.blink -= dt
	if AN.blink <= 0:
		AN.bl = .12
		AN.blink = 2 + randf() * 3.5
	AN.bl = maxf(0, AN.bl - dt)
	AN.happy = maxf(0, AN.happy - dt)
	AN.ouch = maxf(0, AN.ouch - dt)
	AN.fish = maxf(0, AN.get("fish", 0.0) - dt)
	var expr := "idle"
	if P.slide: expr = "slide"
	elif P.dive or AN.flip > 0: expr = "dive"
	elif AN.ouch > 0 or steepV: expr = "ouch"
	elif P.climb: expr = "scoop"
	elif P.dump > 0: expr = "pour"
	elif P.scoop: expr = "scoop"
	elif flying: expr = "happy"
	elif not P.onG and not P.swim: expr = "jump"
	elif AN.happy > 0: expr = "happy"
	elif AN.get("fish", 0.0) > 0: expr = "fish"
	elif P.relax or AN.get("sitk", 0.0) > .5: expr = "relax"
	elif P.swim: expr = "swim"
	AN.idle = 0.0 if moving or P.scoop or P.climb else AN.idle + dt
	var look := roundf(sin(t_ * .8) * 2) / 2 if AN.idle > 3 else clampf(roundf(-dFace / maxf(dt, 1e-3) * .3 * 2) / 2, -1, 1)
	face.setup(expr, AN.bl > 0, look, S.look.face, Color(S.look.eye))
	var head := part("head")
	var hy := sin(t_ * .8) * .5 if AN.idle > 3 else clampf(-dFace / maxf(dt, 1e-3) * .08, -.4, .4)
	if AN.wave > 0 and AN.has("wave_at"): # look at the fish
		var to: Vector3 = AN.wave_at - head.global_position
		hy = clampf(atan2(sin(atan2(to.x, to.z) - P.face), cos(atan2(to.x, to.z) - P.face)), -1.0, 1.0)
	if AN.sitk > .5: hy = sin(t_ * .3) * .15
	head.rotation.y = G.damp(head.rotation.y, hy, 4, dt)
	head.rotation.x = G.damp(head.rotation.x, .35 if P.scoop else (-.4 if P.dive or P.slide or P.climb else (-.3 if vSwim and P.vy > 0 else 0.0)), 6, dt)
	# antenna spring + beacon blink
	var ax: float = (P.vx - AN.pvx) / maxf(dt, 1e-3)
	var az: float = (P.vz - AN.pvz) / maxf(dt, 1e-3)
	var ay: float = (P.vy - AN.pvy) / maxf(dt, 1e-3)
	AN.pvx = P.vx; AN.pvz = P.vz; AN.pvy = P.vy
	var c := cos(P.face); var sn := sin(P.face)
	var fwd := ax * sn + az * c
	var side := ax * c - az * sn
	AN.avX += (-AN.antX * 90 - AN.avX * 6 - clampf(fwd, -80, 80) * .05 - clampf(ay, -200, 200) * .004) * dt
	AN.antX += AN.avX * dt
	AN.avZ += (-AN.antZ * 90 - AN.avZ * 6 + clampf(side, -80, 80) * .05) * dt
	AN.antZ += AN.avZ * dt
	var ant := part("ant")
	ant.rotation.x = clampf(AN.antX, -.8, .8)
	ant.rotation.z = clampf(AN.antZ, -.8, .15 if S.hat != "" else .8) # positive tips it toward the hat
	if S.hat != built_hat: build_hat()
	_knits(dt)
	if hat_spin: hat_spin.rotation.y += dt * (30.0 if hs > 2 or not P.onG else 4.0)
	AN.beep = fmod(AN.beep + dt, 1.6)
	var on: bool = AN.beep < .14 or (AN.beep > .26 and AN.beep < .36)
	var ac := Color(S.look.ant)
	mat("tip").albedo_color = ac if on else ac * Color(.25, .25, .25)
	halo_mat.set_shader_parameter("col", ac)
	var op: float = halo_mat.get_shader_parameter("opacity")
	op = G.damp(op, .95 if on else 0.0, 30.0 if on else 10.0, dt)
	halo_mat.set_shader_parameter("opacity", op)
	part("halo").scale = Vector3.ONE * (.55 + op * .35)
	# tank gauge + chest meter + scoop
	var f := clampf(S.carry / G.cap(), 0, 1)
	part("meter").scale.x = maxf(.001, f)
	part("scoopW").scale = Vector3(maxf(.001, f), maxf(.001, f) * .5, maxf(.001, f))
	if TK.get("fill"):
		var v: float = maxf(.001, TK.fmax * f)
		if TK.axis == "z": TK.fill.scale.z = v
		else: TK.fill.scale.y = v
	if TK.get("swirl"):
		TK.swirl.rotation.z += dt * (2 + 6 * f)
		TK.swirl.scale = Vector3.ONE * (.25 + .75 * f)
		TK.swirl.material_override.albedo_color = Color(.35 + .5 * f, .2 + .35 * f, .6 + .4 * f)
	# Heli-brella: folded on the back, pops open in the left hand and spins when you fly
	var opn: float = AN.brOpen
	part("jet").visible = bool(S.jet) and opn < .5
	part("brella").visible = bool(S.jet) and opn > .03
	if part("brella").visible:
		var o := maxf(.08, G.smooth(opn))
		var rotor := part("rotor")
		rotor.scale = Vector3(o, lerpf(1.7, 1, o), o)
		rotor.rotation.y += dt * (26.0 if P.jetting else 6 * opn)
		if P.jetting and randf() < dt * 22:
			var gy2 := G.ground_at(P.x, P.z)
			if P.y - gy2 < 7:
				var a2 := randf() * TAU
				G.fx.emit(Vector3(P.x + cos(a2) * .8, gy2 + .08, P.z + sin(a2) * .8), Vector3(cos(a2) * 5, .6, sin(a2) * 5), .6, .24, Fx.SAND if -gy2 < 200 else Fx.DUST, -1, 2)
			else:
				var w := rotor.global_position
				G.fx.emit(Vector3(w.x + (randf() - .5) * 1.4, w.y - .3, w.z + (randf() - .5) * 1.4), Vector3(0, -5, 0), .4, .1, Fx.FOAM, 0, 1)
	part("prop").visible = S.prop > 0
	if part("prop").visible: part("prop").rotation.y += dt * ((40.0 if hs > 1 else 12.0) if P.swim else 2.0)
	var gy := G.ground_at(P.x, P.z)
	shadow_blob.global_position = Vector3(P.x, gy + .04, P.z)
	shadow_blob.visible = not P.swim and not S.shadows
	(shadow_blob.material_override as StandardMaterial3D).albedo_color.a = .22 * clampf(1 - (P.y - gy) / 6, 0, 1)
