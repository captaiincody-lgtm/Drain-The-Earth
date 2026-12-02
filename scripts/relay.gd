class_name Relay
extends Node3D
## The Relay Funnel (a Depot upgrade): a wheeled hopper with a big funnel on top, hosed back to the
## depot. You still carry the water: pour your tank into its funnel (E) and the hose pumps it home
## while you go back for more. Drag it where you want it: stand at its handle with an empty tank and
## hold E, then walk; let go to set it down. It only goes as far as its hose (Longer Hose upgrades),
## and its hose pump (Hose Pump upgrades) decides how fast the hopper empties into the depot.
## There is no intake on it: it can't drink the sea by itself.

const LEN := [40.0, 90.0, 180.0, 350.0, 700.0, 1400.0, 2800.0]
const FLOW := [.25, .5, 1.0, 2.0, 4.0, 8.0] # hopper → depot, in tanks-full per second
var cart: Node3D
var hopper_water: MeshInstance3D
var wheels: Array = []
var hose: MeshInstance3D
var hose_mat: StandardMaterial3D
var held := false
var _hose_key := ""
var _hose_t := 0.0
var _flow_pop := 0.0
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
func hopper_cap() -> float: return maxf(G.cap() * 3.0, 3.0)
func flow_rate() -> float: return G.cap() * FLOW[clampi(int(G.S.get("relayPump", 0)), 0, FLOW.size() - 1)]
func anchor() -> Vector2:
	var dp: Vector2 = G.depot.dump_point()
	return Vector2(dp.x - 2.5, dp.y - 1.5)
func pos() -> Vector2:
	var p: Array = G.S.get("relayPos", [])
	if p.size() == 2: return Vector2(float(p[0]), float(p[1]))
	var a := anchor()
	return Vector2(a.x - 3, a.y - 4)
func handle() -> Vector2:
	return pos() + Vector2(sin(cart.rotation.y), cos(cart.rotation.y)) * 1.35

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
	var red := _m(Color("e8463c"), .45)
	var steel := _m(Color("aeb8c2"), .3, .8)
	var dark := _m(Color("2b3038"), .8)
	var white := _m(Color("f5f4ef"), .5)
	# chassis and wheels
	var bm := BoxMesh.new(); bm.size = Vector3(1.5, .14, 2.0)
	_part(bm, dark, Vector3(0, .55, 0), cart)
	for s in [-1, 1]:
		var w := _part(_cyl(.42, .42, .16), dark, Vector3(s * .86, .42, 0), cart, Vector3(0, 0, PI / 2))
		_part(_cyl(.18, .18, .18), steel, Vector3(s * .87, .42, 0), cart, Vector3(0, 0, PI / 2))
		wheels.append(w)
	# the hopper tank (see-through window shows how full it is) and its huge funnel
	_part(_cyl(.62, .62, 1.1), red, Vector3(0, 1.18, 0), cart)
	hopper_water = _part(_cyl(.6, .6, 1.0), _m(Color(.2, .6, .95, .9), .1), Vector3(0, .7, 0), cart)
	(hopper_water.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_part(_cyl(1.15, .3, .9, 24), steel, Vector3(0, 2.15, 0), cart) # the funnel: wide and obvious
	_part(_cyl(1.18, 1.18, .08, 24), red, Vector3(0, 2.6, 0), cart)
	# a sign on the funnel: POUR HERE ↓
	var l := Label3D.new()
	l.text = "POUR HERE ↓"
	l.font = G.ui_fonts.baloo800 if G.ui_fonts else null
	l.font_size = 48
	l.pixel_size = .006
	l.outline_size = 10
	l.modulate = Color("ffd23c")
	l.outline_modulate = Color(.1, .1, .15)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = Vector3(0, 3.15, 0)
	cart.add_child(l)
	# the hose reel on the back, and the handle at the front
	_part(_cyl(.4, .4, .5), _m(Color("ffb21e"), .6), Vector3(0, 1.0, -.95), cart, Vector3(0, 0, PI / 2))
	_part(_cyl(.18, .18, .56), dark, Vector3(0, 1.0, -.95), cart, Vector3(0, 0, PI / 2))
	for s in [-1, 1]:
		var hb := BoxMesh.new(); hb.size = Vector3(.06, .06, .8)
		_part(hb, steel, Vector3(s * .45, .95, 1.25), cart, Vector3(-.5, 0, 0))
	var grip := BoxMesh.new(); grip.size = Vector3(1.0, .08, .08)
	_part(grip, white, Vector3(0, 1.16, 1.6), cart)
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
	# the hopper empties down the hose into the depot
	var buf := float(S.get("relayBuf", 0.0))
	if buf > 0:
		var a := minf(buf, flow_rate() * dt)
		buf -= a
		if buf < 1e-9: buf = 0.0
		G.credit(a)
		_flow_pop += a
		if buf <= 0 and _flow_pop > 0:
			G.depot.money_pop(_flow_pop * G.coin_mult())
			_flow_pop = 0.0
		if randf() < dt * 10: # water rushing into the depot from the hose
			var dp: Vector2 = G.depot.dump_point()
			G.fx.emit(Vector3(anchor().x, G.depot.depot_y + 1.2, anchor().y), Vector3((dp.x - anchor().x) * 1.5, 2, (dp.y - anchor().y) * 1.5), .5, .16, Fx.WATER, -12)
	S.relayBuf = buf
	hopper_water.scale.y = maxf(.01, buf / hopper_cap())
	hopper_water.position.y = .7 + .5 * hopper_water.scale.y - .5
	# lay the hose (only when the cart has moved, and not every frame)
	_hose_t -= dt
	var key := str(roundi(cart.position.x)) + "," + str(roundi(cart.position.z)) + "," + str(G.depot.stage_i)
	if key != _hose_key and _hose_t <= 0:
		_hose_key = key
		_hose_t = .25
		_lay_hose()

func _lay_hose() -> void:
	var a := anchor()
	var b := Vector2(cart.position.x, cart.position.z) + Vector2(-sin(cart.rotation.y), -cos(cart.rotation.y)) * .95
	var n := clampi(roundi(a.distance_to(b) / 3.0), 2, 900)
	var pts := PackedVector3Array()
	pts.append(Vector3(a.x, G.depot.depot_y + 1.2, a.y))
	for q in range(1, n + 1):
		var p := a.lerp(b, float(q) / n)
		var y := G.floor_at(p.x, p.y, G.ground_at(p.x, p.y) + 1.5) + .12
		if q == n: y = cart.position.y + 1.0
		pts.append(Vector3(p.x, y, p.y))
	hose.mesh = G.depot._tube(pts, .09, 6)

## pour your tank into the funnel (E beside it): what doesn't fit waits in your tank
func near_funnel(P) -> bool:
	if not owned() or held: return false
	return Vector2(P.x - cart.position.x, P.z - cart.position.z).length() < 2.6 and absf(P.y - cart.position.y) < 2.5

func pour(P) -> float:
	var S: Dictionary = G.S
	var room := hopper_cap() - float(S.get("relayBuf", 0.0))
	var a := minf(float(S.carry), room)
	if a <= 0:
		G.say("The relay's hopper is full: give it a moment to pump it home (Hose Pump upgrades make it quicker).", 3)
		return 0.0
	S.carry = float(S.carry) - a
	S.relayBuf = float(S.get("relayBuf", 0.0)) + a
	G.sfx.play_at("pour", .8, 1.1)
	var top := cart.position + Vector3(0, 2.7, 0)
	for q in 30: G.fx.emit(Vector3(P.x, P.y + 1.4, P.z), (top - Vector3(P.x, P.y + 1.4, P.z)) / .45 + Vector3((randf() - .5) * .6, 2.2, (randf() - .5) * .6), .45, .16, Fx.WATER, -10)
	G.popup("Poured %s into the relay funnel" % G.vol(a))
	return a
