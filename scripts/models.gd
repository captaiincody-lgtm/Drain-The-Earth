class_name Models
extends RefCounted
## Builds Godot meshes, materials and node trees from data/scene.json (exported from the web version
## by tools/export_scene.py), so every hand-made model matches the original exactly.

var D: Dictionary
var _meshes := {}
var _mats := {}
var textures := {} # name -> Texture2D (face, label, glow, foot are filled in by their owners)
var mat_by_index := {} # export index -> Material (shared, so recolouring the robot works)

const SWAY_SHADER := preload("res://shaders/sway.gdshader")
const HALO_SHADER := preload("res://shaders/halo.gdshader")

func _init() -> void:
	var t := Time.get_ticks_msec()
	D = JSON.parse_string(FileAccess.get_file_as_string("res://data/scene.json"))
	textures["glow"] = _glow_tex()
	print("models: scene.json parsed in %d ms" % (Time.get_ticks_msec() - t))

static func lin2srgb(c: Array) -> Color:
	return Color(c[0], c[1], c[2]).linear_to_srgb()

static func f32(s: String) -> PackedFloat32Array:
	return Marshalls.base64_to_raw(s).to_float32_array()

# ---------------------------------------------------------------- meshes
## flat = face normals (three.js flatShading); three.js winds front faces counter-clockwise, Godot clockwise.
func mesh(gi: int, flat := false) -> ArrayMesh:
	var key := gi * 2 + (1 if flat else 0)
	if _meshes.has(key): return _meshes[key]
	var g: Dictionary = D.geos[gi]
	var P := f32(g.pos)
	var nv := P.size() / 3
	var pos := PackedVector3Array()
	pos.resize(nv)
	for i in nv: pos[i] = Vector3(P[3 * i], P[3 * i + 1], P[3 * i + 2])
	var nrm := PackedVector3Array()
	if g.has("nrm"):
		var N := f32(g.nrm)
		nrm.resize(nv)
		for i in nv: nrm[i] = Vector3(N[3 * i], N[3 * i + 1], N[3 * i + 2])
	var uv := PackedVector2Array()
	if g.has("uv"):
		var U := f32(g.uv)
		uv.resize(nv)
		for i in nv: uv[i] = Vector2(U[2 * i], 1.0 - U[2 * i + 1])
	var col := PackedColorArray()
	if g.has("col"):
		var C := f32(g.col)
		col.resize(nv)
		for i in nv: col[i] = Color(C[3 * i], C[3 * i + 1], C[3 * i + 2]).linear_to_srgb() # the Compatibility renderer lights in sRGB space
	var aw := PackedVector2Array()
	if g.has("aw"):
		var W := f32(g.aw)
		aw.resize(nv)
		for i in nv: aw[i] = Vector2(W[i], 0)
	var idx := PackedInt32Array()
	if g.has("idx"):
		idx = Marshalls.base64_to_raw(g.idx).to_int32_array()
	else:
		idx.resize(nv - nv % 3)
		for i in idx.size(): idx[i] = i
	# reverse the winding
	for t in range(0, idx.size() - 2, 3):
		var a := idx[t + 1]
		idx[t + 1] = idx[t + 2]
		idx[t + 2] = a
	if flat:
		var p2 := PackedVector3Array(); var n2 := PackedVector3Array(); var u2 := PackedVector2Array(); var c2 := PackedColorArray(); var w2 := PackedVector2Array()
		var n := idx.size()
		p2.resize(n); n2.resize(n)
		if uv.size(): u2.resize(n)
		if col.size(): c2.resize(n)
		if aw.size(): w2.resize(n)
		for t in range(0, n - 2, 3):
			var a := pos[idx[t]]; var b := pos[idx[t + 1]]; var c := pos[idx[t + 2]]
			var fn := (c - a).cross(b - a).normalized()
			for q in 3:
				var vi := idx[t + q]
				p2[t + q] = pos[vi]; n2[t + q] = fn
				if uv.size(): u2[t + q] = uv[vi]
				if col.size(): c2[t + q] = col[vi]
				if aw.size(): w2[t + q] = aw[vi]
		pos = p2; nrm = n2; uv = u2; col = c2; aw = w2
		idx = PackedInt32Array()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	if nrm.size(): arr[Mesh.ARRAY_NORMAL] = nrm
	if uv.size(): arr[Mesh.ARRAY_TEX_UV] = uv
	if col.size(): arr[Mesh.ARRAY_COLOR] = col
	if aw.size(): arr[Mesh.ARRAY_TEX_UV2] = aw
	if idx.size(): arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	if pos.size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = m
	return m

func is_flat(mi: int) -> bool:
	return mi >= 0 and bool(D.mats[mi].get("flat", false))

# ---------------------------------------------------------------- materials
func tex(name) -> Texture2D:
	if name == null: return null
	var s: String = name
	if textures.has(s): return textures[s]
	if s.begins_with("img:"):
		var b64 := s.substr(s.find(",") + 1)
		var img := Image.new()
		img.load_png_from_buffer(Marshalls.base64_to_raw(b64))
		img.generate_mipmaps()
		var t := ImageTexture.create_from_image(img)
		textures[s] = t
		return t
	return null

## inst_col: the mesh is a MultiMesh with per-instance colours (three.js multiplies them into the colour)
func material(mi: int, inst_col := false) -> Material:
	var key := mi * 2 + (1 if inst_col else 0)
	if _mats.has(key): return _mats[key]
	var m: Dictionary = D.mats[mi]
	var prog: String = m.get("prog", "")
	var out: Material
	if prog.begins_with("sway:"):
		var sm := ShaderMaterial.new()
		sm.shader = SWAY_SHADER
		var parts := prog.split(":")
		sm.set_shader_parameter("amt", float(parts[1]))
		sm.set_shader_parameter("stiff", float(parts[2]))
		sm.set_shader_parameter("albedo", lin2srgb(m.c))
		sm.set_shader_parameter("unshaded_mix", 1.0 if m.t == "basic" else 0.0)
		sm.set_shader_parameter("roughness", float(m.get("r", 1.0)))
		sm.set_shader_parameter("use_vc", 1.0 if (m.vc or inst_col) else 0.0)
		out = sm
	elif prog.begins_with("life:"):
		out = null # life materials are made per species in life.gd
	elif m.t == "sprite":
		var hm := ShaderMaterial.new()
		hm.shader = HALO_SHADER
		hm.set_shader_parameter("tex", tex(m.map))
		out = hm
	else:
		var s := StandardMaterial3D.new()
		s.albedo_color = lin2srgb(m.c)
		if m.t == "basic":
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			s.roughness = float(m.get("r", 1.0))
			s.metallic = float(m.get("m", 0.0))
			var e: Array = m.get("e", [0, 0, 0])
			var ei := float(m.get("ei", 1.0))
			if e[0] + e[1] + e[2] > 0.0:
				s.emission_enabled = true
				s.emission = lin2srgb(e)
				s.emission_energy_multiplier = ei
			if m.t == "phys":
				s.clearcoat_enabled = true
				s.clearcoat = 1.0
		if m.vc or inst_col: s.vertex_color_use_as_albedo = true
		var t := tex(m.map)
		if t: s.albedo_texture = t
		if m.tr:
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.albedo_color.a = float(m.op)
			if not m.dw: s.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		if m.add:
			s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if not m.dt: s.no_depth_test = true
		match int(m.side):
			1: s.cull_mode = BaseMaterial3D.CULL_FRONT
			2: s.cull_mode = BaseMaterial3D.CULL_DISABLED
		if not m.get("fog", true): s.disable_fog = true
		out = s
	_mats[key] = out
	if not inst_col: mat_by_index[mi] = out
	return out

# ---------------------------------------------------------------- node trees
## exported geometries swapped for Blender models: geo -> [model, painted from its own palette slots]
## (unpainted ones keep the exported material, so the robot's custom colours still apply)
const SWAP := {
	8: ["rb_torso", false], 9: ["rb_torso_cap", false], 45: ["rb_head", false], 46: ["rb_head_cap", false],
	2: ["rb_foot", false], 6: ["rb_foot", false], 3: ["rb_sole", false], 7: ["rb_sole", false], 56: ["rb_hand", false], 62: ["rb_hand", false],
	594: ["beach_umbrella", true], 595: ["beach_seat", true], 596: ["beach_back", true],
	# the interns and visitors: the robot's rounded parts, and their own arms and legs (build_misc.py)
	212: ["rb_torso", false], 213: ["rb_torso_cap", false], 215: ["rb_head", false], 216: ["rb_head_cap", false],
	208: ["rb_foot", false], 211: ["rb_foot", false], 224: ["rb_hand", false], 229: ["rb_hand", false],
	223: ["in_arm", false], 228: ["in_arm", false], 206: ["in_leg", false], 209: ["in_leg", false],
	# the secrets' little chests and gems (gems keep their colours), the shack's radio ("" hides a part)
	750: ["secret_chest", true], 749: ["secret_gem", false],
	566: ["radio_body", true], 567: ["", true], 568: ["", true], 569: ["", true], 570: ["", true], 571: ["", true],
	572: ["", true], 573: ["", true], 575: ["", true],
}

## Builds a node tree. Named parts end up in `keys` (e.g. "R.torso", "TK.fill").
func build(n: Dictionary, keys: Dictionary) -> Node3D:
	var o: Node3D
	var mt: int = int(n.get("mt", -1))
	match n.t:
		"m":
			var mi := MeshInstance3D.new()
			var sw: Array = SWAP.get(int(n.g), [])
			if sw.size() and sw[0] == "" and ResourceLoader.exists("res://models/radio_body.glb"):
				mi.mesh = mesh(int(n.g), is_flat(mt))
				mi.visible = false # (folded into a remodel)
			elif sw.size() and ResourceLoader.exists("res://models/%s.glb" % sw[0]):
				# a Blender remodel (tools/blender/build_props.py) of the same size and pivot
				mi.mesh = Assets.mesh(sw[0], sw[1])
				if not sw[1]:
					var mm0 := material(mt)
					if mm0: mi.material_override = mm0
			else:
				mi.mesh = mesh(int(n.g), is_flat(mt))
				var mm := material(mt)
				if mm: mi.material_override = mm
			o = mi
		"im":
			var mmi := MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = n.has("ic")
			mm.mesh = mesh(int(n.g), is_flat(mt))
			mm.instance_count = int(n.n)
			var M := f32(n.im)
			var C := f32(n.ic) if n.has("ic") else PackedFloat32Array()
			for i in int(n.n):
				var b := 16 * i
				mm.set_instance_transform(i, Transform3D(Basis(Vector3(M[b], M[b + 1], M[b + 2]), Vector3(M[b + 4], M[b + 5], M[b + 6]), Vector3(M[b + 8], M[b + 9], M[b + 10])), Vector3(M[b + 12], M[b + 13], M[b + 14])))
				if mm.use_colors: mm.set_instance_color(i, Color(C[3 * i], C[3 * i + 1], C[3 * i + 2]).linear_to_srgb())
			mmi.multimesh = mm
			var mat := material(mt, mm.use_colors)
			if mat: mmi.material_override = mat
			o = mmi
		"sp":
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			q.mesh = qm
			q.material_override = material(mt).duplicate()
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			o = q
		_:
			o = Node3D.new()
	o.rotation_order = EULER_ORDER_XYZ
	var q: Array = n.q
	var s: Array = n.s
	o.transform = Transform3D(Basis(Quaternion(q[0], q[1], q[2], q[3])) * Basis.from_scale(Vector3(s[0], s[1], s[2])), Vector3(n.p[0], n.p[1], n.p[2]))
	if int(n.get("v", 1)) == 0: o.visible = false
	if o is GeometryInstance3D:
		(o as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if n.has("cs") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n.has("ro") and o.material_override is BaseMaterial3D and (o.material_override as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			pass
	if n.has("k"):
		keys[n.k] = o
		o.name = String(n.k).replace(".", "_")
	for c in n.get("ch", []):
		o.add_child(build(c, keys))
	return o

static func _glow_tex() -> Texture2D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var a := 0.0
			if r < .18: a = lerpf(1.0, .75, r / .18)
			elif r < .45: a = lerpf(.75, .22, (r - .18) / .27)
			elif r < 1.0: a = lerpf(.22, 0.0, (r - .45) / .55)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)
