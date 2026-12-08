class_name World
extends Node3D
## Sky, light, fog, the basin floor and the water.

const SUN_DIR := Vector3(.55, .75, .35)
## Forward+, lit in linear space and cel-shaded (Wind Waker): a strong warm sun and a cool blue ambient,
## so everything is either sunlit or in soft blue shade.
const SUN_E := .78
const AMB_E := .5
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
const MPN := 200 # the outer wave ring: 4 m grid over 800 m, so the big waves show from the beach too
const MPS := 4.0
var mpatch: MeshInstance3D
var mpatch_mat: ShaderMaterial
var mp_cx := 1e9
var mp_cz := 1e9
var sky_mat: ShaderMaterial
var owner_img: Image
var owner_tex: ImageTexture
var level_img: Image
var level_tex: ImageTexture
var patch_cx := 1e9
var patch_cz := 1e9
const PH := 96.0
const PN := 128
## the relief ring round the fine patch: a 4 m grid out to 320 m, so the sea floor's ledges, dunes and
## outcrops show as far as you can see under water (the 24 m mesh takes over beyond it)
const RH := 320.0
const RN := 160
var ring: MeshInstance3D
var ring_mat: ShaderMaterial

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	_toon_tree.call_deferred(get_tree().root)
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
	env.ambient_light_color = Color("a9c0ff")
	env.ambient_light_energy = AMB_E
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	# toon grading: bold colour, and a soft bloom on bright things (sun glints, foam, fire)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.04
	env.adjustment_brightness = 1.0
	env.glow_enabled = true
	env.glow_intensity = .4
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.45 # (only real highlights glow: sun glints, fire, lamps; not white paint)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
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
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 120
	sun.shadow_blur = 1.2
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

# ---------------------------------------------------------------- cel shading for every model
## Every standard material in the game (the props, the robot, the depot, the boat...) becomes a toon
## material as it appears: a crisp light/shade step instead of a gradual falloff, small hard
## highlights only on metal, and metal toned down (cel-shaded metal reads as dark without reflections).
func _on_node_added(n: Node) -> void:
	if n is GeometryInstance3D: _toon_node.call_deferred(n)

func _toon_tree(root: Node) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false): _toon_node(n)

func _toon_node(n: Node) -> void:
	if not is_instance_valid(n): return
	var gi := n as GeometryInstance3D
	_toon_mat(gi.material_override)
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
		for i in (gi as MeshInstance3D).get_surface_override_material_count(): _toon_mat((gi as MeshInstance3D).get_surface_override_material(i))
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
		mesh = (gi as MultiMeshInstance3D).multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count(): _toon_mat(mesh.surface_get_material(i))

func _toon_mat(m: Material) -> void:
	var b := m as BaseMaterial3D
	if b == null or b.has_meta("toon") or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: return
	b.set_meta("toon", true)
	b.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var metal := b.metallic > .3
	b.specular_mode = BaseMaterial3D.SPECULAR_TOON if metal else BaseMaterial3D.SPECULAR_DISABLED
	b.roughness = .06 if not metal else .25 # (toon diffuse uses roughness as the width of the light/shade edge)
	b.metallic = b.metallic * .35
	b.clearcoat_enabled = false
	if b.vertex_color_use_as_albedo: b.vertex_color_is_srgb = true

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
	var fs := PackedVector4Array()
	for f in G.flat_sites: fs.append(f)
	while fs.size() < 8: fs.append(Vector4.ZERO)
	m.set_shader_parameter("flat_sites", fs)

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
	for m in [water_mat, wpatch_mat, mpatch_mat]:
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
	_loop_copies(t)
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
	ring_mat = ShaderMaterial.new()
	ring_mat.shader = sh
	_bind_common(ring_mat)
	ring_mat.set_shader_parameter("is_patch", 1.0)
	var rv := PackedVector3Array()
	var rs := 2 * RH / RN
	for j in RN + 1:
		for i in RN + 1:
			rv.append(Vector3(-RH + i * rs, 0, -RH + j * rs))
	var ra := []
	ra.resize(Mesh.ARRAY_MAX)
	ra[Mesh.ARRAY_VERTEX] = rv
	ra[Mesh.ARRAY_INDEX] = _grid_indices(RN, RN + 1)
	var rm := ArrayMesh.new()
	rm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ra)
	rm.custom_aabb = AABB(Vector3(-RH, -12000, -RH), Vector3(2 * RH, 14000, 2 * RH))
	ring = MeshInstance3D.new()
	ring.mesh = rm
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

## the world loops, so the basin is drawn again on all eight sides (same mesh, same material): looking
## past an edge you see the other side, and crossing it is seamless. Off-screen copies are culled.
var copies: Array = []
func _loop_copies(src: MeshInstance3D) -> void:
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dz == 0: continue
			var c := MeshInstance3D.new()
			c.mesh = src.mesh
			c.material_override = src.material_override
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c.position = Vector3(dx * G.WIDE, 0, dz * G.WIDE)
			add_child(c)
			copies.append(c)

func update_patch(px: float, pz: float) -> void:
	# the wave patch moves in whole 8 m steps (a multiple of its 1 m grid, so the waves don't swim)
	var wx := roundf(px / 8) * 8
	var wz := roundf(pz / 8) * 8
	if wx != wp_cx or wz != wp_cz:
		wp_cx = wx
		wp_cz = wz
		wpatch.position = Vector3(wx, 0, wz)
		var wc := Vector3(wx, wz, PH)
		wpatch_mat.set_shader_parameter("patch_c", wc)
		mpatch_mat.set_shader_parameter("hole_c", wc)
	# the outer ring moves in 16 m steps; the coarse water leaves a hole for it, and the detailed
	# waves fade out at its edge (both meshes use the same fade, so they meet without a seam)
	var mx := roundf(px / 16) * 16
	var mz := roundf(pz / 16) * 16
	if mx != mp_cx or mz != mp_cz:
		mp_cx = mx
		mp_cz = mz
		mpatch.position = Vector3(mx, 0, mz)
		var mc := Vector3(mx, mz, MPN * MPS / 2)
		water_mat.set_shader_parameter("patch_c", mc)
		for m in [wpatch_mat, mpatch_mat]:
			m.set_shader_parameter("fade_c", mc)
		mpatch_mat.set_shader_parameter("patch_c", mc)
		G.wave_patch = mc
	var cx := roundf(px / 24) * 24
	var cz := roundf(pz / 24) * 24
	if cx == patch_cx and cz == patch_cz: return
	patch_cx = cx
	patch_cz = cz
	patch.position = Vector3(cx, 0, cz)
	ring.position = Vector3(cx, 0, cz)
	var pc := Vector3(cx, cz, PH)
	var rc := Vector3(cx, cz, RH)
	terrain_mat.set_shader_parameter("patch_c", rc) # (the coarse mesh leaves a hole for the ring)
	patch_mat.set_shader_parameter("patch_c", pc)
	patch_mat.set_shader_parameter("fade_c", rc)
	ring_mat.set_shader_parameter("patch_c", rc)
	ring_mat.set_shader_parameter("fade_c", rc)
	ring_mat.set_shader_parameter("hole_c", pc)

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
	_loop_copies(water)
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
	# the outer wave ring
	mpatch_mat = wpatch_mat.duplicate()
	var mh := MPN * MPS / 2
	var mv := PackedVector3Array()
	for j in MPN + 1:
		for i in MPN + 1:
			mv.append(Vector3(-mh + i * MPS, 0, -mh + j * MPS))
	var ma := []
	ma.resize(Mesh.ARRAY_MAX)
	ma[Mesh.ARRAY_VERTEX] = mv
	ma[Mesh.ARRAY_INDEX] = _grid_indices(MPN, MPN + 1)
	var mm := ArrayMesh.new()
	mm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ma)
	mm.custom_aabb = AABB(Vector3(-mh, -12000, -mh), Vector3(2 * mh, 12100, 2 * mh))
	mpatch = MeshInstance3D.new()
	mpatch.mesh = mm
	mpatch.material_override = mpatch_mat
	mpatch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mpatch)

func set_time(t: float) -> void:
	terrain_mat.set_shader_parameter("t_game", t)
	patch_mat.set_shader_parameter("t_game", t)
	ring_mat.set_shader_parameter("t_game", t)
	water_mat.set_shader_parameter("t_game", t)
	wpatch_mat.set_shader_parameter("t_game", t)
	mpatch_mat.set_shader_parameter("t_game", t)

func set_sea(L: float) -> void:
	terrain_mat.set_shader_parameter("sea_level", L)
	patch_mat.set_shader_parameter("sea_level", L)
	ring_mat.set_shader_parameter("sea_level", L)

## fog and light change underwater and with depth
const SKY_TOP_DAY := Color("cfeaff")
const DEEP_AIR := Color("2a3550")
const UNDER := Color("0b4a6e")
const UNDER_DEEP := Color("020a18")
var uw_dark := 0.0
## ---------------------------------------------------------------- day and night
## A day lasts DAY_LEN seconds; the night goes by faster. tod: 0 midnight, .25 sunrise, .5 noon, .75 sunset.
const DAY_LEN := 1080.0
var sun_d := SUN_DIR.normalized()
var moon_d := -SUN_DIR.normalized()
var shoot_t := -1.0
var shoot_a := Vector3.UP
var shoot_b := Vector3.UP
var next_shoot := 20.0
var sky_t := 0.0
func update_sky(dt: float) -> void:
	var S: Dictionary = G.S
	var tod: float = S.get("tod", .32)
	var nightish := tod < .22 or tod > .78
	var nt := tod + dt / DAY_LEN * (1.8 if nightish else 1.0)
	if nt >= 1.0: S.day = int(S.get("day", 0)) + 1
	tod = fmod(nt, 1.0)
	S.tod = tod
	# the sun swings in an arc from east to west, tilted to the south
	var a := (tod - .25) * TAU
	sun_d = Vector3(cos(a) * .85, sin(a), .4).normalized()
	moon_d = Vector3(-cos(a) * .7, -sin(a) * .9 + .15, -.35).normalized()
	G.night = clampf(smoothstep(.06, -.16, sun_d.y), 0, 1)
	G.dusk = clampf(1 - smoothstep(.0, .32, absf(sun_d.y + .02)), 0, 1)
	sky_t += dt
	sky_mat.set_shader_parameter("sun_dir", sun_d)
	sky_mat.set_shader_parameter("moon_dir", moon_d)
	sky_mat.set_shader_parameter("night", G.night)
	sky_mat.set_shader_parameter("dusk", G.dusk)
	sky_mat.set_shader_parameter("cloud_t", G.time)
	sky_mat.set_shader_parameter("star_rot", tod * TAU * .5)
	sky_mat.set_shader_parameter("storm", G.events.storm if G.events else 0.0)
	water_mat.set_shader_parameter("sun_dir", sun_d if sun_d.y > -.05 else moon_d)
	for m in [wpatch_mat, mpatch_mat]:
		if m: m.set_shader_parameter("sun_dir", sun_d if sun_d.y > -.05 else moon_d)
	var sh := Color(.84, .925, 1.0).lerp(Color(.98, .7, .55), G.dusk * .7).lerp(Color(.06, .08, .15), G.night)
	var st := Color(.31, .62, .88).lerp(Color(.45, .45, .7), G.dusk * .5).lerp(Color(.015, .025, .06), G.night)
	for m in [water_mat, wpatch_mat, mpatch_mat]:
		if m:
			m.set_shader_parameter("sky_h", sh)
			m.set_shader_parameter("sky_t", st)
			m.set_shader_parameter("night", G.night)
	# the light: the sun by day, the moon by night (they swap while both are low and dim)
	var up := sun_d if sun_d.y > -.02 else moon_d
	# every frame (the sun moves a tiny bit each frame; at sunset even tiny steps make long shadows jump)
	sun.basis = Basis.looking_at(-up, Vector3.UP if absf(up.y) < .99 else Vector3.FORWARD)
	# long, low-sun shadows fade out near the horizon instead of stretching across the world
	sun.shadow_opacity = clampf(up.y * 5, 0, 1) * (.6 if sun_d.y <= -.02 else 1.0)
	# shooting stars, now and then at night
	if G.night > .6:
		next_shoot -= dt
		if next_shoot <= 0 and shoot_t < 0:
			next_shoot = 14 + randf() * 30
			var az := randf() * TAU
			shoot_a = Vector3(cos(az), .45 + randf() * .4, sin(az)).normalized()
			var dir := Vector3(-sin(az), -.35 - randf() * .3, cos(az)) * (1 if randf() < .5 else -1)
			shoot_b = (shoot_a + dir * (.35 + randf() * .25)).normalized()
			shoot_t = 0.0
			if G.events: G.events.on_shooting_star(shoot_a, shoot_b)
	if shoot_t >= 0:
		shoot_t += dt / 1.1
		if shoot_t > 1: shoot_t = -1.0
	sky_mat.set_shader_parameter("shoot_t", shoot_t)
	sky_mat.set_shader_parameter("shoot_a", shoot_a)
	sky_mat.set_shader_parameter("shoot_b", shoot_b)

func set_view(uw: bool, depth_below: float, cam_y: float) -> void:
	var nt := G.night
	var dk := G.dusk
	if uw:
		var c := UNDER.lerp(UNDER_DEEP, clampf(depth_below / 400, 0, 1)).lerp(UNDER_DEEP, nt * .75)
		# from the anglers' depths down (about 800 m and below) the blue goes: it's black down there
		var abyss := G.smooth((depth_below - 650.0) / 500.0)
		c = c.lerp(Color("010204"), abyss * .9)
		RenderingServer.global_shader_parameter_set("uw_dark", abyss)
		uw_dark = abyss
		# (Clean the Earth) filthy water is a murky olive-brown, and you can't see far through it
		if G.sick > 0: c = c.lerp(Color("3b4226").lerp(Color("0d1008"), clampf(depth_below / 400, 0, 1)), G.sick * .75)
		env.fog_light_color = c
		env.fog_sky_affect = 1.0 # (under water, the far distance is just more water, not the sky's horizon)
		sky_mat.set_shader_parameter("murk", G.sick * .85)
		# how far you can see under water: less the deeper you go, more with your headlamps on;
		# and never so little that you lose sight of the robot himself when you zoom out
		var see = lerpf(420, 220, clampf(depth_below / 800, 0, 1)) * (1 + .3 * G.S.get("lamp", 0)) + (50.0 if G.robot and G.robot.lamp_on else 0.0)
		see *= lerpf(1.0, .3, G.sick)
		var lc := c.srgb_to_linear()
		RenderingServer.global_shader_parameter_set("uw_fog", Vector3(lc.r, lc.g, lc.b))
		RenderingServer.global_shader_parameter_set("uw_see", float(see))
		var cd: float = G.main.dist if G.main else 10.0
		env.fog_depth_begin = maxf(6, cd * .6)
		env.fog_depth_end = maxf(see, cd * 1.5 + 40)
		sky_mat.set_shader_parameter("dark", .9)
	else:
		env.fog_sky_affect = 0.0
		RenderingServer.global_shader_parameter_set("uw_dark", 0.0)
		uw_dark = 0.0
		RenderingServer.global_shader_parameter_set("uw_see", 0.0)
		sky_mat.set_shader_parameter("murk", 0.0)
		var dd := clampf(-cam_y / 3000, 0, 1)
		env.fog_light_color = SKY_TOP_DAY.lerp(Color("f2b48e"), dk * .45).lerp(Color("141b33"), nt).lerp(DEEP_AIR, dd)
		env.fog_depth_begin = lerpf(300, 150, dd)
		env.fog_depth_end = lerpf(lerpf(lerpf(6000, 3200, nt), 2200, dd), 380, G.mist)
		env.fog_depth_begin = lerpf(env.fog_depth_begin, 15, G.mist)
		env.fog_light_color = env.fog_light_color.lerp(Color(.93, .9, .94), G.mist * .8)
		sky_mat.set_shader_parameter("dark", dd * .55)
	# rainstorms darken the day; lightning flashes it
	var storm: float = G.events.storm if G.events else 0.0
	var flash: float = G.events.flash if G.events else 0.0
	if storm > 0 and not uw:
		env.fog_light_color = env.fog_light_color.lerp(Color("5f6b76"), storm * .85)
		env.fog_depth_end = lerpf(env.fog_depth_end, 900, storm)
		env.fog_depth_begin = lerpf(env.fog_depth_begin, 40, storm)
		sky_mat.set_shader_parameter("dark", maxf(clampf(-cam_y / 3000, 0, 1) * .55, storm * .62))
	# day: warm sun; dusk: low golden light; night: a cool, dim moon
	var dayk := 1 - nt
	var lowsun := clampf(sun_d.y * 3, 0, 1)
	sun.light_color = Color("fff0d6").lerp(Color("ffb27a"), dk * .7).lerp(Color("9fb6ff"), nt)
	sun.light_energy = (SUN_E * lerpf(.35, 1, lowsun) * dayk + .16 * nt) * (.42 if uw else 1.0) * (1 - .75 * storm)
	env.ambient_light_color = Color("a9c0ff").lerp(Color("d8b8e0"), dk * .5).lerp(Color("4a5a8c"), nt) # (cool blue-violet shade, like Wind Waker)
	env.ambient_light_energy = AMB_E * lerpf(1, .42, nt) * (.72 if uw else 1.0) * (1 - .4 * storm) * lerpf(1.0, .4, uw_dark) + flash * 1.2
	fill.light_energy = 0.0 # (cel shading: one sun, one ambient; extra lights only add muddy in-between tones)
	bounce.light_energy = 0.0
