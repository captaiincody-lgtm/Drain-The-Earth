class_name MapView
extends SubViewportContainer
## The Workshop's Map tab: the whole basin in 3D, with the sea at its current level, you, the shack,
## the Mariana Trench, and whatever your sonar has picked up. Drag to turn it, scroll to zoom.

const YS := .55 # vertical squash, so the trench (which is to scale) fits on screen
var vp: SubViewport
var cam: Camera3D
var pivot: Node3D
var me: Node3D
var sea: MeshInstance3D
var yaw := .6
var pitch := -.75
var zoom := 1.0
var drag := false
var spin := true
var marks: Node3D

func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(600, 460)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b1622")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9dcf0")
	env.ambient_light_energy = .55
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = .8
	sun.rotation = Vector3(-.9, .7, 0)
	vp.add_child(sun)
	pivot = Node3D.new()
	vp.add_child(pivot)
	cam = Camera3D.new()
	cam.fov = 40
	cam.far = 60000
	cam.near = 5
	pivot.add_child(cam)
	_build_terrain()
	_build_sea()
	marks = Node3D.new()
	vp.add_child(marks)
	_build_marks()

func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var S := 2
	var n := (G.GN - 1) / S + 1
	for j in n:
		for i in n:
			var v := mini(j * S, G.GN - 1) * G.GN + mini(i * S, G.GN - 1)
			var c := Color8(G.color_bytes[4 * v], G.color_bytes[4 * v + 1], G.color_bytes[4 * v + 2]).linear_to_srgb()
			st.set_color(c)
			st.add_vertex(Vector3(G.vX(v), G.h[v] * YS, G.vZ(v)))
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + n)
			st.add_index(a + 1); st.add_index(a + n + 1); st.add_index(a + n)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	vp.add_child(mi)

func _build_sea() -> void:
	sea = MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(G.HALF * 2, G.HALF * 2)
	sea.mesh = p
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(.15, .55, .8, .38)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	sea.material_override = m
	vp.add_child(sea)

func _pin(pos: Vector3, col: Color, text: String, h := 260.0, size := 70.0) -> void:
	var g := Node3D.new()
	g.position = Vector3(pos.x, pos.y * YS, pos.z)
	marks.add_child(g)
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 6; cm.bottom_radius = 6; cm.height = h
	stick.mesh = cm
	stick.position.y = h / 2
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stick.material_override = m
	g.add_child(stick)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size * .4; sm.height = size * .8
	ball.mesh = sm
	ball.material_override = m
	ball.position.y = h
	g.add_child(ball)
	if text != "":
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.pixel_size = 3.2
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.outline_size = 14
		l.modulate = Color.WHITE
		l.outline_modulate = Color(0, 0, 0, .8)
		l.position.y = h + size * .9
		if G.ui_fonts and G.ui_fonts.has("inter700"): l.font = G.ui_fonts.inter700
		g.add_child(l)
	g.set_meta("h", h)

func _build_marks() -> void:
	for c in marks.get_children(): c.free()
	var tv := G.TRENCH
	var tz := Vector3(G.vX(tv), G.h[tv], G.vZ(tv))
	_pin(tz, Color("ff5d73"), "Mariana Trench · %s m" % G.fmt_int(-G.h[tv]), 2600, 110)
	_pin(Vector3(-18, 2, G.EZ(34)), Color("ffc93c"), "Salt Shack", 300, 90)
	var sx = G.sea_extras
	if sx:
		var lv: int = G.S.get("sonar", 0)
		for c in sx.chests: # chests the sonar has found and you haven't opened yet
			if (G.S.pinged.has(int(c.id)) or G.S.pinged.has(float(c.id))) and not sx.is_open(c): _pin(Vector3(c.x, c.y, c.z), Color("ffe9a8"), "", 120, 40)
		for w in sx.wrecks:
			if lv >= 1: _pin(Vector3(w.x, w.y, w.z), Color("b58a5a"), "", 180, 50)
		for r in sx.relics:
			if sx.has_relic(r): _pin(Vector3(r.x, r.y, r.z), Color("ffd36a"), String(G.RELICS[int(r.id)].n), 220, 55)
			elif lv >= 2: _pin(Vector3(r.x, r.y, r.z), Color("ffd36a"), "?", 220, 55)
	# Atlantis (once you've found it or been told the way), and the sea caves you've explored
	if G.S.get("atlFound", false) or G.S.get("atlHint", false):
		_pin(Vector3(G.ATLANTIS.x, -2560, G.ATLANTIS.y), Color("7ff0e0"), "Atlantis" if G.S.get("atlFound", false) else "Atlantis?", 900, 90)
	for c in G.cave_sites:
		if Caves.visited(c): _pin(Vector3(c.x, c.y, c.z), Color("c9a2ff"), "Sea cave", 260, 50)
	_build_regions()
	_build_routes()
	if G.boat and G.boat.placed: _pin(G.boat.position, Color("ff6a3d"), "Boat", 160, 50)
	var pt = Notebook.pinned_target(G.player) if G.player else null
	if pt != null: _pin(pt[0], Color("3ff0ff"), "» " + String(pt[1]), 420, 60)
	me = Node3D.new()
	marks.add_child(me)
	var mm := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 70; cone.bottom_radius = 0; cone.height = 180
	mm.mesh = cone
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("3ff0ff")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	mm.material_override = m
	mm.position.y = 90
	me.add_child(mm)
	var l := Label3D.new()
	l.text = "You"
	l.font_size = 64
	l.pixel_size = 3.2
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.outline_size = 14
	l.position.y = 280
	me.add_child(l)

## the trapped lakes as they really are (every wet cell, at its own level), coloured by region state,
## with a pin per open region: grey ? unsurveyed, blue surveyed, orange a pump is on it
const REGION_COLS := [Color("aab4c0"), Color("3fa9ff"), Color("ff9a3d"), Color("57d38c")]
const REGION_WORDS := ["unsurveyed", "to clear", "pump working", "cleared"]
func _build_regions() -> void:
	var by := Regions.lakes_by_region()
	var pumped := Regions.pumped_keys()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for k in by:
		var stt := Regions.state_of(k, pumped) if Regions.all().has(k) else 0
		var col: Color = REGION_COLS[stt]
		col.a = .85
		for lk in by[k]:
			var y: float = lk.L * YS + 6
			for c in G.lake_cells(lk):
				if not G.is_wet(c): continue
				var x := G.vX(c)
				var z := G.vZ(c)
				var h := G.CELL * .55
				st.set_color(col)
				st.add_vertex(Vector3(x - h, y, z - h)); st.add_vertex(Vector3(x + h, y, z - h)); st.add_vertex(Vector3(x + h, y, z + h))
				st.add_vertex(Vector3(x - h, y, z - h)); st.add_vertex(Vector3(x + h, y, z + h)); st.add_vertex(Vector3(x - h, y, z + h))
				any = true
	if any:
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		marks.add_child(mi)
	for k in Regions.all():
		var r: Dictionary = Regions.all()[k]
		var stt := Regions.state_of(k, pumped)
		if stt == 3: continue
		var label = ("? " if stt == 0 else "") + String(r.n) + ("" if stt == 0 else " · " + REGION_WORDS[stt])
		_pin(Vector3(float(r.x), -float(r.d), float(r.z)), REGION_COLS[stt], label, 340, 60)

## zip lines and cliff slides that are open
func _build_routes() -> void:
	if not G.rides: return
	for l in G.rides.map_lines():
		var a: Vector3 = l[0]
		var b: Vector3 = l[1]
		var col := Color("ff7a3d") if l[2] == "zip" else Color("2ad1c9")
		var A := Vector3(a.x, a.y * YS + 20, a.z)
		var B := Vector3(b.x, b.y * YS + 20, b.z)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 9; cm.bottom_radius = 9; cm.height = A.distance_to(B)
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = m
		var d := (B - A).normalized()
		var side := d.cross(Vector3.FORWARD if absf(d.z) < .9 else Vector3.RIGHT).normalized()
		mi.basis = Basis(side, d, side.cross(d))
		mi.position = (A + B) / 2
		marks.add_child(mi)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			drag = e.pressed
			spin = false
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: zoom = clampf(zoom * .88, .25, 1.6)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom = clampf(zoom * 1.12, .25, 1.6)
		accept_event()
	elif e is InputEventMouseMotion and drag:
		yaw -= e.relative.x * .008
		pitch = clampf(pitch - e.relative.y * .006, -1.45, .25)
		accept_event()

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	if spin: yaw += dt * .08
	pivot.rotation = Vector3(0, yaw, 0)
	var d := 9500.0 * zoom
	cam.position = Vector3(0, -sin(pitch) * d, cos(pitch) * d)
	cam.look_at(pivot.global_position + Vector3(0, -1200, 0) * zoom, Vector3.UP)
	var L: float = G.sea.L if G.sea else -1e5
	sea.visible = L > -20000
	sea.position.y = L * YS
	var P = G.player
	if P:
		me.position = Vector3(P.x, P.y * YS, P.z)
		me.scale = Vector3.ONE * (1 + .15 * sin(G.time * 5))
