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
