class_name Mermaid
## Mermaids (tools/blender/build_giants.py: three colourings). They swim prone, head first; a shader
## kicks the tail up and down like a dolphin's (the swim weight is in UV2.x). make() gives you one,
## ready to move about; swim() points her along her velocity, with a little roll into turns.

const SHADER := """shader_type spatial;
render_mode cull_disabled;
instance uniform float ph = 0.0;
instance uniform float kick = 1.0;
void vertex() {
	vec3 P0 = VERTEX;
	VERTEX.y += sin(TIME * 3.2 * kick + ph - P0.z * 2.4) * UV2.x * 0.22;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	RIM = 0.4;
	RIM_TINT = 0.6;
}
void light() {
	float lit = smoothstep(0.0, 0.08, dot(NORMAL, LIGHT)) * smoothstep(0.2, 0.75, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * (0.25 + 0.75 * lit) / PI;
}
"""
static var _mat: ShaderMaterial
static var _meshes := {}

static func make(variant: int) -> Node3D:
	if _mat == null:
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	var nm: String = "mermaid_" + "abc"[posmod(variant, 3)]
	if not _meshes.has(nm): _meshes[nm] = Life._fish_mesh(nm, true)
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[nm]
	mi.material_override = _mat
	mi.set_instance_shader_parameter("ph", randf() * TAU)
	root.add_child(mi)
	root.set_meta("mesh", mi)
	return root

## face her along v (and kick harder the faster she goes)
static func swim(m: Node3D, v: Vector3, dt: float) -> void:
	var sp := v.length()
	if sp > .05:
		var yaw := atan2(v.x, v.z)
		var pitch := -asin(clampf(v.y / sp, -1, 1)) * .7
		var turn := wrapf(yaw - m.rotation.y, -PI, PI)
		m.rotation.y = G.ang_lerp(m.rotation.y, yaw, 1 - exp(-4 * dt))
		m.rotation.x = lerpf(m.rotation.x, pitch, 1 - exp(-3 * dt))
		m.rotation.z = lerpf(m.rotation.z, clampf(-turn * 1.2, -.6, .6), 1 - exp(-3 * dt))
	var mi: MeshInstance3D = m.get_meta("mesh")
	mi.set_instance_shader_parameter("kick", clampf(.6 + sp * .2, .6, 2.2))
