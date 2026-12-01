class_name Sea
extends Node3D
## Things to find in the deep: sunken treasure chests, shipwrecks (now and then with a skeleton aboard),
## relics that give permanent boosts, clams (a few hold a pearl worth a gem), glowing anemones in the
## dark, sea turtles, and bioluminescent plankton drifting around you at night and in the deep.
## Everything is placed from a fixed seed, so it's always in the same spot.

var chests: Array = []  # {id, x, y, z, big, node, open}
var wrecks: Array = []  # {x, y, z, rot, skel, node}
var relics: Array = []  # {id, x, y, z, node}
var grid := {}          # 200 m cells -> sites, for quick lookups
const GC := 200.0
var t_scan := 0.0
var built: Array = []   # sites that have nodes right now

func _ready() -> void:
	G.sea_extras = self
	_place_sites()
	_build_shared()
	_build_plankton()
	_build_turtles()
	_build_cells()

func _rand_floor(rng: RandomNumberGenerator, dmin: float, dmax: float, slope := .8) -> Vector3:
	for k in 200:
		var x := rng.randf_range(-G.HALF + 30, G.HALF - 30)
		var z := rng.randf_range(-G.HALF + 30, G.HALF - 80)
		var gy := G.ground_at(x, z)
		if -gy < dmin or -gy > dmax or G.slope_at(x, z) > slope: continue
		return Vector3(x, gy, z)
	return Vector3.INF

## hand-placed first sites, so the opening has somewhere to go: a chest in the shallows you can see
## from the boardwalk, a small wreck a short swim out, and Lookout Rock (a sea stack with a chest on
## top that you need the Heli-brella to reach)
var first_wreck = null
var starter_chest = null
var lookout := Vector3.INF
func _shore_point(x: float, depth: float) -> Vector3:
	var z := G.HALF - 40
	while z > G.HALF - 900:
		if G.ground_at(x, z) < -depth: return Vector3(x, G.ground_at(x, z), z)
		z -= 2.0
	return Vector3.INF

func _place_curated() -> void:
	var c := _shore_point(-34, 2.2)
	if c != Vector3.INF:
		starter_chest = {"id": 2000, "x": c.x, "y": c.y, "z": c.z, "big": false, "rot": .4}
		_add(chests, starter_chest)
	var w := _shore_point(78, 11.0)
	if w != Vector3.INF:
		first_wreck = {"x": w.x, "y": w.y, "z": w.z, "rot": 1.1, "skel": true, "kind": "wreck", "first": true}
		_add(wrecks, first_wreck)
		_add(chests, {"id": 2001, "x": w.x + cos(1.1) * WRECK_GAP, "y": G.ground_at(w.x + cos(1.1) * WRECK_GAP, w.z - sin(1.1) * WRECK_GAP), "z": w.z - sin(1.1) * WRECK_GAP, "big": true, "rot": 1.1})
		for k in [-5.0, -1.7, 1.7, 5.0]:
			var cx: float = w.x + sin(1.1) * k
			var cz: float = w.z + cos(1.1) * k
			G.add_col({"x": cx, "z": cz, "r": 2.1, "y0": G.ground_at(cx, cz) - 1, "top": G.ground_at(cx, cz) + 2.2}, G.col_static)
	var l := _shore_point(-110, 3.5)
	if l != Vector3.INF:
		lookout = Vector3(l.x, 15.0, l.z)
		G.add_col({"x": l.x, "z": l.z, "r": 3.6, "y0": l.y - 2, "top": 15.0, "rock": true}, G.col_static)
		_add(chests, {"id": 2002, "x": l.x, "y": 15.0, "z": l.z, "big": false, "rot": 2.2})
		_build_lookout(l)

func _build_lookout(base: Vector3) -> void:
	var g := Node3D.new()
	g.position = Vector3(base.x, 0, base.z)
	add_child(g)
	var rock := _mat(Color("8a7f74"), .95)
	var moss := _mat(Color("6f9a55"), .95)
	var h := 15.0 - base.y
	# a stack of slightly offset drums, so it reads as a weathered sea stack
	var n := 5
	for i in n:
		var y0 := base.y - 1.5 + h * i / n
		var r := 3.9 - i * .18 + sin(i * 2.1) * .2
		_cyl(g, r, h / n + .4, Vector3(sin(i * 1.7) * .25, y0 + h / n / 2, cos(i * 1.3) * .25), rock, Vector3(0, i * .7, 0), r + .15)
	_cyl(g, 3.35, .35, Vector3(0, 15.0 - .17, 0), moss)
	for k in 5:
		var a := k * 1.3
		_ball(g, .7 + k * .12, Vector3(cos(a) * 3.2, base.y + .2, sin(a) * 3.2), rock, Vector3(1, .6, 1))
	var sign := Label3D.new()
	sign.text = "Lookout Rock"
	sign.font_size = 48
	sign.pixel_size = .01
	sign.outline_size = 10
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0, 17.2, 0)
	if G.ui_fonts and G.ui_fonts.has("baloo800"): sign.font = G.ui_fonts.baloo800
	g.add_child(sign)

## the nearest unopened chest worth heading to (for the Field Notebook)
func nearest_chest(P):
	var best = null
	var bd := INF
	for c in chests:
		if is_open(c): continue
		var d := Vector3(c.x - P.x, (c.y - P.y) * 1.5, c.z - P.z).length()
		if d < bd:
			bd = d
			best = c
	if best == null: return null
	return [Vector3(best.x, best.y + 1.5, best.z), "Treasure chest"]

## a lead on the nearest relic you haven't found
func relic_lead(P):
	var best = null
	var bd := INF
	for r in relics:
		if has_relic(r): continue
		var d := Vector3(r.x - P.x, (r.y - P.y) * .5, r.z - P.z).length()
		if d < bd:
			bd = d
			best = r
	if best == null: return null
	return [Vector3(best.x, best.y + 2, best.z), "Relic"]

## a wreck's chest sits beside the hull (the hull is about 2.1 m across from its keel line)
const WRECK_GAP := 3.7

## make sure a chest isn't inside anything: the hull of a wreck, a big rock, a sea stack, a post...
## It's pushed out sideways until it's clear, then set back down on the sea floor. Done when the
## chest is first built near you (by then the rocks around it have been streamed in).
func _unclip(c: Dictionary) -> void:
	c.fixed = true
	var r := .75 * (1.5 if c.big else 1.0)
	for _pass in 8:
		var cands: Array = G.cols_at(c.x, c.z)
		if G.main and G.main.props:
			var pr: Props = G.main.props
			var X := floori(c.x / Props.CH)
			var Z := floori(c.z / Props.CH)
			for ki in pr.solid_kinds():
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						cands.append_array(pr._chunk(X + dx, Z + dz, ki)[1])
		var moved := false
		for col in cands:
			if c.y >= float(col.top) - .15 or c.y + 1.0 < float(col.y0): continue # above it (on top) or below it
			var d: float = G.col_dist(col, c.x, c.z) - r
			if d >= 0: continue
			var nx := 0.0
			var nz := 0.0
			if col.has("r"):
				nx = c.x - col.x; nz = c.z - col.z
			else:
				var ddx: float = absf(c.x - col.x) - col.hx
				var ddz: float = absf(c.z - col.z) - col.hz
				if ddx > ddz: nx = signf(c.x - col.x)
				else: nz = signf(c.z - col.z)
			var l := Vector2(nx, nz).length()
			if l < 1e-4:
				nx = 1.0; nz = 0.0; l = 1.0
			c.x += nx / l * (-d + .1)
			c.z += nz / l * (-d + .1)
			moved = true
		if not moved: break
		c.y = G.ground_at(c.x, c.z)

func _place_sites() -> void:
	_place_curated()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	# shallow water gets a lot of the chests: that's where you are most of the time
	for i in 460:
		var band = [[6, 60], [20, 300], [60, 1500], [300, 11000]][i % 4]
		var p := _rand_floor(rng, band[0], band[1])
		if p == Vector3.INF: continue
		_add(chests, {"id": i, "x": p.x, "y": p.y, "z": p.z, "big": false, "rot": rng.randf() * TAU})
	for i in 30:
		var p := _rand_floor(rng, 25 + i * 3, 600 + i * 150, .35)
		if p == Vector3.INF: continue
		var w := {"x": p.x, "y": p.y, "z": p.z, "rot": rng.randf() * TAU, "skel": rng.randf() < .35, "kind": "wreck"}
		_add(wrecks, w)
		_add(chests, {"id": 1000 + i, "x": p.x + cos(w.rot) * WRECK_GAP, "y": G.ground_at(p.x + cos(w.rot) * WRECK_GAP, p.z - sin(w.rot) * WRECK_GAP), "z": p.z - sin(w.rot) * WRECK_GAP, "big": true, "rot": w.rot})
		# the wreck's hull: a few round colliders along its length
		for k in [-5.0, -1.7, 1.7, 5.0]:
			var cx: float = p.x + sin(w.rot) * k
			var cz: float = p.z + cos(w.rot) * k
			G.add_col({"x": cx, "z": cz, "r": 2.1, "y0": G.ground_at(cx, cz) - 1, "top": G.ground_at(cx, cz) + 2.2}, G.col_static)
	for i in G.RELICS.size():
		var d0 := lerpf(40, 7000, pow(i / float(G.RELICS.size() - 1), 1.6))
		var p := _rand_floor(rng, d0, d0 * 1.6 + 80)
		if p == Vector3.INF: p = _rand_floor(rng, 30, 11000)
		_add(relics, {"id": i, "x": p.x, "y": p.y, "z": p.z, "kind": "relic"})

var _uid := 0
func _add(list: Array, s: Dictionary) -> void:
	if not s.has("kind"): s.kind = "chest"
	_uid += 1
	s.uid = _uid
	list.append(s)
	var k := Vector2i(floori(s.x / GC), floori(s.z / GC))
	if not grid.has(k): grid[k] = []
	grid[k].append(s)

func is_open(c: Dictionary) -> bool: return G.S.chests.has(int(c.id)) or G.S.chests.has(float(c.id))
func has_relic(r: Dictionary) -> bool: return G.S.relics.has(int(r.id)) or G.S.relics.has(float(r.id))

# ---------------------------------------------------------------- shared materials
var M := {}
func _mat(col: Color, rough := .8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _build_shared() -> void:
	M.wood = _mat(Color("6b4a2e"))
	M.wood_dark = _mat(Color("3e2b1c"))
	M.rot = _mat(Color("4f4a34"))
	M.gold = _mat(Color("f2c14e"), .3, .7)
	M.bone = _mat(Color("e8e0cc"), .7)
	M.relic = StandardMaterial3D.new()
	M.relic.albedo_color = Color("ffe9a8")
	M.relic.emission_enabled = true
	M.relic.emission = Color("ffd36a")
	M.relic.emission_energy_multiplier = 2.5
	M.relic_glow = StandardMaterial3D.new()
	M.relic_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	M.relic_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	M.relic_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	M.relic_glow.albedo_color = Color(1, .8, .4, .25)
	M.relic_glow.disable_fog = true

func _box(p: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	p.add_child(m)
	return m

func _cyl(p: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO, r2 := -1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r; c.bottom_radius = r2 if r2 >= 0 else r; c.height = h; c.radial_segments = 10
	m.mesh = c
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	p.add_child(m)
	return m

func _ball(p: Node3D, r: float, pos: Vector3, mat: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r; s.height = r * 2; s.radial_segments = 12; s.rings = 6
	m.mesh = s
	m.material_override = mat
	m.position = pos
	m.scale = sc
	p.add_child(m)
	return m

# ---------------------------------------------------------------- models
func _chest_node(c: Dictionary) -> Node3D:
	var g := Node3D.new()
	var s := 1.5 if c.big else 1.0
	g.scale = Vector3.ONE * s
	g.position = Vector3(c.x, c.y - .05, c.z)
	g.rotation = Vector3((randf() - .5) * .15, c.rot, (randf() - .5) * .15)
	_box(g, Vector3(.9, .5, .6), Vector3(0, .25, 0), M.wood)
	for x in [-.38, .38]: _box(g, Vector3(.07, .52, .62), Vector3(x, .25, 0), M.gold)
	var lid := Node3D.new()
	lid.position = Vector3(0, .5, -.3)
	g.add_child(lid)
	var top := _cyl(lid, .3, .9, Vector3(0, 0, .3), M.wood, Vector3(0, 0, PI / 2))
	top.scale = Vector3(1, 1, 1)
	for x in [-.38, .38]: _cyl(lid, .31, .07, Vector3(x, 0, .3), M.gold, Vector3(0, 0, PI / 2))
	_box(g, Vector3(.14, .16, .05), Vector3(0, .42, .31), M.gold)
	g.set_meta("lid", lid)
	if is_open(c): lid.rotation.x = -1.9
	return g

func _relic_node(r: Dictionary) -> Node3D:
	var g := Node3D.new()
	g.position = Vector3(r.x, r.y, r.z)
	_cyl(g, .45, .35, Vector3(0, .17, 0), M.rot, Vector3.ZERO, .55) # a little stone plinth
	var spin := Node3D.new()
	spin.position.y = 1.0
	g.add_child(spin)
	var torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = .22; tm.outer_radius = .32
	torus.mesh = tm
	torus.material_override = M.relic
	torus.rotation.x = PI / 2
	spin.add_child(torus)
	_ball(spin, .14, Vector3.ZERO, M.relic)
	_ball(g, .9, Vector3(0, 1.0, 0), M.relic_glow)
	var L := OmniLight3D.new()
	L.light_color = Color("ffd38a")
	L.omni_range = 7
	L.light_energy = 1.4
	L.position.y = 1.2
	g.add_child(L)
	g.set_meta("spin", spin)
	return g

func _wreck_node(w: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3(w.x, w.y - .9, w.z)
	root.rotation = Vector3(.06, w.rot, .28) # settled into the sand, listing to one side
	var hull := Node3D.new()
	root.add_child(hull)
	# the hull: a flat bottom, two sides, a pointed bow and a raised stern
	_box(hull, Vector3(3.4, .4, 13), Vector3(0, .2, 0), M.wood_dark)
	for s in [-1, 1]:
		_box(hull, Vector3(.3, 2.6, 13), Vector3(s * 1.85, 1.4, 0), M.wood, Vector3(0, 0, s * -.18))
		_box(hull, Vector3(.3, 2.4, 4.0), Vector3(s * 1.0, 1.3, 7.6), M.wood, Vector3(0, s * .52, s * -.12))
	# a broken gap in one side, planks missing
	_box(hull, Vector3(.35, 1.2, 2.2), Vector3(1.95, 1.9, -1.5), M.rot)
	_box(hull, Vector3(3.6, .3, 3.6), Vector3(0, 3.0, -5.0), M.wood) # stern deck
	_box(hull, Vector3(2.6, 1.6, 2.6), Vector3(0, 3.9, -5.4), M.wood_dark) # the captain's cabin
	_box(hull, Vector3(.6, .5, .1), Vector3(0, 4.1, -4.05), M.rot)
	for i in 6: # deck planks, some missing
		if i == 2 or i == 4: continue
		_box(hull, Vector3(3.5, .15, .7), Vector3(0, 2.6, -2.5 + i * 1.1), M.wood, Vector3(0, 0, (randf() - .5) * .1))
	var mast := _cyl(hull, .16, 7, Vector3(0, 5.2, .8), M.wood_dark, Vector3(.35, 0, -.5))
	_cyl(hull, .1, 3.5, Vector3(-.6, 6.3, .9), M.wood_dark, Vector3(0, 0, 1.3))
	var mast2 := _cyl(hull, .14, 2.6, Vector3(1.5, .4, 4.5), M.wood_dark, Vector3(1.5, .3, 0)) # the broken top, lying on the sand
	mast2.position.y = -.2
	if w.skel: _skeleton(root, Vector3(-2.9, .9, 1.5), .4)
	return root

## a skeleton: rare, and only ever near a shipwreck
func _skeleton(p: Node3D, pos: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation = Vector3(0, yaw, -.28)
	p.add_child(g)
	_ball(g, .13, Vector3(0, .1, .85), M.bone, Vector3(1, .9, 1.1))
	_ball(g, .07, Vector3(0, .02, .95), M.bone, Vector3(1, .6, 1))
	for e in [-1, 1]: _ball(g, .03, Vector3(e * .05, .13, .97), _mat(Color("1b1b1b")))
	_cyl(g, .025, .9, Vector3(0, .05, .3), M.bone, Vector3(PI / 2, 0, 0))
	for i in 5: # ribs
		var rib := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = .13 - i * .01; tm.outer_radius = .15 - i * .01; tm.rings = 10; tm.ring_segments = 4
		rib.mesh = tm
		rib.material_override = M.bone
		rib.position = Vector3(0, .1, .62 - i * .08)
		rib.rotation.x = PI / 2
		rib.scale = Vector3(1, 1, .7)
		g.add_child(rib)
	_ball(g, .12, Vector3(0, .05, -.15), M.bone, Vector3(1.3, .5, .7))
	for s in [-1, 1]:
		_cyl(g, .025, .55, Vector3(s * .25, .02, .5), M.bone, Vector3(PI / 2, s * .6, 0))
		_cyl(g, .025, .45, Vector3(s * .4, .02, .15), M.bone, Vector3(PI / 2, s * .9, 0))
		_cyl(g, .03, .6, Vector3(s * .12, .02, -.5), M.bone, Vector3(PI / 2, s * .15, 0))
		_cyl(g, .028, .55, Vector3(s * .18, .02, -1.05), M.bone, Vector3(PI / 2, s * .3, 0))
	# and his hat
	_cyl(g, .2, .04, Vector3(.35, .02, 1.1), _mat(Color("1d1d22")))
	_cyl(g, .11, .14, Vector3(.35, .1, 1.1), _mat(Color("1d1d22")), Vector3.ZERO, .13)

# ---------------------------------------------------------------- streaming the sites near you
func _scan(P: Player) -> void:
	var k0 := Vector2i(floori(P.x / GC), floori(P.z / GC))
	var want := {}
	for i in range(-1, 2):
		for j in range(-1, 2):
			for s in grid.get(k0 + Vector2i(i, j), []):
				var d := Vector2(s.x - P.x, s.z - P.z).length()
				if d < 170 or (s.has("node") and d < 230):
					if s.kind == "relic" and has_relic(s): continue
					want[s.uid] = s
	for s in built.duplicate():
		if not want.has(s.uid):
			s.node.queue_free()
			s.erase("node")
			built.erase(s)
	var made := 0
	for u in want:
		var s: Dictionary = want[u]
		if s.has("node"): continue
		if made >= 4: break # (a few per scan: arriving somewhere new never builds dozens at once)
		made += 1
		match s.kind:
			"chest":
				if not s.get("fixed", false) and not is_open(s): _unclip(s)
				s.node = _chest_node(s)
			"relic": s.node = _relic_node(s)
			"wreck": s.node = _wreck_node(s)
		add_child(s.node)
		built.append(s)

func update(dt: float, P: Player) -> void:
	t_scan -= dt
	if t_scan <= 0:
		t_scan = .5
		_scan(P)
		_update_cells(P)
	var t := G.time
	if first_wreck and not G.S.get("firstWreck", false) and Vector3(P.x - first_wreck.x, (P.y - first_wreck.y) * .6, P.z - first_wreck.z).length() < 16:
		G.S.firstWreck = true
		G.sfx.play("level")
		G.popup("Wreck surveyed! Its captain's chest is right beside it.")
	for s in built:
		match s.kind:
			"chest":
				var lid: Node3D = s.node.get_meta("lid")
				if is_open(s):
					lid.rotation.x = G.damp(lid.rotation.x, -1.9, 6, dt)
				elif Vector3(P.x - s.x, (P.y + .8 - s.y) * .8, P.z - s.z).length() < (2.6 if s.big else 2.0):
					_open_chest(s, P)
			"relic":
				s.node.get_meta("spin").rotation.y = t * 1.5
				s.node.get_meta("spin").position.y = 1.0 + sin(t * 2) * .12
				if Vector3(P.x - s.x, (P.y + .8 - s.y - 1) * .8, P.z - s.z).length() < 2.0:
					_take_relic(s, P)
	_update_pearls(P)
	_update_turtles(dt, P)
	_update_plankton(dt)
	aq_cd = maxf(0, aq_cd - dt)
	_update_sonar(dt, P)

func chest_value(c: Dictionary) -> float:
	var d := maxf(1.0, -float(c.y))
	var secs := clampf(25 + pow(d, .75) * 1.6, 25, 400) * (3.0 if c.big else 1.0)
	# a fixed floor by how deep it sits (the first shallow chest is a handful of coins), or the
	# reference value of that much play time once the depot has grown
	return roundf(maxf(G.prof("chest_floor") * (1 + d / 20) * (3.0 if c.big else 1.0), G.ref_income() * secs))

func _open_chest(c: Dictionary, P: Player) -> void:
	G.S.chests.append(int(c.id))
	var v := chest_value(c)
	G.earn(v, "treasure", "chest:%d" % int(c.id))
	var gems := 0
	if c.big or randf() < .25: gems = 2 if c.big else 1
	if G.S.chests.size() == 1: gems = maxi(gems, 1) # the first chest always has a gem in it
	G.earn_gems(gems, "treasure", "chest-gems:%d" % int(c.id))
	G.sfx.play("secret")
	G.robot.AN.happy = 2
	G.main.ui.reward(2 if c.big else 1, ("Sunken treasure!" if c.big else "Treasure chest!") + " +" + G.RD + G.money(v) + (" · +%d gem%s" % [gems, "" if gems == 1 else "s"] if gems else ""))
	for q in 36: G.fx.emit(Vector3(c.x, c.y + .8, c.z), Vector3((randf() - .5) * 3, 3 + randf() * 4, (randf() - .5) * 3), 1.1, .2, Fx.GOLD, -8, 1.2)

func _take_relic(r: Dictionary, P: Player) -> void:
	G.S.relics.append(int(r.id))
	var R: Dictionary = G.RELICS[int(r.id)]
	G.sfx.play("level")
	G.sfx.fanfare(false)
	G.robot.AN.happy = 3
	G.say("Relic found: %s! %s, for good." % [R.n, R.d], 7)
	G.popup(R.n + " · " + R.d)
	for q in 60: G.fx.emit(Vector3(r.x, r.y + 1, r.z), Vector3((randf() - .5) * 5, 2 + randf() * 5, (randf() - .5) * 5), 1.4, .25, [1, .85, .4], -4, 1)
	built.erase(r)
	r.node.queue_free()
	r.erase("node")

## the HUD hint near something to find
func hint(P: Player) -> String:
	for s in built:
		var d := Vector2(P.x - s.x, P.z - s.z).length()
		if s.kind == "chest" and not is_open(s) and d < 9: return "A treasure chest! Swim right up to it to open it." if P.swim else "A treasure chest! Walk up to it to open it."
		if s.kind == "relic" and d < 14: return "Something ancient is glowing here… grab it!"
		if s.kind == "wreck" and d < 16: return "A shipwreck. There's usually treasure nearby."
	return ""

## the Treasure Sonar: the nearest unopened chest (and relics, at level 2)
func sonar_target(P: Player):
	var lv: int = G.S.get("sonar", 0)
	if lv <= 0: return null
	var best = null
	var bd := 600.0 * 600.0
	var k0 := Vector2i(floori(P.x / GC), floori(P.z / GC))
	for i in range(-3, 4):
		for j in range(-3, 4):
			for s in grid.get(k0 + Vector2i(i, j), []):
				if s.kind == "wreck": continue
				if s.kind == "chest" and is_open(s): continue
				if s.kind == "relic" and (lv < 2 or has_relic(s)): continue
				var d: float = pow(s.x - P.x, 2) + pow(s.z - P.z, 2)
				if d < bd:
					bd = d
					best = s
	return best

# ---------------------------------------------------------------- the Treasure Sonar (T)
const SONAR_R := [0.0, 80.0, 150.0, 220.0, 320.0, 500.0]
const SONAR_CD := [0.0, 8.0, 7.0, 6.0, 4.0, 3.0]
var sonar_cd := 0.0
var ping_marks: Array = [] # {node, t}
var ring: MeshInstance3D
var ring_t := -1.0
var ring_r := 0.0
func ping(P: Player) -> void:
	var lv: int = G.S.get("sonar", 0)
	if lv <= 0:
		G.say("You don't have a Treasure Sonar yet. It's in the Workshop's Explorer tab.", 3)
		return
	if sonar_cd > 0: return
	sonar_cd = SONAR_CD[lv]
	var R: float = SONAR_R[lv]
	G.sfx.play_at("sonar", 1.0, 1.0)
	ring_t = 0.0
	ring_r = R
	if ring == null:
		ring = MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = .96; tm.outer_radius = 1.0; tm.rings = 64; tm.ring_segments = 4
		ring.mesh = tm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		m.albedo_color = Color(.4, 1, .85, .8)
		ring.material_override = m
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
	var found := 0
	var k0 := Vector2i(floori(P.x / GC), floori(P.z / GC))
	var n := ceili(R / GC) + 1
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			for s in grid.get(k0 + Vector2i(i, j), []):
				if s.kind == "wreck": continue
				if s.kind == "chest" and is_open(s): continue
				if s.kind == "relic" and (lv < 2 or has_relic(s)): continue
				var d := Vector3(s.x - P.x, s.y - P.y, s.z - P.z).length()
				if d > R: continue
				if s.kind == "chest" and not (G.S.pinged.has(int(s.id)) or G.S.pinged.has(float(s.id))): G.S.pinged.append(int(s.id))
				_mark(Vector3(s.x, s.y + 1.4, s.z), "Relic" if s.kind == "relic" else ("Big chest" if s.big else "Chest"), d, Color("ffd36a") if s.kind == "relic" else Color("ffe9a8"))
				found += 1
	if lv >= 3:
		for p in pearls:
			var d: float = (p.p as Vector3).distance_to(Vector3(P.x, P.y, P.z))
			if d < R:
				_mark(p.p + Vector3(0, .6, 0), "Pearl", d, Color("ffd9ec"))
				found += 1
	# the sonar also surveys trapped-lake regions in range (sound carries well across water)
	for k in Regions.all():
		var r: Dictionary = Regions.all()[k]
		if r.sv or r.done: continue
		if Vector2(float(r.x) - P.x, float(r.z) - P.z).length() < R * 2.5:
			Regions.survey(k)
			found += 1
	G.popup("Sonar: %d thing%s found within %d m" % [found, "" if found == 1 else "s", int(R)] if found else "Sonar: nothing within %d m" % int(R))

func _mark(p: Vector3, what: String, d: float, col: Color) -> void:
	var g := Node3D.new()
	g.position = p
	add_child(g)
	var dot := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = .2; sm.height = .4
	dot.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.disable_fog = true
	m.albedo_color = col
	dot.material_override = m
	g.add_child(dot)
	var l := Label3D.new()
	l.text = "%s · %d m" % [what, int(d)]
	l.font_size = 28
	l.fixed_size = true
	l.pixel_size = .0006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, .8)
	l.position.y = .9
	if G.ui_fonts and G.ui_fonts.has("inter700"): l.font = G.ui_fonts.inter700
	g.add_child(l)
	ping_marks.append({"node": g, "t": 12.0, "dot": dot})

func _update_sonar(dt: float, P: Player) -> void:
	sonar_cd = maxf(0, sonar_cd - dt)
	if ring_t >= 0:
		ring_t += dt
		var k := ring_t / 1.6
		if k >= 1:
			ring_t = -1
			ring.visible = false
		else:
			ring.visible = true
			ring.position = Vector3(P.x, P.y + .6, P.z)
			var r := ring_r * k
			ring.scale = Vector3(r, maxf(r, 1) * .3, r)
			(ring.material_override as StandardMaterial3D).albedo_color.a = .8 * (1 - k)
	for i in range(ping_marks.size() - 1, -1, -1):
		var m: Dictionary = ping_marks[i]
		m.t -= dt
		m.dot.scale = Vector3.ONE * (1 + .25 * sin(G.time * 6))
		if m.t <= 0:
			m.node.queue_free()
			ping_marks.remove_at(i)
		elif m.t < 1: m.node.scale = Vector3.ONE * m.t

# ---------------------------------------------------------------- the Aqua Jet (R under water)
var aq_cd := 0.0
func aqua_jet(P: Player) -> void:
	var lv: int = G.S.get("aqjet", 0)
	if lv <= 0 or not P.swim or aq_cd > 0: return
	aq_cd = [3.0, 3.0, 2.0, 1.2][lv]
	var cam: Camera3D = G.main.cam
	var f := -cam.global_transform.basis.z
	var sp := 16.0 + 3 * lv
	P.vx = f.x * sp; P.vz = f.z * sp; P.vy = f.y * sp
	P.face = atan2(f.x, f.z)
	G.sfx.play("dive")
	for q in 24: G.fx.emit(Vector3(P.x, P.y + .8, P.z), -f * (2 + randf() * 3) + Vector3((randf() - .5), (randf() - .5), (randf() - .5)) * 2, .8, .14, Fx.FOAM, 1.5, 2)

# ---------------------------------------------------------------- clams, pearls and glowing anemones (in 32 m cells)
const CC := 32.0
var cell_c := Vector2i(1 << 30, 0)
var clam_mm: MultiMesh
var pearl_mm: MultiMesh
var glow_mm: MultiMesh
var pearls: Array = [] # {id, p}
func _clam_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sm := SphereMesh.new()
	sm.radius = .28; sm.height = .56; sm.radial_segments = 12; sm.rings = 6; sm.is_hemisphere = true
	# bottom shell (upside-down half sphere) and the top shell, hinged open a little
	st.append_from(sm, 0, Transform3D(Basis.from_scale(Vector3(1, -.35, .8)), Vector3.ZERO))
	st.append_from(sm, 0, Transform3D(Basis(Vector3.RIGHT, -.55) * Basis.from_scale(Vector3(1, .35, .8)), Vector3(0, .02, -.2) + Basis(Vector3.RIGHT, -.55) * Vector3(0, 0, .2)))
	st.generate_normals()
	return st.commit()

func _glow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := CylinderMesh.new()
	c.top_radius = .03; c.bottom_radius = .06; c.height = 1.0; c.radial_segments = 6; c.rings = 3
	var b := SphereMesh.new()
	b.radius = .12; b.height = .24; b.radial_segments = 8; b.rings = 4
	for i in 5: # a little cluster of glowing stalks
		var a := i * TAU / 5
		var h := .6 + .25 * sin(i * 3.0)
		var tilt := Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), .3)
		var base := Vector3(cos(a) * .12, 0, sin(a) * .12)
		st.append_from(c, 0, Transform3D(tilt * Basis.from_scale(Vector3(1, h, 1)), base + tilt * Vector3(0, h / 2, 0)))
		st.append_from(b, 0, Transform3D(tilt, base + tilt * Vector3(0, h, 0)))
	st.generate_normals()
	return st.commit()

func _build_cells() -> void:
	clam_mm = MultiMesh.new()
	clam_mm.transform_format = MultiMesh.TRANSFORM_3D
	clam_mm.use_colors = true
	clam_mm.mesh = _clam_mesh()
	clam_mm.instance_count = 900
	clam_mm.visible_instance_count = 0
	var ci := MultiMeshInstance3D.new()
	ci.multimesh = clam_mm
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.roughness = .6
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	ci.material_override = cm
	ci.extra_cull_margin = 16384
	add_child(ci)
	pearl_mm = MultiMesh.new()
	pearl_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := SphereMesh.new()
	pm.radius = .09; pm.height = .18; pm.radial_segments = 10; pm.rings = 5
	pearl_mm.mesh = pm
	pearl_mm.instance_count = 120
	pearl_mm.visible_instance_count = 0
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pearl_mm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("fff3f6")
	pmat.emission_enabled = true
	pmat.emission = Color("ffd9ec")
	pmat.emission_energy_multiplier = 1.6
	pmi.material_override = pmat
	pmi.extra_cull_margin = 16384
	add_child(pmi)
	glow_mm = MultiMesh.new()
	glow_mm.transform_format = MultiMesh.TRANSFORM_3D
	glow_mm.use_colors = true
	glow_mm.mesh = _glow_mesh()
	glow_mm.instance_count = 1500
	glow_mm.visible_instance_count = 0
	var gi := MultiMeshInstance3D.new()
	gi.multimesh = glow_mm
	var gsh := Shader.new()
	gsh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
varying float h;
varying float ph;
varying float fd;
void vertex() {
	h = VERTEX.y;
	ph = COLOR.a * 40.0;
	VERTEX.x += sin(TIME * 0.8 + ph) * 0.08 * h * h;
	VERTEX.z += cos(TIME * 0.7 + ph) * 0.08 * h * h;
	fd = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}
void fragment() {
	float pulse = 0.55 + 0.45 * sin(TIME * 1.3 + ph);
	vec3 c = COLOR.rgb * (0.35 + 1.4 * smoothstep(0.35, 0.9, h) * pulse);
	c *= 1.0 - smoothstep(25.0, 95.0, fd); // they fade into the dark (no fog: they glow through it)
	ALBEDO = c;
}"""
	var gm := ShaderMaterial.new()
	gm.shader = gsh
	gi.material_override = gm
	gi.extra_cull_margin = 16384
	add_child(gi)

const CLAM_COLS := [Color("c9a9a6"), Color("b9b0c9"), Color("d8c7a5"), Color("a7b9b2"), Color("c7a3b8")]
const GLOW_COLS := [Color(.2, 1, .9), Color(.35, .6, 1), Color(.75, .4, 1), Color(.3, 1, .5), Color(1, .4, .8)]
## clams, pearls and glowing things on the sea floor, in 32 m cells around you. Each cell's contents
## are worked out once and kept (it was 800 terrain lookups every time you crossed a cell edge)
var cell_cache := {}
func _cell(cx: int, cz: int) -> Array:
	var key := Vector2i(cx, cz)
	if cell_cache.has(key): return cell_cache[key]
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = (cx * 73856093) ^ (cz * 19349663)
	for k in 10:
		var x := (cx + rng.randf()) * CC
		var z := (cz + rng.randf()) * CC
		var gy := G.ground_at(x, z)
		var d := -gy
		var roll := rng.randf()
		var yaw := rng.randf() * TAU
		var sc := .8 + rng.randf() * .7
		var cr := rng.randi() % 5
		if G.slope_at(x, z) > .9: continue
		if k < 4 and d > 3 and d < 900:
			out.append([0, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x, gy + .05, z)), CLAM_COLS[cr], "%d,%d,%d" % [cx, cz, k], roll < .08, Vector3(x, gy + .12, z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, .02) * sc])
		elif k >= 4 and d > 90:
			var col: Color = GLOW_COLS[cr]
			col.a = roll
			out.append([1, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc * (1.0 + minf(d / 2000, 1.5))), Vector3(x, gy - .05, z)), col])
	if cell_cache.size() > 4000: cell_cache.clear()
	cell_cache[key] = out
	return out

func _update_cells(P: Player) -> void:
	var c := Vector2i(floori(P.x / CC), floori(P.z / CC))
	if c == cell_c: return
	cell_c = c
	var ci := 0
	var gi := 0
	pearls.clear()
	var R := 4
	for i in range(-R, R + 1):
		for j in range(-R, R + 1):
			for e in _cell(c.x + i, c.y + j):
				if e[0] == 0:
					if absi(i) > 3 or absi(j) > 3 or ci >= clam_mm.instance_count: continue
					clam_mm.set_instance_transform(ci, e[1])
					clam_mm.set_instance_color(ci, e[2])
					ci += 1
					if e[4] and not G.S.pearls.has(e[3]): pearls.append({"id": e[3], "p": e[5]})
				elif gi < glow_mm.instance_count:
					glow_mm.set_instance_transform(gi, e[1])
					glow_mm.set_instance_color(gi, e[2])
					gi += 1
	clam_mm.visible_instance_count = ci
	glow_mm.visible_instance_count = gi
	_sync_pearls()

func _sync_pearls() -> void:
	var n := mini(pearls.size(), pearl_mm.instance_count)
	for i in n: pearl_mm.set_instance_transform(i, Transform3D(Basis(), pearls[i].p))
	pearl_mm.visible_instance_count = n

func _update_pearls(P: Player) -> void:
	for i in range(pearls.size() - 1, -1, -1):
		var p: Vector3 = pearls[i].p
		if Vector3(P.x - p.x, P.y + .6 - p.y, P.z - p.z).length() < 1.5:
			G.S.pearls.append(pearls[i].id)
			G.earn_gems(1, "pearls", "pearl:%s" % str(pearls[i].id))
			G.sfx.coin()
			G.popup("A pearl! +1 gem")
			for q in 16: G.fx.emit(p, Vector3((randf() - .5) * 2, 1.5 + randf() * 2, (randf() - .5) * 2), .8, .12, [1, .9, .95], -4, 1)
			pearls.remove_at(i)
			_sync_pearls()

# ---------------------------------------------------------------- plankton: tiny glowing motes drifting around you
var plank_mat: ShaderMaterial
var plank_k := 0.0
func _build_plankton() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(.12, .12)
	mm.mesh = q
	mm.instance_count = 600
	for i in 600:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.extra_cull_margin = 16384
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 cam_pos;
uniform float amount = 0.0;
uniform float surface = 0.0;
varying float a;
varying vec3 tint;
void vertex() {
	vec4 cd = INSTANCE_CUSTOM;
	float B = 44.0;
	vec3 drift = vec3(sin(TIME * 0.11 + cd.w * 9.0), sin(TIME * 0.07 + cd.x * 7.0) * 0.6, cos(TIME * 0.09 + cd.y * 5.0)) * 2.0;
	vec3 wp = cam_pos + (fract((cd.xyz * B - cam_pos + drift) / B) - 0.5) * B;
	float d = length(wp - cam_pos);
	float tw = 0.5 + 0.5 * sin(TIME * (1.0 + cd.w * 2.0) + cd.x * 30.0);
	a = amount * (1.0 - smoothstep(10.0, 22.0, d)) * smoothstep(0.5, 2.5, d) * tw * step(wp.y, surface - 0.3);
	tint = mix(vec3(0.2, 1.0, 0.85), vec3(0.4, 0.6, 1.0), cd.z);
	vec3 right = vec3(INV_VIEW_MATRIX[0].xyz), up = vec3(INV_VIEW_MATRIX[1].xyz);
	vec3 world = wp + (right * VERTEX.x + up * VERTEX.y) * (0.6 + cd.w);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint * a * pow(max(1.0 - r, 0.0), 2.0) * 1.6;
}"""
	plank_mat = ShaderMaterial.new()
	plank_mat.shader = sh
	mi.material_override = plank_mat
	add_child(mi)

func _update_plankton(dt: float) -> void:
	var cam: Camera3D = G.main.cam
	var cp := cam.global_position
	var w := G.surface_at(cp.x, cp.z)
	var surf: float = w[0] if w.size() else -1e9
	var depth := surf - cp.y
	var want := 0.0
	if depth > 0: want = clampf(maxf(G.night, (depth - 30) / 120), 0, 1)
	plank_k = G.damp(plank_k, want, 1.5, dt)
	plank_mat.set_shader_parameter("cam_pos", cp)
	plank_mat.set_shader_parameter("amount", plank_k)
	plank_mat.set_shader_parameter("surface", surf)

# ---------------------------------------------------------------- sea turtles
var turtles: Array = []
func _build_turtles() -> void:
	var shell := _mat(Color("5f6e3a"), .7)
	var skin := _mat(Color("8fa572"), .8)
	var belly := _mat(Color("d9cf9a"), .8)
	for i in 5:
		var g := Node3D.new()
		var body := Node3D.new()
		g.add_child(body)
		_ball(body, .5, Vector3(0, .1, 0), shell, Vector3(1, .42, 1.25))
		for k in 6: _ball(body, .14, Vector3((k % 2 - .5) * .35, .28, -.35 + (k / 2) * .35), _mat(Color("4d5a2f"), .7), Vector3(1, .3, 1))
		_ball(body, .45, Vector3(0, .0, 0), belly, Vector3(1, .25, 1.15))
		var head := Node3D.new()
		head.position = Vector3(0, .05, .7)
		body.add_child(head)
		_ball(head, .17, Vector3(0, 0, .08), skin, Vector3(1, .85, 1.3))
		for s in [-1, 1]: _ball(head, .03, Vector3(s * .1, .05, .18), _mat(Color("15181e")))
		var fl := []
		for s in [-1, 1]:
			for fwd in [1, -1]:
				var f := Node3D.new()
				f.position = Vector3(s * .45, 0, .3 * fwd)
				body.add_child(f)
				var fm := _ball(f, .3 if fwd > 0 else .18, Vector3(s * .25, 0, -.05), skin, Vector3(1, .12, .45))
				fm.rotation.y = s * (.4 if fwd > 0 else .9)
				fl.append([f, s, fwd])
		g.visible = false
		add_child(g)
		turtles.append({"node": g, "body": body, "flip": fl, "on": false, "x": 0.0, "y": 0.0, "z": 0.0, "h": 0.0, "v": 1.2, "ph": randf() * 9, "scare": 0.0})

func _update_turtles(dt: float, P: Player) -> void:
	var ws := G.surface_at(P.x, P.z)
	var pdeep: float = ws[0] - P.y if ws.size() else -1.0
	var t := G.time
	for tt in turtles:
		if not tt.on:
			if pdeep > 2 and -G.ground_at(P.x, P.z) < 500 and randf() < dt * .15:
				var a := randf() * TAU
				var r := 22 + randf() * 25
				var x: float = P.x + cos(a) * r
				var z: float = P.z + sin(a) * r
				var w := G.surface_at(x, z)
				var g := G.ground_at(x, z)
				if w.is_empty() or w[0] - g < 3: continue
				tt.x = x; tt.z = z
				tt.y = clampf(P.y + randf_range(-6, 6), g + 1, w[0] - 1)
				tt.h = randf() * TAU
				tt.on = true
				tt.node.visible = true
			continue
		var dx: float = tt.x - P.x
		var dz: float = tt.z - P.z
		var dy: float = tt.y - P.y
		var d := Vector3(dx, dy, dz).length()
		if d > 95:
			tt.on = false
			tt.node.visible = false
			continue
		# spooked by the robot: turn tail and paddle away fast
		if d < 7 and P.swim: tt.scare = 2.5
		tt.scare = maxf(0, tt.scare - dt)
		var sp: float = tt.v * (3.2 if tt.scare > 0 else 1.0)
		if tt.scare > 0: tt.h = G.ang_lerp(tt.h, atan2(dx, dz), 1 - exp(-4 * dt))
		else: tt.h += sin(t * .2 + tt.ph) * .3 * dt
		var nx: float = tt.x + sin(tt.h) * sp * dt
		var nz: float = tt.z + cos(tt.h) * sp * dt
		var w := G.surface_at(nx, nz)
		var g := G.ground_at(nx, nz)
		if w.is_empty() or w[0] - g < 2.5: tt.h += PI * .7
		else:
			tt.x = nx; tt.z = nz
			tt.y = clampf(tt.y + sin(t * .4 + tt.ph) * dt * .4 + (.6 * dt if tt.scare > 0 and dy >= 0 else 0.0), g + .8, w[0] - .8)
		tt.node.position = Vector3(tt.x, tt.y, tt.z)
		tt.node.rotation = Vector3(sin(t * .7 + tt.ph) * .08, tt.h, sin(t * .5 + tt.ph) * .06)
		var fr := (5.0 if tt.scare > 0 else 2.2)
		for f in tt.flip:
			f[0].rotation = Vector3(0, sin(t * fr + tt.ph) * .5 * f[2], sin(t * fr + tt.ph + (0.0 if f[2] > 0 else 1.5)) * .6 * f[1])
