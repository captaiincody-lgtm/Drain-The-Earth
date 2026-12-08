class_name Depot
extends Node3D
## The depot (it grows every time it fills), its label, the machines you can see working, the radio,
## secrets on the sea floor and field pumps.

var depot_y := 0.0
var stage_i := -1
var cur := {}
var old := {}
var stage_t := 1.0
var label: Sprite3D
var label_vp: SubViewport
var label_panel: Control
var lbl_key := ""
var radio_pos := Vector3.ZERO
var radio_spin := 0.0
var torch_light: OmniLight3D
var interns: Array = []
var pipe: MeshInstance3D
var pipe_key := ""
var pipe_target := -1
var pipe_mat: StandardMaterial3D
var pump_nodes: Array = []
var secrets: Array = []
var birds: Array = []
var _lbl_pct := ""
var _lbl_name := ""

func dep_c() -> Vector2: return Vector2(6, G.EZ(17))

func _ready() -> void:
	G.depot = self
	var M: Models = G.models
	depot_y = G.ground_at(dep_c().x, dep_c().y)
	radio_pos = Vector3(M.D.radio[0], M.D.radio[1], M.D.radio[2])
	torch_light = OmniLight3D.new()
	torch_light.light_color = Color("ff9a40")
	torch_light.light_energy = 1.2
	torch_light.omni_range = 22
	torch_light.omni_attenuation = 2
	torch_light.position = Vector3(6, 5, G.EZ(33))
	add_child(torch_light)
	for i in 6:
		var keys := {}
		var g := M.build(M.D.intern, keys)
		g.visible = false
		add_child(g)
		var r := {"g": g}
		for k in keys: r[k.substr(2)] = keys[k]
		r["scoop"].visible = false
		interns.append(r)
	pipe_mat = StandardMaterial3D.new()
	pipe_mat.albedo_color = Color("3f9a4c") # a green garden hose (it was a dark tube along the deck)
	pipe_mat.metallic = 0.0
	pipe_mat.roughness = .55
	for s in M.D.secrets:
		var d: Dictionary = s.duplicate()
		d.mesh = G.keys.get("sec." + str(int(s.id)))
		# (they were placed on the old sea floor: set them back down on this one)
		var gy := G.ground_at(float(s.x), float(s.z))
		if d.mesh is Node3D: (d.mesh as Node3D).position.y += gy - float(s.y)
		d.y = gy
		_dress_secret(int(s.id), d.mesh)
		d.found = false
		secrets.append(d)
	# gulls
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/bird.gdshader")
	G.keys.birds.material_override = bm
	for i in 18: birds.append({"r": 20 + randf() * 70, "a": randf() * 6.28, "s": .15 + randf() * .25, "y": 14 + randf() * 16, "cx": (randf() - .5) * 240, "cz": G.EZ(150) + randf() * 90})
	_make_label()
	_make_fires()
	# a hydrothermal chimney at each vent, its mouth where the bubbles and smoke come out (build_misc.py)
	for v in M.D.vents:
		v[1] = G.ground_at(float(v[0]), float(v[2])) + 4.5 # (the mouth, about 4.5 m up, on this sea floor)
		var ch := Assets.instance("vent_chimney")
		ch.position = Vector3(v[0], v[1], v[2])
		ch.rotation.y = v[0] * .37
		ch.scale = Vector3(1.3, 1.6, 1.3) # (the vents puff about 4.5 m above the sea floor: reach down into it)
		add_child(ch)

var fires: Array = []
var torch_lights: Array = []

func _process(_dt: float) -> void:
	var t := G.time
	for i in torch_lights.size():
		var L: OmniLight3D = torch_lights[i]
		var fl := .8 + .12 * sin(t * 11 + i * 3) + .08 * sin(t * 23.7 + i * 7) + .05 * sin(t * 41 + i)
		L.light_energy = (.5 + 2.2 * G.night + .8 * G.dusk) * fl
		L.omni_range = 7 + 5 * G.night
## the torch flames: a noise-driven fire sheet (two, crossed) instead of the old solid cone
func _make_fires() -> void:
	var sh := load("res://shaders/fire.gdshader")
	for i in 5:
		var f: Node3D = G.keys["flame." + str(i)]
		f.visible = false
		var base := f.global_position - Vector3(0, .28, 0)
		for layer in 2:
			var m := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(.72, 1.05) if layer == 0 else Vector2(.5, .75)
			q.center_offset = Vector3(0, q.size.y / 2, 0)
			m.mesh = q
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("seed", i * 13.7 + layer * 5.3)
			mat.set_shader_parameter("strength", 1.0 if layer == 0 else .8)
			mat.render_priority = 4
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.extra_cull_margin = 4
			add_child(m)
			m.global_position = base
		fires.append(base)
		# and a real light, flickering, that matters most after dark
		var L := OmniLight3D.new()
		L.light_color = Color("ff9a45")
		L.omni_range = 9
		L.omni_attenuation = 1.4
		L.shadow_enabled = false
		add_child(L)
		L.global_position = base + Vector3(0, .5, 0)
		torch_lights.append(L)

func _make_label() -> void:
	label_vp = SubViewport.new()
	label_vp.size = Vector2i(512, 170)
	label_vp.transparent_bg = true
	label_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(label_vp)
	label_panel = Control.new()
	label_panel.size = Vector2(512, 170)
	label_panel.draw.connect(_draw_label)
	label_vp.add_child(label_panel)
	label = Sprite3D.new()
	label.texture = label_vp.get_texture()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 10
	label.shaded = false
	label.double_sided = true
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(label)

func _draw_label() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(4 / 255.0, 18 / 255.0, 32 / 255.0, .82)
	sb.set_corner_radius_all(26)
	label_panel.draw_style_box(sb, Rect2(6, 6, 500, 158))
	var f1: Font = G.ui_fonts.inter700 if G.ui_fonts else ThemeDB.fallback_font
	var f2: Font = G.ui_fonts.baloo800 if G.ui_fonts else ThemeDB.fallback_font
	label_panel.draw_string(f1, Vector2(6, 60), _lbl_pct, HORIZONTAL_ALIGNMENT_CENTER, 500, 34, Color("9fe0ff"))
	label_panel.draw_string(f2, Vector2(6, 124), _lbl_name, HORIZONTAL_ALIGNMENT_CENTER, 500, 46, Color.WHITE)

# ---------------------------------------------------------------- stages
func stage_r() -> float: return float(cur.r) if cur else 1.7
func dump_point() -> Vector2: return Vector2(cur.dump.x, cur.dump.z)
func pour_point() -> Vector3: return Vector3(cur.pour.x, cur.pour.y, cur.pour.z)

func set_stage(i: int, anim: bool) -> void:
	if cur:
		if anim: old = cur
		else: cur.g.queue_free()
	var M: Models = G.models
	var d: Dictionary = M.D.stages[i]
	var keys := {}
	var g := M.build(d.node, keys)
	add_child(g)
	_restyle_stage(i, d.node, g)
	var wm: Node3D = keys["ST.wm"]
	wm.scale.y = .001
	if wm is GeometryInstance3D: (wm as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cur = {"g": g, "wm": wm, "full": float(d.full), "r": float(d.r), "lab": float(d.lab), "dump": d.dump, "pour": d.pour}
	G.col_stage = d.col.duplicate(true)
	stage_i = i
	stage_t = 0.0 if anim else 1.0
	g.scale = Vector3.ONE * (.01 if anim else 1.0)
	if anim:
		G.sfx.play("level")
		G.sfx.fanfare(true)
		G.say("Depot upgraded: %s!" % G.STAGES[i][1], 5)
		if G.world_life: G.world_life.fireworks(g.global_position + Vector3(0, 6, 0), 10 if G.night > .4 else 5)
		if G.main: G.main.swoop(g.global_position, float(d.r))
		var c := g.position
		for q in 120: G.fx.emit(Vector3(c.x + (randf() - .5) * 4, c.y + 2 + randf() * 3, c.z - 3 + (randf() - .5) * 4), Vector3((randf() - .5) * 10, 8 + randf() * 10, (randf() - .5) * 10), 2.2, .35, Fx.CONF[randi() % 5], -14, .6)

## the Blender-made stage (models/stage_N.glb) in place of the old boxy one: the old meshes hide, except
## the rising water, and the Olympic pool's loungers, umbrellas, lifeguard chair and diving board, and
## the chutes, which the new models don't remake
const STAGE_KEEP := {5: [275, 276, 277, 278, 279, 280, 281, 282, 283, 284, 285, 286, 287, 288, 289, 290, 291, 292, 293, 294, 295, 296, 297, 298, 299, 300, 301, 302, 304, 305, 306, 307], 6: [317, 318, 319, 320]}
func _restyle_stage(i: int, dn: Dictionary, g: Node3D) -> void:
	if not ResourceLoader.exists("res://models/stage_%d.glb" % i): return
	var keep: Array = STAGE_KEEP.get(i, [])
	if i >= 7: # the silos: keep only their chute (the last mesh drawn at the stage's origin)
		for c in dn.ch:
			if c.get("t", "") == "m" and int(c.get("mt", -1)) not in [68, 71] and Array(c.get("p", [1, 1, 1])) == [0, 0, 0] and _gb_minx(int(c.g)) < -4.0: keep.append(int(c.g))
	_hide_old(dn, g, keep)
	var m := Assets.instance("stage_%d" % i)
	g.add_child(m)
	g.set_meta("model", m)

func _gb_minx(gi: int) -> float:
	var P: PackedFloat32Array = G.models.f32(G.models.D.geos[gi].pos)
	var mn := INF
	for q in range(0, P.size(), 3): mn = minf(mn, P[q])
	return mn

func _hide_old(dn: Dictionary, n: Node, keep: Array) -> void:
	var kids := n.get_children()
	var chs: Array = dn.get("ch", [])
	for q in mini(kids.size(), chs.size()):
		var c: Dictionary = chs[q]
		if c.get("t", "") == "m":
			if String(c.get("k", "")) != "ST.wm" and int(c.get("g", -1)) not in keep: kids[q].visible = false
		else: _hide_old(c, kids[q], keep)

func update_depot(dt: float) -> void:
	update_drain()
	update_screen(dt)
	_pop_tick(dt)
	var i := G.stage_idx()
	if i != stage_i: set_stage(i, stage_i >= 0)
	if stage_t < 1:
		stage_t = minf(1, stage_t + dt * 1.6)
		var t := stage_t
		var e := 1 + sin(t * PI * 1.5) * (1 - t) * .5
		cur.g.scale = Vector3.ONE * maxf(.01, G.smooth(t) * e)
		if old:
			var s := maxf(.001, 1 - t * 2.5)
			old.g.scale = Vector3.ONE * s
			if s <= .002:
				old.g.queue_free()
				old = {}
	var f := clampf(G.S.D / G.STAGES[i][0], 0, 1)
	cur.wm.scale.y = G.damp(cur.wm.scale.y, maxf(.001, f * cur.full), 6, dt)
	var gp: Vector3 = cur.g.position
	label.position = Vector3(gp.x, depot_y + cur.lab * cur.g.scale.y + .6, gp.z)
	var sc := maxf(3.5, minf(12, cur.lab * .9))
	label.pixel_size = sc / 512.0
	var key := str(i) + "|" + str(floori(f * 100)) + ("|c%d" % floori(float(G.S.get("cleanKg", 0.0)) * 1000) if G.clean else "")
	if key != lbl_key:
		lbl_key = key
		_lbl_pct = "Complete" if i == G.STAGES.size() - 1 and f >= 1 else str(floori(f * 100)) + "% full"
		_lbl_name = G.STAGES[i][1]
		if G.clean: # (Clean the Earth: the depot is the recycling)
			_lbl_pct = Clean.kg_txt(float(G.S.get("cleanKg", 0.0))) + " recycled"
			_lbl_name = "Recycling"
		label_panel.queue_redraw()
		label_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if i == 3 and f > .05 and randf() < .3: G.fx.emit(Vector3(gp.x + (randf() - .5) * 2, depot_y + .1 + f * .82, gp.z + (randf() - .5) * 2), Vector3(0, 1.5, 0), .6, .12, Fx.FOAM, 0, 1, 1)

# ---------------------------------------------------------------- the radio
func near_radio(P) -> bool:
	return Vector2(P.x - radio_pos.x, P.z - radio_pos.z).length() < 3 and absf(P.y - G.ground_at(radio_pos.x, radio_pos.z)) < 2.5

static func on_boardwalk(x: float, z: float) -> bool: return Fx.on_boardwalk(x, z)

# ---------------------------------------------------------------- machines (visual)
## the wet sea vertex closest to the depot: searched ring by ring outward from the depot
## (scanning every sea vertex each second caused a visible hitch)
var _nsc_key := ""
var _nsc := -1
func nearest_sea_cell() -> int:
	if G.sea == null: return -1
	var key := str(G.sea.slot) + "|" + str(snappedf(G.sea.L, 1.0))
	if key == _nsc_key and _nsc >= 0 and G.is_wet(_nsc): return _nsc
	# the sea only ever recedes, so the nearest wet cell can't be closer than last time: start the
	# ring search just inside last time's distance instead of at the depot (it was searching tens of
	# thousands of cells every second once the sea was far away)
	# first look close to last time's answer: the shore moves a little at a time, so it's almost
	# always within a few cells of where it was (a full search only if that finds nothing)
	if _nsc >= 0:
		var pi := _nsc % G.GN
		var pj := _nsc / G.GN
		var dpl := dump_point()
		var lb := -1
		var lbd := 1e18
		for j in range(maxi(0, pj - 8), mini(G.GN, pj + 9)):
			for i in range(maxi(0, pi - 8), mini(G.GN, pi + 9)):
				var k: int = j * G.GN + i
				if G.lake_owner[k] == G.sea.slot and G.is_wet(k):
					var d := pow(G.vX(k) - dpl.x, 2) + pow(G.vZ(k) - dpl.y, 2)
					if d < lbd:
						lbd = d
						lb = k
		if lb >= 0:
			_nsc_key = key
			_nsc = lb
			return lb
	var r0 := 0
	if _nsc >= 0:
		var dp0 := dump_point()
		r0 = maxi(0, floori(Vector2(G.vX(_nsc) - dp0.x, G.vZ(_nsc) - dp0.y).length() / G.CELL / 1.42) - 2)
	_nsc_key = key
	var dp := dump_point()
	var ci := clampi(roundi((dp.x + G.HALF) / G.CELL), 0, G.GN - 1)
	var cj := clampi(roundi((dp.y + G.HALF) / G.CELL), 0, G.GN - 1)
	var slot: int = G.sea.slot
	var best := -1
	var bd := 1e18
	for r in range(r0, G.GN):
		# a ring r cells out can't hold anything closer than (r - 1) cells
		if best >= 0 and pow((r - 1) * G.CELL, 2) > bd: break
		for j in range(cj - r, cj + r + 1):
			if j < 0 or j >= G.GN: continue
			var edge: bool = j == cj - r or j == cj + r
			var step: int = 1 if edge else 2 * r
			var i := ci - r
			while i <= ci + r:
				if i >= 0 and i < G.GN:
					var k: int = j * G.GN + i
					if G.lake_owner[k] == slot and G.is_wet(k):
						var dx := G.vX(k) - dp.x
						var dz := G.vZ(k) - dp.y
						var d := dx * dx + dz * dz
						if d < bd:
							bd = d
							best = k
				if step <= 0: break
				i += step
	_nsc = best
	return best

func _tube(pts: PackedVector3Array, r: float, seg := 8) -> ArrayMesh:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	var n := pts.size()
	for i in n:
		var a := pts[maxi(0, i - 1)]
		var b := pts[mini(n - 1, i + 1)]
		var t := (b - a).normalized()
		var nn := t.cross(Vector3.RIGHT if absf(t.y) > .95 else Vector3.UP).normalized()
		var bb := t.cross(nn)
		for j in seg:
			var an := float(j) / seg * TAU
			var o := nn * cos(an) + bb * sin(an)
			pos.append(pts[i] + o * r)
			nrm.append(o)
	for i in n - 1:
		for j in seg:
			var a := i * seg + j
			var b := i * seg + (j + 1) % seg
			var c := (i + 1) * seg + j
			var d := (i + 1) * seg + (j + 1) % seg
			idx.append_array([a, c, b, b, c, d]) # (wound so the outside faces out: the hoses were showing their dark insides)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## the machines' hose: out of the depot beside the boardwalk (not along it), down the beach, and
## on into the sea until the water over it is at least a metre deep (or 2.5 m where it can be), its
## end resting on the bed. Laid on the ground, never floating or poking out of the water.
## the depot container's footprint at full size (from its model), in world space
func box() -> AABB:
	var g: Node3D = cur.g
	var m = g.get_meta("model") if g.has_meta("model") else null
	if m is MeshInstance3D:
		var mi: MeshInstance3D = m
		var a: AABB = mi.transform * mi.mesh.get_aabb()
		return AABB(a.position + g.position, a.size)
	var r: float = cur.get("r", 2.0)
	return AABB(g.position - Vector3(r, 0, r), Vector3(2 * r, 2, 2 * r))
## the round wall of a tank or silo (x, z, radius), from the model's upper half, so the ladders, pipes and
## chutes at its foot don't stretch it
func _tank() -> Vector3:
	if cur.has("tank"): return cur.tank
	var a := box()
	var t := Vector3(a.get_center().x, a.get_center().z, minf(a.size.x, a.size.z) * .5)
	var g: Node3D = cur.g
	var m = g.get_meta("model") if g.has_meta("model") else null
	if m is MeshInstance3D:
		var mi: MeshInstance3D = m
		var lo := Vector2(1e9, 1e9)
		var hi := Vector2(-1e9, -1e9)
		var top := a.position.y + a.size.y * .55
		for si in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var w: Vector3 = mi.transform * Vector3(v) + g.position
				if w.y < top: continue
				lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.z))
				hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.z))
		if hi.x > lo.x: t = Vector3((lo.x + hi.x) * .5, (lo.y + hi.y) * .5, minf(hi.x - lo.x, hi.y - lo.y) * .5)
	cur.tank = t
	return t
## how far (x, z) is from the container's walls (0 inside it): round for the tanks and silos, a box for the rest
func edge_dist(x: float, z: float) -> float:
	var a := box()
	if stage_i >= 6:
		var tk := _tank()
		return maxf(0.0, Vector2(x, z).distance_to(Vector2(tk.x, tk.y)) - tk.z)
	return Vector2(maxf(maxf(a.position.x - x, x - a.end.x), 0.0), maxf(maxf(a.position.z - z, z - a.end.z), 0.0)).length()
## where a pour from `from` lands: the small containers' middle; inside the pool's near edge; the near wall of a tank
func pour_to(from: Vector3) -> Vector3:
	if not cur or stage_i < 5 or Vector2(from.x, from.z).distance_to(dump_point()) < 4.0: return pour_point()
	var a := box()
	if stage_i == 5:
		return Vector3(clampf(from.x, a.position.x + 1.5, a.end.x - 1.5), a.end.y - .4, clampf(from.z, a.position.z + 1.5, a.end.z - 1.5))
	var tk := _tank()
	var c := Vector2(tk.x, tk.y)
	var d := Vector2(from.x, from.z) - c
	if d.length() < .01: d = Vector2(0, -1)
	var w := c + d.normalized() * tk.z
	return Vector3(w.x, float(cur.pour.y), w.y)
## where the hose plugs in: low on the container's east side, half way along it
func hose_inlet() -> Vector3:
	var a := box()
	var cz := clampf(dump_point().y, a.position.z + .6, a.end.z - .6)
	return Vector3(a.end.x, depot_y + clampf(a.size.y * .3, .25, 1.0), cz)

func _hose_path(tc: int) -> PackedVector3Array:
	var L: float = G.sea.L if G.sea else -1e9
	var inl := hose_inlet()
	var start := Vector2(inl.x + 1.8, inl.z) # (out from the side, then down the beach)
	var tgt := Vector2(G.vX(tc), G.vZ(tc))
	var dir := (tgt - start).normalized()
	if dir == Vector2.ZERO: dir = Vector2(0, -1)
	# carry on past the shoreline cell until the bed is deep enough
	var end := tgt
	for k in 80:
		var q := tgt + dir * (k * 2.0)
		var g := G.ground_at(q.x, q.y)
		end = q
		if g <= L - 2.5: break
	var pts := PackedVector3Array()
	pts.append(inl + Vector3(-.15, 0, 0)) # plugged into the container's side
	pts.append(inl + Vector3(.7, 0, 0))
	pts.append(Vector3(inl.x + 1.4, lerpf(inl.y, G.ground_at(inl.x + 1.4, inl.z) + .25, .7), inl.z))
	pts.append(Vector3(start.x, G.ground_at(start.x, start.y) + .25, start.y))
	var n := clampi(roundi(start.distance_to(end) / 3.0), 4, 900)
	for q in range(1, n + 1):
		var u := float(q) / n
		var p := start.lerp(end, u)
		if absf(p.x - 6) < 3.2 and p.y > 18 and p.y < 52: p.x = 9.4 # (keep clear of the boardwalk)
		var g := G.ground_at(p.x, p.y)
		var y := g + .18 + .07
		if g < L: y = g + .2 # under water: on the bed
		pts.append(Vector3(p.x, y, p.y))
	return pts

func update_machines() -> void:
	var S: Dictionary = G.S
	var tq := Time.get_ticks_usec()
	var tc := nearest_sea_cell()
	if G.main and G.main._prof_on: G.main._frame_parts["nearest_sea"] = Time.get_ticks_usec() - tq
	pipe_target = tc
	var tiers := 0
	for k in range(1, 5):
		if S.own[k] > 0: tiers += 1
	# (a new hose only every 5 m of sea level: it's re-laid so its end always lies on the sea bed,
	# at least a metre under water, and it never sticks up out of the sea)
	var pk := str(tc) + "|" + str(tiers) + "|" + str(roundi(G.sea.L / 5.0) if G.sea else 0) + "|" + str(stage_i)
	if pk != pipe_key:
		pipe_key = pk
		if pipe:
			pipe.queue_free()
			pipe = null
		if tc >= 0 and tiers > 0:
			var pts := _hose_path(tc)
			if pts.size() >= 2:
				pipe = MeshInstance3D.new()
				pipe.mesh = _tube(pts, .09 + .07 * tiers)
				pipe.material_override = pipe_mat
				pipe.extra_cull_margin = 16384
				add_child(pipe)
				# a brass coupling where it plugs into the container
				var cp := MeshInstance3D.new()
				var inl := hose_inlet()
				cp.mesh = _tube(PackedVector3Array([inl + Vector3(-.05, 0, 0), inl + Vector3(.3, 0, 0)]), (.09 + .07 * tiers) * 1.5)
				var cm := StandardMaterial3D.new()
				cm.albedo_color = Color("c9a24a")
				cm.metallic = .6
				cm.roughness = .35
				cp.material_override = cm
				pipe.add_child(cp)
	var sx := G.vX(G.lake_deep_cell(G.sea)) if G.sea else 0.0
	var sz := G.vZ(G.lake_deep_cell(G.sea)) if G.sea else 0.0
	var straw: Node3D = G.keys.straw
	straw.visible = S.own[8] > 0 and G.sea != null
	if straw.visible: straw.position = Vector3(sx, G.sea.L, sz)
	G.keys.bh.visible = S.own[10] > 0
	G.keys.bh.position = Vector3(sx + 400, 900, sz - 500)
	G.keys.mars.visible = S.own[11] > 0
	G.keys.cfac.visible = S.own[7] > 0
	G.keys.cfac.position = Vector3(-60, G.ground_at(-60, G.EZ(8)), G.EZ(8))
	for k in 5:
		var t: Node3D = G.keys["tanker." + str(k)]
		t.visible = G.sea != null and k < S.own[5] and tc >= 0
		if t.visible: t.set_meta("base", Vector2(G.vX(tc) + (k - 2) * 22, G.vZ(tc) - 25 - k * 12))

func animate(dt: float) -> void:
	var S: Dictionary = G.S
	var t_ := G.time
	for p in fires: # embers and a little smoke
		if randf() < dt * 6: G.fx.emit(p + Vector3((randf() - .5) * .2, .5, (randf() - .5) * .2), Vector3((randf() - .5) * .8, 1.6 + randf() * 1.6, (randf() - .5) * .8), .9 + randf() * .7, .05 + randf() * .04, [1, .55 + randf() * .3, .15], 1.5, .8)
		if randf() < dt * 1.5: G.fx.emit(p + Vector3(0, 1.2, 0), Vector3((randf() - .5) * .3, .9, (randf() - .5) * .3), 2.0, .3, [.72, .7, .68], .3, .6, 1)
	torch_light.light_energy = 1.1 + sin(t_ * 15) * .15 + sin(t_ * 23) * .1
	var bmm: MultiMesh = G.keys.birds.multimesh
	for i in birds.size():
		var b: Dictionary = birds[i]
		b.a += b.s * dt
		var xf := Transform3D(Basis.from_euler(Vector3(0, -b.a, sin(b.a * 3) * .2), EULER_ORDER_XYZ).scaled(Vector3.ONE * 1.3), Vector3(b.cx + cos(b.a) * b.r, b.y + sin(b.a * 2) * 2, b.cz + sin(b.a) * b.r))
		bmm.set_instance_transform(i, xf)
	G.keys.clouds.position.x = fmod(t_ * 3, 600) - 300
	var nI := mini(S.own[0], interns.size())
	var tc := pipe_target
	var dp := dump_point()
	var party: bool = G.events != null and G.events.partying()
	var dj: Vector3 = G.events.data.vis.g.global_position if party else Vector3.ZERO
	for k in interns.size():
		var r: Dictionary = interns[k]
		r.g.visible = k < nI and (tc >= 0 or party or r.get("away", false))
		if not r.g.visible: continue
		if party: # they down cups and join the party: a ring round DJ Woofer, dancing
			var a := float(k) / maxf(1, nI) * TAU + t_ * .25
			var want := Vector3(dj.x + cos(a) * (4.5 + (k % 2) * 1.6), 0, dj.z + sin(a) * (4.5 + (k % 2) * 1.6))
			var cur: Vector3 = r.g.position
			var d := Vector2(want.x - cur.x, want.z - cur.z)
			var step := minf(d.length(), 7.0 * get_process_delta_time())
			var np := Vector2(cur.x, cur.z) + (d.normalized() * step if d.length() > .01 else Vector2.ZERO)
			r.g.position = Vector3(np.x, G.ground_at(np.x, np.y), np.y)
			var bt := t_ * TAU * 124.0 / 60.0 / 2 + k * .7
			if d.length() > .6:
				r.g.rotation.y = atan2(d.x, d.y)
				r["legs.0"].rotation.x = sin(t_ * 10 + k) * .7
				r["legs.1"].rotation.x = -sin(t_ * 10 + k) * .7
			else:
				r.g.rotation.y = atan2(dj.x - np.x, dj.z - np.y) + sin(bt * .5) * .5
				r["legs.0"].rotation.x = maxf(0, sin(bt)) * -.5
				r["legs.1"].rotation.x = maxf(0, -sin(bt)) * -.5
			r["arms.0"].rotation.x = -2.7 + sin(bt) * .5; r["arms.1"].rotation.x = -2.7 - sin(bt) * .5
			r["arms.0"].rotation.z = .3; r["arms.1"].rotation.z = -.3
			r.cupW.scale.y = .001
			r.rig.position.y = absf(sin(bt)) * .12
			r.away = true # (when the party's over they run back, not jump back)
			continue
		var ph := fmod(t_ * .04 + float(k) / maxf(1, nI), 1.0)
		var out := ph < .5
		var u := ph * 2 if out else 2 - ph * 2
		var e := _water_edge(tc, dp) # to the water's edge and back, not into the sea
		var ex := e.x
		var ez := e.y
		var x := lerpf(dp.x + (k - 3) * .9, ex, u)
		var z := lerpf(dp.y, ez, u)
		if r.get("away", false): # back from a party: run to their place on the route, then carry on
			var cp: Vector3 = r.g.position
			var dd := Vector2(x - cp.x, z - cp.z)
			if dd.length() > .5:
				var np := Vector2(cp.x, cp.z) + dd.normalized() * minf(dd.length(), 8.0 * get_process_delta_time())
				r.g.position = Vector3(np.x, G.ground_at(np.x, np.y), np.y)
				r.g.rotation = Vector3(0, atan2(dd.x, dd.y), 0)
				r["legs.0"].rotation.x = sin(t_ * 12 + k) * .8
				r["legs.1"].rotation.x = -sin(t_ * 12 + k) * .8
				r["arms.0"].rotation.x = sin(t_ * 12 + k) * .6; r["arms.1"].rotation.x = -sin(t_ * 12 + k) * .6
				r["arms.0"].rotation.z = .2; r["arms.1"].rotation.z = -.2
				r.cupW.scale.y = .001
				r.rig.position.y = absf(sin(t_ * 12 + k)) * .07
				continue
			r.away = false
		r.g.position = Vector3(x, G.ground_at(x, z), z)
		r.g.rotation = Vector3(0, atan2(ex - dp.x, ez - dp.y) + (0.0 if out else PI), 0)
		r["legs.0"].rotation.x = sin(t_ * 9 + k) * .7
		r["legs.1"].rotation.x = -sin(t_ * 9 + k) * .7
		r["arms.0"].rotation.x = -1.05; r["arms.1"].rotation.x = -1.05
		r["arms.0"].rotation.z = .7; r["arms.1"].rotation.z = -.7
		r.cupW.scale.y = .001 if out else 1.0
		r.rig.position.y = absf(sin(t_ * 9 + k)) * .05
	for k in 5:
		var t: Node3D = G.keys["tanker." + str(k)]
		if t.visible and G.sea:
			var b: Vector2 = t.get_meta("base")
			t.position = Vector3(b.x + sin(t_ * .2 + k) * 6, G.sea.L + .3 + sin(t_ * 1.5 + k) * .2, b.y)
			t.rotation.z = sin(t_ + k) * .03
	G.keys.bh.rotation.y += dt * .3
	if radio_spin > 0:
		G.keys.dial.rotation.y += dt * 8
		radio_spin -= dt
	if S.music and G.sfx.active and randf() < dt * 2.2:
		G.fx.emit(Vector3(radio_pos.x + (randf() - .5) * .4, radio_pos.y + .6, radio_pos.z + (randf() - .5) * .4), Vector3((randf() - .5) * .6, 1.1, (randf() - .5) * .6), 2.2, .2, [[1, .6, .8], [.6, .9, 1], [1, .85, .4], [.7, 1, .7]][randi() % 4], 0, .3)
	for s in secrets:
		if s.tier < 2 and not s.found and s.mesh.visible: s.mesh.rotation.y += dt * 1.5
	for i in pump_nodes.size():
		var m: Node3D = pump_nodes[i]
		m.position.y = float(m.get_meta("base")) + sin(t_ * 2 + i) * .08
		m.get_child(3).scale = Vector3.ONE * (1 + sin(t_ * 6) * .25)
		if randf() < dt * 10: G.fx.emit(Vector3(m.position.x + .3, m.position.y + 1.9, m.position.z), Vector3((randf() - .5) * .6, 3 + randf() * 2, (randf() - .5) * .6), .8, .16, Fx.WATER, -12)
	# the hose spills into the depot only once there is a hose (interns carry cups, they don't pour here)
	if pipe != null and randf() < dt * 8:
		var inl := hose_inlet()
		G.fx.emit(inl + Vector3(-.35, .1, (randf() - .5) * .3), Vector3(-1.2 - randf() * .6, .4, (randf() - .5) * .4), .5, .14, Fx.WATER, -6, 1.5)
	for v in G.models.D.vents:
		if pow(v[0] - G.player.x, 2) + pow(v[2] - G.player.z, 2) < 40000 and randf() < dt * 14:
			var kk := G.vAt(v[0], v[2])
			var wet := G.is_wet(kk)
			G.fx.emit(Vector3(v[0] + (randf() - .5) * .4, v[1], v[2] + (randf() - .5) * .4), Vector3((randf() - .5) * .4, 2.0 if wet else 3.0, (randf() - .5) * .4), 3.5, .6, Fx.BUBBLE if wet else Fx.SMOKE, .6 if wet else .4, .5, 2)

## where the interns turn round: the water's edge on the way from the depot to the sea (worked out
## again only when the sea's edge moves)
var _edge_key := ""
var _edge := Vector2.ZERO
func _water_edge(tc: int, dp: Vector2) -> Vector2:
	var L: float = G.sea.L if G.sea else -1e9
	var key := str(tc) + "|" + str(snappedf(L, .25))
	if key == _edge_key: return _edge
	_edge_key = key
	var tgt := Vector2(G.vX(tc), G.vZ(tc)) if tc >= 0 else dp + Vector2(0, -20)
	var dir := (tgt - dp).normalized()
	if dir == Vector2.ZERO: dir = Vector2(0, -1)
	_edge = dp + dir * minf(dp.distance_to(tgt), 300.0)
	for q in 600:
		var p := dp + dir * (q * .5)
		if q * .5 > 300: break
		if G.ground_at(p.x, p.y) <= L + .05:
			_edge = p - dir * .4
			break
	return _edge

# ---------------------------------------------------------------- secrets + field pumps
## the biggest secrets' one-off landmarks, remodelled (tools/blender/build_extras.py): the old pieces are
## hidden and the model goes in their place (the mixtapes keep their glowing pink disc)
const SECRET_MODELS := {0: "sec_ring", 1: "sec_ducks", 2: "wreck", 3: "sec_sub", 4: "sec_atlantis", 5: "sec_cafe",
	6: "sec_cable", 7: "sec_vent_city", 8: "sec_kraken", 9: "sec_probe", 10: "sec_note", 11: "sec_lighthouse",
	12: "sec_mixtape", 13: "sec_mixtape", 14: "sec_mixtape"}
func _dress_secret(id: int, n) -> void:
	if not SECRET_MODELS.has(id) or not (n is Node3D) or not ResourceLoader.exists("res://models/%s.glb" % SECRET_MODELS[id]): return
	var g: Node3D = n
	var kids := g.find_children("*", "MeshInstance3D", true, false)
	for i in kids.size():
		if id >= 12 and i == kids.size() - 1: continue # (the mixtape's disc)
		(kids[i] as MeshInstance3D).visible = false
	var m := Assets.instance(SECRET_MODELS[id])
	if id == 2: # the galleon: the shipwreck model, turned to lie along x and a little smaller
		m.rotation.y = PI / 2
		m.scale = Vector3.ONE * .75
	g.add_child(m)
const SECRET_VALUE := [1.0, 5.0, 20.0, 100.0, 200.0]
const SECRET_MULT := [20.0, 60.0, 180.0, 400.0, 900.0]
func update_secrets(dt: float, P) -> void:
	var S: Dictionary = G.S
	var mag := 2.2 # (picked up when you walk over it)
	for s in secrets:
		if s.found: continue
		var exp := not G.is_wet(int(s.k))
		var d2: float = pow(s.x - P.x, 2) + pow(s.z - P.z, 2)
		if exp and s.tier < 4 and randf() < dt * .8 and d2 < 6400: G.fx.emit(Vector3(s.x + (randf() - .5) * .6, s.y + .6 + randf() * .5, s.z + (randf() - .5) * .6), Vector3(0, .6, 0), .8, .12, Fx.GOLD, 0, 1)
		if not exp: continue
		var rr: float = 5.0 if s.tier == 4 else mag
		if d2 < rr * rr and absf(P.y - s.y) < maxf(3, rr * .5): collect_secret(s, P)

func collect_secret(s: Dictionary, P) -> void:
	var S: Dictionary = G.S
	s.found = true
	S.found.append(int(s.id))
	s.mesh.visible = false
	var v := maxf(SECRET_VALUE[s.tier], G.ref_income() * SECRET_MULT[s.tier])
	G.earn(v, "secrets", "secret:%d" % int(s.id))
	var gems: int = [1, 2, 3, 5, 3][clampi(int(s.tier), 0, 4)]
	G.earn_gems(gems, "secrets", "secret-gems:%d" % int(s.id))
	G.robot.AN.happy = 2
	G.sfx.play("secret")
	G.popup(String(s.name) + " · +" + G.RD + G.money(v) + " · +%s%d" % [G.GM, gems])
	if s.get("tape") != null:
		var tp := int(s.tape)
		var first: bool = not S.tapes.has(tp)
		if first: S.tapes.append(tp)
		G.say("Mixtape found: %s! It's on the radio now (and you can pick it at the Salt Shack any time)." % G.sfx.song_for_tape(tp), 7)
		var si: int = G.sfx.song_index_for_tape(tp)
		if first and si >= 0: G.sfx.set_song(si, false)
	elif s.tier == 4:
		G.say("Found: " + String(s.name), 5)
	for q in 40: G.fx.emit(Vector3(s.x, s.y + 1, s.z), Vector3((P.x - s.x) * 1.5 + (randf() - .5) * 4, 3 + randf() * 6, (P.z - s.z) * 1.5 + (randf() - .5) * 4), 1, .22, Fx.GOLD, -10, .8)

func reset_secrets() -> void:
	for s in secrets:
		s.found = G.S.found.has(int(s.id)) or G.S.found.has(float(s.id))
		s.mesh.visible = not s.found

func sync_pumps() -> void:
	var M: Models = G.models
	while pump_nodes.size() < G.S.pumps.size():
		var m := M.build(M.D.pump, {})
		if ResourceLoader.exists("res://models/field_pump.glb"):
			# the Blender pontoon pump (tools/blender/build_gear.py); the glowing sight-glass ball stays
			var kids := m.get_children()
			for c in kids.size() - 1: (kids[c] as Node3D).visible = false
			m.add_child(Assets.instance("field_pump"))
		add_child(m)
		pump_nodes.append(m)
	while pump_nodes.size() > G.S.pumps.size():
		pump_nodes.pop_back().queue_free()
	for i in G.S.pumps.size():
		var k := int(G.S.pumps[i].v)
		var base := maxf(G.h[k], G.level_at(k) - .35 if G.is_wet(k) else G.h[k])
		pump_nodes[i].set_meta("base", base)
		pump_nodes[i].position = Vector3(G.vX(k), base, G.vZ(k))

func pump_lake(p: Dictionary):
	var v := int(p.v)
	if G.is_wet(v): return G.lake_of(v)
	var i0 := v % G.GN
	var j0 := v / G.GN
	var best := -1
	var bd := 1e9
	for dj in range(-10, 11):
		for di in range(-10, 11):
			var i := i0 + di
			var j := j0 + dj
			if i < 0 or j < 0 or i >= G.GN or j >= G.GN: continue
			var k := j * G.GN + i
			if G.is_wet(k):
				var d := di * di + dj * dj
				if d < bd:
					bd = d
					best = k
	if best < 0: return null
	p.v = best
	return G.lake_of(best)

# ---------------------------------------------------------------- the intake drain (Depot upgrade)
## A big steel grate set into the sand beside the boardwalk, piped to the depot. Stand on it and your
## tank drains into the depot by itself, about twice as fast as pouring by hand. Solid: you stand on it.
const DRAIN_C := Vector2(16.5, 28.0)
const DRAIN_HX := 2.2
const DRAIN_HZ := 1.6
var drain_node: Node3D
var drain_top := 0.0
var _drain_col := {}
func update_drain() -> void:
	var on: bool = int(G.S.get("drain", 0)) > 0
	if on == (drain_node != null): return
	if drain_node:
		if drain_node.has_meta("pipe"): drain_node.get_meta("pipe").queue_free()
		drain_node.queue_free()
		drain_node = null
		return
	drain_node = Node3D.new()
	add_child(drain_node)
	# set flush into the sand, tilted with the beach, so you just walk onto it
	var gy := G.ground_at(DRAIN_C.x, DRAIN_C.y)
	var g := G.grad_at(DRAIN_C.x, DRAIN_C.y)
	drain_top = gy + .05
	drain_node.position = Vector3(DRAIN_C.x, gy, DRAIN_C.y)
	drain_node.rotation = Vector3(atan(g.y), 0, -atan(g.x))
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("141a20")
	dark.roughness = 1.0
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(.15, .5, .75, .85)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = .05
	water.metallic = .2
	# the concrete kerb, the dark pit under the bars, and the bars themselves
	var top := .05 # (relative to the node, which sits on the sand)
	var grate := Assets.instance("drain_grate") # the kerb, frame, bars and bolts (build_extras.py)
	grate.position.y = top - .02
	drain_node.add_child(grate)
	_dbox(Vector3(DRAIN_HX * 2 - .1, .05, DRAIN_HZ * 2 - .1), Vector3(0, top - .25, 0), dark)
	var wpl := _dbox(Vector3(DRAIN_HX * 2 - .2, .02, DRAIN_HZ * 2 - .2), Vector3(0, top - .2, 0), water)
	wpl.name = "swirl"
	# the pipe to the depot, half buried in the sand
	var dp := dump_point()
	var a := Vector3(DRAIN_C.x - DRAIN_HX, gy - .05, DRAIN_C.y)
	var b := Vector3(dp.x + 1.2, depot_y + .1, dp.y - 1.2)
	var pts := PackedVector3Array()
	for q in 13:
		var u := q / 12.0
		var p := a.lerp(b, u)
		if absf(p.x - 6) < 2.4: p.y = G.ground_at(p.x, p.z) - .05 # (under the boardwalk, not through it)
		else: p.y = G.ground_at(p.x, p.z) + .02
		pts.append(p)
	var pm := MeshInstance3D.new()
	pm.mesh = _tube(pts, .22)
	pm.material_override = Assets.material("drain_steel")
	add_child(pm)
	drain_node.set_meta("pipe", pm)

func _mat_c(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = .9
	return m

func _dbox(size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	drain_node.add_child(mi)
	return mi

## are you standing on the drain grate?
func on_drain(P) -> bool:
	if drain_node == null: return false
	return absf(P.x - DRAIN_C.x) < DRAIN_HX + .1 and absf(P.z - DRAIN_C.y) < DRAIN_HZ + .1 and absf(P.y - G.ground_at(P.x, P.z)) < .5

## the drain's swirl and gurgle while it's pulling water out of your tank
func drain_fx(dt: float) -> void:
	if drain_node == null: return
	for q in 3:
		var a := randf() * TAU
		var r := randf() * 1.2
		G.fx.emit(Vector3(DRAIN_C.x + cos(a) * r, drain_top + .05, DRAIN_C.y + sin(a) * r), Vector3(-sin(a) * 2.5 - cos(a) * 1.5, -1.5, cos(a) * 2.5 - sin(a) * 1.5), .45, .14, Fx.WATER if q else Fx.FOAM, -2, 1)

# ---------------------------------------------------------------- the payout pop over the depot
## When water goes into the depot by hand (or the drain, the boat, a lucky gulp), a big tropical
## "+Ɍ123" pops up over the depot: sunny gold with a coral outline, bobbing up through a burst of
## confetti and petals. Pops close together are added up.
var _pop: Label3D
var _pop_amt := 0.0
var _pop_t := 9.0
func money_pop(amount: float) -> void:
	if amount <= 0: return
	var top := depot_y + maxf(3.5, cur.lab * cur.g.scale.y + 2.4) if cur else depot_y + 4
	var dp := dump_point()
	var gp: Vector3 = cur.g.position if cur else Vector3(dp.x, depot_y, dp.y)
	if _pop and is_instance_valid(_pop) and _pop_t < .5:
		_pop_amt += amount # (still rising: add to it)
	else:
		if _pop and is_instance_valid(_pop): _pop.queue_free()
		_pop = Label3D.new()
		_pop.font = G.ui_fonts.baloo800 if G.ui_fonts else null
		_pop.font_size = 150
		_pop.pixel_size = .0105
		_pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_pop.no_depth_test = true
		_pop.modulate = Color("ffe14a")
		_pop.outline_size = 44
		_pop.outline_modulate = Color("ff5b7a")
		_pop.render_priority = 5
		_pop.outline_render_priority = 4
		add_child(_pop)
		_pop_amt = amount
	_pop_t = 0.0
	_pop.text = "+" + G.RD + G.money(_pop_amt)
	_pop.set_meta("base", Vector3((gp.x + dp.x) * .5, top, (gp.z + dp.y) * .5))
	var at: Vector3 = _pop.get_meta("base")
	for q in 26:
		var c: Array = [[1, .88, .3], [1, .42, .55], [.3, .9, .8], [1, .62, .25], [.55, 1, .55]][q % 5]
		G.fx.emit(at + Vector3(0, .5, 0), Vector3((randf() - .5) * 7, 3 + randf() * 5, (randf() - .5) * 7), 1.3, .22, c, -7, .6)

func _pop_tick(dt: float) -> void:
	if _pop == null or not is_instance_valid(_pop): return
	_pop_t += dt
	var base: Vector3 = _pop.get_meta("base")
	var t := _pop_t
	var sc := 1.0 + .35 * exp(-t * 7) * sin(t * 26) # a springy pop in
	_pop.scale = Vector3.ONE * sc * (1.0 + minf(.6, log(1 + _pop_amt / 100.0) * .05))
	_pop.position = base + Vector3(0, t * 1.4 + sin(t * 5) * .1, 0)
	_pop.rotation.z = sin(t * 6) * .06
	var a := clampf(2.2 - t, 0, 1)
	_pop.modulate.a = a
	_pop.outline_modulate.a = a
	if t > 2.3:
		_pop.queue_free()
		_pop = null

# ---------------------------------------------------------------- the big screen by the shack
## A big flat screen on posts beside the shack: how much water your machines are pulling (L/s and
## Robo-Dollars a second), and what each machine is doing. Redrawn once a second.
const SCREEN_C := Vector2(-37.0, 47.0)
var screen_vp: SubViewport
var screen_ui: Control
var screen_t := 0.0
var screen_node: Node3D
func _make_screen() -> void:
	screen_node = Node3D.new()
	add_child(screen_node)
	var gy := G.ground_at(SCREEN_C.x, SCREEN_C.y)
	screen_node.position = Vector3(SCREEN_C.x, gy, SCREEN_C.y)
	var look := Vector2(4.0, 30.0) - SCREEN_C # it faces the boardwalk
	screen_node.rotation.y = atan2(look.x, look.y)
	var W := 8.0
	var H := 4.5
	var y0 := 2.6
	# carved posts, a chunky frame and a palm-leaf crest (build_extras.py); the colliders stay
	screen_node.add_child(Assets.instance("screen_frame"))
	for s in [-1, 1]:
		G.add_col({"x": SCREEN_C.x + cos(screen_node.rotation.y) * s * (W * .5 - .6), "z": SCREEN_C.y - sin(screen_node.rotation.y) * s * (W * .5 - .6), "r": .25, "y0": gy, "top": gy + y0 + H}, G.col_static)
	screen_vp = SubViewport.new()
	screen_vp.size = Vector2i(1024, 576)
	screen_vp.transparent_bg = false
	screen_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(screen_vp)
	screen_ui = ScreenUI.new()
	screen_ui.size = Vector2(1024, 576)
	screen_vp.add_child(screen_ui)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new(); qm.size = Vector2(W, H)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = screen_vp.get_texture()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	q.material_override = m
	q.position = Vector3(0, y0 + H * .5, .04)
	screen_node.add_child(q)

func update_screen(dt: float) -> void:
	if screen_node == null: _make_screen()
	screen_t -= dt
	if screen_t > 0: return
	screen_t = 1.0
	if G.player and Vector2(G.player.x - SCREEN_C.x, G.player.z - SCREEN_C.y).length() > 260: return # (no one's watching)
	screen_ui.queue_redraw()
	screen_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

class ScreenUI extends Control:
	func _draw() -> void:
		var F = G.ui_fonts
		var big: Font = F.baloo800 if F else ThemeDB.fallback_font
		var reg: Font = F.inter700 if F else ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color("0b2236"))
		draw_rect(Rect2(0, 0, size.x, 70), Color("14456b"))
		draw_string(big, Vector2(28, 50), "SALT SHACK AUTOMATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("ffd23c"))
		var clock := "%02d:%02d" % [int(fmod(G.S.get("tod", .3) * 24, 24)), int(fmod(G.S.get("tod", .3) * 1440, 60))]
		draw_string(reg, Vector2(size.x - 120, 46), clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("9fd4ff"))
		var tot: float = G.auto_rate()
		draw_string(reg, Vector2(30, 112), "WATER PULLED BY MACHINES", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("7fa8c8"))
		draw_string(big, Vector2(28, 178), G.big(tot) + " L/s", HORIZONTAL_ALIGNMENT_LEFT, -1, 64, Color.WHITE)
		draw_string(reg, Vector2(560, 112), "EARNING", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("7fa8c8"))
		draw_string(big, Vector2(558, 178), G.RD + G.money(tot * G.machine_mult()) + "/s", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color("ffd23c"))
		var rows: Array = []
		for k in G.AUTO.size():
			if G.S.own[k] > 0: rows.append(k)
		var y := 222.0
		if rows.is_empty():
			draw_string(reg, Vector2(30, y + 40), "No machines yet. Hire an Intern Bot in the Workshop (Tab → Machines).", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("9fc0d8"))
			return
		var rh := minf(56.0, (size.y - y - 16) / rows.size())
		for k in rows:
			var out: float = G.auto_out(k)
			var share := out / maxf(tot, 1e-12)
			draw_rect(Rect2(24, y, size.x - 48, rh - 8), Color(1, 1, 1, .05))
			draw_rect(Rect2(24, y, (size.x - 48) * share, rh - 8), Color(.16, .64, .9, .35))
			var n: int = G.S.own[k]
			var cap: int = G.auto_cap(k)
			var nm: String = String(G.AUTO[k].n) + ("  ×%d" % n if cap > 1 else "")
			var fs := int(clampf(rh * .46, 14, 26))
			draw_string(reg, Vector2(40, y + rh * .5 + fs * .3), nm, HORIZONTAL_ALIGNMENT_LEFT, 460, fs, Color.WHITE)
			draw_string(reg, Vector2(520, y + rh * .5 + fs * .3), G.big(out) + " L/s", HORIZONTAL_ALIGNMENT_LEFT, 220, fs, Color("9fd4ff"))
			draw_string(reg, Vector2(760, y + rh * .5 + fs * .3), "%d%%" % roundi(share * 100), HORIZONTAL_ALIGNMENT_LEFT, 120, fs, Color("ffd23c"))
			y += rh
