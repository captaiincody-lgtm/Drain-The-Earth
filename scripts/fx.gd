class_name Fx
extends Node3D
## Particles, ripples, the pump and pour streams, the whirlpool, splashes, footprints and the underwater look.

const WATER := [.6, .9, 1]
const FOAM := [1, 1, 1]
const SAND := [.93, .84, .64]
const DUST := [.8, .72, .6]
const GOLD := [1, .85, .3]
const BUBBLE := [.8, .95, 1]
const SMOKE := [.35, .35, .4]
const SPEED := [1, 1, 1]
const CONF := [[1, .4, .4], [1, .85, .3], [.4, .9, .5], [.4, .7, 1], [.9, .5, 1]]
const PART_WORLD := .6 # a particle of "size" 1 is about this many meters across

# ---------------------------------------------------------------- particles (ring buffer)
const PMAX := 4000
var P_pos := PackedVector3Array()
var P_vel := PackedVector3Array()
var P_life := PackedFloat32Array()
var P_max := PackedFloat32Array()
var P_size := PackedFloat32Array()
var P_col := PackedColorArray()
var P_grav := PackedFloat32Array()
var P_drag := PackedFloat32Array()
var P_fade := PackedByteArray()
var P_kind := PackedByteArray() # the particle's cartoon shape (particle.gdshader)
var p_head := 0
var p_mm: MultiMesh

# ---------------------------------------------------------------- ripples
const RIPN := 64
var rips: Array = []
var rip_mm: MultiMesh

# ---------------------------------------------------------------- streams + whirl
var intake := {}
var pour := {}
var siph := {}
var siph_t := 0.0
var whirl: MeshInstance3D
var whirl_mat: ShaderMaterial

# ---------------------------------------------------------------- footprints
const FPN := 220
var prints: Array = []
var fp_head := 0
var fp_mm: MultiMesh

# ---------------------------------------------------------------- underwater
var snow_mat: ShaderMaterial
var snow: MultiMeshInstance3D
var ray_mat: ShaderMaterial
var rays: Array = []

func _ready() -> void:
	G.fx = self
	P_pos.resize(PMAX); P_vel.resize(PMAX); P_life.resize(PMAX); P_max.resize(PMAX); P_size.resize(PMAX); P_col.resize(PMAX); P_grav.resize(PMAX); P_drag.resize(PMAX); P_fade.resize(PMAX); P_kind.resize(PMAX)
	var quad := QuadMesh.new()
	p_mm = _mm(quad, PMAX, "res://shaders/particle.gdshader", 4, true)
	var M: Models = G.models
	rip_mm = _mm(M.mesh(int(M.D.ringGeo)), RIPN, "res://shaders/ripple.gdshader", 3)
	var fq := PlaneMesh.new()
	fq.size = Vector2(.27, .42)
	fp_mm = _mm(fq, FPN, "res://shaders/foot.gdshader", 1)
	var fimg := Image.create_from_data(64, 128, false, Image.FORMAT_L8, FileAccess.get_file_as_bytes("res://data/foot.r8"))
	fimg.flip_y()
	(fp_mm.get_meta("mat") as ShaderMaterial).set_shader_parameter("tex", ImageTexture.create_from_image(fimg))
	for i in FPN: prints.append(null)
	intake = _stream(7)
	pour = _stream(5)
	siph = _stream(6)
	whirl = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1; disc.bottom_radius = 1; disc.height = .001; disc.radial_segments = 40; disc.rings = 1
	whirl.mesh = disc
	whirl_mat = ShaderMaterial.new()
	whirl_mat.shader = load("res://shaders/whirl.gdshader")
	whirl_mat.render_priority = 3
	whirl.material_override = whirl_mat
	whirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	whirl.visible = false
	add_child(whirl)
	# marine snow
	var smm := MultiMesh.new()
	smm.transform_format = MultiMesh.TRANSFORM_3D
	smm.use_custom_data = true
	smm.mesh = quad
	smm.instance_count = 1100
	for i in 1100:
		smm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf(), randf(), randf())))
		smm.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	snow = MultiMeshInstance3D.new()
	snow.multimesh = smm
	snow_mat = ShaderMaterial.new()
	snow_mat.shader = load("res://shaders/snow.gdshader")
	snow_mat.set_shader_parameter("on", 0.0)
	snow_mat.render_priority = 6
	snow.material_override = snow_mat
	snow.extra_cull_margin = 16384
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.visible = false
	add_child(snow)
	ray_mat = ShaderMaterial.new()
	ray_mat.shader = load("res://shaders/ray.gdshader")
	ray_mat.set_shader_parameter("on", 0.0)
	ray_mat.render_priority = 6
	for i in 9:
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.center_offset = Vector3(0, -.5, 0)
		m.mesh = q
		m.material_override = ray_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 16384
		m.visible = false
		m.rotation_order = EULER_ORDER_XYZ
		add_child(m)
		rays.append({"m": m, "a": randf() * 6.28, "r": 4 + randf() * 16, "w": 1.5 + randf() * 3, "ph": randf() * 9})

func _mm(mesh: Mesh, n: int, shader: String, prio: int, custom := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load(shader)
	mat.render_priority = prio
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384
	add_child(mi)
	mm.set_meta("mat", mat)
	return mm

func emit(p: Vector3, v: Vector3, life: float, size: float, col, grav := -14.0, drag := 1.2, fade := 1, kind := -1) -> void:
	var i := p_head
	p_head = (p_head + 1) % PMAX
	P_pos[i] = p; P_vel[i] = v; P_life[i] = life; P_max[i] = life; P_size[i] = size
	P_col[i] = Color(col[0], col[1], col[2])
	P_grav[i] = grav; P_drag[i] = drag; P_fade[i] = fade
	P_kind[i] = kind if kind >= 0 else _kind(col)

## which cartoon shape a particle gets, from what it is (its colour constant)
func _kind(col) -> int:
	if col == GOLD: return 1
	if col == SMOKE or col == DUST: return 2
	if col == BUBBLE: return 3
	for c in CONF:
		if col == c: return 4
	return 0

func _update_parts(dt: float) -> void:
	var buf := PackedFloat32Array()
	var n := 0
	for i in PMAX:
		if P_life[i] <= 0: continue
		P_life[i] -= dt
		if P_life[i] <= 0: continue
		var v := P_vel[i]
		var g := P_grav[i]
		v.y += g * dt
		var dr := exp(-P_drag[i] * dt)
		v.x *= dr; v.z *= dr
		if g >= 0: v.y *= dr
		P_vel[i] = v
		var p := P_pos[i] + v * dt
		P_pos[i] = p
		var f := P_life[i] / P_max[i]
		var a := minf(1, f * 2) if P_fade[i] else 1.0
		var s := P_size[i] * (1 + (1 - f) * 2 if P_fade[i] == 2 else 1.0) * PART_WORLD
		var c := P_col[i]
		buf.append_array([s, 0, 0, p.x, 0, s, 0, p.y, 0, 0, s, p.z, c.r, c.g, c.b, a, P_kind[i], fmod(i * .6180339, 1.0), f, 0])
		n += 1
	buf.resize(PMAX * 20)
	p_mm.buffer = buf
	p_mm.visible_instance_count = n

# ---------------------------------------------------------------- ripples
func ripple(p: Vector3, r1 := 2.5, life := 1.2, a := .55, r0 := .15) -> void:
	if rips.size() >= RIPN: rips.pop_front()
	rips.append({"p": p, "r0": r0, "r1": r1, "life": life, "max": life, "a": a})

func _update_ripples(dt: float) -> void:
	var i := rips.size() - 1
	while i >= 0:
		rips[i].life -= dt
		if rips[i].life <= 0: rips.remove_at(i)
		i -= 1
	var buf := PackedFloat32Array()
	for r in rips:
		var t: float = 1 - r.life / r.max
		var e := 1 - pow(1 - t, 2.2)
		var s := lerpf(r.r0, r.r1, e)
		var w := G.surface_at(r.p.x, r.p.z)
		var y: float = (w[0] if w.size() else r.p.y) + .04
		buf.append_array([s, 0, 0, r.p.x, 0, 1, 0, y, 0, 0, s, r.p.z, 1, 1, 1, r.a * pow(1 - t, 1.4)])
	var n := rips.size()
	buf.resize(RIPN * 16)
	rip_mm.buffer = buf
	rip_mm.visible_instance_count = n

# ---------------------------------------------------------------- streams
const SEG := 30
const RAD := 9
func _stream(spd: float) -> Dictionary:
	var m := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/stream.gdshader")
	mat.set_shader_parameter("spd", spd)
	mat.render_priority = 5
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 16384
	m.visible = false
	add_child(m)
	var idx := PackedInt32Array()
	for i in SEG:
		for j in RAD:
			var a := i * RAD + j
			var b := i * RAD + (j + 1) % RAD
			var c := (i + 1) * RAD + j
			var d := (i + 1) * RAD + (j + 1) % RAD
			idx.append_array([a, b, c, b, d, c])
	var uv := PackedVector2Array()
	for i in SEG + 1:
		for j in RAD: uv.append(Vector2(float(i) / SEG, float(j) / RAD))
	var am := ArrayMesh.new()
	m.mesh = am
	return {"m": m, "mat": mat, "mesh": am, "idx": idx, "uv": uv, "on": 0.0}

func _shape_stream(st: Dictionary, path: Callable, radius: Callable) -> void:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var length := 0.0
	var prev := Vector3.ZERO
	for i in SEG + 1:
		var t := float(i) / SEG
		var p: Vector3 = path.call(t)
		var q: Vector3
		if i < SEG: q = path.call(t + 1.0 / SEG)
		else: q = p + (p - path.call(t - 1.0 / SEG))
		var tg := (q - p).normalized()
		var n := tg.cross(Vector3.RIGHT if absf(tg.y) > .95 else Vector3.UP).normalized()
		var b := tg.cross(n)
		var r: float = radius.call(t)
		for j in RAD:
			var a := float(j) / RAD * TAU
			var o := n * cos(a) + b * sin(a)
			pos.append(p + o * r)
			nrm.append(o)
		if i: length += prev.distance_to(p)
		prev = p
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = st.uv
	arr[Mesh.ARRAY_INDEX] = st.idx
	st.mesh.clear_surfaces()
	st.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.mat.set_shader_parameter("len", length)

func _update_streams(dt: float, P: Player) -> void:
	var tier: int = G.S.arm
	var hp: Vector3 = G.robot.hand_pos()
	var t_ := G.time
	intake.on = G.damp(intake.on, 1.0 if P.scoop else 0.0, 14.0 if P.scoop else 8.0, dt)
	# under water there's no stream from the surface: the water swirls straight into the intake
	var hw := G.water_at(hp.x, hp.z)
	var sub: bool = hw.size() > 0 and hp.y < float(hw[0]) - .25
	if sub:
		intake.m.visible = false
		whirl.visible = false
		if P.scoop: _suck(dt, hp, tier)
		_update_pour(dt, P, hp)
		return
	intake.m.visible = intake.on > .02
	whirl.visible = intake.on > .02 and tier > 0
	if intake.m.visible:
		var A := P.src_pt if P.src_pt != Vector3.ZERO else P.reach_pt
		var B := hp
		var d := A.distance_to(B)
		# a bigger, better-tuned pump pulls a thicker stream
		var pp := G.parts_of("arm", tier)
		var thick: float = 1 + .12 * pp.imp + .18 * pp.wide
		var rA := (.08 + .05 * tier if tier else .05) * thick
		var rB := (.035 + .012 * tier if tier else .03) * thick
		var on: float = intake.on
		_shape_stream(intake, func(t: float) -> Vector3:
			var sw := (1 - t) * (1 - t) * .14
			var ph := t_ * 9 + t * 10
			return Vector3(lerpf(A.x, B.x, t) + cos(ph) * sw, lerpf(A.y, B.y, t) + sin(t * PI) * d * .18, lerpf(A.z, B.z, t) + sin(ph) * sw),
			func(t: float) -> float: return lerpf(rA, rB, pow(t, .6)) * (1 + .18 * sin(t * 22 - t_ * 26)) * on)
		intake.mat.set_shader_parameter("on", on)
		if whirl.visible:
			var w := G.water_at(A.x, A.z)
			whirl.position = Vector3(A.x, (w[0] if w.size() else A.y) + .05, A.z)
			whirl.scale = Vector3.ONE * (.4 + tier * .22)
			whirl_mat.set_shader_parameter("on", on)
		G.robot.AN.ripT -= dt
		if G.robot.AN.ripT <= 0:
			G.robot.AN.ripT = .28
			ripple(A, 1 + tier * .3, .9, .45)
	_update_pour(dt, P, hp)

## (under water) little motes of water and bubbles spiralling into the intake from all around it
var _suck_acc := 0.0
func _suck(dt: float, hp: Vector3, tier: int) -> void:
	var r := .9 + .25 * tier
	_suck_acc += dt * (28.0 + 8.0 * tier)
	while _suck_acc >= 1.0:
		_suck_acc -= 1.0
		var dir := Vector3(randf_range(-1, 1), randf_range(-.6, 1), randf_range(-1, 1)).normalized()
		var p := hp + dir * r * randf_range(.7, 1.0)
		var to := hp - p
		var life := randf_range(.35, .55)
		var tang := dir.cross(Vector3.UP).normalized() * .9 # (a little swirl)
		emit(p, to / life + tang, life, randf_range(.06, .13), BUBBLE if randf() < .35 else WATER, 0.0, 0.0)

func _update_pour(dt: float, P: Player, hp: Vector3) -> void:
	var tier: int = G.S.arm
	var t_ := G.time
	pour.on = G.damp(pour.on, 1.0 if P.dump > 0 else 0.0, 16.0 if P.dump > 0 else 7.0, dt)
	pour.m.visible = pour.on > .02
	if pour.m.visible:
		var pr: Vector3 = G.depot.pour_to(Vector3(P.x, P.y, P.z))
		var d := Vector2(pr.x - hp.x, pr.z - hp.z).length()
		var arc := .5 + d * .28
		var on: float = pour.on
		_shape_stream(pour, func(t: float) -> Vector3: return Vector3(lerpf(hp.x, pr.x, t), lerpf(hp.y, pr.y, t) + 4 * t * (1 - t) * arc, lerpf(hp.z, pr.z, t)),
			func(t: float) -> float: return (.045 + .014 * tier) * (1 - .35 * t) * (.85 + .15 * sin(t * 30 - t_ * 30)) * on)
		pour.mat.set_shader_parameter("on", on)
		if P.dump > 0 and randf() < dt * 40: emit(Vector3(pr.x + (randf() - .5) * .3, pr.y, pr.z + (randf() - .5) * .3), Vector3((randf() - .5) * 3, 1.5 + randf() * 2.5, (randf() - .5) * 3), .5, .16, FOAM if randf() < .5 else WATER, -16, .5)

func siphon(_liters: float) -> void:
	siph_t = 1.3
	G.sfx.play("pour")

func _update_siphon(dt: float) -> void:
	siph_t = maxf(0, siph_t - dt)
	siph.on = G.damp(siph.on, 1.0 if siph_t > 0 else 0.0, 14.0 if siph_t > 0 else 6.0, dt)
	siph.m.visible = siph.on > .02
	if not siph.m.visible: return
	var a: Vector3 = G.robot.part("torso").global_position + G.robot.part("torso").global_basis.z * -.6 + Vector3(0, .5, 0)
	var b: Vector3 = G.depot.pour_point()
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	var arc := 2.0 + d * .35
	var t_ := G.time
	var on: float = siph.on
	_shape_stream(siph, func(t: float) -> Vector3: return Vector3(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t) + 4 * t * (1 - t) * arc, lerpf(a.z, b.z, t)),
		func(t: float) -> float: return .14 * (1 - .4 * t) * (.85 + .15 * sin(t * 30 - t_ * 30)) * on)
	siph.mat.set_shader_parameter("on", on)
	if siph_t > 0 and randf() < dt * 30: emit(Vector3(b.x + (randf() - .5) * .4, b.y, b.z + (randf() - .5) * .4), Vector3((randf() - .5) * 3, 2 + randf() * 2.5, (randf() - .5) * 3), .5, .18, FOAM if randf() < .5 else WATER, -16, .5)

# ---------------------------------------------------------------- splashes
func big_splash(p: Vector3, v: float) -> void:
	var n := int(minf(150, 40 + v * 6))
	for q in n: # the crown: a ring of spray thrown up and out
		var a := randf() * TAU
		var sp := 1.8 + randf() * 3.0 + v * .14
		emit(Vector3(p.x + cos(a) * .5, p.y + .05, p.z + sin(a) * .5), Vector3(cos(a) * sp, 4 + randf() * 5 + v * .3, sin(a) * sp), .9 + randf() * .4, .18 + randf() * .16, FOAM if randf() < .6 else WATER, -16, .35)
	for q in int(minf(40, 10 + v * 2.5)): # the column
		emit(Vector3(p.x + (randf() - .5) * .4, p.y + .1, p.z + (randf() - .5) * .4), Vector3((randf() - .5) * 1.2, 7 + randf() * 6 + v * .4, (randf() - .5) * 1.2), .9, .26, FOAM, -18, .3)
	for q in int(minf(50, 12 + v * 3)): # droplets that fly farther
		var a := randf() * TAU
		var sp := 4 + randf() * 4 + v * .2
		emit(Vector3(p.x, p.y + .2, p.z), Vector3(cos(a) * sp, 5 + randf() * 6, sin(a) * sp), 1.2, .1 + randf() * .06, WATER, -20, .2)
	for q in 36: # mist
		var a := randf() * TAU
		emit(Vector3(p.x + cos(a) * .9, p.y + .3, p.z + sin(a) * .9), Vector3(cos(a) * 1.8, .8 + randf(), sin(a) * 1.8), 1.4, .5, [.92, .97, 1], -1, 1.5, 2)
	_later.append([G.time + .3, p, v]) # the jet that shoots back up once the hole closes
	ripple(p, 2.2 + v * .12, 1.1, .7, .3)
	ripple(p, 3.6 + v * .18, 1.7, .5, .5)
	ripple(p, 5.2 + v * .22, 2.4, .32, .8)
	ripple(p, 7.5 + v * .3, 3.2, .2, 1.2)
	if v > 6:
		for q in 40: emit(Vector3(p.x + (randf() - .5) * 1.2, p.y - .3 - randf() * 1.5, p.z + (randf() - .5) * 1.2), Vector3((randf() - .5) * 1.5, 1 + randf() * 2, (randf() - .5) * 1.5), 1.6, .12, BUBBLE, 2.5, .6)

var _later: Array = []
func _update_later() -> void:
	var i := _later.size() - 1
	while i >= 0:
		var e: Array = _later[i]
		if G.time >= e[0]:
			_later.remove_at(i)
			var p: Vector3 = e[1]
			var v: float = e[2]
			for q in int(minf(30, 8 + v * 2)):
				emit(Vector3(p.x + (randf() - .5) * .25, p.y + .1, p.z + (randf() - .5) * .25), Vector3((randf() - .5) * .8, 5 + randf() * 4 + v * .25, (randf() - .5) * .8), .8, .22, FOAM if randf() < .7 else WATER, -18, .2)
		i -= 1

func small_splash(p: Vector3) -> void:
	for q in 9:
		var a := randf() * TAU
		emit(p + Vector3(0, .05, 0), Vector3(cos(a) * 1.4, 1.5 + randf() * 1.5, sin(a) * 1.4), .5, .12, FOAM if randf() < .5 else WATER, -14, .6)
	ripple(p, 1.3, .8, .5, .1)

# ---------------------------------------------------------------- footprints
func footprint(x: float, z: float, yaw: float, at_y := NAN) -> void:
	var g := G.grad_at(x, z)
	var n := Vector3(-g.x, 1, -g.y).normalized()
	var q := Quaternion(Vector3.UP, n) * Quaternion(Vector3.UP, yaw)
	var i := fp_head
	fp_head = (fp_head + 1) % FPN
	if not is_nan(at_y): q = Quaternion(Vector3.UP, yaw)
	prints[i] = {"x": x, "z": z, "t": 0.0, "xf": Transform3D(Basis(q), Vector3(x, (G.ground_at(x, z) if is_nan(at_y) else at_y) + .02, z))}
	fp_mm.visible_instance_count = maxi(fp_mm.visible_instance_count, i + 1)

func _update_prints(dt: float) -> void:
	var buf := PackedFloat32Array()
	for i in FPN:
		var p = prints[i]
		if p == null:
			buf.append_array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 0])
			continue
		p.t += dt
		var a: float = .42 * (1 - p.t / 30)
		var w := G.water_at(p.x, p.z)
		if w.size() and w[0] > G.ground_at(p.x, p.z) + .02: # water washes them away
			p.t += dt * 6
			a *= .6
		var b: Basis = p.xf.basis
		var o: Vector3 = p.xf.origin
		buf.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, 1, 1, 1, maxf(0, a)])
	fp_mm.buffer = buf

static func on_boardwalk(x: float, z: float) -> bool:
	return absf(x - 6) < 1.75 and z > G.EZ(38.4) and z < G.EZ(20.8)

# ---------------------------------------------------------------- underwater
func _update_underwater(dt: float, uw: bool, depth_below: float, cam: Vector3) -> void:
	var on := 1.0 if uw else 0.0
	var son: float = G.damp(snow_mat.get_shader_parameter("on"), on, 4, dt)
	snow_mat.set_shader_parameter("on", son)
	snow_mat.set_shader_parameter("cam", cam)
	snow.visible = son > .01
	var shaft := clampf(1 - depth_below / 140, 0, 1) if uw else 0.0
	var ron: float = G.damp(ray_mat.get_shader_parameter("on"), shaft, 3, dt)
	ray_mat.set_shader_parameter("on", ron)
	var w := G.water_at(cam.x, cam.z)
	var surf: float = w[0] if w.size() else cam.y
	for r in rays:
		r.m.visible = ron > .01
		if not r.m.visible: continue
		r.a += dt * .03
		var x: float = cam.x + cos(r.a + r.ph) * r.r
		var z: float = cam.z + sin(r.a + r.ph) * r.r
		var length := minf(60, maxf(8, surf - G.ground_at(x, z)))
		r.m.position = Vector3(x, surf, z)
		r.m.scale = Vector3(r.w * (1 + .2 * sin(G.time * .7 + r.ph)), length, 1)
		var b := Basis.from_euler(Vector3(0, atan2(cam.x - x, cam.z - z), 0), EULER_ORDER_XYZ) * Basis(Vector3.RIGHT, -.18) * Basis(Vector3.BACK, .32)
		r.m.basis = b
		r.m.scale = Vector3(r.w * (1 + .2 * sin(G.time * .7 + r.ph)), length, 1)
	if uw and randf() < dt * 3:
		var a := randf() * 6.28
		var rr := 3 + randf() * 14
		var x := cam.x + cos(a) * rr
		var z := cam.z + sin(a) * rr
		var g := G.ground_at(x, z)
		for q in 6: emit(Vector3(x + (randf() - .5) * .2, g + .1 + q * .25, z + (randf() - .5) * .2), Vector3((randf() - .5) * .3, 1.2 + randf() * .8, (randf() - .5) * .3), 3, .1 + randf() * .08, BUBBLE, 1.2, .4)

func update(dt: float, P: Player, uw: bool, depth_below: float, cam: Vector3) -> void:
	for m in [intake.mat, pour.mat, siph.mat, whirl_mat, snow_mat, ray_mat]: m.set_shader_parameter("t_game", G.time)
	_update_later()
	_update_ripples(dt)
	_update_streams(dt, P)
	_update_siphon(dt)
	_update_prints(dt)
	_update_underwater(dt, uw, depth_below, cam)
	_update_parts(dt)

## a sampler of every particle shape around a point (for the test scripts)
func demo(at: Vector3) -> void:
	for i in 40: emit(at + Vector3(-3, 1, 0), Vector3(randf_range(-2, 2), randf_range(4, 8), randf_range(-2, 2)), 2.0, randf_range(.6, 1.2), WATER)
	for i in 30: emit(at + Vector3(0, 2, 0), Vector3(randf_range(-2, 2), randf_range(1, 4), randf_range(-2, 2)), 2.0, randf_range(.4, .7), GOLD, -2.0)
	for i in 20: emit(at + Vector3(3, 1, 0), Vector3(randf_range(-1, 1), randf_range(1, 2), randf_range(-1, 1)), 3.0, randf_range(1.2, 2), SMOKE, .5, 1.0, 2)
	for i in 20: emit(at + Vector3(0, 4, 0), Vector3(randf_range(-3, 3), randf_range(2, 4), randf_range(-3, 3)), 2.5, .5, CONF[i % 5], -4.0)
	for i in 20: emit(at + Vector3(-1, 3, 1), Vector3(randf_range(-.5, .5), randf_range(1, 2), randf_range(-.5, .5)), 2.5, randf_range(.3, .6), BUBBLE, 1.0)
