class_name Rides
extends Node3D
## Quick routes down the basin: zip lines strung between towers from the shack toward the Mariana
## Trench, and waterslide chutes down the cliffs. Both are physical: gravity pulls you along, you
## swing under the trolley (or bank up the chute walls in the turns), and you can let go with
## Space and keep all your speed. Zip lines also winch you back up (G), so getting home is a ride
## too, never a teleport. Towers and chutes go up once the water has dropped away from them.

const G_ACC := 30.0       # the game's gravity
const TOWER_H := 13.5     # cable height at the top tower
const LOW_H := 3.6        # where the cable meets the next tower
const HANG := 2.25        # trolley to the robot's feet
const ZIP_DRAG := .0028   # air drag (sets the top speed: ~70 m/s on a steep line)
const ZIP_MAX := 95.0
const LIFT_V := 30.0      # the winch going back up
const CHUTE_R := 1.7      # chute radius

var towers: Array = []    # Vector3 bases
var segs: Array = []      # {a, b, A, B, sag, len, built, node, cable}
var slides: Array = []    # {pts, cum, len, built, node}
var ride := {}            # the ride in progress (empty when not riding)
var trolley: Node3D
var mat := {}
var _t := 0.0

func _ready() -> void:
	G.rides = self
	mat.post = _m(Color("f2efe6"))
	mat.paint = _m(Color("ff7a3d"))
	mat.dark = _m(Color("3a3f4a"), .6, .5)
	mat.cable = _m(Color("262a33"), .5, .7)
	mat.chute = _m(Color("2a93a8"))
	mat.chute_out = _m(Color("ffd23c"))
	var w := StandardMaterial3D.new()
	w.albedo_color = Color(.75, .95, 1, .35)
	w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.water = w
	_build_trolley()
	var t0 := Time.get_ticks_msec()
	if not _load_plan():
		_plan_zips()
		_plan_slides()
		_save_plan()
	print("rides: %d towers, %d slides ready in %d ms" % [towers.size(), slides.size(), Time.get_ticks_msec() - t0])

## the plan only depends on the baked world, so it's worked out once and kept (it took half a second
## at every start); bump PLAN_VER when the planning code changes
const PLAN_VER := 6
const PLAN_PATH := "user://rides_plan.json"
func _save_plan() -> void:
	var o := {"ver": PLAN_VER, "towers": towers.map(func(v): return [v.x, v.y, v.z]), "h": tower_h,
		"segs": segs.map(func(sg): return [sg.a, sg.b, [sg.A.x, sg.A.y, sg.A.z], [sg.B.x, sg.B.y, sg.B.z], sg.lift]),
		"slides": slides.map(func(sl): return Array(sl.pts).map(func(v): return [v.x, v.y, v.z]))}
	var f := FileAccess.open(PLAN_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(o))

func _load_plan() -> bool:
	if not FileAccess.file_exists(PLAN_PATH): return false
	var o = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	if typeof(o) != TYPE_DICTIONARY or int(o.get("ver", 0)) != PLAN_VER: return false
	towers = []
	for v in o.towers: towers.append(Vector3(v[0], v[1], v[2]))
	tower_h = o.h
	segs = []
	for e in o.segs:
		var A := Vector3(e[2][0], e[2][1], e[2][2])
		var B := Vector3(e[3][0], e[3][1], e[3][2])
		segs.append({"a": int(e[0]), "b": int(e[1]), "A": A, "B": B, "len": A.distance_to(B), "sag": A.distance_to(B) * .012, "lift": bool(e[4]), "built": false})
	slides = []
	for pl in o.slides:
		var pts := PackedVector3Array()
		for v in pl: pts.append(Vector3(v[0], v[1], v[2]))
		var cum := PackedFloat32Array([0.0])
		for i in range(1, pts.size()): cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
		slides.append({"pts": pts, "cum": cum, "len": cum[cum.size() - 1], "built": false})
	return true

func _build_trolley() -> void:
	trolley = Node3D.new()
	add_child(trolley)
	trolley.add_child(Assets.instance("zip_trolley")) # housing, grooved wheels, hand bar (build_misc.py)
	trolley.visible = false

func _m(c: Color, rough := .8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

# ---------------------------------------------------------------- planning
func _clear_line(A: Vector3, B: Vector3, sag: float) -> bool:
	for s in range(1, 40):
		var u := s / 40.0
		var p := A.lerp(B, u)
		p.y -= sag * 4 * u * (1 - u)
		var clear := 1.0 if u > .9 else 2.0 # (at the very end you're let down onto the ground)
		if G.ground_at(p.x, p.z) + clear > p.y - HANG: return false
	return true

const TOP_HS := [13.5, 22.0, 32.0, 46.0, 62.0, 85.0]
const LOW_HS := [3.6, 9.0, 16.0, 26.0]
var tower_h: Array = [] # each tower's height (tall enough for every cable on it)

## the lowest pair of anchor heights that lets a cable from p to q clear the ground (or [])
func _anchors(p: Vector3, q: Vector3, up: bool) -> Array:
	var dist := Vector2(p.x - q.x, p.z - q.z).length()
	for tot in 10:
		for ia in TOP_HS.size():
			var ib := tot - ia
			if ib < 0 or ib >= LOW_HS.size(): continue
			var ha: float = LOW_HS[ib] if up else TOP_HS[ia]
			var hb: float = TOP_HS[ia] if up else LOW_HS[ib]
			if _clear_line(p + Vector3(0, ha, 0), q + Vector3(0, hb, 0), dist * .012): return [ha, hb]
	return []

func _plan_zips() -> void:
	var tv := G.TRENCH
	var goal := Vector2(G.vX(tv), G.vZ(tv))
	var p := Vector3(52, 0, G.EZ(26))
	p.y = G.ground_at(p.x, p.z)
	towers = [p]
	tower_h = [TOWER_H]
	for _n in 60:
		var best := Vector3.INF
		var best_s := -INF
		var best_h: Array = []
		var lift := false
		var here := Vector2(p.x, p.z).distance_to(goal)
		for pass_i in 2: # first try going down; only if that's impossible, a winch line going up
			for a in 28:
				var ang := a / 28.0 * TAU
				# (a winch line up the face of a ridge can be short and steep)
				for dist in ([60.0, 100.0, 140.0, 180.0, 300.0, 450.0] if pass_i == 1 else [180.0, 300.0, 450.0, 650.0, 900.0, 1200.0]):
					var q := Vector3(p.x + cos(ang) * dist, 0, p.z + sin(ang) * dist)
					if absf(q.x) > G.HALF - 60 or absf(q.z) > G.HALF - 60: continue
					q.y = G.ground_at(q.x, q.z)
					var prog := here - Vector2(q.x, q.z).distance_to(goal)
					if prog < dist * (.1 if pass_i == 1 else .25): continue
					var down := p.y - q.y
					if pass_i == 0 and down < 8: continue # (across the flat abyssal plain, lines can be gentle)
					if pass_i == 1 and (down >= 8 or down < -900): continue
					var hh := _anchors(p, q, pass_i == 1)
					if hh.is_empty(): continue
					var sc := (down if pass_i == 0 else -down * .5) * 1.0 + prog * .7 - (float(hh[0]) + float(hh[1])) * 1.5
					if sc > best_s:
						best_s = sc
						best = q
						best_h = hh
			if best != Vector3.INF:
				lift = pass_i == 1
				break
		if best == Vector3.INF: break
		var i := towers.size() - 1
		towers.append(best)
		tower_h[i] = maxf(float(tower_h[i]), float(best_h[0]) + .8)
		tower_h.append(maxf(TOWER_H, float(best_h[1]) + .8))
		var A2: Vector3 = towers[i] + Vector3(0, best_h[0], 0)
		var B2: Vector3 = best + Vector3(0, best_h[1], 0)
		segs.append({"a": i, "b": i + 1, "A": A2, "B": B2, "len": A2.distance_to(B2), "sag": A2.distance_to(B2) * .012, "lift": lift, "built": false})
		p = best
		if Vector2(p.x, p.z).distance_to(goal) < 160 or p.y < -10500: break

## a chute down the fall line from p: it hugs the cliff, and stands on stilts where the cliff drops
## away faster than a slide should
func _chute_from(p: Vector3) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var y := G.ground_at(p.x, p.z) + .8
	var g := G.grad_at(p.x, p.z)
	if g.length() < .01: return pts
	var head := atan2(-g.y, -g.x)
	var x := p.x
	var z := p.z
	pts.append(Vector3(x, y, z))
	var STEP := 6.0
	var GRADE := .8
	for i in 120:
		# pick the heading that keeps the chute close to the ground at a slide-able grade: straight down
		# gentle slopes, slanting across steep ones (and turning gradually, so it flows)
		var gd := G.grad_at(x, z)
		var fall := atan2(-gd.y, -gd.x) if gd.length() > .05 else head
		var best_h := INF
		var best_c := INF
		var best_y := 0.0
		for k in range(-10, 11):
			var hd := head + k * .07
			var off := absf(atan2(sin(hd - fall), cos(hd - fall)))
			if off > 1.75: continue
			var nx := x + cos(hd) * STEP
			var nz := z + sin(hd) * STEP
			if absf(nx) > G.HALF - 20 or absf(nz) > G.HALF - 20: continue
			var gr := G.ground_at(nx, nz) + .8
			var ny := y - STEP * GRADE
			if gr > y - .3: continue # would have to climb
			var c := absf(maxf(gr, ny) - gr) + absf(k) * .25 + off * .5
			if c < best_c:
				best_c = c
				best_h = hd
				best_y = maxf(gr, ny)
		if best_h == INF: break
		head = best_h
		x += cos(head) * STEP
		z += sin(head) * STEP
		y = best_y
		if y - G.ground_at(x, z) > 18: break # stilts any taller than this look silly
		pts.append(Vector3(x, y, z))
	return pts

func _plan_slides() -> void:
	var picked: Array = []
	for ti in towers.size():
		var c: Vector3 = towers[ti]
		var best := Vector3.INF
		var bs := .9
		for a in 24:
			for r in [40.0, 90.0, 150.0, 220.0, 300.0]:
				var x: float = c.x + cos(a / 20.0 * TAU) * r
				var z: float = c.z + sin(a / 20.0 * TAU) * r
				if absf(x) > G.HALF - 40 or absf(z) > G.HALF - 40: continue
				var sl := G.slope_at(x, z)
				var gy := G.ground_at(x, z)
				if sl > bs and sl < 6.0 and absf(gy - c.y) < 80:
					bs = sl
					best = Vector3(x, gy, z)
		if best == Vector3.INF: continue
		var near := false
		for q in picked:
			if Vector2(q.x, q.z).distance_to(Vector2(best.x, best.z)) < 300: near = true
		if near: continue
		var pts := _chute_from(best)
		if pts.size() < 22 or pts[0].y - pts[pts.size() - 1].y < 50: continue
		# smooth the line a little so the turns flow
		for k in 2:
			var sm := pts.duplicate()
			for i in range(1, pts.size() - 1):
				var m: Vector3 = (pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4.0
				m.y = maxf(m.y, G.ground_at(m.x, m.z) + .7)
				sm[i] = m
			pts = sm
		var cum := PackedFloat32Array([0.0])
		for i in range(1, pts.size()): cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
		slides.append({"pts": pts, "cum": cum, "len": cum[cum.size() - 1], "built": false})
		picked.append(best)

# ---------------------------------------------------------------- when they go up
func announce() -> void:
	G.say("A zip line crew has started stringing cables down the basin. Look for the orange towers: E rides down, G winches you back up.", 9)

## a route opens once the chapter allows it and the water has gone from its start
func _start_dry(p: Vector3) -> bool:
	var w := G.water_at(p.x, p.z)
	return w.is_empty() or w[0] < p.y - .3

func usable(kind: String) -> bool:
	if kind == "zip": return int(G.S.get("chSeen", -1)) >= 2 # from the Continental Shelf on
	return int(G.S.get("chSeen", -1)) >= 3 # chutes from The Deep on

func update(dt: float, P) -> void:
	_t -= dt
	if _t <= 0:
		_t = 1.0
		var new_any := false
		# (one new route per second at most, so a whole chapter's worth never lands in one frame)
		var built_one := false
		if usable("zip"):
			for s in segs:
				if not s.built and _start_dry(towers[s.a]):
					_build_seg(s)
					new_any = s.a > 0
					built_one = true
					_t = .25
					break
		if usable("slide") and not built_one:
			for s in slides:
				if not s.built and _start_dry(s.pts[0]):
					_build_slide(s)
					new_any = true
					_t = .25
					break
		if new_any and P: G.popup("New route open: check the map for orange towers and chutes")
	_animate_cables(dt)

func _build_tower(i: int) -> void:
	if get_node_or_null("tower%d" % i): return
	var b: Vector3 = towers[i]
	var H: float = tower_h[i] if i < tower_h.size() else TOWER_H
	var g := Node3D.new()
	g.name = "tower%d" % i
	g.position = b
	add_child(g)
	var legs := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	# the legs: 4 m steel sections stacked to the tower's height on concrete footings; painted beams
	# at every storey and X-braces between them (Blender models: build_misc.py)
	for l in legs:
		var foot := Assets.instance("zip_foot")
		foot.position = l * .85
		g.add_child(foot)
		var leg := Node3D.new()
		leg.position = l * .85 + Vector3(0, .25, 0)
		leg.rotation = Vector3(-l.z * .02, 0, l.x * .02)
		g.add_child(leg)
		var L := H + .25
		var y := 0.0
		while y < L - .05:
			var sec := Assets.instance("zip_leg")
			sec.position.y = y
			sec.scale.y = minf(1.0, (L - y) / 4.0)
			leg.add_child(sec)
			y += 4.0
	var hs: Array = []
	var hh := 3.0
	while hh < H - 1.5:
		hs.append(hh)
		hh += 4.0
	for h in hs:
		for k in 4:
			var at := Vector3(0, h, 0) + Vector3(0, 0, .85).rotated(Vector3.UP, k * PI / 2)
			var br := Assets.instance("zip_beam")
			br.position = at
			br.rotation.y = k * PI / 2
			g.add_child(br)
			if h + 4.0 <= H - .6:
				var x := Assets.instance("zip_brace")
				x.position = at
				x.rotation.y = k * PI / 2
				g.add_child(x)
	# the deck (boards, rails, a pennant) and the pulley: Blender models (build_misc.py)
	var deck := Assets.instance("zip_deck")
	deck.position.y = H - .6
	g.add_child(deck)
	var wheel := Assets.instance("zip_pulley")
	wheel.position.y = H + .2
	wheel.rotation.x = PI / 2
	g.add_child(wheel)
	g.set_meta("wheel", wheel)
	var flag := Label3D.new()
	flag.text = "Zip line"
	flag.font_size = 40
	flag.pixel_size = .012
	flag.outline_size = 8
	flag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	flag.position.y = H + 2.4
	if G.ui_fonts and G.ui_fonts.has("baloo800"): flag.font = G.ui_fonts.baloo800
	g.add_child(flag)
	for q in 30: G.fx.emit(b + Vector3((randf() - .5) * 3, randf() * H, (randf() - .5) * 3), Vector3((randf() - .5) * 3, 2, (randf() - .5) * 3), .8, .25, Fx.DUST, -4, 1.5)

func _build_seg(s: Dictionary) -> void:
	s.built = true
	_build_tower(s.a)
	_build_tower(s.b)
	var g := Node3D.new()
	add_child(g)
	s.node = g
	var pieces: Array = []
	for i in 24:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = .05; cm.bottom_radius = .05; cm.height = 1.0; cm.radial_segments = 5
		m.mesh = cm
		m.material_override = mat.cable
		g.add_child(m)
		pieces.append(m)
	s.cable = pieces
	_shape_cable(s, -1.0, 0.0)

## lay the cable's pieces along its sag; a rider on it pulls it down into a V at the trolley
func _shape_cable(s: Dictionary, at: float, load: float) -> void:
	var n: int = s.cable.size()
	var prev := _cable_pt(s, 0.0, at, load)
	for i in n:
		var u := (i + 1.0) / n
		var p := _cable_pt(s, u, at, load)
		var m: MeshInstance3D = s.cable[i]
		var d := p - prev
		m.position = (p + prev) / 2
		m.scale = Vector3(1, d.length(), 1)
		if d.length() > .001:
			var up := d.normalized()
			var side := up.cross(Vector3.FORWARD if absf(up.z) < .9 else Vector3.RIGHT).normalized()
			m.basis = Basis(side, up, side.cross(up)).scaled(Vector3(1, d.length(), 1))
		prev = p

func _cable_pt(s: Dictionary, u: float, at: float, load: float) -> Vector3:
	var p: Vector3 = (s.A as Vector3).lerp(s.B, u)
	p.y -= float(s.sag) * 4 * u * (1 - u)
	if at >= 0: # the dip under the trolley, tapering to the towers
		var k := u / maxf(at, 1e-3) if u < at else (1 - u) / maxf(1 - at, 1e-3)
		p.y -= load * k
	return p

func _build_slide(s: Dictionary) -> void:
	s.built = true
	var pts: PackedVector3Array = s.pts
	var g := Node3D.new()
	add_child(g)
	s.node = g
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sw := SurfaceTool.new()
	sw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := 19
	var n := pts.size()
	# a rolled lip along both edges of the chute
	var lip := SurfaceTool.new()
	lip.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LS := 8
	for i in n:
		var fr := _frame(s, i)
		var c: Vector3 = pts[i] + fr[2] * CHUTE_R
		# the chute: teal, with a pale stripe every couple of metres (vertex colours)
		var band := int(floorf(float(s.cum[i]) / 1.6)) % 3 == 0
		var col := Color("f4f1ea") if band else Color("2a93a8")
		for k in ring:
			var a := lerpf(-1.75, 1.75, k / float(ring - 1))
			st.set_uv(Vector2(k / float(ring - 1), float(s.cum[i]) / 6.0))
			st.set_color(col if absf(a) > .45 else col.lerp(Color("bfe9f0"), .35)) # (paler where the water runs)
			st.set_normal(-(fr[1] * sin(a) - fr[2] * cos(a)))
			st.add_vertex(c + fr[1] * sin(a) * CHUTE_R - fr[2] * cos(a) * CHUTE_R)
		for sd in [-1.0, 1.0]:
			var a: float = 1.75 * sd
			var out: Vector3 = (fr[1] * sin(a) - fr[2] * cos(a)).normalized()
			var rim: Vector3 = c + out * (CHUTE_R + .06)
			var t: Vector3 = fr[0]
			var e1 := out
			var e2 := t.cross(out).normalized()
			for q in LS:
				var b := q * TAU / LS
				var nrm := e1 * cos(b) + e2 * sin(b)
				lip.set_normal(nrm)
				lip.add_vertex(rim + nrm * .12)
		for k in 3: # the water running down the middle
			var a := lerpf(-.5, .5, k / 2.0)
			sw.set_uv(Vector2(k / 2.0, float(s.cum[i]) / 4.0))
			sw.add_vertex(c + fr[1] * sin(a) * (CHUTE_R - .06) - fr[2] * cos(a) * (CHUTE_R - .06))
		if i % 8 == 4 and pts[i].y - G.ground_at(pts[i].x, pts[i].z) > 1.2: # stilts, with a cradle under the chute
			var cr := Assets.instance("slide_cradle")
			cr.basis = Basis(fr[1], fr[2], fr[1].cross(fr[2]))
			cr.position = pts[i]
			g.add_child(cr)
			for sd in [-1.0, 1.0]:
				var top: Vector3 = pts[i] + fr[1] * sd * 1.1 - fr[2] * .3
				var gy := G.ground_at(top.x, top.z) - .3
				var post := Assets.instance("slide_post")
				post.position = Vector3(top.x, gy, top.z)
				post.scale.y = maxf(.2, top.y - gy)
				g.add_child(post)
	for i in n - 1:
		for k in ring - 1:
			var a := i * ring + k
			st.add_index(a); st.add_index(a + ring); st.add_index(a + 1)
			st.add_index(a + 1); st.add_index(a + ring); st.add_index(a + ring + 1)
		for k in 2:
			var a := i * 3 + k
			sw.add_index(a); sw.add_index(a + 3); sw.add_index(a + 1)
			sw.add_index(a + 1); sw.add_index(a + 3); sw.add_index(a + 4)
	for i in n - 1:
		for sd in 2:
			for q in LS:
				var a := (i * 2 + sd) * LS + q
				var b := (i * 2 + sd) * LS + (q + 1) % LS
				var a2 := a + 2 * LS
				var b2 := b + 2 * LS
				lip.add_index(a); lip.add_index(a2); lip.add_index(b)
				lip.add_index(b); lip.add_index(a2); lip.add_index(b2)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var cm2: StandardMaterial3D = mat.chute.duplicate()
	cm2.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm2.albedo_color = Color.WHITE
	cm2.vertex_color_use_as_albedo = true
	mi.material_override = cm2
	g.add_child(mi)
	var lm := MeshInstance3D.new()
	lm.mesh = lip.commit()
	lm.material_override = mat.chute_out
	g.add_child(lm)
	var wi := MeshInstance3D.new()
	wi.mesh = sw.commit()
	wi.material_override = mat.water
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(wi)
	var sign := Label3D.new()
	sign.text = "Cliff slide"
	sign.font_size = 40
	sign.pixel_size = .012
	sign.outline_size = 8
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = pts[0] + Vector3(0, 4, 0)
	if G.ui_fonts and G.ui_fonts.has("baloo800"): sign.font = G.ui_fonts.baloo800
	g.add_child(sign)
	# an arch at the top, so the entrance is easy to spot
	var fr0 := _frame(s, 0)
	var arch := Assets.instance("slide_arch") # (build_misc.py)
	var side: Vector3 = fr0[1]
	side.y = 0
	side = side.normalized() if side.length() > .1 else Vector3.RIGHT
	arch.basis = Basis(side, Vector3.UP, side.cross(Vector3.UP))
	arch.position = pts[0]
	g.add_child(arch)
	var landing := Assets.instance("slide_deck") # a little plank landing behind the arch
	landing.basis = arch.basis.rotated(Vector3.UP, PI) # (it reaches back, away from the drop)
	landing.position = pts[0] + Vector3(0, .05, 0)
	g.add_child(landing)

## tangent, side and up at a chute point
func _frame(s: Dictionary, i: int) -> Array:
	var pts: PackedVector3Array = s.pts
	var a: Vector3 = pts[maxi(i - 1, 0)]
	var b: Vector3 = pts[mini(i + 1, pts.size() - 1)]
	var t := (b - a).normalized()
	var side := t.cross(Vector3.UP).normalized()
	if side.length() < .5: side = Vector3.RIGHT
	var up := side.cross(t).normalized()
	return [t, side, up]

# ---------------------------------------------------------------- finding them
func _near_zip(P, up: bool) -> Dictionary:
	for s in segs:
		if not s.built: continue
		var base: Vector3 = towers[s.b if up else s.a]
		if Vector2(base.x - P.x, base.z - P.z).length() < 3.2 and absf(P.y - base.y) < 3: return s
	return {}

func _near_slide(P) -> Dictionary:
	for s in slides:
		if not s.built: continue
		var p0: Vector3 = s.pts[0]
		if Vector2(p0.x - P.x, p0.z - P.z).length() < 3.5 and absf(P.y - p0.y) < 3: return s
	return {}

func hint(P) -> String:
	if not ride.is_empty():
		return "Space: let go · A/D: swing" if ride.kind == "zip" else ("Space: let go" if ride.kind == "lift" else "A/D: lean into the turns · Space: jump out")
	var d := _near_zip(P, false)
	var u := _near_zip(P, true)
	if not d.is_empty() or not u.is_empty():
		var parts: Array = []
		if not d.is_empty(): parts.append(("E: winch up to " if d.lift else "E: zip down to ") + "%s m" % G.fmt_int(roundi(towers[d.b].y)))
		if not u.is_empty(): parts.append("G: winch back up to %s m" % G.fmt_int(roundi(towers[u.a].y)))
		return " · ".join(parts)
	if not _near_slide(P).is_empty(): return "E: take the cliff slide"
	return ""

func nearest_start(P, kind: String):
	var best = null
	var bd := INF
	if kind == "zip":
		for s in segs:
			if not s.built: continue
			var b: Vector3 = towers[s.a]
			var d := Vector2(b.x - P.x, b.z - P.z).length()
			if d < bd:
				bd = d
				best = [b + Vector3(0, float(tower_h[s.a]) + 3, 0), "Zip line"]
	else:
		for s in slides:
			if not s.built: continue
			var b: Vector3 = s.pts[0]
			var d := Vector2(b.x - P.x, b.z - P.z).length()
			if d < bd:
				bd = d
				best = [b + Vector3(0, 4, 0), "Cliff slide"]
	return best

## for the map
func map_lines() -> Array:
	var out: Array = []
	for s in segs:
		if s.built: out.append([s.A, s.B, "zip"])
	for s in slides:
		if s.built: out.append([s.pts[0], s.pts[s.pts.size() - 1], "slide"])
	return out

# ---------------------------------------------------------------- riding
func try_start(P, up: bool) -> bool:
	if not ride.is_empty(): return false
	var s := _near_zip(P, up)
	if not s.is_empty():
		var going_up: bool = up or s.lift
		ride = {"kind": "lift" if going_up else "zip", "seg": s, "u": 1.0 if up else 0.0, "v": 0.0, "hoist": 0.0, "phi": 0.0, "dphi": 0.0, "th": 0.0, "dth": 0.0, "dir": -1.0 if up else 1.0}
		P.ride = ride
		P.vx = 0; P.vz = 0; P.vy = 0
		G.sfx.play("grab")
		return true
	var sl := _near_slide(P)
	if not sl.is_empty():
		ride = {"kind": "slide", "sl": sl, "s": 0.0, "v": 6.0, "bank": 0.0, "dbank": 0.0}
		P.ride = ride
		G.sfx.play("whoosh")
		return true
	return false

func _end(P, launch: Vector3, flip := false) -> void:
	var k: String = ride.kind
	trolley.visible = false
	ride = {}
	P.ride = null
	P.vx = launch.x; P.vz = launch.z; P.vy = launch.y
	P.onG = false
	P.airT = .4
	if flip: G.robot.AN.flip = 1
	G.sfx.set_loop("zip", 0)
	G.sfx.set_loop("rush", 0)
	G.cam_extra = 0.0
	if k == "zip": G.S.zipRides = int(G.S.get("zipRides", 0)) + 1
	if k == "slide": G.S.slideRides = int(G.S.get("slideRides", 0)) + 1

func drive(P, dt: float) -> void:
	if ride.is_empty():
		P.ride = null
		return
	if ride.kind == "slide": _drive_slide(P, dt)
	else: _drive_zip(P, dt)

func _drive_zip(P, dt: float) -> void:
	var s: Dictionary = ride.seg
	var lift: bool = ride.kind == "lift"
	var L: float = s.len
	# first the hoist: up the tower to the cable (or, for the winch, up to the low anchor)
	if ride.hoist < 1.0:
		var ah: float = _cable_pt(s, ride.u, -1, 0).y - towers[s.b if ride.u > .5 else s.a].y
		ride.hoist = minf(1.0, ride.hoist + dt / (.4 + ah / 28.0))
		var anchor := _cable_pt(s, ride.u, -1, 0)
		var base: Vector3 = towers[s.b if ride.u > .5 else s.a]
		var p0 := Vector3(base.x, base.y, base.z)
		var tgt := anchor - Vector3(0, HANG, 0)
		var k := G.smooth(ride.hoist)
		P.x = lerpf(p0.x, tgt.x, k); P.z = lerpf(p0.z, tgt.z, k); P.y = lerpf(p0.y, tgt.y, k)
		_face_along(P, s, ride.dir)
		if ride.hoist >= 1.0:
			ride.v = 4.0 if not lift else LIFT_V * .3
			G.sfx.play("click")
		return
	if ride.get("lower", false):
		ride.lt += dt / (.5 + (ride.ly0 - G.ground_at(P.x, P.z)) / 25.0)
		var gy0 := G.ground_at(P.x, P.z)
		P.y = lerpf(ride.ly0, gy0, G.smooth(minf(ride.lt, 1.0)))
		P.vx = 0; P.vz = 0; P.vy = 0
		if ride.lt >= 1.0:
			_end(P, Vector3.ZERO)
			G.sfx.play("click")
		return
	var du := .002
	var a := _cable_pt(s, clampf(ride.u - du, 0, 1), -1, 0)
	var b := _cable_pt(s, clampf(ride.u + du, 0, 1), -1, 0)
	var T := (b - a).normalized() * float(ride.dir)
	var acc := 0.0
	if lift: # the winch pulls at a steady speed (with a little surge as it bites)
		var want := LIFT_V * (1 + .1 * sin(G.time * 3))
		acc = (want - ride.v) * 2.5
	else:
		acc = -G_ACC * T.y - ZIP_DRAG * ride.v * absf(ride.v) - .8
	ride.v = clampf(ride.v + acc * dt, 0.0, ZIP_MAX)
	ride.u += float(ride.dir) * ride.v * dt / L
	# the pendulum: you swing back when it speeds up, forward when it brakes; A/D swing you sideways
	var r := (1.0 if G.key(KEY_D) else 0.0) - (1.0 if G.key(KEY_A) else 0.0)
	ride.dphi += (-(G_ACC / HANG) * sin(ride.phi) - acc / HANG * cos(ride.phi) * .55 - 1.3 * ride.dphi) * dt
	ride.phi = clampf(ride.phi + ride.dphi * dt, -1.1, 1.1)
	var gust := sin(G.time * 1.3 + ride.u * 20) * .6 * clampf(ride.v / 40, 0, 1)
	ride.dth += (-(G_ACC / HANG) * sin(ride.th) + r * 7.0 + gust - 1.0 * ride.dth) * dt
	ride.th = clampf(ride.th + ride.dth * dt, -1.2, 1.2)
	var u := clampf(ride.u, 0, 1)
	var load = 1.2 + ride.v * .02
	_shape_cable(s, u, load)
	var trolley := _cable_pt(s, u, u, load)
	var F := Vector3(T.x, 0, T.z).normalized()
	var S := F.cross(Vector3.UP).normalized()
	var hang := Vector3(0, -HANG, 0).rotated(S, -ride.phi).rotated(F, ride.th)
	var feet := trolley + hang
	P.x = feet.x; P.y = feet.y; P.z = feet.z
	P.vx = T.x * ride.v; P.vz = T.z * ride.v; P.vy = T.y * ride.v
	_face_along(P, s, ride.dir)
	ride.trolley = trolley
	# speed you can feel: wind, sparks off the trolley, the view widening, the cable humming
	var sp: float = ride.v
	G.cam_extra = clampf(sp / 50, 0, 1) * 3.0
	G.ride_fov = clampf((sp - 12) / 60, 0, 1) * 14
	G.sfx.set_loop("zip", clampf(sp / 50, .15, .9))
	G.sfx.set_loop_pitch("zip", .6 + sp / 55)
	if sp > 25 and randf() < dt * sp * .6:
		G.fx.emit(trolley, Vector3((randf() - .5) * 3, randf() * 2, (randf() - .5) * 3) - T * 4, .35, .07, Fx.GOLD, -20, 1)
	if sp > 20 and randf() < dt * 25: G.fx.emit(feet + Vector3((randf() - .5) * 3, 1 + randf() * 2, (randf() - .5) * 3), -T * sp * .4, .25, .08, Fx.SPEED, 0, 0)
	if sp > 45: G.cam_shake = maxf(G.cam_shake, .04 * sp / 90)
	var wheel = get_node_or_null("tower%d" % (s.a if ride.dir > 0 else s.b))
	if wheel: wheel.get_meta("wheel").rotation.y += sp * dt * .5
	# let go: you keep all your speed, plus the swing
	if P.jump_buf > 0:
		P.jump_buf = 0
		var swing = S * ride.dth * HANG * .6 + F * ride.dphi * HANG * .4
		_shape_cable(s, -1, 0)
		_end(P, T * ride.v + swing + Vector3(0, 4, 0))
		G.sfx.play("jump")
		return
	# the end of the line
	if (ride.dir > 0 and ride.u >= 1.0) or (ride.dir < 0 and ride.u <= 0.0):
		_shape_cable(s, -1, 0)
		if lift:
			var top: Vector3 = towers[s.b if ride.dir > 0 else s.a]
			P.x = top.x + 1.6; P.z = top.z; P.y = G.ground_at(top.x + 1.6, top.z) + .5
			_end(P, Vector3.ZERO)
			G.say("Winched back up to %s m." % G.fmt_int(roundi(top.y)), 3)
		elif sp > 24: # slamming into the brake bumper flings you on (and over)
			G.sfx.play("boing")
			G.cam_shake = .35
			for q in 24: G.fx.emit(trolley, Vector3((randf() - .5) * 8, randf() * 6, (randf() - .5) * 8), .5, .12, Fx.GOLD, -20, 1)
			_end(P, T * sp * .55 + Vector3(0, 9, 0), true)
			G.popup("Brake bumper! WHEEE")
		else:
			# let down gently to the ground from the anchor
			var gy := G.ground_at(P.x, P.z)
			if P.y - gy > 3.0:
				ride.lower = true
				ride.ly0 = P.y
				ride.lt = 0.0
			else:
				_end(P, T * sp * .3 + Vector3(0, 2, 0))
				G.sfx.play("click")

func _face_along(P, s: Dictionary, dir: float) -> void:
	var d: Vector3 = (s.B - s.A) * dir
	P.face = G.ang_lerp(P.face, atan2(d.x, d.z), .2)

func _slide_at(sl: Dictionary, sd: float) -> Array: # [point, tangent, curvature (signed, per m)]
	var cum: PackedFloat32Array = sl.cum
	var pts: PackedVector3Array = sl.pts
	var i := 0
	var lo := 0
	var hi := cum.size() - 1
	while hi - lo > 1:
		var m := (lo + hi) / 2
		if cum[m] <= sd: lo = m
		else: hi = m
	i = lo
	var j := mini(i + 1, pts.size() - 1)
	var f := clampf((sd - cum[i]) / maxf(cum[j] - cum[i], 1e-4), 0, 1)
	var p := pts[i].lerp(pts[j], f)
	var t := (pts[j] - pts[i]).normalized()
	var k0 := maxi(i - 2, 0)
	var k1 := mini(i + 3, pts.size() - 1)
	var h0 := atan2(pts[i].x - pts[k0].x, pts[i].z - pts[k0].z)
	var h1 := atan2(pts[k1].x - pts[i].x, pts[k1].z - pts[i].z)
	var dh := atan2(sin(h1 - h0), cos(h1 - h0))
	var curv := dh / maxf(cum[k1] - cum[k0], 1.0)
	return [p, t, curv]

func _drive_slide(P, dt: float) -> void:
	var sl: Dictionary = ride.sl
	var q := _slide_at(sl, ride.s)
	var T: Vector3 = q[1]
	var acc = -G_ACC * T.y - .009 * ride.v * ride.v - 1.2
	ride.v = clampf(ride.v + acc * dt, 3.0, 62.0)
	ride.s += ride.v * dt
	# bank up the chute wall in the turns: the faster and tighter, the higher you ride
	var r := (1.0 if G.key(KEY_D) else 0.0) - (1.0 if G.key(KEY_A) else 0.0)
	var lat: float = ride.v * ride.v * float(q[2])
	var want := atan2(lat, G_ACC) + r * .35
	ride.dbank += ((want - ride.bank) * 30.0 - 6.0 * ride.dbank) * dt
	ride.bank = clampf(ride.bank + ride.dbank * dt, -1.55, 1.55)
	var side := T.cross(Vector3.UP).normalized()
	var up := side.cross(T).normalized()
	var c: Vector3 = q[0] + up * CHUTE_R
	var pos := c + side * sin(ride.bank) * CHUTE_R * .92 - up * cos(ride.bank) * CHUTE_R * .92
	P.x = pos.x; P.y = pos.y; P.z = pos.z
	P.vx = T.x * ride.v; P.vy = T.y * ride.v; P.vz = T.z * ride.v
	P.face = G.ang_lerp(P.face, atan2(T.x, T.z), .3)
	ride.side = side
	var sp: float = ride.v
	G.cam_extra = clampf(sp / 50, 0, 1) * 2.0
	G.ride_fov = clampf((sp - 10) / 50, 0, 1) * 12
	G.sfx.set_loop("rush", clampf(sp / 40, .2, .9))
	G.sfx.set_loop_pitch("rush", .7 + sp / 70)
	if randf() < dt * 30: G.fx.emit(pos + Vector3(0, .2, 0), Vector3((randf() - .5) * 2, 1.5 + randf() * 2, (randf() - .5) * 2) - T * 3, .5, .16, Fx.FOAM, -12, 1)
	if sp > 30 and randf() < dt * 20: G.fx.emit(pos + Vector3((randf() - .5) * 2, 1 + randf(), (randf() - .5) * 2), -T * sp * .4, .25, .08, Fx.SPEED, 0, 0)
	if absf(ride.bank) > 1.4 and sp > 38: # too fast for the turn: over the wall you go
		G.popup("Wipeout!")
		G.sfx.play("boing")
		G.cam_shake = .3
		_end(P, T * sp * .6 + side * signf(ride.bank) * 10 + Vector3(0, 8, 0), true)
		return
	if P.jump_buf > 0:
		P.jump_buf = 0
		_end(P, T * sp + up * 7)
		G.sfx.play("jump")
		return
	if ride.s >= float(sl.len) - .5: # off the lip
		G.sfx.play("whoosh")
		for k in 30: G.fx.emit(pos, Vector3((randf() - .5) * 6, 2 + randf() * 5, (randf() - .5) * 6) + T * sp * .3, .7, .2, Fx.WATER, -14, 1)
		_end(P, T * sp + Vector3(0, 5 + sp * .1, 0), sp > 45)

## the robot's pose while riding (after his normal animation)
func pose(dt: float, P) -> void:
	trolley.visible = not ride.is_empty() and ride.kind != "slide" and ride.has("trolley")
	if trolley.visible:
		var sg: Dictionary = ride.seg
		var d: Vector3 = (sg.B - sg.A).normalized()
		trolley.position = ride.trolley
		trolley.basis = Basis.looking_at(d, Vector3.UP)
	if ride.is_empty() or not P.ride: return
	var R = G.robot
	var rig: Node3D = R.part("rig")
	if ride.kind == "slide":
		var b: float = ride.bank
		rig.rotation = Vector3(-.75, 0, -b * .8)
		R.part("legs.0").rotation = Vector3(-1.45, 0, .1)
		R.part("legs.1").rotation = Vector3(-1.45, 0, -.1)
		var w := sin(G.time * 9) * .15
		R.part("arms.0").rotation = Vector3(-2.6 + w, 0, -.7)
		R.part("arms.1").rotation = Vector3(-2.6 - w, 0, .7)
		R.AN.happy = .5
		return
	if ride.hoist < 1.0 and ride.kind != "lift": return
	rig.rotation = Vector3(-float(ride.phi) * .9, 0, float(ride.th) * .9)
	R.part("arms.0").rotation = Vector3(-3.05, 0, -.15)
	R.part("arms.1").rotation = Vector3(-3.05, 0, .15)
	var kick := sin(G.time * 4) * .25 * clampf(float(ride.v) / 30, 0, 1)
	R.part("legs.0").rotation = Vector3(-.35 + kick, 0, .05)
	R.part("legs.1").rotation = Vector3(-.35 - kick, 0, -.05)
	if float(ride.v) > 30: R.AN.happy = .5

func _animate_cables(_dt: float) -> void:
	pass

func reset() -> void:
	ride = {}
	for s in segs:
		if s.get("node"): s.node.queue_free()
		s.erase("node")
		s.built = false
	for s in slides:
		if s.get("node"): s.node.queue_free()
		s.erase("node")
		s.built = false
	for c in get_children(): if String(c.name).begins_with("tower"): c.queue_free()
