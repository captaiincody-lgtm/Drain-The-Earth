class_name Fireworks
extends Node3D
## Real-looking fireworks: a rocket climbs on a crackling gold trail, then bursts into hundreds of
## glowing sparks that streak along their paths, droop under gravity, twinkle and fade. Sparks are
## drawn as camera-facing streaks (stretched along their velocity) with additive blending, so they
## read as light, not as coloured dots. Shell kinds: peony (a ball of colour), chrysanthemum (with
## glitter trails), willow (long golden droops), ring, and crossette-style double bursts.

const MAXS := 2600
var mm: MultiMesh
var mmi: MultiMeshInstance3D
# sparks: parallel arrays (fast to loop over)
var sp_p := PackedVector3Array()
var sp_v := PackedVector3Array()
var sp_c := PackedColorArray()
var sp_life := PackedFloat32Array()
var sp_max := PackedFloat32Array()
var sp_drag := PackedFloat32Array()
var sp_grav := PackedFloat32Array()
var sp_w := PackedFloat32Array()
var sp_kind := PackedInt32Array() # 0 plain, 1 leaves glitter behind, 2 twinkles
var head := 0
var rockets: Array = []
var flash: OmniLight3D
var flash_e := 0.0

const PALETTES := [
	[Color(1.0, .25, .3), Color(1.0, .55, .55)],
	[Color(.3, .6, 1.0), Color(.65, .85, 1.0)],
	[Color(.35, 1.0, .45), Color(.75, 1.0, .7)],
	[Color(1.0, .8, .3), Color(1.0, .95, .7)],
	[Color(.8, .4, 1.0), Color(1.0, .7, 1.0)],
	[Color(1.0, .5, .15), Color(1.0, .8, .4)],
	[Color(.3, 1.0, .95), Color(.8, 1.0, 1.0)],
]

func _ready() -> void:
	for a in [sp_p, sp_v]: a.resize(MAXS)
	sp_c.resize(MAXS)
	for a in [sp_life, sp_max, sp_drag, sp_grav, sp_w]: a.resize(MAXS)
	sp_kind.resize(MAXS)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = MAXS
	mm.visible_instance_count = 0
	mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 16384
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
varying vec4 col;
void vertex() { col = COLOR; }
void fragment() {
	// soft across the streak, bright at the head (UV.y = 0) and fading down the tail
	// (clamped: at a streak's edge UV can stray a hair outside 0..1, and pow() of a negative is NaN; a
	// far spark is nearly all edge, so it drew as a black dot that the glow smeared into a white blob)
	float across = clamp(1.0 - abs(UV.x * 2.0 - 1.0), 0.0, 1.0);
	float along = clamp(1.0 - UV.y, 0.0, 1.0);
	float a = pow(across, 1.6) * (0.25 + 0.75 * along);
	vec3 c = mix(col.rgb, vec3(1.0), pow(across, 6.0) * along * 0.7);
	ALBEDO = clamp(c * a * clamp(col.a, 0.0, 1.0) * 2.2, vec3(0.0), vec3(8.0));
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	mmi.material_override = m
	add_child(mmi)
	flash = OmniLight3D.new()
	flash.omni_range = 260
	flash.light_energy = 0
	flash.shadow_enabled = false
	add_child(flash)

## launch a shell from `from` that bursts `up` metres higher (kind -1 = random)
func launch(from: Vector3, up := 110.0, kind := -1, delay := 0.0) -> void:
	var k: int = kind if kind >= 0 else [0, 0, 1, 1, 2, 3, 4][randi() % 7]
	var pal: Array = PALETTES[randi() % PALETTES.size()]
	var fuse := 1.6 + randf() * .5
	var vy := up / fuse + 4.9 * fuse # reach `up` when the fuse burns out (gravity 9.8)
	rockets.append({"p": from, "v": Vector3(randf_range(-2.5, 2.5), vy, randf_range(-2.5, 2.5)), "t": -delay, "fuse": fuse, "kind": k, "pal": pal, "sound": false})

## a shell somewhere out in front of the camera (so a show is always in view)
func launch_ahead(dist_lo := 230.0, dist_hi := 360.0, up_lo := 60.0, up_hi := 110.0, delay := 0.0) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var f := -cam.global_transform.basis.z
	var a := atan2(f.x, f.z) + randf_range(-.75, .75)
	var r := randf_range(dist_lo, dist_hi)
	var x := cam.global_position.x + sin(a) * r
	var z := cam.global_position.z + cos(a) * r
	launch(Vector3(x, maxf(G.ground_at(x, z), G.sea.L if G.sea else -1e9), z), randf_range(up_lo, up_hi), -1, delay)

func _spark(p: Vector3, v: Vector3, c: Color, life: float, drag := .9, grav := -6.0, w := .55, kind := 0) -> void:
	var i := head
	head = (head + 1) % MAXS
	sp_p[i] = p; sp_v[i] = v; sp_c[i] = c; sp_life[i] = life; sp_max[i] = life
	sp_drag[i] = drag; sp_grav[i] = grav; sp_w[i] = w; sp_kind[i] = kind

func _burst(r: Dictionary) -> void:
	var p: Vector3 = r.p
	var pal: Array = r.pal
	var cam := get_viewport().get_camera_3d()
	var dist := cam.global_position.distance_to(p) if cam else 100.0
	G.sfx.play_at("boom", clampf(1.4 - dist / 500, .25, 1.0), .75 + randf() * .35)
	flash.global_position = p
	flash.light_color = pal[1]
	flash_e = 5.0
	match int(r.kind):
		0: # peony: an even ball of colour
			var n := 170
			for i in n:
				var d := _fib(i, n)
				_spark(p, d * randf_range(30, 36), pal[0] if randf() < .8 else pal[1], 1.8 + randf() * .6, 1.1, -5.0, .6, 2 if randf() < .3 else 0)
		1: # chrysanthemum: the sparks drop glitter as they go
			var n := 140
			for i in n:
				var d := _fib(i, n)
				_spark(p, d * randf_range(28, 34), pal[0], 2.2 + randf() * .5, 1.0, -5.0, .55, 1)
		2: # willow: long golden strands that droop
			var n := 110
			var gold := Color(1.0, .72, .28)
			for i in n:
				var d := _fib(i, n)
				_spark(p, d * randf_range(22, 28), gold, 4.2 + randf() * 1.2, 1.6, -4.0, .5, 1)
		3: # ring: a tilted circle (plus a small core)
			var axis := Vector3(randf() - .5, randf() * .6 + .2, randf() - .5).normalized()
			var b1 := axis.cross(Vector3.UP if absf(axis.y) < .9 else Vector3.RIGHT).normalized()
			var b2 := axis.cross(b1)
			for i in 90:
				var a := i / 90.0 * TAU
				_spark(p, (b1 * cos(a) + b2 * sin(a)) * 34, pal[0], 2.0, 1.0, -5.0, .65)
			for i in 40: _spark(p, _fib(i, 40) * 12, pal[1], 1.4, 1.2, -5.0, .5, 2)
		4: # crossette: sparks that split again a moment later
			for i in 26:
				var d := _fib(i, 26)
				rockets.append({"p": p, "v": d * 26, "t": 0.0, "fuse": .55 + randf() * .25, "kind": 9, "pal": pal, "sound": true, "child": true})
	# a few white crackles in the middle of every burst
	for i in 24: _spark(p, _fib(i, 24) * randf_range(8, 16), Color(1, 1, .9), .6 + randf() * .4, 2.0, -3.0, .45, 2)

func _fib(i: int, n: int) -> Vector3:
	var y := 1.0 - (i + .5) / n * 2.0
	var r := sqrt(1.0 - y * y)
	var a := i * 2.39996 + randf() * .2
	return Vector3(cos(a) * r, y, sin(a) * r).normalized()

func _process(dt: float) -> void:
	# rockets (and crossette pieces) climbing
	for i in range(rockets.size() - 1, -1, -1):
		var r: Dictionary = rockets[i]
		r.t += dt
		if r.t < 0: continue
		if not r.sound and not r.get("child", false):
			r.sound = true
			G.sfx.play_at("whoosh", .45, 1.5 + randf() * .3)
		r.v.y -= 9.8 * dt
		r.v *= exp(-.25 * dt) if r.get("child", false) else 1.0
		r.p += r.v * dt
		var trail: Color = Color(1, .75, .35) if not r.get("child", false) else r.pal[0]
		for q in 2: _spark(r.p, -r.v * .08 + Vector3(randf() - .5, randf() - .5, randf() - .5) * 2, trail, .45 + randf() * .3, 2.5, -2.0, .35, 2)
		if r.t >= r.fuse:
			if r.get("child", false):
				for q in 10: _spark(r.p, _fib(q, 10) * 9, r.pal[1], .9 + randf() * .4, 1.4, -5.0, .45, 2)
				if randf() < .25: G.sfx.play_at("boom", .2, 1.6 + randf() * .4)
			else: _burst(r)
			rockets.remove_at(i)
	# sparks
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var n := 0
	for i in MAXS:
		if sp_life[i] <= 0: continue
		sp_life[i] -= dt
		if sp_life[i] <= 0: continue
		var v := sp_v[i]
		v *= exp(-sp_drag[i] * dt)
		v.y += sp_grav[i] * dt
		sp_v[i] = v
		var p := sp_p[i] + v * dt
		sp_p[i] = p
		var f := clampf(sp_life[i] / maxf(sp_max[i], .001), 0, 1)
		var kind := sp_kind[i]
		if kind == 1 and randf() < dt * 14: # glitter left hanging behind
			var j := head
			head = (head + 1) % MAXS
			sp_p[j] = p; sp_v[j] = v * .05; sp_c[j] = Color(1, .85, .55); sp_life[j] = .5 + randf() * .4; sp_max[j] = sp_life[j]
			sp_drag[j] = 3.0; sp_grav[j] = -2.0; sp_w[j] = .3; sp_kind[j] = 2
		var a := clampf(f * 1.6, 0, 1)
		if kind == 2: a *= .55 + .45 * sin(G.time * 40 + i * 1.7)
		if n >= MAXS: break
		# a streak from the spark back along its velocity, facing the camera
		var tail := v * .16
		var len := maxf(tail.length(), .4)
		var dir := tail / len if tail.length() > .001 else Vector3.UP
		var view := (cp - p).normalized()
		var side := dir.cross(view)
		if side.length() < .001: side = Vector3.RIGHT
		side = side.normalized() * sp_w[i] * 2.4 * (.6 + .4 * f)
		var mid := p - tail * .5
		if not (p.is_finite() and v.is_finite()): # (a bad spark: drop it rather than draw garbage)
			sp_life[i] = 0
			continue
		var basis := Basis(side, dir * len, side.cross(dir).normalized())
		mm.set_instance_transform(n, Transform3D(basis, mid))
		var c := sp_c[i]
		mm.set_instance_color(n, Color(c.r, c.g, c.b, a))
		n += 1
	mm.visible_instance_count = n
	flash_e = maxf(0, flash_e - dt * 14)
	flash.light_energy = flash_e
