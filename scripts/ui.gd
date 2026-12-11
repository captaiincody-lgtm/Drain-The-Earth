class_name UI
extends CanvasLayer
## Everything on screen that isn't the 3D world: the HUD, the Workshop, and the intro and ending screens.

const C_BG := Color("071726")
const C_INK := Color("eaf6ff")
const C_SEA := Color("2aa3e6")
const C_GOLD := Color("ffc93c")
const C_SAND := Color("e8c98d")
const C_MUT := Color("8fb2cc")
const C_LINE := Color(120 / 255.0, 200 / 255.0, 1, .18)
const C_PANEL := Color(8 / 255.0, 24 / 255.0, 40 / 255.0, .96)
const C_CARD := Color(4 / 255.0, 18 / 255.0, 32 / 255.0, .74)
const C_LBL := Color("8fd0f5")

var F := {}
var root: Control
var hud: Control
var rem: Label
var sub: Label
var pbar: ColorRect
var ptxt: Label
var coins: Label
var rate: Label
var cbar: ColorRect
var tank_shown := 0.0
var tank_flow := 0.0
var ctext: Label
var jrow: Control
var fbar: ColorRect
var ftext: Label
var ltext: Label
var dtext: Label
var ptext: Label
var prompt: Label
var prompt_card: PanelContainer
var toast: PanelContainer
var toast_l: Label
var toast_t := 0.0
var pops: VBoxContainer
var depmark: Control
var depdist: Label
var cratemarks: Array = []
var cratedists: Array = []
var extmark: Control
var extdist: Label
var alt_bot: Label
var alt_sea: Label
var b_music: Button
var b_sfx: Button
var shop_btn: Button
var uw: ColorRect
var menu: Control
var win: PanelContainer
var tabs_box: HBoxContainer
var m_title: Label
var m_home: Button
var m_close: Button
var m_tabs_wrap: Control
var paused := false # the menu window is showing the pause menu instead of the Workshop
var wbody: ScrollContainer
var m_coins: Label
var m_inc: Label
var menu_sig := ""
var buy_buttons: Array = []
var side_buttons: Array = []
var ov: Control
var reset_arm := 0.0

const TABS := [["tools", "Pumps & Tanks"], ["upgrades", "Upgrades"], ["robot", "Robot"], ["machines", "Machines"], ["depot", "Depot"], ["explore", "Explorer"], ["records", "Records"], ["map", "Map"], ["look", "Customize"]]
## old tab names (saves, other code) and where they live now
const TAB_MOVED := {"fun": "robot", "secrets": "records"}
const ROBOT_CATS := [["move", "Movement", ["servo", "spring", "dbl", "turbo"]], ["tricks", "Tricks", ["jets", "slick", "skim", "cannon"]], ["water", "Swimming", ["prop", "ballast", "floaty"]], ["climb", "Climbing", ["claws", "wallrun"]], ["pump", "Pumping", ["gulp"]], ["heli", "Heli-brella", []], ["luck", "Lucky Bubbles", []], ["duck", "Pets", []]]

## tab icons: tiny white line drawings (SVG), made into textures once
const TAB_SVG := {
	"tools": "<path d='M12 3 C12 3 5 11 5 15 a7 7 0 0 0 14 0 C19 11 12 3 12 3 Z'/><path d='M9 15 a3 3 0 0 0 3 3'/>",
	"upgrades": "<circle cx='12' cy='12' r='9'/><path d='M12 17 V7 M7.5 11.5 L12 7 L16.5 11.5'/>",
	"robot": "<rect x='5' y='8' width='14' height='11' rx='2'/><path d='M12 8 V4'/><circle cx='12' cy='3.5' r='1.2'/><circle cx='9' cy='13' r='1.3'/><circle cx='15' cy='13' r='1.3'/><path d='M9.5 16.5 H14.5'/>",
	"crew": "<rect x='4' y='10' width='16' height='8' rx='2'/><path d='M8 10 V7 H16 V10'/><circle cx='8' cy='19' r='1.6'/><circle cx='16' cy='19' r='1.6'/><path d='M12 7 V4'/>",
	"machines": "<circle cx='12' cy='12' r='3.2'/><path d='M12 2.5 V5.5 M12 18.5 V21.5 M2.5 12 H5.5 M18.5 12 H21.5 M5.3 5.3 L7.4 7.4 M16.6 16.6 L18.7 18.7 M5.3 18.7 L7.4 16.6 M16.6 7.4 L18.7 5.3'/><circle cx='12' cy='12' r='6.5'/>",
	"depot": "<ellipse cx='12' cy='6' rx='7' ry='2.5'/><path d='M5 6 V18 a7 2.5 0 0 0 14 0 V6'/><path d='M5 12 a7 2.5 0 0 0 14 0'/>",
	"explore": "<circle cx='12' cy='12' r='9'/><path d='M15.5 8.5 L13.4 13.4 L8.5 15.5 L10.6 10.6 Z'/>",
	"records": "<path d='M7 4 H17 V9 a5 5 0 0 1 -10 0 Z'/><path d='M7 6 H4 a3 3 0 0 0 3 5 M17 6 H20 a3 3 0 0 1 -3 5'/><path d='M12 14 V18 M8 20.5 H16 M9.5 18 H14.5'/>",
	"map": "<path d='M3 6 L9 4 L15 6 L21 4 V18 L15 20 L9 18 L3 20 Z'/><path d='M9 4 V18 M15 6 V20'/>",
	"look": "<path d='M12 3 a9 9 0 1 0 0 18 c1.5 0 2 -1 2 -2 c0 -1.5 -1.5 -2 -1 -3.2 c.5 -1 2 -.8 3.5 -.8 a4.5 4.5 0 0 0 4.5 -4.5 C21 6 17 3 12 3 Z'/><circle cx='7.5' cy='11' r='1.2'/><circle cx='10' cy='7' r='1.2'/><circle cx='15' cy='7.3' r='1.2'/>",
}
var _tab_icons := {}
func tab_icon(k: String, col := Color.WHITE) -> Texture2D:
	var key := k + col.to_html()
	if _tab_icons.has(key): return _tab_icons[key]
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='#%s' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'>%s</svg>" % [col.to_html(false), TAB_SVG.get(k, "")]
	var img := Image.new()
	img.load_svg_from_string(svg, 1.0)
	var t := ImageTexture.create_from_image(img)
	_tab_icons[key] = t
	return t

func _ready() -> void:
	_fonts()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(SpinIcons.new(root)) # the coin and gem icons spin in place (spin_icons.gd)
	var th := Theme.new()
	th.default_font = F.inter400
	th.default_font_size = 16
	th.set_color("font_color", "Label", C_INK)
	_button_theme(th)
	root.theme = th
	add_child(root)
	G.toast.connect(say)
	G.pop.connect(pop)
	_build_hud()
	_build_menu()
	ov = Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.visible = false
	root.add_child(ov)

# ---------------------------------------------------------------- styling helpers
func _font(path: String, ext := "") -> FontFile:
	var f: FontFile = load(path)
	# the coin and gem icons first (a colour font: tools/make_icons.py), then the extended Latin
	f.fallbacks = [preload("res://fonts/icons.ttf")] + ([load(ext)] if ext != "" else [])
	return f

func _fonts() -> void:
	var ext7 := "res://fonts/inter-latin-ext-700-normal.woff2"
	var ext6 := "res://fonts/inter-latin-ext-600-normal.woff2"
	F.inter400 = _font("res://fonts/inter-latin-400-normal.woff2", ext6)
	F.inter600 = _font("res://fonts/inter-latin-600-normal.woff2", ext6)
	F.inter700 = _font("res://fonts/inter-latin-700-normal.woff2", ext7)
	F.baloo800 = _font("res://fonts/baloo2-800.woff2", ext7)
	F.baloo700 = _font("res://fonts/baloo2-700.woff2", ext7)
	G.ui_fonts = F

static func sbox(bg: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0, pad := Vector4(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	s.content_margin_left = pad.x; s.content_margin_top = pad.y; s.content_margin_right = pad.z; s.content_margin_bottom = pad.w
	s.anti_aliasing = true
	return s

## a chunky cartoon button face: a darker lip underneath that the button sinks into when pressed
static func lip(bg: Color, pressed := false, r := 12) -> StyleBoxFlat:
	var s := sbox(bg, r, bg.darkened(.38), 0, Vector4(14, 9 + (3 if pressed else 0), 14, 8))
	s.border_width_bottom = 1 if pressed else 4
	s.border_color = bg.darkened(.38)
	s.border_blend = false
	return s

func _button_theme(th: Theme) -> void:
	th.set_font("font", "Button", F.inter700)
	th.set_font_size("font_size", "Button", 15)
	th.set_stylebox("normal", "Button", lip(C_GOLD))
	th.set_stylebox("hover", "Button", lip(C_GOLD.lightened(.1)))
	th.set_stylebox("pressed", "Button", lip(C_GOLD.darkened(.05), true))
	th.set_stylebox("disabled", "Button", lip(Color("22384b")))
	th.set_stylebox("focus", "Button", sbox(Color(0, 0, 0, 0), 10, Color.WHITE, 2))
	th.set_color("font_color", "Button", Color("2a1a00"))
	th.set_color("font_hover_color", "Button", Color("2a1a00"))
	th.set_color("font_pressed_color", "Button", Color("2a1a00"))
	th.set_color("font_focus_color", "Button", Color("2a1a00"))
	th.set_color("font_disabled_color", "Button", Color("6f8a9e"))

func lbl(text: String, size := 16, color := C_INK, font: Font = null, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font: l.add_theme_font_override("font", font)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func btn(text: String, kind := "gold", cb: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	b.focus_mode = Control.FOCUS_NONE
	match kind:
		"ghost":
			for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sbox(Color(1, 1, 1, .06 if st == "hover" else 0.0), 10, Color(1, 1, 1, .2), 1, Vector4(13, 9, 13, 9)))
			b.add_theme_stylebox_override("disabled", sbox(Color(0, 0, 0, 0), 10, Color(1, 1, 1, .1), 1, Vector4(13, 9, 13, 9)))
			for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, C_MUT)
			b.add_theme_font_override("font", F.inter600)
		"sea", "go":
			for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, lip(C_SEA.lightened(.1 if st == "hover" else 0.0), st == "pressed"))
			for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, Color.WHITE)
			if kind == "go": b.add_theme_font_size_override("font_size", 18)
	if cb.is_valid(): b.pressed.connect(func(): G.sfx.play("click"); cb.call())
	return b

func card_panel(bg := C_CARD, r := 14, pad := Vector4(14, 10, 14, 10)) -> PanelContainer:
	var p := PanelContainer.new()
	var st := sbox(bg, r + 2, Color(1, 1, 1, .13), 2, pad)
	st.shadow_color = Color(0, .03, .08, .3)
	st.shadow_size = 6
	st.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", st)
	p.draw.connect(func(): # four little brass rivets, and a teal glint along the top
		var s := p.size
		for q in [Vector2(8, 8), Vector2(s.x - 8, 8), Vector2(8, s.y - 8), Vector2(s.x - 8, s.y - 8)]: Deco.rivet(p, q, .75)
		p.draw_line(Vector2(18, 1.5), Vector2(minf(s.x - 18, 18 + s.x * .35), 1.5), Color(.5, .95, 1, .22), 1.5))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func bar(h: float, col_a: Color, col_b: Color) -> Array:
	var back := Panel.new()
	back.custom_minimum_size = Vector2(0, h)
	back.add_theme_stylebox_override("panel", sbox(Color("21435f"), int(h / 2)))
	back.clip_contents = true
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/ui_grad.gdshader")
	gm.set_shader_parameter("a", col_a)
	gm.set_shader_parameter("b", col_b)
	fill.material = gm
	fill.size = Vector2(0, h)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	return [back, fill]

static func set_bar(fill: ColorRect, f: float) -> void:
	var back: Control = fill.get_parent()
	fill.size = Vector2(back.size.x * clampf(f, 0, 1), back.size.y)

# ---------------------------------------------------------------- HUD
func _build_hud() -> void:
	uw = ColorRect.new()
	uw.set_anchors_preset(Control.PRESET_FULL_RECT)
	var um := ShaderMaterial.new()
	um.shader = preload("res://shaders/ui_underwater.gdshader")
	uw.material = um
	uw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	uw.modulate.a = 0
	root.add_child(uw)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	# audio toggles
	var ab := HBoxContainer.new()
	ab.position = Vector2(10, 10)
	ab.add_theme_constant_override("separation", 6)
	hud.add_child(ab)
	# the counter
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 10)
	var counter := card_panel()
	cc.add_child(counter)
	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 1)
	counter.add_child(cv)
	var t1 := lbl("Ocean left on Earth (cubic meters)", 12, C_LBL, F.inter600)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(t1)
	rem_head = t1
	rem = lbl("", 30, Color.WHITE, F.baloo800)
	rem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(rem)
	sub = lbl("", 12, C_LBL, F.inter600)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(sub)
	var pb := bar(6, Color("ffd23c"), Color("fff1a8"))
	pb[0].custom_minimum_size = Vector2(300, 6)
	cv.add_child(pb[0])
	pbar = pb[1]
	ptxt = lbl("", 12, C_LBL, F.inter600)
	ptxt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(ptxt)
	# toast
	var tc := CenterContainer.new()
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(tc)
	tc.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 0)
	tc.offset_top = 150
	toast = card_panel(Color("fdf6e3"), 10, Vector4(18, 9, 18, 9))
	toast_l = lbl("", 16, Color("1b1b1b"), F.inter700)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_child(toast_l)
	toast.modulate.a = 0
	tc.add_child(toast)
	# stats card
	var stats := card_panel()
	stats.custom_minimum_size = Vector2(290, 0)
	stats.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hud.add_child(stats)
	stats.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stats.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 10)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 2)
	stats.add_child(sv)
	coins = lbl("", 24, C_GOLD, F.baloo800)
	sv.add_child(coins)
	rate = lbl("", 12, C_LBL, F.inter600, true)
	rate.custom_minimum_size.x = 262
	sv.add_child(rate)
	# the tank: a bar of liquid that fills smoothly, sloshing as the water comes in
	var cb := bar(12, Color("5fd4ff"), Color("9ff0ff"))
	sv.add_child(cb[0])
	cbar = cb[1]
	var lm := ShaderMaterial.new()
	lm.shader = preload("res://shaders/ui_liquid.gdshader")
	lm.set_shader_parameter("a", Color("2b86d6"))
	lm.set_shader_parameter("b", Color("6fe0ff"))
	cbar.material = lm
	ctext = lbl("", 13, Color("dff3ff"), F.inter600, true)
	sv.add_child(ctext)
	jrow = VBoxContainer.new()
	var fb := bar(5, Color("ff9a3c"), Color("ffe08a"))
	jrow.add_child(fb[0])
	fbar = fb[1]
	ftext = lbl("", 12, C_LBL, F.inter600)
	jrow.add_child(ftext)
	sv.add_child(jrow)
	ltext = lbl("", 12, C_LBL, F.inter600)
	dtext = lbl("", 12, C_LBL, F.inter600)
	ptext = lbl("", 12, C_LBL, F.inter600)
	sv.add_child(ptext) # (the lakes, secrets and depot lines live in the Workshop now)
	# depot marker
	depmark = VBoxContainer.new()
	depmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(depmark as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	var ico := DepotIcon.new()
	ico.custom_minimum_size = Vector2(34, 34)
	ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	depmark.add_child(ico)
	var dp := card_panel(C_CARD, 8, Vector4(7, 1, 7, 1))
	dp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	depdist = lbl("Depot", 12, Color.WHITE, F.inter700)
	dp.add_child(depdist)
	depmark.add_child(dp)
	depmark.visible = false
	hud.add_child(depmark)
	for q in Drops.MAX_CRATES: # one marker for every crate waiting
		var cm := VBoxContainer.new()
		cm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cm.alignment = BoxContainer.ALIGNMENT_CENTER
		var cico := CrateIcon.new()
		cico.custom_minimum_size = Vector2(34, 40)
		cico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cm.add_child(cico)
		var cp := card_panel(C_CARD, 8, Vector4(7, 1, 7, 1))
		cp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var cl := lbl("Supply drop", 12, Color.WHITE, F.inter700)
		cp.add_child(cl)
		cm.add_child(cp)
		cm.visible = false
		hud.add_child(cm)
		cratemarks.append(cm)
		cratedists.append(cl)
	# a second marker: events you can walk to (a rich uncle, a fallen star), or what the sonar pings
	extmark = PanelContainer.new()
	extmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	extmark.add_theme_stylebox_override("panel", sbox(Color(.05, .1, .16, .8), 10, Color("ffd36a"), 2, Vector4(8, 2, 8, 2)))
	extdist = lbl("", 12, Color("ffe9a8"), F.inter700)
	extmark.add_child(extdist)
	extmark.visible = false
	hud.add_child(extmark)
	# altitude meter
	var alt := AltMeter.new()
	alt.ui = self
	hud.add_child(alt)
	alt.anchor_left = 1; alt.anchor_right = 1
	alt.offset_left = -164; alt.offset_right = -14; alt.offset_top = 70; alt.offset_bottom = 330
	alt_bot = alt.bot
	alt_sea = alt.sea
	# prompt
	var pc := CenterContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(pc)
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 16)
	prompt_card = card_panel()
	prompt = lbl("", 14, Color("dff3ff"), F.inter600)
	prompt_card.add_child(prompt)
	pc.add_child(prompt_card)
	# pops
	pops = VBoxContainer.new()
	pops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pops.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(pops)
	pops.anchor_top = 1; pops.anchor_bottom = 1
	pops.offset_left = 14; pops.offset_right = 400; pops.offset_top = -420; pops.offset_bottom = -200
	# workshop button
	shop_btn = btn("Workshop (Tab)", "sea", func(): if G.state == "play": toggle_menu())
	shop_btn.add_theme_font_size_override("font_size", 16)
	shop_btn.visible = false # (Tab opens the Workshop; Esc pauses)
	shop_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	shop_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	shop_btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)

func _toggle_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 36
	b.add_theme_font_size_override("font_size", 13)
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sbox(C_CARD, 10, Color(1, 1, 1, .15), 1, Vector4(11, 6, 11, 6)))
	b.pressed.connect(cb)
	return b

func _style_toggle(b: Button, on: bool) -> void:
	for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, Color("dff3ff") if on else Color("6f8a9e"))

## the banner at the top: messages queue instead of trampling each other. A message stays up at
## least 3 s (6 s for the important ones: chapters, tasks, regions, relics) before the next replaces it
var toast_q: Array = []
var toast_age := 0.0
var toast_min := 3.0
const IMPORTANT := ["Chapter", "Task done", "Region cleared", "Relic found", "Work order", "The shack is running", "The Earth is dry"]
func say(t: String, secs := 6.0) -> void:
	if toast_t > 0 and toast_l.text == t:
		toast_t = maxf(toast_t, secs)
		return
	for q in toast_q:
		if q[0] == t: return
	if toast_t > 0 and toast_age < toast_min:
		toast_q.append([t, secs])
		if toast_q.size() > 4: toast_q.pop_front()
		return
	_show_toast(t, secs)

func _show_toast(t: String, secs: float) -> void:
	toast_l.text = t
	toast_t = secs
	toast_age = 0.0
	toast_min = 3.0
	for k in IMPORTANT:
		if t.begins_with(k): toast_min = 6.0
	var tw := create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, .35)

## the reward hierarchy: how a payoff is presented depends on what it was
##   1 small (a pour, a bubble, a chest): a compact popup
##   2 meaningful (a purchase, a work order, a big chest): popup, a chime, a happy robot, sparkle
##   3 project (a task, a cleared region): the banner with the reward and what's next, a fanfare,
##     and a quiet spell so nothing else talks over it
##   4 major (a chapter): the title card (chapters.gd), the big fanfare and a longer quiet spell
func reward(tier: int, text: String, sub := "") -> void:
	match tier:
		1: pop(text)
		2:
			pop(text)
			G.sfx.play("buy")
			G.robot.AN.happy = 1.5
			for q in 16: G.fx.emit(G.robot.global_position + Vector3(0, 1.8, 0), Vector3((randf() - .5) * 3, 2 + randf() * 2, (randf() - .5) * 3), .7, .14, Fx.GOLD, -6, 1)
		3:
			say(text + ("\n" + sub if sub != "" else ""), 7)
			G.sfx.fanfare(false)
			G.robot.AN.happy = 2.5
			Director.quiet(20)
		_:
			say(text + ("\n" + sub if sub != "" else ""), 10)
			G.sfx.fanfare(true)
			Director.quiet(40)

var _last_pop := ""
var _last_pop_t := -9.0
func pop(t: String) -> void:
	if t == _last_pop and G.time - _last_pop_t < .8: return
	_last_pop = t
	_last_pop_t = G.time
	while pops.get_child_count() >= 5: # never a wall of popups: the oldest goes
		var old := pops.get_child(0)
		pops.remove_child(old)
		old.queue_free()
	var l := lbl(t, 14, Color("9fe0ff"), F.inter700)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	l.add_theme_constant_override("shadow_offset_y", 1)
	pops.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "modulate:a", 0.0, 1.6)
	tw.tween_property(l, "position:y", l.position.y - 40, 1.6)
	tw.chain().tween_callback(l.queue_free)

const BIG := 1.0
var rem_head: Label
func hud_update(P: Player, cam: Camera3D) -> void:
	var rh := "Clean the Earth" if G.clean else "Ocean left on Earth (cubic meters)"
	if rem_head and rem_head.text != rh: rem_head.text = rh
	if G.clean:
		_hud_clean(P, cam)
		return
	var S: Dictionary = G.S
	var drained: float = minf(G.TOTAL, S.D + S.carry)
	var left := maxf(0, G.TOTAL - drained)
	rem.text = G.big_words(left / 1000) + " m³"
	var si := G.STAGES.size() - 1
	for i in G.STAGES.size():
		if drained < G.STAGES[i][0]:
			si = i
			break
	var tgt: float = G.STAGES[si][0]
	var f := clampf(drained / tgt, 0, 1)
	set_bar(pbar, f)
	ptxt.text = "Drained %s · %d%% of a %s (%s)" % [G.vol(drained), floori(f * 100), G.STAGES[si][1], G.vol(tgt)]
	var pct := drained / G.TOTAL * 100
	var seaM = -G.sea.L if G.sea else null
	sub.text = (G.sig4(pct) + "% drained · " if pct >= .01 else "") + ("the sea is gone" if seaM == null else ("sea level 0 m" if seaM < .5 else "sea level −" + G.fmt_int(seaM) + " m"))
	coins.text = G.RD + G.money(S.coins) + ("    %s%d" % [G.GM, S.gems] if S.gems > 0 else "")
	rate.text = "+" + G.RD + G.money(G.auto_rate() * G.machine_mult()) + "/s from machines" + _boost_text()
	Orders.update()
	Achievements.update()
	_update_project()
	_update_boost_list()
	ctext.text = "%s: %s / %s L\n%s: %s" % [G.TANKS[S.tank].n, G.big(S.carry), G.big(G.cap()), G.ARMS[S.arm].n, (G.big(G.fill_rate() * 1.2) + " L a dunk") if S.arm == 0 else (G.big(G.fill_rate()) + " L/s")]
	if int(S.get("boatTank", 0)) > 0: ctext.text += "\nBoat tanks: %s / %s L%s" % [G.big(S.boatWater), G.big(G.boat_cap()), " · intake on" if S.get("boatIntake", false) else ""]
	jrow.visible = S.jet > 0
	if S.jet:
		set_bar(fbar, P.fuel / G.j_fuel_max())
		ftext.text = "Heli-brella ready · jump, then press and hold Space" if P.fuel >= G.j_fuel_max() - .01 else ("Heli-brella %.1f s" % P.fuel if P.jetting else "Heli-brella recharging")
	var si2 := G.stage_idx()
	dtext.text = "Depot: %s · %d%% full" % [G.STAGES[si2][1], floori(clampf(S.D / G.STAGES[si2][0], 0, 1) * 100)]
	ptext.text = "Field pumps placed: %d / %d" % [S.pumps.size(), S.fp] if S.fp else ""
	ptext.visible = S.fp > 0
	var tcn := G.trapped_count()
	var rc := Regions.counts()
	ltext.text = ("Cleanup: %d region%s to clear%s" % [rc.open, "" if rc.open == 1 else "s", " (%d unsurveyed)" % rc.unsurveyed if rc.unsurveyed else ""] if rc.open else ("Cleanup: all %d regions clear" % rc.done if rc.done else "No trapped lakes yet")) + " · %d/%d secrets" % [S.found.size(), G.depot.secrets.size()]
	# altitude meter
	var myM := -P.y
	alt_bot.text = ("+" + G.fmt_int(-myM) if myM <= 0 else "−" + G.fmt_int(myM)) + " m  you"
	alt_bot.position.y = AltMeter.alt_px(myM) - 9
	alt_sea.visible = seaM != null
	if seaM != null:
		alt_sea.text = "sea " + ("0" if seaM < .5 else "−" + G.fmt_int(seaM)) + " m"
		alt_sea.position.y = AltMeter.alt_px(seaM) - 8
	# prompt
	var lk = P.reach_lake()
	var full: bool = S.carry >= G.cap() - 1e-9
	var np := P.near_pump()
	var near := P.at_depot()
	var msg := ""
	var sea_hint: String = G.sea_extras.hint(P) if G.sea_extras else ""
	var ride_hint: String = G.rides.hint(P) if G.rides else ""
	var boat_hint: String = G.boat.hint(P) if G.boat else ""
	if P.ride is Boat: msg = "W/S throttle · A/D steer · Shift full throttle · E leave the wheel · Space jump off" + (" · F intake " + ("off" if G.S.get("boatIntake", false) else "on") if int(G.S.get("boatTank", 0)) > 0 else "")
	elif P.ride != null or ride_hint != "": msg = ride_hint
	elif boat_hint != "": msg = boat_hint
	elif P.relax != null: msg = "Relaxing… E or move to get up"
	elif G.finale.hint(P) != "": msg = G.finale.hint(P)
	elif G.events.uncle_near(P): msg = "E: talk to " + G.events.visitor_name()
	elif G.events.squad_near(P): msg = "E: join the Robot Squad"
	elif P.onG and G.beach.near_chair(P) != null: msg = "E: kick back in the beach chair"
	elif G.depot.near_radio(P): msg = "E: change the radio station · now: " + String(G.sfx.SONGS[S.song].n)
	elif P.dump > 0: msg = "Pouring…"
	elif P.slide: msg = ("Skimming!" if P.skim else "Wheee!") + " Space to hop up · E or C to stand · pull back to brake"
	elif P.climb: msg = ("Wall running!" if P.wall_run else "Climbing · push into the wall to go up · Space to wall-jump · pull away to let go" + (" · hold Shift to wall-run" if S.get("wallrun", 0) else ""))
	elif G.relay and G.relay.held: msg = "Dragging the Drain Cart · let go of E to set it down (%d / %d m of hose)" % [int(G.relay.hose_dist(G.relay.pos())), int(G.relay.max_len())]
	elif G.relay and G.relay.owned() and S.carry <= 0 and Vector2(P.x - G.relay.handle().x, P.z - G.relay.handle().y).length() < 1.8: msg = "Hold E at the handle and walk to drag the Drain Cart"
	elif G.robot.AN.steepT > 0: msg = "Too steep to stand on! Push into the slope to climb it" + (", or fly up with the Heli-brella" if S.jet else "")
	elif P.draining: msg = "Draining down the hose: %s left · a full tank takes %s s (Hose Pump %d/%d in the Workshop's Depot tab)" % [G.vol(S.carry), G._secs(G.relay.tank_secs()), int(S.get("relayPump", 0)), G.relay.FLOW.size() - 1]
	elif near and S.carry > 0: msg = "Press E to pour it into the " + String(G.STAGES[si2][1]).to_lower()
	elif G.relay and G.relay.owned() and S.carry > 0 and Vector2(P.x - G.relay.cart.position.x, P.z - G.relay.cart.position.z).length() < 4.0: msg = "Step onto the Drain Cart's grate to send your tank home down the hose"
	elif np >= 0: msg = "F: pick up this field pump"
	elif full: msg = "Full: press Q to send it home" if S.portal else "Full! Carry it back to the depot"
	elif lk != null and lk != G.sea: msg = "Trapped lake: hold E to scoop" + (" · F to place a field pump" if S.pumps.size() < S.fp else "")
	elif lk != null and S.arm == 0: msg = "Splash!" if P.dunk > 0 else "E: dunk your hand in for a handful (hold it to keep scooping)"
	elif lk != null: msg = "Pumping…" if P.scoop else "Hold E to pump"
	elif sea_hint != "": msg = sea_hint
	else:
		var ns = null
		var nd := 625.0
		for s in G.depot.secrets:
			if s.found: continue
			var d: float = pow(s.x - P.x, 2) + pow(s.z - P.z, 2)
			if d < nd:
				nd = d
				ns = s
		if ns: msg = ("Something glints under the water: " + String(ns.name)) if G.is_wet(int(ns.k)) else String(ns.name) + " is right here. Walk over it."
		else: msg = "Head back to the depot, or find more water" if S.carry > 0 else "Walk to the water · Shift to sprint · walk into a cliff to climb it"
	prompt.text = msg
	_dep_mark(P, cam)

## the HUD in Clean the Earth: ocean health instead of liters drained, kilograms in the tank
func _hud_clean(P: Player, cam: Camera3D) -> void:
	var S: Dictionary = G.S
	var C: Clean = G.clean
	var oh := C.overall()
	rem.text = "Ocean Health %d%%" % floori(oh * 100)
	set_bar(pbar, oh)
	var zi := C.zone_at(P.x, P.z)
	if zi >= 0:
		ptxt.text = "Here: %s · %d%% clean · %s pieces left" % [String(Clean.ZONES[zi].n).capitalize(), floori(C.health(zi) * 100), G.fmt_int(C.left_n(zi))]
	else: ptxt.text = "Recycled so far: %s · %s pieces" % [Clean.kg_txt(float(S.get("cleanKg", 0.0))), G.fmt_int(int(S.get("cleanPcs", 0)))]
	sub.text = "Recycled %s · %s pieces picked up" % [Clean.kg_txt(float(S.get("cleanKg", 0.0))), G.fmt_int(int(S.get("cleanPcs", 0)))]
	coins.text = G.RD + G.money(S.coins) + ("    %s%d" % [G.GM, S.gems] if S.gems > 0 else "")
	var cw: CleanWorld = C.world
	rate.text = (("+" + G.RD + G.money(cw.crew_pay_min) + "/min from your crew") if cw and cw.crew_pay_min > 0 else "") + _boost_text()
	Achievements.update()
	_update_project()
	_update_boost_list()
	ctext.text = "%s: %s / %s of trash" % [G.TANKS[S.tank].n, Clean.kg_txt(S.carry), Clean.kg_txt(G.cap())]
	jrow.visible = S.jet > 0
	if S.jet:
		set_bar(fbar, P.fuel / G.j_fuel_max())
		ftext.text = "Heli-brella ready · jump, then press and hold Space" if P.fuel >= G.j_fuel_max() - .01 else ("Heli-brella %.1f s" % P.fuel if P.jetting else "Heli-brella recharging")
	dtext.text = "Depot: recycling · %s so far" % Clean.kg_txt(float(S.get("cleanKg", 0.0)))
	ptext.visible = false
	var rz := 0
	for i in Clean.ZONES.size(): if C.restored(i): rz += 1
	ltext.text = "Zones restored: %d / %d" % [rz, Clean.ZONES.size()]
	var myM := -P.y
	alt_bot.text = ("+" + G.fmt_int(-myM) if myM <= 0 else "−" + G.fmt_int(myM)) + " m  you"
	alt_bot.position.y = AltMeter.alt_px(myM) - 9
	alt_sea.visible = true
	alt_sea.text = "sea 0 m"
	alt_sea.position.y = AltMeter.alt_px(0) - 8
	var near := P.at_depot()
	var full: bool = S.carry >= G.cap() * .98
	var msg := ""
	var sea_hint: String = G.sea_extras.hint(P) if G.sea_extras else ""
	var ride_hint: String = G.rides.hint(P) if G.rides else ""
	var boat_hint: String = G.boat.hint(P) if G.boat else ""
	if P.ride is Boat: msg = "W/S throttle · A/D steer · Shift full throttle · E leave the wheel · Space jump off"
	elif P.ride != null or ride_hint != "": msg = ride_hint
	elif boat_hint != "": msg = boat_hint
	elif P.relax != null: msg = "Relaxing… E or move to get up"
	elif G.events.uncle_near(P): msg = "E: talk to " + G.events.visitor_name()
	elif P.onG and G.beach.near_chair(P) != null: msg = "E: kick back in the beach chair"
	elif G.depot.near_radio(P): msg = "E: change the radio station · now: " + String(G.sfx.SONGS[S.song].n)
	elif cw and cw.rescue_hint(P) != "": msg = cw.rescue_hint(P)
	elif cw and cw.wreck_hint(P) != "": msg = cw.wreck_hint(P)
	elif P.dump > 0: msg = "Recycling…"
	elif P.slide: msg = "Wheee! Space to hop up · E or C to stand · pull back to brake"
	elif P.climb: msg = "Climbing · push into the wall to go up · Space to wall-jump · pull away to let go"
	elif G.robot.AN.steepT > 0: msg = "Too steep to stand on! Push into the slope to climb it"
	elif P.draining: msg = "Draining down the hose: a full load takes %s s (Hose Pump %d/%d)" % [G._secs(G.relay.tank_secs()), int(S.get("relayPump", 0)), G.relay.FLOW.size() - 1]
	elif near and S.carry > 0: msg = "Press E to tip it into the recycling"
	elif full: msg = "Full! Carry it back to the depot to recycle it"
	elif sea_hint != "": msg = sea_hint
	else: msg = "Walk or swim over trash to pick it up" + (" · then take it back to the depot" if S.carry > 0 else " · it all goes back to the depot for recycling")
	prompt.text = msg
	_dep_mark(P, cam)

## a real fact, as its own card on the right: the fact, and where it comes from
var fact_panel: PanelContainer
var fact_t := 0.0
var fact_tw: Tween
func show_fact(text: String, src: String) -> void:
	if fact_tw: fact_tw.kill()
	if is_instance_valid(fact_panel): fact_panel.queue_free()
	fact_panel = PanelContainer.new()
	fact_panel.add_theme_stylebox_override("panel", sbox(Color(.03, .13, .12, .92), 14, Color("6ee7b7"), 2, Vector4(16, 12, 16, 12)))
	fact_panel.custom_minimum_size.x = 360
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	fact_panel.add_child(v)
	v.add_child(lbl("REAL FACT", 12, Color("6ee7b7"), F.inter700))
	var t := lbl(text, 14, Color("e8f4ff"), F.inter600, true)
	t.custom_minimum_size.x = 328
	v.add_child(t)
	var sl := lbl("Source: " + src, 11, Color("8fb3a8"), F.inter400, true)
	sl.custom_minimum_size.x = 328
	v.add_child(sl)
	hud.add_child(fact_panel)
	var vp := root.get_viewport_rect().size
	fact_panel.position = Vector2(vp.x - 360 - 18, vp.y * .34)
	fact_panel.modulate.a = 0.0
	var tw := create_tween()
	fact_tw = tw
	tw.tween_property(fact_panel, "modulate:a", 1.0, .5)
	tw.tween_interval(16.0)
	tw.tween_property(fact_panel, "modulate:a", 0.0, 1.2)
	tw.tween_callback(fact_panel.queue_free)
	G.sfx.play("blip")

## the Workshop's tabs (Clean the Earth has no machines draining anything)
func tabs_list() -> Array:
	if not G.clean: return TABS
	return TABS.map(func(t): return ["crew", "Cleanup Crew"] if t[0] == "machines" else t)

func _boost_text() -> String:
	var ev: String = G.events.active_text() if G.events else ""
	if ev != "": ev = "\n" + ev
	return ev

## the project card: the current work order, or what's worth buying next
var proj_panel: PanelContainer
var proj_lbls: Array = []
var _proj_t := 0.0
var proj_head: Label
var proj_rows: VBoxContainer
var proj_up: Label
var proj_foot: Label
var _proj_sig := ""
var _proj_row_refs: Array = []
var _proj_sig_sized := ""
func _update_project() -> void:
	if proj_panel == null:
		proj_panel = PanelContainer.new()
		proj_panel.mouse_filter = Control.MOUSE_FILTER_PASS
		proj_panel.add_theme_stylebox_override("panel", sbox(Color(.04, .1, .17, .84), 12, Color("ffd23c"), 2, Vector4(12, 9, 12, 9)))
		proj_panel.position = Vector2(14, 196)
		proj_panel.custom_minimum_size.x = 330
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 5)
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		proj_panel.add_child(v)
		proj_head = lbl("", 12, Color("ffd23c"), F.inter700, true)
		proj_head.custom_minimum_size.x = 306
		v.add_child(proj_head)
		proj_rows = VBoxContainer.new()
		proj_rows.add_theme_constant_override("separation", 4)
		proj_rows.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(proj_rows)
		proj_up = lbl("", 12, Color("7fd8ff"), F.inter600, true)
		proj_up.custom_minimum_size.x = 306
		v.add_child(proj_up)
		proj_foot = lbl("☆ marks where to go · click a star or press N", 10, Color("6f8aa3"), F.inter600, true)
		v.add_child(proj_foot)
		hud.add_child(proj_panel)
	_proj_t -= get_process_delta_time()
	if _proj_t > 0: return
	_proj_t = .5
	var on: bool = G.S.get("showProject", true) and G.state == "play"
	proj_panel.visible = on
	if not on: return
	var c := Notebook.card(G.player)
	var es: Array = c.entries
	proj_head.text = String(c.head).to_upper()
	# rebuild the rows only when the list itself changes; distances and counts just update the text
	var sig := str(c.pin) + "|" + str(es.map(func(e): return [e.key, e.done, e.t, String(e.sub) != ""]))
	if sig != _proj_sig:
		_proj_sig = sig
		_proj_row_refs.clear()
		for ch in proj_rows.get_children():
			proj_rows.remove_child(ch) # (right away, so the card shrinks back to fit)
			ch.queue_free()
		var lead_head := false
		for e in es:
			if not e.check and not lead_head:
				lead_head = true
				proj_rows.add_child(lbl("NEARBY", 10, Color("6f8aa3"), F.inter700))
			proj_rows.add_child(_task_row(e, String(e.key) == String(c.pin)))
	else:
		for q in mini(es.size(), _proj_row_refs.size()):
			var r: Dictionary = _proj_row_refs[q]
			if r.sub and r.sub.text != String(es[q].sub): r.sub.text = String(es[q].sub)
			if r.bar and es[q].has("bar"): r.bar.value = float(es[q].bar) * 100
	proj_up.text = String(c.up)
	proj_up.visible = c.up != ""
	# (every tick: wrapped labels only know their real height a frame after they're laid out)
	proj_panel.size = Vector2.ZERO
	proj_panel.reset_size()

## one line of the checklist: a checkbox (or a dot for a lead), the task, its progress, and a star
func _task_row(e: Dictionary, pinned: bool) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := TaskMark.new()
	box.kind = ("done" if e.done else "open") if e.check else "lead"
	box.custom_minimum_size = Vector2(16, 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Color("6f8aa3") if e.done or e.get("dim", false) else (Color("ffd23c") if pinned else Color("e8f4ff"))
	var t := lbl(String(e.t), 13, col, F.inter700 if pinned else F.inter600, true)
	t.custom_minimum_size.x = 250
	v.add_child(t)
	var ref := {"sub": null, "bar": null}
	_proj_row_refs.append(ref)
	if String(e.sub) != "":
		ref.sub = lbl(String(e.sub), 11, C_LBL, F.inter600, true)
		v.add_child(ref.sub)
	if e.has("bar"):
		var bb := ProgressBar.new()
		ref.bar = bb
		bb.show_percentage = false
		bb.custom_minimum_size = Vector2(240, 5)
		bb.value = float(e.bar) * 100
		bb.add_theme_stylebox_override("background", sbox(Color(1, 1, 1, .08), 3))
		bb.add_theme_stylebox_override("fill", sbox(C_SEA, 3))
		v.add_child(bb)
	h.add_child(v)
	if not e.done and e.kind != "wait":
		var st := StarBtn.new()
		st.on = pinned
		st.custom_minimum_size = Vector2(20, 20)
		st.tooltip_text = "Show the way to this"
		var k: String = e.key
		st.clicked.connect(func():
			G.S.pin = "none" if pinned else k
			_proj_t = 0
			_proj_sig = ""
			G.sfx.play("click"))
		h.add_child(st)
	return h

func cycle_pin() -> void:
	var es: Array = Notebook.entries(G.player).filter(func(e): return not e.done and e.kind != "wait")
	if es.is_empty(): return
	var cur := Notebook.pin_key(G.player)
	var i := -1
	for q in es.size():
		if es[q].key == cur: i = q
	i += 1
	G.S.pin = "none" if i >= es.size() else String(es[i].key)
	_proj_t = 0
	_proj_sig = ""
	G.sfx.play("click")
	G.popup("Marker: " + ("off" if i >= es.size() else String(es[i].t)))

## a big title card when a chapter opens
var _ch_card: Control
func chapter_card(num: int, title: String, blurb: String) -> void:
	if _ch_card and is_instance_valid(_ch_card): _ch_card.queue_free()
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.position = Vector2(root.get_viewport_rect().size.x / 2 - 360, 150)
	box.custom_minimum_size = Vector2(720, 0)
	var k := lbl("CHAPTER %d" % num, 16, Color("9fc0d8"), F.inter700)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var t := lbl(title, 46, C_SAND, F.baloo800)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, .55))
	var b := lbl(blurb, 16, Color("e8f4ff"), F.inter600, true)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, .55))
	for n in [k, t, b]: box.add_child(n)
	hud.add_child(box)
	_ch_card = box
	box.modulate.a = 0
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, .6)
	tw.tween_interval(4.5)
	tw.tween_property(box, "modulate:a", 0.0, 1.2)
	tw.tween_callback(box.queue_free)

## the active boosts, listed down the left side: name, what it does, and how long it has left
var boost_box: VBoxContainer
var boost_rows := {}
func _update_boost_list() -> void:
	if boost_box == null:
		boost_box = VBoxContainer.new()
		boost_box.add_theme_constant_override("separation", 8)
		boost_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boost_box.position = Vector2(14, 150)
		hud.add_child(boost_box)
	boost_box.position.y = 196 + (proj_panel.size.y + 10 if proj_panel and proj_panel.visible else 0)
	for k in boost_rows.keys():
		if not G.boosts.has(k):
			boost_rows[k].panel.queue_free()
			boost_rows.erase(k)
	for b in G.BOOSTS:
		var k: String = b[0]
		if not G.boosts.has(k): continue
		if not boost_rows.has(k):
			var p := PanelContainer.new()
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var col: Color = b[2]
			p.add_theme_stylebox_override("panel", sbox(Color(.04, .1, .17, .82), 12, col, 2, Vector4(12, 8, 12, 8)))
			p.custom_minimum_size.x = 230
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 3)
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			p.add_child(v)
			var top := HBoxContainer.new()
			v.add_child(top)
			var nm := lbl("", 15, col.lightened(.35), F.baloo800)
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(nm)
			var secs := lbl("", 14, Color("dff3ff"), F.inter700)
			top.add_child(secs)
			v.add_child(lbl(String(G.BOOST_DESC.get(k, "")), 11, C_LBL, F.inter600, true))
			var tb := bar(5, col, col.lightened(.4))
			v.add_child(tb[0])
			boost_box.add_child(p)
			boost_rows[k] = {"panel": p, "name": nm, "secs": secs, "bar": tb[1], "max": G.boosts[k]}
		var r: Dictionary = boost_rows[k]
		var left: float = G.boosts[k]
		r.max = maxf(r.max, left)
		var x: float = G.bx(k)
		r.name.text = String(b[1]) + (" ×%d" % int(x) if k in ["cash", "pump", "tank"] and x > 2 else "")
		r.secs.text = "%d s" % ceili(left)
		set_bar(r.bar, left / r.max)
		r.panel.modulate.a = .55 + .45 * absf(sin(G.time * 6)) if left < 5 else 1.0

func _dep_mark(P: Player, cam: Camera3D) -> void:
	var dp: Vector2 = G.depot.dump_point()
	var dy: float = G.depot.depot_y
	var d := Vector3(G.wrap_d(P.x - dp.x), (P.y - dy) * .5, G.wrap_d(P.z - dp.y)).length()
	_place_mark(depmark, depdist, Vector3(dp.x, dy + 4, dp.y), d, "Depot", d >= 60)
	var cl: Array = G.drops.crates.filter(func(c): return c.landed) if G.drops else []
	for q in cratemarks.size():
		if q >= cl.size():
			cratemarks[q].visible = false
			continue
		var c: Dictionary = cl[q]
		var dc := Vector3(G.wrap_d(P.x - c.x), (P.y - c.y) * .5, G.wrap_d(P.z - c.z)).length()
		var left: float = maxf(0, Drops.LIFE - float(c.age))
		_place_mark(cratemarks[q], cratedists[q], Vector3(c.x, c.y + 2.5, c.z), dc, "Supply drop (%d:%02d)" % [int(left / 60), int(left) % 60], dc >= 6)
	var em = G.finale.marker(P) if G.finale else null
	if em == null and G.events: em = G.events.marker(P)
	if em == null: em = Notebook.pinned_target(P)
	if em == null and G.clean: em = G.clean.near_marker(P) # (Clean the Earth: the nearest piece you can carry)
	if em == null and G.sea_extras:
		var s = G.sea_extras.sonar_target(P)
		if s != null: em = [Vector3(s.x, s.y + 1.5, s.z), "Sonar: " + ("relic" if s.kind == "relic" else "treasure")]
	if em == null: extmark.visible = false
	else:
		var de := Vector3(G.wrap_d(P.x - em[0].x), (P.y - em[0].y) * .5, G.wrap_d(P.z - em[0].z)).length()
		_place_mark(extmark, extdist, em[0], de, em[1], de >= 5)

func _place_mark(mark: Control, lab: Label, wp: Vector3, d: float, what: String, show: bool) -> void:
	if not show or G.state != "play" or G.menu_open:
		mark.visible = false
		return
	var cam: Camera3D = G.main.cam
	# (the world loops: point at whichever copy of the place is nearest)
	var pp: Vector3 = cam.global_position
	wp.x = pp.x + G.wrap_d(wp.x - pp.x)
	wp.z = pp.z + G.wrap_d(wp.z - pp.z)
	var vp := root.get_viewport_rect().size
	var behind := cam.is_position_behind(wp)
	var sp := cam.unproject_position(wp)
	var x := sp.x / vp.x * 2 - 1
	var y := 1 - sp.y / vp.y * 2
	if behind:
		x = -x; y = -y
	var xm := .9
	var yLo := -.42
	var yHi := .6
	if behind or absf(x) > xm or y < yLo or y > yHi:
		var k := minf(minf(xm / maxf(absf(x), 1e-6), -yLo / maxf(-y, 1e-6) if y < 0 else yHi / maxf(y, 1e-6)), 1)
		x *= k; y *= k
		if behind: y = maxf(y, yLo * .5)
	x = clampf(x, -xm, xm)
	y = clampf(y, yLo, yHi)
	mark.visible = true
	lab.text = what + " · " + (str(roundi(d)) + " m" if d < 1000 else "%.1f km" % (d / 1000))
	mark.reset_size()
	mark.position = Vector2((x + 1) / 2 * vp.x, (1 - y) / 2 * vp.y) - mark.size / 2

## the tank bar, every frame: the shown level follows the real one closely (just enough easing to
## smooth out the per-frame steps). It used to update ten times a second with a one-frame time step,
## so it lagged about two seconds behind a full tank.
func _tank_bar(dt: float) -> void:
	if cbar == null or G.S.is_empty(): return
	var target := clampf(G.S.carry / G.cap(), 0, 1)
	var prev := tank_shown
	tank_shown = target if absf(target - tank_shown) > .5 else G.damp(tank_shown, target, 18, dt)
	if absf(tank_shown - target) < .002: tank_shown = target
	tank_flow = G.damp(tank_flow, clampf(absf(tank_shown - prev) / maxf(dt, 1e-4) * 3, 0, 1), 4, dt)
	var back: Control = cbar.get_parent()
	cbar.size = back.size
	cbar.material.set_shader_parameter("level", tank_shown)
	cbar.material.set_shader_parameter("flow", tank_flow)
	cbar.material.set_shader_parameter("aspect", back.size.x / maxf(back.size.y, 1))

func tick(dt: float, uw_on: bool, depth_below: float) -> void:
	_tank_bar(dt)
	toast_age += dt
	if not toast_q.is_empty() and (toast_t <= 0 or toast_age >= toast_min):
		var q: Array = toast_q.pop_front()
		_show_toast(q[0], q[1])
	if toast_t > 0:
		toast_t -= dt
		if toast_t <= 0:
			var tw := create_tween()
			tw.tween_property(toast, "modulate:a", 0.0, .35)
	uw.modulate.a = G.damp(uw.modulate.a, clampf(.55 + depth_below / 300, 0, 1) if uw_on else 0.0, 8, dt)
	hud.visible = G.state == "play"

# ---------------------------------------------------------------- the workshop
func _build_menu() -> void:
	menu = ColorRect.new()
	(menu as ColorRect).color = Color(2 / 255.0, 10 / 255.0, 20 / 255.0, .45)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.visible = false
	menu.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: toggle_menu(false))
	root.add_child(menu)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(cc)
	win = PanelContainer.new()
	var wst := sbox(Color(C_PANEL, 1.0), 22, Color("b8893a"), 3, Vector4(3, 3, 3, 3))
	wst.shadow_color = Color(0, .02, .06, .5)
	wst.shadow_size = 22
	wst.shadow_offset = Vector2(0, 8)
	win.add_theme_stylebox_override("panel", wst)
	win.custom_minimum_size = Vector2(980, 680)
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	cc.add_child(win)
	# the window's soul: deep water behind everything (shaders/ui_panel.gdshader), a brass nameplate under
	# the title, and rivets and corner brackets over the rim (Deco)
	var bg := ColorRect.new()
	var bgm := ShaderMaterial.new()
	bgm.shader = preload("res://shaders/ui_panel.gdshader")
	bg.material = bgm
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.resized.connect(func(): bgm.set_shader_parameter("size", bg.size))
	win.add_child(bg)
	var plate := Deco.new()
	plate.under = true
	win.add_child(plate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	win.add_child(v)
	var head := MarginContainer.new()
	for m in [["margin_left", 20], ["margin_right", 20], ["margin_top", 16], ["margin_bottom", 10]]: head.add_theme_constant_override(m[0], m[1])
	v.add_child(head)
	var hh := HBoxContainer.new()
	head.add_child(hh)
	var hl := VBoxContainer.new()
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_title = lbl("Workshop", 26, C_SAND, F.baloo800)
	m_title.add_theme_color_override("font_shadow_color", Color(0, .05, .1, .6))
	m_title.add_theme_constant_override("shadow_offset_y", 2)
	hl.add_child(m_title)
	plate.title = hl
	hl.resized.connect(plate.queue_redraw)
	m_inc = lbl("", 13, C_MUT)
	hl.add_child(m_inc)
	hh.add_child(hl)
	m_coins = lbl("", 26, C_GOLD, F.baloo800)
	m_coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(m_coins)
	var sp := Control.new()
	sp.custom_minimum_size.x = 14
	hh.add_child(sp)
	var home := btn("Back to the shack", "ghost", func(): toggle_menu(false); G.main.teleport_home())
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(home)
	m_home = home
	var sp2 := Control.new()
	sp2.custom_minimum_size.x = 8
	hh.add_child(sp2)
	var cl := btn("Close (Tab)", "ghost", func(): toggle_menu(false))
	m_close = cl
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(cl)
	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 16)
	tm.add_theme_constant_override("margin_right", 16)
	v.add_child(tm)
	tabs_box = HBoxContainer.new()
	m_tabs_wrap = tm
	tabs_box.add_theme_constant_override("separation", 4)
	tm.add_child(tabs_box)
	var line := WaveRule.new()
	v.add_child(line)
	wbody = ScrollContainer.new()
	wbody.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wbody.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(wbody)
	var deco := Deco.new()
	win.add_child(deco)

## Esc: the pause menu (settings, save, quit). Esc again (or Resume) goes back to the game.
func toggle_pause() -> void:
	if G.menu_open and not paused:
		toggle_menu(false) # Esc closes the Workshop first
		return
	paused = not paused
	G.menu_open = paused
	menu.visible = paused
	if paused:
		var vp := root.get_viewport_rect().size
		win.custom_minimum_size = Vector2(minf(980, vp.x - 32), minf(680, vp.y - 32))
		render_menu()

func toggle_menu(v = null) -> void:
	if paused:
		paused = false
		G.menu_open = false
		menu.visible = false
		if v == false: return
	G.menu_open = (not G.menu_open) if v == null else bool(v)
	menu.visible = G.menu_open
	if G.menu_open:
		var vp := root.get_viewport_rect().size
		win.custom_minimum_size = Vector2(minf(980, vp.x - 32), minf(680, vp.y - 32))
		var ok := false
		for t in tabs_list():
			if t[0] == G.S.tab: ok = true
		if not ok: G.S.tab = TAB_MOVED.get(G.S.tab, "tools")
		render_menu()

func _vis_auto() -> int:
	var hi := -1
	for k in G.S.own.size():
		if G.S.own[k] > 0: hi = k
	return mini(G.AUTO.size(), hi + 2) # what you own, plus the next one (shown locked until it's commissioned)

func auto_cost(k: int) -> float: return G.auto_cost(k)

func _sig() -> String:
	var S: Dictionary = G.S
	var parts := [S.tab, S.subTab, S.toolCat, S.robCat, S.arm, S.armMax, S.tank, S.tankMax, S.jet, JSON.stringify(S.armUp), JSON.stringify(S.tankUp), S.own, S.fp, S.found.size(), _vis_auto(), S.autoCam, S.shadows, S.song, S.tapes.size(), S.look.face, S.look.body, S.look.accent, S.look.eye, S.look.ant, S.music, S.sfx]
	for u in G.JET_UP + G.RANGE_UP + G.ROBOT_UP + G.DEPOT_UP + G.FUN_UP + G.BOAT_UP: parts.append(S[u.k])
	parts.append_array([JSON.stringify(S.mUp), S.get("machCat", 0), S.get("recCat", ""), G.has_trapped_lake(), Chapters.sea_depth() >= 500])
	parts.append_array([JSON.stringify(S.get("wear", {})), S.get("knits", []).size(), S.gems, S.fins, S.aqjet, S.lamp, S.sonar, S.relics.size(), S.chests.size(), S.funCat if S.has("funCat") else "", S.pet, S.hat, S.trail, S.hats.size(), S.trails.size()])
	var n := 0
	for i in G.sfx.SONGS.size():
		if G.sfx.song_unlocked(i): n += 1
	parts.append(n)
	return str(parts)

func _pips(n: int, mx: int) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	if mx <= 1: return h
	for i in mx:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(12, 6)
		p.add_theme_stylebox_override("panel", sbox(C_SEA if i < n else Color("22384b"), 3))
		h.add_child(p)
	return h

func buy_btn(cost: float, cb: Callable) -> Button:
	var b := btn(G.RD + G.money(cost), "gold", cb)
	b.set_meta("cost", cost)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	buy_buttons.append(b)
	return b

func tag(text: String) -> Label: return lbl(text, 12, Color("7fd8ff"), F.inter600, true)

## one upgrade card: title, level pips, description, effect, and a button (or a status)
func card(title: String, desc: String, opts := {}) -> PanelContainer:
	var cls: String = opts.get("cls", "")
	var bg := Color(1, 1, 1, .04)
	var border := C_LINE
	if cls == "hi":
		bg = Color(1, 201 / 255.0, 60 / 255.0, .06)
		border = Color(1, 201 / 255.0, 60 / 255.0, .5)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(bg, 14, border, 1, Vector4(14, 12, 14, 12)))
	p.custom_minimum_size = Vector2(230, 0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if cls == "done": p.modulate.a = .7
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	v.add_child(lbl(title, 15, Color("6f8a9e") if cls == "locked" else C_INK, F.inter700, true))
	if opts.get("max", 0) > 1: v.add_child(_pips(opts.get("lv", 0), opts.max))
	var d := lbl(desc, 13, Color("9fc0d8"), F.inter400, true)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	if opts.get("eff", "") != "": v.add_child(tag(opts.eff))
	var b = opts.get("btn")
	if b is Control: v.add_child(b)
	elif b is String and b != "": v.add_child(tag(b))
	return p

func grid(cards: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 3 if not opts_narrow else 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	for c in cards: g.add_child(c)
	return g
var opts_narrow := false

func h3(t: String) -> Label:
	var l := lbl(t, 18, C_SAND, F.baloo800)
	return l
func intro_p(t: String) -> Label: return lbl(t, 14, Color("9fc0d8"), F.inter400, true)

func upg_cards(list: Array) -> Array:
	var out: Array = []
	for u in list:
		var n: int = G.S[u.k]
		var done: bool = n >= u.max
		var eff := ""
		if u.has("eff"): eff = u.eff.call(n) if done else "%s » %s" % [u.eff.call(n), u.eff.call(n + 1)]
		var k: String = u.k
		var cost: float = u.cost.call(n)
		var why: String = u.lock.call() if u.has("lock") and not done else ""
		if why != "":
			out.append(card(u.n, u.d, {"lv": n, "max": u.max, "eff": eff, "btn": "Locked · " + why, "cls": "locked"}))
			continue
		out.append(card(u.n, u.d, {"lv": n, "max": u.max, "eff": eff, "btn": "Maxed" if done else buy_btn(cost, func(): _buy_up(k, cost)), "cls": "done" if done else ""}))
	return out

func min_cost(list: Array) -> float:
	var m := INF
	for u in list:
		if G.S[u.k] < u.max and not (u.has("lock") and u.lock.call() != ""): m = minf(m, u.cost.call(G.S[u.k]))
	return m

func part_min(line: String, i: int) -> float:
	var p := G.parts_of(line, i)
	var m := INF
	for d in (G.ARM_PARTS if line == "arm" else G.TANK_PARTS):
		if p[d[0]] < d[3]: m = minf(m, G.part_cost(line, i, d[0], p[d[0]]))
	return m

static func lps(r: float) -> String: return G.big(r) + " L/s"

func part_eff(line: String, i: int, k: String, n: int) -> String:
	var p := G.parts_of(line, i)
	if line == "arm":
		match k:
			"imp": return lps(G.ARMS[i].r * pow(G.imp_step(i), n))
			"wide": return "+%d%% tank size" % (12 * n)
			"filt": return "+%d%% Robo-Dollars" % (10 * n)
	if k == "valve": return "%.2f s to empty" % (.6 * (1 - .3 * n))
	return G.vol(G.TANKS[i].cap * pow(G.tank_step(i), (n if k == "liner" else p.liner) + (n if k == "comp" else p.comp)))

func line_cards(list: Array, cur: int, mx: int, line: String, desc: Callable, eff: Callable) -> Array:
	var out: Array = []
	for i in list.size():
		var c: Dictionary = list[i]
		var owned := i <= mx
		var eq := i == cur
		var nxt := i == mx + 1
		var b = ""
		var ii := i
		if eq: b = "Equipped"
		elif owned:
			b = btn("Equip", "ghost", func(): _equip(line, ii))
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		elif nxt:
			var cost: float = c.c
			b = buy_btn(cost, func(): _buy_line(line, ii, cost))
		out.append(card(c.n if owned or nxt else "???", ("%s %s" % [c.d, desc.call(c)]) if owned or nxt else "Buy the one before it to see this.", {"eff": eff.call(i) if owned else "", "btn": b, "cls": "hi" if eq else ("" if owned or nxt else "locked")}))
	return out

## Shred a Billion-style layout: categories down the left, that category's upgrades in the middle
func side_layout(cats: Array, cur: String, on_pick: Callable, body: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 210
	side.add_theme_constant_override("separation", 4)
	h.add_child(side)
	for c in cats:
		if c.has("head"):
			var hl := lbl(String(c.head).to_upper(), 11, C_SAND, F.inter700)
			side.add_child(hl)
			continue
		var b := SideButton.new()
		b.setup(self, c.label, c.get("sub", ""), c.k == cur, float(c.get("min", INF)))
		var k: String = c.k
		b.pressed.connect(func(): G.sfx.play("click"); on_pick.call(k))
		side.add_child(b)
		side_buttons.append(b)
	var sep := ColorRect.new()
	sep.color = C_LINE
	sep.custom_minimum_size.x = 1
	h.add_child(sep)
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 8)
	for n in body: main.add_child(n)
	h.add_child(main)
	return h

func render_menu() -> void:
	var S: Dictionary = G.S
	menu_sig = _sig()
	buy_buttons.clear()
	side_buttons.clear()
	for c in tabs_box.get_children(): c.queue_free()
	m_title.text = "Paused" if paused else "Workshop"
	m_home.visible = not paused
	m_close.text = "Resume (Esc)" if paused else "Close (Tab)"
	m_tabs_wrap.visible = not paused
	m_inc.visible = not paused
	for t in ([] if paused else tabs_list()):
		var b := Button.new()
		b.text = t[1]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size.y = 44
		var on: bool = S.tab == t[0]
		b.icon = tab_icon(t[0], Color.WHITE if on else C_MUT)
		b.add_theme_constant_override("h_separation", 6)
		# the open tab is a lit glass hatch: teal glass, a brass lip on top, a glowing sea-line below
		var st := sbox(Color(.12, .4, .5, .55) if on else Color(0, 0, 0, 0), 12, Color(), 0, Vector4(9, 10, 10, 10))
		st.corner_radius_bottom_left = 0; st.corner_radius_bottom_right = 0
		if on:
			st.border_width_top = 2
			st.border_width_bottom = 3
			st.border_color = Color("3fd6e8")
			st.border_blend = true
		var hv := st.duplicate() as StyleBoxFlat
		if not on: hv.bg_color = Color(.3, .75, .9, .08)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("pressed", st)
		b.add_theme_stylebox_override("hover", hv)
		if on:
			b.draw.connect(func(): # a brass lip along the top of the open tab, with a rivet each end
				b.draw_line(Vector2(10, 1), Vector2(b.size.x - 10, 1), Color("c99a3c"), 2.0)
				Deco.rivet(b, Vector2(7, 5), .6)
				Deco.rivet(b, Vector2(b.size.x - 7, 5), .6))
		for c in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(c, Color.WHITE if on else C_MUT)
		var k: String = t[0]
		b.pressed.connect(func(): S.tab = k; G.sfx.play("click"); render_menu())
		tabs_box.add_child(b)
	for c in wbody.get_children(): c.queue_free()
	var m := MarginContainer.new()
	for mm in [["margin_left", 20], ["margin_right", 20], ["margin_top", 16], ["margin_bottom", 24]]: m.add_theme_constant_override(mm[0], mm[1])
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wbody.add_child(m)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	m.add_child(body)
	opts_narrow = true
	if paused:
		_pause_body(body)
		update_menu()
		return
	S.tab = TAB_MOVED.get(S.tab, S.tab)
	match S.tab:
		"tools": body.add_child(_tab_tools())
		"upgrades": body.add_child(_tab_upgrades())
		"robot": body.add_child(_tab_robot())
		"machines": opts_narrow = false; _tab_machines(body)
		"crew": opts_narrow = false; _tab_crew(body)
		"depot": opts_narrow = false; _tab_depot(body)
		"records": body.add_child(_tab_records())
		"explore": _tab_explore(body)
		"map": _tab_map(body)
		"look": _tab_look(body)
		"settings": _tab_settings(body)
	update_menu()

# ---------------------------------------------------------------- what's worth buying (top of the Workshop)
## up to three picks: one for your productivity (or the machines), one for getting around, one for
## exploring; each says exactly what it changes, and can be pinned (the HUD tracks your savings)
func _rec_items() -> Array:
	var S: Dictionary = G.S
	var out: Array = []
	var s := Orders.suggestion()
	if not s.is_empty():
		var b: Array = s.buy
		out.append({"cat": "Productivity · " + String(s.who), "n": String(s.n), "c": float(s.c), "gems": false, "line": String(s.line), "do": func(): _rec_buy(b, float(s.c))})
	# getting around: the Heli-brella first, then the cheapest movement upgrade
	var mv = null
	if not S.jet: mv = {"cat": "Getting around · you", "n": "Heli-brella", "c": G.JETPACK_COST, "gems": false, "line": "Jump, then press and hold Space again to fly", "do": func(): _buy_jet()}
	else:
		var best = null
		for u in G.ROBOT_UP + G.JET_UP:
			var n: int = S[u.k]
			if n >= u.max: continue
			var c: float = u.cost.call(n)
			if best == null or c < best[1]: best = [u, c]
		if best != null:
			var u: Dictionary = best[0]
			var n: int = S[u.k]
			var k: String = u.k
			var c: float = best[1]
			mv = {"cat": "Getting around · you", "n": String(u.n), "c": c, "gems": false, "line": ("%s » %s" % [u.eff.call(n), u.eff.call(n + 1)]) if u.has("eff") else String(u.d), "do": func(): _buy_up(k, c)}
	if mv: out.append(mv)
	# exploring: the cheapest Explorer gear, paid in gems
	var ex = null
	for u in G.EXPLORE_UP:
		var n: int = S[u.k]
		if n >= u.max: continue
		var c: int = int(u.cost[n])
		if ex == null or c < ex.c:
			var k: String = u.k
			var cc := c
			ex = {"cat": "Exploring · gems", "n": String(u.n), "c": c, "gems": true, "line": "%s » %s" % [u.eff.call(n), u.eff.call(n + 1)], "do": func():
				if not G.spend_gems(cc, "explorer gear"): return
				S[k] += 1
				_done_buy()}
	if ex: out.append(ex)
	return out

func _rec_buy(b: Array, cost: float) -> void:
	match String(b[0]):
		"arm": _buy_line("arm", int(b[1]), cost)
		"tank": _buy_line("tank", int(b[1]), cost)
		"imp": _buy_part("arm", int(b[1]), "imp", cost)
		"auto": _buy_auto(int(b[1]), cost)
		"mpart": _buy_mpart(int(b[1]), String(b[2]), cost)

func _recommended(body: VBoxContainer) -> void:
	var items := _rec_items()
	if items.is_empty(): return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var pin: Dictionary = G.S.get("pinBuy", {})
	for it in items:
		var p := card_panel(Color(1, .82, .24, .08), 12, Vector4(12, 8, 12, 10))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		p.add_child(v)
		v.add_child(lbl(String(it.cat).to_upper(), 10, Color("ffd23c"), F.inter700))
		v.add_child(lbl(String(it.n), 15, Color.WHITE, F.baloo800, true))
		var ln := lbl(String(it.line), 12, Color("7fd8ff"), F.inter600, true)
		ln.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(ln)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var price := (G.GM + str(int(it.c))) if it.gems else G.RD + G.money(it.c)
		var b := btn(price, "gold", it.do)
		b.set_meta("gems" if it.gems else "cost", it.c)
		buy_buttons.append(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		var pinned: bool = String(pin.get("n", "")) == String(it.n)
		var nm: String = it.n
		var cost: float = it.c
		var gems: bool = it.gems
		h.add_child(btn("Pinned" if pinned else "Pin", "ghost", func():
			G.S.pinBuy = {} if pinned else {"n": nm, "c": cost, "gems": gems}
			G.sfx.play("click")
			render_menu()))
		v.add_child(h)
		row.add_child(p)
	body.add_child(row)

func _tab_tools() -> Control:
	var S: Dictionary = G.S
	var cat: String = S.toolCat if S.toolCat in ["arm", "tank"] else "arm"
	var nA = G.ARMS[S.armMax + 1] if S.armMax + 1 < G.ARMS.size() else null
	var nT = G.TANKS[S.tankMax + 1] if S.tankMax + 1 < G.TANKS.size() else null
	var cats := [{"k": "arm", "label": "Pump Arms", "sub": "Using: " + String(G.ARMS[S.arm].n), "min": nA.c if nA else INF},
		{"k": "tank", "label": "Back Tanks", "sub": "Using: " + String(G.TANKS[S.tank].n), "min": nT.c if nT else INF}]
	var body: Array = []
	if cat == "arm":
		body = [h3("Pump arms"), intro_p("Your right arm is a pump. A hose carries what it pulls in up to the tank on your back. Upgrade a pump in Upgrades: each new pump beats the last one once that one is about 80% upgraded."), grid(line_cards(G.ARMS, S.arm, S.armMax, "arm", func(c): return "Pulls in %s." % lps(c.r), func(i): return "With its parts: " + lps(G.rate_of(i))))]
	else:
		body = [h3("Back tanks"), intro_p("The tank on your back. Bigger tanks carry more water per trip. Stretch them in Upgrades."), grid(line_cards(G.TANKS, S.tank, S.tankMax, "tank", func(c): return "Holds %s." % G.vol(c.cap), func(i): return "With its parts: " + G.vol(G.cap_of(i))))]
	return side_layout(cats, cat, func(k): S.toolCat = k; render_menu(), body)

func _tab_upgrades() -> Control:
	var S: Dictionary = G.S
	var sp := String(S.subTab).split(":")
	var line := sp[0]
	var ix := int(sp[1]) if sp.size() > 1 else 0
	if not line in ["arm", "tank", "range"]: line = "arm"
	ix = clampi(ix, 0, S.armMax if line == "arm" else (S.tankMax if line == "tank" else 0))
	var cats: Array = [{"head": "Pump arms"}]
	for i in S.armMax + 1: cats.append({"k": "arm:" + str(i), "label": String(G.ARMS[i].n) + (" •" if i == S.arm else ""), "sub": lps(G.rate_of(i)), "min": part_min("arm", i)})
	cats.append({"head": "Back tanks"})
	for i in S.tankMax + 1: cats.append({"k": "tank:" + str(i), "label": String(G.TANKS[i].n) + (" •" if i == S.tank else ""), "sub": G.vol(G.cap_of(i)), "min": part_min("tank", i)})
	cats.append({"head": "Other"})
	cats.append({"k": "range", "label": "Range", "sub": "Pump and pour from farther away", "min": min_cost(G.RANGE_UP)})
	var cur := line + ":" + str(ix) if line in ["arm", "tank"] else line
	var body: Array = []
	if line == "range": body = [h3("Range"), intro_p("Reach water from farther away, and pour into the depot without walking right up to it."), grid(upg_cards(G.RANGE_UP))]
	else:
		var defs: Array = G.ARM_PARTS if line == "arm" else G.TANK_PARTS
		var p := G.parts_of(line, ix)
		var item: Dictionary = (G.ARMS if line == "arm" else G.TANKS)[ix]
		var eq: bool = ix == S.arm if line == "arm" else ix == S.tank
		var cards: Array = []
		for d in defs:
			var k: String = d[0]
			var lv: int = p[k]
			var done: bool = lv >= d[3]
			var cost := 0.0 if done else G.part_cost(line, ix, k, lv) # a maxed part has no next price
			var ln := line
			var iix := ix
			cards.append(card(d[1], d[2], {"lv": lv, "max": d[3], "eff": part_eff(line, ix, k, lv) if done else "%s » %s" % [part_eff(line, ix, k, lv), part_eff(line, ix, k, lv + 1)], "btn": "Maxed" if done else buy_btn(cost, func(): _buy_part(ln, iix, k, cost)), "cls": "done" if done else ""}))
		body = [h3(String(item.n) + ("  · equipped" if eq else "")), intro_p("%s %s with its parts. Parts stay with this %s." % [item.d, ("Pumps " + lps(G.rate_of(ix))) if line == "arm" else ("Holds " + G.vol(G.cap_of(ix))), "pump" if line == "arm" else "tank"]), grid(cards)]
	return side_layout(cats, cur, func(k): S.subTab = k; render_menu(), body)

func _tab_robot() -> Control:
	var S: Dictionary = G.S
	var ci := 0
	for i in ROBOT_CATS.size():
		if ROBOT_CATS[i][0] == S.robCat: ci = i
	var rc: Array = ROBOT_CATS[ci]
	var cats: Array = [{"head": "Your robot"}]
	for c in ROBOT_CATS:
		if c[0] == "heli": cats.append({"head": "Gear"})
		if c[0] == "luck": cats.append({"head": "Fun"})
		var L: Array = _robot_list(c[0])
		var mc := min_cost(L)
		if c[0] == "heli" and not S.jet: mc = G.JETPACK_COST
		var sub: String = " · ".join(L.map(func(u): return u.n))
		if c[0] == "heli": sub = "Owned · fly with an umbrella" if S.jet else "Fly with an umbrella"
		cats.append({"k": c[0], "label": c[1], "sub": sub, "min": mc})
	var body: Array = []
	match String(rc[0]):
		"heli":
			var b = "Owned" if S.jet else buy_btn(G.JETPACK_COST, func(): _buy_jet())
			body = [h3("Heli-brella"), intro_p("An umbrella with a motor in it. Jump, then press Space again and hold it: you hold it up and it spins like a helicopter. It runs on a battery that recharges on the ground or while you climb. Bigger rotor = faster climb, tilt gears = faster sideways, battery = longer flights."),
				grid([card("Heli-brella", "Jump, then press and hold Space.", {"eff": "%.1f s of flight" % G.j_fuel_max() if S.jet else "", "btn": b, "cls": "hi" if S.jet else ""})] + (upg_cards(G.JET_UP) if S.jet else []))]
		"luck", "duck": body = _fun_body(String(rc[0]))
		_:
			var intro: String = {"move": "Shift sprints. C crouches.", "tricks": "Jump, then press E in the air to dive. Land it to belly-slide downhill. Or cannonball into the sea from up high.", "water": "Space swims up, C swims down.", "climb": "Walk into a cliff to climb it. Space wall-jumps. With Wall Run, hold Shift into a cliff to sprint up it.", "pump": "Works with every pump you own."}[rc[0]]
			body = [h3(rc[1]), intro_p(intro), grid(upg_cards(_robot_list(String(rc[0]))))]
	return side_layout(cats, rc[0], func(k): S.robCat = k; render_menu(), body)

func _robot_list(cat: String) -> Array:
	for c in ROBOT_CATS:
		if c[0] != cat: continue
		if cat == "heli": return G.JET_UP if G.S.jet else []
		if cat == "luck": return G.FUN_UP.filter(func(u): return u.k in ["luck", "bubbleVal", "rainbow", "compound"])
		if cat == "duck": return G.FUN_UP.filter(func(u): return u.k in ["petCrab", "petSlug", "duckPaddle", "duckNose"] and (not u.has("need") or G.has_pet()))
		return G.ROBOT_UP.filter(func(u): return u.k in c[2])
	return []

func _tab_machines(body: VBoxContainer) -> void:
	var S: Dictionary = G.S
	var n_vis := _vis_auto()
	var sel: int = clampi(int(S.get("machCat", 0)), 0, n_vis - 1)
	var cats: Array = []
	for k in n_vis:
		var a: Dictionary = G.AUTO[k]
		var open := Chapters.tier_open(k)
		var mc := INF
		if open:
			mc = G.auto_cost(k)
			if S.own[k] > 0:
				for d in G.MACH_PARTS: mc = minf(mc, G.mpart_cost(k, d[0], G.mparts(k)[d[0]]))
		var sub := ("%d/%d · %s" % [S.own[k], G.auto_cap(k), lps(G.auto_out(k))]) if S.own[k] > 0 else ("Locked · Chapter %d" % (Chapters.tier_chapter(k) + 1) if not open else "Not built yet")
		cats.append({"k": str(k), "label": String(a.n), "sub": sub, "min": mc})
	var k := sel
	var a: Dictionary = G.AUTO[k]
	var n: int = S.own[k]
	var cards: Array = []
	if not Chapters.tier_open(k):
		var ci := Chapters.tier_chapter(k)
		cards.append(card(String(a.n), a.d, {"eff": "%s/s each" % G.vol(a.r), "btn": "Locked · commissioned when you finish Chapter %d: %s" % [ci + 1, Chapters.LIST[ci].n], "cls": "locked"}))
	else:
		var cap := G.auto_cap(k)
		var cost := G.auto_cost(k)
		var kk := k
		var full := n >= cap
		cards.append(card(String(a.n) + (" · %d of %d" % [n, cap] if cap > 1 else (" · built" if n else "")), a.d, {"eff": "%s/s %s" % [G.vol(a.r * G.mult_of(k)), "each" if cap > 1 else ""], "lv": n if cap > 1 else -1, "max": cap, "btn": ("All %d hired" % cap if cap > 1 else "Built") if full else buy_btn(cost, func(): _buy_auto(kk, cost)), "cls": "done" if full else ""}))
		if n > 0:
			var p := G.mparts(k)
			for d in G.MACH_PARTS:
				var q: String = d[0]
				var lv: int = p[q]
				var done: bool = lv >= int(d[3])
				var c := G.mpart_cost(k, q, lv)
				var x: float = float(d[4])
				cards.append(card(String(d[1]), "%s ×%s output per level." % [d[2], str(x)], {"lv": lv, "max": d[3], "eff": ("×%s" % str(snappedf(pow(x, lv), .01))) if done else "×%s » ×%s" % [str(snappedf(pow(x, lv), .01)), str(snappedf(pow(x, lv + 1), .01))], "btn": "Maxed" if done else buy_btn(c, func(): _buy_mpart(kk, q, c)), "cls": "done" if done else ""}))
	var intro := "Machines pump from the open ocean straight to the depot, around the clock (and while you're away, up to an hour's worth). They can't reach lakes cut off from the ocean: those are yours to clear. You can only build so many of each, so upgrade them. All machines together: %s." % lps(G.auto_rate())
	if n_vis < G.AUTO.size(): cats.append({"k": "-1", "label": "???", "sub": "Build the one above to reveal", "min": INF})
	body.add_child(side_layout(cats, str(k), func(kk): if int(kk) >= 0: S.machCat = int(kk); render_menu(), [h3(String(a.n)), intro_p(intro), grid(cards)]))

func _buy_mpart(k: int, q: String, cost: float) -> void:
	if not _pay(cost): return
	G.mparts(k)[q] += 1
	_done_buy()

## Clean the Earth: the cleanup crew, a machine per zone (clean_world.gd)
func _tab_crew(body: VBoxContainer) -> void:
	body.add_child(intro_p("Machines that clean while you do. Each works its own zones, picks up real pieces from the same trash you're after (so they never run forever), and recycles them for you at %d%% of the price. Big things need a crew that can lift them." % roundi(CleanWorld.CREW_SHARE * 100)))
	var cards: Array = []
	var C: Clean = G.clean
	for c in CleanWorld.CREW:
		var n := CleanWorld.crew_n(c.id)
		var zn: Array = c.zones.map(func(z): return String(Clean.ZONES[z].n))
		var left := 0
		for z in c.zones: left += C.left_n(z)
		var eff := "%d pieces a minute each · lifts up to %s · works %s" % [roundi(c.rate), Clean.kg_txt(c.lift), " and ".join(zn)]
		if left == 0: eff += " · nothing left there"
		var full := n >= CleanWorld.CREW_MAX
		var cost := CleanWorld.crew_cost(c)
		var cc: Dictionary = c
		cards.append(card(String(c.n) + (" · %d of %d" % [n, CleanWorld.CREW_MAX] if n else ""), String(c.d), {"eff": eff, "lv": n, "max": CleanWorld.CREW_MAX,
			"btn": "All %d hired" % CleanWorld.CREW_MAX if full else buy_btn(cost, func(): if C.world and C.world.buy_crew(cc): render_menu()), "cls": "done" if full else ""}))
	body.add_child(grid(cards))

func _tab_depot(body: VBoxContainer) -> void:
	var S: Dictionary = G.S
	body.add_child(intro_p("The depot grows on its own every time it fills. These help you feed it."))
	var cards := upg_cards(G.DEPOT_UP)
	var fc := G.fp_cost(S.fp)
	if S.fp > 0 or G.has_trapped_lake(): cards.append(card("Field Pump" + (" ×%d" % S.fp if S.fp else ""), "Machines can't reach lakes that get cut off from the ocean. Press F at a trapped lake to drop one; it empties the lake in a minute or two and comes back to you (F beside it picks it up early)." + (" Networked: when its lake runs dry, it walks on to the next lake in the same region." if S.get("pumpNet", false) else ""), {"lv": S.fp, "max": G.FP_MAX, "btn": "Maxed" if S.fp >= G.FP_MAX else buy_btn(fc, func(): _buy_fp(fc))}))
	# the Speed Boat (free) and its upgrades
	cards.append(card("Speed Boat", "Moored by the depot from the start. E beside it to drive, B to call it over to you. It rides the real waves: get air off the swells." + (" Tanks: %s / %s. F while driving turns the intake on; sail within 60 m of the depot to unload." % [G.vol(S.boatWater), G.vol(G.boat_cap())] if S.boatTank > 0 else ""), {}))
	cards.append_array(upg_cards(G.BOAT_UP))
	body.add_child(grid(cards))

func _fun_body(cat: String) -> Array:
	var S: Dictionary = G.S
	var groups := {"luck": ["Lucky Bubbles", ["luck", "bubbleVal", "rainbow", "compound"], "Every minute or so a coloured bubble drifts up to the sea surface near you and waits there for up to 90 seconds. Pop it for a boost: Double Cash, Double Pump, Turbo Legs, Moon Jump or Big Gulp (double tank). Rainbow bubbles give them all at once."],
		"duck": ["Pets", ["petCrab", "petSlug", "duckPaddle", "duckNose"], "A pet follows you everywhere, helps you pump in the water, cheers when you pour and can learn to fetch treasure. Bounce up and down to make it dance. Stand still next to it for a moment."]}
	var list: Array = G.FUN_UP.filter(func(u): return u.k in groups[cat][1])
	var cards := upg_cards(list.filter(func(u): return not u.has("need") or G.has_pet()))
	for u in list:
		if u.has("need") and not G.has_pet(): cards.append(card(u.n, u.d, {"cls": "locked", "btn": "Adopt a pet first"}))
	if cat == "duck":
		for pk in [["crab", "petCrab", "Clawdia"], ["slug", "petSlug", "Slimothy"]]:
			if S[pk[1]] <= 0: continue
			var with: bool = S.pet == pk[0]
			var k: String = pk[0]
			var b := btn("Leave %s at home" % pk[2] if with else "Bring %s along" % pk[2], "ghost", func(): S.pet = "" if S.pet == k else k; G.main.save(); render_menu())
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			cards.append(b)
	return [h3(groups[cat][0]), intro_p(groups[cat][2]), grid(cards)]

func _wear_list(title: String, items: Array, owned: Array, cur: String, on_pick: Callable) -> Array:
	var out: Array = [h3(title)]
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 6)
	fl.add_theme_constant_override("v_separation", 6)
	for it in items:
		var k: String = it[0]
		var on := k == cur
		var b: Button
		if owned.has(k):
			b = btn(String(it[1]) + (" · on" if on else ""), "ghost", func(): on_pick.call(k, 0.0))
			if on:
				b.add_theme_stylebox_override("normal", sbox(Color(42 / 255.0, 163 / 255.0, 230 / 255.0, .12), 10, C_SEA, 1, Vector4(13, 9, 13, 9)))
				b.add_theme_color_override("font_color", Color.WHITE)
		else:
			var cost: float = it[2]
			b = buy_btn(cost, func(): on_pick.call(k, cost))
			b.text = "%s · %s%s" % [it[1], G.RD, G.money(cost)]
		fl.add_child(b)
	out.append(fl)
	return out

## Records: stats, the depot ladder, relics, treasure and secrets
func _tab_records() -> Control:
	var S: Dictionary = G.S
	var cat: String = S.get("recCat", "stats")
	var secrets: Array = G.depot.secrets
	var got_ach: Array = S.get("ach", [])
	var cats := [{"k": "achievements", "label": "Achievements", "sub": "%d of %d" % [Achievements.list().filter(func(a): return got_ach.has(a.id)).size(), Achievements.list().size()]},
		{"k": "stats", "label": "Stats", "sub": "Money, water, time"},
		{"k": "ladder", "label": "Depot Ladder", "sub": G.STAGES[G.stage_idx()][1]},
		{"k": "relics", "label": "Relics", "sub": "%d of %d" % [S.relics.size(), G.RELICS.size()]},
		{"k": "treasure", "label": "Sunken Treasure", "sub": "%d chests · %d pearls" % [S.chests.size(), S.pearls.size()]},
		{"k": "secrets", "label": "Secrets", "sub": "%d of %d found" % [S.found.size(), secrets.size()]}]
	var body: Array = []
	if G.clean: # (Clean the Earth: its own stats, and the facts you've found)
		var seen: Array = S.get("cleanFacts", [])
		cats = [{"k": "achievements", "label": "Achievements", "sub": "%d of %d" % [Achievements.list().filter(func(a): return got_ach.has(a.id)).size(), Achievements.list().size()]},
			{"k": "stats", "label": "Stats", "sub": "Trash, money, time"},
			{"k": "facts", "label": "Real Facts", "sub": "%d of %d found" % [seen.filter(func(f): return Clean.FACTS.has(f)).size(), Clean.FACTS.size()]},
			{"k": "zones", "label": "Ocean Health", "sub": "%d%%" % floori(G.clean.overall() * 100)}]
		if cat in ["ladder", "relics", "treasure", "secrets"]: cat = "stats"
		if cat == "facts":
			var fl: Array = []
			for id in Clean.FACTS:
				var f: Array = Clean.FACTS[id]
				if seen.has(id): fl.append(card(String(f[1]), String(f[0]), {}))
				else: fl.append(card("Not found yet", "Keep cleaning: " + ("pick up %s" % String(Clean.INFO[id.substr(5)].n).to_lower() if id.begins_with("kind:") else ("restore " + String(Clean.ZONES[Clean.ZONES.map(func(z): return z.id).find(id.substr(5))].n) if id.begins_with("zone:") else ("free a trapped animal" if id.begins_with("rescue") else ("fit a hot tap to a leaking wreck" if id == "wreck" else ("recycle something at the depot" if id == "recycle" else "it'll turn up"))))), {"cls": "locked"}))
			return side_layout(cats, cat, func(k): S.recCat = k; render_menu(), [h3("Real facts"), intro_p("Everything here is real, with where it comes from."), grid(fl)])
		if cat == "zones":
			var zl: Array = []
			for zi in Clean.ZONES.size():
				var Z: Dictionary = Clean.ZONES[zi]
				zl.append(card(String(Z.n).capitalize(), "%d%% clean · %s pieces left" % [floori(G.clean.health(zi) * 100), G.fmt_int(G.clean.left_n(zi))], {"cls": "done" if G.clean.restored(zi) else ""}))
			return side_layout(cats, cat, func(k): S.recCat = k; render_menu(), [h3("Ocean health"), intro_p("A zone is restored at %d%% clean. The ocean's health is the average of them all." % roundi(Clean.RESTORED * 100)), grid(zl)])
		if cat == "stats":
			var bk: Dictionary = S.get("books", {}).get("earned", {})
			var totc := 0.0
			for v in bk.values(): totc += float(v)
			var rows_c := [["Robo-Dollars earned", G.RD + G.money(totc)], ["  recycling what you carried", G.RD + G.money(float(bk.get("recycling", 0)))], ["  your crew", G.RD + G.money(float(bk.get("crew", 0)))], ["  the wrecks", G.RD + G.money(float(bk.get("wrecks", 0)))],
				["Recycled", Clean.kg_txt(float(S.get("cleanKg", 0.0)))], ["Pieces picked up", G.fmt_int(int(S.get("cleanPcs", 0)))], ["Animals freed", str(S.get("cleanFreed", []).size())],
				["Wrecks tapped", str(S.get("cleanTap", []).size())], ["Deepest you've been", "−%s m" % G.fmt_int(float(S.maxDepth))], ["Time played", _hms(float(S.played))]]
			var gc := GridContainer.new()
			gc.columns = 2
			gc.add_theme_constant_override("h_separation", 30)
			gc.add_theme_constant_override("v_separation", 6)
			for r in rows_c:
				var sb: bool = String(r[0]).begins_with("  ")
				gc.add_child(lbl(String(r[0]).strip_edges(), 13 if sb else 15, C_MUT if sb else C_INK, F.inter600))
				gc.add_child(lbl(String(r[1]), 13 if sb else 15, Color("7fd8ff") if sb else C_SAND, F.inter700))
			return side_layout(cats, cat, func(k): S.recCat = k; render_menu(), [h3("Stats"), gc])
	match cat:
		"stats":
			var b: Dictionary = S.get("books", {})
			var earned: Dictionary = b.get("earned", {})
			var liters: Dictionary = b.get("liters", {})
			var tot := 0.0
			for v in earned.values(): tot += float(v)
			var rows := [["Robo-Dollars earned", G.RD + G.money(tot)], ["  by hand (water you poured)", G.RD + G.money(float(earned.get("water", 0)))], ["  from machines", G.RD + G.money(float(earned.get("machines", 0)))],
				["  from chests, orders, tasks and events", G.RD + G.money(tot - float(earned.get("water", 0)) - float(earned.get("machines", 0)))],
				["Water drained", G.vol(S.R)], ["  carried by hand", G.vol(float(liters.get("hand", 0)))], ["  pumped by machines", G.vol(float(liters.get("machine", 0)))],
				["Machines right now", lps(G.auto_rate())], ["Sea level", "−%s m" % G.fmt_int(Chapters.sea_depth())], ["Deepest you've been", "−%s m" % G.fmt_int(float(S.maxDepth))],
				["Gems found", str(int(b.get("gems", {}).values().reduce(func(a, v): return a + float(v), 0.0)))], ["Chests opened", str(S.chests.size())], ["Relics", "%d of %d" % [S.relics.size(), G.RELICS.size()]],
				["Lake regions cleared", str(int(S.get("regionsCleared", 0)))], ["Zip line rides", str(int(S.get("zipRides", 0)))], ["Time played", _hms(float(S.played))]]
			var g := GridContainer.new()
			g.columns = 2
			g.add_theme_constant_override("h_separation", 30)
			g.add_theme_constant_override("v_separation", 6)
			for r in rows:
				var sub: bool = String(r[0]).begins_with("  ")
				g.add_child(lbl(String(r[0]).strip_edges(), 13 if sub else 15, C_MUT if sub else C_INK, F.inter600))
				g.add_child(lbl(String(r[1]), 13 if sub else 15, Color("7fd8ff") if sub else C_SAND, F.inter700))
			body = [h3("Stats"), g]
		"achievements":
			# what they add up to, then every one (done ones first, the rest with how close you are)
			var sums: Array = []
			for k in Achievements.STAT_NAMES:
				var bb := Achievements.bonus(k)
				if bb > 0: sums.append("+%d%% %s" % [roundi(bb * 100), Achievements.STAT_NAMES[k]])
			var cards_a: Array = []
			var order: Array = Achievements.list().filter(func(a): return got_ach.has(a.id)) + Achievements.list().filter(func(a): return not got_ach.has(a.id))
			for a in order:
				var done: bool = got_ach.has(a.id)
				var p := Achievements.progress(a)
				var how := ""
				if not done and float(p[1]) > 1:
					match String(a.c[0]):
						"drained", "depot": how = "  ·  %s / %s" % [G.vol(float(p[0])), G.vol(float(p[1]))]
						"earned": how = "  ·  %s%s / %s%s" % [G.RD, G.money(float(p[0])), G.RD, G.money(float(p[1]))]
						"played": how = "  ·  %s / %s" % [_hms(float(p[0])), _hms(float(p[1]))]
						"depth": how = "  ·  %s / %s m" % [G.fmt_int(float(p[0])), G.fmt_int(float(p[1]))]
						_: how = "  ·  %s / %s" % [G.fmt_int(float(p[0])), G.fmt_int(float(p[1]))]
				cards_a.append(card(String(a.n), String(a.d) + how, {"eff": "+%d%% %s" % [roundi(float(a.b[1]) * 100), Achievements.STAT_NAMES[a.b[0]]], "cls": "done" if done else "locked"}))
			body = [h3("Achievements · %d/%d" % [order.filter(func(a): return got_ach.has(a.id)).size(), order.size()]),
				intro_p("Each one gives a small permanent boost, on top of your upgrades and relics." + ("  So far: " + ", ".join(sums) + "." if sums.size() else "")), grid(cards_a)]
		"ladder":
			var lad: Array = []
			var si := G.stage_idx()
			for i in G.STAGES.size(): lad.append(card(G.STAGES[i][1], "Holds %s in total" % G.vol(G.STAGES[i][0]), {"cls": "done" if i < si else ("hi" if i == si else "locked")}))
			body = [h3("Depot ladder"), intro_p("The depot grows on its own every time it fills."), grid(lad)]
		"relics":
			var items: Array = []
			for i in G.RELICS.size():
				var got: bool = S.relics.has(i) or S.relics.has(float(i))
				items.append([String(G.RELICS[i].n) + " · " + String(G.RELICS[i].d) if got else "??? · " + _relic_hint(i), "lm" if got else "q"])
			body = [h3("Relics · %d/%d" % [S.relics.size(), G.RELICS.size()]), intro_p("Ancient things glowing on the sea floor, each with a small permanent boost. The deeper you go, the more there are."), _found_list(items)]
		"treasure":
			var total: int = G.sea_extras.chests.size() if G.sea_extras else 0
			body = [h3("Sunken treasure"), intro_p("%d of %d treasure chests opened, %d pearls collected. Shipwrecks always have a big one nearby. The Treasure Sonar (Explorer) finds the rest." % [S.chests.size(), total, S.pearls.size()])]
		_:
			var v := VBoxContainer.new()
			_tab_secrets(v)
			body = [h3("Secrets"), v]
	return side_layout(cats, cat, func(k): S.recCat = k; render_menu(), body)

static func _hms(t: float) -> String: return "%d h %02d min" % [int(t / 3600), int(fmod(t, 3600) / 60)]

func _tab_secrets(body: VBoxContainer) -> void:
	var S: Dictionary = G.S
	var secrets: Array = G.depot.secrets
	body.add_child(intro_p("%d of %d found. You can see things through the water, but only pick them up once they're on dry ground. Mixtapes unlock songs for the radio." % [S.found.size(), secrets.size()]))
	body.add_child(h3("Landmarks & mixtapes"))
	var items: Array = []
	for s in secrets:
		if s.tier == 4: items.append([String(s.name) if s.found else "???", "lm" if s.found else "q"])
	body.add_child(_found_list(items))
	for tr in 4:
		var l: Array = secrets.filter(func(s): return s.tier == tr)
		var f: Array = l.filter(func(s): return s.found)
		body.add_child(h3("%s · %d/%d" % [["Shallows", "Slope", "Abyss", "Hadal"][tr], f.size(), l.size()]))
		var it: Array = []
		for s in f.slice(maxi(0, f.size() - 24)): it.append([String(s.name), ""])
		if it.is_empty(): it.append(["Nothing yet", "q"])
		body.add_child(_found_list(it))

func _tab_explore(body: VBoxContainer) -> void:
	var S: Dictionary = G.S
	var sx = G.sea_extras
	var opened: int = S.chests.size()
	var total: int = sx.chests.size() if sx else 0
	body.add_child(intro_p("You have %s%d. Gems come from the spinning diamonds (bigger finds give more), pearls in clams on the sea floor, and now and then a sunken chest. Spend them on gear for exploring." % [G.GM, S.gems]))
	body.add_child(h3("Explorer gear"))
	var cards: Array = []
	for u in G.EXPLORE_UP:
		var k: String = u.k
		var lv: int = S[k]
		var done: bool = lv >= u.max
		var cost: int = 0 if done else int(u.cost[lv])
		var b
		if done: b = "Maxed"
		else:
			b = btn(G.GM + str(cost), "gold", func():
				if not G.spend_gems(cost, "explorer gear"): return
				S[k] += 1
				_done_buy())
			b.set_meta("gems", cost)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			buy_buttons.append(b)
		cards.append(card(u.n, u.d, {"lv": lv, "max": u.max, "eff": u.eff.call(lv) if done else "%s » %s" % [u.eff.call(lv), u.eff.call(lv + 1)], "btn": b, "cls": "done" if done else ""}))
	body.add_child(grid(cards))
	body.add_child(intro_p("Relics, sunken treasure and secrets you've found are in Records."))

## a rough lead on where an unfound relic is: its depth band and which way from the shack
func _relic_hint(i: int) -> String:
	var sx = G.sea_extras
	if sx == null: return ""
	for r in sx.relics:
		if int(r.id) != i: continue
		var d := -float(r.y)
		var band := "in the shallows" if d < 60 else ("on the shelf, ~%s m down" % G.fmt_int(snappedf(d, 50)) if d < 600 else "~%s m down" % G.fmt_int(snappedf(d, 500)))
		var dx: float = r.x - (-18.0)
		var dz: float = r.z - G.EZ(34)
		var dirs := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
		var a := fposmod(atan2(dx, -dz), TAU)
		var km := Vector2(dx, dz).length() / 1000.0
		return "%s, %.1f km %s of the shack" % [band, km, dirs[int(roundf(a / (TAU / 8))) % 8]]
	return ""

func _tab_map(body: VBoxContainer) -> void:
	body.add_child(intro_p("The whole basin, to scale. Drag to turn it, scroll to zoom. The blue sheet is the open ocean. Trapped lakes are coloured by region: grey not surveyed yet (go near to survey it), blue to clear, orange a field pump is working on it. Orange lines are zip lines, teal lines cliff slides."))
	var rc := Regions.counts()
	body.add_child(intro_p("Cleanup: %d region%s open (%d unsurveyed), %d cleared." % [rc.open, "" if rc.open == 1 else "s", rc.unsurveyed, rc.done]))
	body.add_child(MapView.new())

func _found_list(items: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for it in items:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", sbox(Color(1, 1, 1, .04), 8, Color(1, 201 / 255.0, 60 / 255.0, .4) if it[1] == "lm" else Color(), 1 if it[1] == "lm" else 0, Vector4(10, 6, 10, 6)))
		p.custom_minimum_size.x = 180
		p.add_child(lbl(it[0], 13, Color("4f6b80") if it[1] == "q" else Color("bcd6ea"), F.inter400, true))
		g.add_child(p)
	return g

func _tab_look(body: VBoxContainer) -> void:
	var S: Dictionary = G.S
	body.add_child(intro_p("Changes apply instantly."))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	body.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	for grp in [["body", "Body", G.PAL], ["accent", "Accent", G.PAL], ["eye", "Face colour", G.FACEC], ["ant", "Antenna light", G.FACEC]]:
		left.add_child(h3(grp[1]))
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 6)
		fl.add_theme_constant_override("v_separation", 6)
		for c in grp[2]:
			var b := Button.new()
			b.custom_minimum_size = Vector2(36, 36)
			b.focus_mode = Control.FOCUS_NONE
			var on: bool = String(S.look[grp[0]]).to_lower() == String(c).to_lower()
			var st := sbox(Color(c), 18, Color.WHITE if on else Color(1, 1, 1, .2), 3 if on else 2)
			for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, st)
			var k: String = grp[0]
			var v: String = c
			b.pressed.connect(func(): S.look[k] = v; G.robot.apply_look(); G.sfx.play("click"); G.main.save(); render_menu())
			fl.add_child(b)
		left.add_child(fl)
	left.add_child(btn("Back to default", "ghost", func(): S.look = G.LOOK0.duplicate(); G.robot.apply_look(); G.main.save(); render_menu()))
	for n in _wear_list("Hats", G.HATS.filter(func(h): return h[0] != "knit" or S.hats.has("knit")), S.hats, S.hat, func(k, cost):
		if not S.hats.has(k):
			if not _pay(cost): return
			S.hats.append(k)
			G.sfx.play("buy")
		else: G.sfx.play("click")
		S.hat = k
		G.robot.AN.happy = 1.2
		G.main.save()
		render_menu()): left.add_child(n)
	# Granny's knits: gifts from Granny Gears, worn or taken off here
	var knits: Array = S.get("knits", [])
	left.add_child(h3("Granny's knits"))
	if knits.filter(func(k): return k != "knit").is_empty():
		left.add_child(intro_p("Nothing yet. Granny Gears drops by now and then with something she's knitted for you."))
	else:
		var kf := HFlowContainer.new()
		kf.add_theme_constant_override("h_separation", 6)
		kf.add_theme_constant_override("v_separation", 6)
		for it in G.KNITS:
			var k: String = it[0]
			var slot: String = it[3]
			if slot == "hat" or not knits.has(k): continue
			var on: bool = (S.wear.get(slot, "") == k) if slot == "charm" else bool(S.wear.get(slot, false))
			var b := btn(String(it[1]) + (" · on" if on else ""), "ghost", func():
				if slot == "charm": S.wear.charm = "" if S.wear.get("charm", "") == k else k
				else: S.wear[slot] = not bool(S.wear.get(slot, false))
				G.sfx.play("click")
				G.robot.AN.happy = 1.2
				G.main.save()
				render_menu())
			b.tooltip_text = String(it[2])
			if on:
				b.add_theme_stylebox_override("normal", sbox(Color(42 / 255.0, 163 / 255.0, 230 / 255.0, .12), 10, C_SEA, 1, Vector4(13, 9, 13, 9)))
				b.add_theme_color_override("font_color", Color.WHITE)
			kf.add_child(b)
		left.add_child(kf)
	for n in _wear_list("Trail", G.TRAILS, S.trails, S.trail, func(k, cost):
		if not S.trails.has(k):
			if not _pay(cost): return
			S.trails.append(k)
			G.sfx.play("buy")
		else: G.sfx.play("click")
		S.trail = k
		G.main.save()
		render_menu()): left.add_child(n)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	right.add_child(h3("Face"))
	right.add_child(intro_p("How he looks when he's just standing around."))
	var fg := GridContainer.new()
	fg.columns = 4
	fg.add_theme_constant_override("h_separation", 8)
	fg.add_theme_constant_override("v_separation", 8)
	for fc in G.FACES:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(104, 84)
		var on: bool = S.look.face == fc[0]
		var st := sbox(Color(42 / 255.0, 163 / 255.0, 230 / 255.0, .12) if on else Color(1, 1, 1, .04), 12, C_SEA if on else Color(0, 0, 0, 0), 2)
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, st)
		var face := Face.new()
		face.size = Vector2(256, 148)
		face.scale = Vector2(.36, .36)
		face.position = Vector2(6, 6)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.setup("idle", false, 0, fc[0], Color(S.look.eye))
		b.add_child(face)
		var l := lbl(fc[1], 13, C_INK, F.inter600)
		l.position = Vector2(0, 60)
		l.size = Vector2(104, 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
		var k: String = fc[0]
		b.pressed.connect(func(): S.look.face = k; G.sfx.play("click"); G.main.save(); render_menu())
		fg.add_child(b)
	right.add_child(fg)

func _pause_body(body: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	row.add_child(btn("Resume", "go", func(): toggle_pause()))
	row.add_child(btn("Save game", "sea", func():
		G.main.save()
		G.sfx.play("click")
		G.say("Game saved.", 2)))
	row.add_child(btn("Main menu", "ghost", func(): G.main.to_title()))
	row.add_child(btn("Save and quit", "ghost", func():
		G.main.save()
		get_tree().quit()))
	body.add_child(h3("Settings"))
	_tab_settings(body)
	body.add_child(h3("Lakes, secrets and the depot"))
	var S: Dictionary = G.S
	var si2 := G.stage_idx()
	var tcn := G.trapped_count()
	body.add_child(intro_p("Depot: %s · %d%% full. %d trapped lake%s. %d of %d secrets found." % [G.STAGES[si2][1], floori(clampf(S.D / G.STAGES[si2][0], 0, 1) * 100), tcn, "" if tcn == 1 else "s", S.found.size(), G.depot.secrets.size()]))

func _tab_settings(body: VBoxContainer) -> void:
	var S: Dictionary = G.S
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	body.add_child(h)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	_display_settings(left)
	left.add_child(h3("Audio"))
	for v in [["master", "Master"], ["music", "Music"], ["sfx", "Sound effects"]]:
		var row := HBoxContainer.new()
		var l := lbl(v[1], 15)
		l.custom_minimum_size.x = 120
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0; sl.max_value = 100; sl.value = roundf(S.vol[v[0]] * 100)
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.custom_minimum_size.y = 30
		var val := lbl(str(int(sl.value)), 15)
		val.custom_minimum_size.x = 48
		var k: String = v[0]
		sl.value_changed.connect(func(x): S.vol[k] = x / 100.0; val.text = str(int(x)); G.sfx.apply_vol())
		sl.drag_ended.connect(func(_c): G.main.save())
		row.add_child(sl)
		row.add_child(val)
		left.add_child(row)
	left.add_child(_check("Music on", S.music, func(on): S.music = on; G.sfx.apply_vol(); G.main.save()))
	left.add_child(_check("Sound effects on", S.sfx, func(on): S.sfx = on; G.sfx.apply_vol(); G.main.save()))
	# what the sound system is doing (for testers: "Dummy" means the computer's audio didn't start)
	var adl := lbl(G.sfx.audio_status(), 12, C_MUT, null, true)
	left.add_child(adl)
	var rsb := btn("Restart sound", "ghost", func(): G.sfx.restart_output(); adl.text = G.sfx.audio_status())
	rsb.custom_minimum_size.y = 34
	left.add_child(rsb)
	left.add_child(h3("Songs"))
	left.add_child(lbl("Or walk up to the radio at the Salt Shack and press E.", 13, Color("bcd6ea")))
	for i in G.sfx.SONGS.size():
		var s: Dictionary = G.sfx.SONGS[i]
		var ii = i
		if G.sfx.song_unlocked(i):
			var b := btn(String(s.n) + (" · playing" if S.song == i else ""), "ghost", func(): G.sfx.set_song(ii, false); G.main.save(); render_menu())
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if S.song == i:
				b.add_theme_stylebox_override("normal", sbox(Color(42 / 255.0, 163 / 255.0, 230 / 255.0, .12), 10, C_SEA, 1, Vector4(13, 9, 13, 9)))
				b.add_theme_color_override("font_color", Color.WHITE)
			left.add_child(b)
		else:
			var b := btn("Locked · " + G.sfx.unlock_hint(i), "ghost")
			b.disabled = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			left.add_child(b)
	left.add_child(h3("Camera & graphics"))
	left.add_child(_check("Camera turns to follow you", S.autoCam, func(on): S.autoCam = on; G.main.save()))
	left.add_child(_check("Show the project card (work orders, what to buy next)", S.get("showProject", true), func(on): S.showProject = on; G.main.save()))
	left.add_child(_check("Classic opening balance (the slower start from before the expedition update)", S.get("profile", "expedition") == "classic", func(on):
		S.profile = "classic" if on else "expedition"
		G.apply_profile(S.profile)
		G.spill_excess()
		G.robot.build_tools()
		G.main.save()))
	left.add_child(_check("Reduced motion (no camera shake, swoops or speed zoom)", S.get("reduceMotion", false), func(on): S.reduceMotion = on; G.main.save()))
	left.add_child(_check("Shadows (turn off if it stutters)", S.shadows, func(on): S.shadows = on; G.world.set_shadows(on); G.main.save()))
	left.add_child(h3("Save"))
	left.add_child(lbl("Progress saves automatically. Machines keep working for up to 2 hours while you're away.", 13, Color("bcd6ea"), F.inter400, true))
	var rb := btn("Reset progress", "ghost")
	rb.visible = not settings_title
	rb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rb.pressed.connect(func():
		var now := Time.get_ticks_msec() / 1000.0
		if now - reset_arm < 3:
			G.main.new_world()
			toggle_menu(false)
			say("Fresh start. The trash is back, all of it." if G.clean else "Fresh start. The oceans are back.")
		else:
			reset_arm = now
			rb.text = "Click again to reset")
	left.add_child(rb)
	var other := "drain" if G.clean else "clean"
	if not settings_title and (other == "drain" or G.clean_unlocked()): # (Clean the Earth opens once Drain the Earth is finished)
		var sw := btn("Play Drain the Earth instead" if G.clean else "Play Clean the Earth instead", "ghost")
		sw.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sw.pressed.connect(func(): G.main.restart_into(other, "play" if G.has_save(other) else "new"))
		left.add_child(sw)
		left.add_child(lbl("Each game keeps its own save. Switching saves this one and restarts the game into the other" + (" (your world there is waiting)." if G.has_save(other) else ", starting a new world."), 12, Color("8fb3c8"), F.inter400, true))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	right.add_child(h3("Controls"))
	right.add_child(keys_grid([["W A S D", "Move"], ["Shift", "Sprint (on land and in water)"], ["Space", "Jump · again in the air to double-jump · swim up"], ["Space, then hold Space", "Fly with the Heli-brella (once you own it)"], ["E in the air", "Dive (belly-slide on landing)"], ["Walk into a cliff", "Climb · Space wall-jumps"], ["C", "Crouch · swim down in water"], ["Hold E", "Pump water · pour at the depot · radio"], ["F", "Field pump"], ["Q", "Pocket Portal"], ["R", "Aqua Jet (under water)"], ["T", "Treasure Sonar ping"], ["E at a tower · G", "Zip down · winch back up"], ["E at the boat · B", "Drive the Speed Boat · call it over"], ["N", "Pin a Field Notebook entry"], ["Tab", "Workshop"], ["Esc", "Pause · settings · save · quit"], ["M", "Music on/off"], ["Drag  Scroll", "Camera"]]))

## Settings → Display (display.gd): window or fullscreen, window size, 3D render resolution, UI scale, VSync
func _display_settings(left: VBoxContainer) -> void:
	left.add_child(h3("Display"))
	var D: Dictionary = Display.s
	var modes: Array = Display.MODES.map(func(m): return m[1])
	var mi := 0
	for i in Display.MODES.size():
		if Display.MODES[i][0] == D.mode: mi = i
	left.add_child(_option("Display mode", modes, mi, func(i):
		D.mode = Display.MODES[i][0]
		_display_changed()))
	var sz: Array = Display.sizes()
	var si := sz.size() - 1 # (a saved size too big for this screen shows as the biggest that fits)
	for i in sz.size():
		if sz[i] == D.size: si = i
	var size_row := _option("Window size", sz.map(func(z): return Display.size_text(z)), si, func(i):
		D.size = sz[i]
		_display_changed())
	size_row.get_child(1).disabled = D.mode != "windowed"
	size_row.tooltip_text = "" if D.mode == "windowed" else "Fullscreen always uses your screen's own resolution: lower the 3D render resolution instead."
	left.add_child(size_row)
	var s3: Array = Display.SCALES_3D.map(func(x): return "%d%%%s" % [roundi(x * 100), " (sharpest)" if x >= .99 else (" (fastest)" if x <= .5 else "")])
	left.add_child(_option("3D render resolution", s3, maxi(0, Display.SCALES_3D.find(float(D.scale3d))), func(i):
		D.scale3d = Display.SCALES_3D[i]
		_display_changed()))
	var us: Array = Display.UI_SCALES.map(func(x): return "Automatic" if x <= 0 else "%d%%" % roundi(x * 100))
	left.add_child(_option("UI scale", us, maxi(0, Display.UI_SCALES.find(float(D.ui))), func(i):
		D.ui = Display.UI_SCALES[i]
		_display_changed()))
	left.add_child(_check("VSync (smooth, no tearing; off can raise the frame rate)", D.vsync, func(on):
		D.vsync = on
		_display_changed()))
	left.add_child(lbl("UI scale now: %d%% (it stops growing once the menus would run out of room). Lower the 3D render resolution if it stutters: the picture is upscaled, and the menus stay sharp." % roundi(Display.ui_now(get_tree()) * 100), 12, Color("8fb3c8"), F.inter400, true))

func _display_changed() -> void:
	Display.save_cfg()
	Display.apply(get_tree())
	await get_tree().process_frame
	if G.state == "menu" and title_view == "settings": show_title("settings")
	elif G.menu_open: render_menu()

func _option(text: String, items: Array, sel: int, cb: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := lbl(text, 15)
	l.custom_minimum_size.x = 170
	row.add_child(l)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.add_theme_font_size_override("font_size", 15)
	o.add_theme_font_override("font", F.inter600)
	for st in ["normal", "hover", "pressed", "disabled"]: o.add_theme_stylebox_override(st, sbox(Color(1, 1, 1, .08 if st == "hover" else .04), 10, Color(1, 1, 1, .2), 1, Vector4(12, 7, 12, 7)))
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: o.add_theme_color_override(fc, C_INK)
	o.add_theme_color_override("font_disabled_color", C_MUT)
	for it in items: o.add_item(String(it))
	if sel >= 0: o.select(sel)
	else: o.select(-1)
	o.item_selected.connect(func(i): G.sfx.play("click"); cb.call(i))
	row.add_child(o)
	return row

func _check(text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_size_override("font_size", 15)
	c.add_theme_color_override("font_color", C_INK)
	c.add_theme_color_override("font_hover_color", Color.WHITE)
	c.add_theme_color_override("font_pressed_color", C_INK)
	c.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	c.toggled.connect(cb)
	return c

func keys_grid(rows: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	for r in rows:
		var kb := PanelContainer.new()
		kb.add_theme_stylebox_override("panel", sbox(Color("16344f"), 6, Color("2c5574"), 1, Vector4(7, 2, 7, 2)))
		kb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		kb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		kb.add_child(lbl(r[0], 13, C_INK, F.inter600))
		g.add_child(kb)
		var d := lbl(r[1], 15, C_INK, F.inter400, true)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(d)
	return g

func update_menu() -> void:
	if not G.menu_open: return
	if _sig() != menu_sig:
		render_menu()
		return
	var S: Dictionary = G.S
	m_coins.text = G.RD + G.money(S.coins)
	if G.clean: m_inc.text = "+%s%s/min from your cleanup crew" % [G.RD, G.money(G.clean.world.crew_pay_min if G.clean.world else 0.0)]
	else: m_inc.text = "+%s%s/s · %s/s from machines" % [G.RD, G.money(G.auto_rate() * G.coin_mult()), G.vol(G.auto_rate())]
	for b in buy_buttons:
		if is_instance_valid(b):
			if b.has_meta("gems"): b.disabled = S.gems < int(b.get_meta("gems"))
			else: b.disabled = S.coins < float(b.get_meta("cost"))
	for b in side_buttons:
		if is_instance_valid(b): b.set_can(S.coins >= b.min_cost)

# ---------------------------------------------------------------- purchases
func _done_buy() -> void:
	var pb: Dictionary = G.S.get("pinBuy", {})
	if not pb.is_empty(): # bought the thing you were saving for? unpin it
		var still := false
		for it in _rec_items():
			if String(it.n) == String(pb.n) and is_equal_approx(float(it.c), float(pb.c)): still = true
		if not still:
			G.S.pinBuy = {}
	G.sfx.play("buy")
	G.robot.AN.happy = 1.2
	G.main.save()
	render_menu()

func _pay(cost: float) -> bool:
	return G.spend(cost, String(G.S.get("tab", "workshop")))

func _equip(line: String, i: int) -> void:
	if line == "arm":
		G.S.arm = i
		G.S.subTab = "arm:" + str(i)
	else:
		G.S.tank = i
		G.S.subTab = "tank:" + str(i)
		G.spill_excess()
	G.main.save()
	render_menu()

func _buy_line(line: String, i: int, cost: float) -> void:
	if not _pay(cost): return
	if line == "arm":
		G.S.armMax = i; G.S.arm = i; G.S.subTab = "arm:" + str(i)
	else:
		G.S.tankMax = i; G.S.tank = i; G.S.subTab = "tank:" + str(i)
		G.spill_excess()
	_done_buy()

func _buy_jet() -> void:
	if not _pay(G.JETPACK_COST): return
	G.S.jet = 1
	G.player.fuel = G.j_fuel_max()
	say("Heli-brella! Jump, then press Space again and hold it to fly.", 5)
	_done_buy()

func _buy_part(line: String, i: int, k: String, cost: float) -> void:
	if not _pay(cost): return
	G.parts_of(line, i)[k] += 1
	_done_buy()

func _buy_auto(k: int, cost: float) -> void:
	if not Chapters.tier_open(k): return
	if not _pay(cost): return
	G.S.own[k] += 1
	G.depot.update_machines()
	_done_buy()

func _buy_auto_n_unused(k: int, n: int) -> void:
	if not Chapters.tier_open(k): return
	var total := 0.0
	for i in n: total += G.AUTO[k].c * pow(G.AUTO_GROWTH, G.S.own[k] + i)
	if not _pay(total): return
	G.S.own[k] += n
	G.depot.update_machines()
	_done_buy()


func _buy_fp(cost: float) -> void:
	if not _pay(cost): return
	G.S.fp += 1
	_done_buy()

func _buy_up(k: String, cost: float) -> void:
	for u in G.ROBOT_UP + G.DEPOT_UP + G.JET_UP + G.RANGE_UP + G.FUN_UP + G.BOAT_UP:
		if u.k == k and G.S[k] < u.max:
			if not _pay(cost): return
			G.S[k] += 1
			if k == "petCrab": G.S.pet = "crab"
			if k == "petSlug": G.S.pet = "slug"
			if k.begins_with("boat") and G.boat: G.boat.refit()
	_done_buy()

# ---------------------------------------------------------------- intro + ending
func _overlay(kick: String, title: String, paras: Array, keys: Array, after: String, button: String, cb: Callable) -> VBoxContainer:
	for c in ov.get_children(): c.queue_free()
	ov.visible = true
	var bg := ColorRect.new()
	bg.color = Color(3 / 255.0, 12 / 255.0, 22 / 255.0, .6)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ov.add_child(sc)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cc.custom_minimum_size = root.get_viewport_rect().size
	sc.add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(C_PANEL, 18, Color(120 / 255.0, 200 / 255.0, 1, .25), 1, Vector4(32, 30, 32, 30)))
	p.custom_minimum_size.x = 660
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size.x = 596
	p.add_child(v)
	v.add_child(lbl(kick, 14, C_SEA, F.inter600))
	v.add_child(lbl(title, 52, C_SAND, F.baloo800))
	for t in paras: v.add_child(lbl(t, 16, Color("bcd6ea"), F.inter400, true))
	if keys.size(): v.add_child(keys_grid(keys))
	if after != "": v.add_child(lbl(after, 16, Color("bcd6ea"), F.inter400, true))
	var b := btn(button, "go", cb)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(b)
	return v

## Uncle Bolt's offer: two upgrades, pick one, free
func uncle_dialog(opts: Array, cb: Callable) -> void:
	G.menu_open = true
	for c in ov.get_children(): c.queue_free()
	ov.visible = true
	var bg := ColorRect.new()
	bg.color = Color(3 / 255.0, 12 / 255.0, 22 / 255.0, .55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sbox(C_PANEL, 18, Color(1, .83, .4, .45), 2, Vector4(30, 26, 30, 26)))
	p.custom_minimum_size.x = 640
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(lbl("Your rich robot uncle", 14, C_SEA, F.inter600))
	v.add_child(lbl("Uncle Bolt", 46, C_SAND, F.baloo800))
	v.add_child(lbl("\"Kiddo! Look at you, draining the whole planet. Your old uncle's so proud he could rust. Tell you what: pick one of these, it's on me. Don't tell your mother.\"", 16, Color("bcd6ea"), F.inter400, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	for o in opts:
		var c := card(String(o.n), String(o.d), {"eff": "Worth " + G.RD + G.money(o.cost), "btn": btn("This one!", "go", func():
			hide_overlay()
			G.menu_open = false
			cb.call(o)), "cls": "hi"})
		row.add_child(c)
	var no := btn("No thanks, Uncle Bolt", "ghost", func():
		hide_overlay()
		G.menu_open = false
		cb.call(null))
	no.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(no)

func hide_overlay() -> void:
	ov.visible = false
	for c in ov.get_children(): c.queue_free()

# ---------------------------------------------------------------- the title menu
## What you see when the game starts: New Game, Load Game, Settings, Quit, over the island (the camera
## slowly circles the robot). New Game picks the game: Drain the Earth (recommended), or Clean the
## Earth once you've finished draining it. Load Game lists each game's save. (main.gd: play_save,
## new_game, to_title, quit_game)
var title_view := ""
var settings_title := false # (the settings panel opened from the title: no reset or game-switch buttons)
func show_title(view := "") -> void:
	title_view = view
	for c in ov.get_children(): c.queue_free()
	ov.visible = true
	var bg := ColorRect.new()
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/ui_grad.gdshader")
	gm.set_shader_parameter("a", Color(3 / 255.0, 12 / 255.0, 22 / 255.0, .9)) # (dark behind the menu, the island showing on the right)
	gm.set_shader_parameter("b", Color(3 / 255.0, 12 / 255.0, 22 / 255.0, .3))
	bg.material = gm
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right"]: m.add_theme_constant_override(k, 72)
	for k in ["margin_top", "margin_bottom"]: m.add_theme_constant_override(k, 56)
	ov.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 48)
	m.add_child(h)
	# the left column: the name, and the four buttons
	var lcol := VBoxContainer.new()
	lcol.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(lcol)
	var lw := _brass_window(lcol, Vector4(34, 30, 34, 28))
	var left: VBoxContainer = lw[1]
	left.custom_minimum_size.x = 330
	left.add_child(lbl("A public works project", 15, C_SEA, F.inter600))
	var t := lbl("Drain\nthe Earth", 76, C_SAND, F.baloo800)
	t.add_theme_constant_override("line_spacing", -44)
	t.add_theme_constant_override("outline_size", 14)
	t.add_theme_color_override("font_outline_color", Color(.02, .08, .16, .8))
	left.add_child(t)
	var tg := lbl("…and, once it's dry, Clean the Earth" if G.clean_unlocked() else "One small robot. 1.335 quintillion cubic meters of water.", 15, Color("bcd6ea"), F.inter400, true)
	tg.custom_minimum_size.x = 300
	left.add_child(tg)
	left.add_child(WaveRule.new())
	var any_save := G.has_save("drain") or G.has_save("clean")
	var items := [["New Game", "gold", "new"], ["Load Game", "sea", "load"], ["Settings", "ghost", "settings"], ["Quit", "ghost", "quit"]]
	for it in items:
		var key: String = it[2]
		var b := btn(String(it[0]), String(it[1]), func():
			if key == "quit": G.main.quit_game()
			else: show_title("" if title_view == key else key))
		b.custom_minimum_size = Vector2(320, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		if key == "load" and not any_save:
			b.disabled = true
			b.tooltip_text = "No saved games yet"
		if key == title_view: # (the open panel's button: outlined in sand, with light text)
			for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sbox(Color(1, 1, 1, .1), 10, C_SAND, 2, Vector4(13, 9, 13, 9)))
			for fc in ["font_color", "font_hover_color", "font_pressed_color"]: b.add_theme_color_override(fc, C_SAND)
		left.add_child(b)
	var foot := lbl("In the game, Esc opens the pause menu (and the way back here).", 12, C_MUT, F.inter400, true)
	left.add_child(foot)
	# the right: whichever panel's open
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(right)
	match view:
		"new": _title_new(right)
		"load": _title_load(right)
		"settings": _title_settings(right)
		_:
			if view.begins_with("confirm:"): _title_confirm(right, view.substr(8))

## a window like the Workshop's: deep-water panel, brass rim with corner brackets and rivets, and
## the heading on a riveted brass nameplate
func _brass_window(parent: Control, pad := Vector4(30, 26, 30, 26)) -> Array:
	var p := PanelContainer.new()
	var st := sbox(Color(C_PANEL, 1.0), 22, Color("b8893a"), 3, Vector4(3, 3, 3, 3))
	st.shadow_color = Color(0, .02, .06, .5)
	st.shadow_size = 22
	st.shadow_offset = Vector2(0, 8)
	p.add_theme_stylebox_override("panel", st)
	parent.add_child(p)
	var bg := ColorRect.new()
	var bgm := ShaderMaterial.new()
	bgm.shader = preload("res://shaders/ui_panel.gdshader")
	bg.material = bgm
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.resized.connect(func(): bgm.set_shader_parameter("size", bg.size))
	p.add_child(bg)
	var plate := Deco.new()
	plate.under = true
	p.add_child(plate)
	var mc := MarginContainer.new()
	for q in [["margin_left", pad.x], ["margin_top", pad.y], ["margin_right", pad.z], ["margin_bottom", pad.w]]: mc.add_theme_constant_override(q[0], int(q[1]))
	p.add_child(mc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	mc.add_child(v)
	p.add_child(Deco.new())
	return [p, v, plate]

func _title_panel(parent: Control, head: String, sub: String) -> VBoxContainer:
	var w := _brass_window(parent)
	(w[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v: VBoxContainer = w[1]
	var hl := VBoxContainer.new()
	hl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var t := lbl(head, 30, C_SAND, F.baloo800)
	t.add_theme_color_override("font_shadow_color", Color(0, .05, .1, .6))
	t.add_theme_constant_override("shadow_offset_y", 2)
	hl.add_child(t)
	v.add_child(hl)
	(w[2] as Deco).title = hl
	hl.resized.connect((w[2] as Deco).queue_redraw)
	var wr := WaveRule.new()
	v.add_child(wr)
	if sub != "": v.add_child(lbl(sub, 14, Color("bcd6ea"), F.inter400, true))
	return v

## a mode's picture, in a brass frame (greyed out, with a padlock, while it's locked)
func _mode_pic(m: String, h: float, locked := false) -> Control:
	var f := PanelContainer.new()
	f.add_theme_stylebox_override("panel", sbox(Color(0, 0, 0, .4), 12, Color("b8893a"), 2, Vector4(2, 2, 2, 2)))
	f.custom_minimum_size.y = h
	f.clip_contents = true
	var tr := TextureRect.new()
	tr.texture = load("res://assets/ui/mode_%s.jpg" % m)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked:
		var gm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nvoid fragment(){ vec4 c = texture(TEXTURE, UV); float g = dot(c.rgb, vec3(.3,.59,.11)); COLOR = vec4(vec3(g) * vec3(.55,.62,.72), c.a); }"
		gm.shader = sh
		tr.material = gm
	f.add_child(tr)
	f.draw.connect(func():
		for q in [Vector2(9, 9), Vector2(f.size.x - 9, 9), Vector2(9, f.size.y - 9), Vector2(f.size.x - 9, f.size.y - 9)]: Deco.rivet(f, q, .7))
	if locked:
		var cc := CenterContainer.new()
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_child(cc)
		var lk := lbl("Locked", 24, C_SAND, F.baloo800)
		lk.add_theme_constant_override("outline_size", 10)
		lk.add_theme_color_override("font_outline_color", Color(.02, .08, .16, .9))
		cc.add_child(lk)
	return f

const MODES := {
	"drain": ["Drain the Earth", "Empty the oceans. All of them: by hand to start with, then by machine. Every liter of the 1.335 quintillion counts, and everything is to scale, down to the bottom of the trench."],
	"clean": ["Clean the Earth", "The sea is choked with trash, from the beach to the bottom of the trench. Pick it up, recycle it, and watch the ocean come back to life. A separate world with its own save."]}

func _title_new(parent: Control) -> void:
	var v := _title_panel(parent, "New Game", "Which job? Each game keeps its own save.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	v.add_child(row)
	for m in ["drain", "clean"]:
		var mm: String = m
		var locked: bool = m == "clean" and not G.clean_unlocked()
		var c := card_panel(C_CARD, 14, Vector4(14, 14, 14, 14))
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = 1.0
		if m == "drain": # (the recommended one: a gold rim)
			var st := sbox(C_CARD, 16, Color(C_GOLD, .7), 2, Vector4(14, 14, 14, 14))
			c.add_theme_stylebox_override("panel", st)
		row.add_child(c)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		c.add_child(cv)
		cv.add_child(_mode_pic(m, 190, locked))
		var hr := HBoxContainer.new()
		cv.add_child(hr)
		var nm := lbl(MODES[m][0], 24, C_SAND if not locked else C_MUT, F.baloo800)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hr.add_child(nm)
		var tag := lbl("★ Recommended" if m == "drain" else ("Unlocked" if not locked else "Locked"), 13, C_GOLD if m == "drain" else C_LBL, F.inter600)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hr.add_child(tag)
		var d := lbl(MODES[m][1], 14, Color("bcd6ea") if not locked else C_MUT, F.inter400, true)
		d.custom_minimum_size.x = 240
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cv.add_child(d)
		var b: Button
		if locked:
			b = btn("Finish Drain the Earth to unlock", "ghost")
			b.disabled = true
		else:
			b = btn("Start here" if m == "drain" else "Start", "go", func():
				if G.has_save(mm): show_title("confirm:" + mm)
				else: G.main.new_game(mm))
		b.custom_minimum_size.y = 48
		cv.add_child(b)

func _title_confirm(parent: Control, m: String) -> void:
	var info := G.save_info(m)
	var v := _title_panel(parent, "Start over?", "You already have a %s world: %s. A new game replaces it, and that can't be undone." % [MODES[m][0], _save_line(m, info)])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var go := btn("Start a new world", "go", func(): G.main.new_game(m))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	var keep := btn("Keep playing it instead", "sea", func(): G.main.play_save(m))
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(keep)
	var back := btn("Back", "ghost", func(): show_title("new"))
	row.add_child(back)

static func _ago(t: float) -> String:
	if t <= 0: return ""
	var d := Time.get_unix_time_from_system() - t
	if d < 120: return "just now"
	if d < 3600: return "%d minutes ago" % floori(d / 60)
	if d < 86400: return "%d hour%s ago" % [floori(d / 3600), "" if floori(d / 3600) == 1 else "s"]
	return "%d day%s ago" % [floori(d / 86400), "" if floori(d / 86400) == 1 else "s"]

func _save_line(m: String, info: Dictionary) -> String:
	var hh := floori(float(info.get("played", 0.0)) / 3600)
	var mi := floori(fmod(float(info.get("played", 0.0)), 3600) / 60)
	var bits: Array = ["%dh %dm played" % [hh, mi]]
	if m == "drain": bits.append("depot: " + String(info.get("stage", "")))
	else: bits.append("%s recycled" % Clean.kg_txt(float(info.get("kg", 0.0))))
	if info.get("won", false): bits.append("finished!")
	var ago := _ago(float(info.get("saved", 0.0)))
	if ago != "": bits.append("last played " + ago)
	return " · ".join(bits)

func _title_load(parent: Control) -> void:
	var v := _title_panel(parent, "Load Game", "")
	var n := 0
	for m in ["drain", "clean"]:
		var info := G.save_info(m)
		if info.is_empty(): continue
		n += 1
		var mm: String = m
		var c := card_panel(C_CARD, 14, Vector4(12, 12, 16, 12))
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(c)
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 16)
		c.add_child(hr)
		var pic := _mode_pic(m, 96)
		pic.custom_minimum_size.x = 170
		hr.add_child(pic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		hr.add_child(tv)
		tv.add_child(lbl(MODES[m][0], 22, C_SAND, F.baloo800))
		tv.add_child(lbl(_save_line(m, info), 13, Color("bcd6ea"), F.inter400, true))
		var go := btn("Continue", "go", func(): G.main.play_save(mm))
		go.custom_minimum_size = Vector2(150, 48)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hr.add_child(go)
	if n == 0:
		v.add_child(intro_p("No saved games yet."))
		v.add_child(btn("New Game", "gold", func(): show_title("new")))

func _title_settings(parent: Control) -> void:
	var v := _title_panel(parent, "Settings", "")
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = minf(560.0, root.get_viewport_rect().size.y - 260)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	sc.add_child(body)
	settings_title = true
	_tab_settings(body)
	settings_title = false

## the intro for the game you're starting (Power on starts it)
func intro_for_mode() -> void:
	if G.clean:
		_overlay("A public works project", "Clean the Earth", [
			"The ocean is a mess. Bottles and bags, cigarette butts and crisp packets, tyres, lost fishing nets, rusting drums: from the beach all the way down to the bottom of the trench. Somebody has to pick it up. You are a small robot.",
			"There's a tank on your back. Walk or swim over a piece of trash and it goes in, by weight. Carry it back to the depot and tip it in: it's recycled, and you're paid in Robo-Dollars. Some things are too heavy until you've got a bigger tank.",
			"Every zone of the sea gets healthier as you clean it: the water clears, the coral gets its colour back, and the fish return. The trash is real, the weights are real, and so are the facts you'll pick up along the way."],
			[["W A S D", "Walk and swim"], ["Walk over trash", "Pick it up"], ["E at the depot", "Recycle what you're carrying"], ["Walk into a cliff", "Climb it"], ["Shift", "Sprint"], ["Space, Space", "Jump, then dive onto your belly"], ["Tab", "Workshop: upgrades, customizing, settings"], ["Drag / Scroll", "Turn and zoom the camera"]],
			"There's a fixed amount of trash in each zone. Clean one and it stays clean.",
			"Power on", func(): G.main.start_game())
		return
	_overlay("A public works project", "Drain the Earth", [
		"There are 1.335 quintillion cubic meters of water in Earth's oceans. That's 1,335,000,000,000,000,000,000 liters. Somebody has to get rid of it. You are a small robot.",
		"Your right hand is a little scoop, and there's a water bottle on your back. Dunk your hand in at the shore a few times to fill it, carry it up the boardwalk and pour it into the depot to earn Robo-Dollars. Right now the depot is a water bottle too. It gets bigger every time you fill it.",
		"Everything is to scale: the deepest trench is really 10,935 meters down. Cliffs can be climbed, and there's a flying umbrella in the Workshop."],
		[["W A S D", "Walk and swim"], ["E", "Dunk your hand in the water (hold E to pump, once you have a pump) · at the depot, pour it in"], ["Walk into a cliff", "Climb it"], ["Shift", "Sprint"], ["Space, Space", "Jump, then dive onto your belly"], ["Tab", "Workshop: upgrades, customizing, settings"], ["Drag / Scroll", "Turn and zoom the camera"]],
		"Your machines pump from the open ocean. When it drops below a ridge, the water behind it is cut off into a lake, and that's on you.",
		"Power on", func(): G.main.start_game())

## the credits roll (with the ending theme still playing), then the ending card
const CREDITS := [
	["title", "Drain the Earth"],
	["head", "A game by"], ["name", "Cody"],
	["head", "Built with"], ["name", "Claude, by Anthropic"],
	["head", "Engine"], ["name", "Godot 4.7"],
	["head", "Models"], ["name", "Made in Blender"],
	["head", "Music"], ["name", "Ten radio songs and \"Off to the Stars\""], ["small", "played on GeneralUser GS by S. Christian Collins"],
	["head", "Fonts"], ["name", "Baloo 2 by Ek Type · Inter by Rasmus Andersson"],
	["gap", ""],
	["head", "Starring"], ["name", "Your Robot as himself"],
	["head", "With"], ["name", "Uncle Bolt as your rich uncle"], ["name", "Granny Gears, knitwear"], ["name", "Professor Sprocket, science"],
	["name", "DJ Woofer, the party"], ["name", "Postbot, deliveries"], ["name", "Clawdia & Slimothy, moral support"],
	["name", "The Interns, unpaid"],
	["gap", ""],
	["head", "Water removed"], ["name", "All of it"],
	["head", "Legal"], ["name", "Every country on Earth (lawsuits pending)"],
	["small", "No fish were harmed. They're fine. They're in the depot."],
	["gap", ""],
	["title", "Thanks for playing!"],
]
const CREDITS_CLEAN := [
	["title", "Clean the Earth"],
	["head", "A game by"], ["name", "Cody"],
	["head", "Built with"], ["name", "Claude, by Anthropic"],
	["head", "Engine"], ["name", "Godot 4.7"],
	["head", "Models"], ["name", "Made in Blender"],
	["head", "Fonts"], ["name", "Baloo 2 by Ek Type · Inter by Rasmus Andersson"],
	["gap", ""],
	["head", "Starring"], ["name", "Your Robot as himself"],
	["head", "With"], ["name", "The Beach Rakes, Skimmers, Divers, Crawlers, Subs, ROVs and Landers"], ["name", "Every sea turtle you cut free"], ["name", "Everybody back on the beach"],
	["gap", ""],
	["head", "The facts came from"], ["small", "Ocean Conservancy · NOAA Marine Debris Program · Pew Charitable Trusts & SYSTEMIQ · Geyer, Jambeck & Law · Wilcox, Van Sebille & Hardesty · Lamb et al. · Lebreton et al. · Chiba et al. · Richardson et al. · Schuyler et al. · the IAEA · Michel et al. · the IUCN"],
	["head", "Trash removed"], ["name", "All of it"],
	["small", "In the game, anyway."],
	["gap", ""],
	["title", "Thanks for playing!"],
]
var credits_done := false
## the ending: the credits roll (with the theme) and then the ending card; loading a finished game skips to the card
func show_ending(roll := true) -> void:
	if not roll:
		credits_done = true
		_ending_card()
		return
	credits_done = false
	for c in ov.get_children(): c.queue_free()
	ov.visible = true
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(bg)
	create_tween().tween_property(bg, "color:a", .45 if G.clean else .72, 2.5) # dim the view (of space, or the beach), don't hide it
	var vp := root.get_viewport_rect().size
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.custom_minimum_size.x = 720
	v.position = Vector2((vp.x - 720) / 2, vp.y)
	ov.add_child(v)
	for e in (CREDITS_CLEAN if G.clean else CREDITS):
		var l: Label
		match e[0]:
			"title": l = lbl(e[1], 56, C_SAND, F.baloo800)
			"head": l = lbl(e[1], 15, C_SEA, F.inter600); l.custom_minimum_size.y = 34; l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			"name": l = lbl(e[1], 24, C_INK, F.baloo800)
			"small": l = lbl(e[1], 15, C_MUT, F.inter400, true)
			_: l = lbl("", 10, C_MUT, F.inter400); l.custom_minimum_size.y = 60
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var skip := btn("Skip", "ghost", func(): _credits_end())
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position = vp - Vector2(140, 70)
	ov.add_child(skip)
	await get_tree().process_frame
	if not is_instance_valid(v) or credits_done: return
	var tw := create_tween()
	tw.tween_property(v, "position:y", vp.y * .5 - v.size.y + 40, 48.0) # (it stops with "Thanks for playing!" in the middle)
	tw.tween_interval(3.0)
	tw.tween_callback(_credits_end)

func _credits_end() -> void:
	if credits_done: return
	credits_done = true
	_ending_card()

func _ending_card() -> void:
	var S: Dictionary = G.S
	if G.clean:
		var hc := floori(S.played / 3600)
		var mc := floori(fmod(S.played, 3600) / 60)
		var vc := _overlay("%dh %dm · %s recycled · %s pieces · %d turtles freed" % [hc, mc, Clean.kg_txt(float(S.get("cleanKg", 0.0))), G.fmt_int(int(S.get("cleanPcs", 0))), S.get("cleanFreed", []).size()], "The ocean is clean.", [
			"From the beach to the bottom of the trench, every zone is restored. The water's clear, the coral has its colour back, the fish have come home, and the beach is full of people again.",
			"It's a game, so it ends here. The real one doesn't: around 11 million tonnes of plastic still go into the sea every year. Less of it in the first place is the part we all get to help with."], [], "", "Keep enjoying the clean ocean", func(): G.sfx.ending_theme(false); G.state = "play"; hide_overlay())
		var again := btn("Start a new, filthy world", "ghost", func(): G.sfx.ending_theme(false); G.main.new_world(); G.state = "play"; hide_overlay())
		again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vc.add_child(again)
		return
	var hh := floori(S.played / 3600)
	var m := floori(fmod(S.played, 3600) / 60)
	var v := _overlay("%dh %dm · %d secrets · %d relics" % [hh, m, S.found.size(), S.get("relics", []).size()], "The Earth is dry.", [
		"At the bottom of the deepest trench, 10,935 meters down, there was a button. Under the button there was a hatch, and under the hatch there was a ride.",
		"Your robot is out there now, nose to the glass, off to explore the galaxy. Every country on Earth has filed a lawsuit. He has not checked his messages."], [], "", "Refill the oceans and start over", func(): G.sfx.ending_theme(false); G.main.new_world(); G.state = "play"; hide_overlay())
	var keep := btn("Keep exploring the dry Earth", "ghost", func(): G.sfx.ending_theme(false); G.state = "play"; hide_overlay())
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(keep)

# ---------------------------------------------------------------- small custom widgets
class SideButton extends Button:
	var min_cost := INF
	var dot: Panel
	func setup(ui, label: String, sub: String, on: bool, mc: float) -> void:
		min_cost = mc
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(210, 48 if sub != "" else 40)
		var st: StyleBoxFlat = UI.sbox(Color(42 / 255.0, 163 / 255.0, 230 / 255.0, .15) if on else Color(0, 0, 0, 0), 10, C_SEA if on else Color(0, 0, 0, 0), 1, Vector4(10, 8, 10, 8))
		var hv: StyleBoxFlat = st.duplicate()
		if not on: hv.bg_color = Color(1, 1, 1, .04)
		add_theme_stylebox_override("normal", st)
		add_theme_stylebox_override("hover", hv)
		add_theme_stylebox_override("pressed", st)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.position = Vector2(10, 6)
		v.size = Vector2(176, 36)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(ui.lbl(label, 15, C_INK, ui.F.inter700))
		if sub != "":
			var s: Label = ui.lbl(sub, 12, C_MUT, ui.F.inter600)
			s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			s.custom_minimum_size.x = 176
			v.add_child(s)
		add_child(v)
		dot = Panel.new()
		dot.add_theme_stylebox_override("panel", UI.sbox(C_GOLD, 4))
		dot.size = Vector2(8, 8)
		dot.position = Vector2(192, 14)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		add_child(dot)
	func set_can(c: bool) -> void: dot.visible = c

## the checklist's checkbox (or a diamond for an optional lead)
class TaskMark extends Control:
	var kind := "open"
	func _draw() -> void:
		var c := Vector2(8, 9)
		if kind == "lead":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]), Color("7fd8ff"))
			return
		var r := Rect2(1, 2, 14, 14)
		if kind == "done":
			draw_rect(r, Color("3fbf7f"))
			draw_polyline(PackedVector2Array([Vector2(4, 9), Vector2(7, 12.5), Vector2(12.5, 5.5)]), Color.WHITE, 2.2, true)
		else:
			draw_rect(r, Color(1, 1, 1, .06))
			draw_rect(r, Color("9fc0d8"), false, 1.6)

## a clickable star: filled when it's the one with the waypoint
class StarBtn extends Control:
	signal clicked
	var on := false
	var hover := false
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): hover = true; queue_redraw())
		mouse_exited.connect(func(): hover = false; queue_redraw())
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit()
			accept_event()
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2 + i * PI / 5
			var r := 9.0 if i % 2 == 0 else 3.8
			pts.append(Vector2(10, 10.5) + Vector2(cos(a), sin(a)) * r)
		if on: draw_colored_polygon(pts, Color("ffd23c"))
		else:
			pts.append(pts[0])
			draw_polyline(pts, Color("ffd23c") if hover else Color("6f8aa3"), 1.5, true)

## a crate under a striped parachute
class CrateIcon extends Control:
	func _draw() -> void:
		var pts := PackedVector2Array()
		for i in 17: pts.append(Vector2(17 + cos(PI + i / 16.0 * PI) * 15, 14 + sin(PI + i / 16.0 * PI) * 11))
		draw_colored_polygon(pts, Color.WHITE)
		for i in 4:
			var seg := PackedVector2Array([Vector2(17, 14)])
			for q in 5: seg.append(Vector2(17 + cos(PI + (i * 2 + q / 4.0) / 8.0 * PI) * 13, 14 + sin(PI + (i * 2 + q / 4.0) / 8.0 * PI) * 9.5))
			draw_colored_polygon(seg, Color("e8463c"))
		for xx in [4, 12, 22, 30]: draw_line(Vector2(xx, 14), Vector2(17 + (xx - 17) * .35, 25), Color.WHITE, 1.2, true)
		draw_rect(Rect2(10, 24, 14, 13), Color.WHITE)
		draw_rect(Rect2(11.5, 25.5, 11, 10), Color("b07a45"))
		draw_rect(Rect2(11.5, 28.5, 11, 1.6), Color("e8e2d2"))
		draw_rect(Rect2(11.5, 32.5, 11, 1.6), Color("e8e2d2"))

class DepotIcon extends Control:
	func _draw() -> void:
		draw_circle(Vector2(17, 17), 17, Color.WHITE)
		draw_circle(Vector2(17, 17), 15, C_SEA)
		var p := PackedVector2Array()
		for i in 25:
			var a := PI + i / 24.0 * PI
			p.append(Vector2(17 + cos(a) * 6 * -1, 23 + sin(a) * -6))
		p.append(Vector2(17, 9))
		draw_colored_polygon(p, Color.WHITE)

class AltMeter extends Control:
	var ui
	var bot: Label
	var sea: Label
	static func alt_px(m: float) -> float:
		var f := .03 * (1 - clampf(-m / 100, 0, 1)) if m <= 0 else .03 + sqrt(clampf(m / G.MAXD_M, 0, 1)) * .97
		return f * 260
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0, .03, .07, .25, .55, 1])
		g.colors = PackedColorArray([Color("a7d86a"), Color("e8c98d"), Color("47b6e8"), Color("1d6fb0"), Color("0d3a78"), Color("1a1236")])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		gt.width = 4
		gt.height = 256
		var tr := TextureRect.new()
		tr.texture = gt
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.position = Vector2(136, 0)
		tr.size = Vector2(14, 260)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
		for z in [[0.0, "+"]] + G.ZONES:
			var l: Label = ui.lbl(z[1], 10, Color(1, 1, 1, .45), ui.F.inter600)
			l.size = Vector2(114, 14)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			l.position = Vector2(0, (0.0 if z[1] == "+" else alt_px(z[0])) - 7)
			add_child(l)
		sea = ui.lbl("", 11, Color("7fd8ff"), ui.F.inter700)
		sea.size = Vector2(130, 16)
		sea.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(sea)
		bot = ui.lbl("", 12, Color("ffb070"), ui.F.inter700)
		bot.size = Vector2(130, 18)
		bot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(bot)

# ---------------------------------------------------------------- window dressing
## Brass and rivets for the windows. Over the rim (under = false): corner brackets, rivets down every
## edge. Under the content (under = true): a riveted brass nameplate behind the window's title.
class Deco extends Control:
	const BRASS := Color("c99a3c")
	const HI := Color("ffe39a")
	const DARK := Color("4a3410")
	var under := false
	var title: Control = null
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: queue_redraw()
	static func rivet(c: CanvasItem, p: Vector2, k := 1.0) -> void:
		c.draw_circle(p + Vector2(.6, .9) * k, 3.4 * k, Color(0, 0, 0, .35))
		c.draw_circle(p, 3.2 * k, DARK)
		c.draw_circle(p - Vector2(.3, .3) * k, 2.5 * k, BRASS)
		c.draw_circle(p - Vector2(1, 1) * k, .95 * k, HI)
	func _draw() -> void:
		var s := size
		if under:
			if title == null or not is_instance_valid(title): return
			var w := 0.0 # (as wide as the words, not the box they sit in)
			for ch in title.get_children():
				if ch is Label: w = maxf(w, (ch as Label).get_minimum_size().x)
			var r := Rect2(title.global_position - global_position, Vector2(minf(w, title.size.x), title.size.y)).grow_individual(16, 8, 22, 8)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(.09, .2, .26, .85)
			sb.set_corner_radius_all(12)
			sb.border_color = Color(BRASS, .7)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(0, 0, 0, .25)
			sb.shadow_size = 4
			sb.anti_aliasing = true
			draw_style_box(sb, r)
			draw_line(r.position + Vector2(14, 4), Vector2(r.end.x - 14, r.position.y + 4), Color(.6, .95, 1, .18), 1.5)
			for q in [Vector2(r.position.x + 8, r.position.y + r.size.y / 2), Vector2(r.end.x - 8, r.position.y + r.size.y / 2)]: rivet(self, q, .8)
			return
		# corner brackets: an L of brass with a bright inner edge
		for cx in [0, 1]:
			for cy in [0, 1]:
				var o := Vector2(9 if cx == 0 else s.x - 9, 9 if cy == 0 else s.y - 9)
				var dx := 34.0 if cx == 0 else -34.0
				var dy := 34.0 if cy == 0 else -34.0
				var pts := PackedVector2Array([o + Vector2(0, dy), o, o + Vector2(dx, 0)])
				draw_polyline(pts, DARK, 7.0, true)
				draw_polyline(pts, BRASS, 5.0, true)
				draw_polyline(PackedVector2Array([o + Vector2(0, dy * .9), o, o + Vector2(dx * .9, 0)]), Color(HI, .55), 1.4, true)
				rivet(self, o + Vector2(dx * .38, dy * .38), .9)
		# rivets down every edge
		var step := 96.0
		var x := 70.0
		while x < s.x - 60:
			rivet(self, Vector2(x, 8), .8)
			rivet(self, Vector2(x, s.y - 8), .8)
			x += step
		var y := 70.0
		while y < s.y - 60:
			rivet(self, Vector2(8, y), .8)
			rivet(self, Vector2(s.x - 8, y), .8)
			y += step

## Under the tabs: a teal wave with bubbles strung along it, instead of a plain line.
class WaveRule extends Control:
	func _init() -> void:
		custom_minimum_size.y = 12
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED: queue_redraw()
	func _draw() -> void:
		var w := size.x
		var pts := PackedVector2Array()
		var x := 14.0
		while x <= w - 14:
			pts.append(Vector2(x, 6 + sin(x * .045) * 2.5))
			x += 4.0
		if pts.size() > 1:
			draw_polyline(pts, Color(.45, .9, 1, .35), 1.6, true)
		var k := 0
		x = 40.0
		while x < w - 30:
			var r := 2.0 + (k % 3) * .8
			draw_arc(Vector2(x, 6 + sin(x * .045) * 2.5 - 7 - (k % 2) * 3), r, 0, TAU, 12, Color(.6, .95, 1, .3), 1.0, true)
			x += 130.0 + (k % 4) * 23
			k += 1
