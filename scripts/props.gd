class_name Props
extends Node3D
## Small details stream in around you: the world is cut into 48 m chunks, and the 9×9 chunks around
## you are filled in. Every chunk is seeded from its own coordinates, so the same rocks are always in
## the same places (the same placement rules and random sequence as the web version).

const CH := 48.0
const CR := 4
const CORAL := [[1, .45, .55], [1, .6, .3], [.75, .45, .95], [1, .85, .35], [.35, .85, .8], [1, .5, .75]]
var kinds: Array = [] # {mm: MultiMesh, per, color, cap}
var cache := {}
var cx := 1 << 30
var cz := 1 << 30

class Rng:
	var a: int
	func _init(s: int) -> void: a = s & 0xFFFFFFFF
	static func imul(x: int, y: int) -> int:
		var r := ((x & 0xFFFFFFFF) * (y & 0xFFFFFFFF)) & 0xFFFFFFFF
		return r
	func next() -> float:
		a = (a + 0x6D2B79F5) & 0xFFFFFFFF
		var t := imul(a ^ (a >> 15), 1 | a)
		t = ((t + imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

func _ready() -> void:
	var M: Models = G.models
	for i in M.D.kinds.size():
		var k: Dictionary = M.D.kinds[i]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = k.color
		mm.mesh = M.mesh(int(k.g), M.is_flat(int(k.mt)))
		var cap := int(k.per) * (2 * CR + 1) * (2 * CR + 1)
		mm.instance_count = cap
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = M.material(int(k.mt), k.color)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384
		add_child(mi)
		kinds.append({"mm": mm, "per": int(k.per), "color": bool(k.color), "cap": cap, "stride": 16 if k.color else 12})

static func near_depot(x: float, z: float) -> bool: return z > G.EZ(44) and x > -50 and x < 78
static func ridge_u(v: float) -> float: return .52 + .07 * sin(v * 9)
static func near_ridge(d: float, x: float, z: float) -> bool:
	var u := (x + G.HALF) / (2 * G.HALF)
	var v := (z + G.HALF) / (2 * G.HALF)
	return absf(u - ridge_u(v)) < .022 and d > 1500
static func pick_r(R: Rng, a: Array): return a[int(R.next() * a.size())]
static func mulc(c: Array, v: float) -> Array: return [c[0] * v, c[1] * v, c[2] * v]

## tuck props into slopes so no edge hangs in the air
static func sink(o: Dictionary, x: float, z: float, s: float) -> void:
	o.p.y -= s * (.15 + .45 * minf(G.slope_at(x, z), 3))

static func rock_col(o: Dictionary):
	var s: float = (o.s.x + o.s.z) / 2
	if s < .45 and o.s.y < .45: return null
	return {"x": o.p.x, "z": o.p.z, "r": s * .78, "y0": o.p.y - o.s.y, "top": o.p.y + o.s.y * .8}

## each kind: does it go here (pick), then shape it (place: returns a colour, null for none, or false to skip)
func pick(ki: int, d: float, x: float, z: float, R: Rng) -> bool:
	match ki:
		0: return (d > 0 and R.next() < .2) or (d > -20 and R.next() < .02) # rocks under water (a fifth of what there were); only the odd one on the beach
		1: return (d > 0 or R.next() < .06) and d > -2 and G.slope_at(x, z) < 1
		2: return d > 40 and d < 900 and R.next() < (1.0 if d < 220 else .35) and G.slope_at(x, z) < 1.2
		3: return d > 25 and d < 700 and R.next() < (1.0 if d < 220 else .3) and G.slope_at(x, z) < 1.2
		4: return d > 40 and d < 1200 and R.next() < (1.0 if d < 300 else .4) and G.slope_at(x, z) < 1
		5: return d > 40 and d < 450 and R.next() < .8 and G.slope_at(x, z) < .9
		6: return d > -6 and d < 260 and G.slope_at(x, z) < .5
		7: return d > -10 and d < 180 and G.slope_at(x, z) < .5
		8: return d > 15 and d < 1500 and G.slope_at(x, z) < 1
		9: return d > 150 and d < 3200 and R.next() < .7 and G.slope_at(x, z) < 1
		10: return d < -1.2 and R.next() < .12 and not near_depot(x, z) and G.slope_at(x, z) < .6
		11: return d > 2800 and R.next() < .7 and G.slope_at(x, z) < 1.4
		12: return near_ridge(d, x, z)
		13: return d > 5600
	return false

func place(ki: int, o: Dictionary, d: float, x: float, z: float, R: Rng):
	match ki:
		0:
			var s := .3 + R.next() * R.next() * 2.6
			var a := .7 + R.next() * .6
			var b := .4 + R.next() * .5
			var c := .7 + R.next() * .6
			o.s = Vector3(s * a, s * b, s * c)
			sink(o, x, z, s)
			o.r.x = R.next() * .6
			var v := .75 + R.next() * .3
			return mulc(G.depth_color(d + 400), v * .9)
		1:
			var a := .6 + R.next()
			var b := .5 + R.next() * .5
			var c := .6 + R.next()
			o.s = Vector3(a, b, c)
			var v := .65 + R.next() * .45
			return mulc(G.depth_color(d + 250), v)
		2:
			var s := .6 + R.next() * 1.1
			o.s = Vector3(s, s * (.7 + R.next() * .8), s)
			o.r.x = (R.next() - .5) * .5
			o.r.z = (R.next() - .5) * .5
			o.p.y -= .1
			return pick_r(R, CORAL)
		3:
			var s := .5 + R.next() * 1.3
			o.s = Vector3(s, s, s)
			sink(o, x, z, s * .3)
			return pick_r(R, CORAL)
		4:
			var s := .6 + R.next() * 1.2
			o.s = Vector3(s, s, s)
			return pick_r(R, CORAL)
		5:
			o.s = Vector3(1, .6 + R.next() * 1.4, 1)
			var t := R.next()
			return [lerpf(.35, .55, t), lerpf(.5, .6, t), lerpf(.15, .2, t)]
		6:
			o.p.y += .02
			var s := .7 + R.next() * .8
			o.s = Vector3(s, s, s)
			return pick_r(R, [[1, .45, .3], [1, .6, .25], [.9, .3, .45], [.95, .75, .3]])
		7:
			o.p.y += .08
			return pick_r(R, [[1, .94, .86], [1, .82, .75], [.95, .88, .95]])
		8:
			o.p.y += .08
			var s := .8 + R.next() * .6
			o.s = Vector3(s, s, s)
			return pick_r(R, [[.25, .12, .3], [.15, .1, .12], [.45, .15, .25]])
		9:
			o.s = Vector3(1, .6 + R.next() * 1.2, 1)
			o.p.y -= .05
			return pick_r(R, [[1, .75, .3], [.95, .55, .35], [.7, .85, .4], [.85, .6, .8]])
		10:
			o.p.y += .3
			o.r.z = (R.next() - .5) * .6
			o.r.x = (R.next() - .5) * .6
			o.s = Vector3(1, .6 + R.next() * .9, 1)
			var a := lerpf(.45, .7, R.next())
			var b := lerpf(.65, .75, R.next())
			return [a, b, .3]
		11:
			var s := .8 + R.next() * 1.4
			o.s = Vector3(s, s, s)
			return pick_r(R, [[.3, 1, .95], [.6, .5, 1], [.3, .7, 1], [1, .4, .8]])
		12:
			o.s = Vector3(1, .6 + R.next() * 1.2, 1)
			return null
		13:
			o.r.x = (R.next() - .5) * .8
			o.r.z = (R.next() - .5) * .8
			var s := .6 + R.next() * 1.6
			o.s = Vector3(s, s, s)
			o.p.y -= .3
			return pick_r(R, [[.7, .5, 1], [.5, .9, 1], [1, .5, .9]])
	return null

func solid(ki: int, o: Dictionary):
	match ki:
		0: return rock_col(o)
		3: return {"x": o.p.x, "z": o.p.z, "r": .42 * o.s.x, "y0": o.p.y, "top": o.p.y + .52 * o.s.x} if o.s.x > .8 else null
		13: return {"x": o.p.x, "z": o.p.z, "r": .32 * o.s.x, "y0": o.p.y, "top": o.p.y + 2 * o.s.x}
	return null

## one chunk of one kind: packed MultiMesh rows, plus its colliders
func _chunk(X: int, Z: int, ki: int) -> Array:
	var key := (X + 512) * 1048576 + (Z + 512) * 32 + ki
	if cache.has(key): return cache[key]
	var K: Dictionary = kinds[ki]
	var R := Rng.new(Rng.imul(X, 73856093) ^ Rng.imul(Z, 19349663) ^ Rng.imul(ki + 1, 83492791))
	var rows := PackedFloat32Array()
	var cols: Array = []
	for q in K.per:
		var x := (X + R.next()) * CH
		var z := (Z + R.next()) * CH
		var r1 := R.next()
		R.next() # r2 (unused, kept so the sequence matches)
		# (no edge check: the world loops, so chunks past the edge show the other side's ground)
		var gy := G.prop_y(x, z)
		var d := -gy
		if not pick(ki, d, x, z, R): continue
		if d > 20 and G.in_site(x, z): continue
		var o := {"p": Vector3(x, gy, z), "r": Vector3(0, r1 * 6.283, 0), "s": Vector3.ONE}
		var col = place(ki, o, d, x, z, R)
		if typeof(col) == TYPE_BOOL: continue
		var sc = solid(ki, o)
		if sc != null: cols.append(sc)
		var b := Basis.from_euler(o.r, EULER_ORDER_XYZ) * Basis.from_scale(o.s)
		rows.append_array([b.x.x, b.y.x, b.z.x, o.p.x, b.x.y, b.y.y, b.z.y, o.p.y, b.x.z, b.y.z, b.z.z, o.p.z])
		if K.color:
			var c: Array = col if col != null else [1, 1, 1]
			rows.append_array([c[0], c[1], c[2], 1.0])
	var out := [rows, cols]
	cache[key] = out
	return out

## in spare time, build the chunks just outside the visible ring, so walking into them later costs
## almost nothing (building them all at once when you crossed a chunk edge caused a hitch)
var _pf := 0
func _prefetch() -> void:
	var t0 := Time.get_ticks_usec()
	var R := CR + 1
	var side := 2 * R + 1
	var total := side * side * kinds.size()
	var n := 0
	while n < total and Time.get_ticks_usec() - t0 < 1500:
		var i := _pf % total
		_pf += 1
		n += 1
		var ki := i % kinds.size()
		var c := i / kinds.size()
		var X := cx + c % side - R
		var Z := cz + c / side - R
		var key := (X + 512) * 1048576 + (Z + 512) * 32 + ki
		if not cache.has(key): _chunk(X, Z, ki)

## crossing into a new chunk: the colliders close by are rebuilt at once (you might walk into
## them), and each kind's instance buffer is rebuilt over the next few frames, a couple of
## milliseconds at a time, so fast travel (zip lines, the boat) never stalls a frame
var job := {}
func update(px: float, pz: float) -> void:
	var X := floori(px / CH)
	var Z := floori(pz / CH)
	if X != cx or Z != cz:
		cx = X
		cz = Z
		if cache.size() > 6000: cache.clear()
		G.col_dyn.clear()
		for ki in solid_kinds():
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					for c in _chunk(X + dx, Z + dz, ki)[1]: G.add_col(c, G.col_dyn)
		job = {"X": X, "Z": Z, "ki": 0}
	if job.is_empty():
		_prefetch()
		return
	# one chunk at a time, ~2 ms a frame; each kind's buffer is swapped in when all its chunks are in
	var t0 := Time.get_ticks_usec()
	var side := 2 * CR + 1
	while job.ki < kinds.size() and Time.get_ticks_usec() - t0 < 2000:
		if not job.has("buf"): job.buf = PackedFloat32Array()
		var ci: int = job.get("ci", 0)
		job.buf.append_array(_chunk(int(job.X) + ci % side - CR, int(job.Z) + ci / side - CR, int(job.ki))[0])
		ci += 1
		job.ci = ci
		if ci >= side * side:
			var K: Dictionary = kinds[job.ki]
			var buf: PackedFloat32Array = job.buf
			var n: int = buf.size() / K.stride
			buf.resize(K.cap * K.stride)
			K.mm.buffer = buf
			K.mm.visible_instance_count = n
			job.erase("buf")
			job.ci = 0
			job.ki += 1
	if job.ki >= kinds.size(): job = {}

var _solid := []
func solid_kinds() -> Array:
	if _solid.is_empty(): _solid = [0, 3, 13].filter(func(k): return k < kinds.size())
	return _solid

func _rebuild_kind(ki: int, X: int, Z: int) -> void:
	var K: Dictionary = kinds[ki]
	var buf := PackedFloat32Array()
	for dz in range(-CR, CR + 1):
		for dx in range(-CR, CR + 1):
			buf.append_array(_chunk(X + dx, Z + dz, ki)[0])
	var n: int = buf.size() / K.stride
	buf.resize(K.cap * K.stride)
	K.mm.buffer = buf
	K.mm.visible_instance_count = n
