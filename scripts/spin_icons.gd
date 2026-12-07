class_name SpinIcons
extends Node
## The coin and the gem spin in place, wherever the game prints them. They're glyphs in a colour font
## (fonts/icons.ttf), so each frame this narrows and widens their drawn quads in the font's cache (a coin
## turning edge-on and back; the pixels are untouched) and redraws the labels and buttons showing them,
## which it finds twice a second. Label3D text (the pop-ups over the depot) keeps still.

const ICON_FONT := preload("res://fonts/icons.ttf")
const TURN := 2.6 # seconds a full turn
var root: Node
var orig := {}
var shown: Array = []
var find_t := 0.0
var t := 0.0

func _init(ui_root: Node) -> void:
	root = ui_root

func _process(dt: float) -> void:
	t += dt
	find_t -= dt
	if find_t <= 0:
		find_t = .5
		shown.clear()
		_find(root)
	if shown.is_empty(): return
	var f: FontFile = ICON_FONT
	for sz in f.get_size_cache_list(0):
		for gi in f.get_glyph_list(0, sz):
			var key := Vector3i(sz.x, sz.y, gi)
			if not orig.has(key): orig[key] = [f.get_glyph_size(0, sz, gi), f.get_glyph_offset(0, sz, gi)]
			var s0: Vector2 = orig[key][0]
			var o0: Vector2 = orig[key][1]
			var c := absf(cos(t * PI / TURN * 2.0 + gi * 1.1)) # (the gem a little out of step with the coin)
			c = .12 + .88 * c # (never quite vanishing edge-on)
			f.set_glyph_size(0, sz, gi, Vector2(s0.x * c, s0.y))
			f.set_glyph_offset(0, sz, gi, Vector2(o0.x + s0.x * (1.0 - c) * .5, o0.y))
	for n in shown:
		if is_instance_valid(n): n.queue_redraw()

func _find(n: Node) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible: return
	if n is Label or n is Button or n is RichTextLabel:
		var tx: String = n.text
		if tx.contains(G.RD) or tx.contains(G.GM): shown.append(n)
	for c in n.get_children(): _find(c)
