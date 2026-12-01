class_name Finale
extends Node3D
## The bottom of the Mariana Trench: a big alien button beside a hatch. It won't budge while there's
## water in the world. Once the Earth is dry, press it: the hatch opens, a UFO rises out, beams the
## robot up and carries him off into space; a last shot of him pressed against the dome, gazing at
## the galaxy. Then the ending.

var pos := Vector3.ZERO     # the hatch centre
var btn_pos := Vector3.ZERO
var pit_root: Node3D
var hatch_l: Node3D
var hatch_r: Node3D
var button: MeshInstance3D
var btn_mat: StandardMaterial3D
var ufo: Node3D
var ufo_rim: Array = []
var beam: MeshInstance3D
var beam_mat: StandardMaterial3D
var active := false
var t := 0.0
var cam_on := false
var cam_xf := Transform3D()
var cam_fov := 55.0
var fade: ColorRect
var bars: Array = []
var caption: Label
var warp_done := false

func _ready() -> void:
	G.finale = self
	var v := G.TRENCH
	pos = Vector3(G.vX(v), 0, G.vZ(v))
	# settle on the lowest nearby spot, so the hatch sits right at the very bottom
	var best := G.ground_at(pos.x, pos.z)
	for i in range(-6, 7):
		for j in range(-6, 7):
			var x := pos.x + i * 4.0
			var z := pos.z + j * 4.0
			var g := G.ground_at(x, z)
			if g < best:
				best = g
				pos = Vector3(x, 0, z)
	pos.y = G.ground_at(pos.x, pos.z)
	_build()
	_build_overlay()

func dry() -> bool: return G.lakes.is_empty() or G.S.get("dry", false)

func _m(c: Color, metal := .6, rough := .3, emit := Color.BLACK, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if e > 0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = e
	return m

func _build() -> void:
	var dark := _m(Color("2c3138"), .7, .35)
	var glow := _m(Color("7dffb0"), 0, .4, Color("4dff9a"), 2.5)
	# the pit under the hatch (only seen once it opens)
	pit_root = Node3D.new()
	pit_root.visible = false # only once the hatch opens
	add_child(pit_root)
	var pit := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 6; pm.bottom_radius = 6; pm.height = 30; pm.radial_segments = 32
	pit.mesh = pm
	var pmat := _m(Color("0c0f14"), .3, .6)
	pmat.cull_mode = BaseMaterial3D.CULL_FRONT
	pit.material_override = pmat
	pit.position = pos + Vector3(0, -15.2, 0)
	pit_root.add_child(pit)
	for k in 4:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 5.8; tm.outer_radius = 6.0; tm.rings = 32
		ring.mesh = tm
		ring.material_override = glow
		ring.position = pos + Vector3(0, -2 - k * 6, 0)
		pit_root.add_child(ring)
	# the hatch: two heavy doors with glowing seams
	for s in [-1, 1]:
		var h := Node3D.new()
		h.position = pos + Vector3(s * 3.1, .05, 0)
		add_child(h)
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(6.2, .5, 12.4)
		d.mesh = bm
		d.material_override = dark
		h.add_child(d)
		var seam := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(.12, .52, 12.4)
		seam.mesh = sm
		seam.material_override = glow
		seam.position.x = -s * 3.05
		h.add_child(seam)
		for k in 3:
			var stripe := MeshInstance3D.new()
			var st := BoxMesh.new()
			st.size = Vector3(5.6, .52, .25)
			stripe.mesh = st
			stripe.material_override = glow
			stripe.position.z = -4 + k * 4
			h.add_child(stripe)
		if s < 0: hatch_l = h
		else: hatch_r = h
	# the button, on a pedestal beside the hatch
	btn_pos = pos + Vector3(0, 0, 8.5)
	btn_pos.y = G.ground_at(btn_pos.x, btn_pos.z)
	var ped := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = .55; cm.bottom_radius = .8; cm.height = 1.1
	ped.mesh = cm
	ped.material_override = dark
	ped.position = btn_pos + Vector3(0, .55, 0)
	add_child(ped)
	button = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = .42; bs.height = .5; bs.is_hemisphere = true
	button.mesh = bs
	btn_mat = _m(Color("ff4a4a"), 0, .25, Color("ff3030"), 1.2)
	button.material_override = btn_mat
	button.position = btn_pos + Vector3(0, 1.1, 0)
	add_child(button)
	var sign := Label3D.new()
	sign.text = "PRESS WHEN DRY"
	sign.font_size = 48
	sign.pixel_size = .006
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color("9dffc8")
	sign.outline_size = 12
	sign.position = btn_pos + Vector3(0, 2.1, 0)
	if G.ui_fonts and G.ui_fonts.has("inter700"): sign.font = G.ui_fonts.inter700
	add_child(sign)
	G.add_col({"x": btn_pos.x, "z": btn_pos.z, "r": .8, "y0": btn_pos.y, "top": btn_pos.y + 1.1}, G.col_static)
	# the UFO: a silver saucer with a glass dome and a ring of coloured lights
	ufo = Node3D.new()
	ufo.visible = false
	add_child(ufo)
	var disc := MeshInstance3D.new()
	var ds := SphereMesh.new()
	ds.radius = 6; ds.height = 3.2; ds.radial_segments = 40; ds.rings = 16
	disc.mesh = ds
	disc.material_override = _m(Color("c9d3de"), .85, .2)
	ufo.add_child(disc)
	var under := MeshInstance3D.new()
	var us := CylinderMesh.new()
	us.top_radius = 2.4; us.bottom_radius = 1.8; us.height = .6
	under.mesh = us
	under.material_override = _m(Color("9dffc8"), 0, .3, Color("4dff9a"), 2.0)
	under.position.y = -1.5
	ufo.add_child(under)
	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 2.6; dm.height = 2.6; dm.is_hemisphere = true; dm.radial_segments = 32
	dome.mesh = dm
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(.6, .9, 1, .22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = .05
	glass.metallic = .2
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	dome.material_override = glass
	dome.position.y = 1.0
	ufo.add_child(dome)
	for k in 14:
		var a := k * TAU / 14
		var l := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = .22; lm.height = .44
		l.mesh = lm
		var c: Color = [Color("ff5d73"), Color("ffd23c"), Color("3ff0ff"), Color("9dff8a")][k % 4]
		l.material_override = _m(c, 0, .3, c, 3.0)
		l.position = Vector3(cos(a) * 5.7, -.2, sin(a) * 5.7)
		ufo.add_child(l)
		ufo_rim.append(l)
	var L := OmniLight3D.new()
	L.light_color = Color("9dffc8")
	L.omni_range = 18
	L.light_energy = 2.5
	L.position.y = -3
	ufo.add_child(L)
	beam = MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 1.6; bc.bottom_radius = 3.4; bc.height = 1.0; bc.radial_segments = 24; bc.cap_top = false; bc.cap_bottom = false
	beam.mesh = bc
	beam_mat = StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.disable_fog = true
	beam_mat.albedo_color = Color(.5, 1, .75, .0)
	beam.material_override = beam_mat
	beam.visible = false
	add_child(beam)

func _build_overlay() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 50
	add_child(cl)
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.anchor_right = 1
		if top:
			b.anchor_bottom = 0; b.offset_bottom = 0
		else:
			b.anchor_top = 1; b.anchor_bottom = 1; b.offset_top = 0
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(b)
		bars.append(b)
	fade = ColorRect.new()
	fade.color = Color(1, 1, 1, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(fade)
	caption = Label.new()
	caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caption.anchor_left = 0; caption.anchor_right = 1
	caption.offset_top = -120; caption.offset_bottom = -80
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 26)
	caption.add_theme_color_override("font_color", Color("ffe9a8"))
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	caption.add_theme_constant_override("outline_size", 10)
	if G.ui_fonts and G.ui_fonts.has("baloo800"): caption.add_theme_font_override("font", G.ui_fonts.baloo800)
	caption.modulate.a = 0
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(caption)

func near(P: Player) -> bool:
	return not active and Vector3(P.x - btn_pos.x, (P.y - btn_pos.y) * .6, P.z - btn_pos.z).length() < 2.4

func hint(P: Player) -> String:
	if not near(P): return ""
	return "E: press the button" if dry() else "A button… it won't budge with all this water pressing on it"

func press(P: Player) -> void:
	if active: return
	if not dry():
		G.say("The button won't budge. All that water is pressing it shut. Drain the rest of the Earth first.", 5)
		G.sfx.play("click")
		return
	active = true
	t = 0.0
	warp_done = false
	G.state = "cutscene"
	G.menu_open = false
	G.sfx.play("click")
	P.vx = 0; P.vz = 0; P.vy = 0

## markers: point the way to the button once the Earth is dry
func marker(P):
	if dry() and not active and not G.S.get("won", false): return [btn_pos + Vector3(0, 2.5, 0), "The bottom of the trench"]
	return null

# ---------------------------------------------------------------- the cutscene
func _process(dt: float) -> void:
	var on := dry()
	btn_mat.albedo_color = Color("4dff9a") if on else Color("ff4a4a")
	btn_mat.emission = Color("4dff9a") if on else Color("ff3030")
	btn_mat.emission_energy_multiplier = (1.5 + sin(G.time * 4) * .8) if on else .8
	if not active: return
	dt = minf(dt, .1) # (a hitch shouldn't skip a shot)
	t += dt
	var P: Player = G.player
	var R: Robot = G.robot
	# letterbox bars slide in
	var bh := minf(1, t / .8) * 70
	bars[0].offset_bottom = bh
	bars[1].offset_top = -bh
	cam_on = true
	cam_fov = 50
	var rp := Vector3(P.x, P.y, P.z)
	pit_root.visible = t > .6
	ufo.visible = t > 2.6
	if t < 2.6: # the button goes down, the ground rumbles, the hatch slides open
		button.position.y = btn_pos.y + 1.1 - minf(t * 2, 1) * .18
		G.cam_shake = .25
		var o := G.smooth(clampf((t - .6) / 1.8, 0, 1))
		hatch_l.position.x = pos.x - 3.1 - o * 6.4
		hatch_r.position.x = pos.x + 3.1 + o * 6.4
		if randf() < dt * 30: G.fx.emit(pos + Vector3(randf_range(-6, 6), .3, randf_range(-6, 6)), Vector3(0, 2 + randf() * 2, 0), 1.0, .4, Fx.DUST, -2, 1.5)
		_look(rp + Vector3(-14, 9, 16), pos + Vector3(0, 0, 3))
		if t - dt < .6: G.sfx.play_at("boom", .8, .6)
	elif t < 6.0: # the UFO rises out of the ground
		ufo.visible = true
		var k := G.smooth(clampf((t - 2.6) / 3.0, 0, 1))
		ufo.position = pos + Vector3(0, lerpf(-12, 10, k), 0)
		ufo.rotation.y += dt * 1.2
		if t - dt < 2.6: G.sfx.play_at("whoosh", .9, .5)
		_look(rp + Vector3(-16, 6, 18), ufo.position)
	elif t < 9.5: # it glides over and beams him up
		var k := G.smooth(clampf((t - 6.0) / 1.2, 0, 1))
		var above := Vector3(P.x, P.y + 10, P.z)
		ufo.position = (pos + Vector3(0, 10, 0)).lerp(above, k)
		ufo.rotation.y += dt * 1.2
		var bk := clampf((t - 7.0) / .5, 0, 1)
		beam.visible = bk > 0
		beam_mat.albedo_color.a = .35 * bk
		beam.scale = Vector3(1, 10.5, 1)
		beam.position = Vector3(P.x, P.y + 4.8, P.z)
		if t > 7.4:
			P.y += dt * 3.2 * clampf(t - 7.4, 0, 1)
			P.face += dt * 1.5
			R.AN.happy = 2
		if t - dt < 7.0: G.sfx.play_at("frenzy", .7, .7)
		_look(rp + Vector3(-10, 3, 12), Vector3(P.x, P.y + 4, P.z))
	elif t < 13.5: # into the dome, and off into the sky
		beam.visible = false
		if t - dt < 9.5:
			G.sfx.play_at("whoosh", 1.0, .8)
		var k := clampf((t - 9.5) / 4.0, 0, 1)
		var start := Vector3(P.x, ufo.position.y, P.z)
		ufo.position.y += dt * (2 + k * k * 160)
		ufo.rotation.y += dt * 2
		_robot_in_dome(P)
		var ground_cam := pos + Vector3(-18, 4, 22)
		_look(ground_cam, ufo.position)
		fade.color.a = clampf((t - 12.8) / .7, 0, 1) # a flash as it leaves
	elif t < 20.0: # in space: over his shoulder, out through the dome at the galaxy
		if not warp_done:
			warp_done = true
			G.S.tod = 0.0 # the stars are out
			ufo.position = Vector3(pos.x, 4000, pos.z)
		fade.color.a = maxf(0, 1 - (t - 13.5) / .8)
		ufo.position += Vector3(0, 30, 0) * dt
		ufo.rotation.y = 0
		_robot_in_dome(P)
		R.rotation.y = PI * .25
		_stars(dt)
		var head: Vector3 = ufo.position + Vector3(0, 2.9, 0)
		var fwd := Vector3(sin(R.rotation.y), .12, cos(R.rotation.y)).normalized()
		cam_fov = 62
		_look(head - fwd * 2.4 + Vector3(.5, .9, 0), head + fwd * 10 + Vector3(0, 1.5, 0))
		_caption("Off to explore the galaxy!", t - 14.5)
	elif t < 26.0: # outside: his face pressed to the glass, stars streaming past
		ufo.position += Vector3(0, 30, 0) * dt
		_robot_in_dome(P)
		R.rotation.y = PI * .25
		_stars(dt)
		var head: Vector3 = ufo.position + Vector3(0, 2.9, 0)
		var fwd := Vector3(sin(R.rotation.y), 0, cos(R.rotation.y))
		var side := fwd.cross(Vector3.UP)
		cam_fov = 45
		_look(head + fwd * 5.5 + side * 1.2 + Vector3(0, .4, 0), head + Vector3(0, .2, 0))
		_caption("", 0)
		fade.color = Color(0, 0, 0, clampf((t - 24.8) / 1.2, 0, 1))
	else:
		_finish()

func _robot_in_dome(P: Player) -> void:
	P.x = ufo.position.x
	P.z = ufo.position.z
	P.y = ufo.position.y + 1.4
	G.robot.position = Vector3(P.x, P.y, P.z) # this frame, not next (the saucer is moving fast)
	P.vx = 0; P.vz = 0; P.vy = 0
	var R: Robot = G.robot
	R.AN.happy = 2
	# hands up against the glass, looking out
	R.part("arms.0").rotation = Vector3(-2.0, 0, -.6)
	R.part("arms.1").rotation = Vector3(-2.0, 0, .6)

func _stars(dt: float) -> void:
	for k in 6:
		var a := randf() * TAU
		var p := ufo.position + Vector3(cos(a) * randf_range(8, 30), randf_range(10, 40), sin(a) * randf_range(8, 30))
		G.fx.emit(p, Vector3(0, -80, 0), .6, .18, [.85, .92, 1], 0, 0)
	for l in ufo_rim.size():
		(ufo_rim[l] as Node3D).visible = int(G.time * 8 + l) % 3 != 0

func _caption(s: String, k: float) -> void:
	caption.text = s
	caption.modulate.a = clampf(k / .6, 0, 1) if s != "" else maxf(0, caption.modulate.a - .05)

func _look(from: Vector3, at: Vector3) -> void:
	var xf := Transform3D(Basis(), from)
	cam_xf = xf.looking_at(at, Vector3.UP)
	# set the camera right away too (the main loop has already placed it for this frame)
	var cam: Camera3D = G.main.cam
	cam.global_transform = cam_xf.translated_local(Vector3((randf() - .5), (randf() - .5), 0) * G.cam_shake)
	cam.fov = cam_fov

func _finish() -> void:
	active = false
	cam_on = false
	G.S.won = true
	G.S.dry = true
	for b in bars:
		b.offset_bottom = 0 if b == bars[0] else b.offset_bottom
	bars[0].offset_bottom = 0
	bars[1].offset_top = 0
	caption.modulate.a = 0
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 1.0)
	ufo.visible = false
	# he's back at the bottom of the trench if you keep playing
	var P: Player = G.player
	P.x = btn_pos.x + 2; P.z = btn_pos.z + 2; P.y = G.ground_at(P.x, P.z)
	G.state = "end"
	G.main.save()
	G.main.ui.show_ending()
