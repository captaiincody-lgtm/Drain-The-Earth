extends Node3D
## Boot, input, the camera, and the frame loop that ties every system together.

var world: World
var props: Props
var depot: Depot
var life: Life
var fx: Fx
var robot: Robot
var audio: Audio
var ui: UI
var fun: Fun
var drops: Drops
var events: Events
var P = Player.new()
var cam: Camera3D

var yaw := 0.0
var pitch := .38
var dist := 12.0
var cam_dist := 12.0
var first_person := false
var look_ahead := Vector2.ZERO
var swoop_t := 0.0
var swoop_c := Vector3.ZERO
var swoop_r := 10.0
const SWOOP := 4.5
## a quick camera swoop around something new (the depot when it upgrades)
## (never in the middle of a jump, a climb, a flight or a ride: it waits until you're on your feet,
## and it's skipped entirely with Reduced motion on)
var swoop_wait := 0.0
var swoop_pend := []
func swoop(center: Vector3, r: float) -> void:
	if G.S.get("reduceMotion", false): return
	if not (P.onG or P.swim) or P.climb or P.jetting or P.ride != null or P.slide or P.dive:
		swoop_pend = [center, r]
		swoop_wait = 6.0
		return
	swoop_t = SWOOP
	swoop_c = center
	swoop_r = r
var cam_roll := 0.0
var prev_face := 0.0
var dragging := false
var last_drag := -9.0
var cam_tgt := Vector3.ZERO
var t_lake := 0.0
var t_mach := 0.0
var t_hud := 0.0
var t_save := 0.0
var shots: Array = [] # [time, path] for automated screenshots (--shot=path)

func _ready() -> void:
	G.main = self
	var t0 := Time.get_ticks_msec()
	Display.load_cfg() # (the screen settings: this computer's, not the save's)
	Display.apply(get_tree())
	get_tree().root.size_changed.connect(func(): Display.apply_ui(get_tree()))
	G.load_world()
	G.S = G.fresh()
	G.reset_lakes()
	G.models = Models.new()
	world = World.new()
	G.world = world
	add_child(world)
	# the hand-built world: shack, torches, palms, boulders, landmarks, clouds...
	var gone := {} # boulders taken off the beach (their colliders go too)
	for n in G.models.D.world:
		if n.t == "im" and int(n.n) == 30: continue # the string of party lights between the torches: dropped (it read as stray dots)
		var node = G.models.build(n, G.keys)
		add_child(node)
		if n.t == "im" and int(n.n) == 2200 and node is MultiMeshInstance3D:
			_clear_beach(node, gone)
			node.multimesh.mesh = Assets.mesh("rock", false) # (the Blender boulder; tinted per rock as before)
		if n.t == "im" and String(n.get("k", "")) == "boardwalk" and node is MultiMeshInstance3D:
			G.boardwalk = node
			node.multimesh.mesh = Assets.mesh("plank", false)
		if n.t == "im" and int(n.n) == 190 and node is MultiMeshInstance3D:
			node.multimesh.mesh = Assets.mesh("palm_trunk" if int(n.g) == 434 else "palm_fronds", false)
			_palm_material(node, int(n.mt))
		if n.t == "im" and int(n.n) == 570 and node is MultiMeshInstance3D: node.multimesh.mesh = Assets.mesh("coconut", false)
		if n.t == "m" and int(n.get("mt", -1)) == 67 and _near_torch(n.p): node.visible = false # (the old torch poles: the Blender torches replace them below)
	for c in G.models.D.colStatic:
		var k := Vector2i(floori(c.x), floori(c.z))
		var hit := false
		for ox in [-1, 0, 1]:
			for oz in [-1, 0, 1]:
				for o in gone.get(k + Vector2i(ox, oz), []):
					if Vector2(c.x, c.z).distance_to(o) < 1.0: hit = true
		if not hit: G.add_col(c, G.col_static)
	_sand_castles()
	_new_models()
	if G.keys.has("clouds"): G.keys.clouds.visible = false # the clouds are painted into the sky now
	props = Props.new()
	add_child(props)
	fx = Fx.new()
	add_child(fx)
	audio = Audio.new()
	add_child(audio)
	depot = Depot.new()
	add_child(depot)
	life = Life.new()
	add_child(life)
	robot = Robot.new()
	G.robot = robot
	add_child(robot)
	G.player = P
	fun = Fun.new()
	add_child(fun)
	drops = Drops.new()
	add_child(drops)
	events = Events.new()
	add_child(events)
	add_child(Beach.new())
	add_child(Sea.new())
	add_child(WorldLife.new())
	add_child(Finale.new())
	add_child(Rides.new())
	add_child(Boat.new())
	add_child(Relay.new())
	cam = Camera3D.new()
	cam.fov = 55
	cam.near = .5
	cam.far = 32000
	add_child(cam)
	ui = UI.new()
	add_child(ui)
	# the soft toon look: toon shading on every lit material (now and as things are added) and outlines
	Toon.tree(self)
	get_tree().node_added.connect(func(n): if n is GeometryInstance3D: _toon_later.call_deferred(n))
	robot.pop()
	G.load_mode()
	if G.is_clean(): _clean_on()
	_boot()
	print("ready in %d ms" % (Time.get_ticks_msec() - t0))
	_test_args()

## the big boulders: keep them under water, and only a rare one on the beach, so the beach is sandy
## palm trunks and fronds get a textured shader
func _palm_material(node: MultiMeshInstance3D, mt: int) -> void:
	var m: Dictionary = G.models.D.mats[mt]
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/palm.gdshader")
	sm.set_shader_parameter("albedo", Assets.PALETTE.frond if String(m.get("prog", "")).begins_with("sway:") else Assets.PALETTE.trunk)
	var prog: String = m.get("prog", "")
	sm.set_shader_parameter("mode", 1.0 if prog.begins_with("sway:") else 0.0)
	if prog.begins_with("sway:"):
		sm.set_shader_parameter("amt", float(prog.split(":")[1]))
		sm.set_shader_parameter("stiff", float(prog.split(":")[2]))
	if not prog.begins_with("sway:"): sm.next_pass = Toon.outline_mat(false) # outline the trunks
	node.material_override = sm

func _near_torch(p: Array) -> bool:
	for t in G.models.D.torches:
		if Vector2(float(p[0]) - float(t[0]), float(p[2]) - float(t[1])).length() < .3: return true
	return false

## the Blender-made shack and tiki torches, in place of the boxy ones (same footprint, same colliders)
func _new_models() -> void:
	if G.keys.has("hut"):
		var hut: Node3D = G.keys.hut
		var chs: Array = []
		for n in G.models.D.world:
			if String(n.get("k", "")) == "hut": chs = n.ch
		var kids := hut.get_children()
		for i in mini(kids.size(), chs.size()):
			var c: Dictionary = chs[i]
			# keep the sign and the radio; hide the old posts, counter, rafters and roof
			if kids[i] is MeshInstance3D and int(c.get("g", -1)) != 565: kids[i].visible = false
		var sh := Assets.instance("shack")
		hut.add_child(sh)
	for i in G.models.D.torches.size():
		var t: Array = G.models.D.torches[i]
		var fl: Node3D = G.keys.get("flame.%d" % i)
		if fl == null: continue
		var gy := G.ground_at(float(t[0]), float(t[1]))
		var tc := Assets.instance("torch")
		tc.position = Vector3(float(t[0]), gy - .1, float(t[1]))
		tc.scale = Vector3(1, maxf(.5, (fl.global_position.y - .25 - (gy - .1)) / 3.0), 1) # (the cup's rim meets the flame)
		tc.rotation.y = i * 1.3
		add_child(tc)

func _clear_beach(node: MultiMeshInstance3D, gone: Dictionary) -> void:
	var mm := node.multimesh
	var keep: Array = []
	for i in mm.instance_count:
		var xf := mm.get_instance_transform(i)
		var o := xf.origin
		if o.y > 0.0 and G.hash2(i, 77) > .04:
			var k := Vector2i(floori(o.x), floori(o.z))
			if not gone.has(k): gone[k] = []
			gone[k].append(Vector2(o.x, o.z))
		else:
			# (scattered on the old sea floor: sit each one down on this one, a little sunk in)
			if o.y < 0.0: xf.origin.y = G.ground_at(o.x, o.z) - .25 * xf.basis.get_scale().y
			keep.append([xf, mm.get_instance_color(i) if mm.use_colors else Color.WHITE])
	mm.instance_count = keep.size()
	for i in keep.size():
		mm.set_instance_transform(i, keep[i][0])
		if mm.use_colors: mm.set_instance_color(i, keep[i][1])

## a few sand castles along the beach
func _sand_castles() -> void:
	var placed := 0
	for i in 200:
		if placed >= 9: break
		var x := -260 + G.hash2(i, 5) * 520
		var z := G.EZ(6 + G.hash2(i, 9) * 26)
		var gy := G.ground_at(x, z)
		if gy < .6 or gy > 4 or G.slope_at(x, z) > .25 or Props.near_depot(x, z): continue
		var g := Node3D.new()
		g.position = Vector3(x, gy - .05, z)
		g.rotation.y = G.hash2(i, 3) * TAU
		g.scale = Vector3.ONE * (.8 + G.hash2(i, 4) * .6)
		add_child(g)
		g.add_child(Assets.instance("sand_castle")) # keep, towers, gate, shells and a flag (build_extras.py)
		G.add_col({"x": x, "z": z, "r": .8 * g.scale.x, "y0": gy, "top": gy + .9 * g.scale.x}, G.col_static)
		placed += 1

func _dbg(e: String):
	var ex := Expression.new()
	ex.parse(e, ["G", "events", "P"])
	return ex.execute([G, events, G.player], self)

func _toon_later(n: Node) -> void:
	if is_instance_valid(n): Toon.node(n)

func _boot() -> void:
	var saved := G.load_game()
	if saved:
		depot.reset_secrets()
		P.x = G.wrap_c(G.S.x)
		P.z = G.wrap_c(G.S.z)
		P.y = G.ground_at(P.x, P.z)
		var w0 := G.water_at(P.x, P.z)
		if w0.size(): P.y = maxf(P.y, w0[0] - 1)
		G.state = "end" if G.S.won else "play"
		if G.S.won and G.boot_action == "play": ui.show_ending(false)
		elif not G.S.won:
			var c := G.apply_offline(Time.get_unix_time_from_system() - float(G.S.saved)) # an hour of machine time at most
			if c > 0: get_tree().create_timer(.4).timeout.connect(func(): G.say("While you were away, your machines drained %s." % G.vol(c), 8))
		if G.S.get("migratedIsland", false):
			G.S.erase("migratedIsland")
			G.S.erase("migrated")
			get_tree().create_timer(1.2).timeout.connect(func(): G.say("The world has changed: the shack is on an island now, and the sea goes on forever (sail off one edge and you come back on the other). Everything you've earned is still yours.", 12))
		if G.S.get("migratedDrain", false):
			G.S.erase("migratedDrain")
			get_tree().create_timer(2.5).timeout.connect(func(): G.say("The intake drain by the boardwalk has been replaced by the Drain Cart: a drain grate on wheels you can drag anywhere its hose reaches. It's yours (or, if you already had the cart, the drain's price is back in your pocket).", 12))
		if G.S.get("migratedFloor", false):
			G.S.erase("migratedFloor")
			get_tree().create_timer(1.2).timeout.connect(func(): G.say("The sea floor has been reshaped: shelves, canyons, reefs and seamounts. Everything you've earned is still yours, and the water you've drained is still gone.", 12))
		if G.S.get("migrated", false):
			G.S.erase("migrated")
			get_tree().create_timer(1.2).timeout.connect(func(): G.say("Your save was updated to the new water accounting: your depot total now matches the water that's actually gone.", 9))
	else:
		P.x = G.S.x
		P.z = G.S.z
		P.y = G.ground_at(P.x, P.z)
		G.S.maxTrap = -1
		G.state = "intro"
	if G.clean: G.clean.recount()
	if G.S.maxTrap < 0: G.S.maxTrap = G.trapped_count()
	robot.apply_look()
	world.set_shadows(G.S.shadows)
	depot.set_stage(G.stage_idx(), false)
	depot.sync_pumps()
	depot.update_machines()
	world.refresh_owner()
	world.refresh_levels()
	world.update_patch(P.x, P.z)
	robot.build_tools()
	G.boat.restore()
	drops.restore()
	life.cx = P.x
	life.cz = P.z
	life.cy = P.y
	life.p_swim = P.swim
	life.p_face = P.face
	life.respawn_all()
	props.update(P.x, P.z)
	P.fuel = G.j_fuel_max()
	P.face = PI
	fun.place_duck(P)
	audio.set_song(G.S.song, false)
	audio.apply_vol()
	cam_tgt = Vector3(P.x, P.y + 1, P.z)
	# what's on screen first: the title menu, unless the menu itself just restarted the game to play a
	# save (boot "play") or start a new world in the other game (boot "new")
	if G.boot_action == "new":
		new_world()
		G.state = "intro"
		ui.intro_for_mode()
	elif G.boot_action == "play" and saved: pass
	else:
		G.state = "menu"
		ui.show_title()
	_warmup_start()

# ---------------------------------------------------------------- shader warm-up
# Godot compiles a material's shader the first time it's drawn, which froze the game for a moment the
# first time you touched water, went under, opened the Heli-brella or got a new tank or depot.
# So at startup, everything that isn't on screen yet is drawn once, tiny and out of the way.
var warm_frames := 0
var warm_node: Node3D

func _warmup_start() -> void:
	warm_frames = 4
	warm_node = Node3D.new()
	cam.add_child(warm_node)
	warm_node.position = Vector3(0, 0, -3)
	var M: Models = G.models
	var items: Array = []
	for st in M.D.stages: items.append(st.node)
	for t in M.D.tanks:
		items.append(t.tank)
		items.append(t.hose)
	for a in M.D.arms: items.append(a.tool)
	items.append(M.D.pump)
	for n in items:
		var o := M.build(n, {})
		o.transform = Transform3D(Basis().scaled(Vector3.ONE * .001), Vector3.ZERO)
		o.visible = true
		warm_node.add_child(o)
	# effects: one of each, right in front of the camera
	var c := cam.global_position - cam.global_basis.z * 3
	fx.emit(c, Vector3.ZERO, .2, .01, Fx.WATER, 0, 0)
	fx.ripple(c, .01, .2, 0.0)
	fx.footprint(P.x, P.z, 0)
	fx.prints[(fx.fp_head - 1 + Fx.FPN) % Fx.FPN].t = 100.0

func _warmup_frame() -> void:
	warm_frames -= 1
	var c := cam.global_position - cam.global_basis.z * 3
	for st in [fx.intake, fx.pour, fx.siph]:
		fx._shape_stream(st, func(t: float) -> Vector3: return c + Vector3(t * .01, 0, 0), func(_t: float) -> float: return .001)
		st.m.visible = true
	fx.whirl.visible = true
	fx.whirl.position = c
	fx.snow.visible = true
	for r in fx.rays:
		r.m.visible = true
		r.m.position = c
	robot.part("jet").visible = true
	robot.part("brella").visible = true
	robot.part("prop").visible = true
	ui.uw.modulate.a = .01
	events.rain.visible = true
	if drops.ship_t < 0:
		drops.ship.visible = warm_frames > 0
		drops.ship.position = c
		drops.ship.scale = Vector3.ONE * (.001 if warm_frames > 0 else 1.0)
	if warm_frames <= 0:
		warm_node.queue_free()
		warm_node = null

## the Workshop's "Back to the shack" button
func teleport_home() -> void:
	for q in 40: fx.emit(Vector3(P.x, P.y + 1, P.z), Vector3((randf() - .5) * 6, randf() * 5, (randf() - .5) * 6), .8, .22, [.7, .5, 1], -2, 2)
	P.x = 6.0; P.z = G.EZ(30)
	P.y = G.ground_at(P.x, P.z)
	P.vx = 0; P.vy = 0; P.vz = 0
	P.climb = false; P.slide = false; P.dive = false; P.swim = false
	P.face = PI
	cam_tgt = Vector3(P.x, P.y + 1.5, P.z)
	fun.place_duck(P)
	audio.play("level")
	for q in 40: fx.emit(Vector3(P.x, P.y + 1, P.z), Vector3((randf() - .5) * 6, randf() * 5, (randf() - .5) * 6), .8, .22, [.7, .5, 1], -2, 2)
	G.say("Home sweet shack.", 3)

## Clean the Earth's trash, zones and health (scripts/clean.gd)
func _clean_on() -> void:
	if G.clean: return
	G.clean = Clean.new()
	add_child(G.clean)

## pick the game for a new world (from the start screen, before anything's been saved): the
## world itself is the same, so this switches in place
func choose_mode(m: String) -> void:
	if m == G.mode: return
	if G.has_save(m): # that game already has a world in progress: restart into it
		restart_into(m)
		return
	G.set_mode(m)
	if G.is_clean(): _clean_on()
	elif G.clean:
		G.clean.queue_free()
		G.clean = null
		G.sick = 0.0
		RenderingServer.global_shader_parameter_set("sick", 0.0)
	G.S.mode = G.mode

## switch to the other game: save this one, then restart the game into the other's save (straight
## into play, or a new world there: see G.set_boot)
func restart_into(m: String, boot := "play") -> void:
	save()
	G.set_mode(m)
	G.set_boot(boot)
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()

# ---------------------------------------------------------------- the title menu's actions (ui.show_title)
## carry on with a saved game: this one's already loaded behind the menu; the other game restarts into its save
func play_save(m: String) -> void:
	if m != G.mode or not G.S.started:
		restart_into(m, "play")
		return
	ui.hide_overlay()
	if G.S.won:
		G.state = "end"
		ui.show_ending(false)
		return
	G.state = "play"
	audio.play("level")

## a new world in game m (its save, if any, is replaced): the intro, then Power on
func new_game(m: String) -> void:
	if m != G.mode:
		if G.S.started or G.has_save(m): # (this world has been played: the other game starts clean, from a restart)
			restart_into(m, "new")
			return
		choose_mode(m) # (nothing's been played here yet: switch in place)
	new_world()
	G.state = "intro"
	ui.intro_for_mode()

## back to the title menu (from the pause menu): saved first
func to_title() -> void:
	if G.state == "play": save()
	if ui.paused: ui.toggle_pause()
	if G.menu_open: ui.toggle_menu(false)
	G.state = "menu"
	ui.show_title()

func quit_game() -> void:
	if G.state == "play": save()
	get_tree().quit()

func start_game() -> void:
	G.S.started = true
	G.S.mode = G.mode
	if G.clean:
		G.S.order = Orders.LIST.size() # (the starter work orders are about water)
		G.clean.recount()
		get_tree().create_timer(2.5).timeout.connect(func(): if G.clean: G.clean.fact("start"))
	G.state = "play"
	ui.hide_overlay()
	save()
	audio.play("level")

func new_world() -> void:
	G.delete_save()
	var keep := {"music": G.S.music, "sfx": G.S.sfx, "vol": G.S.vol, "look": G.S.look, "autoCam": G.S.autoCam, "shadows": G.S.shadows, "song": G.S.song}
	G.S = G.fresh()
	for k in keep: G.S[k] = keep[k]
	G.S.started = true
	if G.clean:
		G.S.order = Orders.LIST.size()
		G.clean.recount()
	G.reset_lakes()
	G.S.maxTrap = G.trapped_count()
	depot.reset_secrets()
	P = Player.new()
	G.player = P
	P.x = G.S.x; P.z = G.S.z; P.y = G.ground_at(P.x, P.z)
	P.fuel = G.j_fuel_max()
	life.cx = P.x; life.cz = P.z
	life.respawn_all()
	fun.place_duck(P)
	G.boosts.clear()
	for c in drops.crates: c.node.queue_free()
	drops.crates.clear()
	events.end()
	G.boat.reset()
	G.boat.restore() # (the boat's free: it's moored by the depot from the start)
	G.rides.reset()
	depot.sync_pumps()
	depot.set_stage(0, false)
	depot.update_machines()
	world.refresh_owner()
	world.refresh_levels()

func save() -> void:
	G.save_game(P.x, P.z)

func toggle_music() -> void:
	G.S.music = not G.S.music
	audio.apply_vol()
	save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if G.state == "play": save()

# ---------------------------------------------------------------- input
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_TAB:
				if G.state == "play": ui.toggle_menu()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if G.state == "play": ui.toggle_pause()
			KEY_M:
				toggle_music()
		if not G.menu_open and G.state == "play":
			match e.physical_keycode:
				KEY_F:
					if P.ride is Boat: G.boat.toggle_intake()
					else: P.pump_action()
				KEY_SPACE: P.jump_buf = .14
				KEY_E: P.e_tap = true
				KEY_R: G.sea_extras.aqua_jet(P)
				KEY_T: G.sea_extras.ping(P)
				KEY_G: if G.rides: G.rides.try_start(P, true)
				KEY_B: _call_boat()
				KEY_N: ui.cycle_pin()

## B: whistle for the Speed Boat (it motors over to the nearest open water near you)
var _boat_cd := 0.0
func _call_boat() -> void:
	if not G.S.get("boat", 0):
		G.say("You don't have a boat.", 3)
		return
	if P.ride is Boat: return
	if G.time < _boat_cd: return
	_boat_cd = G.time + 3
	var d := Vector2(G.boat.position.x - P.x, G.boat.position.z - P.z).length()
	if G.boat.placed and not G.boat.beached and d < 60:
		G.say("Your boat is right there.", 2)
		return
	if G.boat.launch_near(P.x, P.z):
		G.sfx.play("whoosh")
		G.say("Your Speed Boat came round to meet you.", 3)
	else:
		G.say("There's no open ocean near here for the boat.", 3)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			dragging = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = 3.0 if dist < 1 else clampf(dist * 1.12, 3, 400)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			# zoom all the way in and you're looking out of his eyes
			dist = 0.0 if dist <= 3.05 else clampf(dist * .89, 3, 400)
	elif e is InputEventMouseMotion and dragging:
		yaw -= e.relative.x * .006
		pitch = clampf(pitch + e.relative.y * .004, -1.45, 1.4) # down to looking straight up at the sky
		last_drag = G.time

# ---------------------------------------------------------------- the frame
var prof := {}
var _prof_on := false
var _frame_parts := {}
## (with --prof: any frame whose game code takes over 12 ms is printed, with where the time went)
func _spike_check(t_start: int) -> void:
	if not _prof_on: return
	var tot := Time.get_ticks_usec() - t_start
	if tot > 12000:
		var parts: Array = _frame_parts.keys().filter(func(k): return _frame_parts[k] > 1500)
		parts.sort_custom(func(a, b): return _frame_parts[a] > _frame_parts[b])
		print("SPIKE %.1f ms at t=%.1f: %s" % [tot / 1000.0, G.time, ", ".join(parts.map(func(k): return "%s %.1f" % [k, _frame_parts[k] / 1000.0]))])
	_frame_parts.clear()
func _pt(k: String, t0: int) -> int:
	var t := Time.get_ticks_usec()
	if _prof_on:
		prof[k] = maxf(prof.get(k, 0.0), t - t0)
		_frame_parts[k] = t - t0
	return t

func _process(delta: float) -> void:
	var dt := minf(.05, delta)
	var tp := Time.get_ticks_usec()
	var t_frame0 := tp
	if _prof_on: prof["frame"] = maxf(prof.get("frame", 0.0), delta * 1e6)
	# a true pause: no play time, no machines, no events, no sun moving (the waves still lap)
	var sim := not ui.paused
	G.time += dt
	if G.state == "menu": yaw += dt * .05 # (the title menu: the camera slowly circles the robot)
	world.set_time(G.time)
	if G.state == "play" and sim:
		P.yaw = yaw
		P.update(dt)
		tp = _pt("player", tp)
		t_lake += dt
		if t_lake > .35:
			t_lake = 0
			G.refresh_sea()
			var tc := G.trapped_count()
			if tc > G.S.maxTrap:
				G.S.maxTrap = tc
				audio.play("trapped")
				G.say("A lake just got cut off from the ocean. Your machines can't reach it: it's a new region on the map (go and survey it)." if tc <= 3 else "Another lake is trapped. Survey it, then scoop it or drop a field pump (F).", 6)
		# once the ocean itself is gone, tiny leftover puddles dry up by themselves (still counted);
		# the real trapped lakes are yours to clear with the pump or field pumps
		if G.sea == null and not G.lakes.is_empty():
			var n := 0
			for lk in G.lakes.duplicate():
				if lk.vol < G.A * 20 and n < 2:
					G.credit(G.clear_lake(lk))
					n += 1
		if G.lakes.is_empty() and not G.S.get("dry", false):
			# the Earth is dry: the button at the bottom of the trench lights up. The ledger has already
			# reached the total (only a floating-point crumb is tidied up here, never a jump)
			G.S.dry = true
			var crumb: float = G.TOTAL - G.S.R
			if crumb > 0 and crumb < G.TOTAL * 1e-3:
				G.S.R = G.TOTAL
				G.S.D = minf(G.TOTAL, G.S.D + crumb)
			save()
			audio.fanfare(true)
			G.say("The Earth is dry. Far below, at the bottom of the Mariana Trench, something has lit up…", 9)
		t_save += dt
		if t_save > 8:
			t_save = 0
			save()
	if G.lake_struct_dirty:
		G.lake_struct_dirty = false
		world.refresh_owner()
	world.refresh_levels()
	world.set_sea(G.sea.L if G.sea else -1e6)
	tp = _pt("levels", tp)
	t_mach += dt
	if t_mach > 1:
		t_mach = 0
		var tq := Time.get_ticks_usec()
		depot.update_machines()
		_pt("update_machines", tq)
		depot.sync_pumps()
	tp = _pt("machines", tp)
	tp = _pt("lakes+tex", tp)
	depot.update_depot(dt if sim else 0.0)
	robot.animate(dt, P)
	G.beach.pose(dt, P)
	G.rides.pose(dt, P)
	G.boat.pose(dt, P)
	tp = _pt("robot", tp)
	life.cx = P.x
	life.cz = P.z
	life.cy = P.y
	life.p_swim = P.swim
	life.p_face = P.face
	life.update(dt)
	tp = _pt("life", tp)
	props.update(P.x, P.z)
	world.update_patch(P.x, P.z)
	tp = _pt("props", tp)
	depot.animate(dt)
	tp = _pt("depot", tp)
	if G.state == "play" and sim:
		Regions.update(dt, P)
		tp = _pt("regions", tp)
		if not G.clean: Chapters.update(dt) # (Clean the Earth has its own goals: clean.gd)
		G.rides.update(dt, P)
		tp = _pt("chapters+rides", tp)
		fun.update(dt, P)
		drops.update(dt, P)
		if G.relay: G.relay.update(dt, P)
		tp = _pt("fun+drops", tp)
		events.update(dt, P)
		tp = _pt("events", tp)
		G.sea_extras.update(dt, P)
		tp = _pt("sea", tp)
	_camera(dt)
	var cp := cam.global_position
	var ck := G.vAt(cp.x, cp.z)
	var uw := G.is_wet(ck) and cp.y < G.level_at(ck)
	var depth_below := G.level_at(ck) - cp.y if uw else 0.0
	world.update_sky(dt if sim else 0.0)
	world.set_view(uw, depth_below, cp.y)
	# the music muffles when the robot's ears are under, not the camera
	var ears: Vector3 = robot.part("head").global_position + Vector3(0, .28, 0)
	var ew := G.surface_at(ears.x, ears.z)
	audio.set_underwater(ew.size() > 0 and ears.y < ew[0], dt)
	tp = _pt("cam", tp)
	fx.update(dt, P, uw, depth_below, cp)
	tp = _pt("fx", tp)
	t_hud += dt
	if t_hud > .1:
		t_hud = 0
		ui.hud_update(P, cam)
		ui.update_menu()
	ui.tick(dt, uw, depth_below)
	tp = _pt("ui", tp)
	if warm_frames > 0: _warmup_frame()
	_spike_check(t_frame0)
	_shots()

## crossing an edge of the looping world: you, your camera, your pet and (if you're aboard) the
## boat all move across together, so nothing on screen jumps
func _wrap_world() -> void:
	var sx := 0.0
	var sz := 0.0
	if P.x > G.HALF: sx = -G.WIDE
	elif P.x < -G.HALF: sx = G.WIDE
	if P.z > G.HALF: sz = -G.WIDE
	elif P.z < -G.HALF: sz = G.WIDE
	if sx == 0.0 and sz == 0.0: return
	var d := Vector3(sx, 0, sz)
	P.x += sx
	P.z += sz
	cam_tgt += d
	swoop_c += d
	cam.global_position += d
	robot.position += d
	fun.dx += sx
	fun.dz += sz
	if G.boat and G.boat.placed and (P.ride is Boat or G.boat.riders.has(P) or Vector2(G.boat.position.x - (P.x - sx), G.boat.position.z - (P.z - sz)).length() < 150):
		G.boat.position += d
		G.boat.prev_xf.origin += d
	world.update_patch(P.x, P.z)

func _camera(dt: float) -> void:
	_wrap_world()
	if swoop_wait > 0:
		swoop_wait -= dt
		if swoop_pend.size() and (P.onG or P.swim) and not P.climb and P.ride == null and not P.slide and not P.dive:
			var sp: Array = swoop_pend
			swoop_pend = []
			swoop(sp[0], sp[1])
	if G.S.get("reduceMotion", false):
		G.cam_shake = 0.0
		G.fov_kick = 0.0
		G.ride_fov = 0.0
	if G.finale and G.finale.cam_on:
		var sh := Vector3((randf() - .5), (randf() - .5), 0) * G.cam_shake
		G.cam_shake = maxf(0, G.cam_shake - dt)
		cam.global_transform = G.finale.cam_xf.translated_local(sh)
		cam.fov = G.finale.cam_fov
		return
	var hs := Vector2(P.vx, P.vz).length()
	var rp := robot.global_position
	# the camera looks at the robot's head (zoom closes in on it), leading a little when he moves
	var head: Vector3 = robot.part("head").global_position + Vector3(0, .3, 0)
	# look a little ahead of where he's going (smoothed, so the camera trails him gently)
	var la := Vector2(P.vx, P.vz) * .3
	if la.length() > 3.5: la = la.normalized() * 3.5
	if P.relax != null or first_person: la = Vector2.ZERO
	look_ahead = look_ahead.lerp(la, 1 - exp(-2.5 * dt))
	var tv := Vector3(head.x + look_ahead.x, head.y, head.z + look_ahead.y)
	cam_tgt.x = G.damp(cam_tgt.x, tv.x, 9, dt)
	cam_tgt.z = G.damp(cam_tgt.z, tv.z, 9, dt)
	cam_tgt.y = G.damp(cam_tgt.y, tv.y, 9.0 if P.onG or P.swim or P.climb else 6.0, dt)
	if G.S.autoCam and not dragging and not G.menu_open and G.time - last_drag > 1.6:
		if P.climb: yaw = G.ang_lerp(yaw, P.face + PI, 1 - exp(-1.2 * dt))
		elif hs > 2: yaw = G.ang_lerp(yaw, P.face + PI, 1 - exp(-.7 * dt * clampf(hs / G.base_speed(), 0, 1)))
	cam_dist = G.damp(cam_dist, dist + (G.cam_extra if dist > 0 else 0.0), 6, dt)
	if dist == 0.0 and cam_dist < .05: cam_dist = 0.0
	var cd := cam_dist
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) # from the head toward the camera
	# tilting below level looks up at the sky: the camera stays behind his head and just tips back
	var pp := maxf(pitch, .06)
	var place := Vector3(sin(yaw) * cos(pp), sin(pp), cos(yaw) * cos(pp))
	for q in range(1, 11):
		var t := q / 10.0
		var p := cam_tgt + place * cam_dist * t
		if G.ground_at(p.x, p.z) + .6 > p.y:
			cd = maxf(minf(2.5, cam_dist), cam_dist * (t - .1))
			break
	var cp := cam_tgt + place * cd
	cp.y = maxf(cp.y, G.ground_at(cp.x, cp.z) + .6)
	# first person: zoomed all the way in, the camera sits in his face screen
	var fp := cam_dist < .9
	if fp:
		var eye: Vector3 = robot.part("head").global_position + Vector3(0, .33, 0)
		cp = eye - back * .35
	if fp != first_person:
		first_person = fp
		# hide his body from the camera (not from the lights: his headlamps still shine)
		for g in robot.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).layers = 2 if fp else 1
		cam.cull_mask = 0xFFFFF & ~2 if fp else 0xFFFFF
	if G.cam_shake > 0:
		G.cam_shake = maxf(0, G.cam_shake - dt)
		cp.x += (randf() - .5) * G.cam_shake
		cp.y += (randf() - .5) * G.cam_shake
	# the view always points along the camera angles (so with the camera pressed against the ground,
	# you can still tilt it all the way back and look straight up at the sky)
	cam.look_at_from_position(cp, cp - back, Vector3.UP)
	if swoop_t > 0 and not first_person:
		swoop_t = maxf(0, swoop_t - dt)
		var el := SWOOP - swoop_t
		var k := G.smooth(minf(1, minf(el, swoop_t) / .9))
		var ang := yaw + el / SWOOP * 1.9
		var rad := maxf(swoop_r * 2.4, 20.0)
		var op := swoop_c + Vector3(sin(ang) * rad, rad * .45 + 4, cos(ang) * rad)
		var at := swoop_c + Vector3(0, swoop_r * .3, 0)
		var pos := cp.lerp(op, k)
		var tgt := (cp - back).lerp(at, k)
		cam.look_at_from_position(pos, tgt, Vector3.UP)
	# lean into turns a touch: the camera rolls with how fast he's turning at speed
	var dface := atan2(sin(P.face - prev_face), cos(P.face - prev_face))
	prev_face = P.face
	var turn_rate := dface / maxf(dt, 1e-3) * clampf(hs / G.base_speed(), 0, 1.3)
	cam_roll = G.damp(cam_roll, clampf(-turn_rate * .012, -.05, .05) if not first_person else 0.0, 4, dt)
	cam.rotate_object_local(Vector3(0, 0, 1), cam_roll)
	# the view widens with speed, and kicks out on dives and fast slides
	G.fov_kick = maxf(0, G.fov_kick - dt * 9)
	var slide_k := clampf((hs - 15) / 35, 0, 1) * 8 if P.slide else 0.0
	if P.ride == null: G.ride_fov = maxf(0, G.ride_fov - dt * 20)
	var fov := 55 + clampf(hs / G.base_speed() - .2, 0, 1.4) * 6 + G.fov_kick + slide_k + G.ride_fov
	if absf(cam.fov - fov) > .05: cam.fov = G.damp(cam.fov, fov, 6.0 if fov > cam.fov else 3.0, dt)

# ---------------------------------------------------------------- automated checks
# godot --path . -- --fresh --script=test.json   (steps: pos, cam, face, set, drain, menu, key, shot, quit)
var _script: Array = []
func _test_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="): shots.append([2.0, a.substr(7)])
		if a == "--prof": _prof_on = true
		if a == "--nowarm": warm_frames = 0; warm_node.queue_free()
		if a == "--fresh": new_world(); G.state = "play"; ui.hide_overlay()
		if a.begins_with("--play"):
			start_game()
		if a.begins_with("--script="):
			_script = JSON.parse_string(FileAccess.get_file_as_string(a.substr(9)))

var _fps_t := 0.0
func _shots() -> void:
	if _script.size() or shots.size():
		_fps_t += get_process_delta_time()
		if _fps_t > 5:
			_fps_t = 0
			print("max: ", JSON.stringify(prof.keys().map(func(k): return "%s %.1fms" % [k, prof[k] / 1000.0])))
			prof.clear()
			print("fps %d  t=%.1f  P=(%.1f, %.1f, %.1f) carry=%.3f swim=%s" % [Engine.get_frames_per_second(), G.time, P.x, P.y, P.z, G.S.carry, P.swim])
	while _script.size() and float(_script[0].t) <= G.time:
		var step: Dictionary = _script.pop_front()
		_run_step(step)
	if shots.size() and G.time >= shots[0][0]:
		var s: Array = shots.pop_front()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(s[1])
		print("shot ", s[1])
		if shots.is_empty() and _script.is_empty(): get_tree().quit()

func _run_step(st: Dictionary) -> void:
	match st.do:
		"pos":
			P.x = st.x; P.z = st.z; P.y = G.ground_at(P.x, P.z) + float(st.get("dy", 0))
			P.vx = 0; P.vz = 0; P.vy = 0
			cam_tgt = Vector3(P.x, P.y + 1.25, P.z)
		"goto": # to wherever an expression says (a Vector3), e.g. G.sea_extras.flora.spot("kelp", P)
			var gp = _dbg(st.e)
			if gp is Vector3 and gp != Vector3.INF:
				P.x = gp.x + float(st.get("dx", 0)); P.z = gp.z + float(st.get("dz", 0))
				P.y = G.ground_at(P.x, P.z) + float(st.get("dy", 0))
				P.vx = 0; P.vz = 0; P.vy = 0
				cam_tgt = Vector3(P.x, P.y + 1.25, P.z)
			print("GOTO ", gp)
		"snapcam": cam_tgt = Vector3(P.x, P.y + 1.25, P.z)
		"cam": dist = st.d; cam_dist = st.d; yaw = st.yaw; pitch = st.pitch
		"face": P.face = st.f
		"set": G.S[st.k] = st.v
		"sit": G.beach.sit(P, G.beach.chairs[int(st.get("i", 0))])
		"talk": events.talk_uncle()
		"dbg": print("DBG ", str(Expression.new().parse(st.e) == OK and true), " ", _dbg(st.e))
		"bounce": for i in 3: fun.on_bounce()
		"trench":
			P.x = G.finale.btn_pos.x + 2.5; P.z = G.finale.btn_pos.z + 2.5; P.y = G.ground_at(P.x, P.z)
			cam_tgt = Vector3(P.x, P.y + 1.25, P.z)
		"boost": Fun.add_boost(st.k, float(st.get("s", 30)))
		"stage": G.S.D = float(st.v)
		"wreck":
			var w: Dictionary = G.sea_extras.wrecks.filter(func(q): return q.skel)[int(st.get("i", 0))]
			P.x = w.x + 9; P.z = w.z + 6; P.y = G.ground_at(P.x, P.z) + 3
			cam_tgt = Vector3(P.x, P.y + 1.25, P.z)
		"drain":
			var x: float = st.l
			G.credit(G.take_liters(G.sea, x))
		"menu": G.S.tab = st.get("tab", "tools"); ui.toggle_menu(true)
		"nomenu": ui.toggle_menu(false)
		"pause": ui.toggle_pause()
		"key": _press(st.k, st.get("down", true))
		"shot": shots.append([G.time + .05, st.path])
		"bubble": for i in int(st.get("n", 1)): fun._spawn_bubble(P)
		"event": events.start(st.k)
		"shipnow": G.S.nextDrop = G.S.played
		"crate":
			drops._make_crate(Vector3(P.x + 4, 0, P.z - 4), 100, false)
			drops.crates[-1].y = G.ground_at(P.x + 4, P.z - 4) + 7
		"shipview":
			drops.ship_from = Vector3(P.x - 40, P.y + 14, P.z - 30)
			drops.ship_to = Vector3(P.x + 40, P.y + 14, P.z - 30)
			drops.ship_len = 400.0
			drops.ship_t = 199.0
			drops.dropped = true
			drops.ship.visible = true
		"popall":
			for b in fun.bubbles:
				b.rainbow = true
				fun._pop(b, true)
			fun.bubbles.clear()
		"quit": get_tree().quit()

func _press(k: String, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = OS.find_keycode_from_string(k)
	ev.keycode = ev.physical_keycode
	ev.pressed = down
	Input.parse_input_event(ev)
