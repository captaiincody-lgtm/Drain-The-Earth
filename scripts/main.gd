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
	G.load_world()
	G.S = G.fresh()
	G.reset_lakes()
	G.models = Models.new()
	world = World.new()
	G.world = world
	add_child(world)
	# the hand-built world: shack, torches, palms, boulders, landmarks, clouds...
	for n in G.models.D.world:
		if n.t == "im" and int(n.n) == 30: continue # the string of party lights between the torches: dropped (it read as stray dots)
		add_child(G.models.build(n, G.keys))
	for c in G.models.D.colStatic: G.add_col(c, G.col_static)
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
	cam = Camera3D.new()
	cam.fov = 55
	cam.near = .5
	cam.far = 32000
	add_child(cam)
	ui = UI.new()
	add_child(ui)
	_boot()
	print("ready in %d ms" % (Time.get_ticks_msec() - t0))
	_test_args()

func _boot() -> void:
	var saved := G.load_game()
	if saved:
		depot.reset_secrets()
		P.x = clampf(G.S.x, -G.HALF + 2, G.HALF - 2)
		P.z = clampf(G.S.z, -G.HALF + 2, G.HALF - 2)
		P.y = G.ground_at(P.x, P.z)
		var w0 := G.water_at(P.x, P.z)
		if w0.size(): P.y = maxf(P.y, w0[0] - 1)
		var away := minf(7200, maxf(0, Time.get_unix_time_from_system() - float(G.S.saved)))
		var gain := away * G.auto_rate()
		G.state = "end" if G.S.won else "play"
		if G.S.won: ui.show_ending()
		elif gain > 1 and G.sea:
			var c := G.take_liters(G.sea, gain)
			G.credit(c)
			get_tree().create_timer(.4).timeout.connect(func(): G.say("While you were away, your machines drained %s." % G.vol(c), 8))
	else:
		P.x = G.S.x
		P.z = G.S.z
		P.y = G.ground_at(P.x, P.z)
		G.S.maxTrap = -1
		G.state = "intro"
		ui.show_intro()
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
	life.cx = P.x
	life.cz = P.z
	life.respawn_all()
	props.update(P.x, P.z)
	P.fuel = G.j_fuel_max()
	P.face = PI
	fun.place_duck(P)
	audio.set_song(G.S.song, false)
	audio.apply_vol()
	cam_tgt = Vector3(P.x, P.y + 1, P.z)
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

func start_game() -> void:
	G.S.started = true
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
				ui.toggle_menu(false)
			KEY_M:
				toggle_music()
		if not G.menu_open and G.state == "play":
			match e.physical_keycode:
				KEY_F: P.pump_action()
				KEY_SPACE: P.jump_buf = .14
				KEY_E: P.e_tap = true

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			dragging = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = clampf(dist * 1.12, 4, 400)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = clampf(dist * .89, 4, 400)
	elif e is InputEventMouseMotion and dragging:
		yaw -= e.relative.x * .006
		pitch = clampf(pitch + e.relative.y * .004, .02, 1.35)
		last_drag = G.time

# ---------------------------------------------------------------- the frame
var prof := {}
var _prof_on := false
func _pt(k: String, t0: int) -> int:
	var t := Time.get_ticks_usec()
	if _prof_on:
		prof[k] = maxf(prof.get(k, 0.0), t - t0)
	return t

func _process(delta: float) -> void:
	var dt := minf(.05, delta)
	var tp := Time.get_ticks_usec()
	if _prof_on: prof["frame"] = maxf(prof.get("frame", 0.0), delta * 1e6)
	G.time += dt
	world.set_time(G.time)
	if G.state == "play":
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
				G.say("A lake just got cut off from the sea. Your machines can't reach it." if tc <= 3 else "Another lake is trapped. Scoop it, or drop a field pump (F).", 6)
		if G.lakes.is_empty() and not G.S.won:
			G.S.won = true
			G.S.D = G.TOTAL
			save()
			G.state = "end"
			ui.toggle_menu(false)
			ui.show_ending()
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
		depot.update_machines()
		depot.sync_pumps()
	tp = _pt("machines", tp)
	tp = _pt("lakes+tex", tp)
	depot.update_depot(dt)
	robot.animate(dt, P)
	tp = _pt("robot", tp)
	life.cx = P.x
	life.cz = P.z
	life.update(dt)
	tp = _pt("life", tp)
	props.update(P.x, P.z)
	world.update_patch(P.x, P.z)
	tp = _pt("props", tp)
	depot.animate(dt)
	if G.state == "play":
		fun.update(dt, P)
		drops.update(dt, P)
		events.update(dt, P)
	tp = _pt("depot", tp)
	_camera(dt)
	var cp := cam.global_position
	var ck := G.vAt(cp.x, cp.z)
	var uw := G.is_wet(ck) and cp.y < G.level_at(ck)
	var depth_below := G.level_at(ck) - cp.y if uw else 0.0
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
	if warm_frames > 0: _warmup_frame()
	tp = _pt("ui", tp)
	_shots()

func _camera(dt: float) -> void:
	var hs := Vector2(P.vx, P.vz).length()
	var rp := robot.global_position
	var tv := Vector3(rp.x + P.vx * .22, P.y + 1.25, rp.z + P.vz * .22)
	cam_tgt.x = G.damp(cam_tgt.x, tv.x, 7, dt)
	cam_tgt.z = G.damp(cam_tgt.z, tv.z, 7, dt)
	cam_tgt.y = G.damp(cam_tgt.y, tv.y, 6.0 if P.onG or P.swim or P.climb else (8.0 if absf(P.vy) > 20 else 2.5), dt)
	if G.S.autoCam and not dragging and not G.menu_open and G.time - last_drag > 1.6:
		if P.climb: yaw = G.ang_lerp(yaw, P.face + PI, 1 - exp(-1.2 * dt))
		elif hs > 2: yaw = G.ang_lerp(yaw, P.face + PI, 1 - exp(-.7 * dt * clampf(hs / G.base_speed(), 0, 1)))
	cam_dist = G.damp(cam_dist, dist, 6, dt)
	var cd := cam_dist
	for q in range(1, 11):
		var t := q / 10.0
		var x := cam_tgt.x + sin(yaw) * cos(pitch) * cam_dist * t
		var y := cam_tgt.y + sin(pitch) * cam_dist * t
		var z := cam_tgt.z + cos(yaw) * cos(pitch) * cam_dist * t
		if G.ground_at(x, z) + .6 > y:
			cd = maxf(2.5, cam_dist * (t - .1))
			break
	var cp := Vector3(cam_tgt.x + sin(yaw) * cos(pitch) * cd, cam_tgt.y + sin(pitch) * cd, cam_tgt.z + cos(yaw) * cos(pitch) * cd)
	cp.y = maxf(cp.y, G.ground_at(cp.x, cp.z) + .6)
	if G.cam_shake > 0:
		G.cam_shake = maxf(0, G.cam_shake - dt)
		cp.x += (randf() - .5) * G.cam_shake
		cp.y += (randf() - .5) * G.cam_shake
	cam.look_at_from_position(cp, cam_tgt, Vector3.UP)
	var fov := 55 + clampf(hs / G.base_speed() - .2, 0, 1.4) * 6
	if absf(cam.fov - fov) > .05: cam.fov = G.damp(cam.fov, fov, 3, dt)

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
		"cam": dist = st.d; cam_dist = st.d; yaw = st.yaw; pitch = st.pitch
		"face": P.face = st.f
		"set": G.S[st.k] = st.v
		"drain":
			var x: float = st.l
			G.credit(G.take_liters(G.sea, x))
		"menu": G.S.tab = st.get("tab", "tools"); ui.toggle_menu(true)
		"nomenu": ui.toggle_menu(false)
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
