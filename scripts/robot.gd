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
	_build_beams()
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
	var torso := part("torso")
	for s in [-1, 1]:
		var arm := part("arms.0" if s < 0 else "arms.1")
		arm.position.x = s * .46 # tuck the shoulder ball into its socket
		# the shoulder socket on the torso, and the jointed arm (shoulder ball, upper arm, elbow, forearm with
		# its orange guard, wrist cuff): Blender models (tools/blender/build_gear.py), mirrored for the left
		var sock := Assets.instance("rb_socket")
		sock.position = arm.position - torso.position + Vector3(-s * .07, 0, 0)
		sock.scale.x = s
		torso.add_child(sock)
		var tube := arm.get_child(1) as MeshInstance3D
		if tube: tube.visible = false # (the plain exported tube)
		var limb := Assets.instance("rb_arm")
		limb.scale.x = s
		arm.add_child(limb)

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
		var housing := Assets.instance("rb_lamp") # a chrome cup round the bulb (build_misc.py)
		housing.position = b.position
		part("head").add_child(housing)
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
	var dark: float = G.world.uw_dark if G.world else 0.0
	rng *= 1.0 + .8 * dark # (in the black, the beams reach further and burn brighter)
	for L in lamps:
		L.visible = lamp_k > .02
		L.light_energy = lamp_k * (2.2 + .4 * lvl) * .4 * (1.0 + 1.5 * dark) # (Forward+ lights in linear space: much brighter)
		L.spot_range = rng
	lamp_bulb.emission_energy_multiplier = lamp_k * 3.0
	# the beams in the water: the sea dust in them lit up, and a faint shaft of light
	if beam_mat == null or shaft_mat == null: return
	var under := deep > 1.0
	var k := lamp_k if under else 0.0
	beam_dust.visible = k > .02
	for b in beams: (b as MeshInstance3D).visible = k > .02
	if k > .02:
		var hb := part("head").global_basis
		var dir := (hb * Vector3(0, -.12, 1)).normalized()
		beam_mat.set_shader_parameter("head", head + dir * .3)
		beam_mat.set_shader_parameter("dir", dir)
		beam_mat.set_shader_parameter("on", k)
		beam_mat.set_shader_parameter("reach", rng)
		shaft_mat.set_shader_parameter("on", k * (.5 + .5 * dark))
		var L2 := rng * .6
		for bm in beams:
			(bm as MeshInstance3D).scale = Vector3(L2 * .55, L2, L2 * .55)
			(bm as MeshInstance3D).position = Vector3(0, 0, L2 * .5)

## the lit sea dust and the light shafts in front of his lamps (shown only under water)
var beam_dust: MultiMeshInstance3D
var beam_mat: ShaderMaterial
var beams: Array = []
var shaft_mat: ShaderMaterial
func _build_beams() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = 4500
	var rr := RandomNumberGenerator.new()
	rr.seed = 7
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rr.randf_range(.5, 1.5)), Vector3(rr.randf_range(0, 40), rr.randf_range(0, 40), rr.randf_range(0, 40))))
	beam_dust = MultiMeshInstance3D.new()
	beam_dust.multimesh = mm
	beam_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BEAM_DUST
	beam_mat.shader = sh
	beam_dust.material_override = beam_mat
	beam_dust.extra_cull_margin = 16384
	beam_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam_dust.visible = false
	beam_dust.top_level = true # (its own world-space box: it doesn't ride along with his transform)
	add_child(beam_dust)
	shaft_mat = ShaderMaterial.new()
	var sh2 := Shader.new()
	sh2.code = SHAFT
	shaft_mat.shader = sh2
	for s2 in [-1, 1]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = .01
		cyl.bottom_radius = .5 # (× the length: the cone opens about 15 degrees each way)
		cyl.height = 1.0
		cyl.radial_segments = 16
		cyl.cap_top = false
		cyl.cap_bottom = false
		var piv := Node3D.new()
		piv.position = Vector3(s2 * .25, .49, .36)
		piv.rotation = Vector3(-.12, s2 * .06, 0)
		part("head").add_child(piv)
		var m := MeshInstance3D.new()
		m.mesh = cyl
		m.material_override = shaft_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.rotation.x = -PI / 2 # (the cylinder lies along +z, narrow end at his face, opening away)
		m.visible = false
		piv.add_child(m)
		beams.append(m)

const BEAM_DUST := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, fog_disabled;
uniform vec3 head;
uniform vec3 dir = vec3(0.0, 0.0, 1.0);
uniform float on = 0.0;
uniform float reach = 26.0;
varying float lit;
void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz;
	float s = fract(sin(dot(b, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	vec3 drift = vec3(sin(TIME * 0.3 + s * 30.0) * 0.4, sin(TIME * 0.2 + s * 9.0) * 0.3 - TIME * 0.05, cos(TIME * 0.25 + s * 20.0) * 0.4);
	vec3 p = head + mod(b + drift - head + 20.0, 40.0) - 20.0;
	vec3 v = p - head;
	float along = dot(v, dir);
	float c = dot(normalize(v), dir);
	lit = on * smoothstep(0.93, 0.975, c) * (1.0 - smoothstep(reach * 0.35, reach * 0.8, along)) * smoothstep(0.3, 1.2, along);
	vec4 vp = VIEW_MATRIX * vec4(p, 1.0);
	float sc = length(MODEL_MATRIX[0].xyz) * 0.05;
	POSITION = PROJECTION_MATRIX * (vp + vec4(VERTEX.xy * sc, 0.0, 0.0));
}
void fragment() {
	float r = length(UV - 0.5);
	if (r > 0.5 || lit < 0.002) discard;
	ALBEDO = vec3(1.0, 0.95, 0.82) * lit * (1.0 - smoothstep(0.1, 0.5, r)) * 2.4;
}
"""
const SHAFT := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, fog_disabled;
uniform float on = 0.0;
void fragment() {
	// brightest by the lamp, fading along the beam, and soft at the edges of the cone
	float along = UV.y;
	float edge = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = vec3(1.0, 0.95, 0.8) * on * 0.035 * pow(1.0 - along, 3.0) * smoothstep(0.0, 0.08, along) * edge;
}
"""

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
	if w.get("ant", false): # a tiny mitten on the antenna tip
		var tip := part("tip")
		var mit := Node3D.new()
		tip.add_child(mit)
		mit.scale = Vector3.ONE / maxf(tip.scale.x, .01) # (the tip blinks and scales; the mitten shouldn't)
		mit.add_child(Assets.instance("knit_mitten")) # (build_extras.py)
	if w.get("scarf", false): # a striped scarf around the neck, two ends hanging and flapping
		var torso := part("torso")
		var sc := Node3D.new()
		sc.position = Vector3(0, .7, 0)
		torso.add_child(sc)
		sc.add_child(Assets.instance("knit_scarf")) # three ribbed, striped rolls and a knot (build_extras.py)
		for s in [-1, 1]:
			var end := Node3D.new()
			end.add_child(Assets.instance("knit_scarf_end"))
			_dangle(torso, Vector3(.14 * s, .7, .38), .06, end, red)
	var charm: String = w.get("charm", "")
	if charm != "": # a knitted charm on a string, hanging from his hip
		var bob := Node3D.new()
		bob.add_child(Assets.instance({"heart": "knit_heart", "fish": "knit_fish"}.get(charm, "knit_star"))) # (build_extras.py)
		_dangle(part("torso"), Vector3(.39, .2, .2), .2, bob, cream)
	if w.get("warmers", false): # stripy leg warmers
		for lg in ["legs.0", "legs.1"]:
			var L := part(lg)
			L.add_child(Assets.instance("knit_warmer")) # ribbed stripes with a blue cuff (build_extras.py)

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
	# the hats are Blender models (build_misc.py); the propeller on the beanie spins on its own
	if ResourceLoader.exists("res://models/hat_%s.glb" % h): g.add_child(Assets.instance("hat_" + h))
	if h == "beanie":
		hat_spin = Node3D.new()
		hat_spin.position = Vector3(0, .265, 0)
		g.add_child(hat_spin)
		hat_spin.add_child(_m(_sph(.022), Color("ffd23c"), Vector3.ZERO, .4))
		for s2 in [-1, 1]:
			var bl := _m(_box(.17, .006, .045), Color("e8463c") if s2 > 0 else Color("2aa3e6"), Vector3(s2 * .095, 0, 0), .5)
			bl.rotation.x = .25 * s2
			hat_spin.add_child(bl)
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
		_dress(tank_node, keys, "tank_%d" % built_tank)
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
		_dress(tool_node, keys, "tool_%d" % built_arm)
		part("arms.0").add_child(tool_node)
		TL = {"spin": keys.get("TL.spin"), "squash": keys.get("TL.squash"), "crank": keys.get("TL.crank")}
		part("nozzle").position = Vector3(d.nozzle[0], d.nozzle[1], d.nozzle[2])
		part("scoop").visible = d.scoop

## swap an exported tank or tool's static shell for its Blender model (tools/blender/build_gear.py); the
## named moving parts (the water gauge, the swirl, spinning fans, the crank, the squeeze bulb) stay
func _dress(root: Node3D, keys: Dictionary, model: String) -> void:
	if not ResourceLoader.exists("res://models/%s.glb" % model): return
	var keep: Array = keys.values()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var n: Node = mi
		var kept := false
		while n != null and n != root:
			if n in keep:
				kept = true
				break
			n = n.get_parent()
		if not kept: (mi as MeshInstance3D).visible = false
	root.add_child(Assets.instance(model))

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
	AN.crouch = G.damp(AN.crouch, .17 if P.crouch else (.1 if P.scoop or P.dunk > 0 else (.03 if P.dump > 0 else 0.0)), 14.0 if P.crouch else 10.0, dt)
	part("torso").position.y = .42 - AN.crouch
	# DJ Woofer's party: everybody dances (walking or standing still), in time with the song
	var dancing: bool = G.events != null and G.events.partying() and P.onG and not P.swim and not P.climb and not P.slide and not P.dive and not P.scoop and P.dump <= 0 and AN.sitk < .01
	var beat := G.time * TAU * 124.0 / 60.0 / 2
	rig.position.y = ((absf(sin(P.walk)) * .07 * minf(norm, 1) * (.4 if P.crouch else 1.0)) if P.onG and moving and not P.swim and not P.slide else 0.0) + (sin(t_ * 3) * .05 if swimming else 0.0) + (sin(t_ * 2.2) * .012 if not moving and P.onG and not P.slide and not steepV else 0.0) + AN.pitch * .28 + (absf(sin(P.climbPh)) * .05 if P.climb else 0.0)
	var dunk_lean := sin(clampf(1.0 - P.dunk / P.DUNK, 0, 1) * PI) * .4 if P.dunk > 0 else 0.0
	rig.rotation = Vector3(AN.lean + (.35 if P.scoop else 0.0) + dunk_lean + AN.pitch + ((1 - AN.flip) * PI * 2 if AN.flip > 0 else 0.0), 0, AN.roll + (sin(t_ * 3) * .08 if swimming else 0.0))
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
			if P.dunk > 0: # the dunk: reach forward and down into the water, then lift the handful up
				var k := 1.0 - P.dunk / P.DUNK
				var dip := sin(minf(k / .55, 1.0) * PI * .5) if k < .55 else 1.0 - G.smooth((k - .55) / .45)
				bP = lerpf(-1.25, -.35, dip) - (.35 * sin(clampf((k - .55) / .45, 0, 1) * PI) if k > .55 else 0.0)
				aP = .05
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
	elif P.scoop or P.dunk > 0: expr = "scoop"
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
	head.rotation.x = G.damp(head.rotation.x, .35 if P.scoop or P.dunk > 0 else (-.4 if P.dive or P.slide or P.climb else (-.3 if vSwim and P.vy > 0 else 0.0)), 6, dt)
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
