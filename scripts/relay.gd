class_name Relay
extends Node3D
## The Drain Cart (a Depot upgrade): a steel drain grate on a wheeled skid, hosed back to the depot.
## Step onto its grate with water in your tank and the tank drains through it, down the hose and into
## the depot, with no button to press. Its pump (Hose Pump upgrades) sets how fast that goes, and the
## hose (Longer Hose upgrades) how far from the depot you can park it. Drag it where you want it: stand
## at its handle with an empty tank and hold E, then walk; let go to set it down. It can't drink the sea
## by itself: you still fetch the water, it just saves you the walk home.

const LEN := [40.0, 90.0, 180.0, 350.0, 700.0, 1400.0, 2800.0]
const FLOW := [.3, .6, 1.2, 2.5, 5.0, 10.0] # tanks-full a second, through the grate and down the hose
var cart: Node3D
var swirl: MeshInstance3D
var wheels: Array = []
var hose: MeshInstance3D
var hose_mat: StandardMaterial3D
var held := false
var draining := false # (set by the player while their tank empties through the grate)
var _hose_key := ""
var _hose_t := 0.0
var _said_far := 0.0
var roll := 0.0

func _ready() -> void:
	G.relay = self
	hose_mat = StandardMaterial3D.new()
	hose_mat.albedo_color = Color("ffb21e") # a bright yellow lay-flat hose
	hose_mat.roughness = .6
	_build()

func owned() -> bool: return int(G.S.get("relay", 0)) > 0
func max_len() -> float: return LEN[clampi(int(G.S.get("relayLen", 0)), 0, LEN.size() - 1)]
func flow() -> float: return FLOW[clampi(int(G.S.get("relayPump", 0)), 0, FLOW.size() - 1)]
func flow_rate() -> float: return G.cap() * flow() # (liters a second for your tank)
func tank_secs() -> float: return 1.0 / flow() # how long a full tank takes to drain
func anchor() -> Vector2:
	var dp: Vector2 = G.depot.dump_point()
	return Vector2(dp.x - 2.5, dp.y - 1.5)
func pos() -> Vector2:
	var p: Array = G.S.get("relayPos", [])
	if p.size() == 2: return Vector2(float(p[0]), float(p[1]))
	var a := anchor()
	return Vector2(a.x - 3, a.y - 4)
func handle() -> Vector2:
	return pos() + Vector2(sin(cart.rotation.y), cos(cart.rotation.y)) * 1.6

## how far the hose runs from the depot to here (a straight run, the way it's laid)
func hose_dist(p: Vector2) -> float: return p.distance_to(anchor())

func _m(c: Color, rough := .6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _part(mesh: Mesh, mat: Material, p: Vector3, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _cyl(rt: float, rb: float, h: float, seg := 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = seg
	return c

func _build() -> void:
	cart = Node3D.new()
	add_child(cart)
	# the cart (a Blender model: tools/blender/build_props.py), on four small wheels that spin
	var body := Assets.instance("drain_cart")
	cart.add_child(body)
	for sx in [-1, 1]:
		for sz in [-.62, .62]:
			var w := Assets.instance("cart_wheel")
			w.scale = Vector3.ONE * .45
			w.position = Vector3(sx * 1.06, .19, sz)
			cart.add_child(w)
			wheels.append(w)
	# water swirling in the sump under the bars (shown while it drains)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(.15, .55, .85, .85)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = .05
	var q := PlaneMesh.new()
	q.size = Vector2(1.6, 1.5)
	swirl = MeshInstance3D.new()
	swirl.mesh = q
	swirl.material_override = sm
	swirl.position.y = .1
	swirl.visible = false
	cart.add_child(swirl)
	var l := Label3D.new()
	l.text = "DRAIN ↓"
	l.font = G.ui_fonts.baloo800 if G.ui_fonts else null
	l.font_size = 48
	l.pixel_size = .006
	l.outline_size = 10
	l.modulate = Color("ffd23c")
	l.outline_modulate = Color(.1, .1, .15)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = Vector3(0, 1.55, -1.2)
	cart.add_child(l)
	hose = MeshInstance3D.new()
	hose.material_override = hose_mat
	hose.extra_cull_margin = 16384
	add_child(hose)
	cart.visible = false
	hose.visible = false

func _place() -> void:
	var p := pos()
	var gy := G.floor_at(p.x, p.y, G.ground_at(p.x, p.y) + 3)
	cart.position = Vector3(p.x, gy, p.y)
	var g := G.grad_at(p.x, p.y)
	cart.rotation.x = clampf(-g.y * .4, -.3, .3) * 0.0

func update(dt: float, P) -> void:
	var on := owned()
	cart.visible = on
	hose.visible = on
	if not on: return
	var S: Dictionary = G.S
	# grab / drag / let go (hold E at the handle with an empty tank)
	var at_handle := Vector2(P.x - handle().x, P.z - handle().y).length() < 1.8 and absf(P.y - cart.position.y) < 2.0
	var keyE: bool = G.key(KEY_E) and not G.menu_open
	if not held and keyE and at_handle and float(S.carry) <= 0 and not P.swim and P.onG:
		held = true
		G.sfx.play("grab")
	if held and (not keyE or P.swim):
		held = false
		G.sfx.play("land_0")
		G.main.save()
	if held:
		var want := Vector2(P.x, P.z) - Vector2(sin(P.face), cos(P.face)) * 1.6
		var d := hose_dist(want)
		if d > max_len():
			want = anchor() + (want - anchor()).normalized() * max_len()
			_said_far -= dt
			if _said_far <= 0:
				_said_far = 4.0
				G.say("The hose won't reach any further (%d m). Longer Hose in the Workshop's Depot tab." % int(max_len()), 3)
			# the hose tugs you back
			var back := Vector2(P.x, P.z) - want
			if back.length() > 1.8:
				var b2 := want + back.normalized() * 1.8
				P.x = b2.x; P.z = b2.y
		var cur := pos()
		var mv := want - cur
		S.relayPos = [want.x, want.y]
		if mv.length() > .01:
			cart.rotation.y = G.ang_lerp(cart.rotation.y, atan2(Vector2(P.x, P.z).x - want.x, Vector2(P.x, P.z).y - want.y), 1 - exp(-10 * dt))
			roll += mv.length() / .42
	_place()
	for w in wheels: w.rotation.x = roll
	# (water left in the old Relay Funnel's hopper goes home)
	var buf := float(S.get("relayBuf", 0.0))
	if buf > 0:
		G.depot.money_pop(G.credit(buf))
		S.relayBuf = 0.0
	swirl.visible = draining
	if draining: swirl.rotation.y += dt * 6
	# lay the hose (only when the cart has moved, and not every frame)
	_hose_t -= dt
	var key := str(roundi(cart.position.x)) + "," + str(roundi(cart.position.z)) + "," + str(G.depot.stage_i)
	if key != _hose_key and _hose_t <= 0:
		_hose_key = key
		_hose_t = .25
		_lay_hose()

func _lay_hose() -> void:
	var a := anchor()
	var b := Vector2(cart.position.x, cart.position.z) + Vector2(-sin(cart.rotation.y), -cos(cart.rotation.y)) * 1.5
	var n := clampi(roundi(a.distance_to(b) / 3.0), 2, 900)
	var pts := PackedVector3Array()
	pts.append(Vector3(a.x, G.depot.depot_y + 1.2, a.y))
	for q in range(1, n + 1):
		var p := a.lerp(b, float(q) / n)
		var y := G.floor_at(p.x, p.y, G.ground_at(p.x, p.y) + 1.5) + .12
		if q == n: y = cart.position.y + .62
		pts.append(Vector3(p.x, y, p.y))
	hose.mesh = G.depot._tube(pts, .09, 6)

## are you standing on the grate? (the skid is 1.9 × 2 m; a little slack round it)
func on_grate(P) -> bool:
	if not owned() or held: return false
	var d := Vector2(P.x - cart.position.x, P.z - cart.position.z)
	var a := -cart.rotation.y
	var lx := d.x * cos(a) - d.y * sin(a)
	var lz := d.x * sin(a) + d.y * cos(a)
	return absf(lx) < 1.15 and absf(lz) < 1.15 and absf(P.y - cart.position.y) < 1.0

## water spiralling down through the bars
func drain_fx(dt: float) -> void:
	var c := cart.position
	for q in 3:
		if randf() > dt * 60: continue
		var a := randf() * TAU
		var r := .2 + randf() * .6
		G.fx.emit(Vector3(c.x + cos(a) * r, c.y + .45, c.z + sin(a) * r), Vector3(-sin(a) * 2.2 - cos(a) * 1.2, -2.5, cos(a) * 2.2 - sin(a) * 1.2), .35, .13, Fx.WATER if q else Fx.FOAM, -4, 1)
	if randf() < dt * 8: # and rushing out of the hose into the depot
		var dp: Vector2 = G.depot.dump_point()
		var an := anchor()
		G.fx.emit(Vector3(an.x, G.depot.depot_y + 1.2, an.y), Vector3((dp.x - an.x) * 1.5, 2, (dp.y - an.y) * 1.5), .5, .16, Fx.WATER, -12)
