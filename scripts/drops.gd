class_name Drops
extends Node3D
## Supply drops: every three minutes a flying pirate ship (banner: "You can do it!") crosses the sky and
## parachutes a crate near the shack (or near you when you are far out). A crate waits 2½ minutes, then
## sinks; at most three wait at once.

const EVERY := 180.0
const MAX_CRATES := 3   # at most this many crates waiting at once
const LIFE := 150.0     # a landed crate waits this long, then sinks out of sight
var ship: Node3D
var ship_props: Array = []
var banner: Node3D
var ship_from := Vector3.ZERO
var ship_to := Vector3.ZERO
var ship_t := -1.0
var ship_len := 1.0
var drop_at := Vector3.ZERO
var dropped := false
var crates: Array = [] # {node, chute, x, z, y, vy, landed, value, t}
var wood: StandardMaterial3D

func _ready() -> void:
	G.drops = self
	wood = _mat(Color("9a6b42"), .85)
	_build_ship()

## crates left from last time: called once the save has been loaded (in _ready the save isn't
## loaded yet, so crates you'd left on the beach used to vanish)
func restore() -> void:
	for c in crates: c.node.queue_free()
	crates.clear()
	for c in G.S.get("drops", []):
		_make_crate(Vector3(c[0], 0, c[1]), float(c[2]), true)
		crates[-1].age = float(c[3]) if c.size() > 3 else 0.0

static func _mat(c: Color, rough := .6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

static func _cyl(rt: float, rb: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = seg; c.rings = 1
	return c

# ---------------------------------------------------------------- the ship
func _build_ship() -> void:
	ship = Node3D.new()
	ship.visible = false
	add_child(ship)
	var hull := _mat(Color("5a3b26"), .85)
	var dark := _mat(Color("3a2516"), .9)
	var trim := _mat(Color("d4a537"), .3, .8)
	var sail := _mat(Color("efe6d2"), .9)
	sail.cull_mode = BaseMaterial3D.CULL_DISABLED
	# hull: a long box with a pointed bow and a raised stern
	_mi(_box(4.2, 2.2, 12), hull, Vector3(0, 0, 0), ship)
	var bow := _mi(_cyl(0.01, 2.1, 4.0, 4), hull, Vector3(0, 0, 7.6), ship)
	bow.rotation = Vector3(PI / 2, PI / 4, 0)
	bow.scale = Vector3(1, 1, .75)
	_mi(_box(4.0, 1.6, 3.4), dark, Vector3(0, 1.9, -4.3), ship) # captain's cabin
	_mi(_box(4.4, .25, 12.2), trim, Vector3(0, 1.15, 0), ship) # gold rail
	for i in 5: # cannon ports
		for s in [-1, 1]: _mi(_box(.1, .5, .6), _mat(Color("1d1f26")), Vector3(s * 2.12, .1, -3.6 + i * 1.8), ship)
	# masts and sails
	for m in [[2.0, 9.0], [-1.6, 7.5]]:
		_mi(_cyl(.16, .22, m[1]), dark, Vector3(0, 1.1 + m[1] / 2, m[0]), ship)
		var sl := _mi(_box(5.0, m[1] * .55, .08), sail, Vector3(0, 1.1 + m[1] * .55, m[0] + .25), ship)
		sl.rotation.x = -.12
	# the flag: skull-and-bones replaced by a smiling water drop
	var flag := _mi(_box(.05, 1.0, 1.6), _mat(Color("1d1f26")), Vector3(0, 10.6, 2.8), ship)
	var drop := _mi(_cyl(.01, .28, .5, 10), _mat(Color("4fc3ff")), Vector3(.05, 10.6, 2.8), ship)
	drop.rotation.z = PI / 2
	# it flies on spinning propellers and little wings
	for s in [-1, 1]:
		var wing := _mi(_box(3.0, .15, 2.2), sail, Vector3(s * 3.4, .6, 1.0), ship)
		wing.rotation.z = s * .12
		var hub := Node3D.new()
		hub.position = Vector3(s * 4.6, .6, 2.2)
		ship.add_child(hub)
		_mi(_cyl(.18, .18, .4, 10), trim, Vector3.ZERO, hub).rotation.x = PI / 2
		var spin := Node3D.new()
		spin.position.z = .25
		hub.add_child(spin)
		for b in 3:
			var bl := _mi(_box(.25, 1.6, .05), dark, Vector3.ZERO, spin)
			bl.rotation.z = b * TAU / 3
			bl.position = Vector3(sin(b * TAU / 3), cos(b * TAU / 3), 0) * .75
		ship_props.append(spin)
	# the banner it tows: "You can do it!"
	banner = Node3D.new()
	banner.position = Vector3(0, .5, -8.5)
	ship.add_child(banner)
	for s in [-1, 1]:
		var rope := _mi(_cyl(.03, .03, 3.2, 4), dark, Vector3(s * .9, 0, -1.6), banner)
		rope.rotation.x = PI / 2
		rope.rotation.y = s * .25
	var cloth := _mat(Color("fff6dc"), .9)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flagb := _mi(_box(.04, 1.8, 8.0), cloth, Vector3(0, 0, -7.2), banner)
	flagb.name = "cloth"
	for s in [-1, 1]:
		var l := Label3D.new()
		l.text = "You can do it!"
		l.font = G.ui_fonts.baloo800 if G.ui_fonts else null
		l.font_size = 120
		l.pixel_size = .01
		l.modulate = Color("e8463c")
		l.outline_size = 0
		l.position = Vector3(s * .04, 0, -7.2)
		l.rotation.y = s * PI / 2
		l.double_sided = false
		banner.add_child(l)
	for c in ship.find_children("*", "MeshInstance3D", true, false): (c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ship.scale = Vector3.ONE * 2.6 # (big enough to see properly, and the banner big enough to read)
	# the words also hang under the banner facing you, so they read from the ground at any angle
	var big := Label3D.new()
	big.text = "You can do it!"
	big.font = G.ui_fonts.baloo800 if G.ui_fonts else null
	big.font_size = 160
	big.pixel_size = .012
	big.modulate = Color("ffd23c")
	big.outline_size = 36
	big.outline_modulate = Color("8a2a1e")
	big.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	big.no_depth_test = false
	big.position = Vector3(0, -2.2, -7.2)
	banner.add_child(big)

# ---------------------------------------------------------------- where it lands
## where a drop lands: on the island near the depot when you're home; otherwise a beach (or the
## water just off it) near you
func _landing_spot(P) -> Vector3:
	# at home (anywhere on or around the island): on the island, a short walk from the depot
	var dp: Vector2 = G.depot.dump_point()
	if Vector2(G.wrap_d(P.x - dp.x), G.wrap_d(P.z - dp.y)).length() < 450:
		for tries in 80:
			var a := randf() * TAU
			var r := 18 + randf() * 40
			var x := dp.x + cos(a) * r
			var z := dp.y + sin(a) * r
			if G.ground_at(x, z) < .6 or G.slope_at(x, z) > .5 or G.surface_at(x, z).size(): continue
			if not G.cols_at(x, z).filter(func(c): return G.col_dist(c, x, z) < 2.5).is_empty(): continue
			return Vector3(x, 0, z)
	var ci := clampi(roundi((P.x + G.HALF) / G.CELL), 0, G.GN - 1)
	var cj := clampi(roundi((P.z + G.HALF) / G.CELL), 0, G.GN - 1)
	var shore: Array = []
	if G.sea:
		for r in range(0, 40):
			for j in range(cj - r, cj + r + 1):
				for i in [ci - r, ci + r] if absi(j - cj) != r else range(ci - r, ci + r + 1):
					if i < 0 or j < 0 or i >= G.GN or j >= G.GN: continue
					var k: int = j * G.GN + i
					if G.lake_owner[k] != G.sea.slot or not G.is_wet(k): continue
					for nb in [k - 1, k + 1, k - G.GN, k + G.GN]:
						if nb >= 0 and nb < G.NV and not G.is_wet(nb):
							shore.append(k)
							break
			if shore.size() >= 30 and r > 3: break
	for tries in 60:
		if shore.is_empty(): break
		var k: int = shore[randi() % shore.size()]
		var L := G.level_at(k)
		var x0 := G.vX(k) + (randf() - .5) * 20
		var z0 := G.vZ(k) + (randf() - .5) * 20
		var g := G.grad_at(x0, z0)
		var up := Vector2(g.x, g.y).normalized() if g.length() > .001 else Vector2(randf() - .5, randf() - .5).normalized()
		var on_land := randf() < .5
		var d := 3 + randf() * (17.0 if on_land else 45.0)
		var x := x0 + up.x * d * (1 if on_land else -1)
		var z := z0 + up.y * d * (1 if on_land else -1)
		if absf(x) > G.HALF - 10 or absf(z) > G.HALF - 10: continue
		var gy := G.ground_at(x, z)
		var w := G.surface_at(x, z)
		if on_land:
			if w.size() or gy > L + 8 or G.slope_at(x, z) > .6: continue
		else:
			if w.is_empty() or G.lake_of(int(w[1])) != G.sea: continue
		return Vector3(x, 0, z)
	# no sea (or no beach found): right near you
	return Vector3(P.x + (randf() - .5) * 30, 0, P.z + (randf() - .5) * 30)

# ---------------------------------------------------------------- crates
func _make_crate(at: Vector3, value: float, landed: bool) -> void:
	var n := Node3D.new()
	add_child(n)
	_mi(_box(1.0, .9, 1.0), wood, Vector3(0, .45, 0), n)
	var band := _mat(Color("8a8f96"), .4, .7)
	for y in [.12, .78]: _mi(_box(1.04, .1, 1.04), band, Vector3(0, y, 0), n)
	var tag := _mi(_box(.5, .5, .02), _mat(Color("ffd23c"), .5), Vector3(0, .45, .51), n)
	tag.rotation.z = PI / 4
	var chute := Node3D.new()
	n.add_child(chute)
	var canopy := SphereMesh.new()
	canopy.radius = 1.8; canopy.height = 1.8; canopy.is_hemisphere = true; canopy.radial_segments = 16; canopy.rings = 6
	var cm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
void fragment() { float s = step(0.5, fract(UV.x * 8.0)); ALBEDO = mix(vec3(0.91, 0.27, 0.24), vec3(0.96, 0.95, 0.92), s); ROUGHNESS = 0.8; }"""
	cm.shader = sh
	var c := _mi(canopy, cm, Vector3(0, 4.2, 0), chute)
	c.scale = Vector3(1, .7, 1)
	var rope := _mat(Color("d8d2c4"), .9)
	for i in 6:
		var a := i / 6.0 * TAU
		var top := Vector3(cos(a) * 1.75, 4.2, sin(a) * 1.75)
		var bot := Vector3(cos(a) * .4, .9, sin(a) * .4)
		var r := _mi(_cyl(.015, .015, top.distance_to(bot), 3), rope, (top + bot) / 2, chute)
		r.look_at_from_position(r.position, top, Vector3.UP if absf((top - bot).normalized().y) < .99 else Vector3.RIGHT)
		r.rotate_object_local(Vector3.RIGHT, PI / 2)
	chute.visible = not landed
	var gy := G.ground_at(at.x, at.z)
	var y := gy if landed else gy + 60
	crates.append({"node": n, "chute": chute, "x": at.x, "z": at.z, "y": y, "vy": 0.0, "landed": landed, "value": value, "t": 0.0, "age": 0.0, "fold": 1.0 if landed else 0.0})
	if landed: _save()

func _save() -> void:
	var a: Array = []
	for c in crates: a.append([c.x, c.z, c.value, c.age])
	G.S.drops = a

func _reward() -> float:
	var S: Dictionary = G.S
	if not S.get("firstDropPaid", false):
		S.firstDropPaid = true
		return G.prof("first_drop") # the first drop is always the same small care package
	return roundf((4 + G.ref_income() * randf_range(70, 110)) * randf_range(.8, 1.25))

# ---------------------------------------------------------------- each frame
func update(dt: float, P) -> void:
	var S: Dictionary = G.S
	# supply drops come in windows: each window has an even chance of one drop, at a random moment
	if not S.has("dropWin") or S.dropWin <= 0:
		S.dropWin = S.played + EVERY
		S.nextDrop = S.played + 120.0 # the first one always comes two minutes in
	if S.played >= S.dropWin:
		S.dropWin = S.played + EVERY
		S.nextDrop = S.played + randf() * EVERY if randf() < .5 else -1.0
	if ship_t < 0 and S.nextDrop > 0 and S.played >= S.nextDrop:
		S.nextDrop = -1.0
		if crates.size() < MAX_CRATES: _launch(P) # (three waiting already: this one's skipped)
	if ship_t >= 0:
		ship_t += dt
		var u := ship_t / ship_len
		var pos := ship_from.lerp(ship_to, u)
		pos.y += sin(ship_t * .8) * .8
		ship.position = pos
		ship.rotation = Vector3(sin(ship_t * .6) * .04, atan2(ship_to.x - ship_from.x, ship_to.z - ship_from.z), sin(ship_t * .9) * .05)
		for p in ship_props: p.rotation.z += dt * 18
		banner.rotation.y = sin(ship_t * 1.7) * .08
		if not dropped and Vector2(pos.x - drop_at.x, pos.z - drop_at.z).length() < 8:
			dropped = true
			_make_crate(drop_at, _reward(), false)
			crates[-1].y = pos.y - 2
			G.sfx.play("grab")
		if u >= 1:
			ship_t = -1
			ship.visible = false
	var i := crates.size() - 1
	while i >= 0:
		var c: Dictionary = crates[i]
		c.t += dt
		var gy := G.ground_at(c.x, c.z)
		var w := G.surface_at(c.x, c.z)
		var floor_y: float = (w[0] - .35) if w.size() else gy
		if not c.landed:
			c.vy = G.damp(c.vy, -4.0, 2, dt)
			c.y += c.vy * dt
			c.node.rotation = Vector3(sin(c.t * 1.3) * .12, c.t * .3, cos(c.t * 1.1) * .12)
			if c.y <= floor_y:
				c.y = floor_y
				c.landed = true
				if w.size():
					G.fx.big_splash(Vector3(c.x, w[0], c.z), 8)
					G.add_splash(c.x, c.z, .8)
				else:
					for q in 30: G.fx.emit(Vector3(c.x, gy + .1, c.z), Vector3((randf() - .5) * 5, 1 + randf() * 2, (randf() - .5) * 5), .7, .25, Fx.SAND, -6, 2)
				G.say("A supply drop landed! Go and get it.", 5)
				_save()
		else:
			c.age += dt
			if c.age >= LIFE: # left too long: it sinks into the sand (or the sea) and is gone
				c.y -= dt * 1.5
				c.node.position = Vector3(c.x, c.y, c.z)
				if c.age >= LIFE + 1.5:
					c.node.queue_free()
					crates.remove_at(i)
					_save()
					G.popup("A supply crate sank before you got to it")
				i -= 1
				continue
			c.fold = minf(1, c.fold + dt * .8)
			c.chute.scale = Vector3(1 + c.fold * .4, maxf(.01, 1 - c.fold), 1 + c.fold * .4)
			c.chute.visible = c.fold < .99
			c.y = G.damp(c.y, floor_y, 6, dt) if w.size() else floor_y
			c.node.rotation = Vector3(sin(c.t * 1.4) * .06, c.node.rotation.y, cos(c.t * 1.2) * .06) if w.size() else Vector3(0, c.node.rotation.y, 0)
		c.node.position = Vector3(c.x, c.y, c.z)
		if c.landed and randf() < dt * 3: G.fx.emit(Vector3(c.x, c.y + 1.2, c.z), Vector3(0, 1, 0), 1, .15, Fx.GOLD, 0, 1, 2)
		if c.landed and Vector2(P.x - c.x, P.z - c.z).length() < 2.0 and absf(P.y - c.y) < 3:
			G.earn(c.value, "supply drops")
			G.sfx.play("level")
			G.robot.AN.happy = 2
			G.popup("Supply drop · +" + G.RD + G.money(c.value))
			for q in 50: G.fx.emit(Vector3(c.x, c.y + .8, c.z), Vector3((randf() - .5) * 6, 3 + randf() * 6, (randf() - .5) * 6), 1.2, .22, Fx.CONF[randi() % 5], -10, .6)
			c.node.queue_free()
			crates.remove_at(i)
			_save()
		i -= 1

func _launch(P) -> void:
	drop_at = _landing_spot(P)
	var gy := maxf(G.ground_at(drop_at.x, drop_at.z), G.sea.L if G.sea else -1e9)
	var dir := Vector2(randf() - .5, randf() - .5).normalized()
	var alt := gy + 75
	ship_from = Vector3(drop_at.x - dir.x * 500, alt, drop_at.z - dir.y * 500)
	ship_to = Vector3(drop_at.x + dir.x * 500, alt, drop_at.z + dir.y * 500)
	ship_len = 1000.0 / 28.0
	ship_t = 0
	dropped = false
	ship.visible = true
	G.say("Ahoy! A supply ship is on its way.", 5)

## the nearest crate on the ground (for the HUD pointer)
func nearest(P) -> Variant:
	var best = null
	var bd := 1e18
	for c in crates:
		if not c.landed: continue
		var d: float = pow(c.x - P.x, 2) + pow(c.z - P.z, 2)
		if d < bd:
			bd = d
			best = c
	return best
