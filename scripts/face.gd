class_name Face
extends Control
## The robot's face is a little screen: expressions are drawn here (256×148), as in the web version.

var expr := "idle"
var blink := false
var look := 0.0
var preset := "classic"
var ec := Color("8ffbff")
const BG := Color("0d1218")

func setup(e: String, b: bool, l: float, p: String, c: Color) -> void:
	if e == expr and b == blink and l == look and p == preset and c == ec: return
	expr = e; blink = b; look = l; preset = p; ec = c
	queue_redraw()

func _rr(x: float, y: float, w: float, h: float, r: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(r))
	sb.anti_aliasing = true
	draw_style_box(sb, Rect2(x, y, w, h))

## the glow (canvas shadowBlur) is drawn as wider, faint copies underneath
func _glow_line(pts: PackedVector2Array, w: float, closed := false) -> void:
	for g in [[w + 14, .10], [w + 7, .18], [w, 1.0]]:
		var c := Color(ec.r, ec.g, ec.b, g[1])
		var p := pts
		if closed: p = pts.duplicate(); p.append(pts[0])
		draw_polyline(p, c, g[0], true)
		draw_circle(p[0], g[0] / 2, c)
		draw_circle(p[p.size() - 1], g[0] / 2, c)

func _glow_fill(pts: PackedVector2Array) -> void:
	var c := pts.duplicate(); c.append(pts[0])
	draw_polyline(c, Color(ec.r, ec.g, ec.b, .12), 16, true)
	draw_polyline(c, Color(ec.r, ec.g, ec.b, .22), 8, true)
	draw_colored_polygon(pts, ec)

func _rect_pts(x: float, y: float, w: float, h: float, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	r = minf(r, minf(w, h) / 2)
	for c in [[x + w - r, y + r, -PI / 2], [x + w - r, y + h - r, 0.0], [x + r, y + h - r, PI / 2], [x + r, y + r, PI]]:
		for i in 7:
			var a: float = c[2] + i / 6.0 * PI / 2
			p.append(Vector2(c[0] + cos(a) * r, c[1] + sin(a) * r))
	return p

func _arc_pts(cx: float, cy: float, r: float, a0: float, a1: float, n := 18) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, i / float(n))
		p.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
	return p

func _ell_pts(cx: float, cy: float, rx: float, ry: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 32:
		var a := i / 32.0 * TAU
		p.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	return p

func _draw() -> void:
	_rr(0, 0, 256, 148, 30, BG)
	var lx := look * 10
	var L := Vector2(84 + lx, 62)
	var R := Vector2(172 + lx, 62)
	var eyes := func(w: float, h: float, dy := 0.0):
		for e in [L, R]: _glow_fill(_rect_pts(e.x - w / 2, e.y - h / 2 + dy, w, h, minf(w, h) / 2.3))
	var arcs := func():
		for e in [L, R]: _glow_line(_arc_pts(e.x, e.y + 14, 20, PI * 1.15, PI * 1.85), 11)
	var line := func(x0: float, y0: float, x1: float, y1: float, w: float):
		_glow_line(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y1)]), w)
	var mouth := func(m: String):
		match m:
			"smile": _glow_line(_arc_pts(128, 98, 18, PI * .15, PI * .85), 9)
			"frown": _glow_line(_arc_pts(128, 128, 16, PI * 1.2, PI * 1.8), 9)
			"flat": _glow_line(PackedVector2Array([Vector2(112, 114), Vector2(144, 114)]), 9)
			"o": _glow_line(_arc_pts(128, 112, 9, 0, TAU, 20), 8)
			"O": _glow_line(_ell_pts(128, 112, 13, 17), 9, true)
			"grin":
				var p := PackedVector2Array([Vector2(98, 100), Vector2(158, 100)])
				p.append_array(_arc_pts(128, 100, 30, 0, PI))
				_glow_fill(p)
			"wave":
				var p := PackedVector2Array()
				for i in 21:
					var t := i / 20.0
					p.append(Vector2(108 + t * 40, 112 - sin(t * TAU) * 7))
				_glow_line(p, 7)
			"cat":
				_glow_line(_arc_pts(118, 104, 10, 0, PI), 7)
				_glow_line(_arc_pts(138, 104, 10, 0, PI), 7)
			"smirk":
				var p := PackedVector2Array()
				for i in 13:
					var t := i / 12.0
					p.append(Vector2(110, 114).lerp(Vector2(134, 118), t).lerp(Vector2(134, 118).lerp(Vector2(148, 104), t), t))
				_glow_line(p, 8)
	var star := func(x: float, y: float, r: float):
		var p := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * PI / 5
			var r2 := r * .45 if i % 2 else r
			p.append(Vector2(x + cos(a) * r2, y + sin(a) * r2))
		_glow_fill(p)
	var heart := func(x: float, y: float, s: float):
		var p := PackedVector2Array()
		var bez := func(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
			var u := 1 - t
			return p0 * u * u * u + p1 * 3 * u * u * t + p2 * 3 * u * t * t + p3 * t * t * t
		for i in 13: p.append(bez.call(Vector2(x, y + s * .9), Vector2(x - s * 1.4, y - s * .1), Vector2(x - s * .7, y - s * 1.1), Vector2(x, y - s * .35), i / 12.0))
		for i in range(1, 13): p.append(bez.call(Vector2(x, y - s * .35), Vector2(x + s * .7, y - s * 1.1), Vector2(x + s * 1.4, y - s * .1), Vector2(x, y + s * .9), i / 12.0))
		_glow_fill(p)
	var idle_mouth = {"happy": "smile", "cat": "cat", "angry": "flat", "sad": "frown", "heart": "smile", "star": "O", "shades": "smirk", "sleepy": "o", "wink": "smile"}.get(preset, "")
	match expr:
		"idle":
			if blink and not preset in ["happy", "sleepy", "wink", "shades"]:
				for e in [L, R]: line.call(e.x - 16, e.y + 4, e.x + 16, e.y + 4, 11)
				if idle_mouth != "": mouth.call(idle_mouth)
			else:
				match preset:
					"happy": arcs.call(); mouth.call("smile")
					"cat": eyes.call(30, 42); mouth.call("cat")
					"angry":
						eyes.call(32, 36, 8)
						line.call(L.x - 22, L.y - 30, L.x + 18, L.y - 14, 10); line.call(R.x + 22, R.y - 30, R.x - 18, R.y - 14, 10)
						mouth.call("flat")
					"sad":
						eyes.call(28, 36, 8)
						line.call(L.x - 20, L.y - 16, L.x + 16, L.y - 30, 9); line.call(R.x + 20, R.y - 16, R.x - 16, R.y - 30, 9)
						mouth.call("frown")
					"sleepy":
						for e in [L, R]: _glow_line(_arc_pts(e.x, e.y - 4, 18, PI * .15, PI * .85), 10)
						mouth.call("o")
					"star": star.call(L.x, L.y, 27); star.call(R.x, R.y, 27); mouth.call("O")
					"heart": heart.call(L.x, L.y + 4, 24); heart.call(R.x, R.y + 4, 24); mouth.call("smile")
					"wink":
						_glow_fill(_rect_pts(L.x - 17, L.y - 25, 34, 50, 15))
						_glow_line(_arc_pts(R.x, R.y + 14, 20, PI * 1.15, PI * 1.85), 11)
						mouth.call("smile")
					"shades":
						_glow_fill(_rect_pts(50, 42, 74, 42, 14)); _glow_fill(_rect_pts(132, 42, 74, 42, 14))
						draw_rect(Rect2(118, 52, 22, 8), ec)
						_rr(60, 49, 34, 10, 5, Color(BG, .75)); _rr(142, 49, 34, 10, 5, Color(BG, .75))
						mouth.call("smirk")
					_: eyes.call(34, 50)
		"swim":
			if blink:
				for e in [L, R]: line.call(e.x - 16, e.y + 4, e.x + 16, e.y + 4, 11)
			else: eyes.call(30, 42)
			mouth.call("o")
		"happy", "pour": arcs.call(); mouth.call("smile")
		"slide": arcs.call(); mouth.call("grin")
		"scoop":
			for e in [L, R]: _glow_fill(_rect_pts(e.x - 18, e.y - 10, 36, 30, 12))
			draw_rect(Rect2(40, 40, 180, 14), BG)
			mouth.call("o")
		"jump":
			for e in [L, R]: _glow_fill(_ell_pts(e.x, e.y, 23, 23))
			mouth.call("O")
		"dive":
			_glow_line(PackedVector2Array([Vector2(L.x - 16, L.y - 18), Vector2(L.x + 14, L.y), Vector2(L.x - 16, L.y + 18)]), 12)
			_glow_line(PackedVector2Array([Vector2(R.x + 16, R.y - 18), Vector2(R.x - 14, R.y), Vector2(R.x + 16, R.y + 18)]), 12)
			mouth.call("grin")
		"fish": # <><  a little fish swims across his face
			var fx := 128.0 + look * 6
			_glow_line(PackedVector2Array([Vector2(fx - 62, 44), Vector2(fx - 30, 74), Vector2(fx - 62, 104)]), 11)
			_glow_line(_ell_pts(fx + 8, 74, 40, 25), 11, true)
			_glow_line(PackedVector2Array([Vector2(fx + 72, 44), Vector2(fx + 50, 74), Vector2(fx + 72, 104)]), 11)
			_glow_fill(_ell_pts(fx + 28, 68, 5, 5))
		"relax": # sunglasses-ish contented squint, sipping
			for e in [L, R]: _glow_line(_arc_pts(e.x, e.y - 4, 18, PI * .15, PI * .85), 10)
			mouth.call("o" if blink else "smile")
		"ouch":
			for e in [L, R]:
				line.call(e.x - 14, e.y - 14, e.x + 14, e.y + 14, 10); line.call(e.x + 14, e.y - 14, e.x - 14, e.y + 14, 10)
			mouth.call("wave")

## a face drawn into its own little viewport, for a 3D screen or a menu thumbnail
static func make_viewport(parent: Node) -> Array:
	var vp := SubViewport.new()
	vp.size = Vector2i(256, 148)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var f := Face.new()
	f.size = Vector2(256, 148)
	vp.add_child(f)
	parent.add_child(vp)
	return [vp, f]
