class_name World
extends Node3D
## Sky, light, fog, the basin floor and the water.

const SUN_DIR := Vector3(.55, .75, .35)
## The Compatibility renderer lights in sRGB space, so these are lower and flatter than the web version's
## (which lit in linear space, then tone-mapped); tuned so the two look alike.
const SUN_E := .45
const AMB_E := .75
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var bounce: DirectionalLight3D
var terrain_mat: ShaderMaterial
var patch_mat: ShaderMaterial
var water_mat: ShaderMaterial
var patch: MeshInstance3D
var water: MeshInstance3D
var wpatch: MeshInstance3D
var wpatch_mat: ShaderMaterial
var wp_cx := 1e9
var wp_cz := 1e9
const WPN := 192 # the wave patch: 1 m grid over 192 m
var sky_mat: ShaderMaterial
var owner_img: Image
var owner_tex: ImageTexture
var level_img: Image
var level_tex: ImageTexture
var patch_cx := 1e9
var patch_cz := 1e9
const PH := 96.0
const PN := 128

func _ready() -> void:
	_environment()
	_lake_textures()
	_terrain()
	_water()

func _environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("sun_dir", SUN_DIR.normalized())
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dff2ff")
	env.ambient_light_energy = AMB_E
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("cfeaff")
	env.fog_light_energy = 1.0
	env.fog_density = 1.0
	env.fog_sky_affect = 0.0
	env.fog_depth_begin = 300
	env.fog_depth_end = 4500
	env.fog_depth_curve = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("fff0d6")
	sun.light_energy = SUN_E
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70
	sun.shadow_bias = .06
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -SUN_DIR, Vector3.UP)
	fill = DirectionalLight3D.new()
	fill.light_color = Color("c8dcff")
	fill.light_energy = .12
	add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, -Vector3(-.55, .5, -.65), Vector3.UP)
	# the hemisphere light's ground half: warm light bouncing up off the sand
	bounce = DirectionalLight3D.new()
	bounce.light_color = Color("7a6448")
	bounce.light_energy = .15
	add_child(bounce)
	bounce.look_at_from_position(Vector3.ZERO, Vector3(0.05, 1, 0.02), Vector3.FORWARD)

func set_shadows(on: bool) -> void:
	sun.shadow_enabled = on

# ---------------------------------------------------------------- shared textures
var hmap_tex: ImageTexture
var cmap_tex: ImageTexture
var lattice_tex: ImageTexture

func _lake_textures() -> void:
	var hb := G.h.to_byte_array()
	hmap_tex = ImageTexture.create_from_image(Image.create_from_data(G.GN, G.GN, false, Image.FORMAT_RF, hb))
	cmap_tex = ImageTexture.create_from_image(Image.create_from_data(G.GN, G.GN, false, Image.FORMAT_RGBA8, G.color_bytes))
	lattice_tex = ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_RF, G.noise.to_byte_array()))
	owner_img = Image.create(G.GN, G.GN, false, Image.FORMAT_RF)
	owner_tex = ImageTexture.create_from_image(owner_img)
	level_img = Image.create(G.MAX_SLOTS, 1, false, Image.FORMAT_RF)
	level_tex = ImageTexture.create_from_image(level_img)

func _bind_common(m: ShaderMaterial) -> void:
	m.set_shader_parameter("hmap", hmap_tex)
	m.set_shader_parameter("cmap", cmap_tex)
	m.set_shader_parameter("lattice", lattice_tex)
	m.set_shader_parameter("owner_tex", owner_tex)
	m.set_shader_parameter("level_tex", level_tex)

## which lake owns each vertex changes only when lakes split or dry up
func refresh_owner() -> void:
	var a := PackedFloat32Array()
	a.resize(G.NV)
	for k in G.NV: a[k] = G.lake_owner[k]
	owner_img.set_data(G.GN, G.GN, false, Image.FORMAT_RF, a.to_byte_array())
	owner_tex.update(owner_img)

## lake levels move every frame while draining
func refresh_levels() -> void:
	level_img.set_data(G.MAX_SLOTS, 1, false, Image.FORMAT_RF, G.levels.to_byte_array())
	level_tex.update(level_img)
	for m in [water_mat, wpatch_mat]:
		m.set_shader_parameter("sea_slot", float(G.sea.slot) if G.sea else -1.0)
		m.set_shader_parameter("splashes", G.splash_uniform())

# ---------------------------------------------------------------- terrain
func _grid_indices(n: int, w: int) -> PackedInt32Array:
	var idx := PackedInt32Array()
	idx.resize(n * n * 6)
	var p := 0
	for j in n:
		for i in n:
			var a := j * w + i
			var b := a + 1
			var c := a + w
			var d := c + 1
			# same triangles as the web version (a,c,b)(b,c,d), wound clockwise for Godot
			idx[p] = a; idx[p + 1] = b; idx[p + 2] = c
			idx[p + 3] = b; idx[p + 4] = d; idx[p + 5] = c
			p += 6
	return idx

func _terrain() -> void:
	var sh := load("res://shaders/terrain.gdshader")
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = sh
	_bind_common(terrain_mat)
	patch_mat = ShaderMaterial.new()
	patch_mat.shader = sh
	_bind_common(patch_mat)
	patch_mat.set_shader_parameter("is_patch", 1.0)
	var pos := PackedVector3Array()
	pos.resize(G.NV)
	for k in G.NV: pos[k] = Vector3(G.vX(k), G.h[k], G.vZ(k))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_INDEX] = _grid_indices(G.GN - 1, G.GN)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var t := MeshInstance3D.new()
	t.mesh = m
	t.material_override = terrain_mat
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(t)
	# the detailed patch: a flat grid; the shader lifts it onto the ground wherever it is
	var pv := PackedVector3Array()
	var st := 2 * PH / PN
	for j in PN + 1:
		for i in PN + 1:
			pv.append(Vector3(-PH + i * st, 0, -PH + j * st))
	var pa := []
	pa.resize(Mesh.ARRAY_MAX)
	pa[Mesh.ARRAY_VERTEX] = pv
	pa[Mesh.ARRAY_INDEX] = _grid_indices(PN, PN + 1)
	var pm := ArrayMesh.new()
	pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa)
	pm.custom_aabb = AABB(Vector3(-PH, -12000, -PH), Vector3(2 * PH, 14000, 2 * PH))
	patch = MeshInstance3D.new()
	patch.mesh = pm
	patch.material_override = patch_mat
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)

func update_patch(px: float, pz: float) -> void:
	# the wave patch moves in whole 8 m steps (a multiple of its 1 m grid, so the waves don't swim)
	var wx := roundf(px / 8) * 8
	var wz := roundf(pz / 8) * 8
	if wx != wp_cx or wz != wp_cz:
		wp_cx = wx
		wp_cz = wz
		wpatch.position = Vector3(wx, 0, wz)
		var wc := Vector3(wx, wz, PH)
		water_mat.set_shader_parameter("patch_c", wc)
		wpatch_mat.set_shader_parameter("patch_c", wc)
		G.wave_patch = wc
	var cx := roundf(px / 24) * 24
	var cz := roundf(pz / 24) * 24
	if cx == patch_cx and cz == patch_cz: return
	patch_cx = cx
	patch_cz = cz
	patch.position = Vector3(cx, 0, cz)
	var pc := Vector3(cx, cz, PH)
	terrain_mat.set_shader_parameter("patch_c", pc)
	patch_mat.set_shader_parameter("patch_c", pc)

# ---------------------------------------------------------------- water
func _water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	_bind_common(water_mat)
	var nimg := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes("res://data/water_n.rgba8"))
	nimg.generate_mipmaps()
	water_mat.set_shader_parameter("nmap", ImageTexture.create_from_image(nimg))
	var fimg := Image.create_from_data(128, 128, false, Image.FORMAT_L8, FileAccess.get_file_as_bytes("res://data/foam.r8"))
	fimg.generate_mipmaps()
	water_mat.set_shader_parameter("foam", ImageTexture.create_from_image(fimg))
	water_mat.set_shader_parameter("sun_dir", SUN_DIR.normalized())
	water_mat.render_priority = 2
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	pos.resize(G.NV)
	uv.resize(G.NV)
	for k in G.NV:
		pos[k] = Vector3(G.vX(k), 0, G.vZ(k))
		uv[k] = Vector2(k % G.GN, k / G.GN)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = _grid_indices(G.GN - 1, G.GN)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-G.HALF, -12000, -G.HALF), Vector3(2 * G.HALF, 12100, 2 * G.HALF))
	water = MeshInstance3D.new()
	water.mesh = m
	water.material_override = water_mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# the wave patch around the player
	wpatch_mat = water_mat.duplicate()
	wpatch_mat.set_shader_parameter("is_patch", 1.0)
	var pv := PackedVector3Array()
	var st := 2 * PH / WPN
	for j in WPN + 1:
		for i in WPN + 1:
			pv.append(Vector3(-PH + i * st, 0, -PH + j * st))
	var pa := []
	pa.resize(Mesh.ARRAY_MAX)
	pa[Mesh.ARRAY_VERTEX] = pv
	pa[Mesh.ARRAY_INDEX] = _grid_indices(WPN, WPN + 1)
	var pm := ArrayMesh.new()
	pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pa)
	pm.custom_aabb = AABB(Vector3(-PH, -12000, -PH), Vector3(2 * PH, 12100, 2 * PH))
	wpatch = MeshInstance3D.new()
	wpatch.mesh = pm
	wpatch.material_override = wpatch_mat
	wpatch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wpatch)

func set_time(t: float) -> void:
	terrain_mat.set_shader_parameter("t_game", t)
	patch_mat.set_shader_parameter("t_game", t)
	water_mat.set_shader_parameter("t_game", t)
	wpatch_mat.set_shader_parameter("t_game", t)

func set_sea(L: float) -> void:
	terrain_mat.set_shader_parameter("sea_level", L)
	patch_mat.set_shader_parameter("sea_level", L)

## fog and light change underwater and with depth
const SKY_TOP_DAY := Color("cfeaff")
const DEEP_AIR := Color("2a3550")
const UNDER := Color("0b4a6e")
const UNDER_DEEP := Color("020a18")
func set_view(uw: bool, depth_below: float, cam_y: float) -> void:
	if uw:
		var c := UNDER.lerp(UNDER_DEEP, clampf(depth_below / 400, 0, 1))
		env.fog_light_color = c
		env.fog_depth_begin = 1
		env.fog_depth_end = lerpf(90, 30, clampf(depth_below / 400, 0, 1))
		sky_mat.set_shader_parameter("dark", .9)
	else:
		var dd := clampf(-cam_y / 3000, 0, 1)
		env.fog_light_color = SKY_TOP_DAY.lerp(DEEP_AIR, dd)
		env.fog_depth_begin = lerpf(300, 150, dd)
		env.fog_depth_end = lerpf(4500, 2200, dd)
		sky_mat.set_shader_parameter("dark", dd * .55)
	# rainstorms darken the day; lightning flashes it
	var storm: float = G.events.storm if G.events else 0.0
	var flash: float = G.events.flash if G.events else 0.0
	if storm > 0 and not uw:
		env.fog_light_color = env.fog_light_color.lerp(Color("5f6b76"), storm * .85)
		env.fog_depth_end = lerpf(env.fog_depth_end, 900, storm)
		env.fog_depth_begin = lerpf(env.fog_depth_begin, 40, storm)
		sky_mat.set_shader_parameter("dark", maxf(clampf(-cam_y / 3000, 0, 1) * .55, storm * .62))
	sun.light_energy = SUN_E * (.42 if uw else 1.0) * (1 - .75 * storm)
	env.ambient_light_energy = AMB_E * (.72 if uw else 1.0) * (1 - .4 * storm) + flash * 1.2
