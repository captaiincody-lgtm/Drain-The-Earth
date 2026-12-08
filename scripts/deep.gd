class_name Deep
extends Node3D
## The deep sea's extras:
##   The Titanic, where she'd lie: about 3,800 m down, bow and stern apart with the debris field between
##   (models: tools/blender/build_titanic.py). Finding her pays well, once. You can walk her decks.
##   Marine snow: flakes of dead plankton and the rest, forever drifting down through the dark below 150 m.
##   Trinkets: coins, rings, pocket watches, keys, rubber ducks… lying on the sea floor in 40 m cells around
##   you. Swim over one and it's sold on the spot (a jingle of loose change), for more the deeper it lay.

const TITANIC := Vector2(-456, 2328)
const TOP := 19.0
const BEAM := 14.0

# ---------------------------------------------------------------- trinkets
const TC := 40.0
const TR := 3
const KINDS := ["coin", "ring", "watch", "key", "spoon", "duck", "cap", "phone", "compass", "teacup", "dice", "locket"]
const NAMES := {"coin": "Old coins", "ring": "A gold ring", "watch": "A pocket watch", "key": "An old key", "spoon": "A silver spoon",
	"duck": "A rubber duck", "cap": "A bottle cap", "phone": "An old phone", "compass": "A brass compass", "teacup": "A teacup",
	"dice": "A pair of dice", "locket": "A locket"}
const WORTH := {"coin": 1.0, "ring": 2.2, "watch": 1.7, "key": .8, "spoon": .7, "duck": .6, "cap": .3, "phone": .9, "compass": 1.3, "teacup": .9, "dice": .5, "locket": 1.9}
const SHALLOW := ["cap", "coin", "duck", "dice", "phone", "spoon", "key", "cap", "coin"]
const MID := ["coin", "key", "compass", "watch", "spoon", "teacup", "coin", "phone"]
const DEEP := ["ring", "locket", "watch", "compass", "coin", "teacup", "coin"]

var t_mms: Array = []
var t_cache := {}
var t_cell := Vector2i(1 << 20, 0)
var t_vis: Array = [] # [id, kind index, position, instance]
var snow_mat: ShaderMaterial
var snow: MultiMeshInstance3D
var bow_pos := Vector3.ZERO
var titanic_told := false

func _ready() -> void:
	_build_titanic()
	_build_snow()
	_build_drift()
	var sh := Shader.new()
	sh.code = TRINKET_SHADER
	for k in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Life._fish_mesh("trinket_" + k, true)
		mm.instance_count = 120
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = sh
		mi.material_override = m
		mi.extra_cull_margin = 16384
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_overlay = Highlight.material()
		add_child(mi)
		t_mms.append(mm)

func update(dt: float, P: Player) -> void:
	var c := Vector2i(floori(P.x / TC), floori(P.z / TC))
	if c != t_cell:
		t_cell = c
		_fill_trinkets()
	_pickups(P)
	_update_snow(P)
	_titanic_visit(P)

## the trinkets in one cell: [id, kind, position, yaw, depth]
func _cell(ci: int, cj: int) -> Array:
	var key := Vector2i(ci, cj)
	if t_cache.has(key): return t_cache[key]
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = (ci * 73471) ^ (cj * 912367) ^ 77
	for k in 3:
		if rng.randf() > .5: continue
		var x := (ci + rng.randf()) * TC
		var z := (cj + rng.randf()) * TC
		var gy := G.ground_at(x, z)
		var d := -gy
		if d > 20 and G.in_site(x, z): continue
		if d < .6 or G.slope_at(x, z) > .8: continue
		var pool: Array = SHALLOW if d < 40 else (MID if d < 500 else DEEP)
		var kind: String = pool[rng.randi() % pool.size()]
		out.append(["%d,%d,%d" % [ci, cj, k], kind, Vector3(x, gy + .02, z), rng.randf() * TAU, d])
	if t_cache.size() > 3000: t_cache.clear()
	t_cache[key] = out
	return out

func _fill_trinkets() -> void:
	var bufs := []
	var n := []
	for i in KINDS.size():
		bufs.append(PackedFloat32Array())
		n.append(0)
	t_vis = []
	var got: Array = G.S.get("trinkets", [])
	for i in range(-TR, TR + 1):
		for j in range(-TR, TR + 1):
			for e in _cell(t_cell.x + i, t_cell.y + j):
				if got.has(e[0]): continue
				var ki := KINDS.find(e[1])
				if n[ki] >= t_mms[ki].instance_count: continue
				var b := Basis(Vector3.UP, e[3]).rotated(Vector3(1, 0, 0), .15).scaled(Vector3.ONE * 1.8)
				var p: Vector3 = e[2]
				bufs[ki].append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z])
				t_vis.append([e[0], ki, p, n[ki], e[4]])
				n[ki] += 1
	for i in KINDS.size():
		var mm: MultiMesh = t_mms[i]
		var buf: PackedFloat32Array = bufs[i]
		buf.resize(mm.instance_count * 12)
		mm.buffer = buf
		mm.visible_instance_count = n[i]

## swim (or walk) over one: it's sold, for more the deeper it lay
func _pickups(P: Player) -> void:
	var r := 1.7 + float(G.S.get("magnet", 0)) * .6
	for e in t_vis:
		var p: Vector3 = e[2]
		if absf(P.x - p.x) > r or absf(P.z - p.z) > r: continue
		if Vector3(P.x - p.x, P.y + .5 - p.y, P.z - p.z).length() > r + .3: continue
		var kind: String = KINDS[e[1]]
		var v := value(kind, e[4])
		G.S.trinkets.append(e[0])
		G.earn(v, "treasure", "trinket:" + e[0])
		G.sfx.play("change")
		G.popup("%s, sold! +%s%s" % [NAMES[kind], G.RD, G.money(v)])
		for q in 12: G.fx.emit(p + Vector3(0, .2, 0), Vector3(randf_range(-1.5, 1.5), 1.5 + randf() * 2, randf_range(-1.5, 1.5)), .8, .18, Fx.GOLD, -5, 1.2)
		_fill_trinkets()
		return

func value(kind: String, d: float) -> float:
	var secs := clampf(2.0 + pow(d, .6) * .35, 2.0, 60.0)
	var v := maxf(G.prof("chest_floor") * .1 * (1 + d / 40), G.ref_income() * secs) * float(WORTH[kind])
	return maxf(.05, snappedf(v, .01 if v < 10 else 1.0))

const TRINKET_SHADER := """shader_type spatial;
render_mode cull_disabled;
varying float seed;
void vertex() {
	vec3 ip = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(ip.xz, vec2(12.9898, 78.233))) * 43758.5453) * 40.0;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.35;
	METALLIC = 0.3;
	// a glint now and then, and a faint glow so they can be spotted in the dark
	float glint = pow(max(0.0, sin(TIME * 1.7 + seed)), 60.0);
	EMISSION = COLOR.rgb * (0.12 + glint * 2.5);
}
void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.9, 0.96, dot(reflect(-LIGHT, NORMAL), VIEW)) * ATTENUATION;
}
"""

# ---------------------------------------------------------------- the Titanic
func _build_titanic() -> void:
	# the bow along +x, settled into the mud; the stern 260 m back, turned round; the debris between
	var lo := 1e9
	for q in 15:
		lo = minf(lo, G.ground_at(TITANIC.x - 70 + q * 10, TITANIC.y))
	bow_pos = Vector3(TITANIC.x, lo - 3.5, TITANIC.y)
	_place("titanic_bow", bow_pos, 0.0)
	var sp := Vector3(TITANIC.x - 260, 0, TITANIC.y + 70)
	sp.y = G.ground_at(sp.x, sp.z) - 2.5
	_place("titanic_stern", sp, PI)
	var dp := Vector3(TITANIC.x - 130, 0, TITANIC.y + 35)
	dp.y = G.ground_at(dp.x, dp.z)
	_place("titanic_debris", dp, .4)
	# solid: the hull in 10 m boxes (tapering to the stem), the deckhouses on top, the stern heap
	var xs := [[-70, 1.0], [-40, 1.0], [0, 1.0], [30, .97], [48, .85], [58, .62], [65, .35], [70, .03]]
	for q in 14:
		var x0 := -70.0 + q * 10
		var w := 1.0
		for k in xs.size() - 1:
			if x0 + 5 >= xs[k][0] and x0 + 5 <= xs[k + 1][0]:
				w = lerpf(xs[k][1], xs[k + 1][1], (x0 + 5 - xs[k][0]) / (xs[k + 1][0] - xs[k][0]))
		G.add_col({"x": bow_pos.x + x0 + 5, "z": bow_pos.z, "hx": 5.0, "hz": BEAM * w * .95, "y0": bow_pos.y - 5, "top": bow_pos.y + TOP + (2.5 if x0 >= 40 and x0 < 66 else 0.0)}, G.col_static)
	for h in [[-66, -20, 6.5], [-18, 22, 9.0], [24, 36, 5.0]]:
		G.add_col({"x": bow_pos.x + (h[0] + h[1]) / 2.0, "z": bow_pos.z, "hx": (h[1] - h[0]) / 2.0, "hz": BEAM * .72, "y0": bow_pos.y + TOP - .5, "top": bow_pos.y + TOP + h[2]}, G.col_static)
	G.add_col({"x": sp.x, "z": sp.z, "hx": 40.0, "hz": BEAM, "y0": sp.y - 3, "top": sp.y + 15.0}, G.col_static)

func _place(model: String, p: Vector3, yaw: float) -> void:
	var n := MeshInstance3D.new()
	n.mesh = Life._fish_mesh(model, true)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = .95
	n.material_override = m
	n.position = p
	n.rotation.y = yaw
	add_child(n)
	Toon.node(n)

func _titanic_visit(P: Player) -> void:
	var d := Vector3(P.x, P.y, P.z).distance_to(bow_pos + Vector3(0, 10, 0))
	if d > 170 or titanic_told: return
	titanic_told = true
	if G.S.sights.has("titanic"): return
	G.S.sights.append("titanic")
	var v: float = G.sea_extras.chest_value({"y": bow_pos.y, "big": true}) * 3
	G.earn(v, "treasure", "sight:titanic")
	G.earn_gems(5, "sights", "sight-gems:titanic")
	G.sfx.play("secret")
	G.robot.AN.happy = 2.0
	G.main.ui.reward(2, "The Titanic. Lost in 1912, found by you. +%s%s · +%s5" % [G.RD, G.money(v), G.GM])

func hint(P: Player) -> String:
	var d := Vector3(P.x, P.y, P.z).distance_to(bow_pos + Vector3(0, 10, 0))
	if d < 260: return "The wreck of the Titanic, where she's lain since 1912"
	return ""

# ---------------------------------------------------------------- marine snow
func _build_snow() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(.07, .07)
	mm.mesh = q
	mm.instance_count = 1600
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(.5, 1.6)), Vector3(rng.randf_range(0, 40), rng.randf_range(0, 40), rng.randf_range(0, 40))))
	snow = MultiMeshInstance3D.new()
	snow.multimesh = mm
	snow_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SNOW_SHADER
	snow_mat.shader = sh
	snow.material_override = snow_mat
	snow.extra_cull_margin = 16384
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)

## the water itself: specks of drifting particles in every direction, far past the near snow, so you
## can feel how far the water goes (and how fast you're moving) without seeing the land out there
var drift: MultiMeshInstance3D
var drift_mat: ShaderMaterial
func _build_drift() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = 6000
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(.6, 1.4)), Vector3(rng.randf_range(0, DRIFT_BOX), rng.randf_range(0, DRIFT_BOX), rng.randf_range(0, DRIFT_BOX))))
	drift = MultiMeshInstance3D.new()
	drift.multimesh = mm
	drift_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = DRIFT_SHADER.replace("BOX", "%.1f" % DRIFT_BOX)
	drift_mat.shader = sh
	drift.material_override = drift_mat
	drift.extra_cull_margin = 16384
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drift)
const DRIFT_BOX := 280.0
const DRIFT_SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, fog_disabled;
global uniform vec3 uw_fog;
global uniform float uw_dark;
uniform vec3 centre;
uniform float amount = 1.0;
varying float fade;
void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz;
	float s = fract(sin(dot(b, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	vec3 dr = vec3(sin(TIME * 0.05 + s * 30.0) * 2.0, sin(TIME * 0.07 + s * 11.0) * 1.0, cos(TIME * 0.04 + s * 20.0) * 2.0);
	vec3 p = centre + mod(b + dr - centre + BOX * 0.5, BOX) - BOX * 0.5;
	vec4 vp = VIEW_MATRIX * vec4(p, 1.0);
	float d = -vp.z;
	// a speck a couple of pixels across however far it is, fading out at the box's edge and right up close
	float sz = max(0.06, d * 0.005) * length(MODEL_MATRIX[0].xyz);
	fade = amount * (1.0 - smoothstep(BOX * 0.3, BOX * 0.48, length(p - centre))) * smoothstep(1.5, 6.0, d);
	POSITION = PROJECTION_MATRIX * (vp + vec4(VERTEX.xy * sz, 0.0, 0.0));
}
void fragment() {
	float r = length(UV - 0.5);
	if (r > 0.5) discard;
	vec3 c = mix(vec3(0.55, 0.75, 0.8), vec3(0.45, 0.6, 0.55), uw_dark) * (0.35 + 0.65 * (1.0 - uw_dark * 0.6));
	ALBEDO = c * fade * (1.0 - smoothstep(0.15, 0.5, r)) * 0.8;
}
"""

func _update_snow(P: Player) -> void:
	# (the drift: wherever you're under water)
	var cam := get_viewport().get_camera_3d()
	if drift and cam:
		var cp := cam.global_position
		var cw := G.water_at(cp.x, cp.z)
		var under: bool = cw.size() > 0 and cp.y < float(cw[0]) - .3
		drift.visible = under
		if under: drift_mat.set_shader_parameter("centre", cp)
	var wa := G.water_at(P.x, P.z)
	var depth: float = wa[0] - P.y if wa.size() else 0.0
	var amt := smoothstep(150.0, 500.0, depth)
	snow.visible = amt > 0
	if amt > 0:
		snow_mat.set_shader_parameter("centre", Vector3(P.x, P.y + 1.0, P.z))
		snow_mat.set_shader_parameter("amount", amt)

const SNOW_SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform vec3 centre;
uniform float amount = 1.0;
varying float fade;
void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz;
	float s = fract(sin(dot(b, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	vec3 drift = vec3(sin(TIME * 0.21 + s * 30.0) * 0.6, -TIME * (0.18 + s * 0.12), cos(TIME * 0.17 + s * 20.0) * 0.6);
	vec3 p = centre + mod(b + drift - centre + 20.0, 40.0) - 20.0;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec4 vp = VIEW_MATRIX * vec4(p, 1.0);
	fade = amount * (1.0 - smoothstep(9.0, 19.0, length(p - centre))) * smoothstep(0.3, 1.2, -vp.z);
	POSITION = PROJECTION_MATRIX * (vp + vec4(VERTEX.xy * sc, 0.0, 0.0));
}
void fragment() {
	float r = length(UV - 0.5);
	if (r > 0.5) discard;
	ALBEDO = vec3(0.82, 0.85, 0.8);
	ALPHA = fade * 0.75 * (1.0 - smoothstep(0.25, 0.5, r));
}
"""
