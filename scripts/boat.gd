class_name Boat
extends Node3D
## The Speed Boat. A little rigid body that floats on the same waves you see: five buoyancy points
## under the hull push it up wherever they're under the surface, so it pitches over swells, rolls
## into turns, gets air off crests and slaps down with a splash. The motor only bites while the
## propeller is in the water.
##
## Built for company: anyone standing on the deck is carried along with it (riders keep a position
## in the boat's own frame), and the wheel is just one seat. One robot drives, the others can walk
## around on deck, jump off, or climb back on. Today the only rider is you.

const GRAV := 22.0
const MAX_V := 30.0
const BOOST_V := 40.0
const DECK_Y := .28
# buoyancy points in the boat's frame (x across, z toward the bow), on the hull bottom
const PROBES := [Vector3(-.7, -.4, 2.1), Vector3(.7, -.4, 2.1), Vector3(-1.05, -.5, .1), Vector3(1.05, -.5, .1), Vector3(-1.0, -.45, -2.3), Vector3(1.0, -.45, -2.3)]
const DECK_X := 1.0
const DECK_Z0 := -2.55
const DECK_Z1 := 2.2

var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var w_yaw := 0.0
var w_pitch := 0.0
var w_roll := 0.0
var throttle := 0.0
var steer := 0.0
var prev_xf := Transform3D.IDENTITY
var airborne := 0.0
var in_water := 0.0
var beached := false
var driver = null         # who's at the wheel
var riders: Array = []    # everyone standing on the deck (carried along)
var hull: Node3D
var wheel: Node3D
var prop: Node3D
var placed := false
var sc := 1.0              # hull size (Bigger Hull upgrade)
var drums: Node3D          # the water tanks on deck
var _full_said := false
var _unload_t := 0.0
var _unloaded := 0.0
var _wake_t := 0.0
var _save_t := 0.0

func _ready() -> void:
	G.boat = self
	_build()
	visible = false

## after an upgrade (or on load): resize the hull, put the right number of drums on deck
func refit() -> void:
	sc = G.BOAT_SCALE[clampi(int(G.S.get("boatHull", 0)), 0, 3)]
	hull.scale = Vector3.ONE * sc
	if drums: drums.queue_free()
	drums = Node3D.new()
	hull.add_child(drums)
	var n := int(G.S.get("boatTank", 0))
	var m := _m(Color("2f7fd8"), .45)
	var band := _m(Color("f5f4ef"), .5)
	for i in n:
		var d := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = .26; cm.bottom_radius = .26; cm.height = .62
		d.mesh = cm
		d.material_override = m
		d.position = Vector3((i % 3 - 1) * .58, DECK_Y + .31 + (i / 3) * .62, -2.05)
		drums.add_child(d)
		var b := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = .27; bm.bottom_radius = .27; bm.height = .06
		b.mesh = bm
		b.material_override = band
		b.position = d.position + Vector3(0, .18, 0)
		drums.add_child(b)
func max_v() -> float: return MAX_V * (1 + .22 * int(G.S.get("boatEng", 0)))
func boost_v() -> float: return BOOST_V * (1 + .22 * int(G.S.get("boatEng", 0)))
func toggle_intake() -> void:
	if int(G.S.get("boatTank", 0)) <= 0:
		G.say("No tanks on the boat yet: Water Tanks are in the Workshop, under Depot.", 4)
		return
	G.S.boatIntake = not G.S.get("boatIntake", false)
	_full_said = false
	G.sfx.play("click")
	G.popup("Boat intake " + ("on: filling the tanks" if G.S.boatIntake else "off"))

# ---------------------------------------------------------------- the model
func _m(c: Color, rough := .7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _build() -> void:
	hull = Node3D.new()
	add_child(hull)
	# a V hull from cross-sections: [z, half width, chine y, keel y, gunwale y]
	var st := [[-2.8, 1.12, -.12, -.42, .72], [-1.5, 1.22, -.16, -.55, .74], [0.0, 1.24, -.14, -.6, .78], [1.3, 1.1, -.06, -.52, .86], [2.3, .72, .12, -.3, .96], [3.05, .06, .5, .3, 1.05]]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for r in st:
		rings.append([Vector3(-r[1], r[4], r[0]), Vector3(-r[1] * .96, r[2], r[0]), Vector3(0, r[3], r[0]), Vector3(r[1] * .96, r[2], r[0]), Vector3(r[1], r[4], r[0])])
	var white := Color("f5f4ef")
	var stripe := Color("ff6a3d")
	var bottom := Color("2a6fb8")
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		for k in 4:
			var col := white if k == 0 or k == 3 else bottom
			_quad(s, a[k], a[k + 1], b[k + 1], b[k], col)
	# the transom (the flat back)
	var t0: Array = rings[0]
	_quad(s, t0[0], t0[4], t0[3], t0[1], white)
	_tri(s, t0[1], t0[3], t0[2], bottom)
	s.generate_normals()
	var hm := MeshInstance3D.new()
	hm.mesh = s.commit()
	var mm := _m(Color.WHITE, .55)
	mm.vertex_color_use_as_albedo = true
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	hm.material_override = mm
	hull.add_child(hm)
	# deck, stripe, seats, console, windshield, motor, rails
	var deck := _m(Color("d9b98a"), .9)
	_box(Vector3(2.2, .1, 4.9), Vector3(0, DECK_Y - .05, -.2), deck)
	for sd in [-1.0, 1.0]:
		_box(Vector3(.06, .18, 5.0), Vector3(sd * 1.2, .5, -.25), _m(stripe), Vector3(0, sd * .03, 0))
	_box(Vector3(.9, .45, .7), Vector3(0, DECK_Y + .22, -.55), _m(Color("3a3f4a"), .8)) # driver's seat
	_box(Vector3(.9, .5, .12), Vector3(0, DECK_Y + .65, -.88), _m(Color("3a3f4a"), .8))
	_box(Vector3(1.2, .8, .6), Vector3(0, DECK_Y + .4, .55), _m(white)) # console
	var ws := _m(Color(.6, .85, 1, .45), .1)
	ws.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(Vector3(1.4, .55, .06), Vector3(0, DECK_Y + 1.05, .82), ws, Vector3(-.45, 0, 0))
	wheel = Node3D.new()
	wheel.position = Vector3(0, DECK_Y + .95, .3)
	wheel.rotation.x = -1.0
	hull.add_child(wheel)
	var tor := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = .17; tm.outer_radius = .23
	tor.mesh = tm
	tor.material_override = _m(Color("262a33"))
	wheel.add_child(tor)
	var spoke := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(.4, .03, .03)
	spoke.mesh = sm
	spoke.material_override = tor.material_override
	wheel.add_child(spoke)
	var motor := _m(Color("ff6a3d"), .6)
	_box(Vector3(.5, .7, .55), Vector3(0, .65, -3.05), motor)
	_box(Vector3(.16, 1.0, .16), Vector3(0, -.05, -3.12), _m(Color("3a3f4a")))
	prop = Node3D.new()
	prop.position = Vector3(0, -.5, -3.2)
	hull.add_child(prop)
	for k in 3:
		var bl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(.06, .34, .04)
		bl.mesh = bm
		bl.material_override = _m(Color("c8ccd4"), .3, .8)
		bl.rotation.z = k * TAU / 3
		bl.position = Vector3(0, .17, 0).rotated(Vector3(0, 0, 1), k * TAU / 3)
		prop.add_child(bl)
	var rail := _m(Color("c8ccd4"), .3, .7)
	for sd in [-1.0, 1.0]:
		var r := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = .035; cm.bottom_radius = .035; cm.height = 3.2
		r.mesh = cm
		r.material_override = rail
		r.position = Vector3(sd * 1.08, 1.12, .2)
		r.rotation.x = PI / 2
		hull.add_child(r)
		for zz in [-1.2, .2, 1.6]:
			var post := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = .03; pm.bottom_radius = .03; pm.height = .4
			post.mesh = pm
			post.material_override = rail
			post.position = Vector3(sd * 1.08, .93, zz)
			hull.add_child(post)
	var name_l := Label3D.new()
	name_l.text = "SPLASH 1"
	name_l.font_size = 36
	name_l.pixel_size = .008
	name_l.position = Vector3(1.26, .3, .9)
	name_l.rotation.y = PI / 2
	name_l.modulate = Color("1d3557")
	hull.add_child(name_l)

func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(s, a, b, c, col)
	_tri(s, a, c, d, col)
func _tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for p in [a, b, c]:
		s.set_color(col)
		s.add_vertex(p)

func _box(size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	hull.add_child(mi)
	return mi

# ---------------------------------------------------------------- where it is
func xf() -> Transform3D: return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), position)

## put the boat in the water near (x, z): the closest open-ocean spot a little offshore
func launch_near(x: float, z: float, quiet := false) -> bool:
	if G.sea == null: return false
	var best := Vector3.INF
	var bd := INF
	for r in [14.0, 24.0, 36.0, 60.0, 100.0, 160.0, 260.0, 400.0]:
		for a in 16:
			var px = x + cos(a / 16.0 * TAU) * r
			var pz = z + sin(a / 16.0 * TAU) * r
			var w := G.water_at(px, pz)
			if w.is_empty() or G.lake_of(int(w[1])) != G.sea: continue
			if w[0] - G.ground_at(px, pz) < 2.0: continue
			var d := Vector2(px - x, pz - z).length()
			if d < bd:
				bd = d
				best = Vector3(px, w[0], pz)
		if best != Vector3.INF: break
	if best == Vector3.INF: return false
	position = best
	yaw = atan2(x - best.x, z - best.z) + PI # nose out to sea
	pitch = 0; roll = 0; vel = Vector3.ZERO; w_yaw = 0; w_pitch = 0; w_roll = 0
	prev_xf = xf()
	placed = true
	visible = true
	if not quiet:
		G.fx.big_splash(best, 8)
		G.add_splash(best.x, best.z, 1.2)
		G.sfx.splash(.8)
	return true

func reset() -> void:
	placed = false
	visible = false
	driver = null
	riders.clear()
	vel = Vector3.ZERO

func restore() -> void:
	refit()
	if not G.S.get("boat", 0): return
	var bp: Array = G.S.get("boatPos", [])
	if bp.size() == 3:
		var w := G.water_at(float(bp[0]), float(bp[1]))
		if not w.is_empty():
			position = Vector3(float(bp[0]), w[0], float(bp[1]))
			yaw = float(bp[2])
			prev_xf = xf()
			placed = true
			visible = true
			return
	var dp: Vector2 = G.depot.dump_point()
	launch_near(dp.x, dp.y, true)

# ---------------------------------------------------------------- physics
func _process(dt: float) -> void:
	if not placed or G.state != "play" or G.main.ui.paused: return
	dt = minf(dt, .05)
	prev_xf = xf()
	var B := Basis.from_euler(Vector3(pitch, yaw, roll))
	var fwd := B * Vector3(0, 0, 1)
	var right := B * Vector3(1, 0, 0)
	# buoyancy (and the ground, if it's run aground)
	var fy := -GRAV
	var tp := 0.0 # pitch torque
	var tr := 0.0 # roll torque
	var wet := 0
	var grounded := 0
	var prop_wet := false
	for p0 in PROBES:
		var p: Vector3 = p0 * sc
		var wp: Vector3 = position + B * p
		var pv := vel + Vector3(w_pitch, w_yaw, w_roll).cross(B * p) * .0 # (angular part kept small)
		var surf := G.surface_at(wp.x, wp.z)
		var f := 0.0
		if surf.size():
			var depth: float = surf[0] - wp.y
			if depth > 0:
				f += 11.0 * minf(depth, 1.3) - 2.7 * pv.y
				wet += 1
				if p.z < -2: prop_wet = true
		var gnd := G.ground_at(wp.x, wp.z)
		if wp.y < gnd + .05:
			f += (gnd + .05 - wp.y) * 80 - 6 * vel.y
			grounded += 1
		fy += f / 1.0
		tp += -f * p.z * .22
		tr += f * p.x * .55
	in_water = float(wet) / PROBES.size()
	beached = grounded >= 3 and wet <= 1
	# driving
	var drv: bool = driver != null
	var want_t := 0.0
	var want_s := 0.0
	if drv and not G.menu_open:
		want_t = (1.0 if G.key(KEY_W) or G.key(KEY_UP) else 0.0) - (.5 if G.key(KEY_S) or G.key(KEY_DOWN) else 0.0)
		want_s = (1.0 if G.key(KEY_A) or G.key(KEY_LEFT) else 0.0) - (1.0 if G.key(KEY_D) or G.key(KEY_RIGHT) else 0.0)
	throttle = G.damp(throttle, want_t, 4, dt)
	steer = G.damp(steer, want_s, 6, dt)
	var vf := vel.dot(Vector3(fwd.x, 0, fwd.z).normalized())
	var vside := vel.dot(Vector3(right.x, 0, right.z).normalized())
	var maxv := boost_v() if (drv and G.key(KEY_SHIFT)) else max_v()
	var thrust := 0.0
	if prop_wet and not beached: thrust = throttle * (38.0 * (1 + .15 * int(G.S.get("boatEng", 0))) if throttle > 0 else 14.0) * clampf(1 - pow(maxf(vf, 0) / maxv, 2), -.5, 1)
	var hf := Vector3(fwd.x, 0, fwd.z).normalized()
	var hr := Vector3(right.x, 0, right.z).normalized()
	var acc := hf * thrust
	# water drag: slips easily forward, hardly at all sideways (that's what makes it carve)
	var dragk := in_water
	acc -= hf * vf * absf(vf) * .006 * dragk + hf * vf * .08 * dragk
	acc -= hr * vside * (2.6 * dragk + .05)
	if beached: acc -= Vector3(vel.x, 0, vel.z) * 4
	vel.x += acc.x * dt
	vel.z += acc.z * dt
	vel.y += fy * dt
	vel.y *= exp(-.4 * dt)
	position += vel * dt
	if driver == null and riders.is_empty(): # (with someone aboard, main.gd carries it across the edge with them)
		position.x = G.wrap_c(position.x)
		position.z = G.wrap_c(position.z)
	# turning: the rudder needs water flowing past it; the hull leans into the turn
	var rud := steer * clampf(vf / 7, -1, 1) * (1.0 if prop_wet else .2)
	w_yaw += (rud * 2.6 - w_yaw * 2.2 * (in_water + .2)) * dt
	yaw += w_yaw * dt
	# pitch and roll: torques from the buoyancy points, planing lift at speed, and the lean in turns
	var plane := clampf(vf / MAX_V, 0, 1) * .9 * in_water
	w_pitch += (tp - plane - pitch * 4.0 * (1 - in_water * .5) * 0.0 - w_pitch * 2.5 * (in_water + .15)) * dt
	w_roll += (tr - rud * vf * .09 * in_water - w_roll * 3.0 * (in_water + .15)) * dt
	if wet == 0: # in the air: it keeps tumbling a little, and noses down
		w_pitch += .6 * dt
	pitch = clampf(pitch + w_pitch * dt, -.9, .9)
	roll = clampf(roll + w_roll * dt, -1.0, 1.0)
	# airtime and landings
	if wet == 0 and grounded == 0: airborne += dt
	else:
		if airborne > .35 and vel.y < -3:
			var imp := minf(-vel.y / 10, 1.8)
			G.fx.big_splash(position, 6 + imp * 6)
			G.add_splash(position.x, position.z, clampf(imp, .5, 1.6))
			G.sfx.splash(clampf(imp, .3, 1))
			if driver: G.cam_shake = maxf(G.cam_shake, .12 * imp)
			if airborne > 1.0 and driver: G.popup("Big air! %.1f s" % airborne)
		airborne = 0.0
	_effects(dt, vf, hf, hr)
	_tanks(dt, hr)
	_carry_riders()
	if driver: _place_driver(driver)
	_save_t -= dt
	if _save_t <= 0:
		_save_t = 3
		G.S.boatPos = [position.x, position.z, yaw]

## the water tanks: the intake fills them from the sea while someone's driving; near the depot they
## pump themselves out into it (the water was already counted as gone when it was scooped up)
func _tanks(dt: float, hr: Vector3) -> void:
	var S: Dictionary = G.S
	var cap := G.boat_cap()
	var dp: Vector2 = G.depot.dump_point()
	var d := Vector2(G.wrap_d(position.x - dp.x), G.wrap_d(position.z - dp.y)).length()
	# (the intake rests while you're unloading at the depot)
	if S.get("boatIntake", false) and driver != null and in_water > .4 and cap > 0 and d >= 60:
		if float(S.boatWater) < cap - 1e-9:
			var w := G.water_at(position.x, position.z)
			if w.size():
				var lk = G.lake_of(int(w[1]))
				var got := G.take_liters(lk, minf(G.fill_rate() * 3.0 * sc * dt, cap - float(S.boatWater)))
				S.boatWater = float(S.boatWater) + got
				if randf() < dt * 20: G.fx.emit(position + hr * 1.3 * sc + Vector3(0, .1, 0), hr * 2 + Vector3(0, 2.5, 0), .5, .14, Fx.WATER, -10, 1)
		elif not _full_said:
			_full_said = true
			G.sfx.play("level")
			G.say("The boat's tanks are full (%s). Sail within 60 m of the depot to unload." % G.vol(cap), 6)
	if float(S.boatWater) > 0:
		if d < 60:
			var a := minf(float(S.boatWater), maxf(cap / 5.0, G.cap()) * dt)
			S.boatWater = float(S.boatWater) - a
			G.credit(a)
			_unloaded += a
			_full_said = false
			_unload_t = .6
			if randf() < dt * 25:
				var to := Vector3(dp.x, G.depot.depot_y + 3, dp.y)
				var from := position + Vector3(0, 1.2 * sc, 0)
				G.fx.emit(from, (to - from) / 1.2 + Vector3(0, 7, 0), 1.2, .2, Fx.WATER, -11, 1)
	if _unload_t > 0:
		_unload_t -= dt
		if _unload_t <= 0 and _unloaded > 0:
			G.sfx.play("pour")
			G.popup("Unloaded the boat's tanks: %s into the depot" % G.vol(_unloaded))
			G.depot.money_pop(_unloaded * G.coin_mult())
			_unloaded = 0.0

func _effects(dt: float, vf: float, hf: Vector3, hr: Vector3) -> void:
	var t := xf()
	hull.position = Vector3.ZERO
	basis = t.basis
	wheel.rotation.z = -steer * 1.4
	prop.rotation.z += dt * (8 + absf(throttle) * 60)
	var sp := absf(vf)
	if in_water > 0:
		_wake_t -= dt
		if _wake_t <= 0 and sp > 2:
			_wake_t = .12
			var stern := position - hf * 3.2
			var surf := G.surface_at(stern.x, stern.z)
			if surf.size(): G.fx.ripple(Vector3(stern.x, surf[0], stern.z), 3 + sp * .12, 1.6, .5, .6)
		if sp > 8 and randf() < dt * sp * 1.2: # spray off the bow, both sides
			var bow := position + hf * 2.2
			for sd in [-1.0, 1.0]:
				G.fx.emit(bow + hr * sd * .9, hr * sd * (2 + sp * .12) + Vector3(0, 2 + sp * .08, 0) - hf * 2, .6, .2, Fx.FOAM, -12, 1)
		if absf(throttle) > .1 and randf() < dt * 30:
			var st := position - hf * 3.1
			G.fx.emit(st + Vector3(0, -.2, 0), -hf * 3 + Vector3((randf() - .5) * 2, 1.5, (randf() - .5) * 2), .5, .16, Fx.FOAM, -10, 1)
	var on := driver != null
	G.sfx.set_loop("engine", (.25 + absf(throttle) * .45) if on else 0.0)
	G.sfx.set_loop_pitch("engine", .7 + sp / 26 + absf(throttle) * .25 + (.3 if airborne > .1 else 0.0))

# ---------------------------------------------------------------- riders (anyone on board)
## the deck's height at (x, z) if that's over the deck, else -INF
func deck_at(x: float, z: float) -> float:
	if not placed: return -INF
	var lp := xf().affine_inverse() * Vector3(x, position.y, z)
	if absf(lp.x) > DECK_X * sc + .15 or lp.z < DECK_Z0 * sc - .15 or lp.z > DECK_Z1 * sc + .15: return -INF
	return (xf() * Vector3(lp.x, DECK_Y * sc, lp.z)).y

## keep someone standing on the deck: carried by the boat's motion, and kept inside the rails
func carry(r, on_deck: bool) -> void:
	if on_deck:
		if not riders.has(r): riders.append(r)
	else: riders.erase(r)

func _carry_riders() -> void:
	var now := xf()
	var d := now * prev_xf.affine_inverse()
	var dyaw := atan2(sin(yaw - prev_xf.basis.get_euler().y), cos(yaw - prev_xf.basis.get_euler().y))
	for r in riders:
		if r == driver: continue
		var p := d * Vector3(r.x, r.y, r.z)
		var lp := now.affine_inverse() * p
		lp.x = clampf(lp.x, -DECK_X * sc, DECK_X * sc)
		lp.z = clampf(lp.z, DECK_Z0 * sc, DECK_Z1 * sc)
		if lp.y < DECK_Y * sc + .7: # inside the rails (jumping clear of them lets you off)
			p = now * lp
		r.x = p.x; r.z = p.z
		r.y = maxf(r.y, p.y)
		r.face += dyaw

func seat_pos() -> Vector3: return xf() * (Vector3(0, DECK_Y + .42, -.55) * sc)

func near_boat(x: float, z: float, y: float) -> bool:
	if not placed: return false
	var lp := xf().affine_inverse() * Vector3(x, y, z)
	return absf(lp.x) < 2.4 * sc and lp.z > -3.6 * sc and lp.z < 3.4 * sc and lp.y > -2.5 and lp.y < 3 * sc

func take_wheel(r) -> void:
	driver = r
	G.S.boatDriven = true
	carry(r, true)
	r.ride = self
	G.sfx.play("grab")
	G.say("You're driving! W/S throttle · A/D steer · Shift full throttle · E to leave the wheel · Space to jump off" + (" · F: water intake" if int(G.S.get("boatTank", 0)) > 0 else ""), 7)

func leave_wheel(r, jump: bool) -> void:
	if driver == r: driver = null
	r.ride = null
	var p := xf() * (Vector3(.6, DECK_Y + .05, -1.4) * sc)
	r.x = p.x; r.z = p.z; r.y = p.y + .05
	if jump:
		r.vx = vel.x; r.vz = vel.z; r.vy = vel.y + 10
		carry(r, false)
		G.sfx.play("jump")
	else:
		r.vx = 0; r.vz = 0; r.vy = 0
	G.sfx.set_loop("engine", 0)
	G.cam_extra = 0.0

func _place_driver(r) -> void:
	var p := seat_pos()
	r.x = p.x; r.y = p.y; r.z = p.z
	r.face = yaw
	r.vx = vel.x; r.vz = vel.z; r.vy = vel.y
	G.cam_extra = 3.5 * sc + clampf(vel.length() / max_v(), 0, 1) * 2.5
	G.ride_fov = clampf((vel.length() - 10) / 30, 0, 1) * 9

## called from the player's update while driving
func drive(P, dt: float) -> void:
	_place_driver(P)
	if P.e_tap:
		P.e_tap = false
		leave_wheel(P, false)
		return
	if P.jump_buf > 0:
		P.jump_buf = 0
		leave_wheel(P, true)
		return

## the driver's pose: sitting at the wheel, hands on it
func pose(dt: float, P) -> void:
	if driver != P: return
	var R = G.robot
	R.position = seat_pos() - (xf().basis * Vector3(0, .35, 0))
	R.rotation = Vector3(pitch * .9, yaw, roll * .9)
	R.part("rig").rotation = Vector3(-.15 - throttle * .1, 0, -steer * .15)
	R.part("legs.0").rotation = Vector3(-1.4, 0, .05)
	R.part("legs.1").rotation = Vector3(-1.4, 0, -.05)
	R.part("arms.0").rotation = Vector3(-1.25, 0, -.25 - steer * .2)
	R.part("arms.1").rotation = Vector3(-1.25, 0, .25 - steer * .2)
	if airborne > .3 or vel.length() > 32: R.AN.happy = .5

func hint(P) -> String:
	if not placed or driver == P: return ""
	if near_boat(P.x, P.z, P.y):
		if beached: return "The boat's run aground · B to call it back to the water"
		return "E: take the wheel"
	return ""
