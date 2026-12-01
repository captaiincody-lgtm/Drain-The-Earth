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
	pipe_mat.albedo_color = Color("b8c2cc")
	pipe_mat.metallic = .7
	pipe_mat.roughness = .3
	for s in M.D.secrets:
		var d: Dictionary = s.duplicate()
		d.mesh = G.keys.get("sec." + str(int(s.id)))
		d.found = false
		secrets.append(d)
	# gulls
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/bird.gdshader")
	G.keys.birds.material_override = bm
	for i in 18: birds.append({"r": 20 + randf() * 70, "a": randf() * 6.28, "s": .15 + randf() * .25, "y": 14 + randf() * 16, "cx": (randf() - .5) * 240, "cz": G.EZ(150) + randf() * 90})
	_make_label()
	_make_fires()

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

func update_depot(dt: float) -> void:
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
	var key := str(i) + "|" + str(floori(f * 100))
	if key != lbl_key:
		lbl_key = key
		_lbl_pct = "Complete" if i == G.STAGES.size() - 1 and f >= 1 else str(floori(f * 100)) + "% full"
		_lbl_name = G.STAGES[i][1]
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
			idx.append_array([a, b, c, b, d, c])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func update_machines() -> void:
	var S: Dictionary = G.S
	var tq := Time.get_ticks_usec()
	var tc := nearest_sea_cell()
	if G.main and G.main._prof_on: G.main._frame_parts["nearest_sea"] = Time.get_ticks_usec() - tq
	pipe_target = tc
	var tiers := 0
	for k in range(1, 5):
		if S.own[k] > 0: tiers += 1
	var pk := str(tc) + "|" + str(tiers) + "|" + str(roundi(G.sea.L / 3.0) if G.sea else 0) # (a new pipe only every few metres of sea level: it was being rebuilt every second)
	if pk != pipe_key:
		pipe_key = pk
		if pipe:
			pipe.queue_free()
			pipe = null
		if tc >= 0 and tiers > 0:
			var dp := dump_point()
			var tx := G.vX(tc)
			var tz := G.vZ(tc)
			var n := clampi(roundi(Vector2(tx - dp.x, tz - dp.y).length() / 4), 60, 800)
			var pts := PackedVector3Array()
			for q in n + 1:
				var u := float(q) / n
				var x := lerpf(dp.x + 1.5, tx, u)
				var z := lerpf(dp.y + .5, tz, u)
				pts.append(Vector3(x, G.sea.L - .6 if q == n else G.ground_at(x, z) + .5 + (1.2 if q == 0 else 0.0), z))
			pipe = MeshInstance3D.new()
			pipe.mesh = _tube(pts, .12 + .09 * tiers)
			pipe.material_override = pipe_mat
			pipe.extra_cull_margin = 16384
			add_child(pipe)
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
	for k in interns.size():
		var r: Dictionary = interns[k]
		r.g.visible = k < nI and tc >= 0
		if not r.g.visible: continue
		var ph := fmod(t_ * .04 + float(k) / maxf(1, nI), 1.0)
		var out := ph < .5
		var u := ph * 2 if out else 2 - ph * 2
		var dl := Vector2(G.vX(tc) - dp.x, G.vZ(tc) - dp.y).length()
		if dl == 0: dl = 1
		var reach := minf(dl, 300) / dl # interns only walk the first 300 m
		var ex := dp.x + (G.vX(tc) - dp.x) * reach
		var ez := dp.y + (G.vZ(tc) - dp.y) * reach
		var x := lerpf(dp.x + (k - 3) * .9, ex, u)
		var z := lerpf(dp.y, ez, u)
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
	var own_any := false
	for n in S.own:
		if n > 0: own_any = true
	if own_any and randf() < dt * 8: G.fx.emit(Vector3(dp.x + 1.5, depot_y + 1.7, dp.y + .5), Vector3((randf() - .5) * .5, 1, (randf() - .5) + 1.5), .6, .18, Fx.WATER, -14)
	for v in G.models.D.vents:
		if pow(v[0] - G.player.x, 2) + pow(v[2] - G.player.z, 2) < 40000 and randf() < dt * 14:
			var kk := G.vAt(v[0], v[2])
			var wet := G.is_wet(kk)
			G.fx.emit(Vector3(v[0] + (randf() - .5) * .4, v[1], v[2] + (randf() - .5) * .4), Vector3((randf() - .5) * .4, 2.0 if wet else 3.0, (randf() - .5) * .4), 3.5, .6, Fx.BUBBLE if wet else Fx.SMOKE, .6 if wet else .4, .5, 2)

# ---------------------------------------------------------------- secrets + field pumps
const SECRET_VALUE := [1.0, 5.0, 20.0, 100.0, 200.0]
const SECRET_MULT := [20.0, 60.0, 180.0, 400.0, 900.0]
func update_secrets(dt: float, P) -> void:
	var S: Dictionary = G.S
	var mag: float = maxf([2.2, 8.0, 16.0, 30.0][S.magnet], 30.0 if G.boost("magnet") else 0.0)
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
	G.popup(String(s.name) + " · +" + G.RD + G.money(v) + " · +%d gem%s" % [gems, "" if gems == 1 else "s"])
	if s.get("tape") != null:
		var tp := int(s.tape)
		if not S.tapes.has(tp): S.tapes.append(tp)
		G.say("Mixtape found: %s! Play it on the radio at the Salt Shack." % G.sfx.song_for_tape(tp), 7)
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
