class_name Assets
## The Blender-made models (models/*.glb, built by tools/blender/build_assets.py). Their materials are
## just named slots; the colours live here, so the palette is tuned in one place. Cel-shaded like
## everything else.

const PALETTE := {
	"reef": Color.WHITE, # (the build_v2 models: their colours are all in the vertex colours)
	"bamboo": Color("d6ad5c"), "bamboo_ring": Color("9a7232"),
	"wood": Color("b0723f"), "wood_light": Color("c98a4e"), "wood_dark": Color("75462a"),
	"thatch": Color("d9ae5c"), "thatch_light": Color("e8c477"), "thatch_dark": Color("7d5a2e"),
	"rope": Color("e2d2a2"), "rock": Color("ffffff"),
	"trunk": Color("a3713f"), "frond": Color("5cb43e"), "coconut": Color("6e4a2a"),
	# the depot stages
	"crate": Color("c98a4e"), "crate_dark": Color("7a4a2a"), "cap": Color("2f7fe8"), "label": Color("ff6a4d"),
	"pail": Color("8fb4c8"), "pail_band": Color("5d7f94"), "wire": Color("c9d2d8"),
	"enamel": Color("f7f4ec"), "enamel_in": Color("dfe9ee"), "gold": Color("e8b23a"),
	"cedar": Color("b8693c"), "cedar_light": Color("cc7c47"), "cedar_dark": Color("7d4427"), "hoop": Color("3f8f8a"),
	"tile": Color("3d9fe0"), "tile_b": Color("5cb8ef"), "coping": Color("fbf7ee"), "pool_floor": Color("57c3f0"), "lane": Color("1d4f9e"),
	"chrome": Color("dfe6ec"), "deck_tile": Color("efe3c8"), "board": Color("f2f2f2"), "board_dark": Color("2e6fd0"),
	"tank": Color("e9e1cf"), "tank_band": Color("3f8f8a"), "rivet": Color("2c5f5c"),
	"stone": Color("b9ad9b"), "stone_dark": Color("8f8473"), "roof_a": Color("e2493a"), "roof_b": Color("fbf3e4"),
	"flag": Color("ffd23c"), "copper": Color("d68545"),
	# the props (build_props.py)
	"part": Color("ffffff"), "umb_a": Color("ef4a3c"), "umb_b": Color("fbf3e4"), "umb_tip": Color("ffd23c"),
	"fab_a": Color("2fa8d8"), "fab_b": Color("fbf3e4"),
	"hull_white": Color("f7f5ee"), "hull_stripe": Color("ff6a3d"), "hull_bottom": Color("2a6fb8"), "hull_trim": Color("1d3557"),
	"deck": Color("d9a86a"), "seat": Color("3a6f8f"), "motor": Color("ff6a3d"),
	# the robot's gear, the field pump and the supply ship (build_gear.py)
	"strap": Color("2c313a"), "steel": Color("b8c2cc"), "olive": Color("7a8a3e"), "canvas": Color("a89a6a"),
	"jerry": Color("d8352a"), "scuba": Color("ffbe2e"), "drum": Color("2f6fd8"), "tanker": Color("e4eaf0"),
	"void": Color("2a1f4a"), "void_glow": Color("b98cff"), "pump_body": Color("9aa6b2"), "bilge": Color("ffcf3a"),
	"bilge_dark": Color("c79a1e"), "firered": Color("e23d2f"), "brass": Color("e6b04a"), "vac": Color("ff8a2a"),
	"gaunt": Color("2b3a7a"), "arm_metal": Color("c9d1da"), "arm_dark": Color("3a4048"), "accent": Color("ff8a3c"),
	"pontoon": Color("ff8a2a"), "ship_hull": Color("8a5530"), "ship_dark": Color("4e301c"), "ship_trim": Color("e8b23a"),
	"ship_red": Color("d8443a"), "sail": Color("f4ead2"), "drop_blue": Color("4fc3ff"), "cannon": Color("2a2d35"),
	# the underwater set (build_sea.py)
	"chest_wood": Color("8a5a32"), "chest_dark": Color("4a2e1a"), "moss": Color("6fa055"), "grass": Color("7cc24e"),
	"wreck_wood": Color("6e5a44"), "wreck_wood2": Color("5e4c3a"), "wreck_dark": Color("3e3226"), "wreck_rot": Color("4f5a3a"),
	"wreck_slime": Color("4f6a48"), "wreck_stripe": Color("7a4a3e"), "rag": Color("c9c2a8"), "barnacle": Color("d8d2c0"),
	"kelp": Color("4f8a3a"), "bone": Color("ece4cf"), "stack_rock": Color("9a8e80"), "stack_dark": Color("7a6f63"),
	"shell": Color("6a7a3a"), "shell_rim": Color("d9cf9a"), "scute": Color("4f5c2a"), "belly": Color("e3d8a2"),
	"skin": Color("9ab878"), "skin_dark": Color("6d8a52"), "eye": Color("15181e"),
	# the last props (build_misc.py)
	"crab_shell": Color("e8603a"), "crab_belly": Color("f6b48a"), "crab_claw": Color("f2784a"),
	"gull_white": Color("f4f4f0"), "gull_grey": Color("9aa3ad"), "gull_tip": Color("2a2d33"), "beak": Color("f2b233"),
	"pet_red": Color("e2522f"), "pet_belly": Color("ffc59a"), "pet_tip": Color("f2a07a"),
	"slug_foot": Color("dfe58a"), "slug_skin": Color("c9d65a"), "slug_spot": Color("8fa23a"), "cheek": Color("ff9aa8"), "slug_mouth": Color("4b5520"),
	"hair_silver": Color("dcdce4"), "shawl": Color("e86aa2"), "shawl_dark": Color("c04a82"), "yarn": Color("ff9ab8"), "yarn_dark": Color("e87098"),
	"coat": Color("f7f7f4"), "coat_shade": Color("dfe3e8"), "tie_blue": Color("3d8bd8"), "amber": Color("ffb43c"),
	"dj_pink": Color("ff4fa0"), "mail_blue": Color("2a6fdb"), "leather": Color("8a5a2b"), "leather_dark": Color("5e3c1c"),
	"tie_red": Color("d4243a"), "brella_gold": Color("f2c14e"), "brella_black": Color("1b1c22"),
	"alien_metal": Color("3a4048"), "alien_panel": Color("4c5560"), "alien_glyph": Color("7dffb0"),
	"ufo_silver": Color("c9d3de"), "ufo_band": Color("7f8a99"), "iron": Color("2b2b30"), "soil": Color("5a3f28"),
	"palm_trunk": Color("a0784e"), "party_pink": Color("ff5b7a"), "party_blue": Color("4f6bff"), "party_purple": Color("c86bff"),
	"knit_red": Color("e8465a"), "knit_cream": Color("f4efe6"), "knit_blue": Color("3d8bd8"), "navy": Color("1d2533"),
	"vent_rock": Color("4a4440"), "vent_glow": Color("d9772e"), "radio_teal": Color("2f9e96"),
	# the extras (build_extras.py)
	"beak_dark": Color("3a3026"), "cable_band": Color("f2c14e"), "cable_black": Color("25272c"), "cafe_cream": Color("fbf3e4"), "cafe_green": Color("3f9a7a"), "cafe_green_dark": Color("2c7058"), "cassette": Color("2a2d35"), "container": Color("c8452e"), "container_dark": Color("8f2f20"), "coral": Color("ff7a8a"), "diamond": Color("dff6ff"), "duck": Color("ffd23c"), "knit_blue_light": Color("7ab8f0"), "knit_red_dark": Color("c23447"), "knit_yellow": Color("ffd23c"), "lime": Color("9fd84a"), "lime_dark": Color("4f9a2a"), "marble": Color("efe7d6"), "marble_dark": Color("cfc4ad"), "paper": Color("f2e8cc"), "pearl": Color("f6efe6"), "probe": Color("16181d"), "probe_glow": Color("6ff2ff"), "rust": Color("a5532a"), "socket_grey": Color("9aa6b2"), "sub_dark": Color("3a3f4a"), "sub_glass": Color("7fd8ff"), "sub_yellow": Color("f2b62a"), "tape_brown": Color("5a3a22"), "window_lit": Color("ffd27a"),
	"cardboard": Color("c8935a"), "sand": Color("e9cf96"), "sand_wet": Color("d4b47a"), "seashell": Color("ffd9d0"),
	"drain_steel": Color("7d8790"), "screen_frame": Color("23272e"), "foam": Color("f4fbff"),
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
	if nm.begins_with("thatch") or nm.begins_with("umb_") or nm in ["rag", "flag", "roof_a", "roof_b", "hull_white", "hull_stripe", "hull_bottom", "sail", "ship_hull", "ship_red", "ship_dark"]: s.cull_mode = BaseMaterial3D.CULL_DISABLED # (seen from both sides)
	if nm == "glass": # see-through, so you watch the water rise inside
		s.albedo_color = Color(.78, .93, 1.0, .22)
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.specular_mode = BaseMaterial3D.SPECULAR_TOON
		s.roughness = .15
		s.rim_enabled = true
		s.rim = .5
		s.rim_tint = .2
	s.set_meta("toon", true)
	_mats[key] = s
	return s

## a ready-to-place instance of a model
static func instance(name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
