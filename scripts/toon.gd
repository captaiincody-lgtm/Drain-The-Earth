class_name Toon
## The soft toon look: every lit StandardMaterial3D gets toon diffuse and specular (soft, because the
## materials are rough), plus a gentle rim of light; new meshes are picked up as they're added.
## Opaque toon materials also get a soft outline as a second pass (shaders/outline.gdshader).

static var done := {}
static var line: ShaderMaterial
static var line_thick: ShaderMaterial

static func material(m: Material) -> void:
	if m == null or done.has(m.get_instance_id()): return
	done[m.get_instance_id()] = true
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: return
		if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and s.blend_mode == BaseMaterial3D.BLEND_MODE_ADD: return
		s.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		s.specular_mode = BaseMaterial3D.SPECULAR_TOON
		s.roughness = maxf(s.roughness, .55) # rough = soft band edge
		s.rim_enabled = true
		s.rim = .35
		s.rim_tint = .5
		if s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and s.next_pass == null:
			s.next_pass = outline_mat(false)
	if m.next_pass: material(m.next_pass)

static func node(n: Node) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		material(g.material_override)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			for i in mi.get_surface_override_material_count(): material(mi.get_surface_override_material(i))
			if mi.mesh:
				for i in mi.mesh.get_surface_count(): material(mi.mesh.surface_get_material(i))
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh and (n as MultiMeshInstance3D).multimesh.mesh:
			var mm: Mesh = (n as MultiMeshInstance3D).multimesh.mesh
			for i in mm.get_surface_count(): material(mm.surface_get_material(i))

static func tree(root: Node) -> void:
	node(root)
	for c in root.get_children(): tree(c)

## the shared outline materials (the robot gets a slightly thicker line, so he stands out)
static func outline_mat(thick: bool) -> ShaderMaterial:
	if line == null:
		line = ShaderMaterial.new()
		line.shader = preload("res://shaders/outline.gdshader")
		line_thick = line.duplicate()
		line_thick.set_shader_parameter("px", 1.7)
		line_thick.set_shader_parameter("line_col", Color(.12, .08, .14))
	return line_thick if thick else line
