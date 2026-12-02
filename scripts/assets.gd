class_name Assets
## The Blender-made models (models/*.glb, built by tools/blender/build_assets.py). Their materials are
## just named slots; the colours live here, so the palette is tuned in one place. Cel-shaded like
## everything else.

const PALETTE := {
	"bamboo": Color("d6ad5c"), "bamboo_ring": Color("9a7232"),
	"wood": Color("b0723f"), "wood_light": Color("c98a4e"), "wood_dark": Color("75462a"),
	"thatch": Color("d9ae5c"), "thatch_light": Color("e8c477"), "thatch_dark": Color("7d5a2e"),
	"rope": Color("e2d2a2"), "rock": Color("ffffff"),
	"trunk": Color("a3713f"), "frond": Color("5cb43e"), "coconut": Color("6e4a2a"),
}

static var _meshes := {}

## the model's mesh (the first mesh in the file), with its slots painted from the palette
static func mesh(name: String, paint := true) -> Mesh:
	var key := name + ("" if paint else ":raw")
	if _meshes.has(key): return _meshes[key]
	var ps: PackedScene = load("res://models/%s.glb" % name)
	var root := ps.instantiate()
	var mi: MeshInstance3D = root if root is MeshInstance3D else root.find_children("*", "MeshInstance3D", true, false)[0]
	var m: ArrayMesh = (mi.mesh as ArrayMesh).duplicate()
	root.free()
	if paint:
		for i in m.get_surface_count():
			var src := m.surface_get_material(i)
			var nm: String = src.resource_name if src else ""
			nm = nm.get_slice(".", 0)
			m.surface_set_material(i, material(nm, m.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR != 0))
	_meshes[key] = m
	return m

static var _mats := {}
static func material(nm: String, vcol := false) -> StandardMaterial3D:
	var key := nm + str(vcol)
	if _mats.has(key): return _mats[key]
	var s := StandardMaterial3D.new()
	s.albedo_color = PALETTE.get(nm, Color.MAGENTA)
	s.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	s.roughness = .06
	if vcol:
		s.vertex_color_use_as_albedo = true
		s.vertex_color_is_srgb = false
	if nm.begins_with("thatch"): s.cull_mode = BaseMaterial3D.CULL_DISABLED # (the hem is seen from underneath too)
	s.set_meta("toon", true)
	_mats[key] = s
	return s

## a ready-to-place instance of a model
static func instance(name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
