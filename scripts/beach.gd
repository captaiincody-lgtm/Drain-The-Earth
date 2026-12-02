class_name Beach
extends Node3D
## Four beach chairs in front of the shack (with a couple of umbrellas). Walk up and press E to lie
## back with a drink: a glass with a straw, a coloured drink and a tiny paper umbrella, sipped now
## and then. Move, jump or press E again to get up.

var chairs: Array = [] # {x, z, y, face}
var drink: Node3D
var drink_liquid: StandardMaterial3D
var drink_umb: StandardMaterial3D
var sip_t := 0.0
var sip := 0.0
const DRINKS := [Color("ff7a3c"), Color("ff4f8b"), Color("3fd0ff"), Color("8dff6a"), Color("ffd23c"), Color("b06bff")]
const FABRIC := [[Color("ff6f61"), Color("fff4e0")], [Color("2aa3e6"), Color("fff4e0")], [Color("ffcf3a"), Color("fff4e0")], [Color("3ccf91"), Color("fff4e0")]]

func _ready() -> void:
	G.beach = self
	var spots := [-27.0, -23.0, -13.0, -9.0]
	for i in spots.size():
		var x: float = spots[i]
		var z := G.EZ(43)
		# walk inland until the sand is dry and fairly flat
		for k in 20:
			if G.ground_at(x, z) > .5 and G.slope_at(x, z) < .3: break
			z += 1
		var gy := G.ground_at(x, z)
		var c := {"x": x, "z": z, "y": gy, "face": PI}
		chairs.append(c)
		_chair(c, FABRIC[i])
		G.add_col({"x": x, "z": z + .35, "r": .45, "y0": gy, "top": gy + .45}, G.col_static)
	_umbrella(Vector3(-25, 0, chairs[0].z + .6), Color("ff6f61"))
	_umbrella(Vector3(-11, 0, chairs[2].z + .6), Color("2aa3e6"))
	_build_drink()
	_boardwalk_colliders()

# ---------------------------------------------------------------- the boardwalk
## Each plank is solid now (you walk on it, not through it). As the depot grows, the boardwalk
## grows with it: rope posts, then lanterns, then a proper deck with rails, then string lights,
## planters and benches.
var planks: Array = [] # Transform3D of each plank
var deck_lv := -1
var deck: Node3D
func _boardwalk_colliders() -> void:
	if G.boardwalk == null: return
	var mm := G.boardwalk.multimesh
	for i in mm.instance_count:
		var xf := mm.get_instance_transform(i)
		planks.append(xf)
		var o := xf.origin
		G.add_col({"x": o.x, "z": o.z, "hx": 1.6, "hz": .33, "y0": o.y - .6, "top": o.y + .12, "board": true}, G.col_static)

func _process(_dt: float) -> void:
	if planks.is_empty(): return
	var si: int = G.stage_idx()
	var lv := 0
	for th in [2, 4, 6, 8]:
		if si >= th: lv += 1
	if lv != deck_lv: _build_deck(lv, deck_lv >= 0)

func _build_deck(lv: int, announce: bool) -> void:
	deck_lv = lv
	if deck: deck.queue_free()
	deck = Node3D.new()
	add_child(deck)
	G.col_deck = {}
	var wood := Color("b07a48")
	var dark := Color("6e4a2c")
	var n := planks.size()
	var p0: Vector3 = planks[0].origin
	var p1: Vector3 = planks[n - 1].origin
	G.boardwalk.visible = lv < 3
	if lv >= 3:
		# a proper deck: wider, stained boards on joists
		for i in n:
			var o: Vector3 = planks[i].origin
			var nb: Vector3 = planks[mini(i + 1, n - 1)].origin
			var tilt := atan2(nb.y - o.y, nb.z - o.z) if i < n - 1 else 0.0
			var pl := MeshInstance3D.new() # (the Blender plank, stretched to the deck's width)
			pl.mesh = Assets.mesh("plank", false)
			pl.material_override = Assets.material("wood_light" if i % 2 == 0 else "wood")
			pl.position = o + Vector3(0, .02, 0)
			pl.rotation = Vector3(-tilt, 0, 0)
			pl.scale = Vector3(4.2 / 3.12, .1 / .12, .6 / .46)
			deck.add_child(pl)
			G.add_col({"x": o.x, "z": o.z, "hx": 2.1, "hz": .33, "y0": o.y - .6, "top": o.y + .12, "board": true}, G.col_deck)
		for sx in [-1.9, 0.0, 1.9]:
			for i in range(0, n - 1, 1):
				var a: Vector3 = planks[i].origin
				var b: Vector3 = planks[i + 1].origin
				var mid := (a + b) / 2
				var ln := a.distance_to(b)
				_box(deck, Vector3(.12, .18, ln + .05), mid + Vector3(sx, -.08, 0), dark, Vector3(-atan2(b.y - a.y, b.z - a.z), 0, 0))
	if lv >= 1:
		var half := 2.15 if lv >= 3 else 1.75
		var posts: Array = []
		for i in range(0, n, 4):
			var o: Vector3 = planks[i].origin
			for s in [-1, 1]:
				var px = o.x + s * half
				var gy := minf(o.y, G.ground_at(px, o.z))
				var h := (o.y + 1.05) - gy
				_box(deck, Vector3(.14, h, .14), Vector3(px, gy + h / 2, o.z), dark)
				G.add_col({"x": px, "z": o.z, "r": .12, "y0": gy, "top": o.y + 1.05}, G.col_deck)
				posts.append([s, Vector3(px, o.y + 1.05, o.z), i])
		# rope between the posts (and, from level 3, a wooden top rail)
		for s in [-1, 1]:
			var ps := posts.filter(func(q): return q[0] == s)
			for k in ps.size() - 1:
				if k % 3 == 1: continue # a gap now and then, so you can step on and off from the sand
				var a: Vector3 = ps[k][1]
				var b: Vector3 = ps[k + 1][1]
				var mid := (a + b) / 2
				var ln := a.distance_to(b)
				var rot := Vector3(-atan2(b.y - a.y, b.z - a.z), 0, 0)
				# the rail is solid: a thin wall between the posts
				G.add_col({"x": mid.x, "z": mid.z, "hx": .09, "hz": absf(b.z - a.z) / 2, "y0": minf(a.y, b.y) - 1.2, "top": maxf(a.y, b.y)}, G.col_deck)
				if lv >= 3:
					_box(deck, Vector3(.12, .08, ln), mid + Vector3(0, .04, 0), wood, rot)
					_box(deck, Vector3(.06, .06, ln), mid + Vector3(0, -.45, 0), wood, rot)
				else:
					var sag := mid + Vector3(0, -.12, 0)
					_rope(a + Vector3(0, -.08, 0), sag)
					_rope(sag, b + Vector3(0, -.08, 0))
		if lv >= 2: # lanterns on every other post
			for k in posts.size():
				if k % 4 != 0: continue
				var q: Vector3 = posts[k][1]
				_lantern(q + Vector3(0, .22, 0))
		if lv >= 4: # string lights along both sides, planters and benches
			for s in [-1, 1]:
				var ps := posts.filter(func(q): return q[0] == s)
				for k in ps.size() - 1:
					if k % 3 == 1: continue
					var a: Vector3 = ps[k][1] + Vector3(0, .5, 0)
					var b: Vector3 = ps[k + 1][1] + Vector3(0, .5, 0)
					for j in 6:
						var u := (j + .5) / 6.0
						var p := a.lerp(b, u) + Vector3(0, -sin(u * PI) * .3, 0)
						var bulb := MeshInstance3D.new()
						var sm := SphereMesh.new()
						sm.radius = .05; sm.height = .1; sm.radial_segments = 6; sm.rings = 3
						bulb.mesh = sm
						var m := StandardMaterial3D.new()
						var c: Color = [Color("ffcf6a"), Color("ff7a9c"), Color("7ad8ff"), Color("9dff8a")][(j + k) % 4]
						m.albedo_color = c
						m.emission_enabled = true
						m.emission = c
						m.emission_energy_multiplier = 2.0
						bulb.material_override = m
						bulb.position = p
						bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						deck.add_child(bulb)
			for i in range(6, n - 4, 10):
				var o: Vector3 = planks[i].origin
				var s := 1 if (i / 10) % 2 == 0 else -1
				# a planter with a little palm
				_box(deck, Vector3(.6, .5, .6), o + Vector3(s * 1.7, .35, 0), dark)
				G.add_col({"x": o.x + s * 1.7, "z": o.z, "hx": .3, "hz": .3, "y0": o.y - .5, "top": o.y + .6}, G.col_deck)
				var leaf := MeshInstance3D.new()
				var lm := SphereMesh.new()
				lm.radius = .35; lm.height = .5
				leaf.mesh = lm
				var gm := StandardMaterial3D.new()
				gm.albedo_color = Color("3f9a4a")
				leaf.material_override = gm
				leaf.position = o + Vector3(s * 1.7, .9, 0)
				deck.add_child(leaf)
				# and a bench across from it
				_box(deck, Vector3(.45, .08, 1.4), o + Vector3(-s * 1.65, .55, 0), wood)
				G.add_col({"x": o.x - s * 1.7, "z": o.z, "hx": .25, "hz": .7, "y0": o.y - .5, "top": o.y + .6}, G.col_deck)
				_box(deck, Vector3(.08, .5, 1.4), o + Vector3(-s * 1.88, .85, 0), wood)
	if announce: G.say(["", "The boardwalk got rope rails!", "Lanterns along the boardwalk!", "The boardwalk is a proper deck now.", "String lights, planters and benches: the boardwalk is looking fancy."][lv], 5)

func _rope(a: Vector3, b: Vector3) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = .025; c.bottom_radius = .025; c.height = a.distance_to(b); c.radial_segments = 6; c.rings = 1
	m.mesh = c
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("c9b07a")
	m.material_override = mat
	deck.add_child(m)
	m.look_at_from_position((a + b) / 2, b, Vector3.UP if absf((b - a).normalized().y) < .99 else Vector3.RIGHT)
	m.rotate_object_local(Vector3.RIGHT, PI / 2)

func _lantern(p: Vector3) -> void:
	var g := Node3D.new()
	g.position = p
	deck.add_child(g)
	var cage := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(.22, .3, .22)
	cage.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("ffe2a0")
	m.emission_enabled = true
	m.emission = Color("ffb850")
	m.emission_energy_multiplier = 1.5
	cage.material_override = m
	g.add_child(cage)
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0; cm.bottom_radius = .18; cm.height = .14; cm.radial_segments = 4
	cap.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color("2b2b2b")
	cap.material_override = dm
	cap.position.y = .22
	g.add_child(cap)

func _box(parent: Node3D, size: Vector3, pos: Vector3, col: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = .8
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m

## a reclining lounge chair, back toward the shack, foot toward the sea
func _chair(c: Dictionary, fab: Array) -> void:
	var g := Node3D.new()
	g.position = Vector3(c.x, c.y, c.z)
	g.rotation.y = c.face + PI # local +z points toward the backrest
	add_child(g)
	var wood := Color("c08a55")
	for sx in [-.32, .32]:
		_box(g, Vector3(.05, .05, 1.3), Vector3(sx, .3, -.1), wood)
		for sz in [-.65, .35]: _box(g, Vector3(.05, .3, .05), Vector3(sx, .15, sz), wood)
	# the seat: striped fabric slats
	for i in 7:
		_box(g, Vector3(.62, .03, .17), Vector3(0, .33, -.7 + i * .18), fab[i % 2])
	# the backrest, tilted back
	var back := Node3D.new()
	back.position = Vector3(0, .34, .5)
	back.rotation.x = -1.0
	g.add_child(back)
	for i in 5: _box(back, Vector3(.62, .03, .17), Vector3(0, 0, .09 + i * .18), fab[i % 2])
	for sx in [-.32, .32]: _box(back, Vector3(.05, .05, .9), Vector3(sx, -.02, .45), wood)

func _umbrella(p: Vector3, col: Color) -> void:
	p.y = G.ground_at(p.x, p.z)
	var g := Node3D.new()
	g.position = p
	add_child(g)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = .035; pm.bottom_radius = .035; pm.height = 2.4
	pole.mesh = pm
	pole.position.y = 1.2
	g.add_child(pole)
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = .05; tm.bottom_radius = 1.6; tm.height = .5; tm.radial_segments = 12
	top.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	top.material_override = mat
	top.position.y = 2.35
	top.rotation.z = .12
	g.add_child(top)
	G.add_col({"x": p.x, "z": p.z, "r": .1, "y0": p.y, "top": p.y + 2.4}, G.col_static)

## the drink: a glass with a straw, a coloured drink and a tiny umbrella, held in his right hand
func _build_drink() -> void:
	drink = Node3D.new()
	var glass := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = .065; gm.bottom_radius = .05; gm.height = .17; gm.radial_segments = 12
	glass.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(.85, .95, 1.0, .35)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.roughness = .05
	glass.material_override = gmat
	drink.add_child(glass)
	var liq := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = .058; lm.bottom_radius = .045; lm.height = .12; lm.radial_segments = 12
	liq.mesh = lm
	drink_liquid = StandardMaterial3D.new()
	drink_liquid.albedo_color = DRINKS[0]
	drink_liquid.roughness = .2
	liq.material_override = drink_liquid
	liq.position.y = -.02
	drink.add_child(liq)
	var straw := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = .008; sm.bottom_radius = .008; sm.height = .26
	straw.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("ffffff")
	straw.material_override = smat
	straw.position = Vector3(.02, .1, 0)
	straw.rotation.z = -.3
	drink.add_child(straw)
	var stick := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = .004; stm.bottom_radius = .004; stm.height = .16
	stick.mesh = stm
	stick.position = Vector3(-.03, .12, .01)
	stick.rotation.z = .35
	drink.add_child(stick)
	var umb := MeshInstance3D.new()
	var um := CylinderMesh.new()
	um.top_radius = 0; um.bottom_radius = .06; um.height = .035; um.radial_segments = 8
	umb.mesh = um
	drink_umb = StandardMaterial3D.new()
	drink_umb.albedo_color = Color("ff4f8b")
	drink_umb.cull_mode = BaseMaterial3D.CULL_DISABLED
	umb.material_override = drink_umb
	umb.position = Vector3(-.058, .19, .01)
	umb.rotation.z = .35
	drink.add_child(umb)
	drink.visible = false
	for m in drink.find_children("*", "MeshInstance3D", true, false): (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func near_chair(P: Player):
	for c in chairs:
		if Vector2(P.x - c.x, P.z - c.z).length() < 1.6: return c
	return null

func sit(P: Player, c: Dictionary) -> void:
	P.relax = c
	if drink.get_parent(): drink.get_parent().remove_child(drink)
	G.robot.part("arms.1").add_child(drink)
	drink.position = Vector3(0, -.62, .06)
	drink.rotation = Vector3(-.3, 0, 0)
	drink_liquid.albedo_color = DRINKS[randi() % DRINKS.size()]
	drink_umb.albedo_color = DRINKS[randi() % DRINKS.size()].lightened(.2)
	drink.visible = true
	sip_t = 2.0
	G.sfx.play("click")
	G.say("Ahh. Press E (or move) to get up.", 3)

func stand(P: Player) -> void:
	P.relax = null
	drink.visible = false

## his pose while he lounges: lying back, the drink in his hand, a sip now and then
func pose(dt: float, P: Player) -> void:
	if P.relax == null: return
	var R: Robot = G.robot
	var c: Dictionary = P.relax
	R.position = Vector3(c.x + sin(c.face) * .25, c.y + .3, c.z + cos(c.face) * .25)
	R.rotation = Vector3(-.95, c.face, 0)
	sip_t -= dt
	if sip_t <= 0:
		sip_t = 5 + randf() * 6
		sip = 1.6
	sip = maxf(0, sip - dt)
	var lift := G.smooth(minf(1, minf(sip, 1.6 - sip) / .35)) if sip > 0 else 0.0
	var A1 := R.part("arms.1")
	A1.rotation = Vector3(lerpf(-.7, -2.05, lift), 0, lerpf(.15, .75, lift))
	var A0 := R.part("arms.0")
	A0.rotation = Vector3(-.2, 0, -.5) # the other arm flops out over the armrest
	if sip > .6 and sip < 1.0 and randf() < dt * 10:
		G.fx.emit(drink.global_position + Vector3(0, .15, 0), Vector3((randf() - .5) * .2, .5, (randf() - .5) * .2), .5, .05, [1, 1, 1], 0, 1)
