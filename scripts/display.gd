class_name Display
## Screen settings (Settings → Display): windowed or fullscreen, the window's size, the 3D render
## resolution (upscaled with FSR on Forward+, so lower is faster), the UI's scale, and VSync. They
## belong to this computer, not to a save, so they live in user://display.cfg and apply at startup.

const CFG := "user://display.cfg"
const MODES := [["windowed", "Windowed"], ["borderless", "Fullscreen (borderless)"], ["exclusive", "Fullscreen (exclusive)"]]
const SIZES := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160)]
const SCALES_3D := [.5, .67, .75, .85, 1.0]
const UI_SCALES := [0.0, .75, 1.0, 1.25, 1.5, 1.75, 2.0] # (0 = automatic: the UI was laid out for 1600 × 900)

static var s := {"mode": "windowed", "size": Vector2i(1600, 900), "scale3d": 1.0, "ui": 0.0, "vsync": true}

static func load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(CFG) != OK: return
	for k in s: s[k] = cf.get_value("display", k, s[k])

static func save_cfg() -> void:
	var cf := ConfigFile.new()
	for k in s: cf.set_value("display", k, s[k])
	cf.save(CFG)

## the window sizes that fit on this screen (and the screen's own size)
static func sizes() -> Array:
	var scr := DisplayServer.screen_get_size()
	var out: Array = []
	for z in SIZES:
		if z.x <= scr.x and z.y <= scr.y: out.append(z)
	if not out.has(scr): out.append(scr)
	return out

static func apply(tree: SceneTree) -> void:
	if DisplayServer.get_name() == "headless": return
	var win := tree.root
	match String(s.mode):
		"borderless": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"exclusive": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var scr := DisplayServer.screen_get_size()
			var z: Vector2i = s.size
			z = Vector2i(mini(z.x, scr.x), mini(z.y, scr.y))
			DisplayServer.window_set_size(z)
			DisplayServer.window_set_position(DisplayServer.screen_get_position() + (scr - z) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if s.vsync else DisplayServer.VSYNC_DISABLED)
	var vp := win.get_viewport()
	vp.scaling_3d_scale = clampf(float(s.scale3d), .5, 1.0)
	var fsr := RenderingServer.get_current_rendering_method() == "forward_plus"
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if fsr and float(s.scale3d) < .99 else Viewport.SCALING_3D_MODE_BILINEAR
	apply_ui(tree)

## the UI's scale: automatic grows it with the window (it was laid out for 1600 × 900). It never
## grows past what leaves the UI 1600 × 900 of room (the HUD and menus would overlap), so a big
## setting only takes full effect on a big window
static func apply_ui(tree: SceneTree) -> void:
	var win := tree.root
	var ws: Vector2i = win.size if DisplayServer.get_name() != "headless" else Vector2i(1600, 900) # (the window as it really is)
	var fit := clampf(minf(ws.x / 1600.0, ws.y / 900.0), 1.0, 2.0)
	var f := float(s.ui)
	f = fit if f <= 0.0 else minf(f, fit)
	win.content_scale_factor = f
static func ui_now(tree: SceneTree) -> float: return tree.root.content_scale_factor

static func size_text(z: Vector2i) -> String: return "%d × %d" % [z.x, z.y]
