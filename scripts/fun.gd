class_name Fun
extends Node3D
## The fun extras: Quackers the rubber duck, lucky golden bubbles (and rainbow ones that start a
## Frenzy), and the robot's trail.

# ---------------------------------------------------------------- Quackers
var duck: Node3D
var duck_body: Node3D
var duck_head: Node3D
var dx := 0.0
var dz := 0.0
var dy := 0.0
var dface := 0.0
var dvy := 0.0
var d_swim := false
var d_hop := 0.0
var quack_t := 4.0
var fetch = null # a secret Quackers is fetching
var fetch_back := false
var pet_t := 0.0
var cheer := 0.0

# ---------------------------------------------------------------- bubbles
var bubbles: Array = [] # {node, x, z, t, rainbow}
var bubble_t := 10.0
var bubble_mesh: SphereMesh
var boost_mats := {}
var rainbow_mat: ShaderMaterial
var trail_t := 0.0

func _ready() -> void:
	G.fun = self
	_build_duck()
	bubble_mesh = SphereMesh.new()
	bubble_mesh.radius = .45
	bubble_mesh.height = .9
	bubble_mesh.radial_segments = 20
	bubble_mesh.rings = 10
	for b in G.BOOSTS:
		var m := StandardMaterial3D.new()
		var c: Color = b[2]
		m.albedo_color = Color(c.r, c.g, c.b, .9)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.2
		m.metallic = .5
		m.roughness = .15
		m.rim_enabled = true
		m.rim = 1.0
		boost_mats[b[0]] = m
	rainbow_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
void fragment() {
	float h = fract(TIME * 0.35 + UV.y * 1.5 + UV.x);
	vec3 c = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = c;
	EMISSION = c * (0.6 + rim);
	ALPHA = 0.55 + rim * 0.4;
	ROUGHNESS = 0.1;
}"""
	rainbow_mat.shader = sh

# ---------------------------------------------------------------- the duck model (built from simple shapes)
func _mi(mesh: Mesh, col: Color, pos: Vector3, rough := .45) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	m.material_override = mat
	m.position = pos
	return m

func _sphere(r: float, h := -1.0) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0 else 2 * r
	s.radial_segments = 16
	s.rings = 8
	return s

func _build_duck() -> void:
	duck = Node3D.new()
	duck.scale = Vector3.ONE * .8
	duck.visible = false
	duck.rotation_order = EULER_ORDER_XYZ
	add_child(duck)
	duck_body = Node3D.new()
	duck.add_child(duck_body)
	var yel := Color("ffd23c")
	var body := _mi(_sphere(.3), yel, Vector3(0, .26, 0), .35)
	body.scale = Vector3(1, .75, 1.25)
	duck_body.add_child(body)
	var tail := _mi(_sphere(.12), yel, Vector3(0, .38, -.34), .35)
	tail.scale = Vector3(1, .8, 1.3)
	tail.rotation.x = .6
	duck_body.add_child(tail)
	for s in [-1, 1]: # wings tucked on the sides
		var w := _mi(_sphere(.14), Color("ffc21a"), Vector3(s * .27, .3, -.02), .4)
		w.scale = Vector3(.35, .8, 1.3)
		duck_body.add_child(w)
	duck_head = Node3D.new()
	duck_head.position = Vector3(0, .55, .2)
	duck_body.add_child(duck_head)
	duck_head.add_child(_mi(_sphere(.19), yel, Vector3.ZERO, .35))
	var beak := _mi(_sphere(.1), Color("ff8a2a"), Vector3(0, -.03, .2), .4)
	beak.scale = Vector3(1.1, .45, 1.3)
	duck_head.add_child(beak)
	for s in [-1, 1]:
		duck_head.add_child(_mi(_sphere(.035), Color("15181e"), Vector3(s * .1, .06, .14), .2))
		duck_head.add_child(_mi(_sphere(.012), Color.WHITE, Vector3(s * .105, .075, .17), .2))
	for c in duck.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func place_duck(P: Player) -> void:
	dx = P.x - sin(P.face) * 1.6
	dz = P.z - cos(P.face) * 1.6
	dy = G.ground_at(dx, dz)
	dface = P.face

func _update_duck(dt: float, P: Player) -> void:
	var S: Dictionary = G.S
	duck.visible = S.duck > 0
	G.duck_helping = false
	if not duck.visible: return
	var t := G.time
	# where to go: fetch treasure, or tag along a little behind and beside you
	var tx := P.x - sin(P.face) * 1.5 + cos(P.face) * .9
	var tz := P.z - cos(P.face) * 1.5 - sin(P.face) * .9
	if fetch == null and S.duckNose > 0 and randf() < dt * 2:
		var rr: float = [0, 15, 30, 50][S.duckNose]
		var best = null
		var bd := rr * rr
		for s in G.depot.secrets:
			if s.found or s.tier == 4 or G.is_wet(int(s.k)): continue
			var d: float = pow(s.x - P.x, 2) + pow(s.z - P.z, 2)
			if d < bd:
				bd = d
				best = s
		if best != null:
			fetch = best
			fetch_back = false
			_quack(1.3)
	if fetch != null:
		if fetch.found:
			fetch = null
		elif not fetch_back:
			tx = fetch.x; tz = fetch.z
			if Vector2(dx - tx, dz - tz).length() < .8:
				fetch_back = true
				fetch.mesh.visible = false
				_quack(1.5)
		else:
			fetch.mesh.visible = true
			fetch.mesh.global_position = Vector3(dx, dy + .75, dz)
			if Vector2(dx - P.x, dz - P.z).length() < 1.6:
				fetch.mesh.visible = false
				G.depot.collect_secret(fetch, P)
				fetch = null
				cheer = 1.2
	var to := Vector2(tx - dx, tz - dz)
	var dist := to.length()
	var far := Vector2(P.x - dx, P.z - dz).length()
	if far > 40 or absf(P.y - dy) > 25: # left behind (you flew off, or fell a long way): pop back beside you
		place_duck(P)
		for q in 12: G.fx.emit(Vector3(dx, dy + .4, dz), Vector3((randf() - .5) * 3, 2 + randf() * 2, (randf() - .5) * 3), .6, .2, Fx.FOAM, -6, 2)
		_quack(1.0)
		return
	var spd := clampf(dist * 2.2, 0, maxf(G.base_speed() * 1.15, Vector2(P.vx, P.vz).length() * 1.1))
	if fetch != null: spd = maxf(spd, 6.0)
	var moving := dist > .35 and spd > .3
	if moving:
		var step := to.normalized() * minf(dist, spd * dt)
		var nx := dx + step.x
		var nz := dz + step.y
		# don't walk up cliffs; hop over small things
		if G.ground_at(nx, nz) < dy + 1.2 + G.STEEP * step.length() or d_swim:
			dx = nx; dz = nz
		dface = G.ang_lerp(dface, atan2(to.x, to.y), 1 - exp(-10 * dt))
	else:
		dface = G.ang_lerp(dface, atan2(P.x - dx, P.z - dz), 1 - exp(-4 * dt))
	var g := G.ground_at(dx, dz)
	var w := G.surface_at(dx, dz)
	d_swim = w.size() > 0 and w[0] > g + .25
	if d_swim:
		dy = G.damp(dy, w[0] - .12, 12, dt) # floats, bobbing on the waves
		dvy = 0
		if P.swim or P.scoop: G.duck_helping = Vector2(dx - P.x, dz - P.z).length() < 6
	else:
		dvy -= 30 * dt
		dy += dvy * dt
		if dy <= g:
			dy = g
			dvy = 0
			if moving and d_hop <= 0:
				d_hop = .22
				dvy = 3.2 # a little hop every few waddles
	d_hop -= dt
	duck.position = Vector3(dx, dy, dz)
	duck.rotation.y = dface
	# waddle on land, gentle rock on water, happy bounce when cheering
	cheer = maxf(0, cheer - dt)
	var wob := sin(t * 14) * .18 if moving and not d_swim else sin(t * 2.2) * .06
	duck_body.rotation = Vector3(sin(t * 1.7) * .05 if d_swim else 0.0, 0, wob)
	duck_body.position.y = absf(sin(t * 12)) * .25 if cheer > 0 else 0.0
	duck_head.rotation.x = sin(t * 3) * .08 - (.4 if cheer > 0 else 0.0)
	if d_swim and moving and randf() < dt * 8: G.fx.emit(Vector3(dx - sin(dface) * .35, dy + .05, dz - cos(dface) * .35), Vector3((randf() - .5), .5, (randf() - .5)), .5, .14, Fx.FOAM, -6, 2)
	quack_t -= dt
	if quack_t <= 0:
		quack_t = 6 + randf() * 14
		_quack(1.0)
	# stand still next to him for a while and he loves you for it
	if not moving and far < 3 and Vector2(P.vx, P.vz).length() < .3 and not P.swim:
		pet_t += dt
		if pet_t > 5:
			pet_t = 0
			G.fx.emit(Vector3(dx, dy + 1.0, dz), Vector3(0, 1.2, 0), 1.4, .3, [1, .35, .55], 0, .2)
			G.fx.emit(Vector3(P.x, P.y + 2.2, P.z), Vector3(0, 1.2, 0), 1.4, .3, [1, .35, .55], 0, .2)
			G.robot.AN.happy = 1.5
			_quack(1.6)
	else:
		pet_t = 0

func _quack(pitch: float) -> void:
	if G.S.duck <= 0: return
	G.sfx.play("quack")
	duck_head.rotation.x = -.5
	if pitch > 1.2: cheer = maxf(cheer, .6)

## called when you pour into the depot: he cheers
func on_pour() -> void:
	if G.S.duck > 0 and Vector2(dx - G.player.x, dz - G.player.z).length() < 12:
		cheer = 1.4
		_quack(1.5)

## called when you splash into the water: he jumps in after you
func on_splash() -> void:
	if G.S.duck > 0 and not d_swim and Vector2(dx - G.player.x, dz - G.player.z).length() < 10:
		dvy = 6
		cheer = .8

# ---------------------------------------------------------------- lucky bubbles
func _update_bubbles(dt: float, P: Player) -> void:
	var S: Dictionary = G.S
	if G.sea:
		bubble_t -= dt
		if bubble_t <= 0:
			bubble_t = G.BUBBLE_EVERY[S.luck] * (.75 + randf() * .5)
			_spawn_bubble(P)
	var i := bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = bubbles[i]
		b.t += dt
		var w := G.surface_at(b.x, b.z)
		if w.is_empty() or b.t > 90:
			_pop(b, false)
			bubbles.remove_at(i)
			i -= 1
			continue
		b.y = G.damp(b.y, w[0] + .55 + sin(G.time * 2 + b.x) * .15, 3, dt)
		b.node.position = Vector3(b.x, b.y, b.z)
		var s := minf(1, b.t * 2) * (1 + .06 * sin(G.time * 5 + b.z)) * (minf(1, (90 - b.t) / 3))
		b.node.scale = Vector3.ONE * s
		var col: Array = Fx.CONF[randi() % 5] if b.rainbow else _boost_col(b.kind)
		if randf() < dt * 6: G.fx.emit(b.node.position + Vector3((randf() - .5) * .8, (randf() - .5) * .8, (randf() - .5) * .8), Vector3(0, .5, 0), .7, .1, col, 0, 1, 2)
		if Vector3(P.x - b.x, P.y + .8 - b.y, P.z - b.z).length() < 1.4:
			_pop(b, true)
			bubbles.remove_at(i)
		i -= 1
	# boosts count down; when Big Gulp ends, whatever no longer fits shoots off to the depot
	for k in G.boosts.keys():
		G.boosts[k] = maxf(0, G.boosts[k] - dt)
		if G.boosts[k] <= 0:
			G.boosts.erase(k)
			if k == "tank" and S.carry > G.cap():
				var extra: float = S.carry - G.cap()
				S.carry = G.cap()
				G.overflow(extra)

static func _boost_col(k: String) -> Array:
	for b in G.BOOSTS:
		if b[0] == k:
			var c: Color = b[2]
			return [c.r, c.g, c.b]
	return [1, 1, 1]

static func boost_name(k: String) -> String:
	for b in G.BOOSTS:
		if b[0] == k: return b[1]
	return k

func _spawn_bubble(P: Player) -> void:
	var S: Dictionary = G.S
	for tries in 30:
		var a := randf() * TAU
		var r := 8 + randf() * 30
		var x := P.x + sin(a) * r
		var z := P.z + cos(a) * r
		var w := G.surface_at(x, z)
		if w.is_empty() or G.lake_of(int(w[1])) != G.sea: continue
		var rb = randf() * 100 < [0, 6, 10, 15][S.rainbow]
		var kind: String = G.BOOSTS[randi() % G.BOOSTS.size()][0]
		var m := MeshInstance3D.new()
		m.mesh = bubble_mesh
		m.material_override = rainbow_mat if rb else boost_mats[kind]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		bubbles.append({"node": m, "x": x, "z": z, "y": w[0] - 2.0, "t": 0.0, "rainbow": rb, "kind": kind})
		for q in 10: G.fx.emit(Vector3(x, w[0], z), Vector3((randf() - .5) * .6, 1 + randf(), (randf() - .5) * .6), 1, .12, Fx.BUBBLE, 1.5, .5)
		return

func _pop(b: Dictionary, got: bool) -> void:
	var p: Vector3 = b.node.position
	b.node.queue_free()
	if not got: return
	var S: Dictionary = G.S
	var secs: float = G.BOOST_SECS[S.bubbleVal]
	G.sfx.play("bubble")
	G.robot.AN.happy = 1.5
	if b.rainbow:
		for bb in G.BOOSTS: G.boosts[bb[0]] = maxf(G.boosts.get(bb[0], 0.0), secs)
		G.sfx.play("frenzy")
		G.say("FRENZY! Every boost at once for %d seconds." % secs, 5)
	else:
		G.boosts[b.kind] = maxf(G.boosts.get(b.kind, 0.0), secs)
		G.popup("%s · %d s" % [boost_name(b.kind), secs])
	var col: Array = _boost_col(b.kind)
	for q in 40:
		var a := randf() * TAU
		G.fx.emit(p, Vector3(cos(a) * (2 + randf() * 3), 1 + randf() * 4, sin(a) * (2 + randf() * 3)), .9, .2, Fx.CONF[randi() % 5] if b.rainbow else col, -8, .8)
	G.fx.ripple(Vector3(p.x, p.y - .5, p.z), 3, 1.2, .6, .3)
	if S.duck > 0: cheer = 1.0

# ---------------------------------------------------------------- trails
func _update_trail(dt: float, P: Player) -> void:
	var kind: String = G.S.trail
	if kind == "": return
	var hs := Vector2(P.vx, P.vz).length()
	var going: bool = hs > G.base_speed() * .7 or P.jetting or P.slide or P.dive or (not P.onG and not P.swim and absf(P.vy) > 3)
	if not going: return
	trail_t -= dt
	if trail_t > 0: return
	trail_t = .025
	var back := Vector3(P.x - sin(P.face) * .45, P.y + .5 + randf() * .5, P.z - cos(P.face) * .45)
	match kind:
		"sparkle":
			G.fx.emit(back + Vector3((randf() - .5) * .5, 0, (randf() - .5) * .5), Vector3(0, .3, 0), .8, .12 + randf() * .1, [1, .9, .45] if randf() < .6 else [1, 1, 1], 0, 1, 2)
		"bubbles":
			G.fx.emit(back, Vector3((randf() - .5) * .6, .8 + randf() * .6, (randf() - .5) * .6), 1.2, .14 + randf() * .12, Fx.BUBBLE, 1.2, 1)
		"rainbow":
			var c := Color.from_hsv(fmod(G.time * .6, 1.0), .7, 1)
			for q in 2: G.fx.emit(back + Vector3(0, q * .25 - .1, 0), Vector3(0, .05, 0), .7, .22, [c.r, c.g, c.b], 0, 3)

func update(dt: float, P: Player) -> void:
	if G.boosts.size() >= G.BOOSTS.size():
		if randf() < dt * 20:
			var c := Color.from_hsv(randf(), .7, 1)
			G.fx.emit(Vector3(P.x + (randf() - .5) * 1.2, P.y + 1 + randf(), P.z + (randf() - .5) * 1.2), Vector3(0, 1, 0), .6, .14, [c.r, c.g, c.b], 0, 1, 2)
	_update_duck(dt, P)
	_update_bubbles(dt, P)
	_update_trail(dt, P)
