extends SceneTree
## Renders every particle shape in a row to /tmp/particle_preview.png:
## godot --path . -s res://tools/particle_preview.gd (needs a display, e.g. xvfb-run)
var frames := 0
func _initialize() -> void:
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(.45, .7, .9)
	root3.add_child(env)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 3.2)
	root3.add_child(cam)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	var cols := [Color(.6, .9, 1), Color(1, .85, .3), Color(.35, .35, .4), Color(.8, .95, 1), Color(1, .4, .4), Color(1, 1, 1), Color(.8, .72, .6), Color(.93, .84, .64)]
	var kinds := [0, 1, 2, 3, 4, 0, 2, 0]
	mm.instance_count = cols.size()
	for i in cols.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY * 1.1, Vector3(-4.4 + i * 1.25, 0, 0)))
		mm.set_instance_color(i, cols[i])
		mm.set_instance_custom_data(i, Color(kinds[i], i * .37, 1, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/particle.gdshader")
	mi.material_override = mat
	root3.add_child(mi)

func _process(_d: float) -> bool:
	frames += 1
	if frames == 6:
		get_root().get_texture().get_image().save_png("/tmp/particle_preview.png")
		return true
	return false
