class_name Fun
extends Node3D
## The fun extras: pets (Clawdia the crab, Slimothy the slug), lucky bubbles (and rainbow ones that start a
## Frenzy), and the robot's trail.

# ---------------------------------------------------------------- pets: Clawdia the crab, Slimothy the slug
var pets := {} # name -> {node, body, parts...}
var pet: Dictionary = {}
var pet_name := ""
var dx := 0.0
var dz := 0.0
var dy := 0.0
var dface := 0.0
var dvy := 0.0
var d_swim := false
var chirp_t := 4.0
var fetch = null # a secret the pet is fetching
var fetch_back := false
var pet_t := 0.0
var cheer := 0.0
var dance := 0.0 # seconds of dancing left
var bounces: Array = [] # times you jumped or crouched (bounce a few times and the pet dances)

# ---------------------------------------------------------------- bubbles
var bubbles: Array = [] # {node, x, z, t, rainbow}
var bubble_t := 10.0
var bubble_at := 1e9
var bubble_mesh: SphereMesh
var boost_mats := {}
var rainbow_mat: ShaderMaterial
var trail_t := 0.0

func _ready() -> void:
	G.fun = self
	_build_pets()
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

# ---------------------------------------------------------------- the pet models (built from simple shapes)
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

func _cyl(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 8; c.rings = 1
	return c

func _eye(parent: Node3D, pos: Vector3, r := .05) -> void:
	parent.add_child(_mi(_sphere(r), Color.WHITE, pos, .2))
	parent.add_child(_mi(_sphere(r * .55), Color("15181e"), pos + Vector3(0, 0, r * .6), .2))

func _build_pets() -> void:
	# Clawdia: a red crab who scuttles sideways
	var crab := {}
	var c := Node3D.new()
	c.rotation_order = EULER_ORDER_XYZ
	add_child(c)
	var cb := Node3D.new()
	c.add_child(cb)
	var red := Color("e2522f")
	var shell := _mi(_sphere(.26), red, Vector3(0, .24, 0), .35)
	shell.scale = Vector3(1.25, .55, 1)
	cb.add_child(shell)
	for s in [-1, 1]:
		var stalk := _mi(_cyl(.018, .14), red, Vector3(s * .07, .38, .14), .4)
		cb.add_child(stalk)
		_eye(cb, Vector3(s * .07, .46, .15), .045)
		for l in 3: # legs
			var leg := _mi(_cyl(.022, .26), Color("c9431f"), Vector3(s * .3, .15, -.08 + l * .1), .4)
			leg.rotation.z = s * 1.0
			cb.add_child(leg)
			crab["leg%d%d" % [s, l]] = leg
		var arm := Node3D.new()
		arm.position = Vector3(s * .22, .25, .18)
		cb.add_child(arm)
		var up := _mi(_cyl(.03, .22), red, Vector3(0, .1, .02), .35)
		up.rotation.x = .5
		arm.add_child(up)
		var claw := Node3D.new()
		claw.position = Vector3(0, .2, .1)
		arm.add_child(claw)
		var pinch := _mi(_sphere(.085), red, Vector3.ZERO, .3)
		pinch.scale = Vector3(.9, 1.2, .8)
		claw.add_child(pinch)
		var tip := _mi(_sphere(.04), Color("f2a07a"), Vector3(0, .1, .02), .3)
		tip.scale = Vector3(.8, 1.4, .8)
		claw.add_child(tip)
		crab["arm" + str(s)] = arm
	crab.node = c
	crab.body = cb
	crab.kind = "crab"
	pets.crab = crab
	# Slimothy: a slug who glides (and swims like a sea slug in the water)
	var slug := {}
	var g := Node3D.new()
	g.rotation_order = EULER_ORDER_XYZ
	add_child(g)
	var gb := Node3D.new()
	g.add_child(gb)
	var skin := Color("c9d65a")
	var foot := _mi(_sphere(.18), Color("dfe58a"), Vector3(0, .1, -.05), .2)
	foot.scale = Vector3(1, .5, 2.6)
	gb.add_child(foot)
	var back := _mi(_sphere(.16), skin, Vector3(0, .17, -.12), .15)
	back.scale = Vector3(1, .9, 2.0)
	gb.add_child(back)
	var spots := Color("8fa23a")
	for i in 5: gb.add_child(_mi(_sphere(.035), spots, Vector3((i % 2 - .5) * .14, .3, -.4 + i * .12), .3))
	var head := Node3D.new()
	head.position = Vector3(0, .2, .32)
	gb.add_child(head)
	head.add_child(_mi(_sphere(.14), skin, Vector3.ZERO, .15))
	for s in [-1, 1]:
		var st := Node3D.new()
		st.position = Vector3(s * .06, .1, .04)
		st.rotation.z = -s * .25
		head.add_child(st)
		st.add_child(_mi(_cyl(.017, .22), skin, Vector3(0, .11, 0), .2))
		_eye(st, Vector3(0, .24, .01), .04)
		slug["stalk" + str(s)] = st
		var feeler := _mi(_cyl(.012, .07), skin, Vector3(s * .07, -.06, .12), .2)
		feeler.rotation.x = 1.1
		head.add_child(feeler)
	var smile := _mi(_cyl(.008, .07), Color("4b5520"), Vector3(0, -.02, .135), .4)
	smile.rotation.z = PI / 2
	head.add_child(smile)
	slug.node = g
	slug.body = gb
	slug.head = head
	slug.kind = "slug"
	pets.slug = slug
	for p in pets.values():
		p.node.visible = false
		for m in p.node.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func place_duck(P: Player) -> void:
	dx = P.x - sin(P.face) * 1.6
	dz = P.z - cos(P.face) * 1.6
	dy = G.ground_at(dx, dz)
	dface = P.face

## you jumped or crouched: bounce a few times and your pet dances along
func on_bounce() -> void:
	var now := G.time
	bounces.append(now)
	bounces = bounces.filter(func(x): return now - x < 2.5)
	if bounces.size() >= 3 and pet_name != "":
		if dance <= 0: G.say("Clawdia is doing the crab rave!" if pet_name == "crab" else "Slimothy is busting a move!", 3)
		dance = 4.5

func _update_duck(dt: float, P: Player) -> void:
	var S: Dictionary = G.S
	var want: String = S.get("pet", "")
	if want != pet_name:
		for p in pets.values(): p.node.visible = false
		pet_name = want
		pet = pets.get(want, {})
		if pet: place_duck(P)
	G.duck_helping = false
	if pet.is_empty(): return
	pet.node.visible = true
	var t := G.time
	var crab := pet_name == "crab"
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
			_chirp()
	if fetch != null:
		if fetch.found:
			fetch = null
		elif not fetch_back:
			tx = fetch.x; tz = fetch.z
			if Vector2(dx - tx, dz - tz).length() < .8:
				fetch_back = true
				fetch.mesh.visible = false
				_chirp()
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
		_chirp()
		return
	var spd := clampf(dist * 2.2, 0, maxf(G.base_speed() * 1.15, Vector2(P.vx, P.vz).length() * 1.1))
	if fetch != null: spd = maxf(spd, 6.0)
	var moving := dist > .35 and spd > .3 and dance <= 0
	var walk_dir := atan2(to.x, to.y)
	if moving:
		var step := to.normalized() * minf(dist, spd * dt)
		var nx := dx + step.x
		var nz := dz + step.y
		if G.ground_at(nx, nz) < dy + 1.2 + G.STEEP * step.length() or d_swim:
			dx = nx; dz = nz
		# crabs walk sideways
		dface = G.ang_lerp(dface, walk_dir + (PI / 2 if crab else 0.0), 1 - exp(-10 * dt))
	else:
		dface = G.ang_lerp(dface, atan2(P.x - dx, P.z - dz), 1 - exp(-4 * dt))
	var g := G.ground_at(dx, dz)
	var w := G.surface_at(dx, dz)
	d_swim = w.size() > 0 and w[0] > g + .25
	if d_swim and not crab:
		# Slimothy swims like a sea slug: drifting along beside you at your depth
		var ty := clampf(P.y + .6, g + .2, w[0] - .3)
		dy = G.damp(dy, ty, 3, dt)
		dvy = 0
	else:
		# Clawdia walks along the bottom, wet or dry
		dvy -= 30 * dt
		dy += dvy * dt
		if dy <= g:
			dy = g
			dvy = 0
	if d_swim and (P.swim or P.scoop): G.duck_helping = Vector2(dx - P.x, dz - P.z).length() < 6
	pet.node.position = Vector3(dx, dy, dz)
	pet.node.rotation.y = dface
	cheer = maxf(0, cheer - dt)
	dance = maxf(0, dance - dt)
	var body: Node3D = pet.body
	if crab:
		for s in [-1, 1]:
			for l in 3:
				pet["leg%d%d" % [s, l]].rotation.x = sin(t * 22 + l * 2 + s) * .5 if moving else 0.0
		if dance > 0: # the crab rave: claws up, pumping in turn, bouncing side to side
			pet.arm1.rotation = Vector3(-.4 + sin(t * 9) * .5, 0, -.6)
			pet["arm-1"].rotation = Vector3(-.4 - sin(t * 9) * .5, 0, .6)
			body.position = Vector3(sin(t * 4.5) * .12, absf(sin(t * 9)) * .1, 0)
			body.rotation = Vector3(0, sin(t * 4.5) * .3, 0)
			if randf() < dt * 6: G.fx.emit(Vector3(dx, dy + .9, dz), Vector3((randf() - .5), 1.4, (randf() - .5)), 1.2, .18, Fx.CONF[randi() % 5], 0, .3)
		else:
			var snip := sin(t * 3) * .1 if not moving else sin(t * 12) * .2
			pet.arm1.rotation = Vector3(snip - (.6 if cheer > 0 else 0.0), 0, 0)
			pet["arm-1"].rotation = Vector3(-snip - (.6 if cheer > 0 else 0.0), 0, 0)
			body.position = Vector3(0, absf(sin(t * 12)) * .15 if cheer > 0 else 0.0, 0)
			body.rotation = Vector3(0, 0, sin(t * 22) * .05 if moving else 0.0)
	else:
		if dance > 0: # Slimothy's groove: a wiggle, a head bob, a spin, and very happy eye stalks
			body.rotation = Vector3(0, t * 3.5, sin(t * 6) * .25)
			body.scale = Vector3(1 + sin(t * 12) * .08, 1 + sin(t * 12 + 1) * .15, 1 - sin(t * 12) * .06)
			pet.head.rotation = Vector3(sin(t * 12) * .3, 0, 0)
			pet.stalk1.rotation.z = -.25 + sin(t * 10) * .5
			pet["stalk-1"].rotation.z = .25 - sin(t * 10) * .5
			if randf() < dt * 6: G.fx.emit(Vector3(dx, dy + .7, dz), Vector3((randf() - .5), 1.2, (randf() - .5)), 1.2, .18, Fx.CONF[randi() % 5], 0, .3)
		else:
			# a glide: the body stretches and squeezes as it goes
			var wave := sin(t * 6) * (.08 if moving else .02)
			body.rotation = Vector3(sin(t * 1.5) * .06 if d_swim else 0.0, 0, sin(t * 1.3) * .03)
			body.scale = Vector3(1 - wave * .5, 1, 1 + wave)
			pet.head.rotation = Vector3(-.3 if cheer > 0 else sin(t * 2) * .08, 0, 0)
			pet.stalk1.rotation.z = -.25 + sin(t * 2.3) * .1
			pet["stalk-1"].rotation.z = .25 - sin(t * 2.7) * .1
			body.position.y = absf(sin(t * 10)) * .12 if cheer > 0 else 0.0
			if moving and not d_swim and randf() < dt * 4: G.fx.emit(Vector3(dx - sin(dface) * .4, dy + .03, dz - cos(dface) * .4), Vector3.ZERO, 2.5, .14, [.85, .95, .7], 0, 0, 1) # a slime trail
	chirp_t -= dt
	if chirp_t <= 0:
		chirp_t = 7 + randf() * 14
		_chirp()
	# stand still next to your pet for a while and it loves you for it
	if not moving and far < 3 and Vector2(P.vx, P.vz).length() < .3 and not P.swim:
		pet_t += dt
		if pet_t > 5:
			pet_t = 0
			G.fx.emit(Vector3(dx, dy + 1.0, dz), Vector3(0, 1.2, 0), 1.4, .3, [1, .35, .55], 0, .2)
			G.fx.emit(Vector3(P.x, P.y + 2.2, P.z), Vector3(0, 1.2, 0), 1.4, .3, [1, .35, .55], 0, .2)
			G.robot.AN.happy = 1.5
			cheer = 1.0
			_chirp()
	else:
		pet_t = 0

func _chirp() -> void:
	if pet_name == "": return
	G.sfx.play("pinch" if pet_name == "crab" else "squish")

## called when you pour into the depot: your pet cheers
func on_pour() -> void:
	if pet_name != "" and Vector2(dx - G.player.x, dz - G.player.z).length() < 12:
		cheer = 1.4
		_chirp()

## called when you splash into the water: your pet hops in after you
func on_splash() -> void:
	if pet_name != "" and not d_swim and Vector2(dx - G.player.x, dz - G.player.z).length() < 10:
		dvy = 6
		cheer = .8

# ---------------------------------------------------------------- lucky bubbles
func _update_bubbles(dt: float, P: Player) -> void:
	var S: Dictionary = G.S
	# the very first bubble is a sure thing: a minute in, just offshore near you, and it waits
	if G.sea and not S.get("firstBubble", false) and not S.get("bubblePopped", false) and S.played > 50 and randf() < dt * 3:
		if _spawn_bubble(P, 14.0, "pump", true): S.firstBubble = true
	if G.sea:
		# one bubble at a random moment in each window, and never more than three waiting at once
		bubble_t -= dt
		bubble_at -= dt
		if bubble_at <= 0:
			bubble_at = 1e9
			if bubbles.size() < 3 and Director.bubble_ok(P): _spawn_bubble(P)
		if bubble_t <= 0:
			var win: float = G.BUBBLE_EVERY[S.luck]
			bubble_t = win
			bubble_at = randf() * win
	var i := bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = bubbles[i]
		b.t += dt
		var w := G.surface_at(b.x, b.z)
		if w.is_empty() or b.t > b.get("life", 90.0):
			_pop(b, false)
			bubbles.remove_at(i)
			i -= 1
			continue
		b.y = G.damp(b.y, w[0] + .55 + sin(G.time * 2 + b.x) * .15, 3, dt)
		b.node.position = Vector3(b.x, b.y, b.z)
		var s := minf(1, b.t * 2) * (1 + .06 * sin(G.time * 5 + b.z)) * (minf(1, (b.get("life", 90.0) - b.t) / 3))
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
			G.boost_x.erase(k)
			if k == "tank" and S.carry > G.cap():
				var extra: float = S.carry - G.cap()
				S.carry = G.cap()
				G.overflow(extra)

## a boost you already have adds its time; with Compound Interest, cash/pump/tank also double again
const BOOST_MAX_SECS := 90.0
static func add_boost(k: String, secs: float) -> void:
	var had: bool = G.boost(k)
	G.boosts[k] = minf(BOOST_MAX_SECS, G.boosts.get(k, 0.0) + secs)
	var cap := minf(8.0, pow(2, 1 + G.S.get("compound", 0)))
	if not had: G.boost_x[k] = 2.0
	elif k in ["cash", "pump", "tank"] and G.S.get("compound", 0) > 0:
		G.boost_x[k] = minf(G.boost_x.get(k, 2.0) * 2, cap)
		G.popup("%s is now ×%d!" % [boost_name(k), int(G.boost_x[k])])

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

func _spawn_bubble(P: Player, rmax := 38.0, force_kind := "", first := false) -> bool:
	var S: Dictionary = G.S
	var cx: float = P.x
	var cz: float = P.z
	if first: # just offshore from the depot, where everyone starts
		var sc: int = G.depot.nearest_sea_cell()
		if sc >= 0:
			cx = G.vX(sc)
			cz = G.vZ(sc)
	for tries in 40:
		var a := randf() * TAU
		var r := 6 + randf() * (rmax - 6)
		var x := cx + sin(a) * r
		var z := cz + cos(a) * r
		var w := G.surface_at(x, z)
		if w.is_empty() or G.lake_of(int(w[1])) != G.sea: continue
		var rb = randf() * 100 < [0, 6, 10, 15][S.rainbow]
		if first:
			rb = false
			if absf(w[0] - G.ground_at(x, z)) > 3.0: continue # shallow enough to wade to
		var kind: String = force_kind if force_kind != "" else G.BOOSTS[randi() % G.BOOSTS.size()][0]
		var m := MeshInstance3D.new()
		m.mesh = bubble_mesh
		m.material_override = rainbow_mat if rb else boost_mats[kind]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		bubbles.append({"node": m, "x": x, "z": z, "y": w[0] - 2.0, "t": 0.0, "rainbow": rb, "kind": kind, "first": first, "life": 400.0 if first else 90.0})
		for q in 10: G.fx.emit(Vector3(x, w[0], z), Vector3((randf() - .5) * .6, 1 + randf(), (randf() - .5) * .6), 1, .12, Fx.BUBBLE, 1.5, .5)
		return true
	return false

func _pop(b: Dictionary, got: bool) -> void:
	var p: Vector3 = b.node.position
	b.node.queue_free()
	if b.get("first", false) and not got: G.S.firstBubble = false # it drifted off unpopped: send another
	if not got: return
	var S: Dictionary = G.S
	S.bubblePopped = true
	var secs: float = G.BOOST_SECS[S.bubbleVal]
	G.sfx.play("bubble")
	G.robot.AN.happy = 1.5
	if b.rainbow:
		for bb in G.BOOSTS: add_boost(bb[0], secs)
		G.sfx.play("frenzy")
		G.say("FRENZY! Every boost at once for %d seconds." % secs, 5)
	else:
		add_boost(b.kind, secs)
		G.popup("%s · +%d s" % [boost_name(b.kind), secs])
	var col: Array = _boost_col(b.kind)
	for q in 40:
		var a := randf() * TAU
		G.fx.emit(p, Vector3(cos(a) * (2 + randf() * 3), 1 + randf() * 4, sin(a) * (2 + randf() * 3)), .9, .2, Fx.CONF[randi() % 5] if b.rainbow else col, -8, .8)
	G.fx.ripple(Vector3(p.x, p.y - .5, p.z), 3, 1.2, .6, .3)
	if pet_name != "": cheer = 1.0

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
