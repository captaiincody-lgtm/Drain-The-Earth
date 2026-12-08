class_name Atlantis
extends Node3D
## The sunken city of Atlantis, about 2,600 m down on a platform west of the island (G.ATLANTIS; the
## terrain bake levels the ground for it). Plato's plan: a domed palace on a low hill in the middle,
## ringed by a colonnade, then rings of houses inside two great ring walls, crossed by four avenues
## lit with crystal lamps and gated with arches; four temples, statues of the sea god, fallen
## columns. Mermaids live here: they swim their rounds of the city and chat if you come close.
## The lamps' glow carries a long way through the black water, so you can find it from afar.
## Finding it pays out once; each temple has a chest of treasure in front of it.
## Models: tools/blender/build_atlantis.py.

const WALLS := [250.0, 380.0]
const GLOW_SHADER := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, cull_disabled, shadows_disabled;
varying float a;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(wp - CAMERA_POSITION_WORLD);
	float s = max(1.0, d * 0.018) * length(MODEL_MATRIX[0].xyz);
	a = 1.0 - smoothstep(900.0, 1500.0, d);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2], vec4(wp, 1.0));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float g = pow(max(0.0, 1.0 - r), 2.2);
	ALBEDO = COLOR.rgb * g * a * 1.6;
}
"""
const LINES := ["Welcome to Atlantis, little diver!", "Mind the lamps: they're older than your island.", "We haven't had a visitor in ten thousand years!",
	"The palace? The king's away. Seaweed-picking.", "Is the sea really going down? Our gardens are getting sunburnt.", "Have you seen the treasure by the temples? Help yourself, we're not using it.",
	"Swim with me! No? Suit yourself.", "Your tin shell is very shiny. Is that the fashion up there?"]

var root: Node3D
var c0 := Vector3.ZERO # the city's centre on the ground
var avenues: Array = []
var lights: Array = []    # [position, colour] of everything that glows
var pool: Array = []      # OmniLights handed to the nearest lights
var mermaids: Array = []  # {n, R, h, w, ph, wob}
var speech: Label3D
var talk_cd := 0.0
var t_light := 0.0

func _ready() -> void:
	G.atlantis = self
	c0 = Vector3(G.ATLANTIS.x, G.ground_at(G.ATLANTIS.x, G.ATLANTIS.y), G.ATLANTIS.y)
	var a0 := .3
	for k in 4: avenues.append(a0 + k * PI / 2)
	_layout()

func _gy(x: float, z: float) -> float: return G.ground_at(x, z)
func _at(r: float, a: float) -> Vector2: return Vector2(c0.x + sin(a) * r, c0.z + cos(a) * r)
func _col(x: float, z: float, r: float, y0: float, h: float) -> void:
	G.add_col({"x": x, "z": z, "r": r, "y0": y0 - 4, "top": y0 + h, "atl": true}, G.col_static)

## where everything goes (decided once, from a fixed seed) and its colliders; the nodes come later
var plan := {} # model -> [Transform3D]
var singles: Array = [] # [model, Transform3D]
func _put(model: String, x: float, z: float, yaw: float, sc := 1.0, single := false) -> Transform3D:
	var tr := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x, _gy(x, z) - .2, z))
	if single: singles.append([model, tr])
	else:
		if not plan.has(model): plan[model] = []
		plan[model].append(tr)
	return tr

func _near_avenue(p: Vector2, w: float) -> bool:
	var d := p - Vector2(c0.x, c0.z)
	for a in avenues:
		var dir := Vector2(sin(a), cos(a))
		if d.dot(dir) > 0 and absf(d.x * dir.y - d.y * dir.x) < w: return true
	return false

func _layout() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3141
	# the palace on the hill, its crystal on the spire
	_put("atl_palace", c0.x, c0.z, avenues[0], 1.0, true)
	var py := _gy(c0.x, c0.z)
	_col(c0.x, c0.z, 27.0, py, 3.6)
	_col(c0.x, c0.z, 21.5, py, 18.0)
	lights.append([Vector3(c0.x, py + 45.5, c0.z), Color(1, .9, .6), 3.0])
	# the colonnade round the hilltop
	for k in 28:
		var a := k / 28.0 * TAU
		if _near_avenue(_at(62, a), 8): continue
		var p := _at(62, a)
		_put("atl_column", p.x, p.y, a)
		_col(p.x, p.y, 1.3, _gy(p.x, p.y), 13.0)
	# the ring walls, with gates (arches) where the avenues cross them
	for R in WALLS:
		var n := int(TAU * R / 12.0)
		for k in n:
			var a := (k + .5) / n * TAU
			var p := _at(R, a)
			if _near_avenue(p, 15): continue
			_put("atl_wall", p.x, p.y, a + PI / 2)
			for q in range(-2, 3):
				var w: float = a + q * 2.3 / R
				var cp := _at(R, w)
				_col(cp.x, cp.y, 1.25, _gy(cp.x, cp.y), 4.6)
		for a in avenues:
			var p := _at(R, a)
			_put("atl_arch", p.x, p.y, a, 1.0, true)
			for sx in [-1, 1]:
				var cp: Vector2 = p + Vector2(cos(a), -sin(a)) * 9.0 * sx
				_col(cp.x, cp.y, 2.5, _gy(cp.x, cp.y), 15.6)
			lights.append([Vector3(p.x, _gy(p.x, p.y) + 25.5, p.y), Color(1, .85, .45), 1.6])
	# the avenues' crystal lamps
	for a in avenues:
		var r := 48.0
		while r < 430:
			if absf(r - WALLS[0]) > 10 and absf(r - WALLS[1]) > 10:
				for sx in [-1, 1]:
					var p: Vector2 = _at(r, a) + Vector2(cos(a), -sin(a)) * 8.0 * sx
					_put("atl_lamp", p.x, p.y, a)
					_col(p.x, p.y, .55, _gy(p.x, p.y), 6.0)
					lights.append([Vector3(p.x, _gy(p.x, p.y) + 6.3, p.y), Color(.4, 1, .95), 1.0])
			r += 32.0
	# four temples, between the avenues, facing the palace; a chest of treasure on each one's doorstep
	var temples: Array = []
	for k in 4:
		var a: float = avenues[k] + PI / 4
		var p := _at(150, a)
		var yaw := a + PI
		_put("atl_temple", p.x, p.y, yaw, 1.0, true)
		temples.append(p)
		var ax := Vector2(sin(yaw), cos(yaw))
		for q in [-14.0, 0.0, 14.0]:
			var cp: Vector2 = p + ax * q
			_col(cp.x, cp.y, 13.5, _gy(cp.x, cp.y), 13.0)
		lights.append([Vector3(p.x, _gy(p.x, p.y) + 19.0, p.y), Color(1, .6, .9), 1.4])
		var chp := p + ax * 27.0
		if G.sea_extras: G.sea_extras._add(G.sea_extras.chests, {"id": 4000 + k, "x": chp.x, "y": _gy(chp.x, chp.y), "z": chp.y, "big": true, "rot": yaw})
	# the sea god, on each avenue between the colonnade and the temples
	for a in avenues:
		var p := _at(108, a)
		_put("atl_statue", p.x, p.y, a + PI, 1.0, true)
		_col(p.x, p.y, 4.4, _gy(p.x, p.y), 4.4)
	# the houses, filling the rings, and fallen columns among them
	var placed: Array = []
	for tries in 1400:
		if placed.size() >= 90: break
		var r := rng.randf_range(78, 425)
		var a := rng.randf() * TAU
		var p := _at(r, a)
		if _near_avenue(p, 20) or absf(r - WALLS[0]) < 12 or absf(r - WALLS[1]) < 12: continue
		var ok := true
		for t in temples:
			if p.distance_to(t) < 34: ok = false
		for q in placed:
			if p.distance_to(q) < 17: ok = false
		if not ok: continue
		placed.append(p)
		var kind := "atl_house_a" if rng.randf() < .6 else "atl_house_b"
		_put(kind, p.x, p.y, atan2(c0.x - p.x, c0.z - p.y) + rng.randf_range(-.3, .3), rng.randf_range(.85, 1.15))
		_col(p.x, p.y, 6.0 if kind == "atl_house_a" else 4.8, _gy(p.x, p.y), 7.0 if kind == "atl_house_a" else 9.6)
	for k in 34:
		var r := rng.randf_range(70, 420)
		var a := rng.randf() * TAU
		var p := _at(r, a)
		if _near_avenue(p, 10): continue
		var ok := true
		for q in placed:
			if p.distance_to(q) < 9: ok = false
		if not ok: continue
		var broken := rng.randf() < .7
		_put("atl_column_broken" if broken else "atl_column", p.x, p.y, rng.randf() * TAU)
		_col(p.x, p.y, 1.3, _gy(p.x, p.y), 6.5 if broken else 13.0)

## the nodes: built when you come near (and dropped when you leave)
func _build() -> void:
	root = Node3D.new()
	add_child(root)
	for model in plan:
		var trs: Array = plan[model]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Assets.mesh(model)
		mm.instance_count = trs.size()
		for i in trs.size(): mm.set_instance_transform(i, trs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.extra_cull_margin = 2000
		root.add_child(mi)
		Toon.node(mi)
	for s in singles:
		var mi := Assets.instance(s[0])
		mi.transform = s[1]
		root.add_child(mi)
		Toon.node(mi)
	# the crystals on the lamps, gates, temples and spire, and the glow round each one
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(.85, 1, 1)
	cmat.emission_enabled = true
	cmat.emission = Color(.5, 1, .95)
	cmat.emission_energy_multiplier = 3.0
	cmat.vertex_color_use_as_albedo = false
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.mesh = Assets.mesh("atl_crystal")
	cm.instance_count = lights.size()
	var gm := MultiMesh.new()
	gm.transform_format = MultiMesh.TRANSFORM_3D
	gm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	gm.mesh = q
	gm.instance_count = lights.size()
	for i in lights.size():
		var p: Vector3 = lights[i][0]
		var s: float = lights[i][2]
		cm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), p - Vector3(0, .3 * s, 0)))
		gm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 5.0 * s), p + Vector3(0, .5 * s, 0)))
		gm.set_instance_color(i, lights[i][1])
	var cmi := MultiMeshInstance3D.new()
	cmi.multimesh = cm
	cmi.material_override = cmat
	cmi.extra_cull_margin = 2000
	root.add_child(cmi)
	var sh := Shader.new()
	sh.code = GLOW_SHADER
	var glm := ShaderMaterial.new()
	glm.shader = sh
	var gmi := MultiMeshInstance3D.new()
	gmi.multimesh = gm
	gmi.material_override = glm
	gmi.extra_cull_margin = 4000
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(gmi)
	for k in 8:
		var L := OmniLight3D.new()
		L.omni_range = 22
		L.light_energy = 1.4
		L.shadow_enabled = false
		root.add_child(L)
		pool.append(L)
	var big := OmniLight3D.new()
	big.light_color = Color(1, .9, .65)
	big.omni_range = 90
	big.light_energy = 2.2
	big.position = lights[0][0]
	root.add_child(big)
	# the mermaids: each swims her own round of the city
	var rng := RandomNumberGenerator.new()
	rng.seed = 27
	for i in 16:
		var m := Mermaid.make(i)
		root.add_child(m)
		mermaids.append({"n": m, "R": rng.randf_range(35, 360), "h": rng.randf_range(4, 30), "w": rng.randf_range(.05, .14) * (1 if rng.randf() < .5 else -1), "ph": rng.randf() * TAU, "wob": rng.randf() * TAU, "prev": Vector3.INF})
	speech = Label3D.new()
	speech.font = G.ui_fonts.baloo800 if G.ui_fonts else null
	speech.font_size = 40
	speech.pixel_size = .01
	speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	speech.no_depth_test = true
	speech.outline_size = 16
	speech.outline_modulate = Color(0.05, .1, .2, .85)
	speech.visible = false
	root.add_child(speech)

func found() -> bool: return bool(G.S.get("atlFound", false))

func update(dt: float, P) -> void:
	var dxz := Vector2(G.wrap_d(c0.x - P.x), G.wrap_d(c0.z - P.z)).length()
	var want: bool = dxz < 1800 and P.y < -700
	if want and root == null: _build()
	elif not want and root != null:
		root.queue_free()
		root = null
		pool = []
		mermaids = []
		return
	if root == null: return
	# finding it
	if not found() and dxz < G.ATL_R and P.y < c0.y + 300:
		G.S.atlFound = true
		G.sfx.play("level")
		G.sfx.fanfare(true)
		G.robot.AN.happy = 3
		G.earn_gems(5, "atlantis", "atlantis-found")
		var v := 50.0 + G.ref_income() * 120
		G.earn(v, "atlantis", "atlantis-found-cash")
		G.main.ui.reward(3, "You found Atlantis!", "+%s%s · +%s5" % [G.RD, G.money(v), G.GM])
		G.say("The lost city of Atlantis! The mermaids live here. Each of the four temples has treasure on its doorstep.", 9)
	# the mermaids' rounds
	var t := G.time
	var nearest = null
	var nd := 1e9
	for m in mermaids:
		var a: float = m.ph + t * m.w
		var R: float = m.R + sin(t * .2 + m.wob) * 12
		var x: float = c0.x + sin(a) * R
		var z: float = c0.z + cos(a) * R
		var p := Vector3(x, _gy(x, z) + m.h + sin(t * .5 + m.wob) * 3, z)
		var node: Node3D = m.n
		var v: Vector3 = (p - m.prev) / maxf(dt, 1e-4) if m.prev != Vector3.INF else Vector3.ZERO
		m.prev = p
		node.position = p
		Mermaid.swim(node, v, dt)
		var d := p.distance_to(Vector3(P.x, P.y, P.z))
		if d < nd:
			nd = d
			nearest = m
	talk_cd -= dt
	if nearest != null and nd < 14 and talk_cd <= 0:
		talk_cd = 14.0
		Undersea._sight("mermaid")
		speech.text = LINES[randi() % LINES.size()]
		G.sfx.babble("mermaid", speech.text, nearest.n)
		G.say("Mermaid: \"%s\"" % speech.text, 6)
		speech.set_meta("who", nearest.n)
		speech.set_meta("t", 5.0)
	if speech.visible or speech.has_meta("t"):
		var left: float = float(speech.get_meta("t", 0.0)) - dt
		speech.set_meta("t", left)
		speech.visible = left > 0
		var who = speech.get_meta("who", null)
		if who != null and is_instance_valid(who): speech.global_position = (who as Node3D).global_position + Vector3(0, 1.6, 0)
		if left <= 0: speech.remove_meta("t")
	# the lights nearest you get the real lamps
	t_light -= dt
	if t_light <= 0:
		t_light = .5
		var pp := Vector3(P.x, P.y, P.z)
		var order: Array = []
		for i in range(1, lights.size()):
			var d: float = (lights[i][0] as Vector3).distance_squared_to(pp)
			if d < 160 * 160: order.append([d, i])
		order.sort_custom(func(a, b): return a[0] < b[0])
		for k in pool.size():
			var L: OmniLight3D = pool[k]
			if k < order.size():
				var li: Array = lights[order[k][1]]
				L.visible = true
				L.position = li[0]
				L.light_color = li[1]
			else: L.visible = false

## for the Field Notebook and the map
func lead() -> Vector3: return Vector3(c0.x, c0.y + 60, c0.z)
