class_name Highlight
## A glowing gold outline round things you can pick up or open (chests, relics, secrets, trinkets…),
## so they read as interactable at a glance. It's an overlay pass on every mesh under the node
## (shaders/highlight.gdshader); remove() takes it off again, e.g. once a chest is open.

static var mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/highlight.gdshader")
	return mat

static func add(n: Node) -> void:
	if n == null: return
	if n is GeometryInstance3D: (n as GeometryInstance3D).material_overlay = material()
	for c in n.get_children(): add(c)

static func remove(n: Node) -> void:
	if n == null: return
	if n is GeometryInstance3D and (n as GeometryInstance3D).material_overlay == mat: (n as GeometryInstance3D).material_overlay = null
	for c in n.get_children(): remove(c)
