extends SceneTree
func _initialize() -> void:
	var g = root.get_node_or_null("G")
	print("G autoload: ", g)
	quit()
