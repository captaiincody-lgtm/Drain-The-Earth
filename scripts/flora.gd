class_name Flora
extends Node3D
## Reef life on the sea floor, in 32 m cells around you (each cell worked out once, from its own seed):
## coral reefs (staghorn, brain, table, pillar corals, sea fans, tube sponges, anemones, worm rocks and sea
## grapes) where the reef noise says so in the shallows; kelp forests a little deeper; seagrass meadows in the
## shallows; sponges, fans and feather dusters scattered down the slopes; glowing sea pens and vent worms in
## the deep. Models: tools/blender/build_reef.py. Everything sways in a current rolling across the floor and
## reacts to you (shaders/flora.gdshader): kelp and grass part around you, worms whip into their tubes,
## anemones curl shut, sea pens glow brighter. Where the sea has been drained away they're left high and dry:
## weeds lie flat and brown, corals bleach. Sea grapes let out bubbles.

const CC := 32.0
const R := 4        # cells each way that are filled in (kelp: one more, it's tall)

# per model: shader mode (flora.gdshader), sway, how pale it goes dry, glow, the most at once, tints
const KINDS := {
	"coral_stag": {"mode": 0, "sway": .04, "bleach": 1.0, "cap": 1600, "cols": "coral"},
	"coral_brain": {"mode": 0, "sway": 0.0, "bleach": 1.0, "cap": 700, "cols": "brain"},
	"coral_table": {"mode": 0, "sway": .015, "bleach": 1.0, "cap": 500, "cols": "coral"},
	"coral_finger": {"mode": 0, "sway": .015, "bleach": 1.0, "cap": 700, "cols": "brain"},
	"coral_fan": {"mode": 1, "sway": .12, "bleach": 1.0, "cap": 800, "cols": "fan"},
	"sponge_tubes": {"mode": 0, "sway": .02, "bleach": .6, "cap": 900, "cols": "sponge"},
	"kelp": {"mode": 2, "sway": .55, "cap": 1100, "cols": "kelp", "far": true, "dry": Color(.42, .33, .16)},
	"seagrass": {"mode": 3, "sway": .1, "cap": 6000, "cols": "grass", "dry": Color(.55, .47, .28)},
	"sea_grapes": {"mode": 7, "sway": .03, "cap": 700, "cols": "grapes", "dry": Color(.45, .45, .25)},
	"worm_duster": {"mode": 4, "sub": 0, "sway": .03, "cap": 600, "cols": "duster"},
	"worm_xmas": {"mode": 4, "sub": 1, "sway": .01, "bleach": .5, "cap": 600, "cols": "xmas"},
	"worm_giant": {"mode": 4, "sub": 2, "sway": .03, "bleach": .3, "glow": .5, "cap": 400, "cols": "white"},
	"anemone_reef": {"mode": 5, "bleach": .7, "cap": 700, "cols": "anemone"},
	"sea_pen": {"mode": 6, "sway": .05, "glow": 2.2, "cap": 900, "cols": "pen"},
}
const COLS := {
	"coral": ["ff7a8a", "ff9a4a", "b77cff", "ffd85a", "4fd1c5", "a6e05a", "ff5a6e", "c9a7ff", "6aa8ff", "ffb3c7"],
	"brain": ["c8e07a", "ffd27a", "ffa6b8", "9fd6c8", "e0b8ff", "f2c48a"],
	"fan": ["b05cff", "ff6a8a", "ffb23a", "ff4a4a", "ffd84a"],
	"sponge": ["ff9a3a", "ffd23c", "b06cff", "ff6a5a", "4fbfaa"],
	"kelp": ["c8b44a", "b8a040", "d6c25a", "a8a83a"],
	"grass": ["7fbf4a", "6aa83e", "8fcf5a", "9fcf4a"],
	"grapes": ["8fe07a", "6fd0a0", "a6e86a"],
	"duster": ["ff5a7a", "ffc84a", "c77cff", "ffffff", "5ad0ff"],
	"xmas": ["3a8cff", "ff4a4a", "ffd23c", "ffffff", "ff8ad0", "4fe0a0"],
	"white": ["ffffff"],
	"anemone": ["ff8ad0", "9ae06a", "c9a7ff", "ff9a5a", "6ae0e0"],
	"pen": ["6ff2ff", "b78cff", "ff9a6a", "8affc0"],
}
# what grows on a reef, and how often
const REEF := [["coral_stag", 3.0], ["coral_brain", 2.0], ["coral_table", 1.2], ["coral_finger", 1.5], ["coral_fan", 1.5],
	["sponge_tubes", 1.4], ["anemone_reef", 1.3], ["worm_xmas", 1.0], ["worm_duster", .7], ["sea_grapes", .8]]
const SCALE := {"coral_stag": [.8, 1.6], "coral_brain": [.6, 1.5], "coral_table": [.8, 1.8], "coral_finger": [.8, 1.5],
	"coral_fan": [.9, 1.8], "sponge_tubes": [.8, 1.6], "anemone_reef": [.9, 1.6], "worm_xmas": [.8, 1.3], "worm_duster": [.9, 1.4],
	"sea_grapes": [.8, 1.4], "seagrass": [.7, 1.3], "kelp": [.6, 1.4], "sea_pen": [.8, 1.6], "worm_giant": [.8, 1.5]}

var names: Array = []
var mms: Array = []
var cell_cache := {}
var cell_c := Vector2i(1 << 20, 0)
var n_reef := FastNoiseLite.new()
var n_kelp := FastNoiseLite.new()
var n_grass := FastNoiseLite.new()
var wet_kind := 0
var wet_i := 0
var bubble_t := 0.0

func _ready() -> void:
	for n in [n_reef, n_kelp, n_grass]:
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_reef.seed = 71; n_reef.frequency = .012
	n_kelp.seed = 72; n_kelp.frequency = .009
	n_grass.seed = 73; n_grass.frequency = .02
	var sh: Shader = load("res://shaders/flora.gdshader")
	for k in KINDS:
		var d: Dictionary = KINDS[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _mesh(k)
		mm.instance_count = int(float(d.cap) * 1.7) # (the caps were sized for 7 × 7 cells; it shows 9 × 9 now)
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("mode", int(d.mode))
		m.set_shader_parameter("sub", int(d.get("sub", 0)))
		m.set_shader_parameter("sway", float(d.get("sway", 0.0)))
		m.set_shader_parameter("glow", float(d.get("glow", 0.0)))
		m.set_shader_parameter("bleach", float(d.get("bleach", 0.0)))
		var dc: Color = d.get("dry", Color(.45, .36, .2))
		m.set_shader_parameter("dry_col", Vector3(dc.r, dc.g, dc.b))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384
		add_child(mi)
		names.append(k)
		mms.append(mm)

## a model with its vertex colours made display colours (as the fish are: life.gd _fish_mesh)
static func _mesh(k: String) -> ArrayMesh:
	var a := Assets.mesh(k, false).surface_get_arrays(0)
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in c.size(): c[i] = c[i].linear_to_srgb()
	a[Mesh.ARRAY_COLOR] = c
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

func _pick(rng: RandomNumberGenerator, table: Array) -> String:
	var tot := 0.0
	for e in table: tot += float(e[1])
	var r := rng.randf() * tot
	for e in table:
		r -= float(e[1])
		if r <= 0: return e[0]
	return table[0][0]

## what grows in one cell: [kind, x, y, z, yaw, scale, tint]
func _ents(ci: int, cj: int) -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = (ci * 92837111) ^ (cj * 689287499) ^ 5
	for k in 80:
		var x := (ci + rng.randf()) * CC
		var z := (cj + rng.randf()) * CC
		var gy := G.ground_at(x, z)
		var d := -gy
		var roll := rng.randf()
		if d < .7 or G.slope_at(x, z) > .9: continue
		var kind := ""
		var nr := n_reef.get_noise_2d(x, z)
		if d < 45 and nr > .18:
			kind = _pick(rng, REEF) if roll < .55 + nr else ""
		elif d >= 6 and d < 70 and n_kelp.get_noise_2d(x, z) > .2:
			kind = "kelp" if roll < .5 else ""
		elif d < 15 and n_grass.get_noise_2d(x, z) > -.05:
			kind = "seagrass"
		elif d >= 25 and d < 500 and roll < .07:
			kind = ["sponge_tubes", "coral_fan", "worm_duster", "sponge_tubes"][rng.randi() % 4]
		elif d >= 250 and roll < .1:
			kind = "worm_giant" if d > 900 and roll < .025 else "sea_pen"
		if kind == "": continue
		var sr: Array = SCALE[kind]
		var sc := lerpf(sr[0], sr[1], rng.randf())
		if kind == "kelp": sc = minf(sc, (d - 1.5) / 8.0) # (8 m fronds: no taller than the water was)
		if sc < .3: continue
		if d > 200 and kind != "sea_pen": sc *= 1.4 # things grow bigger down in the cold
		var pal: Array = COLS[KINDS[kind].cols]
		out.append([kind, x, gy - .04, z, rng.randf() * TAU, sc, Color(pal[rng.randi() % pal.size()])])
		if d < 45 and nr > .18: # reefs grow in clumps: a few neighbours around each piece
			for q in rng.randi_range(1, 3):
				var a := rng.randf() * TAU
				var rr := 0.7 + rng.randf() * 1.3
				var qx := x + cos(a) * rr
				var qz := z + sin(a) * rr
				var qk := _pick(rng, REEF)
				var qs: Array = SCALE[qk]
				var qp: Array = COLS[KINDS[qk].cols]
				out.append([qk, qx, G.ground_at(qx, qz) - .04, qz, rng.randf() * TAU, lerpf(qs[0], qs[1], rng.randf()), Color(qp[rng.randi() % qp.size()])])
	return out

## a cell, worked out once: its entries, and per kind the MultiMesh rows ready to copy in and the spots
## (x, y, z, scale) for the wet checks
func _cell(ci: int, cj: int) -> Dictionary:
	var key := Vector2i(ci, cj)
	if cell_cache.has(key): return cell_cache[key]
	var ents := _ents(ci, cj)
	var rows := []
	var pos := []
	for k in names.size():
		rows.append(PackedFloat32Array())
		pos.append(PackedFloat32Array())
	for e in ents:
		var ki := names.find(e[0])
		var b := Basis(Vector3.UP, e[4]).scaled(Vector3.ONE * e[5])
		var col: Color = e[6]
		rows[ki].append_array([b.x.x, b.y.x, b.z.x, e[1], b.x.y, b.y.y, b.z.y, e[2], b.x.z, b.y.z, b.z.z, e[3], col.r, col.g, col.b, _wet(e[0], e[1], e[2], e[3], e[5])])
		pos[ki].append_array([e[1], e[2], e[3], e[5]])
	var cell := {"ents": ents, "rows": rows, "pos": pos}
	if cell_cache.size() > 2500: cell_cache.clear()
	cell_cache[key] = cell
	return cell

var vis: Array = []      # the cells shown: [cell, per kind the first instance index or -1 (not shown)]
var pre_i := 0
func update(dt: float, P: Player) -> void:
	RenderingServer.global_shader_parameter_set("player_pos", Vector3(P.x, P.y, P.z))
	var c := Vector2i(floori(P.x / CC), floori(P.z / CC))
	if c != cell_c:
		cell_c = c
		_fill()
	_prefetch()
	_check_wet()
	bubble_t -= dt
	if bubble_t <= 0 and P.swim:
		bubble_t = .35
		_bubbles(P)

## work out the cells just beyond the edge ahead of time, one a frame, so crossing into new ones is quick
func _prefetch() -> void:
	var W := (R + 3) * 2 + 1
	for q in 1:
		var done := 0
		while done < W * W:
			pre_i = (pre_i + 1) % (W * W)
			done += 1
			var key := Vector2i(cell_c.x + pre_i % W - R - 3, cell_c.y + pre_i / W - R - 3)
			if not cell_cache.has(key):
				_cell(key.x, key.y)
				break

## refill every kind's MultiMesh from the cells around you (copying the cells' ready-made rows)
func _fill() -> void:
	var bufs := []
	var n := []
	for i in names.size():
		bufs.append(PackedFloat32Array())
		n.append(0)
	vis = []
	var kelp_i := names.find("kelp")
	for i in range(-R - 1, R + 2):
		for j in range(-R - 1, R + 2):
			var edge := absi(i) > R or absi(j) > R
			var cell := _cell(cell_c.x + i, cell_c.y + j)
			var base := []
			for ki in names.size():
				var rows: PackedFloat32Array = cell.rows[ki]
				var cnt := rows.size() / 16
				if cnt == 0 or (edge and ki != kelp_i) or n[ki] + cnt > mms[ki].instance_count:
					base.append(-1)
					continue
				base.append(n[ki])
				bufs[ki].append_array(rows)
				n[ki] += cnt
			vis.append([cell, base])
	for i in names.size():
		var mm: MultiMesh = mms[i]
		var buf: PackedFloat32Array = bufs[i]
		buf.resize(mm.instance_count * 16)
		mm.buffer = buf
		mm.visible_instance_count = n[i]
	wet_kind = 0
	wet_i = 0

## is it under water (a weed wants its top covered; corals their base)
func _wet(kind: String, x: float, y: float, z: float, sc: float) -> float:
	var w := G.water_at(x, z)
	if w.is_empty(): return 0.0
	var need := .25 * sc if kind in ["seagrass", "kelp"] else .15
	return 1.0 if w[0] > y + need else 0.0

## a few hundred a frame: as the water drains away, plants go dry (and come back if it rises).
## (wet_kind walks the shown cells, wet_i the plants in one)
func _check_wet() -> void:
	if vis.is_empty(): return
	var left := 300
	var guard := 0
	while left > 0 and guard < 400:
		guard += 1
		if wet_kind >= vis.size():
			wet_kind = 0
		var v: Array = vis[wet_kind]
		var cell: Dictionary = v[0]
		var ki := wet_i >> 16
		var ei := wet_i & 0xffff
		if ki >= names.size():
			wet_kind += 1
			wet_i = 0
			continue
		var pos: PackedFloat32Array = cell.pos[ki]
		if v[1][ki] < 0 or ei * 4 >= pos.size():
			wet_i = (ki + 1) << 16
			continue
		var w := _wet(names[ki], pos[ei * 4], pos[ei * 4 + 1], pos[ei * 4 + 2], pos[ei * 4 + 3])
		var rows: PackedFloat32Array = cell.rows[ki]
		if w != rows[ei * 16 + 15]:
			rows[ei * 16 + 15] = w
			cell.rows[ki] = rows
			var mm: MultiMesh = mms[ki]
			var idx: int = v[1][ki] + ei
			mm.set_instance_custom_data(idx, Color(rows[ei * 16 + 12], rows[ei * 16 + 13], rows[ei * 16 + 14], w))
		wet_i += 1
		left -= 1

## sea grapes near you let out a little string of bubbles now and then
func _bubbles(P: Player) -> void:
	var gi := names.find("sea_grapes")
	if vis.is_empty(): return
	for tries in 8:
		var v: Array = vis[randi() % vis.size()]
		var pos: PackedFloat32Array = v[0].pos[gi]
		if v[1][gi] < 0 or pos.is_empty(): continue
		var ei := randi() % (pos.size() / 4)
		if v[0].rows[gi][ei * 16 + 15] < .5: continue
		var p := Vector3(pos[ei * 4], pos[ei * 4 + 1] + .3 * pos[ei * 4 + 3], pos[ei * 4 + 2])
		if Vector2(p.x - P.x, p.z - P.z).length() > 22: continue
		for q in 3:
			G.fx.emit(p + Vector3(randf_range(-.15, .15), q * .12, randf_range(-.15, .15)), Vector3(randf_range(-.1, .1), 1.2 + randf() * .6, randf_range(-.1, .1)), 2.5, randf_range(.08, .16), Fx.BUBBLE, 1.0, 1.0, 1, 3)
		return

## (for the test scripts) the nearest underwater spot with this kind growing, searching outward from you
func spot(kind: String, P: Player, dmin := 0.0) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	var c := Vector2i(floori(P.x / CC), floori(P.z / CC))
	for i in range(-14, 15):
		for j in range(-14, 15):
			for e in _cell(c.x + i, c.y + j).ents:
				if e[0] != kind or _wet(kind, e[1], e[2], e[3], e[5]) < .5 or -e[2] < dmin: continue
				var d := Vector2(e[1] - P.x, e[3] - P.z).length()
				if d < bd:
					bd = d
					best = Vector3(e[1], e[2], e[3])
	return best

## (for the test scripts) how long filling the cells takes, cold and warm, in ms
func bench() -> Array:
	cell_cache.clear()
	var t0 := Time.get_ticks_usec()
	_fill()
	var t1 := Time.get_ticks_usec()
	_fill()
	var t2 := Time.get_ticks_usec()
	_check_wet()
	var t3 := Time.get_ticks_usec()
	_prefetch()
	var t4 := Time.get_ticks_usec()
	for q in 100: _prefetch()
	cell_c.x += 1
	var t5 := Time.get_ticks_usec()
	_fill()
	var t6 := Time.get_ticks_usec()
	cell_c.x -= 1
	_fill()
	return ["cold fill", (t1 - t0) / 1000.0, "warm fill", (t2 - t1) / 1000.0, "wet check", (t3 - t2) / 1000.0, "prefetch", (t4 - t3) / 1000.0, "step to the next cell", (t6 - t5) / 1000.0]
